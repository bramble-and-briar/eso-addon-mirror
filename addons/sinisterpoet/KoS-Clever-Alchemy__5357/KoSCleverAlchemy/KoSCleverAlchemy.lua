KoSAlchemist = KoSAlchemist or {}
KoSAlchemist.MAX_GPV_PRESETS = { 0, 250, 350, 500, 750, 1000, 1500 }
KoSAlchemist.RECIPE_TAG_PRESETS = { "Raid", "PvP", "Tank", "Healer", "Solo", "Writs" }
local ADDON_NAME = "KoSCleverAlchemy"
local ADDON_VERSION_LABEL = "v2.4.8-beta"
local LOW_STOCK_THRESHOLD = 20
local DEFAULT_RESTOCK_MIN = 25
local DEFAULT_RESTOCK_MAX = 100
local RESTOCK_MIN_PRESETS = { 10, 20, 25, 40, 50, 75 }
local RESTOCK_MAX_PRESETS = { 50, 75, 100, 150, 200, 300 }
local RESTOCK_COOLDOWN_MS = 750
local RESTOCK_MAX_TOTAL_CRAFTS = 25
local BAG_REFRESH_DEBOUNCE_MS = 250
local CRAFT_CHAIN_DELAY_MS = 140
local DEFAULT_UI_SCALE = 1.0
local PRICE_CACHE_MS = 5 * 60 * 1000
local CONFIRM_WINDOW_MS = 8000
local WRIT_OPEN_WINDOW_MS = 3000
local AUTO_CRAFT_CAP = 200          -- crafts per Level 1-50 run before it pauses
local DEFAULT_MAX_PAIR_COST = 250   -- gold; protects Columbine and dragon parts while leveling
local UI_SCALE_PRESETS = { 0.70, 0.80, 0.90, 1.0, 1.10, 1.20, 1.30, 1.40, 1.50 }
local DEFAULT_BAR_SCALE = 1.0
local BAR_SCALE_PRESETS = { 0.75, 0.90, 1.0, 1.15, 1.30, 1.50 }
local ID_CARD_DOCK_MODES = {
    { id = "bottom", label = "Info Card: Bottom" },
    { id = "left", label = "Info Card: Left" },
    { id = "off", label = "Info Card: Hidden" },
}

local function GetNowMs()
    if type(GetGameTimeMilliseconds) == "function" then
        local ok, ms = pcall(GetGameTimeMilliseconds)
        if ok and type(ms) == "number" then return ms end
    end
    return 0
end

local WRIT_TURN_IN_WINDOW_MS = 12000
-- Register Keybind Display Strings
if type(ZO_CreateStringId) == "function" then
    ZO_CreateStringId("SI_BINDING_NAME_KOS_ALCHEMIST_TOGGLE", "Toggle KoS Clever Alchemy")
    ZO_CreateStringId("SI_BINDING_NAME_KOS_ALCHEMIST_TURN_IN_WRIT", "Turn In Next Ready Master Writ")
    ZO_CreateStringId("SI_BINDING_NAME_KOS_ALCHEMIST_OPEN_UNKNOWN_WRIT", "Open Next Unknown Alchemy Writ")
end

local function EmitChat(msg, isVerbose)
    if isVerbose and KoSAlchemist.savedVars and KoSAlchemist.savedVars.chatMode == "minimal" then
        return
    end
    -- d() and CHAT_SYSTEM:AddMessage both end in the same chat window, so use exactly one of them
    if CHAT_ROUTER and type(CHAT_ROUTER.AddSystemMessage) == "function" then
        CHAT_ROUTER:AddSystemMessage(tostring(msg))
    elseif type(d) == "function" then
        d(msg)
    end
end

local function PlayFeedbackSound(soundKey)
    if KoSAlchemist.savedVars and KoSAlchemist.savedVars.soundAlerts == false then return end
    if type(PlaySound) == "function" and SOUNDS then
        local snd = SOUNDS[soundKey or "CRAFTING_CREATE_ITEM"] or SOUNDS.SKILL_GAINED
        if snd then pcall(PlaySound, snd) end
    end
end

local function SafeGetControl(name)
    if type(GetControl) == "function" then return GetControl(name) end
    if WINDOW_MANAGER and type(WINDOW_MANAGER.GetControlByName) == "function" then return WINDOW_MANAGER:GetControlByName(name) end
    return nil
end

local function SetTooltipText(ctrl, title, body)
    if not ctrl then return end
    ctrl._kosTipTitle = title
    ctrl._kosTipBody = body
end

local function AttachTooltip(ctrl, title, body)
    if not ctrl or not ctrl.SetHandler then return end
    SetTooltipText(ctrl, title, body)
    ctrl:SetHandler("OnMouseEnter", function(self)
        local tip = rawget(_G, "InformationTooltip")
        local t = self._kosTipTitle
        local b = self._kosTipBody
        if tip and type(InitializeTooltip) == "function" and ((t and t ~= "") or (b and b ~= "")) then
            pcall(InitializeTooltip, tip, self, BOTTOM, 0, -6)
            if t and t ~= "" then
                pcall(tip.AddLine, tip, "|cE0B229" .. t .. "|r", "ZoFontGameBold")
            end
            if b and b ~= "" then
                pcall(tip.AddLine, tip, "|cE8E2D0" .. b .. "|r", "ZoFontGameSmall")
            end
        end
    end)
    ctrl:SetHandler("OnMouseExit", function()
        local tip = rawget(_G, "InformationTooltip")
        if tip and type(ClearTooltip) == "function" then
            pcall(ClearTooltip, tip)
        end
    end)
end

local ALIASES = {
    ["winter's grave tongues"] = "winter's grave tongue",
    ["winters grave tongues"] = "winter's grave tongue",
    ["tristat"] = "restore health",
    ["heroism"] = "heroism",
    ["force"] = "force",
    ["mending"] = "mending",
    ["vexation"] = "vexation",
    ["damage shield"] = "damage shield",
    ["heal absorption"] = "heal absorption",
    ["spell power"] = "increase power",
    ["weapon power"] = "increase power",
    ["major sorcery"] = "increase power",
    ["major brutality"] = "increase power",
    ["spell crit"] = "critical",
    ["weapon crit"] = "critical",
    ["major prophecy"] = "critical",
    ["major savagery"] = "critical",
    ["immovability"] = "unstoppable",
}

-- Canonical Update 51 trait alias map (Weapon/Spell Power -> increase power, Crit -> critical, Maim -> cowardice)
local TRAIT_ALIASES = {
    ["restore health"] = "restore health",
    ["restore magicka"] = "restore magicka",
    ["restore stamina"] = "restore stamina",
    ["ravage health"] = "ravage health",
    ["ravage magicka"] = "ravage magicka",
    ["ravage stamina"] = "ravage stamina",
    ["increase power"] = "increase power",
    ["increase spell power"] = "increase power",
    ["spell power"] = "increase power",
    ["major sorcery"] = "increase power",
    ["increase weapon power"] = "increase power",
    ["weapon power"] = "increase power",
    ["major brutality"] = "increase power",
    ["critical"] = "critical",
    ["spell crit"] = "critical",
    ["spell critical"] = "critical",
    ["major prophecy"] = "critical",
    ["weapon crit"] = "critical",
    ["weapon critical"] = "critical",
    ["major savagery"] = "critical",
    ["increase armor"] = "armor",
    ["armor"] = "armor",
    ["lower armor"] = "fracture",
    ["fracture"] = "fracture",
    ["increase spell resist"] = "spell resistance",
    ["spell resist"] = "spell resistance",
    ["spell resistance"] = "spell resistance",
    ["lower spell resist"] = "breach",
    ["breach"] = "breach",
    ["unstoppable"] = "unstoppable",
    ["immovability"] = "unstoppable",
    ["entrapped"] = "entrapment",
    ["entrapment"] = "entrapment",
    ["stun"] = "entrapment",
    ["speed"] = "speed",
    ["hindrance"] = "hindrance",
    ["reduce speed"] = "hindrance",
    ["invisible"] = "invisible",
    ["invisibility"] = "invisible",
    ["detection"] = "detection",
    ["lingering health"] = "lingering health",
    ["sustained restore health"] = "lingering health",
    ["creeping ravage health"] = "creeping ravage health",
    ["gradual ravage health"] = "creeping ravage health",
    ["vitality"] = "vitality",
    ["defile"] = "defiling",
    ["defiling"] = "defiling",
    ["heroism"] = "heroism",
    ["timidity"] = "timidity",
    ["protection"] = "protection",
    ["vulnerability"] = "vulnerability",
    ["cowardice"] = "cowardice",
    ["lower weapon power"] = "cowardice",
    ["lower spell power"] = "cowardice",
    ["maim"] = "cowardice",
    ["enervation"] = "enervation",
    ["lower weapon crit"] = "uncertainty",
    ["lower spell crit"] = "uncertainty",
    ["uncertainty"] = "uncertainty",
    ["damage shield"] = "damage shield",
    ["mending"] = "mending",
    ["force"] = "force",
    ["vexation"] = "vexation",
    ["heal absorption"] = "heal absorption",
}

-- Complete 38-reagent scarcity weights
local REAGENT_SCARCITY_WEIGHT = {
    ["columbine"] = 6.0,
    ["lady's smock"] = 5.0,
    ["corn flower"] = 4.5,
    ["nirnroot"] = 4.5,
    ["namira's rot"] = 4.0,
    ["water hyacinth"] = 3.5,
    ["dragonthorn"] = 3.0,
    ["blessed thistle"] = 3.0,
    ["butterfly wing"] = 2.5,
    ["scrib jelly"] = 2.5,
    ["wormwood"] = 2.5,
    ["bugloss"] = 2.0,
    ["mountain flower"] = 2.0,
    ["nightshade"] = 2.0,
    ["violet coprinus"] = 2.0,
    ["fleshfly larva"] = 1.5,
    ["emetic russula"] = 1.5,
    ["blue entoloma"] = 1.0,
    ["white cap"] = 1.0,
    ["imp stool"] = 1.0,
    ["stinkhorn"] = 1.2,
    ["luminous russula"] = 1.0,
    ["mudcrab chitin"] = 1.8,
    ["beetle scuttle"] = 1.8,
    ["spider egg"] = 1.0,
    ["torchbug thorax"] = 1.2,
    ["dragon's blood"] = 5.5,
    ["dragon's bile"] = 5.5,
    ["dragon rheum"] = 6.5,
    ["clam gall"] = 4.5,
    ["powdered mother of pearl"] = 5.5,
    ["cultivated cryptpods"] = 6.0,
    ["vile coagulant"] = 5.5,
    ["daedra-blood maggots"] = 6.0,
    ["fossilized verminous bones"] = 6.5,
    ["winter's grave tongue"] = 5.0,
    ["chaurus egg"] = 2.0,
    ["crimson nirnroot"] = 5.5,
}

-- Fallback economy tier table (estimated gold per unit) for all 38 reagents
-- Used when neither TamrielTradeCentrePrice nor MasterMerchant returns live pricing
local REAGENT_GOLD_TIER = {
    ["spider egg"] = 18,
    ["white cap"] = 20,
    ["blue entoloma"] = 22,
    ["luminous russula"] = 24,
    ["imp stool"] = 25,
    ["stinkhorn"] = 28,
    ["torchbug thorax"] = 30,
    ["fleshfly larva"] = 32,
    ["emetic russula"] = 35,
    ["chaurus egg"] = 40,
    ["nightshade"] = 48,
    ["violet coprinus"] = 52,
    ["mountain flower"] = 55,
    ["bugloss"] = 58,
    ["mudcrab chitin"] = 60,
    ["beetle scuttle"] = 62,
    ["wormwood"] = 65,
    ["scrib jelly"] = 70,
    ["butterfly wing"] = 75,
    ["blessed thistle"] = 85,
    ["dragonthorn"] = 90,
    ["water hyacinth"] = 110,
    ["namira's rot"] = 125,
    ["nirnroot"] = 140,
    ["corn flower"] = 195,
    ["lady's smock"] = 220,
    ["columbine"] = 360,
    ["clam gall"] = 210,
    ["winter's grave tongue"] = 260,
    ["crimson nirnroot"] = 300,
    ["vile coagulant"] = 310,
    ["dragon's blood"] = 320,
    ["dragon's bile"] = 340,
    ["powdered mother of pearl"] = 350,
    ["cultivated cryptpods"] = 420,
    ["daedra-blood maggots"] = 440,
    ["fossilized verminous bones"] = 480,
    ["dragon rheum"] = 550,
}

-- Solvent Proficiency rank requirements (1..8) matching ESO crafting tiers
local POTION_SOLVENT_TIERS = {
    { name = "lorkhan's tears", reqRank = 8, levelLabel = "CP 150" },
    { name = "star dew", reqRank = 7, levelLabel = "CP 100" },
    { name = "cloud mist", reqRank = 6, levelLabel = "CP 50" },
    { name = "purified water", reqRank = 5, levelLabel = "CP 10" },
    { name = "filtered water", reqRank = 4, levelLabel = "Lvl 40" },
    { name = "cleansed water", reqRank = 3, levelLabel = "Lvl 30" },
    { name = "pristine water", reqRank = 2, levelLabel = "Lvl 20" },
    { name = "clear water", reqRank = 1, levelLabel = "Lvl 10" },
    { name = "natural water", reqRank = 1, levelLabel = "Lvl 3" },
}

local POISON_SOLVENT_TIERS = {
    { name = "alkahest", reqRank = 8, levelLabel = "CP 150" },
    { name = "night-oil", reqRank = 7, levelLabel = "CP 100" },
    { name = "tarblack", reqRank = 6, levelLabel = "CP 50" },
    { name = "pitch-bile", reqRank = 5, levelLabel = "CP 10" },
    { name = "terebinthine", reqRank = 4, levelLabel = "Lvl 40" },
    { name = "gall", reqRank = 3, levelLabel = "Lvl 30" },
    { name = "slime", reqRank = 2, levelLabel = "Lvl 20" },
    { name = "ichor", reqRank = 1, levelLabel = "Lvl 10" },
    { name = "grease", reqRank = 1, levelLabel = "Lvl 3" },
}

local SOLVENT_RANK_BY_NAME = {}
for _, t in ipairs(POTION_SOLVENT_TIERS) do SOLVENT_RANK_BY_NAME[t.name] = t.reqRank end
for _, t in ipairs(POISON_SOLVENT_TIERS) do SOLVENT_RANK_BY_NAME[t.name] = t.reqRank end

-- Alchemy skill rank milestones where player can spend a skill point in Solvent Proficiency
local SOLVENT_MILESTONES = {
    { alchemyRank = 10, reqProfRank = 2, label = "Pristine Water / Slime (Lvl 20)" },
    { alchemyRank = 20, reqProfRank = 3, label = "Cleansed Water / Gall (Lvl 30)" },
    { alchemyRank = 30, reqProfRank = 4, label = "Filtered Water / Terebinthine (Lvl 40)" },
    { alchemyRank = 40, reqProfRank = 5, label = "Purified Water / Pitch-Bile (CP 10)" },
}

local COMBO_MODES = {
    { id = "scarcity", label = "Combo Mode: Save Rare", shortLabel = "Save Rare" },
    { id = "maxstack", label = "Combo Mode: Most Stock", shortLabel = "Most Stock" },
    { id = "cheapest", label = "Combo Mode: Cheapest", shortLabel = "Cheapest" },
}

local ROLE_PRESETS = {
    { id = "all", label = "Role: All", matchNames = nil, dupWarn = nil },
    {
        id = "healer_hm",
        label = "Vet HM Heal",
        matchNames = {
            "Essence of Heroism (Mag/Stam) (3-Reag)",
            "Essence of Heroism + Lingering (3-Reag)",
            "Essence of Heroism + Mending (3-Reag)",
            "Essence of Tank Sustain + Shield (3-Reag)",
            "Essence of Tri-Restoration",
            "Essence of Mending",
            "Essence of Damage Shield",
        },
        dupWarn = "Tip: Coordinate Major Mending & Minor Heroism with group sets.",
    },
    {
        id = "support",
        label = "Trial Supp",
        matchNames = {
            "Essence of Heroism (Mag/Stam) (3-Reag)",
            "Essence of Heroism + Force (3-Reag)",
            "Essence of Heroism + Damage Shield (3-Reag)",
            "Essence of Tri-Restoration",
            "Essence of Protection",
            "Essence of Immovability",
        },
        dupWarn = "Tip: Coordinate Minor Heroism & Major Force uptimes with tanks/healers.",
    },
    {
        id = "dps",
        label = "Raid DPS",
        matchNames = {
            "Essence of Spell Power (3-Reag)",
            "Essence of Weapon Power (3-Reag)",
            "Essence of Heroism + Force (3-Reag)",
            "Essence of Force + Magicka (3-Reag)",
            "Essence of Force + Stamina (3-Reag)",
            "Double Damage Health Poison IX (3-Reag)",
            "Essence of Force",
        },
        dupWarn = "Warning: Major Brutality/Savagery or Major Force may overlap skills/sets.",
    },
    {
        id = "pvp",
        label = "PvP",
        matchNames = {
            "Essence of Unstoppable + Magicka (3-Reag)",
            "Essence of Unstoppable + Stamina (3-Reag)",
            "Essence of Tri-Stat + Unstoppable (3-Reag)",
            "Escapist's Drain Poison IX (3-Reag)",
            "Anti-Heal U51 Poison IX (3-Reag)",
            "Essence of Detection",
            "Essence of Invisibility",
        },
        dupWarn = "PvP note: Anti-Heal combines Vexation, Defiling, and Heal Absorption.",
    },
    {
        id = "writs",
        label = "Writs",
        matchNames = {
            "Essence of Health",
            "Essence of Magicka",
            "Essence of Stamina",
            "Essence of Ravage Health",
            "Damage Health Poison IX",
            "Essence of Tri-Restoration",
            "Double Damage Health Poison IX (3-Reag)",
        },
        dupWarn = nil,
    },
}

-- Update 51 recipe catalog. /kosalch selftest checks every combo against the trait table.
local U51_CATALOG = {
    -- Meta 3-Reagent Potions
    {
        name = "Essence of Spell Power (3-Reag)",
        kind = "potion",
        effect = "Restore Magicka + Major Brutality + Major Savagery (U51)",
        baseDuration = 47.6,
        requiredTraits = { "restore magicka", "increase power", "critical" },
        combos = {
            "Corn Flower + Lady's Smock + Dragonthorn",
        },
    },
    {
        name = "Essence of Weapon Power (3-Reag)",
        kind = "potion",
        effect = "Restore Stamina + Major Brutality + Major Savagery (U51)",
        baseDuration = 47.6,
        requiredTraits = { "restore stamina", "increase power", "critical" },
        combos = {
            "Blessed Thistle + Dragonthorn + Water Hyacinth",
            "Blessed Thistle + Dragonthorn + Wormwood",
            "Blessed Thistle + Dragonthorn + Lady's Smock",
        },
    },
    {
        name = "Essence of Heroism (Mag/Stam) (3-Reag)",
        kind = "potion",
        effect = "Minor Heroism + Restore Magicka + Restore Stamina",
        baseDuration = 47.6,
        requiredTraits = { "heroism", "restore magicka", "restore stamina" },
        combos = {
            "Columbine + Dragon's Blood + Dragon Rheum",
            "Columbine + Dragon Rheum + Fossilized Verminous Bones",
        },
    },
    {
        name = "Essence of Heroism + Lingering (3-Reag)",
        kind = "potion",
        effect = "Minor Heroism + Lingering Health + Bonus Effect",
        baseDuration = 47.6,
        requiredTraits = { "heroism", "lingering health" },
        combos = {
            "Butterfly Wing + Dragon's Blood + Cultivated Cryptpods",
            "Butterfly Wing + Dragon's Blood + Fossilized Verminous Bones",
            "Scrib Jelly + Dragon's Blood + Dragon Rheum",
        },
    },
    {
        name = "Essence of Heroism + Force (3-Reag)",
        kind = "potion",
        effect = "Minor Heroism + Major Force (+Crit Damage)",
        baseDuration = 47.6,
        requiredTraits = { "heroism", "force" },
        combos = {
            "Lady's Smock + Dragon's Blood + Fossilized Verminous Bones",
            "Lady's Smock + Cultivated Cryptpods + Fossilized Verminous Bones",
            "Lady's Smock + Dragon's Bile + Fossilized Verminous Bones",
        },
    },
    {
        name = "Essence of Heroism + Mending (3-Reag)",
        kind = "potion",
        effect = "Minor Heroism + Major Mending (+Healing Done)",
        baseDuration = 47.6,
        requiredTraits = { "heroism", "mending" },
        combos = {
            "Bugloss + Dragon Rheum + Cultivated Cryptpods",
            "Dragon Rheum + Powdered Mother of Pearl + Cultivated Cryptpods",
            "Dragon's Bile + Powdered Mother of Pearl + Cultivated Cryptpods",
        },
    },
    {
        name = "Essence of Heroism + Damage Shield (3-Reag)",
        kind = "potion",
        effect = "Minor Heroism + Damage Shield",
        baseDuration = 47.6,
        requiredTraits = { "heroism", "damage shield" },
        combos = {
            "Butterfly Wing + Dragon's Bile + Cultivated Cryptpods",
            "Butterfly Wing + Dragon's Blood + Cultivated Cryptpods",
            "Spider Egg + Dragon's Bile + Cultivated Cryptpods",
        },
    },
    {
        name = "Essence of Tri-Restoration",
        kind = "potion",
        effect = "Restore Health + Restore Magicka + Restore Stamina",
        baseDuration = 47.6,
        requiredTraits = { "restore health", "restore magicka", "restore stamina" },
        combos = {
            "Columbine + Bugloss + Mountain Flower",
            "Columbine + Bugloss + Blessed Thistle",
            "Columbine + Bugloss + Dragon's Blood",
            "Columbine + Bugloss + Fossilized Verminous Bones",
        },
    },
    {
        name = "Essence of Tri-Stat + Unstoppable (3-Reag)",
        kind = "potion",
        effect = "Restore Health + Restore Magicka + Unstoppable",
        baseDuration = 36.6,
        requiredTraits = { "restore health", "restore magicka", "unstoppable" },
        combos = {
            "Columbine + Bugloss + Wormwood",
            "Columbine + Namira's Rot + Bugloss",
        },
    },
    {
        name = "Essence of Unstoppable + Magicka (3-Reag)",
        kind = "potion",
        effect = "Unstoppable + Restore Magicka + Bonus Effect",
        baseDuration = 9.2,
        requiredTraits = { "unstoppable", "restore magicka" },
        combos = {
            "Columbine + Lady's Smock + Namira's Rot",
            "Columbine + Corn Flower + Wormwood",
            "Columbine + Bugloss + Wormwood",
        },
    },
    {
        name = "Essence of Unstoppable + Stamina (3-Reag)",
        kind = "potion",
        effect = "Unstoppable + Restore Stamina + Bonus Effect",
        baseDuration = 9.2,
        requiredTraits = { "unstoppable", "restore stamina" },
        combos = {
            "Columbine + Blessed Thistle + Namira's Rot",
            "Columbine + Dragonthorn + Namira's Rot",
            "Columbine + Dragonthorn + Wormwood",
        },
    },
    {
        name = "Essence of Tank Sustain + Shield (3-Reag)",
        kind = "potion",
        effect = "Damage Shield + Major Mending + Bonus Effect",
        baseDuration = 47.6,
        requiredTraits = { "damage shield", "mending" },
        combos = {
            "Bugloss + Butterfly Wing + Cultivated Cryptpods",
            "Butterfly Wing + Powdered Mother of Pearl + Cultivated Cryptpods",
            "Water Hyacinth + Bugloss + Cultivated Cryptpods",
        },
    },
    {
        name = "Essence of Force + Magicka (3-Reag)",
        kind = "potion",
        effect = "Major Force + Restore Magicka + Bonus Effect",
        baseDuration = 47.6,
        requiredTraits = { "force", "restore magicka" },
        combos = {
            "Columbine + Lady's Smock + Crimson Nirnroot",
            "Lady's Smock + Bugloss + Crimson Nirnroot",
            "Lady's Smock + Corn Flower + Fossilized Verminous Bones",
        },
    },
    {
        name = "Essence of Force + Stamina (3-Reag)",
        kind = "potion",
        effect = "Major Force + Restore Stamina + Bonus Effect",
        baseDuration = 47.6,
        requiredTraits = { "force", "restore stamina" },
        combos = {
            "Columbine + Fossilized Verminous Bones + Crimson Nirnroot",
            "Lady's Smock + Dragonthorn + Fossilized Verminous Bones",
            "Lady's Smock + Dragon's Blood + Fossilized Verminous Bones",
        },
    },
    -- Meta 3-Reagent Poisons
    {
        name = "Double Damage Health Poison IX (3-Reag)",
        kind = "poison",
        effect = "Ravage Health + Creeping Ravage Health",
        baseDuration = 9.0,
        requiredTraits = { "ravage health", "creeping ravage health" },
        combos = {
            "Nightshade + Fleshfly Larva + Emetic Russula",
            "Nightshade + Fleshfly Larva + Stinkhorn",
            "Corn Flower + Nightshade + Fleshfly Larva",
        },
    },
    {
        name = "Escapist's Drain Poison IX (3-Reag)",
        kind = "poison",
        effect = "Unstoppable + Hindrance (PvP Escape)",
        baseDuration = 9.0,
        requiredTraits = { "unstoppable", "hindrance" },
        combos = {
            "Columbine + Wormwood + Clam Gall",
            "Columbine + Wormwood + Spider Egg",
            "Columbine + Wormwood + Luminous Russula",
        },
    },
    {
        name = "Anti-Heal U51 Poison IX (3-Reag)",
        kind = "poison",
        effect = "Vexation + Defiling + Heal Absorption (PvP)",
        baseDuration = 9.0,
        requiredTraits = { "vexation", "defiling", "heal absorption" },
        combos = {
            "Daedra-Blood Maggots + Winter's Grave Tongue + Chaurus Egg",
            "Scrib Jelly + Daedra-Blood Maggots + Winter's Grave Tongue",
        },
    },
    -- Core 2-Reagent Potions (Writs & Utility)
    {
        name = "Essence of Health",
        kind = "potion",
        effect = "Restore Health + Major Fortitude",
        baseDuration = 47.6,
        requiredTraits = { "restore health" },
        combos = {
            "Bugloss + Mountain Flower",
            "Bugloss + Butterfly Wing",
            "Columbine + Bugloss",
            "Columbine + Mountain Flower",
        },
    },
    {
        name = "Essence of Magicka",
        kind = "potion",
        effect = "Restore Magicka + Major Intellect",
        baseDuration = 47.6,
        requiredTraits = { "restore magicka" },
        combos = {
            "Corn Flower + Lady's Smock",
            "Lady's Smock + Bugloss",
            "Bugloss + Dragon Rheum",
            "Columbine + Bugloss",
        },
    },
    {
        name = "Essence of Stamina",
        kind = "potion",
        effect = "Restore Stamina + Major Endurance",
        baseDuration = 47.6,
        requiredTraits = { "restore stamina" },
        combos = {
            "Blessed Thistle + Mountain Flower",
            "Dragonthorn + Mountain Flower",
            "Blessed Thistle + Dragonthorn",
            "Columbine + Mountain Flower",
        },
    },
    {
        name = "Essence of Lingering Health",
        kind = "potion",
        effect = "Lingering Health (Heal over Time)",
        baseDuration = 12.8,
        requiredTraits = { "lingering health" },
        combos = {
            "Butterfly Wing + Scrib Jelly",
            "Butterfly Wing + Dragon's Blood",
            "Scrib Jelly + Dragon's Blood",
        },
    },
    {
        name = "Essence of Heroism",
        kind = "potion",
        effect = "Minor Heroism (Ultimate Generation)",
        baseDuration = 47.6,
        requiredTraits = { "heroism" },
        combos = {
            "Dragon's Blood + Fossilized Verminous Bones",
            "Cultivated Cryptpods + Fossilized Verminous Bones",
            "Dragon Rheum + Cultivated Cryptpods",
            "Dragon's Blood + Dragon Rheum",
        },
    },
    {
        name = "Essence of Force",
        kind = "potion",
        effect = "Major Force (+Critical Damage)",
        baseDuration = 47.6,
        requiredTraits = { "force" },
        combos = {
            "Lady's Smock + Fossilized Verminous Bones",
            "Lady's Smock + Crimson Nirnroot",
            "Fossilized Verminous Bones + Crimson Nirnroot",
            "Lady's Smock + Stinkhorn",
        },
    },
    {
        name = "Essence of Power",
        kind = "potion",
        effect = "Major Brutality (+20% Weapon & Spell Damage)",
        baseDuration = 47.6,
        requiredTraits = { "increase power" },
        combos = {
            "Blessed Thistle + Dragonthorn",
            "Blessed Thistle + Corn Flower",
            "Corn Flower + Dragonthorn",
            "Blessed Thistle + Cultivated Cryptpods",
        },
    },
    {
        name = "Essence of Critical",
        kind = "potion",
        effect = "Major Savagery (+Weapon & Spell Critical)",
        baseDuration = 47.6,
        requiredTraits = { "critical" },
        combos = {
            "Dragonthorn + Water Hyacinth",
            "Lady's Smock + Water Hyacinth",
            "Lady's Smock + Dragonthorn",
        },
    },
    {
        name = "Essence of Damage Shield",
        kind = "potion",
        effect = "Damage Shield (Absorbs Damage)",
        baseDuration = 47.6,
        requiredTraits = { "damage shield" },
        combos = {
            "Water Hyacinth + Butterfly Wing",
            "Butterfly Wing + Spider Egg",
            "Butterfly Wing + Cultivated Cryptpods",
            "Water Hyacinth + Spider Egg",
        },
    },
    {
        name = "Essence of Mending",
        kind = "potion",
        effect = "Major Mending (+Healing Done)",
        baseDuration = 12.1,
        searchAliases = { "Major Mending", "Mending" },
        requiredTraits = { "mending" },
        combos = {
            "Bugloss + Torchbug Thorax",
            "Bugloss + Powdered Mother of Pearl",
            "Bugloss + Cultivated Cryptpods",
            "Powdered Mother of Pearl + Torchbug Thorax",
        },
    },
    {
        name = "Essence of Mending + Health + Magicka (3-Reag)",
        kind = "potion",
        effect = "Major Mending + Restore Health + Restore Magicka",
        baseDuration = 47.6,
        searchAliases = { "Major Mending", "Mending", "Essence of Mending" },
        requiredTraits = { "mending", "restore health", "restore magicka" },
        combos = {
            "Bugloss + Columbine + Powdered Mother of Pearl",
            "Bugloss + Columbine + Torchbug Thorax",
            "Bugloss + Columbine + Cultivated Cryptpods",
        },
    },
    {
        name = "Essence of Heal Absorption",
        kind = "potion",
        effect = "Heal Absorption",
        baseDuration = 12.0,
        requiredTraits = { "heal absorption" },
        combos = {
            "Blessed Thistle + Blue Entoloma",
            "Nirnroot + Blue Entoloma",
            "Blessed Thistle + Winter's Grave Tongue",
        },
    },
    {
        name = "Essence of Vitality",
        kind = "potion",
        effect = "Major Vitality (+Healing Received)",
        baseDuration = 12.1,
        requiredTraits = { "vitality" },
        combos = {
            "Beetle Scuttle + Powdered Mother of Pearl",
            "Beetle Scuttle + Butterfly Wing",
            "Butterfly Wing + Powdered Mother of Pearl",
            "Beetle Scuttle + Dragon's Bile",
        },
    },
    {
        name = "Essence of Protection",
        kind = "potion",
        effect = "Major Protection (-Damage Taken)",
        baseDuration = 12.1,
        requiredTraits = { "protection" },
        combos = {
            "Mudcrab Chitin + Beetle Scuttle",
            "Beetle Scuttle + Powdered Mother of Pearl",
            "Mudcrab Chitin + Powdered Mother of Pearl",
            "Nightshade + Mudcrab Chitin",
        },
    },
    {
        name = "Essence of Armor",
        kind = "potion",
        effect = "Increase Armor (Physical Resistance)",
        baseDuration = 47.6,
        requiredTraits = { "armor" },
        combos = {
            "Mudcrab Chitin + Beetle Scuttle",
            "Mountain Flower + Imp Stool",
            "Imp Stool + Beetle Scuttle",
            "Mountain Flower + Mudcrab Chitin",
        },
    },
    {
        name = "Essence of Spell Resistance",
        kind = "potion",
        effect = "Increase Spell Resistance",
        baseDuration = 47.6,
        requiredTraits = { "spell resistance" },
        combos = {
            "Bugloss + Mudcrab Chitin",
            "Bugloss + White Cap",
            "Bugloss + Clam Gall",
            "Mudcrab Chitin + Clam Gall",
        },
    },
    {
        name = "Essence of Immovability",
        kind = "potion",
        effect = "Unstoppable (CC & Knockback Immunity)",
        baseDuration = 9.2,
        requiredTraits = { "unstoppable" },
        combos = {
            "Columbine + Namira's Rot",
            "Columbine + Wormwood",
            "Namira's Rot + Wormwood",
        },
    },
    {
        name = "Essence of Speed",
        kind = "potion",
        effect = "Major Expedition (+30% Movement Speed)",
        baseDuration = 12.1,
        requiredTraits = { "speed" },
        combos = {
            "Blessed Thistle + Namira's Rot",
            "Blessed Thistle + Scrib Jelly",
            "Namira's Rot + Scrib Jelly",
            "Blessed Thistle + Powdered Mother of Pearl",
        },
    },
    {
        name = "Essence of Invisibility",
        kind = "potion",
        effect = "Vanish (Invisibility)",
        baseDuration = 9.2,
        requiredTraits = { "invisible" },
        combos = {
            "Blue Entoloma + Spider Egg",
            "Nirnroot + Blue Entoloma",
            "Namira's Rot + Spider Egg",
            "Namira's Rot + Blue Entoloma",
        },
    },
    {
        name = "Essence of Detection",
        kind = "potion",
        effect = "Detection (Reveal Stealth)",
        baseDuration = 18.5,
        requiredTraits = { "detection" },
        combos = {
            "Corn Flower + White Cap",
            "Corn Flower + Wormwood",
            "White Cap + Torchbug Thorax",
            "Corn Flower + Chaurus Egg",
        },
    },
    {
        name = "Essence of Vexation",
        kind = "potion",
        effect = "Vexation (-Healing Done)",
        baseDuration = 15.4,
        requiredTraits = { "vexation" },
        combos = {
            "Scrib Jelly + Chaurus Egg",
            "Scrib Jelly + Winter's Grave Tongue",
            "Winter's Grave Tongue + Chaurus Egg",
        },
    },
    {
        name = "Essence of Ravage Health",
        kind = "potion",
        effect = "Ravage Health (Poison Damage)",
        baseDuration = 12.8,
        requiredTraits = { "ravage health" },
        combos = {
            "Nightshade + Emetic Russula",
            "Nightshade + Nirnroot",
            "Corn Flower + Violet Coprinus",
            "Emetic Russula + Stinkhorn",
        },
    },
    {
        name = "Essence of Ravage Magicka",
        kind = "potion",
        effect = "Ravage Magicka (Drain & Cost Increase)",
        baseDuration = 12.8,
        requiredTraits = { "ravage magicka" },
        combos = {
            "Violet Coprinus + Emetic Russula",
            "Blue Entoloma + White Cap",
            "Blue Entoloma + Emetic Russula",
            "White Cap + Chaurus Egg",
        },
    },
    {
        name = "Essence of Ravage Stamina",
        kind = "potion",
        effect = "Ravage Stamina (Drain & Cost Increase)",
        baseDuration = 12.8,
        requiredTraits = { "ravage stamina" },
        combos = {
            "Emetic Russula + Imp Stool",
            "Imp Stool + Luminous Russula",
            "Emetic Russula + Stinkhorn",
            "Fleshfly Larva + Imp Stool",
        },
    },
    {
        name = "Essence of Cowardice",
        kind = "potion",
        effect = "Minor Cowardice (-Weapon & Spell Damage)",
        baseDuration = 47.6,
        requiredTraits = { "cowardice" },
        combos = {
            "Mountain Flower + Imp Stool",
            "Mountain Flower + Luminous Russula",
            "Imp Stool + Luminous Russula",
            "Imp Stool + Daedra-Blood Maggots",
        },
    },
    {
        name = "Essence of Breach",
        kind = "potion",
        effect = "Minor Breach (-Spell Resistance)",
        baseDuration = 47.6,
        requiredTraits = { "breach" },
        combos = {
            "Lady's Smock + Violet Coprinus",
            "Lady's Smock + Beetle Scuttle",
            "Beetle Scuttle + Winter's Grave Tongue",
        },
    },
    {
        name = "Essence of Fracture",
        kind = "potion",
        effect = "Minor Fracture (-Physical Resistance)",
        baseDuration = 47.6,
        requiredTraits = { "fracture" },
        combos = {
            "Dragonthorn + Stinkhorn",
            "Dragonthorn + Torchbug Thorax",
            "Stinkhorn + Torchbug Thorax",
        },
    },
    {
        name = "Essence of Enervation",
        kind = "potion",
        effect = "Minor Enervation (Force Counter)",
        baseDuration = 12.8,
        requiredTraits = { "enervation" },
        combos = {
            "White Cap + Imp Stool",
            "Imp Stool + Namira's Rot",
            "White Cap + Namira's Rot",
        },
    },
    {
        name = "Essence of Entrapment",
        kind = "potion",
        effect = "Entrapment (Immobilize / Snare)",
        baseDuration = 9.2,
        requiredTraits = { "entrapment" },
        combos = {
            "Water Hyacinth + Emetic Russula",
            "Emetic Russula + Daedra-Blood Maggots",
            "Water Hyacinth + Daedra-Blood Maggots",
        },
    },
    {
        name = "Essence of Hindrance",
        kind = "potion",
        effect = "Hindrance (-Movement Speed)",
        baseDuration = 12.8,
        requiredTraits = { "hindrance" },
        combos = {
            "Luminous Russula + Spider Egg",
            "Spider Egg + Clam Gall",
            "Luminous Russula + Clam Gall",
            "Wormwood + Spider Egg",
        },
    },
    {
        name = "Essence of Vulnerability",
        kind = "potion",
        effect = "Minor Vulnerability (+Damage Taken)",
        baseDuration = 12.0,
        requiredTraits = { "vulnerability" },
        combos = {
            "Fleshfly Larva + Clam Gall",
            "Dragon's Bile + Clam Gall",
            "Fleshfly Larva + Dragon's Bile",
        },
    },
    {
        name = "Essence of Uncertainty",
        kind = "potion",
        effect = "Uncertainty (-Critical Rating)",
        baseDuration = 12.8,
        requiredTraits = { "uncertainty" },
        combos = {
            "Nirnroot + Torchbug Thorax",
            "Nirnroot + Dragon Rheum",
            "Torchbug Thorax + Dragon Rheum",
        },
    },
    -- Core 2-Reagent Poisons (Writs & Utility)
    {
        name = "Vexation Poison IX",
        kind = "poison",
        effect = "Minor Vexation on Hit (-Healing Done)",
        baseDuration = 9.0,
        requiredTraits = { "vexation" },
        combos = {
            "Scrib Jelly + Chaurus Egg",
            "Scrib Jelly + Winter's Grave Tongue",
            "Winter's Grave Tongue + Chaurus Egg",
        },
    },
    {
        name = "Heal Absorption Poison IX",
        kind = "poison",
        effect = "Heal Absorption on Hit",
        baseDuration = 9.0,
        requiredTraits = { "heal absorption" },
        combos = {
            "Daedra-Blood Maggots + Winter's Grave Tongue",
            "Nirnroot + Blue Entoloma",
            "Blessed Thistle + Blue Entoloma",
        },
    },
    {
        name = "Defile Poison IX",
        kind = "poison",
        effect = "Minor Defile on Hit (-Healing Received)",
        baseDuration = 9.0,
        requiredTraits = { "defiling" },
        combos = {
            "Clam Gall + Daedra-Blood Maggots",
            "Clam Gall + Dragon's Blood",
            "Mudcrab Chitin + Clam Gall",
            "Nightshade + Mudcrab Chitin",
            "Daedra-Blood Maggots + Winter's Grave Tongue",
        },
    },
    {
        name = "Fracture Poison IX",
        kind = "poison",
        effect = "Minor Fracture on Hit (-Physical Resistance)",
        baseDuration = 9.0,
        requiredTraits = { "fracture" },
        combos = {
            "Dragonthorn + Stinkhorn",
            "Dragonthorn + Torchbug Thorax",
            "Stinkhorn + Torchbug Thorax",
        },
    },
    {
        name = "Damage Magicka Poison IX",
        kind = "poison",
        effect = "Ravage Magicka on Hit",
        baseDuration = 9.0,
        requiredTraits = { "ravage magicka" },
        searchAliases = { "Ravage Magicka Poison IX", "ravage magicka", "damage magicka", "magicka" },
        combos = {
            "Violet Coprinus + Emetic Russula",
            "Blue Entoloma + White Cap",
            "White Cap + Chaurus Egg",
        },
    },
    {
        name = "Cowardice Poison IX",
        kind = "poison",
        effect = "Minor Cowardice on Hit",
        baseDuration = 9.0,
        requiredTraits = { "cowardice" },
        combos = {
            "Daedra-Blood Maggots + Imp Stool",
            "Daedra-Blood Maggots + Luminous Russula",
            "Mountain Flower + Imp Stool",
            "Mountain Flower + Luminous Russula",
            "Imp Stool + Luminous Russula",
        },
    },
    {
        name = "Entrapment Poison IX",
        kind = "poison",
        effect = "Entrapment on Hit (Immobilize / Snare)",
        baseDuration = 9.0,
        requiredTraits = { "entrapment" },
        combos = {
            "Water Hyacinth + Emetic Russula",
            "Emetic Russula + Daedra-Blood Maggots",
            "Water Hyacinth + Daedra-Blood Maggots",
        },
    },
    {
        name = "Damage Health Poison IX",
        kind = "poison",
        searchAliases = { "Ravage Health Poison IX" },
        effect = "Ravage Health on Hit",
        baseDuration = 9.0,
        requiredTraits = { "ravage health" },
        combos = {
            "Nightshade + Emetic Russula",
            "Nightshade + Nirnroot",
            "Corn Flower + Violet Coprinus",
            "Emetic Russula + Stinkhorn",
        },
    },
    {
        name = "Drain Health Poison IX",
        kind = "poison",
        effect = "Drains Health from the target and restores yours",
        baseDuration = 9.0,
        requiredTraits = { "restore health" },
        combos = {
            "Water Hyacinth + Mountain Flower",
            "Bugloss + Mountain Flower",
            "Bugloss + Butterfly Wing",
        },
    },
    {
        name = "Damage Stamina Poison IX",
        kind = "poison",
        searchAliases = { "Ravage Stamina Poison IX" },
        effect = "Ravage Stamina on Hit",
        baseDuration = 9.0,
        requiredTraits = { "ravage stamina" },
        combos = {
            "Emetic Russula + Imp Stool",
            "Imp Stool + Luminous Russula",
            "Fleshfly Larva + Imp Stool",
        },
    },
    {
        name = "Enervation Poison IX",
        kind = "poison",
        effect = "Minor Enervation on Hit (Force Counter)",
        baseDuration = 9.0,
        requiredTraits = { "enervation" },
        combos = {
            "White Cap + Imp Stool",
            "Imp Stool + Namira's Rot",
            "White Cap + Namira's Rot",
        },
    },
    {
        name = "Vulnerability Poison IX",
        kind = "poison",
        effect = "Minor Vulnerability on Hit (+Damage Taken)",
        baseDuration = 9.0,
        requiredTraits = { "vulnerability" },
        combos = {
            "Fleshfly Larva + Clam Gall",
            "Dragon's Bile + Clam Gall",
            "Fleshfly Larva + Dragon's Bile",
        },
    },
    {
        name = "Uncertainty Poison IX",
        kind = "poison",
        effect = "Uncertainty on Hit (-Critical Rating)",
        baseDuration = 9.0,
        requiredTraits = { "uncertainty" },
        combos = {
            "Nirnroot + Torchbug Thorax",
            "Nirnroot + Dragon Rheum",
            "Torchbug Thorax + Dragon Rheum",
        },
    },
    {
        name = "Essence of Creeping Ravage Health",
        kind = "potion",
        effect = "Creeping Ravage Health (Gradual Damage)",
        baseDuration = 12.8,
        requiredTraits = { "creeping ravage health" },
        combos = {
            "Crimson Nirnroot + Fleshfly Larva",
            "Crimson Nirnroot + Nightshade",
            "Fleshfly Larva + Nightshade",
        },
    },
    {
        name = "Essence of Defiling",
        kind = "potion",
        effect = "Minor Defile (-Healing Received)",
        baseDuration = 12.1,
        requiredTraits = { "defiling" },
        combos = {
            "Clam Gall + Daedra-Blood Maggots",
            "Clam Gall + Dragon's Blood",
            "Clam Gall + Nightshade",
            "Clam Gall + Winter's Grave Tongue",
        },
    },
    {
        name = "Essence of Timidity",
        kind = "potion",
        effect = "Minor Timidity (Ultimate Drain)",
        baseDuration = 12.1,
        requiredTraits = { "timidity" },
        combos = {
            "Chaurus Egg + Crimson Nirnroot",
            "Chaurus Egg + Vile Coagulant",
            "Crimson Nirnroot + Vile Coagulant",
        },
    },
    {
        name = "Essence of Mending + Heroism + Magicka (3-Reag)",
        kind = "potion",
        effect = "Major Mending + Minor Heroism + Restore Magicka",
        baseDuration = 12.1,
        searchAliases = { "Major Mending", "Mending" },
        requiredTraits = { "mending", "heroism", "restore magicka" },
        combos = {
            "Bugloss + Cultivated Cryptpods + Dragon Rheum",
        },
    },
    {
        name = "Essence of Mending + Heroism + Vitality (3-Reag)",
        kind = "potion",
        effect = "Major Mending + Minor Heroism + Major Vitality",
        baseDuration = 12.1,
        searchAliases = { "Major Mending", "Mending" },
        requiredTraits = { "mending", "heroism", "vitality" },
        combos = {
            "Cultivated Cryptpods + Dragon's Bile + Powdered Mother of Pearl",
        },
    },
    {
        name = "Essence of Mending + Shield + Health (3-Reag)",
        kind = "potion",
        effect = "Major Mending + Damage Shield + Restore Health",
        baseDuration = 12.1,
        searchAliases = { "Major Mending", "Mending" },
        requiredTraits = { "mending", "damage shield", "restore health" },
        combos = {
            "Bugloss + Butterfly Wing + Cultivated Cryptpods",
            "Bugloss + Cultivated Cryptpods + Water Hyacinth",
        },
    },
    {
        name = "Essence of Mending + Shield + Vitality (3-Reag)",
        kind = "potion",
        effect = "Major Mending + Damage Shield + Major Vitality",
        baseDuration = 12.1,
        searchAliases = { "Major Mending", "Mending" },
        requiredTraits = { "mending", "damage shield", "vitality" },
        combos = {
            "Butterfly Wing + Cultivated Cryptpods + Powdered Mother of Pearl",
        },
    },
    {
        name = "Essence of Mending + Protection + Vitality (3-Reag)",
        kind = "potion",
        effect = "Major Mending + Major Protection + Major Vitality",
        baseDuration = 12.1,
        searchAliases = { "Major Mending", "Mending" },
        requiredTraits = { "mending", "protection", "vitality" },
        combos = {
            "Beetle Scuttle + Bugloss + Powdered Mother of Pearl",
            "Beetle Scuttle + Cultivated Cryptpods + Powdered Mother of Pearl",
            "Beetle Scuttle + Powdered Mother of Pearl + Torchbug Thorax",
        },
    },
    {
        name = "Essence of Mending + Health + Vitality (3-Reag)",
        kind = "potion",
        effect = "Major Mending + Restore Health + Major Vitality",
        baseDuration = 12.1,
        searchAliases = { "Major Mending", "Mending" },
        requiredTraits = { "mending", "restore health", "vitality" },
        combos = {
            "Bugloss + Butterfly Wing + Powdered Mother of Pearl",
        },
    },
    {
        name = "Essence of Mending + Magicka + Power (3-Reag)",
        kind = "potion",
        effect = "Major Mending + Restore Magicka + Major Brutality",
        baseDuration = 12.1,
        searchAliases = { "Major Mending", "Mending" },
        requiredTraits = { "mending", "restore magicka", "increase power" },
        combos = {
            "Bugloss + Corn Flower + Cultivated Cryptpods",
        },
    },
    {
        name = "Essence of Mending + Magicka + Speed (3-Reag)",
        kind = "potion",
        effect = "Major Mending + Restore Magicka + Major Expedition",
        baseDuration = 12.1,
        searchAliases = { "Major Mending", "Mending" },
        requiredTraits = { "mending", "restore magicka", "speed" },
        combos = {
            "Bugloss + Dragon Rheum + Powdered Mother of Pearl",
        },
    },
    {
        name = "Armor Poison IX",
        kind = "poison",
        effect = "Minor Fracture & Self Armor Buff",
        baseDuration = 9.0,
        searchAliases = { "Increase Armor" },
        requiredTraits = { "armor" },
        combos = {
            "Beetle Scuttle + Imp Stool",
            "Beetle Scuttle + Mountain Flower",
            "Imp Stool + Mudcrab Chitin",
            "Mountain Flower + Mudcrab Chitin",
        },
    },
    {
        name = "Breach Poison IX",
        kind = "poison",
        effect = "Minor Breach (-Spell Resistance)",
        baseDuration = 9.0,
        searchAliases = { "Lower Spell Resist" },
        requiredTraits = { "breach" },
        combos = {
            "Beetle Scuttle + Lady's Smock",
            "Beetle Scuttle + Violet Coprinus",
            "Beetle Scuttle + Winter's Grave Tongue",
            "Lady's Smock + Violet Coprinus",
        },
    },
    {
        name = "Creeping Ravage Health Poison IX",
        kind = "poison",
        effect = "Gradual Ravage Health DoT",
        baseDuration = 9.0,
        requiredTraits = { "creeping ravage health" },
        combos = {
            "Crimson Nirnroot + Fleshfly Larva",
            "Crimson Nirnroot + Nightshade",
            "Fleshfly Larva + Nightshade",
        },
    },
    {
        name = "Critical Poison IX",
        kind = "poison",
        effect = "Reduces Target Critical & Boosts Yours",
        baseDuration = 9.0,
        searchAliases = { "Weapon Critical", "Spell Critical" },
        requiredTraits = { "critical" },
        combos = {
            "Dragonthorn + Lady's Smock",
            "Dragonthorn + Water Hyacinth",
            "Dragonthorn + Wormwood",
            "Lady's Smock + Water Hyacinth",
        },
    },
    {
        name = "Damage Shield Poison IX",
        kind = "poison",
        effect = "Heal Absorption & Self Damage Shield",
        baseDuration = 9.0,
        searchAliases = { "Shield" },
        requiredTraits = { "damage shield" },
        combos = {
            "Butterfly Wing + Cultivated Cryptpods",
            "Butterfly Wing + Spider Egg",
            "Cultivated Cryptpods + Spider Egg",
            "Cultivated Cryptpods + Water Hyacinth",
        },
    },
    {
        name = "Detection Poison IX",
        kind = "poison",
        effect = "Marks Target & Prevents Stealth",
        baseDuration = 9.0,
        requiredTraits = { "detection" },
        combos = {
            "Chaurus Egg + Corn Flower",
            "Chaurus Egg + Fossilized Verminous Bones",
            "Chaurus Egg + Torchbug Thorax",
            "Chaurus Egg + Wormwood",
        },
    },
    {
        name = "Force Poison IX",
        kind = "poison",
        effect = "Minor Enervation & Self Minor Force",
        baseDuration = 9.0,
        searchAliases = { "Minor Force" },
        requiredTraits = { "force" },
        combos = {
            "Crimson Nirnroot + Fossilized Verminous Bones",
            "Crimson Nirnroot + Lady's Smock",
            "Crimson Nirnroot + Stinkhorn",
            "Fossilized Verminous Bones + Lady's Smock",
        },
    },
    {
        name = "Heroism Poison IX",
        kind = "poison",
        effect = "Minor Timidity & Self Minor Heroism",
        baseDuration = 9.0,
        searchAliases = { "Minor Heroism" },
        requiredTraits = { "heroism" },
        combos = {
            "Cultivated Cryptpods + Dragon Rheum",
            "Cultivated Cryptpods + Dragon's Bile",
            "Cultivated Cryptpods + Dragon's Blood",
            "Cultivated Cryptpods + Fossilized Verminous Bones",
        },
    },
    {
        name = "Hindrance Poison IX",
        kind = "poison",
        effect = "Snare Target & Self Expedition",
        baseDuration = 9.0,
        searchAliases = { "Snare" },
        requiredTraits = { "hindrance" },
        combos = {
            "Clam Gall + Luminous Russula",
            "Clam Gall + Wormwood",
            "Luminous Russula + Spider Egg",
            "Luminous Russula + Wormwood",
        },
    },
    {
        name = "Increase Power Poison IX",
        kind = "poison",
        effect = "Drains Target Power & Boosts Yours",
        baseDuration = 9.0,
        searchAliases = { "Major Brutality", "Major Sorcery" },
        requiredTraits = { "increase power" },
        combos = {
            "Blessed Thistle + Corn Flower",
            "Blessed Thistle + Cultivated Cryptpods",
            "Blessed Thistle + Violet Coprinus",
            "Corn Flower + Cultivated Cryptpods",
        },
    },
    {
        name = "Invisibility Poison IX",
        kind = "poison",
        effect = "Self Invisibility & Marks Target",
        baseDuration = 9.0,
        searchAliases = { "Stealth" },
        requiredTraits = { "invisible" },
        combos = {
            "Blue Entoloma + Dragon's Bile",
            "Blue Entoloma + Namira's Rot",
            "Blue Entoloma + Spider Egg",
            "Dragon's Bile + Namira's Rot",
        },
    },
    {
        name = "Lingering Health Poison IX",
        kind = "poison",
        effect = "Gradual Health Drain on Target",
        baseDuration = 9.0,
        requiredTraits = { "lingering health" },
        combos = {
            "Butterfly Wing + Dragon's Blood",
            "Butterfly Wing + Scrib Jelly",
            "Dragon's Blood + Scrib Jelly",
        },
    },
    {
        name = "Mending Poison IX",
        kind = "poison",
        effect = "Minor Mending & Reduces Target Healing",
        baseDuration = 9.0,
        searchAliases = { "Major Mending" },
        requiredTraits = { "mending" },
        combos = {
            "Bugloss + Cultivated Cryptpods",
            "Bugloss + Powdered Mother of Pearl",
            "Bugloss + Torchbug Thorax",
            "Cultivated Cryptpods + Powdered Mother of Pearl",
        },
    },
    {
        name = "Protection Poison IX",
        kind = "poison",
        effect = "Minor Vulnerability & Self Protection",
        baseDuration = 9.0,
        searchAliases = { "Minor Protection" },
        requiredTraits = { "protection" },
        combos = {
            "Beetle Scuttle + Nightshade",
            "Beetle Scuttle + Vile Coagulant",
            "Mudcrab Chitin + Powdered Mother of Pearl",
            "Mudcrab Chitin + Vile Coagulant",
        },
    },
    {
        name = "Restore Magicka Poison IX",
        kind = "poison",
        effect = "Drains Target Magicka & Restores Yours",
        baseDuration = 9.0,
        searchAliases = { "Drain Magicka" },
        requiredTraits = { "restore magicka" },
        combos = {
            "Bugloss + Corn Flower",
            "Bugloss + Dragon Rheum",
            "Bugloss + Lady's Smock",
            "Bugloss + Vile Coagulant",
        },
    },
    {
        name = "Restore Stamina Poison IX",
        kind = "poison",
        effect = "Drains Target Stamina & Restores Yours",
        baseDuration = 9.0,
        searchAliases = { "Drain Stamina" },
        requiredTraits = { "restore stamina" },
        combos = {
            "Blessed Thistle + Columbine",
            "Blessed Thistle + Dragon's Blood",
            "Blessed Thistle + Fossilized Verminous Bones",
            "Blessed Thistle + Mountain Flower",
        },
    },
    {
        name = "Speed Poison IX",
        kind = "poison",
        effect = "Self Major Expedition & Snares Target",
        baseDuration = 9.0,
        searchAliases = { "Expedition" },
        requiredTraits = { "speed" },
        combos = {
            "Blessed Thistle + Dragon Rheum",
            "Blessed Thistle + Namira's Rot",
            "Blessed Thistle + Powdered Mother of Pearl",
            "Blessed Thistle + Scrib Jelly",
        },
    },
    {
        name = "Spell Resistance Poison IX",
        kind = "poison",
        effect = "Minor Breach & Self Spell Resistance",
        baseDuration = 9.0,
        searchAliases = { "Increase Spell Resist" },
        requiredTraits = { "spell resistance" },
        combos = {
            "Bugloss + Clam Gall",
            "Bugloss + Mudcrab Chitin",
            "Bugloss + White Cap",
            "Clam Gall + White Cap",
        },
    },
    {
        name = "Timidity Poison IX",
        kind = "poison",
        effect = "Minor Timidity (Ultimate Drain on Hit)",
        baseDuration = 9.0,
        requiredTraits = { "timidity" },
        combos = {
            "Chaurus Egg + Crimson Nirnroot",
            "Chaurus Egg + Vile Coagulant",
            "Crimson Nirnroot + Vile Coagulant",
        },
    },
    {
        name = "Unstoppable Poison IX",
        kind = "poison",
        effect = "Immobilize Target & Self CC Immunity",
        baseDuration = 9.0,
        searchAliases = { "Immovable" },
        requiredTraits = { "unstoppable" },
        combos = {
            "Columbine + Namira's Rot",
            "Columbine + Wormwood",
            "Namira's Rot + Wormwood",
        },
    },
    {
        name = "Vitality Poison IX",
        kind = "poison",
        effect = "Minor Defile & Self Minor Vitality",
        baseDuration = 9.0,
        searchAliases = { "Minor Vitality" },
        requiredTraits = { "vitality" },
        combos = {
            "Beetle Scuttle + Butterfly Wing",
            "Beetle Scuttle + Dragon's Bile",
            "Beetle Scuttle + Fleshfly Larva",
            "Butterfly Wing + Dragon's Bile",
        },
    },
}

-- Update 51 traits for all 38 reagents, in the order the game lists them (source: UESP).
-- SyncTraitsFromGame replaces a row with the game's own data once all four traits are learned.
local REAGENT_TRAITS = {
    ["beetle scuttle"] = { "breach", "armor", "protection", "vitality" },
    ["blessed thistle"] = { "restore stamina", "increase power", "heal absorption", "speed" },
    ["blue entoloma"] = { "ravage magicka", "heal absorption", "restore health", "invisible" },
    ["bugloss"] = { "spell resistance", "restore health", "mending", "restore magicka" },
    ["butterfly wing"] = { "restore health", "damage shield", "lingering health", "vitality" },
    ["chaurus egg"] = { "timidity", "ravage magicka", "vexation", "detection" },
    ["clam gall"] = { "spell resistance", "hindrance", "vulnerability", "defiling" },
    ["columbine"] = { "restore health", "restore magicka", "restore stamina", "unstoppable" },
    ["corn flower"] = { "restore magicka", "increase power", "ravage health", "detection" },
    ["crimson nirnroot"] = { "timidity", "force", "creeping ravage health", "restore health" },
    ["cultivated cryptpods"] = { "heroism", "increase power", "mending", "damage shield" },
    ["daedra-blood maggots"] = { "defiling", "heal absorption", "cowardice", "entrapment" },
    ["dragon's bile"] = { "heroism", "vulnerability", "invisible", "vitality" },
    ["dragon's blood"] = { "lingering health", "restore stamina", "heroism", "defiling" },
    ["dragon rheum"] = { "restore magicka", "uncertainty", "heroism", "speed" },
    ["dragonthorn"] = { "increase power", "restore stamina", "fracture", "critical" },
    ["emetic russula"] = { "ravage health", "ravage magicka", "ravage stamina", "entrapment" },
    ["fleshfly larva"] = { "ravage stamina", "vulnerability", "creeping ravage health", "vitality" },
    ["fossilized verminous bones"] = { "heroism", "restore stamina", "force", "detection" },
    ["imp stool"] = { "cowardice", "ravage stamina", "armor", "enervation" },
    ["lady's smock"] = { "force", "restore magicka", "breach", "critical" },
    ["luminous russula"] = { "ravage stamina", "restore health", "hindrance", "cowardice" },
    ["mountain flower"] = { "armor", "restore health", "cowardice", "restore stamina" },
    ["mudcrab chitin"] = { "spell resistance", "armor", "protection", "defiling" },
    ["namira's rot"] = { "enervation", "speed", "invisible", "unstoppable" },
    ["nightshade"] = { "ravage health", "protection", "creeping ravage health", "defiling" },
    ["nirnroot"] = { "ravage health", "uncertainty", "invisible", "heal absorption" },
    ["powdered mother of pearl"] = { "mending", "speed", "vitality", "protection" },
    ["scrib jelly"] = { "vexation", "speed", "vulnerability", "lingering health" },
    ["spider egg"] = { "hindrance", "invisible", "damage shield", "defiling" },
    ["stinkhorn"] = { "fracture", "ravage health", "force", "ravage stamina" },
    ["torchbug thorax"] = { "fracture", "uncertainty", "detection", "mending" },
    ["vile coagulant"] = { "timidity", "ravage health", "restore magicka", "protection" },
    ["violet coprinus"] = { "breach", "ravage health", "increase power", "ravage magicka" },
    ["water hyacinth"] = { "restore health", "critical", "entrapment", "damage shield" },
    ["white cap"] = { "enervation", "ravage magicka", "spell resistance", "detection" },
    ["winter's grave tongue"] = { "vexation", "heal absorption", "defiling", "breach" },
    ["wormwood"] = { "critical", "hindrance", "detection", "unstoppable" },
}

-- Item IDs are the same in every game language, unlike names
local REAGENT_ID = {
    ["beetle scuttle"] = 77583,
    ["blessed thistle"] = 30157,
    ["blue entoloma"] = 30148,
    ["bugloss"] = 30160,
    ["butterfly wing"] = 77585,
    ["chaurus egg"] = 150669,
    ["clam gall"] = 139020,
    ["columbine"] = 30164,
    ["corn flower"] = 30161,
    ["crimson nirnroot"] = 150672,
    ["cultivated cryptpods"] = 224357,
    ["daedra-blood maggots"] = 224358,
    ["dragon rheum"] = 150671,
    ["dragon's bile"] = 150789,
    ["dragon's blood"] = 150731,
    ["dragonthorn"] = 30162,
    ["emetic russula"] = 30151,
    ["fleshfly larva"] = 77587,
    ["fossilized verminous bones"] = 224359,
    ["imp stool"] = 30156,
    ["lady's smock"] = 30158,
    ["luminous russula"] = 30155,
    ["mountain flower"] = 30163,
    ["mudcrab chitin"] = 77591,
    ["namira's rot"] = 30153,
    ["nightshade"] = 77590,
    ["nirnroot"] = 30165,
    ["powdered mother of pearl"] = 139019,
    ["scrib jelly"] = 77589,
    ["spider egg"] = 77584,
    ["stinkhorn"] = 30149,
    ["torchbug thorax"] = 77581,
    ["vile coagulant"] = 150670,
    ["violet coprinus"] = 30152,
    ["water hyacinth"] = 30166,
    ["white cap"] = 30154,
    ["winter's grave tongue"] = 224360,
    ["wormwood"] = 30159,
}
local SOLVENT_ID = {
    ["alkahest"] = 75365,
    ["cleansed water"] = 23265,
    ["clear water"] = 1187,
    ["cloud mist"] = 23268,
    ["filtered water"] = 23266,
    ["gall"] = 75360,
    ["grease"] = 75357,
    ["ichor"] = 75358,
    ["lorkhan's tears"] = 64501,
    ["natural water"] = 883,
    ["night-oil"] = 75364,
    ["pitch-bile"] = 75362,
    ["pristine water"] = 4570,
    ["purified water"] = 23267,
    ["slime"] = 75359,
    ["star dew"] = 64500,
    ["tarblack"] = 75363,
    ["terebinthine"] = 75361,
}
local NAME_BY_ID = {}
for name, id in pairs(REAGENT_ID) do NAME_BY_ID[id] = name end
for name, id in pairs(SOLVENT_ID) do NAME_BY_ID[id] = name end

-- Sealed alchemy writs store a base item and three effect IDs in their link.
-- IDs 33-35, 37 and 38 (new in Update 51) aren't confirmed, so those writs show the game's text instead.
local WRIT_BASE_POTION, WRIT_BASE_POISON = 199, 239
local WRIT_TRAIT_BY_ID = {
    "restore health", "ravage health", "restore magicka", "ravage magicka", "restore stamina", "ravage stamina",
    "spell resistance", "breach", "armor", "fracture", "increase power", "cowardice", "increase power", "cowardice",
    "critical", "uncertainty", "critical", "enervation", "unstoppable", "entrapment", "detection", "invisible",
    "speed", "hindrance", "protection", "vulnerability", "lingering health", "creeping ravage health",
    "vitality", "defiling", "heroism", "timidity", [36] = "enervation",
}

-- Exact Update 51 opposing-trait cancellation pairs
local OPP_TRAIT_MAP = {
    ["restore health"] = "ravage health",
    ["ravage health"] = "restore health",
    ["restore magicka"] = "ravage magicka",
    ["ravage magicka"] = "restore magicka",
    ["restore stamina"] = "ravage stamina",
    ["ravage stamina"] = "restore stamina",
    ["lingering health"] = "creeping ravage health",
    ["creeping ravage health"] = "lingering health",
    ["increase power"] = "cowardice",
    ["cowardice"] = "increase power",
    ["critical"] = "uncertainty",
    ["uncertainty"] = "critical",
    ["armor"] = "fracture",
    ["fracture"] = "armor",
    ["spell resistance"] = "breach",
    ["breach"] = "spell resistance",
    ["unstoppable"] = "entrapment",
    ["entrapment"] = "unstoppable",
    ["speed"] = "hindrance",
    ["hindrance"] = "speed",
    ["invisible"] = "detection",
    ["detection"] = "invisible",
    ["vitality"] = "defiling",
    ["defiling"] = "vitality",
    ["protection"] = "vulnerability",
    ["vulnerability"] = "protection",
    ["heroism"] = "timidity",
    ["timidity"] = "heroism",
    ["mending"] = "vexation",
    ["vexation"] = "mending",
    ["damage shield"] = "heal absorption",
    ["heal absorption"] = "damage shield",
    ["force"] = "enervation",
    ["enervation"] = "force",
}

-- Exact Update 51 buff/debuff card descriptions matching ESO's native alchemy tooltips
local TRAIT_EFFECT_INFO = {
    ["restore health"] = { potion = "Restore Health immediately. Grants |cF0ECE1Major Fortitude|r (+30%% Health Recovery) for %.1fs.", poison = "Drains Health from target & restores yours for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["restore magicka"] = { potion = "Restore Magicka immediately. Grants |cF0ECE1Major Intellect|r (+30%% Magicka Recovery) for %.1fs.", poison = "Drains Magicka from target & restores yours for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["restore stamina"] = { potion = "Restore Stamina immediately. Grants |cF0ECE1Major Endurance|r (+30%% Stamina Recovery) for %.1fs.", poison = "Drains Stamina from target & restores yours for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["lingering health"] = { potion = "Restores Health every second for %.1fs.", poison = "Inflicts gradual Health Drain on target for %.1fs.", potDur = 12.8, poiDur = 9.0 },
    ["increase power"] = { potion = "Grants |cF0ECE1Major Brutality|r (+20%% Weapon & Spell Damage) for %.1fs.", poison = "Drains target Weapon & Spell Damage & boosts yours for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["critical"] = { potion = "Grants |cF0ECE1Major Savagery|r (+Weapon & Spell Critical) for %.1fs.", poison = "Reduces target Critical & boosts yours for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["heroism"] = { potion = "Grants |cF0ECE1Minor Heroism|r (3 Ultimate every 1.5s) for %.1fs.", poison = "Inflicts |cF0ECE1Minor Timidity|r & grants Minor Heroism for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["force"] = { potion = "Grants |cF0ECE1Major Force|r (+20%% Critical Damage) for %.1fs.", poison = "Inflicts |cF0ECE1Minor Enervation|r & grants Minor Force for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["mending"] = { potion = "Grants |cF0ECE1Major Mending|r (+16%% Healing Done) for %.1fs.", poison = "Grants Minor Mending & reduces target Healing Done for %.1fs.", potDur = 12.1, poiDur = 9.0 },
    ["damage shield"] = { potion = "Grants a Damage Shield absorbing incoming damage for %.1fs.", poison = "Applies Heal Absorption & grants a Damage Shield for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["vitality"] = { potion = "Grants |cF0ECE1Major Vitality|r (+12%% Healing Received) for %.1fs.", poison = "Inflicts Minor Defile & grants Minor Vitality for %.1fs.", potDur = 12.1, poiDur = 9.0 },
    ["protection"] = { potion = "Grants |cF0ECE1Major Protection|r (-10%% Damage Taken) for %.1fs.", poison = "Inflicts Minor Vulnerability & grants Minor Protection for %.1fs.", potDur = 12.1, poiDur = 9.0 },
    ["armor"] = { potion = "Grants |cF0ECE1Major Resolve|r (Physical Resistance) for %.1fs.", poison = "Inflicts Minor Fracture & increases your Armor for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["spell resistance"] = { potion = "Grants |cF0ECE1Major Resolve|r (Spell Resistance) for %.1fs.", poison = "Inflicts Minor Breach & increases Spell Resistance for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["unstoppable"] = { potion = "Grants |cF0ECE1Unstoppable|r (CC & knockback immunity) for %.1fs.", poison = "Grants Unstoppable & immobilizes target for %.1fs.", potDur = 9.2, poiDur = 9.0 },
    ["speed"] = { potion = "Grants |cF0ECE1Major Expedition|r (+30%% Movement Speed) for %.1fs.", poison = "Grants Major Expedition & snares target for %.1fs.", potDur = 12.1, poiDur = 9.0 },
    ["invisible"] = { potion = "Turns you |cF0ECE1Invisible|r for %.1fs.", poison = "Grants Invisibility & marks target for %.1fs.", potDur = 9.2, poiDur = 9.0 },
    ["detection"] = { potion = "Reveals stealthed & invisible enemies for %.1fs.", poison = "Marks target & prevents stealth for %.1fs.", potDur = 18.5, poiDur = 9.0 },
    ["ravage health"] = { potion = "Deals instant Poison Damage & drains Health for %.1fs.", poison = "Deals Ravage Health poison damage over %.1fs.", potDur = 12.8, poiDur = 9.0 },
    ["creeping ravage health"] = { potion = "Deals gradual Poison Damage over %.1fs.", poison = "Deals Creeping Ravage Health damage over %.1fs.", potDur = 12.8, poiDur = 9.0 },
    ["ravage magicka"] = { potion = "Drains Magicka & increases Magicka costs for %.1fs.", poison = "Increases target Magicka costs for %.1fs.", potDur = 12.8, poiDur = 9.0 },
    ["ravage stamina"] = { potion = "Drains Stamina & increases Stamina costs for %.1fs.", poison = "Increases target Stamina costs for %.1fs.", potDur = 12.8, poiDur = 9.0 },
    ["cowardice"] = { potion = "Applies |cF0ECE1Minor Cowardice|r (-Weapon & Spell Damage) for %.1fs.", poison = "Applies |cF0ECE1Minor Cowardice|r to target for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["fracture"] = { potion = "Applies |cF0ECE1Minor Fracture|r (-Physical Resistance) for %.1fs.", poison = "Applies |cF0ECE1Minor Fracture|r to target for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["breach"] = { potion = "Applies |cF0ECE1Minor Breach|r (-Spell Resistance) for %.1fs.", poison = "Applies |cF0ECE1Minor Breach|r to target for %.1fs.", potDur = 36.6, poiDur = 9.0 },
    ["defiling"] = { potion = "Applies |cF0ECE1Minor Defile|r (-Healing Received) for %.1fs.", poison = "Applies |cF0ECE1Minor Defile|r to target for %.1fs.", potDur = 12.8, poiDur = 9.0 },
    ["vulnerability"] = { potion = "Applies |cF0ECE1Minor Vulnerability|r (+Damage Taken) for %.1fs.", poison = "Applies |cF0ECE1Minor Vulnerability|r to target for %.1fs.", potDur = 12.1, poiDur = 9.0 },
    ["entrapment"] = { potion = "Immobilizes / snares for %.1fs.", poison = "Immobilizes target for %.1fs.", potDur = 9.2, poiDur = 9.0 },
    ["hindrance"] = { potion = "Reduces Movement Speed by 30%% for %.1fs.", poison = "Reduces target Movement Speed by 30%% for %.1fs.", potDur = 12.8, poiDur = 9.0 },
    ["timidity"] = { potion = "Applies |cF0ECE1Minor Timidity|r (-Ultimate gen) for %.1fs.", poison = "Applies |cF0ECE1Minor Timidity|r to target for %.1fs.", potDur = 12.8, poiDur = 9.0 },
    ["vexation"] = { potion = "Applies |cF0ECE1Minor Vexation|r (-Healing Done) for %.1fs.", poison = "Applies |cF0ECE1Minor Vexation|r to target for %.1fs.", potDur = 15.4, poiDur = 9.0 },
    ["heal absorption"] = { potion = "Absorbs incoming healing for %.1fs.", poison = "Absorbs target's incoming healing for %.1fs.", potDur = 12.1, poiDur = 9.0 },
    ["enervation"] = { potion = "Applies |cF0ECE1Minor Enervation|r (-Critical Damage) for %.1fs.", poison = "Applies |cF0ECE1Minor Enervation|r to target for %.1fs.", potDur = 12.8, poiDur = 9.0 },
    ["uncertainty"] = { potion = "Reduces Critical Rating for %.1fs.", poison = "Reduces target Critical Rating for %.1fs.", potDur = 12.8, poiDur = 9.0 },
}

local TEX_POTION = "/esoui/art/icons/crafting_alchemy_potion_001.dds"
local TEX_POISON = "/esoui/art/icons/crafting_alchemy_poison_001.dds"

-- Distinct per-trait fallback icon textures (live GetItemLinkIcon / owned bag icons always win first)
local TRAIT_ICON_FALLBACK = {
    potion = {
        ["restore health"] = "/esoui/art/icons/crafting_alchemy_potion_001.dds",
        ["lingering health"] = "/esoui/art/icons/crafting_alchemy_potion_001.dds",
        ["vitality"] = "/esoui/art/icons/crafting_alchemy_potion_001.dds",
        ["mending"] = "/esoui/art/icons/crafting_alchemy_potion_001.dds",
        ["restore magicka"] = "/esoui/art/icons/crafting_alchemy_potion_002.dds",
        ["restore stamina"] = "/esoui/art/icons/crafting_alchemy_potion_003.dds",
        ["increase power"] = "/esoui/art/icons/crafting_alchemy_potion_004.dds",
        ["critical"] = "/esoui/art/icons/crafting_alchemy_potion_004.dds",
        ["force"] = "/esoui/art/icons/crafting_alchemy_potion_004.dds",
        ["heroism"] = "/esoui/art/icons/crafting_alchemy_potion_005.dds",
        ["damage shield"] = "/esoui/art/icons/crafting_alchemy_potion_005.dds",
        ["protection"] = "/esoui/art/icons/crafting_alchemy_potion_005.dds",
        ["armor"] = "/esoui/art/icons/crafting_alchemy_potion_005.dds",
        ["spell resistance"] = "/esoui/art/icons/crafting_alchemy_potion_002.dds",
        ["unstoppable"] = "/esoui/art/icons/crafting_alchemy_potion_003.dds",
        ["speed"] = "/esoui/art/icons/crafting_alchemy_potion_003.dds",
        ["invisible"] = "/esoui/art/icons/crafting_alchemy_potion_002.dds",
        ["detection"] = "/esoui/art/icons/crafting_alchemy_potion_004.dds",
    },
    poison = {
        ["ravage health"] = "/esoui/art/icons/crafting_alchemy_poison_001.dds",
        ["creeping ravage health"] = "/esoui/art/icons/crafting_alchemy_poison_001.dds",
        ["ravage magicka"] = "/esoui/art/icons/crafting_alchemy_poison_002.dds",
        ["ravage stamina"] = "/esoui/art/icons/crafting_alchemy_poison_003.dds",
        ["defiling"] = "/esoui/art/icons/crafting_alchemy_poison_004.dds",
        ["vexation"] = "/esoui/art/icons/crafting_alchemy_poison_004.dds",
        ["heal absorption"] = "/esoui/art/icons/crafting_alchemy_poison_004.dds",
        ["cowardice"] = "/esoui/art/icons/crafting_alchemy_poison_005.dds",
        ["enervation"] = "/esoui/art/icons/crafting_alchemy_poison_005.dds",
        ["uncertainty"] = "/esoui/art/icons/crafting_alchemy_poison_005.dds",
        ["vulnerability"] = "/esoui/art/icons/crafting_alchemy_poison_004.dds",
        ["fracture"] = "/esoui/art/icons/crafting_alchemy_poison_003.dds",
        ["breach"] = "/esoui/art/icons/crafting_alchemy_poison_002.dds",
        ["entrapment"] = "/esoui/art/icons/crafting_alchemy_poison_003.dds",
        ["hindrance"] = "/esoui/art/icons/crafting_alchemy_poison_005.dds",
        ["timidity"] = "/esoui/art/icons/crafting_alchemy_poison_005.dds",
        ["unstoppable"] = "/esoui/art/icons/crafting_alchemy_poison_003.dds",
    },
}

KoSAlchemist.state = {
    selectedRecipe = nil, selectedEntry = nil, showCatalog = true, favoritesOnly = false, recentOnly = false, craftableOnly = false, kindFilter = "all",
    presetIndex = 1, viewMode = "catalog", -- catalog | learn | writs | mixer
    page = 1, pageSize = 11, batchSize = 1, atAlchemyStation = false,
    bagCounts = {}, itemSlots = {}, solventSlots = {}, finishedCounts = {}, finishedLinks = {}, finishedIcons = {},
    defaultPotionIcon = nil, defaultPoisonIcon = nil, defaultPotionSolventIcon = nil, defaultPoisonSolventIcon = nil,
    recipeIconCache = {}, comboKeys = {}, finishedByKey = {}, finishedItems = {}, thirdSlot = true, scanSerial = 0,
    solventCount = 0, craftBagSlots = 0, backpackSlots = 0,
    alchemyRank = 1, solventProfRank = 1, chemistryRank = 0, medicinalUseRank = 0,
    queue = {}, craftQueue = nil, dailyWrits = {}, writSummary = {}, unknownTraits = {}, discoveryPairs = {},
    reagentTraitKnowledge = {}, priceCache = {}, priceSourceCache = {},
    refreshPending = false, statusBanner = nil, statusBannerToken = 0,
    pendingWritOpen = { active = false, expiresMs = 0 },
    pendingWritTurnIn = { active = false, expiresMs = 0 },
    autoOpenWrits = { active = false, token = 0, lastCount = 0, stallCount = 0, opened = 0 },
    preCraftWrits = { active = false, queue = {}, crafted = 0, pendingStep = false },
    queueRun = { active = false, pendingStep = false },
    autoLevel = { active = false, tried = {}, crafted = 0, lastMilestone = 0, pendingStep = false, pausedForSP = false, pausedMilestoneRank = 0 },
    autoLearn = { active = false, tried = {}, crafted = 0, pendingStep = false },
    automationToken = 0,
    confirmToken = 0,
    mixer = { kind = "potion", traits = {}, excluded = {}, results = {}, chips = {}, chipsBuilt = false },
    showAllU51 = false, fullU51Catalog = nil, activeTagFilter = "all",
    restock = { active = false, target = DEFAULT_RESTOCK_MAX, queue = {}, planned = {}, crafted = 0, runCrafts = 0, maxTotalCrafts = RESTOCK_MAX_TOTAL_CRAFTS, pendingStep = false },
    rows = {}, ui = {},
}
KoSAlchemist.state.craftQueue = KoSAlchemist.state.queue

local function IsAtAlchemyStation()
    if type(GetCraftingInteractionType) == "function" and CRAFTING_TYPE_ALCHEMY ~= nil then
        return GetCraftingInteractionType() == CRAFTING_TYPE_ALCHEMY
    end
    return KoSAlchemist.state.atAlchemyStation == true
end

local function PlainText(s)
    s = string.gsub(tostring(s or ""), "|c%x%x%x%x%x%x", "")
    s = string.gsub(s, "|r", "")
    return s
end

-- Splits an item link into its numeric fields: 1 = item id, 7..10 = writ data, last = potion effects
local function LinkFields(link)
    local body = string.match(tostring(link or ""), "|H%d:item:([%d:]+)")
    if not body then return nil end
    local out = {}
    for n in string.gmatch(body, "%d+") do out[#out + 1] = tonumber(n) end
    return out
end

-- Two potions are the same product when item, level and effects match, whatever they are called
local function PotionKey(link)
    local f = LinkFields(link)
    if not f or #f < 4 then return nil end
    return string.format("%d:%d:%d:%d", f[1], f[2], f[3], f[#f])
end

local function NonCombatBonus(bonusType)
    if bonusType == nil or type(GetNonCombatBonus) ~= "function" then return nil end
    local v = GetNonCombatBonus(bonusType)
    return type(v) == "number" and v or nil
end

local function CleanEsoItemName(rawName)
    if type(zo_strformat) == "function" then rawName = zo_strformat("<<1>>", rawName or "") end
    local s = tostring(rawName or "")
    s = string.gsub(s, "|c%x%x%x%x%x%x", "")
    s = string.gsub(s, "|r", "")
    s = string.gsub(s, "%^%a+", "")
    s = string.gsub(s, "^%s*(.-)%s*$", "%1")
    return string.lower(s)
end

local function NormalizeTraitName(rawTrait)
    local clean = CleanEsoItemName(rawTrait or "")
    if clean == "" then return "" end
    return TRAIT_ALIASES[clean] or clean
end


local function SplitReagents(reagentsStr)
    local out = {}
    for part in string.gmatch(reagentsStr or "", "[^+]+") do
        local trimmed = string.gsub(part, "^%s*(.-)%s*$", "%1")
        if trimmed ~= "" then out[#out + 1] = trimmed end
    end
    return out
end

local function GetReagentTraits(name)
    return REAGENT_TRAITS[CleanEsoItemName(name)] or {}
end

local function ComputeResultTraits(reagentNames)
    local counts = {}
    for _, rName in ipairs(reagentNames or {}) do
        local seenForItem = {}
        for _, tr in ipairs(GetReagentTraits(rName)) do
            local norm = NormalizeTraitName(tr)
            if norm ~= "" and not seenForItem[norm] then
                seenForItem[norm] = true
                counts[norm] = (counts[norm] or 0) + 1
            end
        end
    end
    local active = {}
    local canceled = {}
    for tr, c in pairs(counts) do
        if c >= 2 then
            local opp = OPP_TRAIT_MAP[tr]
            if opp and (counts[opp] or 0) >= 1 then
                canceled[#canceled + 1] = tr
            else
                active[#active + 1] = tr
            end
        end
    end
    table.sort(active)
    table.sort(canceled)
    return active, canceled
end

local function CountMatchingTraits(reagentNames)
    local active = ComputeResultTraits(reagentNames)
    return active
end

local function ClassifyAlchemyItem(bagId, slotIndex, cleanName)
    local itemType = (type(GetItemType) == "function") and GetItemType(bagId, slotIndex) or nil
    if itemType == nil then return nil end
    if itemType == ITEMTYPE_REAGENT then return "reagent" end
    if itemType == ITEMTYPE_POTION_BASE then return "potion_solvent" end
    if itemType == ITEMTYPE_POISON_BASE then return "poison_solvent" end
    if itemType == ITEMTYPE_POTION then return "finished_potion" end
    if itemType == ITEMTYPE_POISON then return "finished_poison" end
    return nil
end

local function ResolveSlotIcon(bagId, slotIndex, itemLink)
    local icon = nil
    if itemLink and itemLink ~= "" and type(GetItemLinkIcon) == "function" then
        local okI, ic = pcall(GetItemLinkIcon, itemLink)
        if okI and type(ic) == "string" and ic ~= "" then icon = ic end
    end
    if not icon and type(GetItemInfo) == "function" then
        local okInfo, ic = pcall(GetItemInfo, bagId, slotIndex)
        if okInfo and type(ic) == "string" and ic ~= "" then icon = ic end
    end
    return icon
end

local function RecordSlot(bagId, slotIndex, counts, slots, solventSlots, finishedCounts, overrideStack, finishedLinks, finishedIcons, iconDefaults)
    local stack = overrideStack or (type(GetSlotStackSize) == "function" and GetSlotStackSize(bagId, slotIndex)) or 0
    if stack <= 0 then return 0 end
    local rawName = (type(GetItemName) == "function" and GetItemName(bagId, slotIndex)) or ""
    local linkStyle = rawget(_G, "LINK_STYLE_DEFAULT") or 0
    local itemLink = nil
    if type(GetItemLink) == "function" then
        local okL, l = pcall(GetItemLink, bagId, slotIndex, linkStyle)
        if okL and l and l ~= "" then itemLink = l end
    end
    if (not rawName or rawName == "") and itemLink then rawName = itemLink end
    local name = NAME_BY_ID[type(GetItemId) == "function" and GetItemId(bagId, slotIndex) or 0] or CleanEsoItemName(rawName)
    if name == "" then return 0 end
    local category = ClassifyAlchemyItem(bagId, slotIndex, name)
    if not category then return 0 end

    local icon = ResolveSlotIcon(bagId, slotIndex, itemLink)

    if category == "finished_potion" or category == "finished_poison" then
        if iconDefaults and icon and icon ~= "" then
            if category == "finished_potion" and not iconDefaults.potion then iconDefaults.potion = icon end
            if category == "finished_poison" and not iconDefaults.poison then iconDefaults.poison = icon end
        end
        if bagId == BAG_BACKPACK and finishedCounts then
            finishedCounts[name] = (finishedCounts[name] or 0) + stack
            local key = PotionKey(itemLink)
            local byKey = KoSAlchemist.state.finishedByKey
            if key then byKey[key] = (byKey[key] or 0) + stack end
            local fItems = KoSAlchemist.state.finishedItems
            if fItems then
                local effText = ""
                if itemLink and itemLink ~= "" and type(GetItemLinkOnUseAbilityInfo) == "function" then
                    local hasAb, abHeader, abDesc = GetItemLinkOnUseAbilityInfo(itemLink)
                    if hasAb then
                        effText = string.lower(PlainText(tostring(abHeader or "") .. " " .. tostring(abDesc or "")))
                    end
                end
                local reqCP = 0
                if itemLink and itemLink ~= "" and type(GetItemLinkRequiredChampionPoints) == "function" then
                    reqCP = GetItemLinkRequiredChampionPoints(itemLink) or 0
                end
                fItems[#fItems + 1] = {
                    bagId = bagId,
                    slotIndex = slotIndex,
                    stack = stack,
                    name = CleanEsoItemName(name),
                    rawName = name,
                    category = category,
                    key = key,
                    link = itemLink,
                    effectText = effText,
                    reqCP = reqCP,
                }
            end
            if finishedLinks and itemLink and not finishedLinks[name] then
                finishedLinks[name] = itemLink
            end
            if finishedIcons and icon and icon ~= "" and not finishedIcons[name] then
                finishedIcons[name] = icon
            end
        end
        return 0
    end

    counts[name] = (counts[name] or 0) + stack
    local info = {
        bagId = bagId,
        slotIndex = slotIndex,
        stack = stack,
        totalStack = counts[name],
        name = name,
        category = category,
        itemLink = itemLink,
        icon = icon,
    }
    local existing = slots[name]
    if not existing or stack > existing.stack then
        slots[name] = info
    else
        existing.totalStack = counts[name]
        if not existing.itemLink and itemLink then existing.itemLink = itemLink end
        if not existing.icon and icon then existing.icon = icon end
    end
    if category == "potion_solvent" or category == "poison_solvent" then
        if iconDefaults and icon and icon ~= "" then
            if category == "potion_solvent" and not iconDefaults.potionSolvent then iconDefaults.potionSolvent = icon end
            if category == "poison_solvent" and not iconDefaults.poisonSolvent then iconDefaults.poisonSolvent = icon end
        end
        local exSolv = solventSlots[name]
        if not exSolv or stack > exSolv.stack then
            solventSlots[name] = info
        else
            exSolv.totalStack = counts[name]
            if not exSolv.itemLink and itemLink then exSolv.itemLink = itemLink end
            if not exSolv.icon and icon then exSolv.icon = icon end
        end
        return stack
    end
    return 0
end

local function ScanBag(bagId, counts, slots, solventSlots, finishedCounts, finishedLinks, finishedIcons, iconDefaults)
    if not bagId or type(GetBagSize) ~= "function" then return 0, 0 end
    local solventAdded, seen = 0, 0
    for slotIndex = 0, (GetBagSize(bagId) or 0) - 1 do
        local st = GetSlotStackSize(bagId, slotIndex) or 0
        if st > 0 then
            seen = seen + 1
            solventAdded = solventAdded + RecordSlot(bagId, slotIndex, counts, slots, solventSlots, finishedCounts, st, finishedLinks, finishedIcons, iconDefaults)
        end
    end
    return solventAdded, seen
end

local function ScanCraftBag(counts, slots, solventSlots, iconDefaults)
    if not BAG_VIRTUAL then return 0, 0 end
    local solventAdded, seen = 0, 0
    if type(GetNextVirtualBagSlotId) == "function" then
        local ok, slotId = pcall(GetNextVirtualBagSlotId, nil)
        slotId = ok and slotId or nil
        local guard = 0
        while slotId and guard < 10000 do
            guard = guard + 1
            seen = seen + 1
            local st = (type(GetSlotStackSize) == "function" and GetSlotStackSize(BAG_VIRTUAL, slotId)) or nil
            solventAdded = solventAdded + RecordSlot(BAG_VIRTUAL, slotId, counts, slots, solventSlots, nil, st, nil, nil, iconDefaults)
            local nextOk, nextId = pcall(GetNextVirtualBagSlotId, slotId)
            slotId = nextOk and nextId or nil
        end
        if seen > 0 then return solventAdded, seen end
    end
    return solventAdded, seen
end

function KoSAlchemist:GetAlchemySkillRank()
    local rank = nil
    if type(GetCraftingSkillLineIndices) == "function" and CRAFTING_TYPE_ALCHEMY then
        local okIdx, skillType, skillLineIndex = pcall(GetCraftingSkillLineIndices, CRAFTING_TYPE_ALCHEMY)
        if okIdx and skillType and skillLineIndex and type(GetSkillLineDynamicInfo) == "function" then
            local okDyn, dynRank = pcall(GetSkillLineDynamicInfo, skillType, skillLineIndex)
            if okDyn and type(dynRank) == "number" and dynRank >= 1 then
                rank = math.min(50, math.floor(dynRank))
            end
        end
    end
    if not rank and SKILL_TYPE_TRADESKILL and type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
        local okNum, numLines = pcall(GetNumSkillLines, SKILL_TYPE_TRADESKILL)
        if okNum and type(numLines) == "number" then
            for i = 1, numLines do
                local okInfo, lineName, lineRank = pcall(GetSkillLineInfo, SKILL_TYPE_TRADESKILL, i)
                if okInfo and lineName and string.find(string.lower(lineName), "alchemy", 1, true) and type(lineRank) == "number" then
                    rank = math.min(50, math.max(1, math.floor(lineRank)))
                    break
                end
            end
        end
    end
    return rank or 1
end

function KoSAlchemist:GetSolventProficiencyRank()
    local v = NonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_LEVEL)
    if v and v >= 1 then return math.min(8, math.floor(v)) end
    if type(GetCraftingSkillLineIndices) == "function" and CRAFTING_TYPE_ALCHEMY and type(GetSkillAbilityUpgradeInfo) == "function" then
        local skillType, skillLineIndex = GetCraftingSkillLineIndices(CRAFTING_TYPE_ALCHEMY)
        if skillType and skillLineIndex then
            local currentGrade = GetSkillAbilityUpgradeInfo(skillType, skillLineIndex, 1)
            if type(currentGrade) == "number" and currentGrade >= 1 then return math.min(8, math.floor(currentGrade)) end
        end
    end
    -- Unknown: assume rank 1 so locked solvents are never recommended
    return 1
end

function KoSAlchemist:DetectPassives()
    local chem = NonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_CREATE_EXTRA) or 0
    self.state.chemistryRank = math.min(3, math.max(0, math.floor(chem)))
    -- The bonus is a percentage (10/20/30); accept a plain rank too
    local med = NonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_POTION_DURATION) or 0
    if med > 3 then med = med / 10 end
    self.state.medicinalUseRank = math.min(3, math.max(0, math.floor(med + 0.5)))

    -- Laboratory Use: check NonCombatBonus, crafting skill line ability, and live station 3rd slot
    local thirdBonus = NonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_THIRD_SLOT)
    local third = (thirdBonus ~= nil and thirdBonus > 0)
    local labSkill = "n/a"
    if type(GetCraftingSkillLineIndices) == "function" and CRAFTING_TYPE_ALCHEMY and type(GetSkillAbilityInfo) == "function" then
        local okIdx, sType, sLine = pcall(GetCraftingSkillLineIndices, CRAFTING_TYPE_ALCHEMY)
        if okIdx and sType and sLine and type(GetNumSkillAbilities) == "function" then
            local okN, numAb = pcall(GetNumSkillAbilities, sType, sLine)
            if okN and type(numAb) == "number" then
                for i = 1, numAb do
                    local okA, abName, _, _, _, _, purchased, _, rank = pcall(GetSkillAbilityInfo, sType, sLine, i)
                    if okA and type(abName) == "string" and string.find(string.lower(abName), "laboratory", 1, true) then
                        local hasIt = (purchased == true) or (type(rank) == "number" and rank > 0)
                        labSkill = hasIt and "yes" or "no"
                        if hasIt then third = true end
                        break
                    end
                end
            end
        end
    end
    local stationSlot3 = "n/a"
    if IsAtAlchemyStation() then
        local station = rawget(_G, "ALCHEMY")
        if SYSTEMS and type(SYSTEMS.GetObject) == "function" then
            local okS, obj = pcall(SYSTEMS.GetObject, SYSTEMS, "alchemy")
            if okS and obj then station = obj end
        end
        local rSlots = station and station.reagentSlots
        if type(rSlots) == "table" and rSlots[3] then
            local s3 = rSlots[3]
            local unlocked = true
            if type(s3.IsLocked) == "function" then
                local okL, locked = pcall(s3.IsLocked, s3)
                if okL and locked then unlocked = false end
            end
            if s3.control and type(s3.control.IsHidden) == "function" then
                local okH, hid = pcall(s3.control.IsHidden, s3.control)
                if okH and hid then unlocked = false end
            end
            stationSlot3 = unlocked and "open" or "locked"
            if unlocked then third = true end
        end
    end
    if thirdBonus == nil and labSkill == "n/a" and stationSlot3 == "n/a" then
        third = true
    end
    self.state.thirdSlot = third
    self.state.thirdSlotDiag = string.format("bonus=%s skill=%s slot3=%s", tostring(thirdBonus), labSkill, stationSlot3)
    self.state.alchemyRank = self:GetAlchemySkillRank()
    self.state.solventProfRank = self:GetSolventProficiencyRank()
end

function KoSAlchemist:GetBatchMultiplier(kind)
    -- The game knows the exact yield for this character; only estimate when it can't answer
    local solv = self:FindFirstSolventSlot(kind, nil, false)
    if solv and type(GetAlchemyResultQuantity) == "function" then
        local qty = GetAlchemyResultQuantity(solv.bagId, solv.slotIndex, 1)
        if type(qty) == "number" and qty > 0 then return qty end
    end
    local base = 1 + (self.state.chemistryRank or 0)
    return (kind == "poison") and base * 4 or base
end

function KoSAlchemist:GetDurationMultiplier()
    local r = self.state.medicinalUseRank or 0
    return 1.0 + (r * 0.10)
end

-- Layer 1: Live TTC / MasterMerchant pricing with 38-reagent economy tier fallback
function KoSAlchemist:GetReagentPriceInfo(reagentName)
    local clean = CleanEsoItemName(reagentName)
    if clean == "" then return 50, "Tier Est." end
    local now = GetNowMs()
    if now - (self.state.priceCacheMs or 0) > PRICE_CACHE_MS then
        self.state.priceCache, self.state.priceSourceCache, self.state.priceCacheMs = {}, {}, now
    end
    if self.state.priceCache[clean] then
        return self.state.priceCache[clean], self.state.priceSourceCache[clean] or "Tier Est."
    end

    -- Price by item ID, so herbs you don't own get a live price as well
    local id = REAGENT_ID[clean]
    local slot = self:FindItemSlot(clean)
    local link = (slot and slot.itemLink) or (id and string.format("|H0:item:%d:30:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", id)) or nil
    local livePrice, source = nil, "Tier Est."
    if link then
        -- Other addons' code: a failure there must not break this one
        local ttc = rawget(_G, "TamrielTradeCentrePrice")
        if ttc and type(ttc.GetPriceInfo) == "function" then
            local ok, info = pcall(ttc.GetPriceInfo, ttc, link)
            local p = ok and type(info) == "table" and (info.SuggestedPrice or info.Avg or info.Min)
            if type(p) == "number" and p > 0 then livePrice, source = p, "TTC" end
        end
        local mm = rawget(_G, "MasterMerchant")
        if not livePrice and mm and type(mm.itemStats) == "function" then
            local ok, stats = pcall(mm.itemStats, mm, link, false)
            if ok and type(stats) == "table" and type(stats.avgPrice) == "number" and stats.avgPrice > 0 then
                livePrice, source = stats.avgPrice, "MM"
            end
        end
        local att = rawget(_G, "ArkadiusTradeTools")
        if not livePrice and att and att.Modules and att.Modules.Sales and type(att.Modules.Sales.GetAveragePricePerItem) == "function" then
            local ok, p = pcall(att.Modules.Sales.GetAveragePricePerItem, att.Modules.Sales, link)
            if ok and type(p) == "number" and p > 0 then
                livePrice, source = p, "ATT"
            end
        end
        local libPrice = rawget(_G, "LibPrice")
        if not livePrice and libPrice and type(libPrice.ItemLinkToPriceGold) == "function" then
            local ok, p = pcall(libPrice.ItemLinkToPriceGold, link)
            if ok and type(p) == "number" and p > 0 then
                livePrice, source = p, "LibPrice"
            end
        end
    end

    local finalPrice = livePrice or REAGENT_GOLD_TIER[clean] or 100
    self.state.priceCache[clean] = finalPrice
    self.state.priceSourceCache[clean] = source
    return finalPrice, source
end

function KoSAlchemist:GetReagentGoldValue(reagentName)
    local price = self:GetReagentPriceInfo(reagentName)
    return price
end

function KoSAlchemist:SetStatusBanner(msg, durationMs)
    self.state.statusBannerToken = (self.state.statusBannerToken or 0) + 1
    local myToken = self.state.statusBannerToken
    self.state.statusBanner = msg
    self:RefreshStatus()
    if msg and msg ~= "" and durationMs and durationMs > 0 and type(zo_callLater) == "function" then
        zo_callLater(function()
            if self.state.statusBannerToken == myToken then
                self.state.statusBanner = nil
                self:RefreshStatus()
            end
        end, durationMs)
    end
end

function KoSAlchemist:HasHigherTierSolvent(currentProfRank)
    local cur = currentProfRank or self.state.solventProfRank or 1
    for sName, info in pairs(self.state.solventSlots or {}) do
        local req = SOLVENT_RANK_BY_NAME[sName] or 1
        local amt = info.totalStack or info.stack or 0
        if req > cur and amt > 0 then
            return true, sName, req
        end
    end
    return false, nil, nil
end

function KoSAlchemist:GetComboMode()
    local sv = self.savedVars
    if sv and type(sv.comboMode) == "string" then
        if sv.comboMode == "scarcity" or sv.comboMode == "maxstack" or sv.comboMode == "cheapest" then
            return sv.comboMode
        end
    end
    if sv and sv.scarcityMode == false then return "maxstack" end
    return "scarcity"
end

function KoSAlchemist:CycleComboMode()
    local sv = self.savedVars
    if not sv then return end
    local current = self:GetComboMode()
    local nextMode = COMBO_MODES[1].id
    for i, cm in ipairs(COMBO_MODES) do
        if cm.id == current then
            nextMode = COMBO_MODES[(i % #COMBO_MODES) + 1].id
            break
        end
    end
    sv.comboMode = nextMode
    sv.scarcityMode = (nextMode == "scarcity")
    self:SyncSettingsDrawer()
    self:RenderList()
    if self.state and self.state.selectedEntry and self.ShowIdCard then
        self:ShowIdCard(self.state.selectedEntry)
    end
end

local function NormalizeFinishedName(name)
    local clean = string.lower(tostring(name or ""))
    clean = string.gsub(clean, "%^.*$", "")
    clean = string.gsub(clean, "%s*%([^)]*%)", "")
    clean = string.gsub(clean, "^%s*(.-)%s*$", "%1")
    clean = string.gsub(clean, "%s+[ivx]+$", "")
    clean = string.gsub(clean, "%s+%+", " +")
    return clean
end

local function FinishedNameMatchesEntry(entry, itemName)
    if not entry or not itemName or itemName == "" then return false end
    local isPoi = (entry.kind == "poison")
    local nameIsPoi = (string.find(string.lower(tostring(itemName)), "poison", 1, true) ~= nil)
    if isPoi ~= nameIsPoi then return false end

    local normItem = NormalizeFinishedName(itemName)
    local normEntry = NormalizeFinishedName(entry.name)
    if normItem == "" or normEntry == "" then return false end
    if normItem == normEntry then return true end

    -- Match lower-level potion solvent prefixes ONLY when both prefix and suffix after "of " are exact
    -- (never collides across tiers, composite names, or poisons)
    if not isPoi then
        local entrySuffix = string.match(normEntry, "^essence%s+of%s+(.+)$")
        local itemPrefix, itemSuffix = string.match(normItem, "^([%a']+)%s+of%s+(.+)$")
        if entrySuffix and itemPrefix and itemSuffix and entrySuffix == itemSuffix then
            local validPrefixes = {
                sip = true, tincture = true, dram = true, potion = true, solution = true,
                elixir = true, panacea = true, distillate = true, essence = true,
            }
            if validPrefixes[itemPrefix] then
                return true
            end
        end
    end
    return false
end

-- Asks the game what a combo makes with this solvent; answers are remembered for the session
function KoSAlchemist:GetComboPotionKey(comboStr, solv)
    if not solv or type(GetAlchemyResultingItemLink) ~= "function" then return nil end
    local cacheKey = solv.name .. "|" .. comboStr
    local cached = self.state.comboKeys[cacheKey]
    if cached then return cached end
    local s = {}
    for i, rName in ipairs(SplitReagents(comboStr)) do
        s[i] = self:FindItemSlot(rName)
        if not s[i] then return nil end
    end
    if #s < 2 then return nil end
    local link = GetAlchemyResultingItemLink(solv.bagId, solv.slotIndex, s[1].bagId, s[1].slotIndex, s[2].bagId, s[2].slotIndex, s[3] and s[3].bagId or nil, s[3] and s[3].slotIndex or nil)
    local key = PotionKey(link)
    if key then self.state.comboKeys[cacheKey] = key end
    return key
end

-- Every product this recipe can make with the current solvent. Kept in saved variables, because the
-- game can only answer while the reagents are in your bags.
function KoSAlchemist:GetRecipeKeys(entry)
    local solv = self:FindFirstSolventSlot(entry.kind, nil, false)
    local store = self.savedVars and self.savedVars.potionKeys
    if not solv or not store then return nil end
    local all = store[entry.name]
    for _, comboStr in ipairs(self:GetValidCombos(entry)) do
        local key = self:GetComboPotionKey(comboStr, solv)
        if key then
            all = all or {}
            store[entry.name] = all
            all[solv.name] = all[solv.name] or {}
            all[solv.name][key] = true
        end
    end
    return all and all[solv.name] or nil
end

function KoSAlchemist:GetOwnedFinishedCount(entry)
    if not entry then return 0 end
    local total = 0
    local keys = self:GetRecipeKeys(entry)
    if keys then
        for key in pairs(keys) do total = total + (self.state.finishedByKey[key] or 0) end
        return total
    end
    -- Nothing learned about this recipe yet: fall back to its name
    for itemName, amt in pairs(self.state.finishedCounts or {}) do
        if FinishedNameMatchesEntry(entry, itemName) then total = total + amt end
    end
    return total
end

function KoSAlchemist:GetOwnedFinishedItemLink(entry)
    if not entry then return nil end
    local links = self.state.finishedLinks or {}
    local rawLower = string.lower(entry.name or "")
    local normEntry = NormalizeFinishedName(entry.name)
    if links[rawLower] and links[rawLower] ~= "" and FinishedNameMatchesEntry(entry, rawLower) then return links[rawLower] end
    if links[normEntry] and links[normEntry] ~= "" and FinishedNameMatchesEntry(entry, normEntry) then return links[normEntry] end
    for itemName, link in pairs(links) do
        if link and link ~= "" and FinishedNameMatchesEntry(entry, itemName) then
            return link
        end
    end
    return nil
end

function KoSAlchemist:GetOwnedFinishedIcon(entry)
    if not entry then return nil end
    local icons = self.state.finishedIcons or {}
    local rawLower = string.lower(entry.name or "")
    local normEntry = NormalizeFinishedName(entry.name)
    if icons[rawLower] and icons[rawLower] ~= "" and FinishedNameMatchesEntry(entry, rawLower) then return icons[rawLower] end
    if icons[normEntry] and icons[normEntry] ~= "" and FinishedNameMatchesEntry(entry, normEntry) then return icons[normEntry] end
    for itemName, ic in pairs(icons) do
        if ic and ic ~= "" and FinishedNameMatchesEntry(entry, itemName) then
            return ic
        end
    end
    return nil
end

-- The game's own trait list wins over the built-in table, so a balance patch can't leave it outdated.
-- Trait names are only comparable on an English client.
function KoSAlchemist:SyncTraitsFromGame()
    if type(GetItemLinkReagentTraitInfo) ~= "function" then return end
    if type(GetCVar) == "function" and GetCVar("language.2") ~= "en" then return end
    for rName, info in pairs(self.state.itemSlots or {}) do
        if info.category == "reagent" and REAGENT_TRAITS[rName] and info.itemLink then
            local live, valid = {}, true
            for i = 1, 4 do
                local known, traitName = GetItemLinkReagentTraitInfo(info.itemLink, i)
                local norm = known and NormalizeTraitName(traitName) or ""
                if not OPP_TRAIT_MAP[norm] then valid = false break end
                live[i] = norm
            end
            if valid then REAGENT_TRAITS[rName] = live end
        end
    end
end

function KoSAlchemist:ScanOwnedReagentTraits()
    local knowledge, unknownList = {}, {}
    self:SyncTraitsFromGame()
    for rName, info in pairs(self.state.itemSlots or {}) do
        if info.category == "reagent" and info.itemLink and type(GetItemLinkReagentTraitInfo) == "function" then
            local traits = REAGENT_TRAITS[rName] or {}
            local known, knownCount, unknownCount = {}, 0, 0
            for i = 1, 4 do
                -- Traits are listed in the game's own order, so the index works in every language
                local isKnown = GetItemLinkReagentTraitInfo(info.itemLink, i)
                if isKnown then
                    knownCount = knownCount + 1
                    if traits[i] then known[traits[i]] = true end
                elseif isKnown == false then
                    unknownCount = unknownCount + 1
                    unknownList[#unknownList + 1] = {
                        reagent = rName,
                        trait = traits[i],
                        name = rName .. " -> " .. (traits[i] or "unknown trait"),
                        hint = "You have " .. tostring(info.totalStack or info.stack or 0),
                    }
                end
            end
            knowledge[rName] = {
                known = known, unknownCount = unknownCount, nativeKnownCount = knownCount,
                amt = info.totalStack or info.stack or 0, checkedNative = true,
            }
        end
    end
    table.sort(unknownList, function(a, b) return a.name < b.name end)
    self.state.reagentTraitKnowledge = knowledge
    self.state.discoveryPairs = self:BuildDiscoveryPairs()
    return unknownList
end

function KoSAlchemist:BuildDiscoveryPairs()
    local owned = {}
    for rName, info in pairs(self.state.reagentTraitKnowledge or {}) do
        if (info.amt or 0) > 0 and REAGENT_TRAITS[rName] then
            owned[#owned + 1] = rName
        end
    end
    table.sort(owned)

    local pairsOut = {}
    for i = 1, #owned do
        local r1 = owned[i]
        local k1 = self.state.reagentTraitKnowledge[r1]
        for j = i + 1, #owned do
            local r2 = owned[j]
            local k2 = self.state.reagentTraitKnowledge[r2]
            if (k1 and k1.unknownCount > 0) or (k2 and k2.unknownCount > 0) then
                local shared = CountMatchingTraits({ r1, r2 })
                if #shared > 0 then
                    local unlocks = 0
                    for _, tr in ipairs(shared) do
                        local norm = NormalizeTraitName(tr)
                        if k1 and k1.unknownCount > 0 and not k1.known[norm] then unlocks = unlocks + 1 end
                        if k2 and k2.unknownCount > 0 and not k2.known[norm] then unlocks = unlocks + 1 end
                    end
                    if unlocks > 0 then
                        local cost = self:GetReagentGoldValue(r1) + self:GetReagentGoldValue(r2)
                        pairsOut[#pairsOut + 1] = {
                            r1 = r1,
                            r2 = r2,
                            combo = r1 .. " + " .. r2,
                            shared = shared,
                            unlocks = unlocks,
                            cost = cost,
                            minAmt = math.min(k1.amt or 0, k2.amt or 0),
                        }
                    end
                end
            end
        end
    end

    table.sort(pairsOut, function(a, b)
        if a.unlocks ~= b.unlocks then return a.unlocks > b.unlocks end
        if a.cost ~= b.cost then return a.cost < b.cost end
        if a.minAmt ~= b.minAmt then return a.minAmt > b.minAmt end
        return a.combo < b.combo
    end)
    return pairsOut
end

function KoSAlchemist:FindCheapestLevelingPair()
    local owned = {}
    for rName, info in pairs(self.state.itemSlots or {}) do
        if info.category == "reagent" and (info.totalStack or info.stack or 0) > 0 and REAGENT_TRAITS[rName] then
            owned[#owned + 1] = { name = rName, amt = info.totalStack or info.stack or 0, cost = self:GetReagentGoldValue(rName) }
        end
    end
    table.sort(owned, function(a, b)
        if a.cost ~= b.cost then return a.cost < b.cost end
        return a.amt > b.amt
    end)

    local best = nil
    local maxScan = #owned
    for i = 1, maxScan do
        for j = i + 1, maxScan do
            local a, b = owned[i], owned[j]
            local shared = CountMatchingTraits({ a.name, b.name })
            if #shared > 0 then
                local pairCost = a.cost + b.cost
                local minAmt = math.min(a.amt, b.amt)
                local score = pairCost - math.min(minAmt, 400) * 0.15
                if not best or score < best.score then
                    best = {
                        r1 = a.name,
                        r2 = b.name,
                        combo = a.name .. " + " .. b.name,
                        shared = shared,
                        cost = pairCost,
                        minAmt = minAmt,
                        score = score,
                    }
                end
            end
        end
    end
    return best
end

local function MatchCatalogEntryByText(rawText)
    local clean = CleanEsoItemName(rawText or "")
    if clean == "" then return nil end

    -- Prefer simple 2-reagent exact catalog entries for Daily Writs
    local directMatches = {
        { pat = "essence of health", name = "Essence of Health" },
        { pat = "essence of magicka", name = "Essence of Magicka" },
        { pat = "essence of stamina", name = "Essence of Stamina" },
        { pat = "essence of ravage health", name = "Essence of Ravage Health" },
        { pat = "double ravage health poison", name = "Double Damage Health Poison IX (3-Reag)" },
        { pat = "ravage health poison", name = "Damage Health Poison IX" },
        { pat = "damage health poison", name = "Damage Health Poison IX" },
        { pat = "essence of ravage magicka", name = "Essence of Ravage Magicka" },
        { pat = "ravage magicka poison", name = "Damage Magicka Poison IX" },
        { pat = "damage magicka poison", name = "Damage Magicka Poison IX" },
        { pat = "essence of heroism", name = "Essence of Heroism" },
        { pat = "essence of protection", name = "Essence of Protection" },
        { pat = "essence of vitality", name = "Essence of Vitality" },
        { pat = "vexation poison", name = "Vexation Poison IX" },
        { pat = "heal absorption poison", name = "Heal Absorption Poison IX" },
        { pat = "essence of ravage stamina", name = "Essence of Ravage Stamina" },
        { pat = "ravage stamina poison", name = "Damage Stamina Poison IX" },
        { pat = "damage stamina poison", name = "Damage Stamina Poison IX" },
        { pat = "drain health poison", name = "Drain Health Poison IX" },
        { pat = "essence of lingering health", name = "Essence of Lingering Health" },
        { pat = "essence of spell power", name = "Essence of Spell Power (3-Reag)" },
        { pat = "essence of weapon power", name = "Essence of Weapon Power (3-Reag)" },
        { pat = "essence of immovability", name = "Essence of Immovability" },
        { pat = "essence of speed", name = "Essence of Speed" },
        { pat = "essence of invisibility", name = "Essence of Invisibility" },
        { pat = "essence of detection", name = "Essence of Detection" },
        { pat = "essence of armor", name = "Essence of Armor" },
        { pat = "essence of spell resistance", name = "Essence of Spell Resistance" },
        { pat = "essence of cowardice", name = "Essence of Cowardice" },
        { pat = "essence of vulnerability", name = "Essence of Vulnerability" },
        { pat = "essence of breach", name = "Essence of Breach" },
        { pat = "essence of fracture", name = "Essence of Fracture" },
        { pat = "essence of enervation", name = "Essence of Enervation" },
        { pat = "essence of entrapment", name = "Essence of Entrapment" },
        { pat = "essence of hindrance", name = "Essence of Hindrance" },
        { pat = "essence of uncertainty", name = "Essence of Uncertainty" },
        { pat = "cowardice poison", name = "Cowardice Poison IX" },
        { pat = "entrapment poison", name = "Entrapment Poison IX" },
        { pat = "vulnerability poison", name = "Vulnerability Poison IX" },
        { pat = "uncertainty poison", name = "Uncertainty Poison IX" },
        { pat = "enervation poison", name = "Enervation Poison IX" },
        { pat = "defile poison", name = "Defile Poison IX" },
        { pat = "fracture poison", name = "Fracture Poison IX" },
    }
    -- Catch generic potion/poison names like "Sip of Health", "Dram of Magicka", "Tincture of Stamina", etc.
    local genericMatches = {
        { pat = "of health", name = "Essence of Health", isPoison = false },
        { pat = "of magicka", name = "Essence of Magicka", isPoison = false },
        { pat = "of stamina", name = "Essence of Stamina", isPoison = false },
        { pat = "of ravage health", name = "Essence of Ravage Health", isPoison = false },
        { pat = "of ravage magicka", name = "Essence of Ravage Magicka", isPoison = false },
        { pat = "of ravage stamina", name = "Essence of Ravage Stamina", isPoison = false },
        { pat = "of lingering health", name = "Essence of Lingering Health", isPoison = false },
        { pat = "damage health", name = "Damage Health Poison IX", isPoison = true },
        { pat = "ravage health", name = "Damage Health Poison IX", isPoison = true },
        { pat = "damage magicka", name = "Damage Magicka Poison IX", isPoison = true },
        { pat = "ravage magicka", name = "Damage Magicka Poison IX", isPoison = true },
    }

    local targetName = nil
    for _, dm in ipairs(directMatches) do
        if string.find(clean, dm.pat, 1, true) then
            targetName = dm.name
            break
        end
    end
    if not targetName then
        local textHasPoison = (string.find(clean, "poison", 1, true) ~= nil)
        for _, gm in ipairs(genericMatches) do
            if string.find(clean, gm.pat, 1, true) and (gm.isPoison == textHasPoison) then
                targetName = gm.name
                break
            end
        end
    end
    if not targetName then return nil end
    for _, entry in ipairs(U51_CATALOG) do
        if entry.name == targetName then return entry end
    end
    return nil
end

local function OwnedAmount(self, itemId)
    local name = NAME_BY_ID[itemId]
    return name and (self.state.bagCounts[name] or 0) or 0
end

function KoSAlchemist:ScanActiveDailyWrits()
    local list = {}
    self.state.dailyWrits = list
    if type(GetNumJournalQuests) ~= "function" or type(GetJournalQuestConditionInfo) ~= "function" then return list end
    local step = QUEST_MAIN_STEP_INDEX or 1
    self.state.alchemyQuestNames = self.state.alchemyQuestNames or {}
    local seenNames = self.state.alchemyQuestNames
    for qIdx = 1, (MAX_JOURNAL_QUESTS or GetNumJournalQuests()) do
        local qName = GetJournalQuestInfo(qIdx)
        local isCraftQuest = qName and qName ~= "" and (type(GetJournalQuestType) ~= "function" or QUEST_TYPE_CRAFTING == nil or GetJournalQuestType(qIdx) == QUEST_TYPE_CRAFTING)
        if isCraftQuest then
            local numConds = GetJournalQuestNumConditions(qIdx, step) or 0
            local openRows, isAlchemy, isMaster, otherText = 0, false, false, nil
            for cIdx = 1, numConds do
                -- 4th return is "is a fail condition"; the 5th is "is complete"
                local text, cur, max, isFail, isComplete, _, isVisible, condType = GetJournalQuestConditionInfo(qIdx, step, cIdx)
                if text and text ~= "" and not isFail and isVisible ~= false then
                    local itemId, materialId, craftType, encoded
                    local master = condType ~= nil and condType == QUEST_CONDITION_TYPE_CRAFT_RANDOM_WRIT_ITEM
                    if master then
                        local _
                        itemId, materialId, craftType, _, _, _, _, _, encoded = GetQuestConditionMasterWritInfo(qIdx, step, cIdx)
                    elseif condType ~= nil and (condType == QUEST_CONDITION_TYPE_CRAFT_ITEM or condType == QUEST_CONDITION_TYPE_GATHER_ITEM) then
                        itemId, materialId, craftType = GetQuestConditionItemInfo(qIdx, step, cIdx)
                    end
                    local isMaterial = itemId ~= nil and NAME_BY_ID[itemId] ~= nil
                    if craftType == CRAFTING_TYPE_ALCHEMY or isMaterial then
                        isAlchemy, isMaster = true, isMaster or master
                        cur, max = cur or 0, max or 1
                        if not isComplete and cur < max then
                            openRows = openRows + 1
                            list[#list + 1] = {
                                writType = master and "master_quest" or "daily",
                                questIndex = qIdx, stepIndex = step, conditionIndex = cIdx,
                                questName = qName, name = (master and "[Master] " or "[Daily] ") .. text,
                                curCount = cur, maxCount = max, remaining = max - cur,
                                itemId = itemId, materialId = materialId, encodedTraits = encoded,
                                isMaterial = isMaterial, owned = isMaterial and OwnedAmount(self, itemId) or nil,
                                recipe = (not isMaterial and not master) and MatchCatalogEntryByText(text) or nil,
                                isComplete = false,
                            }
                        end
                    else
                        otherText = otherText or text
                    end
                end
            end
            if isAlchemy then seenNames[qName] = isMaster and "master_quest" or "daily" end
            -- Nothing left to make: the quest is at its delivery step
            local lower = string.lower(qName)
            local kind = seenNames[qName] or ((string.find(lower, "alchemist", 1, true) and string.find(lower, "writ", 1, true)) and "daily") or nil
            if kind and openRows == 0 then
                list[#list + 1] = {
                    writType = kind, questName = qName,
                    name = (kind == "master_quest" and "[Master] " or "[Daily] ") .. (otherText or qName),
                    curCount = 1, maxCount = 1, remaining = 0, isComplete = true,
                }
            end
        end
    end
    return list
end

-- Finds owned reagents that satisfy a writ, using the same checks as the game's own craft advisor.
-- Returns a plan { solv, slots, names } or nil plus a reason.
function KoSAlchemist:SolveQuestWrit(w)
    if not w or w.isComplete or w.isMaterial or not w.itemId then return nil, "Nothing to craft" end
    if w.planSerial == self.state.scanSerial then return w.plan, w.planReason end
    w.planSerial, w.plan, w.planReason = self.state.scanSerial, nil, nil
    local isMaster = w.encodedTraits ~= nil
    if isMaster and not self.state.thirdSlot then
        w.planReason = "Needs Laboratory Use"
        return nil, w.planReason
    end
    local solv = nil
    for _, info in pairs(self.state.solventSlots or {}) do
        if IsAlchemySolventForItemAndMaterialId(info.bagId, info.slotIndex, w.itemId, w.materialId) then solv = info break end
    end
    if not solv then
        local solventName = NAME_BY_ID[w.materialId]
        w.planReason = "Missing: " .. (solventName or "the right solvent")
        return nil, w.planReason
    end
    local pool = {}
    for name, info in pairs(self.state.itemSlots or {}) do
        if info.category == "reagent" and REAGENT_TRAITS[name] then
            if not isMaster or type(DoesAlchemyItemHaveKnownEncodedTrait) ~= "function" or DoesAlchemyItemHaveKnownEncodedTrait(info.bagId, info.slotIndex, w.encodedTraits) then
                pool[#pool + 1] = info
            end
        end
    end
    table.sort(pool, function(a, b) return a.name < b.name end)
    local best, bestCost = nil, nil
    local function Try(a, b, c)
        local result = GetAlchemyResultingItemIdIfKnown(solv.bagId, solv.slotIndex, a.bagId, a.slotIndex, b.bagId, b.slotIndex, c and c.bagId or nil, c and c.slotIndex or nil, w.encodedTraits)
        if result == w.itemId then
            local names = { a.name, b.name, c and c.name or nil }
            local cost = self:ScoreComboGold(names)
            if not best or cost < bestCost then
                best, bestCost = { solv = solv, slots = { a, b, c }, names = names, solventName = solv.name }, cost
            end
        end
    end
    for i = 1, #pool do
        for j = i + 1, #pool do
            if isMaster then
                for k = j + 1, #pool do Try(pool[i], pool[j], pool[k]) end
            else
                Try(pool[i], pool[j])
            end
        end
    end
    w.plan = best
    if not best then w.planReason = "Missing herb or unknown trait" end
    return best, w.planReason
end

-- Crafts what one writ row still needs, and never more
function KoSAlchemist:CraftWrit(w)
    if not w then return false end
    self:ScanInventory()
    -- The scan rebuilt the list: pick the same condition up again
    local fresh = nil
    for _, dw in ipairs(self.state.dailyWrits) do
        if dw.questIndex == w.questIndex and dw.conditionIndex == w.conditionIndex and dw.questName == w.questName and not dw.isComplete then fresh = dw break end
    end
    if not fresh then EmitChat("[KoS Clever Alchemy] That writ no longer needs anything crafted."); return false end
    local plan, reason = self:SolveQuestWrit(fresh)
    if not plan then EmitChat("[KoS Clever Alchemy] Can't craft this writ yet. " .. tostring(reason) .. "."); return false end
    if not IsAtAlchemyStation() then EmitChat("[KoS Clever Alchemy] Ready. Open an Alchemy station to craft: " .. table.concat(plan.names, " + ") .. "."); return false end
    self:StopAllAutomation(nil)
    self:LoadSlots(plan.solv, plan.slots)
    local yield = GetAlchemyResultQuantity(plan.solv.bagId, plan.solv.slotIndex, 1)
    yield = (type(yield) == "number" and yield > 0) and yield or 1
    local ok, crafted = self:CraftSlots(plan.solv, plan.slots, math.ceil(fresh.remaining / yield))
    if ok then EmitChat(string.format("[KoS Clever Alchemy] Crafting %dx for the writ: %s.", crafted, table.concat(plan.names, " + "))) end
    return ok
end

-- Finds every owned-or-not reagent trio that gives exactly these three traits, cheapest first
function KoSAlchemist:IsReagentBanned(name)
    local bans = self.savedVars and self.savedVars.bannedReagents
    if type(bans) ~= "table" then return false end
    return bans[CleanEsoItemName(name)] == true
end

function KoSAlchemist:IsReagentPinned(name)
    local pins = self.savedVars and self.savedVars.pinnedReagents
    if type(pins) ~= "table" then return false end
    return pins[CleanEsoItemName(name)] == true
end

function KoSAlchemist:GetPinnedReagentsList()
    local list = {}
    local pins = self.savedVars and self.savedVars.pinnedReagents
    if type(pins) == "table" then
        for k, v in pairs(pins) do if v then list[#list + 1] = k end end
        table.sort(list)
    end
    return list
end

function KoSAlchemist:GetBannedReagentsList()
    local list = {}
    local bans = self.savedVars and self.savedVars.bannedReagents
    if type(bans) == "table" then
        for k, v in pairs(bans) do if v then list[#list + 1] = k end end
        table.sort(list)
    end
    return list
end

function KoSAlchemist:SetRecipeTag(recipeName, tag)
    if not self.savedVars or not recipeName or recipeName == "" then return end
    if type(self.savedVars.recipeTags) ~= "table" then self.savedVars.recipeTags = {} end
    local cleanTag = string.gsub(tostring(tag or ""), "^%s*(.-)%s*$", "%1")
    if cleanTag == "" or string.lower(cleanTag) == "none" or string.lower(cleanTag) == "clear" then
        self.savedVars.recipeTags[recipeName] = nil
    else
        self.savedVars.recipeTags[recipeName] = cleanTag
    end
    self:Invalidate()
end

function KoSAlchemist:GetRecipeTag(recipeName)
    local tags = self.savedVars and self.savedVars.recipeTags
    if type(tags) ~= "table" or not recipeName then return nil end
    return tags[recipeName]
end

function KoSAlchemist:GetAvailableRecipeTags()
    local seen, out = {}, {}
    for _, t in ipairs(KoSAlchemist.RECIPE_TAG_PRESETS or {}) do
        seen[t] = true
        out[#out + 1] = t
    end
    for _, t in pairs((self.savedVars and self.savedVars.recipeTags) or {}) do
        if type(t) == "string" and t ~= "" and not seen[t] then
            seen[t] = true
            out[#out + 1] = t
        end
    end
    return out
end

function KoSAlchemist:DetectOtherWritAddons()
    local found = {}
    if rawget(_G, "WritCreater") ~= nil or rawget(_G, "DolgubonsLazyWritCreator") ~= nil then
        found[#found + 1] = "Lazy Writ Crafter"
    end
    if rawget(_G, "WritWorthy") ~= nil then
        found[#found + 1] = "WritWorthy"
    end
    return found
end

function KoSAlchemist:ShouldYieldToWritAddons()
    if self.savedVars and self.savedVars.yieldToWritAddons == false then return false end
    return #self:DetectOtherWritAddons() > 0
end

function KoSAlchemist:GetMaxGoldPerVoucher()
    local v = self.savedVars and tonumber(self.savedVars.maxGoldPerVoucher) or 0
    if v and v > 0 then return v end
    return 0
end

function KoSAlchemist:UpdateCharacterSnapshot()
    if not self.savedVars then return end
    if type(GetUnitName) ~= "function" then return end
    local rawChar = GetUnitName("player")
    if not rawChar or rawChar == "" then return end
    local charName = string.gsub(PlainText(rawChar), "%^%a+", "")
    if charName == "" then return end
    if type(self.savedVars.characters) ~= "table" then self.savedVars.characters = {} end
    local fcCopy = {}
    for k, v in pairs(self.state.finishedCounts or {}) do
        if type(v) == "number" and v > 0 then fcCopy[k] = v end
    end
    local readyInfo = self:GetReadySealedWrits()
    local ts = ""
    if type(GetTimeStamp) == "function" and type(GetDateStringFromTimestamp) == "function" then
        local okD, ds = pcall(GetDateStringFromTimestamp, GetTimeStamp())
        if okD and type(ds) == "string" then ts = ds end
    end
    self.savedVars.characters[charName] = {
        alchemyRank = self.state.alchemyRank or 1,
        solventProfRank = self.state.solventProfRank or 1,
        unknownTraits = #(self.state.unknownTraits or {}),
        sealedWrits = #(self.state.writSummary or {}),
        readyWrits = #(readyInfo and readyInfo.ready or {}),
        finishedCounts = fcCopy,
        updatedAt = ts,
    }
end

function KoSAlchemist:GetAltStockCount(entry)
    if not entry or not self.savedVars or type(self.savedVars.characters) ~= "table" then return 0, {} end
    local curName = ""
    if type(GetUnitName) == "function" then
        curName = string.gsub(PlainText(GetUnitName("player") or ""), "%^%a+", "")
    end
    local total, breakdown = 0, {}
    for charName, data in pairs(self.savedVars.characters) do
        if charName ~= curName and type(data) == "table" and type(data.finishedCounts) == "table" then
            local c = 0
            for itemName, qty in pairs(data.finishedCounts) do
                if type(qty) == "number" and qty > 0 and FinishedNameMatchesEntry(entry, itemName) then
                    c = c + qty
                end
            end
            if c > 0 then
                total = total + c
                breakdown[#breakdown + 1] = { name = charName, count = c }
            end
        end
    end
    table.sort(breakdown, function(a, b) return a.name < b.name end)
    return total, breakdown
end

function KoSAlchemist:ShowHerbRulesMenu(anchorCtrl)
    if type(ClearMenu) ~= "function" or type(AddMenuItem) ~= "function" or type(ShowMenu) ~= "function" then
        return
    end
    local bans = self:GetBannedReagentsList()
    local pins = self:GetPinnedReagentsList()
    pcall(ClearMenu)
    if #pins == 0 and #bans == 0 then
        pcall(AddMenuItem, "|c9E957ENo banned or pinned herbs yet.|r", function() end)
        pcall(AddMenuItem, "|c9E957ERight-click any recipe row or use /kosalch ban/pin.|r", function() end)
    else
        for _, h in ipairs(pins) do
            pcall(AddMenuItem, "|c5CE07A[Pinned]|r " .. h .. " (click to unpin)", function()
                if self.savedVars and self.savedVars.pinnedReagents then self.savedVars.pinnedReagents[h] = nil end
                self:Invalidate()
                if self.state.viewMode == "mixer" then self:ComputeMixerResults(); self:SyncMixerUI() end
                self:RefreshStatus()
                self:RenderList()
                EmitChat("[KoS Herbs] Unpinned " .. h .. ".")
            end)
        end
        for _, h in ipairs(bans) do
            pcall(AddMenuItem, "|cE06666[Banned]|r " .. h .. " (click to unban)", function()
                if self.savedVars and self.savedVars.bannedReagents then self.savedVars.bannedReagents[h] = nil end
                self:Invalidate()
                if self.state.viewMode == "mixer" then self:ComputeMixerResults(); self:SyncMixerUI() end
                self:RefreshStatus()
                self:RenderList()
                EmitChat("[KoS Herbs] Unbanned " .. h .. ".")
            end)
        end
        if #pins > 0 then
            pcall(AddMenuItem, "Clear All Pinned Herbs", function()
                if self.savedVars then self.savedVars.pinnedReagents = {} end
                self:Invalidate()
                if self.state.viewMode == "mixer" then self:ComputeMixerResults(); self:SyncMixerUI() end
                self:RefreshStatus()
                self:RenderList()
                EmitChat("[KoS Herbs] Cleared all pinned herbs.")
            end)
        end
        if #bans > 0 then
            pcall(AddMenuItem, "Clear All Banned Herbs", function()
                if self.savedVars then self.savedVars.bannedReagents = {} end
                self:Invalidate()
                if self.state.viewMode == "mixer" then self:ComputeMixerResults(); self:SyncMixerUI() end
                self:RefreshStatus()
                self:RenderList()
                EmitChat("[KoS Herbs] Cleared all banned herbs.")
            end)
        end
    end
    pcall(ShowMenu, anchorCtrl)
end

function KoSAlchemist:SolveTraitSet(wanted, ignoreBans)
    local want, list = {}, {}
    for _, tr in ipairs(wanted) do want[tr] = true end
    for name, traits in pairs(REAGENT_TRAITS) do
        if ignoreBans or not self:IsReagentBanned(name) then
            for _, tr in ipairs(traits) do
                if want[tr] then list[#list + 1] = name break end
            end
        end
    end
    table.sort(list)
    local best = nil
    for i = 1, #list do for j = i + 1, #list do for k = j + 1, #list do
        local names = { list[i], list[j], list[k] }
        local active = ComputeResultTraits(names)
        local ok = (#active == #wanted)
        for _, tr in ipairs(active) do if not want[tr] then ok = false end end
        if ok then
            local missing = {}
            for _, n in ipairs(names) do if not self:FindItemSlot(n) then missing[#missing + 1] = n end end
            local cost = self:ScoreComboGold(names)
            if not best or #missing < #best.missing or (#missing == #best.missing and cost < best.cost) then
                best = { names = names, missing = missing, cost = cost }
            end
        end
    end end end
    return best
end

function KoSAlchemist:ScanMasterWrits()
    local list = {}
    self.state.writSummary = list
    if not BAG_BACKPACK or type(GetBagSize) ~= "function" then return list end
    local learnedIds = (self.savedVars and type(self.savedVars.learnedWritTraitIds) == "table") and self.savedVars.learnedWritTraitIds or nil
    for slotIndex = 0, (GetBagSize(BAG_BACKPACK) or 0) - 1 do
        if ITEMTYPE_MASTER_WRIT and GetItemType(BAG_BACKPACK, slotIndex) == ITEMTYPE_MASTER_WRIT then
            local link = GetItemLink(BAG_BACKPACK, slotIndex, LINK_STYLE_DEFAULT or 0) or ""
            local f = LinkFields(link) or {}
            local base = f[7]
            if base == WRIT_BASE_POTION or base == WRIT_BASE_POISON then
                local desc = type(GenerateMasterWritBaseText) == "function" and GenerateMasterWritBaseText(link) or ""
                desc = string.gsub(PlainText(desc), "%s+", " ")
                local traits, complete, unknownIdIdx = {}, true, nil
                for i = 8, 10 do
                    local tid = f[i]
                    local tr = WRIT_TRAIT_BY_ID[tid] or (learnedIds and learnedIds[tid])
                    if tr then
                        traits[#traits + 1] = tr
                    else
                        complete = false
                        if unknownIdIdx == nil and type(tid) == "number" and tid > 0 then
                            unknownIdIdx = tid
                        elseif unknownIdIdx ~= nil then
                            unknownIdIdx = -1
                        end
                    end
                end
                -- Self-healing U51 writ trait ID learner: if exactly 1 trait ID is unknown, infer it from base text
                if not complete and unknownIdIdx and unknownIdIdx > 0 and desc ~= "" and learnedIds then
                    local knownSet = {}
                    for _, tr in ipairs(traits) do knownSet[tr] = true end
                    local descLow = string.lower(desc)
                    local candidate, candCount = nil, 0
                    for trName in pairs(OPP_TRAIT_MAP) do
                        if not knownSet[trName] and string.find(descLow, trName, 1, true) then
                            candidate = trName
                            candCount = candCount + 1
                        end
                    end
                    if candCount == 1 and candidate then
                        learnedIds[unknownIdIdx] = candidate
                        traits[#traits + 1] = candidate
                        complete = (#traits == 3)
                    end
                end
                local kind = (base == WRIT_BASE_POISON) and "poison" or "potion"
                local vouchers = 0
                if type(GetItemLinkWritVoucherCount) == "function" then
                    local okV, vCount = pcall(GetItemLinkWritVoucherCount, link)
                    if okV and type(vCount) == "number" and vCount > 0 then vouchers = math.floor(vCount) end
                end
                if vouchers <= 0 and desc ~= "" then
                    local parsedV = string.match(string.lower(desc), "(%d+)%s+writ%s+voucher")
                    if parsedV then vouchers = tonumber(parsedV) or 0 end
                end
                list[#list + 1] = {
                    writType = "master", kind = kind, traits = traits, writDesc = desc, vouchers = vouchers,
                    name = "[Master] " .. ((#traits == 3) and table.concat(traits, ", ") or desc),
                    solution = (complete and #traits == 3) and self:SolveTraitSet(traits) or nil,
                    bagId = BAG_BACKPACK, slotIndex = slotIndex, stack = GetSlotStackSize(BAG_BACKPACK, slotIndex) or 1,
                }
            end
        end
    end
    return list
end

function KoSAlchemist:DecodeMasterWritLink(link)
    if not link or link == "" then return nil end
    if ITEMTYPE_MASTER_WRIT and type(GetItemLinkItemType) == "function" then
        local okT, itype = pcall(GetItemLinkItemType, link)
        if not okT or itype ~= ITEMTYPE_MASTER_WRIT then return nil end
    end
    local f = LinkFields(link) or {}
    local base = f[7]
    if base ~= WRIT_BASE_POTION and base ~= WRIT_BASE_POISON then return nil end
    local learnedIds = (self.savedVars and type(self.savedVars.learnedWritTraitIds) == "table") and self.savedVars.learnedWritTraitIds or nil
    local desc = type(GenerateMasterWritBaseText) == "function" and GenerateMasterWritBaseText(link) or ""
    desc = string.gsub(PlainText(desc), "%s+", " ")
    local traits, complete = {}, true
    for i = 8, 10 do
        local tid = f[i]
        local tr = WRIT_TRAIT_BY_ID[tid] or (learnedIds and learnedIds[tid])
        if tr then
            traits[#traits + 1] = tr
        else
            complete = false
        end
    end
    local kind = (base == WRIT_BASE_POISON) and "poison" or "potion"
    local vouchers = 0
    if type(GetItemLinkWritVoucherCount) == "function" then
        local okV, vCount = pcall(GetItemLinkWritVoucherCount, link)
        if okV and type(vCount) == "number" and vCount > 0 then vouchers = math.floor(vCount) end
    end
    if vouchers <= 0 and desc ~= "" then
        local parsedV = string.match(string.lower(desc), "(%d+)%s+writ%s+voucher")
        if parsedV then vouchers = tonumber(parsedV) or 0 end
    end
    return {
        kind = kind,
        traits = traits,
        complete = complete and #traits == 3,
        vouchers = vouchers,
        desc = desc,
    }
end

function KoSAlchemist:AppendMasterWritTooltip(tooltip, itemLink)
    if not tooltip or type(tooltip.AddLine) ~= "function" then return end
    local info = self:DecodeMasterWritLink(itemLink)
    if not info then return end
    if not self.state.itemSlots or next(self.state.itemSlots) == nil then
        self:ScanInventory()
    end
    if type(tooltip.AddVerticalPadding) == "function" then
        pcall(tooltip.AddVerticalPadding, tooltip, 6)
    end
    if type(ZO_Tooltip_AddDivider) == "function" then
        pcall(ZO_Tooltip_AddDivider, tooltip)
    end
    pcall(tooltip.AddLine, tooltip, "|cE0B229KoS Clever Alchemy|r", "ZoFontGameBold")
    local sol = info.complete and self:SolveTraitSet(info.traits) or nil
    if sol then
        local cost = math.floor((tonumber(sol.cost) or 0) + 0.5)
        local gpv = (info.vouchers and info.vouchers > 0) and math.floor((cost / info.vouchers) + 0.5) or 0
        local maxGpv = self:GetMaxGoldPerVoucher()
        local capTag = (maxGpv > 0 and gpv > maxGpv) and " |cFF5E5E[>Cap]|r" or ""
        local srcLabel = self:DetectPricingSource()
        pcall(tooltip.AddLine, tooltip, "|c5CE07ACan Craft:|r " .. tostring(sol.combo or ""), "ZoFontGameSmall")
        if info.vouchers and info.vouchers > 0 then
            pcall(tooltip.AddLine, tooltip, string.format("Est. ~%dg  •  ~%dg/v (%s)%s", cost, gpv, srcLabel, capTag), "ZoFontGameSmall")
        else
            pcall(tooltip.AddLine, tooltip, string.format("Est. ~%dg (%s)", cost, srcLabel), "ZoFontGameSmall")
        end
    elseif not self.state.thirdSlot then
        pcall(tooltip.AddLine, tooltip, "|cFFAD42Needs Laboratory Use passive (3-reagent).|r", "ZoFontGameSmall")
    else
        pcall(tooltip.AddLine, tooltip, "|cFFAD42Missing matching herbs or CP 150 solvent.|r", "ZoFontGameSmall")
    end
end

function KoSAlchemist:HookMasterWritTooltips()
    if self.state.writTooltipHooked then return end
    if type(ZO_PostHook) ~= "function" then return end
    self.state.writTooltipHooked = true
    if ItemTooltip and ItemTooltip.SetBagItem and type(GetItemLink) == "function" then
        ZO_PostHook(ItemTooltip, "SetBagItem", function(tooltip, bagId, slotIndex)
            local okL, link = pcall(GetItemLink, bagId, slotIndex, LINK_STYLE_DEFAULT or 0)
            if okL and link and link ~= "" then
                pcall(KoSAlchemist.AppendMasterWritTooltip, KoSAlchemist, tooltip, link)
            end
        end)
    end
    if ItemTooltip and ItemTooltip.SetLink then
        ZO_PostHook(ItemTooltip, "SetLink", function(tooltip, link)
            if link and link ~= "" then
                pcall(KoSAlchemist.AppendMasterWritTooltip, KoSAlchemist, tooltip, link)
            end
        end)
    end
    if PopupTooltip and PopupTooltip.SetLink then
        ZO_PostHook(PopupTooltip, "SetLink", function(tooltip, link)
            if link and link ~= "" then
                pcall(KoSAlchemist.AppendMasterWritTooltip, KoSAlchemist, tooltip, link)
            end
        end)
    end
end

function KoSAlchemist:ParseWritRequiredCount(desc)
    local lower = string.lower(tostring(desc or ""))
    local n = string.match(lower, "craft%s+(%d+)")
        or string.match(lower, "create%s+(%d+)")
        or string.match(lower, "make%s+(%d+)")
    if n then
        local v = tonumber(n)
        if v and v > 0 then return v end
    end
    for numStr, after in string.gmatch(lower, "(%d+)%s+(%a+)") do
        local v = tonumber(numStr)
        if v and v >= 4 and after ~= "writ" and after ~= "voucher" and after ~= "vouchers" then
            return v
        end
    end
    return 16
end

function KoSAlchemist:GetWritCacheId(w)
    if not w or not w.traits or #w.traits == 0 then return nil end
    local sorted = {}
    for _, tr in ipairs(w.traits) do sorted[#sorted + 1] = string.lower(tostring(tr)) end
    table.sort(sorted)
    return "writ:" .. tostring(w.kind or "potion") .. ":" .. table.concat(sorted, "|")
end

function KoSAlchemist:GetWritKey(w)
    if not w then return nil end
    local cacheId = self:GetWritCacheId(w)
    if not cacheId then return nil end
    local keys = self.savedVars and self.savedVars.potionKeys
    if type(GetAlchemyResultingItemLink) == "function" and w.solution and w.solution.names and #w.solution.names >= 3 then
        local solv = self:FindFirstSolventSlot(w.kind, 8, false)
        if solv then
            local r1 = self:FindItemSlot(w.solution.names[1])
            local r2 = self:FindItemSlot(w.solution.names[2])
            local r3 = self:FindItemSlot(w.solution.names[3])
            if r1 and r2 and r3 then
                local okLink, link = pcall(GetAlchemyResultingItemLink, solv.bagId, solv.slotIndex, r1.bagId, r1.slotIndex, r2.bagId, r2.slotIndex, r3.bagId, r3.slotIndex)
                if okLink and type(link) == "string" and link ~= "" then
                    local key = PotionKey(link)
                    if key then
                        if keys then
                            keys[cacheId] = key
                        end
                        return key
                    end
                end
            end
        end
    end
    if keys and type(keys[cacheId]) == "string" then
        return keys[cacheId]
    end
    return nil
end

local function WritTraitMatchesText(traitName, text)
    local t = string.lower(tostring(traitName or ""))
    local s = string.lower(tostring(text or ""))
    if t == "" or s == "" then return false end
    if string.find(s, t, 1, true) then return true end
    if t == "defiling" or t == "defile" then
        return string.find(s, "defil", 1, true) ~= nil
    elseif t == "ravage health" or t == "damage health" then
        return string.find(s, "ravage health", 1, true) ~= nil or string.find(s, "damage health", 1, true) ~= nil
    elseif t == "ravage magicka" or t == "damage magicka" then
        return string.find(s, "ravage magicka", 1, true) ~= nil or string.find(s, "damage magicka", 1, true) ~= nil
    elseif t == "ravage stamina" or t == "damage stamina" then
        return string.find(s, "ravage stamina", 1, true) ~= nil or string.find(s, "damage stamina", 1, true) ~= nil
    elseif t == "creeping ravage health" or t == "gradual ravage health" then
        return string.find(s, "creeping ravage", 1, true) ~= nil or string.find(s, "gradual ravage", 1, true) ~= nil
    elseif t == "increase power" or t == "spell power" or t == "weapon power" then
        return string.find(s, "major brutality", 1, true) ~= nil or string.find(s, "major sorcery", 1, true) ~= nil or string.find(s, "weapon and spell damage", 1, true) ~= nil or string.find(s, "weapon damage", 1, true) ~= nil or string.find(s, "spell damage", 1, true) ~= nil
    elseif t == "critical" or t == "spell critical" or t == "weapon critical" then
        return string.find(s, "major savagery", 1, true) ~= nil or string.find(s, "major prophecy", 1, true) ~= nil or string.find(s, "critical rating", 1, true) ~= nil
    elseif t == "armor" or t == "increase armor" then
        return string.find(s, "major resolve", 1, true) ~= nil or string.find(s, "physical resistance", 1, true) ~= nil
    elseif t == "spell resistance" then
        return string.find(s, "major ward", 1, true) ~= nil or string.find(s, "spell resistance", 1, true) ~= nil or string.find(s, "spell resist", 1, true) ~= nil
    elseif t == "invisible" or t == "invisibility" then
        return string.find(s, "invisib", 1, true) ~= nil
    elseif t == "unstoppable" or t == "immovable" then
        return string.find(s, "unstoppable", 1, true) ~= nil or string.find(s, "immovable", 1, true) ~= nil or string.find(s, "knockback", 1, true) ~= nil
    elseif t == "protection" then
        return string.find(s, "protection", 1, true) ~= nil
    elseif t == "vulnerability" then
        return string.find(s, "vulnerability", 1, true) ~= nil
    elseif t == "fracture" then
        return string.find(s, "fracture", 1, true) ~= nil or string.find(s, "breach", 1, true) ~= nil
    elseif t == "breach" then
        return string.find(s, "breach", 1, true) ~= nil
    elseif t == "cowardice" then
        return string.find(s, "cowardice", 1, true) ~= nil
    elseif t == "hindrance" then
        return string.find(s, "hindrance", 1, true) ~= nil or string.find(s, "snare", 1, true) ~= nil or string.find(s, "slow", 1, true) ~= nil
    elseif t == "enervation" then
        return string.find(s, "enervation", 1, true) ~= nil
    elseif t == "uncertainty" then
        return string.find(s, "uncertainty", 1, true) ~= nil
    elseif t == "entrapment" then
        return string.find(s, "entrapment", 1, true) ~= nil or string.find(s, "immobiliz", 1, true) ~= nil or string.find(s, "stun", 1, true) ~= nil
    elseif t == "vitality" then
        return string.find(s, "vitality", 1, true) ~= nil
    elseif t == "heroism" then
        return string.find(s, "heroism", 1, true) ~= nil
    elseif t == "timidity" then
        return string.find(s, "timidity", 1, true) ~= nil
    elseif t == "speed" then
        return string.find(s, "expedition", 1, true) ~= nil or string.find(s, "speed", 1, true) ~= nil
    elseif t == "detection" then
        return string.find(s, "detection", 1, true) ~= nil
    end
    return false
end

local function ExtractWritProductName(desc)
    local lower = string.lower(PlainText(tostring(desc or "")))
    lower = string.gsub(lower, "%s+", " ")
    local name = string.match(lower, "craft%s+%d+%s+(.-)%s+with%s+the%s+following")
        or string.match(lower, "create%s+%d+%s+(.-)%s+with%s+the%s+following")
        or string.match(lower, "make%s+%d+%s+(.-)%s+with%s+the%s+following")
        or string.match(lower, "craft%s+a%s+(.-)%s+with%s+the%s+following")
        or string.match(lower, "craft%s+an%s+(.-)%s+with%s+the%s+following")
    if name then
        name = string.gsub(name, "^%s*(.-)%s*$", "%1")
        if name ~= "" then return name end
    end
    return nil
end

function KoSAlchemist:GetReadySealedWrits()
    local ready, readyMap, toCraft = {}, {}, {}
    local reserved = {}
    local reservedSlots = {}
    local simBag = {}
    local shortages = {}
    local missingSolvents = {}
    local blockedWrits = 0
    local overCapWrits = 0
    local totalVouchers = 0
    local totalEstGold = 0
    local costedVouchers = 0
    local maxGpv = self:GetMaxGoldPerVoucher()
    for k, v in pairs(self.state.bagCounts or {}) do simBag[k] = v end
    local byKey = self.state.finishedByKey or {}
    local fItems = self.state.finishedItems or {}
    local sealed = self.state.writSummary or {}
    for _, w in ipairs(sealed) do
        local reqQty = self:ParseWritRequiredCount(w.writDesc)
        local key = self:GetWritKey(w)
        local isReady = false
        if key then
            local avail = (byKey[key] or 0) - (reserved[key] or 0)
            if avail >= reqQty then
                reserved[key] = (reserved[key] or 0) + reqQty
                isReady = true
                w.matchMode = "key"
                ready[#ready + 1] = w
                if w.bagId ~= nil and w.slotIndex ~= nil then
                    readyMap[tostring(w.bagId) .. ":" .. tostring(w.slotIndex)] = true
                end
            end
        end
        if not isReady and #fItems > 0 then
            local wantCat = (w.kind == "poison") and "finished_poison" or "finished_potion"
            local wantName = ExtractWritProductName(w.writDesc)
            local wantTraits = w.traits or {}
            for _, item in ipairs(fItems) do
                local slotKey = tostring(item.bagId) .. ":" .. tostring(item.slotIndex)
                local availSlot = (item.stack or 0) - (reservedSlots[slotKey] or 0)
                local cpOk = (item.reqCP == 150)
                if cpOk and item.category == wantCat and availSlot >= reqQty then
                    local nameOk = true
                    if wantName and wantName ~= "" then
                        nameOk = (item.name == wantName)
                    end
                    local traitsOk = false
                    if #wantTraits == 3 and item.effectText and item.effectText ~= "" then
                        traitsOk = true
                        for _, tr in ipairs(wantTraits) do
                            if not WritTraitMatchesText(tr, item.effectText) then
                                traitsOk = false
                                break
                            end
                        end
                    end
                    if nameOk and traitsOk then
                        reservedSlots[slotKey] = (reservedSlots[slotKey] or 0) + reqQty
                        if item.key then
                            reserved[item.key] = (reserved[item.key] or 0) + reqQty
                        end
                        isReady = true
                        w.matchMode = "fallback"
                        ready[#ready + 1] = w
                        if w.bagId ~= nil and w.slotIndex ~= nil then
                            readyMap[tostring(w.bagId) .. ":" .. tostring(w.slotIndex)] = true
                        end
                        break
                    end
                end
            end
        end
        if not isReady then
            local solv = self:FindFirstSolventSlot(w.kind, 8, false)
            local yield = math.max(1, self:GetBatchMultiplier(w.kind))
            local craftsNeeded = math.max(1, math.ceil(reqQty / yield))
            local sol = w.solution
            if not sol and w.traits and #w.traits == 3 then
                sol = self:SolveTraitSet(w.traits, true)
                w.solution = sol
            end
            if sol and sol.names and #sol.names >= 3 then
                local unitCost = (type(sol.cost) == "number") and sol.cost or self:ScoreComboGold(sol.names)
                w.estTotalCost = unitCost * craftsNeeded
                if type(w.vouchers) == "number" and w.vouchers > 0 then
                    w.goldPerVoucher = w.estTotalCost / w.vouchers
                else
                    w.goldPerVoucher = nil
                end
            end
            local simOk = false
            if self.state.thirdSlot and solv and sol and sol.names and #sol.names >= 3 then
                local solvKey = CleanEsoItemName(solv.name)
                if (simBag[solvKey] or 0) >= craftsNeeded then
                    local allEnough = true
                    for _, rn in ipairs(sol.names) do
                        local rk = CleanEsoItemName(rn)
                        if (simBag[rk] or 0) < craftsNeeded then
                            allEnough = false
                            shortages[rk] = (shortages[rk] or 0) + (craftsNeeded - (simBag[rk] or 0))
                        end
                    end
                    if allEnough then
                        simBag[solvKey] = (simBag[solvKey] or 0) - craftsNeeded
                        for _, rn in ipairs(sol.names) do
                            local rk = CleanEsoItemName(rn)
                            simBag[rk] = (simBag[rk] or 0) - craftsNeeded
                        end
                        simOk = true
                    end
                else
                    missingSolvents[solvKey] = (missingSolvents[solvKey] or 0) + (craftsNeeded - (simBag[solvKey] or 0))
                end
            elseif not solv then
                local sName = (w.kind == "poison") and "alkahest" or "lorkhan's tears"
                missingSolvents[sName] = (missingSolvents[sName] or 0) + craftsNeeded
            end
            if w.vouchers and type(w.vouchers) == "number" and w.vouchers > 0 then
                totalVouchers = totalVouchers + w.vouchers
                if type(w.estTotalCost) == "number" and w.estTotalCost > 0 then
                    totalEstGold = totalEstGold + w.estTotalCost
                    costedVouchers = costedVouchers + w.vouchers
                end
            end
            w.overGpvCap = (maxGpv > 0 and type(w.goldPerVoucher) == "number" and w.goldPerVoucher > maxGpv) == true
            if simOk and not w.overGpvCap then
                toCraft[#toCraft + 1] = { writ = w, reqQty = reqQty, craftsNeeded = craftsNeeded, cacheId = self:GetWritCacheId(w) }
            elseif w.overGpvCap then
                overCapWrits = overCapWrits + 1
            else
                blockedWrits = blockedWrits + 1
            end
        end
    end
    local avgGpv = (costedVouchers > 0) and (totalEstGold / costedVouchers) or 0
    return {
        ready = ready,
        readyMap = readyMap,
        toCraft = toCraft,
        totalSealed = #sealed,
        blockedWrits = blockedWrits,
        overCapWrits = overCapWrits,
        totalVouchers = totalVouchers,
        totalEstGold = totalEstGold,
        avgGpv = avgGpv,
        shortages = shortages,
        missingSolvents = missingSolvents,
    }
end

local UNKNOWN_ALCHEMY_WRIT_ITEM_ID = 217922

function KoSAlchemist:HasActiveAlchemyMasterWritQuest()
    if type(GetNumJournalQuests) ~= "function" or type(GetJournalQuestInfo) ~= "function" then
        return false, nil, false
    end
    local step = QUEST_MAIN_STEP_INDEX or 1
    local maxQuests = MAX_JOURNAL_QUESTS or GetNumJournalQuests()
    if type(maxQuests) ~= "number" or maxQuests <= 0 then
        return false, nil, false
    end
    for qIdx = 1, maxQuests do
        local qName = GetJournalQuestInfo(qIdx)
        if qName and qName ~= "" then
            local isMasterAlch = (self.state and self.state.alchemyQuestNames and self.state.alchemyQuestNames[qName] == "master_quest") == true
            local isCraftQuest = (type(GetJournalQuestType) ~= "function")
                or (QUEST_TYPE_CRAFTING == nil)
                or (GetJournalQuestType(qIdx) == QUEST_TYPE_CRAFTING)
            local hasUnfinishedCraft = false
            local sawDeliver = false
            if isCraftQuest and type(GetJournalQuestNumConditions) == "function" and type(GetJournalQuestConditionInfo) == "function" then
                local numConds = GetJournalQuestNumConditions(qIdx, step) or 0
                for cIdx = 1, numConds do
                    local text, cur, max, isFail, isComplete, _, isVisible, condType = GetJournalQuestConditionInfo(qIdx, step, cIdx)
                    if text and text ~= "" and not isFail and isVisible ~= false then
                        if QUEST_CONDITION_TYPE_CRAFT_RANDOM_WRIT_ITEM ~= nil and condType == QUEST_CONDITION_TYPE_CRAFT_RANDOM_WRIT_ITEM then
                            if type(GetQuestConditionMasterWritInfo) == "function" then
                                local _, _, craftType = GetQuestConditionMasterWritInfo(qIdx, step, cIdx)
                                if craftType == CRAFTING_TYPE_ALCHEMY then
                                    isMasterAlch = true
                                    if not isComplete and (cur or 0) < (max or 1) then
                                        hasUnfinishedCraft = true
                                    end
                                end
                            end
                        else
                            local low = string.lower(text)
                            if string.find(low, "deliver", 1, true) or string.find(low, "rolis", 1, true) or string.find(low, "faustina", 1, true) then
                                sawDeliver = true
                            elseif (string.find(low, "craft", 1, true) or string.find(low, "create", 1, true)) and not isComplete and (cur or 0) < (max or 1) then
                                hasUnfinishedCraft = true
                            end
                        end
                    end
                end
            end
            if isMasterAlch then
                local readyToDeliver = (sawDeliver == true) or (not hasUnfinishedCraft)
                return true, qName, readyToDeliver
            end
        end
    end
    return false, nil, false
end

function KoSAlchemist:UpdateWritTurnInOverlay(cachedInfo)
    local overlay = (self.state.ui and self.state.ui.turnInOverlay) or SafeGetControl("KoSAlchemistWritTurnInBtn")
    if not overlay then return end
    local btn = (self.state.ui and self.state.ui.turnInActionBtn) or SafeGetControl("KoSAlchemistWritTurnInBtnActionBtn")
    local stepLabel = (self.state.ui and self.state.ui.turnInStepLabel) or SafeGetControl("KoSAlchemistWritTurnInBtnStepLabel")
    local bg = (self.state.ui and self.state.ui.turnInBg) or SafeGetControl("KoSAlchemistWritTurnInBtnBg")
    local enabled = (not self.savedVars) or (self.savedVars.showTurnInOverlay ~= false)
    local info = cachedInfo or self:GetReadySealedWrits()
    local count = #info.ready
    local hasActive, _, readyToDeliver = self:HasActiveAlchemyMasterWritQuest()
    local turnIn = self.state.pendingWritTurnIn
    local pendingActive = (turnIn and turnIn.active and GetNowMs() <= (turnIn.expiresMs or 0)) == true
    local stepTwo = (hasActive == true) or pendingActive
    if hasActive and not readyToDeliver then
        if btn then
            btn:SetText("Quest Incomplete")
        end
        if stepLabel then
            stepLabel:SetText("|cFF6666Need to craft! Use Alchemy table|r")
        end
        if bg and bg.SetEdgeColor then
            bg:SetEdgeColor(0.66, 0.01, 0.01, 1.0)
        end
    elseif stepTwo then
        if btn then
            if count > 0 then
                btn:SetText(string.format("Quest Active (%d More Left)", count))
            else
                btn:SetText("Quest Active (Turning In)")
            end
        end
        if stepLabel then
            stepLabel:SetText("|c5CE07AStep 2: Press E on Rolis / Faustina|r")
        end
        if bg and bg.SetEdgeColor then
            bg:SetEdgeColor(0.36, 0.88, 0.48, 0.98)
        end
    else
        if btn then
            btn:SetText(string.format("Turn In Next Writ (%d Left)", count))
        end
        if stepLabel then
            stepLabel:SetText("|cE8C635Step 1: Click button to start writ|r")
        end
        if bg and bg.SetEdgeColor then
            bg:SetEdgeColor(0.91, 0.78, 0.21, 1.0)
        end
    end
    local shouldShow = enabled and (count > 0 or stepTwo)
    overlay:SetHidden(not shouldShow)
    if shouldShow and overlay.BringToTop then
        overlay:BringToTop()
    end
end

function KoSAlchemist:GetUnknownAlchemyWrits()
    local slots, total = {}, 0
    if not BAG_BACKPACK or type(GetBagSize) ~= "function" then
        return slots, 0
    end
    local bagId = BAG_BACKPACK
    local bagSize = GetBagSize(bagId)
    if type(bagSize) ~= "number" or bagSize <= 0 then
        return slots, 0
    end
    for slotIndex = 0, bagSize - 1 do
        local stack = (type(GetSlotStackSize) == "function" and GetSlotStackSize(bagId, slotIndex)) or 0
        if stack > 0 then
            local itemType = (type(GetItemType) == "function" and GetItemType(bagId, slotIndex)) or nil
            local isMasterWrit = (ITEMTYPE_MASTER_WRIT ~= nil and itemType == ITEMTYPE_MASTER_WRIT)
            if not isMasterWrit then
                local itemId = (type(GetItemId) == "function" and GetItemId(bagId, slotIndex)) or nil
                local rawName = (type(GetItemName) == "function" and GetItemName(bagId, slotIndex)) or ""
                if rawName == "" and type(GetItemLink) == "function" and type(GetItemLinkName) == "function" then
                    local link = GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT or 0) or ""
                    if link ~= "" then
                        rawName = GetItemLinkName(link) or ""
                    end
                end
                local cleanName = CleanEsoItemName(rawName)
                local nameMatch = (cleanName == "unknown alchemy writ"
                    or string.find(cleanName, "unknown alchemy writ", 1, true) ~= nil)
                local idMatch = (itemId == UNKNOWN_ALCHEMY_WRIT_ITEM_ID)
                local isContainer = (ITEMTYPE_CONTAINER ~= nil and itemType == ITEMTYPE_CONTAINER)
                    or (ITEMTYPE_CONTAINER_CURRENCY ~= nil and itemType == ITEMTYPE_CONTAINER_CURRENCY)
                local isConsumable = (type(IsItemConsumable) == "function" and IsItemConsumable(bagId, slotIndex)) == true
                if (nameMatch or idMatch) and (isContainer or isConsumable or itemType == nil or idMatch or nameMatch) then
                    total = total + stack
                    slots[#slots + 1] = {
                        bagId = bagId,
                        slotIndex = slotIndex,
                        stack = stack,
                        name = rawName ~= "" and rawName or "Unknown Alchemy Writ",
                        itemType = itemType,
                        itemId = itemId,
                    }
                end
            end
        end
    end
    return slots, total
end

local AUTO_OPEN_WRIT_DELAY_MS = 750

local function CanSafelyOpenUnknownWrit()
    if type(IsUnitInCombat) == "function" and IsUnitInCombat("player") then
        return false, "You can't open an Unknown Alchemy Writ while in combat."
    end
    if type(GetCraftingInteractionType) == "function" and CRAFTING_TYPE_INVALID ~= nil and GetCraftingInteractionType() ~= CRAFTING_TYPE_INVALID then
        return false, "Step away from the crafting table before opening Unknown Alchemy Writs."
    end
    if type(GetNumBagFreeSlots) == "function" and BAG_BACKPACK ~= nil and GetNumBagFreeSlots(BAG_BACKPACK) == 0 then
        return false, "Your backpack is full. Free up a slot before opening Unknown Alchemy Writs."
    end
    return true, nil
end

function KoSAlchemist:StopAutoOpenUnknownWrits(message)
    local ao = self.state.autoOpenWrits
    if ao then
        ao.active = false
        ao.token = (ao.token or 0) + 1
        ao.stallCount = 0
    end
    if message and message ~= "" then
        EmitChat("[KoS Writs] " .. message)
    end
    self:UpdateWritsBar()
    self:ScheduleBagRefresh()
end

function KoSAlchemist:StepAutoOpenUnknownWrits(expectedToken)
    local ao = self.state.autoOpenWrits
    if not ao or not ao.active or ao.token ~= expectedToken then return end
    local okSafe, why = CanSafelyOpenUnknownWrit()
    if not okSafe then
        self:StopAutoOpenUnknownWrits(why)
        return
    end
    local slots, curTotal = self:GetUnknownAlchemyWrits()
    if ao.awaitingBagChange then
        ao.awaitingBagChange = false
        if curTotal < (ao.lastCount or 0) then
            local diff = (ao.lastCount or 0) - curTotal
            ao.opened = (ao.opened or 0) + diff
            ao.stallCount = 0
            if curTotal > 0 then
                EmitChat(string.format("[KoS Writs] Opened Unknown Alchemy Writ (%d left in bag).", curTotal), true)
            end
        else
            ao.stallCount = (ao.stallCount or 0) + 1
            if ao.stallCount >= 2 then
                self:StopAutoOpenUnknownWrits("Stopped opening: box did not open (close crafting table/menus and try again).")
                return
            end
        end
    end
    if curTotal == 0 or #slots == 0 then
        local done = ao.opened or 0
        if done > 0 then
            self:StopAutoOpenUnknownWrits(string.format("Finished opening %d Unknown Alchemy Writ(s).", done))
        else
            self:StopAutoOpenUnknownWrits("No Unknown Alchemy Writ containers found in your backpack.")
        end
        return
    end
    ao.lastCount = curTotal
    ao.awaitingBagChange = true
    self:UpdateWritsBar()
    local target = slots[1]
    local okUse = true
    if type(IsProtectedFunction) == "function" and IsProtectedFunction("UseItem") then
        okUse = CallSecureProtected("UseItem", target.bagId, target.slotIndex)
    elseif type(UseItem) == "function" then
        UseItem(target.bagId, target.slotIndex)
    else
        okUse = false
    end
    if okUse == false then
        self:StopAutoOpenUnknownWrits("The game blocked opening the next box. Click 'Open Unknown' directly or use your keybind.")
        return
    end
    self:ScheduleBagRefresh()
    if type(zo_callLater) == "function" then
        local myToken = ao.token
        zo_callLater(function()
            KoSAlchemist:StepAutoOpenUnknownWrits(myToken)
        end, AUTO_OPEN_WRIT_DELAY_MS)
    else
        self:StopAutoOpenUnknownWrits(nil)
    end
end

function KoSAlchemist:ToggleAutoOpenUnknownWrits()
    local ao = self.state.autoOpenWrits
    if ao and ao.active then
        self:StopAutoOpenUnknownWrits("Stopped opening Unknown Alchemy Writs.")
        return false
    end
    local okSafe, why = CanSafelyOpenUnknownWrit()
    if not okSafe then
        EmitChat("[KoS Writs] " .. why)
        self:UpdateWritsBar()
        return false
    end
    local slots, total = self:GetUnknownAlchemyWrits()
    if total == 0 or #slots == 0 then
        self:UpdateWritsBar()
        EmitChat("[KoS Writs] No Unknown Alchemy Writ containers found in your backpack.")
        return false
    end
    ao.active = true
    ao.token = (ao.token or 0) + 1
    ao.lastCount = total
    ao.stallCount = 0
    ao.opened = 0
    ao.awaitingBagChange = false
    self:UpdateWritsBar()
    self:StepAutoOpenUnknownWrits(ao.token)
    return true
end

function KoSAlchemist:OpenNextUnknownWrit()
    local okSafe, why = CanSafelyOpenUnknownWrit()
    if not okSafe then
        EmitChat("[KoS Writs] " .. why)
        return false
    end
    local slots, total = self:GetUnknownAlchemyWrits()
    if total == 0 or #slots == 0 then
        self:UpdateWritsBar()
        EmitChat("[KoS Writs] No Unknown Alchemy Writ containers found in your backpack.")
        return false
    end
    local target = slots[1]
    local ok = true
    if type(IsProtectedFunction) == "function" and IsProtectedFunction("UseItem") then
        ok = CallSecureProtected("UseItem", target.bagId, target.slotIndex)
    elseif type(UseItem) == "function" then
        UseItem(target.bagId, target.slotIndex)
    else
        ok = false
    end
    if ok == false then
        EmitChat("[KoS Writs] The game blocked UseItem(). Click 'Open Unknown' directly or use your keybind.")
        return false
    end
    self:ScheduleBagRefresh()
    return true
end

function KoSAlchemist:UpdateWritsBar(cachedInfo)
    local ui = self.state.ui
    if not ui or not ui.writsBar then return end
    local info = cachedInfo or self:GetReadySealedWrits()
    local _, unknownTotal = self:GetUnknownAlchemyWrits()
    if ui.writsSummaryLabel then
        local shortTag = ((info.blockedWrits or 0) > 0) and string.format(" • |cE06666Short:%d|r", info.blockedWrits) or ""
        if (info.overCapWrits or 0) > 0 then
            shortTag = shortTag .. string.format(" • |cFFAD42>%dg:%d|r", self:GetMaxGoldPerVoucher(), info.overCapWrits)
        end
        local profitTag = ""
        if (info.totalVouchers or 0) > 0 then
            if (info.totalEstGold or 0) > 0 then
                profitTag = string.format(" • |cE0B229%dv ~%dg (%.0fg/v)|r", info.totalVouchers, math.floor(info.totalEstGold + 0.5), info.avgGpv or 0)
            else
                profitTag = string.format(" • |cE0B229%dv|r", info.totalVouchers)
            end
        end
        if unknownTotal > 0 then
            ui.writsSummaryLabel:SetText(string.format("U:|cC586FF%d|r S:%d |c5CE07AR:%d|r |cE0B229C:%d|r%s%s", unknownTotal, info.totalSealed, #info.ready, #info.toCraft, profitTag, shortTag))
        else
            ui.writsSummaryLabel:SetText(string.format("S:%d • |c5CE07AR:%d|r • |cE0B229C:%d|r%s%s", info.totalSealed, #info.ready, #info.toCraft, profitTag, shortTag))
        end
    end
    if ui.writsCapFilterBtn then
        local capOn = (self.savedVars and self.savedVars.writsCapOnly == true)
        ui.writsCapFilterBtn:SetText(capOn and "Cap Only: ON" or "Cap Only: OFF")
    end
    if ui.writsOpenUnknownBtn then
        local ao = self.state.autoOpenWrits
        if ao and ao.active then
            ui.writsOpenUnknownBtn:SetText(string.format("Stop Opening (%d Left)", unknownTotal))
            if ui.writsOpenUnknownBtn.SetEnabled then
                ui.writsOpenUnknownBtn:SetEnabled(true)
            end
        else
            ui.writsOpenUnknownBtn:SetText(string.format("Open Unknown (%d)", unknownTotal))
            if ui.writsOpenUnknownBtn.SetEnabled then
                ui.writsOpenUnknownBtn:SetEnabled(unknownTotal > 0)
            end
        end
    end
    if ui.writsTurnInToggleBtn then
        local on = (not self.savedVars) or (self.savedVars.showTurnInOverlay ~= false)
        ui.writsTurnInToggleBtn:SetText(on and "Turn-In Bar: ON" or "Turn-In Bar: OFF")
    end
    local confirming = self.state.confirm and self.state.confirm.what == "precraft"
    if ui.writsPreCraftBtn and not (self.state.preCraftWrits and self.state.preCraftWrits.active) and not confirming then
        if #info.toCraft > 0 then
            ui.writsPreCraftBtn:SetText(string.format("Pre-Craft All (%d)", #info.toCraft))
        else
            ui.writsPreCraftBtn:SetText("Pre-Craft All Writs")
        end
    end
end

local ROLIS_PORT_TARGETS = {
    {
        id = "elden",
        label = "Elden Root (AD)",
        shrine = "Elden Root Wayshrine",
        city = "elden root",
        zone = "Grahtwood",
        exclude = { "temple" },
        tip = "Ground-level Elden Root Wayshrine south of the tree, near the writ drop-off. Tip: Snugpod house is even closer if you own it.",
    },
    {
        id = "mournhold",
        label = "Mournhold (EP)",
        shrine = "Mournhold Wayshrine",
        city = "mournhold",
        zone = "Deshaan",
        exclude = {},
        tip = "Southeastern Mournhold Wayshrine near the crafting writ drop-off area.",
    },
    {
        id = "wayrest",
        label = "Wayrest (DC)",
        shrine = "Wayrest Wayshrine",
        city = "wayrest",
        zone = "Stormhaven",
        exclude = { "sewer" },
        tip = "Wayrest Wayshrine in Stormhaven; head east across the bridge to the writ carts.",
    },
}

local function GetRolisPortTarget(targetId)
    local key = string.lower(tostring(targetId or ""))
    for _, t in ipairs(ROLIS_PORT_TARGETS) do
        if t.id == key or t.city == key then return t end
    end
    if key == "er" or key == "eldenroot" or key == "grahtwood" or key == "ad" then return ROLIS_PORT_TARGETS[1] end
    if key == "mh" or key == "deshaan" or key == "ep" then return ROLIS_PORT_TARGETS[2] end
    if key == "wr" or key == "stormhaven" or key == "dc" then return ROLIS_PORT_TARGETS[3] end
    return nil
end

function KoSAlchemist:FindWritTurnInNode(targetId)
    local target = GetRolisPortTarget(targetId)
    if not target then return nil, false, nil, nil, nil end
    if type(GetNumFastTravelNodes) ~= "function" or type(GetFastTravelNodeInfo) ~= "function" then
        return nil, false, target.shrine, nil, target
    end
    local total = GetNumFastTravelNodes() or 0
    local wantExact = string.lower(target.shrine)
    local wayshrineType = rawget(_G, "POI_TYPE_WAYSHRINE")
    local fallbackIdx, fallbackKnown, fallbackName = nil, false, nil
    local function isExcluded(lowerName)
        for _, bad in ipairs(target.exclude or {}) do
            if string.find(lowerName, bad, 1, true) then return true end
        end
        return false
    end
    for i = 1, total do
        local known, name, _, _, _, _, poiType = GetFastTravelNodeInfo(i)
        if name and name ~= "" then
            local lower = string.lower(name)
            local isShrineType = (wayshrineType == nil) or (poiType == wayshrineType)
            if isShrineType and not isExcluded(lower) then
                if lower == wantExact then
                    local cost = (type(GetRecallCost) == "function") and (select(2, pcall(GetRecallCost, i))) or nil
                    return i, (known == true), name, tonumber(cost), target
                end
                if not fallbackIdx and string.find(lower, target.city, 1, true) and string.find(lower, "wayshrine", 1, true) then
                    fallbackIdx, fallbackKnown, fallbackName = i, (known == true), name
                end
            end
        end
    end
    if fallbackIdx then
        local cost = (type(GetRecallCost) == "function") and (select(2, pcall(GetRecallCost, fallbackIdx))) or nil
        return fallbackIdx, fallbackKnown, fallbackName, tonumber(cost), target
    end
    return nil, false, target.shrine, nil, target
end

function KoSAlchemist:UpdateWritTravelBar()
    local ui = self.state and self.state.ui
    if not ui or not ui.writTravelBar then return end
    local btnMap = {
        elden = ui.portEldenBtn,
        mournhold = ui.portMournholdBtn,
        wayrest = ui.portWayrestBtn,
    }
    for _, target in ipairs(ROLIS_PORT_TARGETS) do
        local btn = btnMap[target.id]
        if btn then
            local nodeIdx, known, nodeName, cost = self:FindWritTurnInNode(target.id)
            btn:SetText(target.label)
            if btn.SetEnabled then pcall(btn.SetEnabled, btn, nodeIdx ~= nil and known == true) end
            if nodeIdx and known then
                local costLine = (cost and cost > 0)
                    and string.format("Recall cost: ~%dg (free from a wayshrine).", cost)
                    or "Travel cost: Free."
                SetTooltipText(btn, string.format("%s — %s", tostring(nodeName or target.shrine), target.zone), target.tip .. " " .. costLine)
            elseif nodeIdx then
                SetTooltipText(btn, string.format("%s (Undiscovered)", target.shrine), "Visit this wayshrine in " .. target.zone .. " once on this character to unlock quick travel.")
            else
                SetTooltipText(btn, string.format("%s (%s)", target.shrine, target.zone), target.tip .. " Wayshrine not found on this client locale.")
            end
        end
    end
end

function KoSAlchemist:PortToWritTurnIn(targetId)
    local nodeIdx, known, nodeName, cost, target = self:FindWritTurnInNode(targetId)
    if not target then
        EmitChat("[KoS Travel] Unknown destination. Try /kosalch port elden, mournhold, or wayrest.")
        return false
    end
    if type(IsUnitInCombat) == "function" and IsUnitInCombat("player") then
        EmitChat("[KoS Travel] Cannot fast travel while in combat.")
        return false
    end
    if not nodeIdx then
        EmitChat(string.format("[KoS Travel] Could not locate %s (%s).", target.shrine, target.zone))
        return false
    end
    if not known then
        EmitChat(string.format("[KoS Travel] %s is not discovered on this character yet.", tostring(nodeName or target.shrine)))
        return false
    end
    if type(FastTravelToNode) ~= "function" then
        EmitChat("[KoS Travel] Fast travel API is unavailable right now.")
        return false
    end
    local costTxt = (cost and cost > 0) and string.format(" (~%dg)", cost) or " (Free)"
    EmitChat(string.format("[KoS Travel] Traveling to %s (%s)%s...", tostring(nodeName or target.shrine), target.zone, costTxt))
    local ok, err = pcall(FastTravelToNode, nodeIdx)
    if not ok then
        EmitChat("[KoS Travel] Travel failed: " .. tostring(err))
        return false
    end
    return true
end

function KoSAlchemist:UpdateWritEmptyCard()
    local ui = self.state and self.state.ui
    if not ui or not ui.writEmptyRulesLabel then return end
    local sv = self.savedVars or {}
    local bankTxt = (sv.autoBankPullWrits == true) and "|c5CE07AON|r" or "|c9E957EOFF|r"
    local yieldTxt = (sv.yieldToWritAddons ~= false) and "|c5CE07AON|r" or "|c9E957EOFF|r"
    local mg = self:GetMaxGoldPerVoucher()
    local capTxt = (mg > 0) and string.format("|cE0B229%dg/v|r", mg) or "Off"
    local _, unknownTotal = self:GetUnknownAlchemyWrits()
    local unkTxt = (unknownTotal > 0) and string.format("|cC586FF%d|r", unknownTotal) or "0"
    ui.writEmptyRulesLabel:SetText(string.format("Bank Pull: %s  •  Yield Writs: %s  •  Max g/v: %s  •  Unknown: %s", bankTxt, yieldTxt, capTxt, unkTxt))
end

local PRECRAFT_CHAIN_DELAY_MS = 250

function KoSAlchemist:StepPreCraftWrits(expectedToken)
    local pc = self.state.preCraftWrits
    if not pc or not pc.active or (expectedToken ~= nil and expectedToken ~= self.state.automationToken) then return end
    pc.pendingStep = false
    if not IsAtAlchemyStation() then self:StopAllAutomation("Left Alchemy station."); return end
    if type(IsPerformingCraftProcess) == "function" and IsPerformingCraftProcess() then
        self:QueueStep(pc, "StepPreCraftWrits", PRECRAFT_CHAIN_DELAY_MS)
        return
    end
    self:ScanInventory()
    while #pc.queue > 0 do
        local item = table.remove(pc.queue, 1)
        local w = item.writ
        local reqQty = item.reqQty or self:ParseWritRequiredCount(w and w.writDesc)
        local solv = w and self:FindFirstSolventSlot(w.kind, 8, false) or nil
        if not w or not solv then
            pc.skipped = (pc.skipped or 0) + 1
            EmitChat("[KoS Pre-Craft] Skipped writ (missing CP 150 solvent): " .. tostring(w and w.name or "Unknown"))
        elseif not self.state.thirdSlot then
            self:StopAllAutomation("Needs Laboratory Use passive for 3-reagent Master Writs.")
            return
        else
            local sol = w.solution
            local r1 = sol and sol.names and sol.names[1] and self:FindItemSlot(sol.names[1]) or nil
            local r2 = sol and sol.names and sol.names[2] and self:FindItemSlot(sol.names[2]) or nil
            local r3 = sol and sol.names and sol.names[3] and self:FindItemSlot(sol.names[3]) or nil
            if (not r1 or not r2 or not r3) and w.traits and #w.traits == 3 then
                local freshSol = self:SolveTraitSet(w.traits)
                if freshSol and freshSol.missing and #freshSol.missing == 0 and freshSol.names and #freshSol.names >= 3 then
                    sol = freshSol
                    w.solution = freshSol
                    r1 = self:FindItemSlot(sol.names[1])
                    r2 = self:FindItemSlot(sol.names[2])
                    r3 = self:FindItemSlot(sol.names[3])
                end
            end
            if not sol or not r1 or not r2 or not r3 then
                pc.skipped = (pc.skipped or 0) + 1
                EmitChat("[KoS Pre-Craft] Skipped writ (ran out of valid herbs): " .. tostring(w.name))
            else
                -- Cache the exact CP 150 resulting PotionKey before crafting consumes herbs
                if item.cacheId and type(GetAlchemyResultingItemLink) == "function" then
                    local link = GetAlchemyResultingItemLink(solv.bagId, solv.slotIndex, r1.bagId, r1.slotIndex, r2.bagId, r2.slotIndex, r3.bagId, r3.slotIndex)
                    if type(link) == "string" and link ~= "" then
                        local key = PotionKey(link)
                        if key and self.savedVars and type(self.savedVars.potionKeys) == "table" then
                            self.savedVars.potionKeys[item.cacheId] = key
                        end
                    end
                end
                local yield = 0
                if type(GetAlchemyResultQuantity) == "function" then
                    local yVal = GetAlchemyResultQuantity(solv.bagId, solv.slotIndex, 1)
                    if type(yVal) == "number" and yVal > 0 then yield = yVal end
                end
                if yield <= 0 then yield = self:GetBatchMultiplier(w.kind) end
                if yield <= 0 then yield = 1 end
                local craftsNeeded = math.max(1, math.ceil(reqQty / yield))
                local okCraft, info = self:CraftSlots(solv, { r1, r2, r3 }, craftsNeeded)
                if okCraft then
                    pc.crafted = (pc.crafted or 0) + 1
                    EmitChat(string.format("[KoS Pre-Craft] Crafting %dx %s (%s).", info, tostring(w.name), table.concat(sol.names, " + ")), true)
                    return
                end
                pc.skipped = (pc.skipped or 0) + 1
                EmitChat("[KoS Pre-Craft] Could not craft " .. tostring(w.name) .. ": " .. tostring(info))
            end
        end
    end
    local done = pc.crafted or 0
    local skipped = pc.skipped or 0
    local doneMsg = (skipped > 0)
        and string.format("Pre-crafted %d sealed writ(s), skipped %d.", done, skipped)
        or string.format("Pre-crafted %d sealed writ(s).", done)
    self:StopAllAutomation(doneMsg)
    if done > 0 then PlayFeedbackSound("SKILL_GAINED") end
    self:ScanInventory()
    self:RefreshStatus()
    self:RenderList()
    self:UpdateWritsBar()
    self:UpdateWritTurnInOverlay()
end

function KoSAlchemist:GetExpensiveHerbWarning(reagentNames)
    if type(reagentNames) ~= "table" then return "" end
    local seen, risky = {}, {}
    for _, name in ipairs(reagentNames) do
        local clean = CleanEsoItemName(name)
        if clean ~= "" and not seen[clean] then
            seen[clean] = true
            local price = self:GetReagentGoldValue(clean) or 0
            local weight = REAGENT_SCARCITY_WEIGHT[clean] or 1.0
            if price >= 250 or weight >= 2.0 then
                risky[#risky + 1] = string.format("%s (~%dg)", name, math.floor(price + 0.5))
            end
        end
    end
    table.sort(risky)
    if #risky == 0 then return "" end
    if #risky > 3 then
        return string.format(" • Rare mats: %s, %s, +%d more", risky[1], risky[2], #risky - 2)
    end
    return " • Rare mats: " .. table.concat(risky, ", ")
end

function KoSAlchemist:StartPreCraftAllWrits()
    if self.state.preCraftWrits and self.state.preCraftWrits.active then
        self:StopAllAutomation("Stopped.")
        self:UpdateWritsBar()
        return
    end
    self:ScanInventory()
    if not self.state.thirdSlot then
        EmitChat("[KoS Pre-Craft] Three-reagent Master Writs need the Laboratory Use passive.")
        return
    end
    local info = self:GetReadySealedWrits()
    if #info.toCraft == 0 then
        if #info.ready > 0 then
            EmitChat(string.format("[KoS Pre-Craft] All %d ready sealed writ(s) are already crafted! Head to Rolis Hlaalu or Faustina Curio.", #info.ready))
        else
            EmitChat("[KoS Pre-Craft] No craftable sealed Alchemy Master Writs found (check CP 150 solvents and herbs).")
        end
        self:UpdateWritsBar()
        self:UpdateWritTurnInOverlay()
        return
    end
    local totalGold = 0
    for _, item in ipairs(info.toCraft) do
        local w = item.writ
        local crafts = item.craftsNeeded or 1
        local unit = (w and w.solution and type(w.solution.cost) == "number") and w.solution.cost or 0
        totalGold = totalGold + (unit * crafts)
    end
    local shortNote = ""
    if (info.blockedWrits or 0) > 0 then
        local sParts = {}
        for k, v in pairs(info.shortages or {}) do
            sParts[#sParts + 1] = string.format("%dx %s", v, k)
        end
        for k, v in pairs(info.missingSolvents or {}) do
            sParts[#sParts + 1] = string.format("%dx %s", v, k)
        end
        table.sort(sParts)
        if #sParts > 0 then
            shortNote = string.format(" (%d blocked, short: %s)", info.blockedWrits, table.concat(sParts, ", "))
        end
    end
    if (info.overCapWrits or 0) > 0 then
        shortNote = shortNote .. string.format(" (%d skipped >%dg/v)", info.overCapWrits, self:GetMaxGoldPerVoucher())
    end
    local plannedHerbs = {}
    for _, item in ipairs(info.toCraft) do
        local w = item.writ
        local combo = w and w.solution and w.solution.combo
        if type(combo) == "string" then
            for part in string.gmatch(combo, "[^+]+") do
                local trimmed = string.gsub(part, "^%s*(.-)%s*$", "%1")
                if trimmed ~= "" then plannedHerbs[#plannedHerbs + 1] = trimmed end
            end
        end
    end
    local burnNote = self:GetExpensiveHerbWarning(plannedHerbs)
    local btn = self.state.ui and self.state.ui.writsPreCraftBtn
    local msg = string.format("Pre-craft %d/%d sealed Master Writ(s) (~%dg total)%s%s?", #info.toCraft, #info.toCraft + (info.blockedWrits or 0) + (info.overCapWrits or 0), math.floor(totalGold + 0.5), shortNote, burnNote)
    if not self:ConfirmSpend("precraft", msg, btn, string.format("Start (%d)", #info.toCraft), "Pre-Craft All Writs") then
        return
    end
    if not IsAtAlchemyStation() then
        EmitChat("[KoS Pre-Craft] Open an Alchemy station first, then click Pre-Craft All Writs again.")
        return
    end
    self:StopAllAutomation(nil)
    self.state.preCraftWrits = { active = true, queue = info.toCraft, crafted = 0, pendingStep = false }
    if btn then btn:SetText("Stop Pre-Craft") end
    self:StepPreCraftWrits()
end

function KoSAlchemist:TurnInWrit(writEntry)
    if not writEntry or writEntry.slotIndex == nil then return false end
    if type(IsUnitInCombat) == "function" and IsUnitInCombat("player") then
        EmitChat("[KoS Turn-In] You can't use a Master Writ while in combat.")
        return false
    end
    local hasActive, activeName = self:HasActiveAlchemyMasterWritQuest()
    if hasActive then
        EmitChat("[KoS Turn-In] Finish or turn in your active Alchemy Master Writ quest first: " .. tostring(activeName or "Alchemy Master Writ") .. ".")
        return false
    end
    if not ITEMTYPE_MASTER_WRIT or GetItemType(writEntry.bagId, writEntry.slotIndex) ~= ITEMTYPE_MASTER_WRIT then
        EmitChat("[KoS Turn-In] That writ moved. Refreshing list.")
        self:ScanInventory()
        self:UpdateWritTurnInOverlay()
        return false
    end
    self.state.pendingWritTurnIn = { active = true, expiresMs = GetNowMs() + WRIT_TURN_IN_WINDOW_MS }
    local ok = true
    if type(IsProtectedFunction) == "function" and IsProtectedFunction("UseItem") then
        ok = CallSecureProtected("UseItem", writEntry.bagId, writEntry.slotIndex)
    elseif type(UseItem) == "function" then
        UseItem(writEntry.bagId, writEntry.slotIndex)
    else
        ok = false
    end
    if ok == false then
        self.state.pendingWritTurnIn.active = false
        EmitChat("[KoS Turn-In] The game blocked UseItem(). Click the button directly or open the writ from your bag.")
        return false
    end
    self:UpdateWritTurnInOverlay()
    return true
end

function KoSAlchemist:TurnInNextWrit()
    if type(IsUnitInCombat) == "function" and IsUnitInCombat("player") then
        EmitChat("[KoS Turn-In] You can't turn in a Master Writ while in combat.")
        return false
    end
    local hasActive, activeName, readyToDeliver = self:HasActiveAlchemyMasterWritQuest()
    if hasActive then
        if readyToDeliver then
            self:ExitCursorModeForInteract()
            EmitChat("[KoS Turn-In] Ready to turn in: press E on Rolis Hlaalu or Faustina Curio (" .. tostring(activeName or "Alchemy Master Writ") .. ").", true)
        else
            EmitChat("[KoS Turn-In] Active writ is not crafted yet. Use an Alchemy table to craft " .. tostring(activeName or "it") .. " first.")
        end
        return false
    end
    self:ScanInventory()
    local info = self:GetReadySealedWrits()
    if #info.ready == 0 then
        self:UpdateWritTurnInOverlay()
        EmitChat("[KoS Turn-In] No ready sealed Alchemy Master Writs left in your backpack.")
        return false
    end
    return self:TurnInWrit(info.ready[1])
end

function KoSAlchemist:SetTurnInBarLocked(locked)
    local isLocked = (locked == true)
    if self.savedVars then self.savedVars.turnInLocked = isLocked end
    local overlay = (self.state.ui and self.state.ui.turnInOverlay) or SafeGetControl("KoSAlchemistWritTurnInBtn")
    if overlay and overlay.SetMovable then
        pcall(overlay.SetMovable, overlay, not isLocked)
    end
    local grip = (self.state.ui and self.state.ui.turnInDragGrip) or SafeGetControl("KoSAlchemistWritTurnInBtnDragGrip")
    if grip and grip.SetHidden then
        grip:SetHidden(isLocked)
    end
    if self.SyncSettingsDrawer then pcall(self.SyncSettingsDrawer, self) end
    return isLocked
end

function KoSAlchemist:ApplyTurnInBarScale(scale)
    local s = math.max(0.70, math.min(1.50, tonumber(scale) or DEFAULT_BAR_SCALE))
    if self.savedVars then self.savedVars.turnInScale = s end
    local overlay = (self.state.ui and self.state.ui.turnInOverlay) or SafeGetControl("KoSAlchemistWritTurnInBtn")
    if overlay then
        if overlay.SetScale then pcall(overlay.SetScale, overlay, s) end
        if overlay.SetClampedToScreen then pcall(overlay.SetClampedToScreen, overlay, true) end
        local sv = self.savedVars
        if sv and type(sv.turnInX) == "number" and type(sv.turnInY) == "number" then
            local screenW = (GuiRoot and GuiRoot.GetWidth and GuiRoot:GetWidth()) or 1920
            local screenH = (GuiRoot and GuiRoot.GetHeight and GuiRoot:GetHeight()) or 1080
            local scaledW = math.floor(276 * s + 0.5)
            local scaledH = math.floor(62 * s + 0.5)
            local ox = math.max(8, math.min(math.max(8, screenW - scaledW - 8), sv.turnInX))
            local oy = math.max(8, math.min(math.max(8, screenH - scaledH - 8), sv.turnInY))
            sv.turnInX = ox
            sv.turnInY = oy
            overlay:ClearAnchors()
            overlay:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ox, oy)
        end
    end
    return s
end

function KoSAlchemist:RestoreTurnInPosition()
    local overlay = (self.state.ui and self.state.ui.turnInOverlay) or SafeGetControl("KoSAlchemistWritTurnInBtn")
    local sv = self.savedVars
    if not overlay or not sv then return end
    local barScale = math.max(0.70, math.min(1.50, tonumber(sv.turnInScale) or DEFAULT_BAR_SCALE))
    self:ApplyTurnInBarScale(barScale)
    self:SetTurnInBarLocked(sv.turnInLocked == true)
    if type(sv.turnInX) ~= "number" or type(sv.turnInY) ~= "number" then
        overlay:ClearAnchors()
        overlay:SetAnchor(CENTER, GuiRoot, CENTER, 0, 210)
    end
end

function KoSAlchemist:ResetLayoutAndHud()
    local sv = self.savedVars
    if sv then
        sv.uiScale = DEFAULT_UI_SCALE
        sv.winWidth = 940
        sv.winHeight = 676
        sv.winOffsetX = nil
        sv.winOffsetY = nil
        sv.turnInScale = DEFAULT_BAR_SCALE
        sv.turnInX = nil
        sv.turnInY = nil
        sv.turnInLocked = false
    end
    self:ApplyAddonScale(DEFAULT_UI_SCALE)
    self:RestoreTurnInPosition()
    self:SyncSettingsDrawer()
end

function KoSAlchemist:PullDailyWritItemsFromBank()
    if type(GetBagSize) ~= "function" or type(GetSlotStackSize) ~= "function" or type(GetItemName) ~= "function"
        or type(GetItemType) ~= "function" or type(FindFirstEmptySlotInBag) ~= "function" or type(RequestMoveItem) ~= "function" then
        return 0
    end
    self:ScanActiveDailyWrits()
    local dailies = self.state.dailyWrits or {}
    if #dailies == 0 then return 0 end

    local function MatchesPotionOrPoison(bagId, slot)
        local itemType = GetItemType(bagId, slot)
        if ITEMTYPE_POTION and itemType == ITEMTYPE_POTION then return true end
        if ITEMTYPE_POISON and itemType == ITEMTYPE_POISON then return true end
        return false
    end

    local pulledTotal = 0
    local bagFullWarned = false
    local bankBags = {}
    if BAG_BANK ~= nil then bankBags[#bankBags + 1] = BAG_BANK end
    if BAG_SUBSCRIBER_BANK ~= nil then bankBags[#bankBags + 1] = BAG_SUBSCRIBER_BANK end

    for _, w in ipairs(dailies) do
        if not w.isComplete and not w.isMaterial then
            local rem = tonumber(w.remaining) or math.max(1, (tonumber(w.maxCount) or 1) - (tonumber(w.curCount) or 0))
            local rawTarget = ExtractWritProductName(w.text or "")
            if (not rawTarget or rawTarget == "") and w.targetName then
                rawTarget = w.targetName
            end
            local wantName = CleanEsoItemName(rawTarget or "")
            if wantName ~= "" and rem > 0 then
                local haveInBag = 0
                if BAG_BACKPACK ~= nil then
                    local bpSize = GetBagSize(BAG_BACKPACK) or 0
                    for s = 0, bpSize - 1 do
                        local stack = GetSlotStackSize(BAG_BACKPACK, s) or 0
                        if stack > 0 and MatchesPotionOrPoison(BAG_BACKPACK, s) then
                            if CleanEsoItemName(GetItemName(BAG_BACKPACK, s) or "") == wantName then
                                haveInBag = haveInBag + stack
                            end
                        end
                    end
                end
                local needMore = rem - haveInBag
                local pulledForWrit = 0
                for _, bankBag in ipairs(bankBags) do
                    if needMore <= 0 then break end
                    local bSize = GetBagSize(bankBag) or 0
                    for s = 0, bSize - 1 do
                        if needMore <= 0 then break end
                        local stack = GetSlotStackSize(bankBag, s) or 0
                        if stack > 0 and MatchesPotionOrPoison(bankBag, s) then
                            if CleanEsoItemName(GetItemName(bankBag, s) or "") == wantName then
                                local destSlot = FindFirstEmptySlotInBag(BAG_BACKPACK)
                                if destSlot == nil then
                                    if not bagFullWarned then
                                        bagFullWarned = true
                                        EmitChat("[KoS Bank] Backpack is full — could not pull daily writ items.")
                                    end
                                    needMore = 0
                                    break
                                end
                                local moveQty = math.min(stack, needMore)
                                local ok = pcall(RequestMoveItem, bankBag, s, BAG_BACKPACK, destSlot, moveQty)
                                if ok then
                                    needMore = needMore - moveQty
                                    pulledForWrit = pulledForWrit + moveQty
                                    pulledTotal = pulledTotal + moveQty
                                end
                            end
                        end
                    end
                end
                if pulledForWrit > 0 then
                    EmitChat(string.format("[KoS Bank] Pulled %dx %s for your daily writ.", pulledForWrit, tostring(rawTarget or wantName)))
                end
            end
        end
    end
    return pulledTotal
end

function KoSAlchemist:ScanUnknownTraits()
    self.state.unknownTraits = self:ScanOwnedReagentTraits()
end

function KoSAlchemist:ScanInventory()
    local st = self.state
    local counts, slots, solventSlots, finishedCounts, finishedLinks, finishedIcons = {}, {}, {}, {}, {}, {}
    local iconDefaults = {}
    st.scanSerial = (st.scanSerial or 0) + 1
    st.recipeIconCache = {}
    st.finishedByKey = {}
    st.finishedItems = {}
    local solvents, packSeen = ScanBag(BAG_BACKPACK, counts, slots, solventSlots, finishedCounts, finishedLinks, finishedIcons, iconDefaults)
    -- Crafting stations can use bank materials too (ESO Plus adds the subscriber bank)
    solvents = solvents + ScanBag(BAG_BANK, counts, slots, solventSlots, nil, nil, nil, iconDefaults)
    solvents = solvents + ScanBag(BAG_SUBSCRIBER_BANK, counts, slots, solventSlots, nil, nil, nil, iconDefaults)
    local craftSolvent, craftSeen = ScanCraftBag(counts, slots, solventSlots, iconDefaults)
    st.bagCounts, st.itemSlots, st.solventSlots = counts, slots, solventSlots
    st.finishedCounts, st.finishedLinks, st.finishedIcons = finishedCounts, finishedLinks, finishedIcons
    st.defaultPotionIcon = iconDefaults.potion or st.defaultPotionIcon
    st.defaultPoisonIcon = iconDefaults.poison or st.defaultPoisonIcon
    st.defaultPotionSolventIcon = iconDefaults.potionSolvent or st.defaultPotionSolventIcon
    st.defaultPoisonSolventIcon = iconDefaults.poisonSolvent or st.defaultPoisonSolventIcon
    st.solventCount = solvents + craftSolvent
    st.backpackSlots, st.craftBagSlots = packSeen, craftSeen
    self:DetectPassives()
    self:ScanUnknownTraits()
    self:ScanActiveDailyWrits()
    self:ScanMasterWrits()
end

function KoSAlchemist:GetRecipeIcon(entry, solv, slotList, itemLink)
    local isPoison = (entry and entry.kind == "poison")
    local kindKey = isPoison and "poison" or "potion"
    if itemLink and itemLink ~= "" and type(GetItemLinkIcon) == "function" then
        local okI, ic = pcall(GetItemLinkIcon, itemLink)
        if okI and type(ic) == "string" and ic ~= "" then return ic end
    end
    local cacheKey = entry and ((entry.name or "") .. "|" .. kindKey) or nil
    if cacheKey and self.state.recipeIconCache and self.state.recipeIconCache[cacheKey] then
        return self.state.recipeIconCache[cacheKey]
    end
    local resolved = nil
    if entry and type(GetAlchemyResultingItemLink) == "function" and type(GetItemLinkIcon) == "function" then
        local useSolv = solv or self:FindFirstSolventSlot(entry.kind, nil, false)
        local useSlots = slotList
        if not useSlots and entry.reagents and entry.reagents ~= "" then
            useSlots = {}
            for _, rn in ipairs(SplitReagents(entry.reagents)) do
                useSlots[#useSlots + 1] = { slot = self:FindItemSlot(rn) }
            end
        end
        if useSolv and useSlots and #useSlots >= 2 then
            local r1 = useSlots[1] and useSlots[1].slot or nil
            local r2 = useSlots[2] and useSlots[2].slot or nil
            local r3 = useSlots[3] and useSlots[3].slot or nil
            if useSolv.bagId ~= nil and useSolv.slotIndex ~= nil and r1 and r2 and r1.bagId ~= nil and r1.slotIndex ~= nil and r2.bagId ~= nil and r2.slotIndex ~= nil then
                local r3Bag = (r3 and r3.bagId ~= nil) and r3.bagId or nil
                local r3Slot = (r3 and r3.slotIndex ~= nil) and r3.slotIndex or nil
                local okRes, link = pcall(GetAlchemyResultingItemLink, useSolv.bagId, useSolv.slotIndex, r1.bagId, r1.slotIndex, r2.bagId, r2.slotIndex, r3Bag, r3Slot)
                if okRes and type(link) == "string" and link ~= "" then
                    local okIc, ic = pcall(GetItemLinkIcon, link)
                    if okIc and type(ic) == "string" and ic ~= "" then resolved = ic end
                end
            end
        end
    end
    if not resolved and entry then
        resolved = self:GetOwnedFinishedIcon(entry)
    end
    if not resolved and entry then
        local traitMap = TRAIT_ICON_FALLBACK[kindKey]
        if traitMap then
            local primary = entry.requiredTraits and entry.requiredTraits[1] or nil
            if primary and traitMap[primary] then
                resolved = traitMap[primary]
            else
                local activeTraits = ComputeResultTraits(SplitReagents(entry.reagents or ""))
                for _, tr in ipairs(activeTraits) do
                    if traitMap[tr] then resolved = traitMap[tr] break end
                end
            end
        end
    end
    -- Also guard against dead/typoed fallback textures in TRAIT_ICON_FALLBACK
    if resolved and (string.find(resolved, "purlified", 1, true) or string.find(resolved, "crafting_alchemy_potion_00", 1, true) or string.find(resolved, "crafting_alchemy_poison_00", 1, true)) then
        if entry then
            local ownedIc = self:GetOwnedFinishedIcon(entry)
            if ownedIc and ownedIc ~= "" then
                resolved = ownedIc
            end
        end
        if isPoison then
            if self.state.defaultPoisonIcon and self.state.defaultPoisonIcon ~= "" then
                resolved = self.state.defaultPoisonIcon
            elseif solv and solv.icon and solv.icon ~= "" then
                resolved = solv.icon
            elseif self.state.defaultPoisonSolventIcon and self.state.defaultPoisonSolventIcon ~= "" then
                resolved = self.state.defaultPoisonSolventIcon
            else
                resolved = "/esoui/art/icons/crafting_poison_base_agra_001.dds"
            end
        else
            if self.state.defaultPotionIcon and self.state.defaultPotionIcon ~= "" then
                resolved = self.state.defaultPotionIcon
            elseif solv and solv.icon and solv.icon ~= "" then
                resolved = solv.icon
            elseif self.state.defaultPotionSolventIcon and self.state.defaultPotionSolventIcon ~= "" then
                resolved = self.state.defaultPotionSolventIcon
            else
                resolved = "/esoui/art/icons/consumable_potion_restore_health_001.dds"
            end
        end
    end
    if not resolved or resolved == "" then
        if isPoison then
            resolved = self.state.defaultPoisonIcon or (solv and solv.icon) or self.state.defaultPoisonSolventIcon or "/esoui/art/icons/crafting_poison_base_agra_001.dds"
        else
            resolved = self.state.defaultPotionIcon or (solv and solv.icon) or self.state.defaultPotionSolventIcon or "/esoui/art/icons/consumable_potion_restore_health_001.dds"
        end
    end
    if cacheKey and self.state.recipeIconCache and resolved and resolved ~= "" then
        self.state.recipeIconCache[cacheKey] = resolved
    end
    return resolved
end

function KoSAlchemist:FindItemSlot(reagentName)
    -- Exact matches only: "Nirnroot" is also part of "Crimson Nirnroot"
    local target = CleanEsoItemName(reagentName)
    local info = self.state.itemSlots[ALIASES[target] or target]
    if info and info.category == "reagent" then return info end
    return nil
end

function KoSAlchemist:GetSolventTier()
    return (self.savedVars and self.savedVars.solventTier == "min") and "min" or "max"
end

function KoSAlchemist:SetSolventTier(mode)
    if not self.savedVars then return end
    local nextMode = (mode == "min" or mode == "lowest") and "min" or "max"
    self.savedVars.solventTier = nextMode
    self:Invalidate()
    self:SyncSettingsDrawer()
    self:RefreshStatus()
    self:RenderList()
    self:UpdateSelectedLabel()
    if self.state.selectedEntry and self.ShowIdCard then
        self:ShowIdCard(self.state.selectedEntry)
    end
end

-- Respects Solvent Proficiency passive rank (1..8) and user Solvent Tier preference (max or min)
function KoSAlchemist:FindFirstSolventSlot(kind, targetTier, allowUnusable)
    local wantCat = (kind == "poison") and "poison_solvent" or "potion_solvent"
    local order = (kind == "poison") and POISON_SOLVENT_TIERS or POTION_SOLVENT_TIERS
    local profRank = self.state.solventProfRank or 1

    if targetTier and targetTier >= 1 then
        for _, tierInfo in ipairs(order) do
            if tierInfo.reqRank == targetTier and (allowUnusable or tierInfo.reqRank <= profRank) then
                local info = self.state.solventSlots[tierInfo.name]
                if info and info.category == wantCat and (info.totalStack or info.stack or 0) > 0 then
                    return info
                end
            end
        end
    end

    local useLowest = (not targetTier and self:GetSolventTier() == "min")
    local sStart, sEnd, sStep = 1, #order, 1
    if useLowest then sStart, sEnd, sStep = #order, 1, -1 end
    for idx = sStart, sEnd, sStep do
        local tierInfo = order[idx]
        if allowUnusable or tierInfo.reqRank <= profRank then
            local info = self.state.solventSlots[tierInfo.name]
            if info and info.category == wantCat and (info.totalStack or info.stack or 0) > 0 then
                return info
            end
        end
    end

    if allowUnusable then
        for _, info in pairs(self.state.solventSlots) do
            if info.category == wantCat and (info.totalStack or info.stack or 0) > 0 then return info end
        end
    end
    return nil
end

function KoSAlchemist:FindHighestUsableSolvent()
    local pot = self:FindFirstSolventSlot("potion", nil, false)
    local poi = self:FindFirstSolventSlot("poison", nil, false)
    if not pot or not poi then return pot or poi end
    local potRank, poiRank = SOLVENT_RANK_BY_NAME[pot.name] or 0, SOLVENT_RANK_BY_NAME[poi.name] or 0
    if potRank ~= poiRank then return potRank > poiRank and pot or poi end
    return (poi.totalStack or 0) > (pot.totalStack or 0) and poi or pot
end

-- Traits are learned with any solvent, so discovery uses up the lowest one
function KoSAlchemist:FindLowestUsableSolvent()
    local best, bestRank = nil, nil
    for name, info in pairs(self.state.solventSlots or {}) do
        local rank = SOLVENT_RANK_BY_NAME[name]
        if rank and rank <= (self.state.solventProfRank or 1) and (not best or rank < bestRank or (rank == bestRank and name < best.name)) then
            best, bestRank = info, rank
        end
    end
    return best
end

function KoSAlchemist:GetCustomCombos(entryName)
    local custom = (self.savedVars and self.savedVars.customCombos and self.savedVars.customCombos[entryName]) or {}
    return type(custom) == "table" and custom or {}
end

function KoSAlchemist:BuildFullU51Catalog()
    if self.state.fullU51Catalog then return self.state.fullU51Catalog end
    local curatedByKey = {}
    for _, e in ipairs(U51_CATALOG) do
        local req = {}
        for _, t in ipairs(e.requiredTraits or {}) do req[#req + 1] = string.lower(t) end
        table.sort(req)
        local key = tostring(e.kind) .. ":" .. table.concat(req, "|")
        if not curatedByKey[key] then curatedByKey[key] = e end
    end
    local reagents = {}
    for rName in pairs(REAGENT_TRAITS) do reagents[#reagents + 1] = rName end
    table.sort(reagents)
    local bestBySet = {}
    local function Record(names, active)
        if #active == 0 then return end
        local key = table.concat(active, "|")
        local existing = bestBySet[key]
        local comboStr = table.concat(names, " + ")
        if not existing then
            bestBySet[key] = { traits = active, combos = { comboStr }, minLen = #names }
        else
            if #names < existing.minLen then
                existing.minLen = #names
                table.insert(existing.combos, 1, comboStr)
            elseif #existing.combos < 6 then
                existing.combos[#existing.combos + 1] = comboStr
            end
        end
    end
    local nReag = #reagents
    for i = 1, nReag do
        for j = i + 1, nReag do
            local pair = { reagents[i], reagents[j] }
            local a2 = ComputeResultTraits(pair)
            local key2 = (#a2 > 0) and table.concat(a2, "|") or ""
            if #a2 > 0 then Record(pair, a2) end
            for k = j + 1, nReag do
                local triple = { reagents[i], reagents[j], reagents[k] }
                local a3 = ComputeResultTraits(triple)
                if #a3 > 0 and table.concat(a3, "|") ~= key2 then Record(triple, a3) end
            end
        end
    end
    local pretty = function(tr)
        return (string.gsub(tr, "(%a)([%w']*)", function(a, b) return string.upper(a) .. b end))
    end
    local setKeys = {}
    for k in pairs(bestBySet) do setKeys[#setKeys + 1] = k end
    table.sort(setKeys)
    local full = {}
    for _, kind in ipairs({ "potion", "poison" }) do
        for _, sk in ipairs(setKeys) do
            local info = bestBySet[sk]
            local cKey = kind .. ":" .. sk
            local curated = curatedByKey[cKey]
            if curated then
                full[#full + 1] = curated
            else
                local pNames = {}
                for _, tr in ipairs(info.traits) do pNames[#pNames + 1] = pretty(tr) end
                local rName = (kind == "poison")
                    and (table.concat(pNames, " + ") .. " Poison IX")
                    or ("Essence of " .. table.concat(pNames, " + "))
                full[#full + 1] = {
                    name = rName,
                    kind = kind,
                    effect = table.concat(pNames, " + "),
                    baseDuration = (kind == "poison") and 9.0 or 12.1,
                    requiredTraits = info.traits,
                    combos = info.combos,
                    isGeneratedU51 = true,
                }
            end
        end
    end
    self.state.fullU51Catalog = full
    return full
end

function KoSAlchemist:GetAllCatalogEntries()
    local all = {}
    local src = (self.state.showAllU51 or (self.savedVars and self.savedVars.showAllU51)) and self:BuildFullU51Catalog() or U51_CATALOG
    for _, e in ipairs(src) do all[#all + 1] = e end
    local custom = (self.savedVars and self.savedVars.customRecipes) or {}
    for _, e in ipairs(custom) do
        if type(e) == "table" and e.name and e.kind and type(e.combos) == "table" and #e.combos > 0 then
            all[#all + 1] = e
        end
    end
    return all
end

local function FindCatalogEntry(name)
    local want = string.lower(string.gsub(tostring(name or ""), "^%s*(.-)%s*$", "%1"))
    if want == "" then return nil end
    local all = KoSAlchemist:GetAllCatalogEntries()
    for _, e in ipairs(all) do if string.lower(e.name) == want then return e end end
    for _, e in ipairs(all) do if string.find(string.lower(e.name), want, 1, true) then return e end end
    return nil
end

-- True when these reagents really give every trait the recipe promises
local function ComboMakesRecipe(entry, comboStr)
    local active = {}
    for _, tr in ipairs((ComputeResultTraits(SplitReagents(comboStr)))) do active[tr] = true end
    for _, need in ipairs(entry.requiredTraits or {}) do
        if not active[need] then return false, need end
    end
    return true
end

function KoSAlchemist:AddCustomCombo(entryName, comboStr)
    local entry = FindCatalogEntry(entryName)
    if not self.savedVars then return false, "Saved settings aren't loaded yet." end
    if not entry then return false, "No recipe called \"" .. tostring(entryName) .. "\"." end
    local names, seen = {}, {}
    for _, part in ipairs(SplitReagents(comboStr)) do
        local clean = CleanEsoItemName(part)
        clean = ALIASES[clean] or clean
        if not REAGENT_TRAITS[clean] then return false, "\"" .. part .. "\" isn't an alchemy reagent." end
        if seen[clean] then return false, "Each reagent can be used only once." end
        seen[clean] = true
        names[#names + 1] = clean
    end
    if #names < 2 or #names > 3 then return false, "A combo needs 2 or 3 reagents." end
    local combo = table.concat(names, " + ")
    local ok, need = ComboMakesRecipe(entry, combo)
    if not ok then return false, "That combo doesn't give " .. need .. ", which " .. entry.name .. " needs." end
    self.savedVars.customCombos[entry.name] = self.savedVars.customCombos[entry.name] or {}
    local list = self.savedVars.customCombos[entry.name]
    for _, existing in ipairs(list) do if string.lower(existing) == combo then return true, entry.name end end
    list[#list + 1] = combo
    self:Invalidate()
    return true, entry.name
end

function KoSAlchemist:Invalidate()
    self.state.scanSerial = (self.state.scanSerial or 0) + 1
end

local function ScoreComboScarcity(parts, slots)
    local penalty = 0
    for idx, rName in ipairs(parts) do
        local clean = CleanEsoItemName(rName)
        local w = REAGENT_SCARCITY_WEIGHT[clean] or 1.0
        local amt = (slots[idx] and slots[idx].amt) or 0
        penalty = penalty + (w * (1000 / math.max(1, amt)))
    end
    return penalty
end

function KoSAlchemist:ScoreComboGold(parts)
    local total = 0
    for _, rName in ipairs(parts) do
        total = total + self:GetReagentGoldValue(rName)
    end
    return total
end

-- 3-Layer Lowest-Cost Resource Protection & Gold-Aware Combo Solver
-- Layer 1: Live TTC / MasterMerchant pricing (fallback 38-reagent gold tier table)
-- Layer 2: Scarcity / Max Stack / Cheapest Gold mode + complete-stock preference
-- Layer 3: Strictly force 2-reagent combos when forceTwoReagent == true (Writs / Auto-Leveling)
-- Every combo for a recipe that the current trait table says works
function KoSAlchemist:GetValidCombos(entry)
    local out = {}
    for _, c in ipairs(self:GetCustomCombos(entry.name)) do if ComboMakesRecipe(entry, c) then out[#out + 1] = c end end
    for _, c in ipairs(entry.combos or {}) do if ComboMakesRecipe(entry, c) then out[#out + 1] = c end end
    return out
end

-- Picks a combo by the player's rule (save rare / most stock / cheapest) among those in stock.
-- With none in stock, returns the one closest to complete, so "Missing" names the fewest herbs.
-- Returns combo, crafts possible, slots, isAlternate, gold cost, needs Laboratory Use
function KoSAlchemist:ResolveBestCombo(entry, forceTwoReagent)
    local all = self:GetValidCombos(entry)
    local usable, needsLab = {}, false
    for _, c in ipairs(all) do
        local parts = SplitReagents(c)
        if #parts <= 2 or self.state.thirdSlot then
            usable[#usable + 1] = c
        end
    end
    if #usable == 0 and #all > 0 then usable, needsLab = all, true end
    if forceTwoReagent then
        local two = {}
        for _, c in ipairs(usable) do if #SplitReagents(c) == 2 then two[#two + 1] = c end end
        if #two > 0 then usable = two end
    end
    -- Filter out combos using player-banned reagents (unless every combo is banned)
    local unbanned = {}
    for _, c in ipairs(usable) do
        local hasBan = false
        for _, rn in ipairs(SplitReagents(c)) do
            if self:IsReagentBanned(rn) then hasBan = true break end
        end
        if not hasBan then unbanned[#unbanned + 1] = c end
    end
    if #unbanned > 0 then usable = unbanned end

    local pinnedList = self:GetPinnedReagentsList()
    local wantCount = #(entry.requiredTraits or {})
    local mode = self:GetComboMode()
    local best = nil
    for idx, comboStr in ipairs(usable) do
        local parts = SplitReagents(comboStr)
        local activeTraits = ComputeResultTraits(parts)
        local extraTraits = math.max(0, #activeTraits - wantCount)
        local slots, minStack, missing, pinHits = {}, nil, 0, 0
        for _, rName in ipairs(parts) do
            if self:IsReagentPinned(rName) then pinHits = pinHits + 1 end
            local slot = self:FindItemSlot(rName)
            local amt = slot and (slot.totalStack or slot.stack or 0) or 0
            if amt <= 0 then missing = missing + 1 end
            slots[#slots + 1] = { name = rName, slot = slot, amt = amt }
            minStack = math.min(minStack or amt, amt)
        end
        local gold = self:ScoreComboGold(parts)
        local score = (mode == "cheapest" and gold) or (mode == "maxstack" and -minStack) or ScoreComboScarcity(parts, slots)
        local purePenalty = (wantCount == 1) and extraTraits or 0
        local pinBonus = (#pinnedList > 0) and pinHits or 0
        local better = not best or missing < best.missing
            or (missing == best.missing and pinBonus > best.pinBonus)
            or (missing == best.missing and pinBonus == best.pinBonus and purePenalty < best.purePenalty)
            or (missing == best.missing and pinBonus == best.pinBonus and purePenalty == best.purePenalty and (score < best.score or (score == best.score and gold < best.gold)))
        if better then
            best = { combo = comboStr, min = minStack, slots = slots, score = score, gold = gold, missing = missing, purePenalty = purePenalty, pinBonus = pinBonus, idx = idx }
        end
    end
    if not best then return "", 0, {}, false, 0, needsLab end
    local crafts = needsLab and 0 or best.min
    return best.combo, crafts, best.slots, (best.missing == 0 and best.idx > 1), best.gold, needsLab
end

function KoSAlchemist:ClearQueue()
    self.state.queue = {}
    self.state.craftQueue = self.state.queue
    if self.state.queueRun.active then self:StopAllAutomation(nil) end
    self:UpdateQueueButton()
    self:UpdateSelectedLabel()
    self:RefreshStatus()
    EmitChat("[KoS Clever Alchemy] Queue cleared.")
end

local function AlchemyStationObject()
    if SYSTEMS and type(SYSTEMS.GetObject) == "function" then
        local ok, obj = pcall(SYSTEMS.GetObject, SYSTEMS, "alchemy")   -- errors when the system isn't registered
        if ok and obj then return obj end
    end
    return rawget(_G, "ALCHEMY")
end

function KoSAlchemist:ClearStation()
    self:StopAllAutomation(nil)
    local station = AlchemyStationObject()
    if IsAtAlchemyStation() and station and type(station.ClearSelections) == "function" then station:ClearSelections() end
    self.state.selectedRecipe = nil
    self.state.selectedEntry = nil
    self:HideIdCard()
    self.state.queue = {}
    self.state.craftQueue = self.state.queue
    self:UpdateQueueButton()
    self:UpdateSelectedLabel()
    self:RefreshStatus()
    self:RenderList()
    EmitChat("[KoS Clever Alchemy] Station and queue cleared.")
end

local function SameSlot(a, b)
    if not a or not b then return false end
    return a.bagId == b.bagId and a.slotIndex == b.slotIndex
end

-- Puts a solvent and reagents into the game's own alchemy screen
function KoSAlchemist:LoadSlots(solv, slots)
    local station = AlchemyStationObject()
    if not IsAtAlchemyStation() or not station or type(station.SetSolventItem) ~= "function" then return false end
    station:ClearSelections()
    if solv then station:SetSolventItem(solv.bagId, solv.slotIndex) end
    for i = 1, (self.state.thirdSlot and 3 or 2) do
        if slots[i] then station:SetReagentItem(i, slots[i].bagId, slots[i].slotIndex) end
    end
    return true
end

function KoSAlchemist:LoadIntoStation(entry, forceTwoReagent)
    if not entry then return false end
    local _, _, slotList = self:ResolveBestCombo(entry, forceTwoReagent)
    local slots = {}
    for i, item in ipairs(slotList) do slots[i] = item.slot end
    return self:LoadSlots(self:FindFirstSolventSlot(entry.kind, nil, false), slots)
end

-- The one place that spends materials. Every craft is checked with the game first.
-- Returns started, craft count (or the reason it didn't start)
function KoSAlchemist:CraftSlots(solv, slots, wantCount)
    local a, b, c = slots[1], slots[2], slots[3]
    if not solv or not a or not b then return false, "Missing materials." end
    if SameSlot(a, b) or (c and (SameSlot(a, c) or SameSlot(b, c))) then return false, "The same reagent was picked twice." end
    if c and not self.state.thirdSlot then return false, "Three reagents need the Laboratory Use passive." end
    if not IsAtAlchemyStation() then return false, "Open an Alchemy station first." end
    if type(IsPerformingCraftProcess) == "function" and IsPerformingCraftProcess() then return false, "A craft is still running." end
    local s0, s1, r1b, r1s, r2b, r2s, r3b, r3s = solv.bagId, solv.slotIndex, a.bagId, a.slotIndex, b.bagId, b.slotIndex, c and c.bagId or nil, c and c.slotIndex or nil

    local _, result = GetAlchemyResultingItemLink(s0, s1, r1b, r1s, r2b, r2s, r3b, r3s)
    if result ~= nil and result == PROSPECTIVE_ALCHEMY_RESULT_UNCRAFTABLE then
        return false, "These reagents don't make anything together."
    end
    local maxCount, why = GetMaxIterationsPossibleForAlchemyItem(s0, s1, r1b, r1s, r2b, r2s, r3b, r3s)
    if not maxCount or maxCount < 1 then
        local text = why and type(GetString) == "function" and GetString("SI_TRADESKILLRESULT", why) or ""
        return false, (text ~= "" and text) or "Not enough materials or bag space."
    end
    local count = math.min(math.max(1, math.floor(wantCount or 1)), maxCount)
    -- Like the game, make just one while the result still has undiscovered traits
    if result ~= nil and result ~= PROSPECTIVE_ALCHEMY_RESULT_KNOWN then count = 1 end
    CraftAlchemyItem(s0, s1, r1b, r1s, r2b, r2s, r3b, r3s, count)
    return true, count
end

function KoSAlchemist:MatchesRolePreset(entry)
    local preset = ROLE_PRESETS[self.state.presetIndex] or ROLE_PRESETS[1]
    if not preset.matchNames then return true end
    for _, n in ipairs(preset.matchNames) do
        if n == entry.name then return true end
    end
    return false
end

function KoSAlchemist:RecordRecentRecipe(name)
    if not self.savedVars or not name or name == "" then return end
    if type(self.savedVars.recentRecipes) ~= "table" then self.savedVars.recentRecipes = {} end
    local list = self.savedVars.recentRecipes
    local nextList = { name }
    for _, existing in ipairs(list) do
        if existing ~= name and #nextList < 8 then
            nextList[#nextList + 1] = existing
        end
    end
    self.savedVars.recentRecipes = nextList
    self:Invalidate()
end

function KoSAlchemist:GetCatalogEntries(filterText)
    local st = self.state
    local raw = CleanEsoItemName(filterText or "")
    local alias = ALIASES[raw] or raw
    -- The status bar and the list ask for the same thing: build it once per scan and filter
    local banList = self:GetBannedReagentsList()
    local pinList = self:GetPinnedReagentsList()
    local activeTag = st.favoritesOnly and (st.activeTagFilter or "all") or "all"
    local tagSig = ""
    if self.savedVars and type(self.savedVars.recipeTags) == "table" then
        local tp = {}
        for k, v in pairs(self.savedVars.recipeTags) do tp[#tp + 1] = k .. "=" .. tostring(v) end
        table.sort(tp)
        tagSig = table.concat(tp, ";")
    end
    local cacheKey = table.concat({ raw, st.scanSerial or 0, st.kindFilter, st.presetIndex, tostring(st.favoritesOnly), tostring(st.recentOnly), tostring(st.craftableOnly), tostring(st.showAllU51), self:GetComboMode(), self:GetSolventTier(), activeTag, table.concat(banList, ","), table.concat(pinList, ","), tagSig }, "~")
    if st.entriesKey == cacheKey then return st.entries end

    local favs = (self.savedVars and self.savedVars.favorites) or {}
    local all = self:GetAllCatalogEntries()
    local source = all
    if st.recentOnly then
        local byName = {}
        for _, entry in ipairs(all) do byName[entry.name] = entry end
        source = {}
        for _, rName in ipairs((self.savedVars and self.savedVars.recentRecipes) or {}) do
            if byName[rName] then source[#source + 1] = byName[rName] end
        end
    end
    local out = {}
    for _, entry in ipairs(source) do
        local entryTag = self:GetRecipeTag(entry.name)
        local tagOk = (activeTag == "all") or (entryTag == activeTag)
        local match = (st.kindFilter == "all" or entry.kind == st.kindFilter)
            and (not st.favoritesOnly or (favs[entry.name] == true and tagOk))
            and (st.recentOnly or st.favoritesOnly or self:MatchesRolePreset(entry))
        if match and raw ~= "" then
            local hay = { entry.name, entry.effect, table.concat(entry.requiredTraits or {}, " / "), table.concat(entry.searchAliases or {}, " / ") }
            for _, c in ipairs(self:GetValidCombos(entry)) do hay[#hay + 1] = c end
            local text = string.lower(table.concat(hay, " / "))
            match = string.find(text, raw, 1, true) ~= nil or string.find(text, alias, 1, true) ~= nil
        end
        if match then
            local solv = self:FindFirstSolventSlot(entry.kind, nil, false)
            local combo, minReag, slotList, isAlt, goldCost, needsLab = self:ResolveBestCombo(entry, false)
            local canCraft = (solv ~= nil and minReag > 0)
            local missingNames = {}
            for _, si in ipairs(slotList) do if si.amt <= 0 then missingNames[#missingNames + 1] = si.name end end
            if canCraft or not st.craftableOnly then
                out[#out + 1] = {
                    name = entry.name, kind = entry.kind, effect = entry.effect, baseDuration = entry.baseDuration,
                    requiredTraits = entry.requiredTraits, searchAliases = entry.searchAliases,
                    combos = entry.combos, reagents = combo, minReag = minReag,
                    missingNames = missingNames, hasSolvent = (solv ~= nil), needsLab = needsLab,
                    isFallback = isAlt, canCraft = canCraft, isFav = (favs[entry.name] == true),
                    isCustomRecipe = (entry.isCustomRecipe == true),
                    goldCost = goldCost, ownedCount = self:GetOwnedFinishedCount(entry), tag = entryTag,
                }
            end
        end
    end
    st.entriesKey, st.entries = cacheKey, out
    return out
end

local function PinTopLeft(ctrl, rel, x, y) ctrl:ClearAnchors(); ctrl:SetAnchor(TOPLEFT, rel, TOPLEFT, x, y) end

local function HideIdCard()
    local card = SafeGetControl("KoSAlchemistIdCard") or rawget(_G, "KoSAlchemistIdCard")
    if card then card:SetHidden(true) end
end

local function EnsureIdCard()
    local card = SafeGetControl("KoSAlchemistIdCard") or rawget(_G, "KoSAlchemistIdCard")
    if card then
        if card.SetClampedToScreen then pcall(card.SetClampedToScreen, card, true) end
        return card
    end
    if not WINDOW_MANAGER then return nil end
    card = WINDOW_MANAGER:CreateTopLevelControl("KoSAlchemistIdCard", GuiRoot)
    card:SetDimensions(356, 320)
    card:SetClampedToScreen(true)
    card:SetMouseEnabled(false)
    card:SetMovable(false)
    if card.SetAlpha then card:SetAlpha(1.0) end
    if type(DT_HIGH) == "number" and card.SetDrawTier then pcall(card.SetDrawTier, card, DT_HIGH) end
    if type(DL_OVERLAY) == "number" and card.SetDrawLayer then pcall(card.SetDrawLayer, card, DL_OVERLAY) end
    if card.SetDrawLevel then pcall(card.SetDrawLevel, card, 120) end
    card:SetHidden(true)
    return card
end

local function EstimateWrappedLines(text, maxCharsPerLine)
    local total = 0
    local safeMax = math.max(20, maxCharsPerLine or 42)
    for line in string.gmatch(tostring(text or "") .. "\n", "([^\n]*)\n") do
        local stripped = string.gsub(line, "|c%x%x%x%x%x%x", "")
        stripped = string.gsub(stripped, "|r", "")
        local len = string.len(stripped)
        if len <= 0 then
            total = total + 1
        else
            total = total + math.max(1, math.ceil(len / safeMax))
        end
    end
    return math.max(1, total)
end

local function GetLiveAlchemyTooltipStats(entry, solv, slotList)
    local itemLink = nil

    if type(GetAlchemyResultingItemLink) == "function" and solv and type(slotList) == "table" and #slotList >= 2 then
        local r1 = slotList[1] and slotList[1].slot or nil
        local r2 = slotList[2] and slotList[2].slot or nil
        local r3 = slotList[3] and slotList[3].slot or nil
        if solv.bagId ~= nil and solv.slotIndex ~= nil and r1 and r2 and r1.bagId ~= nil and r1.slotIndex ~= nil and r2.bagId ~= nil and r2.slotIndex ~= nil then
            local r3Bag = (r3 and r3.bagId ~= nil) and r3.bagId or nil
            local r3Slot = (r3 and r3.slotIndex ~= nil) and r3.slotIndex or nil
            local okRes, link = pcall(GetAlchemyResultingItemLink, solv.bagId, solv.slotIndex, r1.bagId, r1.slotIndex, r2.bagId, r2.slotIndex, r3Bag, r3Slot)
            if okRes and type(link) == "string" and link ~= "" then
                itemLink = link
            end
        end
    end

    if (not itemLink or itemLink == "") and entry then
        local bagLink = KoSAlchemist:GetOwnedFinishedItemLink(entry)
        if bagLink and bagLink ~= "" then
            itemLink = bagLink
        end
    end

    if not itemLink or itemLink == "" then
        return nil
    end

    local result = {
        itemLink = itemLink,
        lines = {},
        durationSec = nil,
        cooldownSec = nil,
        reqLevel = nil,
        reqCP = nil,
        itemName = nil,
    }

    if type(GetItemLinkName) == "function" then
        local okN, nm = pcall(GetItemLinkName, itemLink)
        if okN and type(nm) == "string" and nm ~= "" then
            result.itemName = string.gsub(nm, "%^.*$", "")
        end
    end
    if type(GetItemLinkRequiredLevel) == "function" then
        local okL, lvl = pcall(GetItemLinkRequiredLevel, itemLink)
        if okL and type(lvl) == "number" and lvl > 0 then result.reqLevel = lvl end
    end
    if type(GetItemLinkRequiredChampionPoints) == "function" then
        local okC, cp = pcall(GetItemLinkRequiredChampionPoints, itemLink)
        if okC and type(cp) == "number" and cp > 0 then result.reqCP = cp end
    end
    if type(GetItemLinkValue) == "function" then
        local okV, val = pcall(GetItemLinkValue, itemLink, true)
        if okV and type(val) == "number" and val > 0 then result.sellValue = val end
    end

    if type(GetItemLinkOnUseAbilityInfo) == "function" then
        local okU, hasAbility, abilityHeader, abilityDescription, cooldown = pcall(GetItemLinkOnUseAbilityInfo, itemLink)
        if okU and hasAbility then
            if type(abilityHeader) == "string" and abilityHeader ~= "" then
                local cleanHdr = string.gsub(abilityHeader, "^%s*(.-)%s*$", "%1")
                if cleanHdr ~= "" then
                    result.lines[#result.lines + 1] = "|cFFD966" .. cleanHdr .. "|r"
                end
            end
            if type(abilityDescription) == "string" and abilityDescription ~= "" then
                for seg in string.gmatch(abilityDescription .. "\n", "([^\n]*)\n") do
                    local trimmed = string.gsub(seg, "^%s*(.-)%s*$", "%1")
                    if trimmed ~= "" then
                        result.lines[#result.lines + 1] = "|cE8E2D0" .. trimmed .. "|r"
                        if not result.durationSec then
                            local parsedDur = string.match(trimmed, "for%s+(%d+%.?%d*)%s+second")
                            if parsedDur then
                                result.durationSec = tonumber(parsedDur)
                            end
                        end
                    end
                end
            end
            if type(cooldown) == "number" and cooldown > 0 then
                result.cooldownSec = (cooldown >= 1000) and (cooldown / 1000) or cooldown
            end
        end
    end

    -- Crafted potions list their effects one by one
    if #result.lines == 0 and type(GetItemLinkTraitOnUseAbilityInfo) == "function" then
        for i = 1, 4 do
            local hasTrait, traitDesc, cooldown = GetItemLinkTraitOnUseAbilityInfo(itemLink, i)
            if hasTrait and type(traitDesc) == "string" and traitDesc ~= "" then
                result.lines[#result.lines + 1] = "|cE8E2D0" .. PlainText(traitDesc) .. "|r"
                result.durationSec = result.durationSec or tonumber(string.match(PlainText(traitDesc), "for%s+(%d+%.?%d*)%s+second"))
                if type(cooldown) == "number" and cooldown > 0 and not result.cooldownSec then
                    result.cooldownSec = (cooldown >= 1000) and (cooldown / 1000) or cooldown
                end
            end
        end
    end

    return result
end

local function GetCanonicalDuration(entry, activeTraits, isPoison, durMult, liveStats)
    if liveStats and type(liveStats.durationSec) == "number" and liveStats.durationSec > 0 then
        return liveStats.durationSec
    end
    local effMult = isPoison and 1.0 or durMult
    local primary = (entry and type(entry.requiredTraits) == "table" and entry.requiredTraits[1])
        or (type(activeTraits) == "table" and activeTraits[1])
    if primary then
        local info = TRAIT_EFFECT_INFO[string.lower(primary)]
        if info then
            local baseD = isPoison and info.poiDur or info.potDur
            if type(baseD) == "number" and baseD > 0 then
                return baseD * effMult
            end
        end
    end
    local fallbackBase = (entry and type(entry.baseDuration) == "number" and entry.baseDuration) or (isPoison and 9.0 or 36.6)
    return fallbackBase * effMult
end

local function ShowIdCard(anchorCtrl, entry)
    -- The card belongs to the window: never show it on its own
    local owner = KoSAlchemist.state.ui.window
    if not owner or owner:IsHidden() then HideIdCard() return end
    local dockMode = KoSAlchemist.GetIdCardDockMode and KoSAlchemist:GetIdCardDockMode() or "bottom"
    if dockMode == "off" then HideIdCard() return end
    local drawer = SafeGetControl("KoSAlchemistWindowSettingsDrawer")
    if drawer and not drawer:IsHidden() then return end
    local customDrawer = SafeGetControl("KoSAlchemistWindowCustomComboDrawer")
    if customDrawer and not customDrawer:IsHidden() then return end
    local card = EnsureIdCard()
    if not card or not entry then return end

    local isPoison = (entry.kind == "poison")
    local bestCombo, minReag, slotList, isFallback, goldCost = KoSAlchemist:ResolveBestCombo(entry, false)
    slotList = (type(slotList) == "table") and slotList or {}
    local solv = KoSAlchemist:FindFirstSolventSlot(entry.kind, nil, false)
    local solvTxt = solv and string.format("%s (%d)", solv.name, solv.totalStack or solv.stack or 0) or "|cFF6655None (Check Solvent Proficiency)|r"
    local durMult = KoSAlchemist:GetDurationMultiplier()
    local effMult = isPoison and 1.0 or durMult
    local batchMult = KoSAlchemist:GetBatchMultiplier(entry.kind)
    local ownedCount = KoSAlchemist:GetOwnedFinishedCount(entry)
    local liveStats = GetLiveAlchemyTooltipStats(entry, solv, slotList)
    local activeTraits, canceledTraits = ComputeResultTraits(SplitReagents(bestCombo))
    local canonicalDur = GetCanonicalDuration(entry, activeTraits, isPoison, durMult, liveStats)

    local solidBg = SafeGetControl("KoSAlchemistIdCardSolidBg")
    if solidBg then
        if solidBg.SetColor then pcall(solidBg.SetColor, solidBg, 0.024, 0.024, 0.031, 1.0) end
        if solidBg.SetAlpha then pcall(solidBg.SetAlpha, solidBg, 1.0) end
        if solidBg.SetDrawLevel then pcall(solidBg.SetDrawLevel, solidBg, 0) end
    end
    local bg = SafeGetControl("KoSAlchemistIdCardBg")
    if bg then
        if bg.SetCenterTexture then pcall(bg.SetCenterTexture, bg, "") end
        if bg.SetCenterColor then pcall(bg.SetCenterColor, bg, 0.043, 0.047, 0.063, 0.98) end
        if bg.SetEdgeColor then pcall(bg.SetEdgeColor, bg, 0.898, 0.757, 0.408, 1.0) end
        if bg.SetAlpha then pcall(bg.SetAlpha, bg, 1.0) end
        if bg.SetDrawLevel then pcall(bg.SetDrawLevel, bg, 1) end
    end
    local redAccent = SafeGetControl("KoSAlchemistIdCardRedAccent")
    if redAccent then
        if redAccent.SetColor then pcall(redAccent.SetColor, redAccent, 0.784, 0.118, 0.169, 0.95) end
        if redAccent.SetAlpha then pcall(redAccent.SetAlpha, redAccent, 1.0) end
        if redAccent.SetDrawLevel then pcall(redAccent.SetDrawLevel, redAccent, 2) end
    end
    if card.SetAlpha then pcall(card.SetAlpha, card, 1.0) end
    if card.SetClampedToScreen then pcall(card.SetClampedToScreen, card, true) end

    local typeLbl = SafeGetControl("KoSAlchemistIdCardTypeLabel")
    local maxLbl = SafeGetControl("KoSAlchemistIdCardMaxBatchLabel")
    local titleLbl = SafeGetControl("KoSAlchemistIdCardTitleLabel")
    local lvlLbl = SafeGetControl("KoSAlchemistIdCardLevelLabel")
    local bodyLbl = SafeGetControl("KoSAlchemistIdCardBodyLabel")
    local footLbl = SafeGetControl("KoSAlchemistIdCardFooterLabel")

    if typeLbl then
        if typeLbl.SetFont then pcall(typeLbl.SetFont, typeLbl, "ZoFontGameBold") end
        pcall(typeLbl.SetText, typeLbl, isPoison and "KoS  •  POISON" or "KoS  •  POTION")
    end
    if maxLbl then
        if maxLbl.SetFont then pcall(maxLbl.SetFont, maxLbl, "ZoFontGameBold") end
        local altTotal = KoSAlchemist:GetAltStockCount(entry)
        local altPart = (altTotal > 0) and string.format("  •  |c77D8FFAlts: %d|r", altTotal) or ""
        pcall(maxLbl.SetText, maxLbl, string.format("|cE0B229Bag: %d|r%s  •  |cA8E6A3Craftable: %d|r", ownedCount, altPart, (minReag or 0) * batchMult))
    end
    if titleLbl then
        local displayTitle = (liveStats and liveStats.itemName and liveStats.itemName ~= "") and liveStats.itemName or entry.name
        if titleLbl.SetFont then pcall(titleLbl.SetFont, titleLbl, "ZoFontGameBold") end
        pcall(titleLbl.SetText, titleLbl, string.upper(displayTitle) .. (isFallback and " [ALT]" or ""))
    end
    if lvlLbl then
        local solvTierLabel = "CP 150"
        if solv and solv.name then
            local order = isPoison and POISON_SOLVENT_TIERS or POTION_SOLVENT_TIERS
            for _, tInfo in ipairs(order) do
                if tInfo.name == solv.name then solvTierLabel = tInfo.levelLabel break end
            end
        end
        local durPart = string.format("  •  |cFFD966%.1fs|r", canonicalDur)
        if liveStats then
            local reqL = liveStats.reqLevel or 50
            local reqCP = liveStats.reqCP
            local reqPart = reqCP and string.format("LEVEL %d  •  CP %d", reqL, reqCP) or string.format("LEVEL %d", reqL)
            if liveStats.cooldownSec and liveStats.cooldownSec > 0 then
                pcall(lvlLbl.SetText, lvlLbl, string.format("%s%s  •  CD %.0fs", reqPart, durPart, liveStats.cooldownSec))
            else
                pcall(lvlLbl.SetText, lvlLbl, reqPart .. durPart)
            end
        else
            local baseReq = string.find(solvTierLabel, "CP", 1, true) and ("LEVEL 50  •  " .. solvTierLabel) or string.upper(solvTierLabel)
            pcall(lvlLbl.SetText, lvlLbl, baseReq .. durPart)
        end
    end

    local lines = {}
    if liveStats and type(liveStats.lines) == "table" and #liveStats.lines > 0 then
        for i = 1, math.min(4, #liveStats.lines) do
            lines[#lines + 1] = liveStats.lines[i]
        end
        if liveStats.cooldownSec and liveStats.cooldownSec > 0 then
            lines[#lines + 1] = string.format("|cB8B09CCooldown: %.0fs|r", liveStats.cooldownSec)
        end
    elseif #activeTraits > 0 then
        for i = 1, math.min(4, #activeTraits) do
            local tr = activeTraits[i]
            local info = TRAIT_EFFECT_INFO[tr]
            if info then
                local baseD = isPoison and info.poiDur or info.potDur
                local fmt = isPoison and info.poison or info.potion
                lines[#lines + 1] = "|cE8E2D0" .. string.format(fmt, (baseD or (isPoison and 9.0 or 12.1)) * effMult) .. "|r"
            else
                lines[#lines + 1] = "|cE8E2D0" .. tr .. "|r"
            end
        end
    else
        lines[#lines + 1] = "|cFF6655No matching traits (Inert " .. (isPoison and "Poison" or "Potion") .. ")|r"
    end
    if #canceledTraits > 0 then
        lines[#lines + 1] = "|cD8A657Canceled: " .. table.concat(canceledTraits, ", ") .. "|r"
    end
    if bodyLbl then
        if bodyLbl.SetFont then pcall(bodyLbl.SetFont, bodyLbl, "ZoFontGame") end
        pcall(bodyLbl.SetText, bodyLbl, table.concat(lines, "\n"))
    end

    local priceSources = {}
    local seenSrc = {}
    local reagParts = {}
    for _, item in ipairs(slotList) do
        if item and item.name then
            local uPrice, uSrc = KoSAlchemist:GetReagentPriceInfo(item.name)
            if not seenSrc[uSrc] then
                seenSrc[uSrc] = true
                priceSources[#priceSources + 1] = uSrc
            end
            local amt = item.amt or 0
            local cCol = (amt >= LOW_STOCK_THRESHOLD) and "|cA8E6A3" or (amt > 0 and "|cFFAA44" or "|cFF6655")
            reagParts[#reagParts + 1] = string.format("%s %s(%d)|r", item.name, cCol, amt)
        end
    end
    local srcLabel = (#priceSources > 0) and table.concat(priceSources, "/") or "Tier Est."
    local perUnit = ((goldCost or 0) / math.max(1, batchMult or 1))
    local costStr = string.format("~%dg/ea (~%dg/craft)", math.floor(perUnit + 0.5), math.floor((goldCost or 0) + 0.5))
    local nextAction
    local needsThirdSlot = (#slotList >= 3) and (not (KoSAlchemist.state and KoSAlchemist.state.thirdSlot))
    local missingHerbName, missingHave = nil, 0
    for _, item in ipairs(slotList) do
        if item and item.name and (item.amt or 0) < 1 then
            missingHerbName = item.name
            missingHave = item.amt or 0
            break
        end
    end
    if needsThirdSlot then
        nextAction = "|cC586FFUnlock Laboratory Use (3rd slot)|r"
    elseif not solv then
        nextAction = "|cFFAD42Need usable solvent|r"
    elseif missingHerbName then
        nextAction = string.format("|cFFAD42Need %s (%d/1)|r", missingHerbName, missingHave)
    elseif (minReag or 0) > 0 then
        nextAction = "|c5CE07AReady — Click Craft|r"
    else
        nextAction = "|c9E957ECheck ingredients|r"
    end
    local footLines = {
        "|cE0B229Solvent:|r |cF0ECE1" .. solvTxt .. "|r",
        "|cE0B229Reag:|r |cF0ECE1" .. (#reagParts > 0 and table.concat(reagParts, " + ") or tostring(bestCombo or "")) .. "|r",
        "|cE0B229Cost:|r |cFFD966" .. costStr .. "|r  |c9E957E(" .. srcLabel .. ")|r",
        "|cE0B229Next:|r " .. nextAction,
    }
    if footLbl then
        if footLbl.SetFont then pcall(footLbl.SetFont, footLbl, "ZoFontGameSmall") end
        pcall(footLbl.SetText, footLbl, table.concat(footLines, "\n"))
    end

    local iconTex = SafeGetControl("KoSAlchemistIdCardIconTexture") or rawget(_G, "KoSAlchemistIdCardIconTexture")
    if iconTex and type(iconTex.SetTexture) == "function" then
        local texPath = KoSAlchemist:GetRecipeIcon(entry, solv, slotList, liveStats and liveStats.itemLink or nil)
        pcall(iconTex.SetTexture, iconTex, texPath)
        if iconTex.SetTextureCoords then pcall(iconTex.SetTextureCoords, iconTex, 0, 1, 0, 1) end
        if iconTex.SetColor then pcall(iconTex.SetColor, iconTex, 1, 1, 1, 1) end
        if iconTex.SetAlpha then pcall(iconTex.SetAlpha, iconTex, 1.0) end
        iconTex:SetHidden(false)
    end

    local win = SafeGetControl("KoSAlchemistWindow") or rawget(_G, "KoSAlchemistWindow")
    local screenW, screenH = 1920, 1080
    if GuiRoot and type(GuiRoot.GetWidth) == "function" then
        local okSW, sw = pcall(GuiRoot.GetWidth, GuiRoot)
        if okSW and type(sw) == "number" and sw > 0 then screenW = sw end
    end
    if GuiRoot and type(GuiRoot.GetHeight) == "function" then
        local okSH, sh = pcall(GuiRoot.GetHeight, GuiRoot)
        if okSH and type(sh) == "number" and sh > 0 then screenH = sh end
    end

    local winScale = (win and win.GetScale and win:GetScale()) or 1.0
    winScale = math.max(0.70, math.min(1.50, winScale))
    -- GetWidth() returns scaled pixels; divide by winScale before passing to SetDimensions + SetScale
    local rawWinW = (win and win.GetWidth and win:GetWidth()) or 0
    local winW = ((rawWinW > 0) and rawWinW or (940 * winScale)) / winScale
    local maxHudW = math.max(460, (screenW / winScale) - 32)
    local winLeft = (win and win.GetLeft and win:GetLeft()) or 0
    local useLeftDock = (dockMode == "left" and win ~= nil and winLeft >= math.floor(336 * winScale) + 16)
    local hudW = useLeftDock and 336 or math.max(460, math.min(winW, maxHudW))
    local hudH = useLeftDock and 262 or 112
    if card.SetDimensions then pcall(card.SetDimensions, card, hudW, hudH) end
    if card.SetScale then pcall(card.SetScale, card, winScale) end
    if redAccent and redAccent.SetHeight then pcall(redAccent.SetHeight, redAccent, hudH) end

    -- Keep all reagents with color-coded stock counts (never slice mid-|c...|r escape code)
    local fullReag = (#reagParts > 0) and table.concat(reagParts, " + ") or tostring(bestCombo or "")
    local compactFoot = {
        "|cE0B229Solvent:|r |cF0ECE1" .. solvTxt .. "|r  •  |cE0B229Cost:|r |cFFD966" .. costStr .. "|r |c9E957E(" .. srcLabel .. ")|r",
        "|cE0B229Reag:|r |cF0ECE1" .. fullReag .. "|r",
    }
    if footLbl then
        if footLbl.SetFont then pcall(footLbl.SetFont, footLbl, "ZoFontGameSmall") end
        if footLbl.SetMaxLineCount then pcall(footLbl.SetMaxLineCount, footLbl, useLeftDock and 3 or 2) end
        pcall(footLbl.SetText, footLbl, table.concat(compactFoot, "\n"))
    end

    -- Keep up to 3-4 trait lines intact (let ZoLabel ellipsis handle width without breaking |c...|r tags)
    local trimmedBody = {}
    local maxLines = useLeftDock and 4 or 3
    for i = 1, math.min(maxLines, #lines) do
        trimmedBody[#trimmedBody + 1] = lines[i]
    end
    if bodyLbl then
        pcall(bodyLbl.SetText, bodyLbl, table.concat(trimmedBody, "\n"))
    end

    if useLeftDock then
        if iconTex then
            pcall(iconTex.ClearAnchors, iconTex)
            pcall(iconTex.SetAnchor, iconTex, TOPLEFT, card, TOPLEFT, 14, 14)
        end
        if typeLbl then
            pcall(typeLbl.ClearAnchors, typeLbl)
            pcall(typeLbl.SetAnchor, typeLbl, TOPLEFT, card, TOPLEFT, 68, 12)
            pcall(typeLbl.SetDimensions, typeLbl, hudW - 82, 16)
        end
        if titleLbl then
            pcall(titleLbl.ClearAnchors, titleLbl)
            pcall(titleLbl.SetAnchor, titleLbl, TOPLEFT, card, TOPLEFT, 68, 28)
            pcall(titleLbl.SetDimensions, titleLbl, hudW - 82, 34)
            if titleLbl.SetMaxLineCount then pcall(titleLbl.SetMaxLineCount, titleLbl, 2) end
        end
        if lvlLbl then
            pcall(lvlLbl.ClearAnchors, lvlLbl)
            pcall(lvlLbl.SetAnchor, lvlLbl, TOPLEFT, card, TOPLEFT, 14, 68)
            pcall(lvlLbl.SetDimensions, lvlLbl, hudW - 28, 18)
        end
        if maxLbl then
            pcall(maxLbl.ClearAnchors, maxLbl)
            pcall(maxLbl.SetAnchor, maxLbl, TOPLEFT, card, TOPLEFT, 14, 88)
            pcall(maxLbl.SetDimensions, maxLbl, hudW - 28, 18)
            if maxLbl.SetHorizontalAlignment then pcall(maxLbl.SetHorizontalAlignment, maxLbl, TEXT_ALIGN_LEFT) end
        end
        if bodyLbl then
            if bodyLbl.SetFont then pcall(bodyLbl.SetFont, bodyLbl, "ZoFontGameSmall") end
            if bodyLbl.SetMaxLineCount then pcall(bodyLbl.SetMaxLineCount, bodyLbl, 4) end
            pcall(bodyLbl.ClearAnchors, bodyLbl)
            pcall(bodyLbl.SetAnchor, bodyLbl, TOPLEFT, card, TOPLEFT, 14, 114)
            pcall(bodyLbl.SetDimensions, bodyLbl, hudW - 28, 76)
        end
        if footLbl then
            pcall(footLbl.ClearAnchors, footLbl)
            pcall(footLbl.SetAnchor, footLbl, BOTTOMLEFT, card, BOTTOMLEFT, 14, -10)
            pcall(footLbl.SetDimensions, footLbl, hudW - 28, 56)
            if footLbl.SetHorizontalAlignment then pcall(footLbl.SetHorizontalAlignment, footLbl, TEXT_ALIGN_LEFT) end
        end
    else
        if iconTex then
            pcall(iconTex.ClearAnchors, iconTex)
            pcall(iconTex.SetAnchor, iconTex, LEFT, card, LEFT, 16, 0)
        end
        local col1W = math.max(185, math.min(245, math.floor(hudW * 0.25)))
        local col2Left = 68 + col1W + 14
        -- Reserve right column width (maxLbl 230px + 14px margin + 12px gutter) so trait text never overlaps
        local col2W = math.max(180, hudW - col2Left - 256)

        if typeLbl then
            pcall(typeLbl.ClearAnchors, typeLbl)
            pcall(typeLbl.SetAnchor, typeLbl, TOPLEFT, card, TOPLEFT, 68, 10)
            pcall(typeLbl.SetDimensions, typeLbl, col1W, 16)
        end
        if titleLbl then
            pcall(titleLbl.ClearAnchors, titleLbl)
            pcall(titleLbl.SetAnchor, titleLbl, TOPLEFT, card, TOPLEFT, 68, 28)
            pcall(titleLbl.SetDimensions, titleLbl, col1W, 34)
            if titleLbl.SetMaxLineCount then pcall(titleLbl.SetMaxLineCount, titleLbl, 2) end
        end
        if lvlLbl then
            pcall(lvlLbl.ClearAnchors, lvlLbl)
            pcall(lvlLbl.SetAnchor, lvlLbl, BOTTOMLEFT, card, BOTTOMLEFT, 68, -10)
            pcall(lvlLbl.SetDimensions, lvlLbl, col1W + 20, 18)
        end
        if bodyLbl then
            if bodyLbl.SetFont then pcall(bodyLbl.SetFont, bodyLbl, "ZoFontGameSmall") end
            if bodyLbl.SetMaxLineCount then pcall(bodyLbl.SetMaxLineCount, bodyLbl, 3) end
            pcall(bodyLbl.ClearAnchors, bodyLbl)
            pcall(bodyLbl.SetAnchor, bodyLbl, TOPLEFT, card, TOPLEFT, col2Left, 10)
            pcall(bodyLbl.SetDimensions, bodyLbl, col2W, 54)
        end
        if maxLbl then
            pcall(maxLbl.ClearAnchors, maxLbl)
            pcall(maxLbl.SetAnchor, maxLbl, TOPRIGHT, card, TOPRIGHT, -14, 10)
            pcall(maxLbl.SetDimensions, maxLbl, 230, 18)
            if maxLbl.SetHorizontalAlignment then pcall(maxLbl.SetHorizontalAlignment, maxLbl, TEXT_ALIGN_RIGHT) end
        end
        if footLbl then
            pcall(footLbl.ClearAnchors, footLbl)
            pcall(footLbl.SetAnchor, footLbl, BOTTOMRIGHT, card, BOTTOMRIGHT, -14, -10)
            pcall(footLbl.SetDimensions, footLbl, math.max(300, hudW - col1W - 102), 34)
            if footLbl.SetHorizontalAlignment then pcall(footLbl.SetHorizontalAlignment, footLbl, TEXT_ALIGN_RIGHT) end
        end
    end

    pcall(card.ClearAnchors, card)
    local needSpace = hudH * winScale + 8
    if useLeftDock then
        card:SetAnchor(TOPRIGHT, win, TOPLEFT, -8, 0)
    elseif win then
        local winBottom = (win.GetBottom and win:GetBottom()) or 0
        local winTop = (win.GetTop and win:GetTop()) or 0
        local belowSpace = screenH - winBottom - 12
        local aboveSpace = winTop - 12
        if winBottom > 0 and belowSpace >= needSpace then
            card:SetAnchor(TOPLEFT, win, BOTTOMLEFT, 0, 8)
        elseif winTop > 0 and aboveSpace >= needSpace then
            card:SetAnchor(BOTTOMLEFT, win, TOPLEFT, 0, -8)
        else
            -- Window fills the screen height: dock cleanly just above the bottom dock so the card is always visible
            card:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 0, -80)
        end
    elseif anchorCtrl then
        card:SetAnchor(TOPLEFT, anchorCtrl, BOTTOMLEFT, 0, 8)
    end

    if type(DT_HIGH) == "number" and card.SetDrawTier then pcall(card.SetDrawTier, card, DT_HIGH) end
    if type(DL_OVERLAY) == "number" and card.SetDrawLayer then pcall(card.SetDrawLayer, card, DL_OVERLAY) end
    if card.SetDrawLevel then pcall(card.SetDrawLevel, card, 500) end
    if card.BringToTop then pcall(card.BringToTop, card) end
    if card.SetAlpha then pcall(card.SetAlpha, card, 1.0) end
    card:SetHidden(false)
end

function KoSAlchemist:ShowIdCard(entry)
    local win = (self.state and self.state.ui and self.state.ui.window) or SafeGetControl("KoSAlchemistWindow")
    if entry then ShowIdCard(win, entry) end
end

function KoSAlchemist:HideIdCard()
    HideIdCard()
end

function KoSAlchemist:SelectAndLoadRecipe(entry, forceTwoReag)
    if not entry then return end
    self:ScanInventory()
    self:RefreshStatus()
    local bestCombo, minReag, _, isFallback = self:ResolveBestCombo(entry, forceTwoReag)
    self.state.selectedEntry = entry
    self.state.selectedRecipe = {
        name = entry.name,
        kind = entry.kind,
        effect = entry.effect,
        baseDuration = entry.baseDuration,
        requiredTraits = entry.requiredTraits,
        cardLines = entry.cardLines,
        combos = entry.combos,
        reagents = bestCombo,
        minReag = minReag,
        isFallback = isFallback,
        forceTwoReag = forceTwoReag,
    }
    self:UpdateSelectedLabel()
    self:LoadIntoStation(self.state.selectedRecipe, forceTwoReag)
    self:RenderList()
    ShowIdCard(self.state.ui and self.state.ui.window, entry)
end

function KoSAlchemist:EnsureRows()
    local panel = self.state.ui.listPanel
    if not panel then return end
    local targetCount = math.max(self.state.pageSize or 11, #self.state.rows)

    for i = #self.state.rows + 1, targetCount do
        local row = WINDOW_MANAGER:CreateControl("KoSAlchemistRow" .. i, panel, CT_BACKDROP)
        row:SetHeight(36)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, 10 + (i - 1) * 38)
        row:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -10, 10 + (i - 1) * 38)
        row:SetCenterColor(0.06, 0.06, 0.08, 0.92)
        row:SetEdgeColor(0.22, 0.19, 0.12, 0.65)
        row:SetMouseEnabled(true)

        local icon = WINDOW_MANAGER:CreateControl("KoSAlchemistRowIcon" .. i, row, CT_TEXTURE)
        icon:SetDimensions(24, 24)
        icon:ClearAnchors()
        icon:SetAnchor(LEFT, row, LEFT, 8, 0)
        icon:SetTexture(TEX_POTION)
        if icon.SetTextureCoords then pcall(icon.SetTextureCoords, icon, 0, 1, 0, 1) end
        if icon.SetColor then pcall(icon.SetColor, icon, 1, 1, 1, 1) end
        if icon.SetAlpha then pcall(icon.SetAlpha, icon, 1.0) end
        if type(DL_CONTROLS) == "number" and icon.SetDrawLayer then pcall(icon.SetDrawLayer, icon, DL_CONTROLS) end
        if icon.SetDrawLevel then pcall(icon.SetDrawLevel, icon, 5) end
        icon:SetHidden(true)
        icon:SetMouseEnabled(true)

        local bagLabel = WINDOW_MANAGER:CreateControl("KoSAlchemistRowBag" .. i, row, CT_LABEL)
        bagLabel:SetFont("ZoFontGameSmall")
        bagLabel:ClearAnchors()
        bagLabel:SetAnchor(RIGHT, row, RIGHT, -194, 0)
        bagLabel:SetDimensions(250, 26)
        bagLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        bagLabel:SetMaxLineCount(1)
        if TEXT_WRAP_MODE_ELLIPSIS and bagLabel.SetWrapMode then
            bagLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
        bagLabel:SetMouseEnabled(true)

        local nameLabel = WINDOW_MANAGER:CreateControl("KoSAlchemistRowName" .. i, row, CT_LABEL)
        nameLabel:SetFont("ZoFontGame")
        nameLabel:SetHeight(26)
        nameLabel:ClearAnchors()
        nameLabel:SetAnchor(LEFT, icon, RIGHT, 6, 0)
        nameLabel:SetAnchor(RIGHT, bagLabel, LEFT, -8, 0)
        nameLabel:SetMaxLineCount(1)
        if TEXT_WRAP_MODE_ELLIPSIS and nameLabel.SetWrapMode then
            nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
        nameLabel:SetMouseEnabled(true)

        local saveBtn = WINDOW_MANAGER:CreateControl("KoSAlchemistRowSave" .. i, row, CT_BUTTON)
        saveBtn:SetFont("ZoFontGameSmall")
        saveBtn:SetDimensions(74, 24)
        saveBtn:ClearAnchors()
        saveBtn:SetAnchor(RIGHT, row, RIGHT, -112, 0)
        saveBtn:SetText("Save")
        AttachTooltip(saveBtn, "Save Recipe", "Bookmark this recipe under the Saved tab for quick access and Restock.")

        local loadBtn = WINDOW_MANAGER:CreateControl("KoSAlchemistRowLoad" .. i, row, CT_BUTTON)
        loadBtn:SetFont("ZoFontGameSmall")
        loadBtn:SetDimensions(98, 24)
        loadBtn:ClearAnchors()
        loadBtn:SetAnchor(RIGHT, row, RIGHT, -8, 0)
        loadBtn:SetText("Load")
        AttachTooltip(loadBtn, "Load Recipe", "Put these ingredients into the alchemy station, then click Craft below.")

        self.state.rows[i] = {
            frame = row,
            icon = icon,
            nameLabel = nameLabel,
            bagLabel = bagLabel,
            saveBtn = saveBtn,
            loadBtn = loadBtn,
            entry = nil,
            forceTwoReag = false,
        }

        local function OnRowEnter()
            local r = self.state.rows[i]
            if r and r.entry then ShowIdCard(r.frame, r.entry) end
        end
        local function OnRowExit()
            local sel = self.state.selectedEntry
            if sel then
                ShowIdCard(self.state.ui and self.state.ui.window, sel)
            else
                HideIdCard()
            end
        end
        local function OnRowClick(_, button, upInside)
            if not upInside then return end
            local r = self.state.rows[i]
            if not r or not r.entry then return end
            if button == MOUSE_BUTTON_INDEX_RIGHT then
                self:ShowRowContextMenu(r.frame, r.entry)
            elseif button == MOUSE_BUTTON_INDEX_LEFT then
                self:SelectAndLoadRecipe(r.entry, r.forceTwoReag)
            end
        end

        local function OnRowWheel(_, delta)
            if delta > 0 then
                self.state.page = math.max(1, (self.state.page or 1) - 1)
            elseif delta < 0 then
                self.state.page = (self.state.page or 1) + 1
            end
            self:RenderList()
        end
        row:SetHandler("OnMouseEnter", OnRowEnter)
        row:SetHandler("OnMouseExit", OnRowExit)
        row:SetHandler("OnMouseUp", OnRowClick)
        row:SetHandler("OnMouseWheel", OnRowWheel)
        icon:SetHandler("OnMouseEnter", OnRowEnter)
        icon:SetHandler("OnMouseExit", OnRowExit)
        icon:SetHandler("OnMouseUp", OnRowClick)
        icon:SetHandler("OnMouseWheel", OnRowWheel)
        nameLabel:SetHandler("OnMouseEnter", OnRowEnter)
        nameLabel:SetHandler("OnMouseExit", OnRowExit)
        nameLabel:SetHandler("OnMouseUp", OnRowClick)
        nameLabel:SetHandler("OnMouseWheel", OnRowWheel)
        bagLabel:SetHandler("OnMouseEnter", OnRowEnter)
        bagLabel:SetHandler("OnMouseExit", OnRowExit)
        bagLabel:SetHandler("OnMouseUp", OnRowClick)
        bagLabel:SetHandler("OnMouseWheel", OnRowWheel)
    end

    -- Keep row anchors synchronized with ListPanel (scale-independent)
    for i = 1, #self.state.rows do
        local r = self.state.rows[i]
        if r and r.frame then
            r.frame:SetHeight(36)
            r.frame:ClearAnchors()
            r.frame:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, 10 + (i - 1) * 38)
            r.frame:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -10, 10 + (i - 1) * 38)
            if r.nameLabel and r.icon and r.bagLabel then
                r.nameLabel:SetHeight(26)
                r.nameLabel:ClearAnchors()
                r.nameLabel:SetAnchor(LEFT, r.icon, RIGHT, 6, 0)
                r.nameLabel:SetAnchor(RIGHT, r.bagLabel, LEFT, -8, 0)
            end
        end
    end
end

function KoSAlchemist:ShowRowContextMenu(anchorCtrl, entry)
    if not entry then return end
    if type(ClearMenu) ~= "function" or type(AddMenuItem) ~= "function" or type(ShowMenu) ~= "function" then
        return
    end
    pcall(ClearMenu)
    local isFav = (self.savedVars and self.savedVars.favorites and self.savedVars.favorites[entry.name] == true)
    if entry.isMixerResult then
        pcall(AddMenuItem, "Save Custom Recipe", function()
            self:SaveMixerRecipe(entry)
        end)
    else
        pcall(AddMenuItem, isFav and "Remove from Saved" or "Save Recipe", function()
            if self.savedVars then
                self.savedVars.favorites[entry.name] = (not isFav) or nil
                self:Invalidate()
                self:RefreshStatus()
                self:RenderList()
            end
        end)
    end
    pcall(AddMenuItem, string.format("+Queue (%dx)", self.state.batchSize or 1), function()
        self.state.selectedEntry = entry
        self.state.selectedRecipe = entry
        self:QueueSelected()
    end)
    pcall(AddMenuItem, "Craft 1x Now", function()
        self:SelectAndLoadRecipe(entry, false)
        self:CraftRecipe(entry, 1, false)
    end)
    pcall(AddMenuItem, "Link Combo to Chat", function()
        local combo = entry.reagents or (entry.combos and entry.combos[1]) or ""
        if combo ~= "" then
            local line = string.format("[KoS] %s: %s", entry.name, combo)
            if type(StartChatInput) == "function" then
                pcall(StartChatInput, line)
            else
                EmitChat(line)
            end
        end
    end)
    local comboForBan = entry.reagents or (entry.combos and entry.combos[1]) or ""
    if comboForBan ~= "" and self.savedVars then
        pcall(AddMenuItem, "Set Tag (" .. tostring(self:GetRecipeTag(entry.name) or "None") .. ")...", function()
            if type(ClearMenu) ~= "function" or type(AddMenuItem) ~= "function" or type(ShowMenu) ~= "function" then return end
            pcall(ClearMenu)
            for _, tagName in ipairs(self:GetAvailableRecipeTags()) do
                pcall(AddMenuItem, "Tag: " .. tagName, function()
                    self:SetRecipeTag(entry.name, tagName)
                    self:RefreshStatus()
                    self:RenderList()
                end)
            end
            pcall(AddMenuItem, "Clear Tag", function()
                self:SetRecipeTag(entry.name, nil)
                self:RefreshStatus()
                self:RenderList()
            end)
            pcall(ShowMenu, anchorCtrl)
        end)
        for _, rn in ipairs(SplitReagents(comboForBan)) do
            local cleanR = CleanEsoItemName(rn)
            local isPinned = self:IsReagentPinned(cleanR)
            local isBanned = self:IsReagentBanned(cleanR)
            pcall(AddMenuItem, (isPinned and "Unpin Herb: " or "Pin Herb: ") .. rn, function()
                self.savedVars.pinnedReagents = self.savedVars.pinnedReagents or {}
                self.savedVars.bannedReagents = self.savedVars.bannedReagents or {}
                if isPinned then
                    self.savedVars.pinnedReagents[cleanR] = nil
                else
                    self.savedVars.pinnedReagents[cleanR] = true
                    self.savedVars.bannedReagents[cleanR] = nil
                end
                self:Invalidate()
                if self.state.viewMode == "mixer" then self:ComputeMixerResults(); self:SyncMixerUI() end
                self:RefreshStatus()
                self:RenderList()
                EmitChat("[KoS Herbs] " .. (isPinned and "Unpinned " or "Pinned ") .. rn .. ".")
            end)
            pcall(AddMenuItem, (isBanned and "Unban Herb: " or "Ban Herb: ") .. rn, function()
                self.savedVars.bannedReagents = self.savedVars.bannedReagents or {}
                self.savedVars.pinnedReagents = self.savedVars.pinnedReagents or {}
                if isBanned then
                    self.savedVars.bannedReagents[cleanR] = nil
                else
                    self.savedVars.bannedReagents[cleanR] = true
                    self.savedVars.pinnedReagents[cleanR] = nil
                end
                self:Invalidate()
                if self.state.viewMode == "mixer" then self:ComputeMixerResults(); self:SyncMixerUI() end
                self:RefreshStatus()
                self:RenderList()
                EmitChat("[KoS Herbs] " .. (isBanned and "Unbanned " or "Banned ") .. rn .. ".")
            end)
        end
    end
    if entry.isCustomRecipe and not entry.isMixerResult then
        pcall(AddMenuItem, "Delete Custom Recipe", function()
            if self.savedVars and type(self.savedVars.customRecipes) == "table" then
                local keep = {}
                for _, cr in ipairs(self.savedVars.customRecipes) do
                    if cr.name ~= entry.name then keep[#keep + 1] = cr end
                end
                self.savedVars.customRecipes = keep
                if self.savedVars.favorites then self.savedVars.favorites[entry.name] = nil end
                self:Invalidate()
                self:RefreshStatus()
                self:RenderList()
            end
        end)
    end
    pcall(ShowMenu, anchorCtrl)
end

function KoSAlchemist:LayoutMixerChips()
    local m = self.state and self.state.mixer
    local area = self.state and self.state.ui and self.state.ui.mixerChipArea
    if not m or not m.chipsBuilt or not area then return end
    local win = (self.state.ui and self.state.ui.window) or SafeGetControl("KoSAlchemistWindow")
    local curScale = (win and win.GetScale and win:GetScale()) or 1.0
    if curScale <= 0 then curScale = 1.0 end
    local winW = ((win and win.GetWidth and win:GetWidth()) or 940) / curScale
    local areaW = math.max(700, winW - 48)
    local cols = 6
    local gap = 3
    local chipW = math.floor((areaW - (cols - 1) * gap) / cols)
    local chipH = 22
    for idx, item in ipairs(m.chips) do
        local col = (idx - 1) % cols
        local row = math.floor((idx - 1) / cols)
        item.btn:SetDimensions(chipW, chipH)
        item.btn:ClearAnchors()
        item.btn:SetAnchor(TOPLEFT, area, TOPLEFT, col * (chipW + gap), row * (chipH + 2))
    end
end

function KoSAlchemist:SyncMixerUI()
    local m = self.state and self.state.mixer
    local ui = self.state and self.state.ui
    if not m or not ui then return end
    m.excluded = m.excluded or {}
    local selectedCount, exCount = 0, 0
    local selectedMap = {}
    for _, tr in ipairs(m.traits) do selectedMap[tr] = true; selectedCount = selectedCount + 1 end
    for _, on in pairs(m.excluded) do if on then exCount = exCount + 1 end end
    if ui.mixerKindBtn then
        ui.mixerKindBtn:SetText(m.kind == "poison" and "Type: Poison" or "Type: Potion")
    end
    if ui.mixerCountLabel then
        local pinCount = #self:GetPinnedReagentsList()
        if exCount > 0 or pinCount > 0 then
            local parts = { string.format("W:%d/3", selectedCount) }
            if exCount > 0 then parts[#parts + 1] = string.format("X:%d", exCount) end
            if pinCount > 0 then parts[#parts + 1] = string.format("P:%d", pinCount) end
            ui.mixerCountLabel:SetText(table.concat(parts, " "))
        else
            ui.mixerCountLabel:SetText(string.format("Selected: %d/3", selectedCount))
        end
    end
    for _, item in ipairs(m.chips) do
        local active = selectedMap[item.trait] == true
        local excluded = (m.excluded[item.trait] == true)
        if item.btn.SetNormalFontColor then
            if active then
                pcall(item.btn.SetNormalFontColor, item.btn, 1.0, 0.88, 0.42, 1.0)
                pcall(item.btn.SetMouseOverFontColor, item.btn, 1.0, 0.95, 0.65, 1.0)
                pcall(item.btn.SetPressedFontColor, item.btn, 1.0, 0.88, 0.42, 1.0)
            elseif excluded then
                pcall(item.btn.SetNormalFontColor, item.btn, 0.95, 0.35, 0.35, 1.0)
                pcall(item.btn.SetMouseOverFontColor, item.btn, 1.0, 0.55, 0.55, 1.0)
                pcall(item.btn.SetPressedFontColor, item.btn, 0.95, 0.35, 0.35, 1.0)
            else
                pcall(item.btn.SetNormalFontColor, item.btn, 0.78, 0.76, 0.70, 1.0)
                pcall(item.btn.SetMouseOverFontColor, item.btn, 0.95, 0.90, 0.75, 1.0)
                pcall(item.btn.SetPressedFontColor, item.btn, 0.78, 0.76, 0.70, 1.0)
            end
        end
        if item.bg then
            if active then
                if item.bg.SetEdgeColor then pcall(item.bg.SetEdgeColor, item.bg, 0.90, 0.76, 0.41, 1.0) end
                if item.bg.SetCenterColor then pcall(item.bg.SetCenterColor, item.bg, 0.24, 0.18, 0.08, 0.98) end
            elseif excluded then
                if item.bg.SetEdgeColor then pcall(item.bg.SetEdgeColor, item.bg, 0.80, 0.18, 0.18, 0.95) end
                if item.bg.SetCenterColor then pcall(item.bg.SetCenterColor, item.bg, 0.24, 0.07, 0.07, 0.96) end
            else
                if item.bg.SetEdgeColor then pcall(item.bg.SetEdgeColor, item.bg, 0.30, 0.26, 0.16, 0.45) end
                if item.bg.SetCenterColor then pcall(item.bg.SetCenterColor, item.bg, 0.07, 0.07, 0.10, 0.85) end
            end
        end
    end
end

function KoSAlchemist:ComputeMixerResults()
    local m = self.state.mixer
    m.results = {}
    if #m.traits == 0 then return m.results end
    local want = {}
    for _, tr in ipairs(m.traits) do want[tr] = true end
    local excluded = m.excluded or {}
    local pinnedList = self:GetPinnedReagentsList()
    local unknownByReag = {}
    for _, u in ipairs(self.state.unknownTraits or {}) do
        if u.reagent and u.trait then
            unknownByReag[u.reagent] = unknownByReag[u.reagent] or {}
            unknownByReag[u.reagent][u.trait] = true
        end
    end
    local pool = {}
    for name, traits in pairs(REAGENT_TRAITS) do
        if not self:IsReagentBanned(name) then
            for _, tr in ipairs(traits) do
                if want[tr] then pool[#pool + 1] = name break end
            end
        end
    end
    table.sort(pool)
    local allowThree = (self.state.thirdSlot ~= false)
    local solv = self:FindFirstSolventSlot(m.kind, nil, false)
    local mode = self:GetComboMode()
    local found = {}

    local function PushCombo(names, active)
        local activeMap = {}
        for _, tr in ipairs(active) do
            if excluded[tr] then return end
            activeMap[tr] = true
        end
        for _, need in ipairs(m.traits) do
            if not activeMap[need] then return end
        end
        if #pinnedList > 0 then
            local used = {}
            for _, rn in ipairs(names) do used[CleanEsoItemName(rn)] = true end
            for _, pinName in ipairs(pinnedList) do
                if not used[pinName] then return end
            end
        end
        local learnsTrait = false
        for _, tr in ipairs(active) do
            for _, rn in ipairs(names) do
                if unknownByReag[rn] and unknownByReag[rn][tr] then
                    learnsTrait = true
                    break
                end
            end
            if learnsTrait then break end
        end
        local slots, missing, minAmt = {}, {}, 999999
        for _, n in ipairs(names) do
            local si = self:FindItemSlot(n)
            local amt = si and (si.totalStack or si.stack or 0) or 0
            slots[#slots + 1] = { name = n, slot = si, amt = amt }
            if amt <= 0 then missing[#missing + 1] = n end
            if amt < minAmt then minAmt = amt end
        end
        if minAmt == 999999 then minAmt = 0 end
        local comboStr = table.concat(names, " + ")
        local cost = self:ScoreComboGold(names)
        local canCraft = (solv ~= nil and minAmt > 0)
        local scarcityScore = (ScoreComboScarcity and ScoreComboScarcity(names, slots)) or minAmt
        local prettyTraits = {}
        for _, tr in ipairs(active) do
            prettyTraits[#prettyTraits + 1] = (string.gsub(tr, "(%a)([%w']*)", function(a, b) return string.upper(a) .. b end))
        end
        local prefix = (m.kind == "poison") and "Mix Poison: " or "Mix Potion: "
        local durBase = (m.kind == "poison") and 9.0 or 12.1
        found[#found + 1] = {
            name = prefix .. table.concat(prettyTraits, " + "),
            kind = m.kind,
            effect = table.concat(prettyTraits, " + "),
            baseDuration = durBase,
            requiredTraits = active,
            combos = { comboStr },
            reagents = comboStr,
            minReag = minAmt,
            missingNames = missing,
            hasSolvent = (solv ~= nil),
            needsLab = false,
            canCraft = canCraft,
            goldCost = cost,
            scarcityScore = scarcityScore,
            reagCount = #names,
            learnsTrait = learnsTrait,
            isMixerResult = true,
            isFav = false,
            ownedCount = 0,
        }
    end

    for i = 1, #pool do
        for j = i + 1, #pool do
            local pair = { pool[i], pool[j] }
            local active2 = ComputeResultTraits(pair)
            local key2 = (#active2 > 0) and table.concat(active2, "|") or ""
            if #active2 >= #m.traits then
                PushCombo(pair, active2)
            end
            if allowThree then
                for k = j + 1, #pool do
                    local triple = { pool[i], pool[j], pool[k] }
                    local active3 = ComputeResultTraits(triple)
                    if #active3 >= #m.traits and table.concat(active3, "|") ~= key2 then
                        PushCombo(triple, active3)
                    end
                end
            end
        end
    end

    table.sort(found, function(a, b)
        if a.canCraft ~= b.canCraft then return a.canCraft end
        if a.minReag > 0 and b.minReag > 0 then
            if mode == "cheapest" and a.goldCost ~= b.goldCost then return a.goldCost < b.goldCost end
            if mode == "maxstack" and a.minReag ~= b.minReag then return a.minReag > b.minReag end
            if mode == "scarcity" and a.scarcityScore ~= b.scarcityScore then return a.scarcityScore < b.scarcityScore end
        end
        if #a.missingNames ~= #b.missingNames then return #a.missingNames < #b.missingNames end
        if a.reagCount ~= b.reagCount then return a.reagCount < b.reagCount end
        if a.goldCost ~= b.goldCost then return a.goldCost < b.goldCost end
        return a.reagents < b.reagents
    end)

    for i = 1, math.min(30, #found) do
        m.results[i] = found[i]
    end
    return m.results
end

function KoSAlchemist:EnsureMixerChips()
    local m = self.state.mixer
    local area = self.state.ui and self.state.ui.mixerChipArea
    if not m or m.chipsBuilt or not area then return end
    local traits = {}
    for tr, _ in pairs(OPP_TRAIT_MAP) do traits[#traits + 1] = tr end
    table.sort(traits)
    local shortLabels = {
        ["creeping ravage health"] = "Creep. Health",
        ["restore health"] = "Health",
        ["restore magicka"] = "Magicka",
        ["restore stamina"] = "Stamina",
        ["lingering health"] = "Ling. Health",
        ["ravage health"] = "Rvg. Health",
        ["ravage magicka"] = "Rvg. Magicka",
        ["ravage stamina"] = "Rvg. Stamina",
        ["spell resistance"] = "Spell Resist",
        ["increase power"] = "Power",
        ["damage shield"] = "Shield",
        ["heal absorption"] = "Heal Absorb",
        ["lower spell resist"] = "Breach",
        ["increase spell resist"] = "Spell Resist",
        ["unstoppable"] = "Unstoppable",
        ["vulnerability"] = "Vulnerability",
        ["uncertainty"] = "Uncertainty",
        ["entrapment"] = "Entrapment",
        ["enervation"] = "Enervation",
        ["hindrance"] = "Hindrance",
        ["cowardice"] = "Cowardice",
        ["protection"] = "Protection",
        ["detection"] = "Detection",
        ["invisible"] = "Invisible",
    }
    for idx, tr in ipairs(traits) do
        local label = shortLabels[tr] or (string.gsub(tr, "(%a)([%w']*)", function(a, b) return string.upper(a) .. b end))
        local bg = WINDOW_MANAGER:CreateControl("KoSAlchemistMixChipBg" .. idx, area, CT_BACKDROP)
        bg:SetEdgeColor(0.30, 0.26, 0.16, 0.45)
        bg:SetCenterColor(0.07, 0.07, 0.10, 0.85)
        local btn = WINDOW_MANAGER:CreateControl("KoSAlchemistMixChip" .. idx, area, CT_BUTTON)
        btn:SetFont("ZoFontGameSmall")
        btn:SetText(label)
        bg:ClearAnchors()
        bg:SetAnchor(TOPLEFT, btn, TOPLEFT, 0, 0)
        bg:SetAnchor(BOTTOMRIGHT, btn, BOTTOMRIGHT, 0, 0)
        if btn.SetDrawLevel then pcall(btn.SetDrawLevel, btn, 5) end
        if bg.SetDrawLevel then pcall(bg.SetDrawLevel, bg, 4) end
        if btn.EnableMouseButton then
            pcall(btn.EnableMouseButton, btn, MOUSE_BUTTON_INDEX_RIGHT or 2, true)
        end
        btn:SetHandler("OnClicked", function(_, button)
            m.excluded = m.excluded or {}
            local rightBtn = MOUSE_BUTTON_INDEX_RIGHT or 2
            local foundIdx = nil
            for i, sel in ipairs(m.traits) do
                if sel == tr then foundIdx = i break end
            end
            if button == rightBtn then
                if foundIdx then table.remove(m.traits, foundIdx) end
                m.excluded[tr] = (not m.excluded[tr]) or nil
            else
                m.excluded[tr] = nil
                if foundIdx then
                    table.remove(m.traits, foundIdx)
                elseif #m.traits < 3 then
                    m.traits[#m.traits + 1] = tr
                else
                    self:SetStatusBanner("Trait Mixer: max 3 wanted traits. Click an active trait to remove it.", 5000)
                    return
                end
            end
            self:ComputeMixerResults()
            self:SyncMixerUI()
            self.state.page = 1
            self:RefreshStatus()
            self:RenderList()
        end)
        AttachTooltip(btn, label, "Left-click: Want trait (max 3). Right-click: Exclude trait (must NOT appear in result).")
        m.chips[#m.chips + 1] = { trait = tr, btn = btn, bg = bg }
    end
    m.chipsBuilt = true
    self:LayoutMixerChips()
    self:SyncMixerUI()
end

function KoSAlchemist:SaveMixerRecipe(res)
    if not res or not self.savedVars then return end
    if type(self.savedVars.customRecipes) ~= "table" then self.savedVars.customRecipes = {} end
    local cleanName = string.gsub(res.name or "Custom Mix", "^Mix%s+", "")
    local sortedTraits = {}
    for _, tr in ipairs(res.requiredTraits or {}) do sortedTraits[#sortedTraits + 1] = tr end
    table.sort(sortedTraits)
    local dup = false
    for _, cr in ipairs(self.savedVars.customRecipes) do
        if cr.name == cleanName then
            -- Add combo if not already present
            local hasCombo = false
            for _, c in ipairs(cr.combos or {}) do if c == res.reagents then hasCombo = true break end end
            if not hasCombo then cr.combos[#cr.combos + 1] = res.reagents end
            dup = true
            break
        end
    end
    if not dup then
        self.savedVars.customRecipes[#self.savedVars.customRecipes + 1] = {
            name = cleanName,
            kind = res.kind,
            effect = res.effect,
            baseDuration = res.baseDuration,
            requiredTraits = sortedTraits,
            combos = { res.reagents },
            isCustomRecipe = true,
        }
    end
    self.savedVars.favorites[cleanName] = true
    self:Invalidate()
    self:RefreshStatus()
    self:RenderList()
    local msg = string.format("Saved '%s' (%s) to Saved tab!", cleanName, res.reagents)
    EmitChat("[KoS Mixer] " .. msg)
    self:SetStatusBanner(msg, 6000)
end

function KoSAlchemist:BuildShoppingList()
    self:ScanInventory()
    self:ScanActiveDailyWrits()
    self:ScanMasterWrits()
    local neededReags, neededSolvents = {}, {}
    local rMin, rMax = self:GetRestockLimits()
    local favs = (self.savedVars and self.savedVars.favorites) or {}
    local all = self:GetAllCatalogEntries()

    local function AddReagNeed(name, qty)
        local key = CleanEsoItemName(name)
        if key == "" or qty <= 0 then return end
        neededReags[key] = (neededReags[key] or 0) + qty
    end
    local function AddSolventNeed(name, qty)
        local key = CleanEsoItemName(name)
        if key == "" or qty <= 0 then return end
        neededSolvents[key] = (neededSolvents[key] or 0) + qty
    end

    -- 1. Saved recipes below Restock Goal
    local savedCount = 0
    for _, entry in ipairs(all) do
        if favs[entry.name] == true then
            savedCount = savedCount + 1
            local owned = self:GetOwnedFinishedCount(entry)
            local deficit = math.max(0, rMax - owned)
            if deficit > 0 then
                local yield = math.max(1, self:GetBatchMultiplier(entry.kind))
                local crafts = math.ceil(deficit / yield)
                local _, _, slotList = self:ResolveBestCombo(entry, false)
                for _, item in ipairs(slotList or {}) do
                    AddReagNeed(item.name, crafts)
                end
                local solv = self:FindFirstSolventSlot(entry.kind, nil, false)
                if not solv then
                    local order = (entry.kind == "poison") and POISON_SOLVENT_TIERS or POTION_SOLVENT_TIERS
                    local profRank = self.state.solventProfRank or 1
                    for _, ti in ipairs(order) do
                        if ti.reqRank <= profRank then
                            AddSolventNeed(ti.name, crafts)
                            break
                        end
                    end
                else
                    AddSolventNeed(solv.name, crafts)
                end
            end
        end
    end

    -- 2. Incomplete active Daily Writs (use remaining / maxCount / curCount & Chemistry yield)
    for _, w in ipairs(self.state.dailyWrits or {}) do
        if not w.isComplete and not w.isMaterial then
            local remItems = tonumber(w.remaining) or math.max(1, (tonumber(w.maxCount) or 1) - (tonumber(w.curCount) or 0))
            local plan = self:SolveQuestWrit(w)
            local kind = (plan and plan.solv and plan.solv.category == "poison_solvent") and "poison" or "potion"
            local yield = math.max(1, self:GetBatchMultiplier(kind))
            local craftsNeeded = math.max(1, math.ceil(remItems / yield))
            local sName = (plan and plan.solventName) or NAME_BY_ID[w.materialId]
            if sName then AddSolventNeed(sName, craftsNeeded) end
            if plan and plan.names then
                for _, n in ipairs(plan.names) do AddReagNeed(n, craftsNeeded) end
            end
        end
    end

    -- 3. Sealed Master Writs (skip already-ready writs; compute exact crafts + CP 150 solvent)
    local readyInfo = self:GetReadySealedWrits()
    local readyMap = readyInfo.readyMap or {}
    for _, mw in ipairs(self.state.writSummary or {}) do
        local slotKey = (mw.bagId ~= nil and mw.slotIndex ~= nil) and (tostring(mw.bagId) .. ":" .. tostring(mw.slotIndex)) or nil
        if not (slotKey and readyMap[slotKey]) then
            local reqQty = self:ParseWritRequiredCount(mw.writDesc)
            local yield = math.max(1, self:GetBatchMultiplier(mw.kind))
            local craftsNeeded = math.max(1, math.ceil(reqQty / yield))
            local solvName = (mw.kind == "poison") and "alkahest" or "lorkhan's tears"
            AddSolventNeed(solvName, craftsNeeded)
            local sol = mw.solution
            if not sol and mw.traits and #mw.traits == 3 then
                sol = self:SolveTraitSet(mw.traits, true)
            end
            if sol and sol.names then
                for _, n in ipairs(sol.names) do AddReagNeed(n, craftsNeeded) end
            end
        end
    end

    local lines, chatParts = {}, {}
    local totalGold, missingCount = 0, 0
    local reagKeys, solvKeys = {}, {}
    for k in pairs(neededReags) do reagKeys[#reagKeys + 1] = k end
    for k in pairs(neededSolvents) do solvKeys[#solvKeys + 1] = k end
    table.sort(reagKeys)
    table.sort(solvKeys)

    for _, k in ipairs(reagKeys) do
        local need = neededReags[k]
        local have = (self.state.bagCounts and self.state.bagCounts[k]) or 0
        if need > have then
            local short = need - have
            local unit = self:GetReagentGoldValue(k)
            local sub = short * unit
            totalGold = totalGold + sub
            missingCount = missingCount + 1
            local pretty = (string.gsub(k, "(%a)([%w']*)", function(a, b) return string.upper(a) .. b end))
            lines[#lines + 1] = string.format("%s: need %d more (have %d/%d)  ~%dg", pretty, short, have, need, math.floor(sub + 0.5))
            chatParts[#chatParts + 1] = string.format("%dx %s", short, pretty)
        end
    end
    for _, k in ipairs(solvKeys) do
        local need = neededSolvents[k]
        local info = self.state.solventSlots and self.state.solventSlots[k]
        local have = info and (info.totalStack or info.stack or 0) or 0
        if need > have then
            local short = need - have
            missingCount = missingCount + 1
            local pretty = (string.gsub(k, "(%a)([%w']*)", function(a, b) return string.upper(a) .. b end))
            lines[#lines + 1] = string.format("[Solvent] %s: need %d more (have %d/%d)", pretty, short, have, need)
            chatParts[#chatParts + 1] = string.format("%dx %s", short, pretty)
        end
    end

    local summary
    if savedCount == 0 and #(self.state.dailyWrits or {}) == 0 and #(self.state.writSummary or {}) == 0 then
        summary = "No saved recipes or active writs yet."
        lines[1] = "Save recipes (click Save) or pick up Alchemy writs, then click Refresh."
    elseif missingCount == 0 then
        summary = string.format("You have everything needed! (Goal: %d each, %d saved)", rMax, savedCount)
        lines[1] = "No missing herbs or solvents for your Saved recipes and active Writs."
    else
        summary = string.format("%d item(s) missing • Est. herbs: ~%dg (Goal: %d)", missingCount, math.floor(totalGold + 0.5), rMax)
        lines[#lines + 1] = "------------------------------"
        lines[#lines + 1] = string.format("TOTAL EST. HERBS: ~%dg (%d missing)", math.floor(totalGold + 0.5), missingCount)
    end
    local missingNames = {}
    for _, part in ipairs(chatParts) do
        local nm = string.match(part, "^%d+x%s+(.+)$")
        if nm and nm ~= "" then missingNames[#missingNames + 1] = nm end
    end
    self.state.lastMissingItems = missingNames
    self.state.copyHerbIndex = 0
    return summary, table.concat(lines, "\n"), chatParts, totalGold, missingCount
end

function KoSAlchemist:RefreshShopDrawer()
    local ui = self.state.ui
    if not ui or not ui.shopDrawer then return end
    local summary, body, _, _, missingCount = self:BuildShoppingList()
    if ui.shopSummary then ui.shopSummary:SetText(summary) end
    if ui.shopListBox then ui.shopListBox:SetText(body) end
    if ui.shopStatus then ui.shopStatus:SetText("Prices from " .. self:DetectPricingSource() .. " • Saved + Active Writs") end
    if ui.shopCopyHerbBtn then
        if (missingCount or 0) > 0 and self.state.lastMissingItems and self.state.lastMissingItems[1] then
            ui.shopCopyHerbBtn:SetText("Copy: " .. self.state.lastMissingItems[1])
        else
            ui.shopCopyHerbBtn:SetText("Copy Herb")
        end
    end
end

function KoSAlchemist:UpdateTraitsBar()
    local ui = self.state.ui
    if not ui or not ui.traitsSummaryLabel then return end
    local unknownList = self.state.unknownTraits or {}
    local unknowns = #unknownList
    local herbsOwned = 0
    for _, info in pairs(self.state.itemSlots or {}) do
        if info.category == "reagent" then herbsOwned = herbsOwned + 1 end
    end
    local readyPairs = 0
    local pairsList = self.state.discoveryPairs or {}
    for _, u in ipairs(unknownList) do
        local matched = false
        for _, p in ipairs(pairsList) do
            if p.r1 == u.reagent or p.r2 == u.reagent then
                for _, sh in ipairs(p.shared or {}) do
                    if sh == u.trait then matched = true break end
                end
            end
            if matched then break end
        end
        if matched then readyPairs = readyPairs + 1 end
    end
    local atStation = IsAtAlchemyStation()
    if ui.learnAllBtn and ui.learnAllBtn.SetEnabled then
        pcall(ui.learnAllBtn.SetEnabled, ui.learnAllBtn, readyPairs > 0)
    end
    if unknowns == 0 then
        ui.traitsSummaryLabel:SetText(string.format("|c5CE07AAll traits known on owned herbs!|r (%d in bags — gather new herbs to discover more)", herbsOwned))
    elseif not atStation then
        ui.traitsSummaryLabel:SetText(string.format("|cE0B229Step 1: Open an Alchemy Table|r • %d unknown (%d ready pair%s) • Click Learn (1x) or Learn All", unknowns, readyPairs, readyPairs == 1 and "" or "s"))
    elseif readyPairs > 0 then
        ui.traitsSummaryLabel:SetText(string.format("|c5CE07AAt Table:|r %d unknown (%d ready pair%s) • Click Learn (1x) or Learn All (click twice)", unknowns, readyPairs, readyPairs == 1 and "" or "s"))
    else
        ui.traitsSummaryLabel:SetText(string.format("|cFFAD42%d unknown trait%s|r • Gather a 2nd herb that shares a trait to unlock", unknowns, unknowns == 1 and "" or "s"))
    end
end

function KoSAlchemist:ApplyWindowLayout()
    local panel = (self.state and self.state.ui and self.state.ui.listPanel) or SafeGetControl("KoSAlchemistWindowListPanel")
    local tabBar = (self.state and self.state.ui and self.state.ui.tabBar) or SafeGetControl("KoSAlchemistWindowTabBar")
    local filterBar = (self.state and self.state.ui and self.state.ui.filterBar) or SafeGetControl("KoSAlchemistWindowFilterBar")
    local traitsBar = (self.state and self.state.ui and self.state.ui.traitsBar) or SafeGetControl("KoSAlchemistWindowTraitsBar")
    local mixerPanel = (self.state and self.state.ui and self.state.ui.mixerPanel) or SafeGetControl("KoSAlchemistWindowMixerPanel")
    local writsBar = (self.state and self.state.ui and self.state.ui.writsBar) or SafeGetControl("KoSAlchemistWindowWritsBar")
    local writTravelBar = (self.state and self.state.ui and self.state.ui.writTravelBar) or SafeGetControl("KoSAlchemistWindowWritTravelBar")
    local writEmptyCard = (self.state and self.state.ui and self.state.ui.writEmptyCard) or SafeGetControl("KoSAlchemistWindowWritEmptyCard")
    local win = (self.state and self.state.ui and self.state.ui.window) or SafeGetControl("KoSAlchemistWindow")
    if not panel or not win then return end
    local vm = (self.state and self.state.viewMode) or "catalog"
    local isMixer = (vm == "mixer")
    local isWrits = (vm == "writs")
    local isTraits = (vm == "learn")
    local isCatalog = (not isMixer and not isWrits and not isTraits)
    if filterBar then filterBar:SetHidden(not isCatalog) end
    if traitsBar then
        traitsBar:SetHidden(not isTraits)
        if isTraits then self:UpdateTraitsBar() end
    end
    if mixerPanel then
        mixerPanel:SetHidden(not isMixer)
        if isMixer then
            self:EnsureMixerChips()
            self:LayoutMixerChips()
            self:SyncMixerUI()
        end
    end
    if writsBar then
        writsBar:SetHidden(not isWrits)
        if isWrits then self:UpdateWritsBar() end
    end
    if writTravelBar then
        writTravelBar:SetHidden(not isWrits)
        if isWrits then self:UpdateWritTravelBar() end
    end
    if writEmptyCard and not isWrits then
        writEmptyCard:SetHidden(true)
    end
    local curScale = (win.GetScale and win:GetScale()) or 1.0
    if curScale <= 0 then curScale = 1.0 end
    local localW = ((win.GetWidth and win:GetWidth()) or 940) / curScale
    local localH = ((win.GetHeight and win:GetHeight()) or 676) / curScale
    if tabBar then
        local ui = self.state.ui
        local barW = math.max(700, localW - 32)
        local tabW = math.floor((barW - 14) / 6)
        local tabDefs = {
            { bg = ui.catalogBg, btn = ui.catalogBtn, ul = ui.catalogUnderline },
            { bg = ui.favsBg, btn = ui.favsBtn, ul = ui.favsUnderline },
            { bg = ui.recentBg, btn = ui.recentBtn, ul = ui.recentUnderline },
            { bg = ui.learnBg, btn = ui.learnBtn, ul = ui.learnUnderline },
            { bg = ui.writsBg, btn = ui.writsBtn, ul = ui.writsUnderline },
            { bg = ui.mixBg, btn = ui.mixBtn, ul = ui.mixUnderline },
        }
        for _, td in ipairs(tabDefs) do
            if td.bg then td.bg:SetDimensions(tabW, 30) end
            if td.btn then td.btn:SetDimensions(math.max(60, tabW - 4), 28) end
            if td.ul then td.ul:SetDimensions(math.max(60, tabW - 12), 2) end
        end
    end
    if panel.SetClampedToScreen then pcall(panel.SetClampedToScreen, panel, true) end
    if panel.SetResizeToFitDescendents then pcall(panel.SetResizeToFitDescendents, panel, false) end
    local topY = isMixer and 340 or 190
    local bottomY = isWrits and 126 or 82
    panel:ClearAnchors()
    panel:SetAnchor(TOPLEFT, win, TOPLEFT, 16, topY)
    panel:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -bottomY)
    local textW = math.max(120, localW - 440)
    for _, suffix in ipairs({ "Title", "Subtitle" }) do
        local lbl = SafeGetControl("KoSAlchemistWindow" .. suffix)
        if lbl then
            lbl:SetWidth(textW)
            lbl:SetMaxLineCount(1)
            if TEXT_WRAP_MODE_ELLIPSIS then lbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
        end
    end
    local panelH = math.max(120, math.floor(localH - (topY + bottomY)))
    local newPageSize = math.max(3, math.min(30, math.floor((panelH - 18) / 38)))
    if self.state then self.state.pageSize = newPageSize end
    if self.EnsureRows then pcall(self.EnsureRows, self) end
    if self.RenderList then pcall(self.RenderList, self) end
end

function KoSAlchemist:UpdateQueueButton()
    local btn = (self.state.ui and self.state.ui.queueAddBtn) or SafeGetControl("KoSAlchemistWindowQueueAddBtn")
    if not btn then return end
    local q = self.state.craftQueue or self.state.queue or {}
    if #q > 0 then
        btn:SetText(string.format("|cE0B229+Queue (%d)|r", #q))
    else
        btn:SetText("+Queue")
    end
end

function KoSAlchemist:QueueSelected()
    local entry = self.state.selectedEntry or self.state.selectedRecipe
    if not entry then
        EmitChat("[KoS Clever Alchemy] Select a recipe row first before clicking +Queue.")
        return
    end
    local q = self.state.craftQueue or self.state.queue
    local count = self.state.batchSize or 1
    q[#q + 1] = { entry = entry, count = count, forceTwoReag = (self.state.selectedRecipe ~= nil and self.state.selectedRecipe.forceTwoReag == true) }
    self.state.craftQueue = q
    self.state.queue = q
    self:UpdateQueueButton()
    EmitChat(string.format("[KoS Clever Alchemy] Queued %dx %s (total queued: %d).", count, entry.name, #q))
    self:UpdateSelectedLabel()
end

local function IsBusyCrafting()
    if type(IsPerformingCraftProcess) == "function" then
        local ok, busy = pcall(IsPerformingCraftProcess)
        if ok and busy then return true end
    end
    return false
end

function KoSAlchemist:StepQueuedCrafting(expectedToken)
    local qr = self.state.queueRun
    if not qr.active or (expectedToken ~= nil and expectedToken ~= self.state.automationToken) then return end
    qr.pendingStep = false
    if not IsAtAlchemyStation() then self:StopAllAutomation("Left Alchemy station."); return end
    if IsBusyCrafting() then self:QueueStep(qr, "StepQueuedCrafting", CRAFT_CHAIN_DELAY_MS); return end
    local q = self.state.craftQueue
    -- Recipes that can't be made say why in chat, and the queue moves on
    while #q > 0 do
        local item = table.remove(q, 1)
        self:UpdateQueueButton()
        if self:CraftRecipe(item.entry, item.count, item.forceTwoReag) then return end
    end
    self:StopAllAutomation("All done.")
    self:UpdateSelectedLabel()
end

function KoSAlchemist:StartQueuedCrafting()
    local q = self.state.craftQueue
    if #q == 0 then return false end
    if not IsAtAlchemyStation() then
        EmitChat(string.format("[KoS Clever Alchemy] %d queued. Open an Alchemy station to craft.", #q))
        return true
    end
    self:StopAllAutomation(nil)
    self.state.queueRun.active = true
    self:StepQueuedCrafting()
    return true
end

function KoSAlchemist:HighlightBatchButtons()
    local ui = self.state.ui
    local active = self.state.batchSize or 1
    local pairsList = {
        { btn = ui.batch1Btn, bg = ui.batch1Bg, val = 1 },
        { btn = ui.batch10Btn, bg = ui.batch10Bg, val = 10 },
        { btn = ui.batch25Btn, bg = ui.batch25Bg, val = 25 },
    }
    for _, p in ipairs(pairsList) do
        local isActive = (p.val == active)
        if p.btn and type(p.btn.SetNormalFontColor) == "function" then
            if isActive then
                pcall(p.btn.SetNormalFontColor, p.btn, 0.90, 0.76, 0.41, 1.0)
                pcall(p.btn.SetMouseOverFontColor, p.btn, 1.0, 0.88, 0.55, 1.0)
                pcall(p.btn.SetPressedFontColor, p.btn, 0.90, 0.76, 0.41, 1.0)
            else
                pcall(p.btn.SetNormalFontColor, p.btn, 0.85, 0.85, 0.85, 1.0)
                pcall(p.btn.SetMouseOverFontColor, p.btn, 1.0, 1.0, 1.0, 1.0)
                pcall(p.btn.SetPressedFontColor, p.btn, 0.85, 0.85, 0.85, 1.0)
            end
        end
        if p.bg then
            if isActive then
                if p.bg.SetEdgeColor then pcall(p.bg.SetEdgeColor, p.bg, 0.90, 0.76, 0.41, 1.0) end
                if p.bg.SetCenterColor then pcall(p.bg.SetCenterColor, p.bg, 0.16, 0.13, 0.08, 0.95) end
            else
                if p.bg.SetEdgeColor then pcall(p.bg.SetEdgeColor, p.bg, 0.39, 0.32, 0.17, 0.70) end
                if p.bg.SetCenterColor then pcall(p.bg.SetCenterColor, p.bg, 0.08, 0.08, 0.10, 0.82) end
            end
        end
    end
end

function KoSAlchemist:HighlightViewTabs()
    local ui = self.state.ui
    local vm = self.state.viewMode or "catalog"
    local activeTab = "all"
    if vm == "learn" then
        activeTab = "learn"
    elseif vm == "writs" then
        activeTab = "writs"
    elseif vm == "mixer" then
        activeTab = "mix"
    elseif self.state.recentOnly then
        activeTab = "recent"
    elseif self.state.favoritesOnly then
        activeTab = "favs"
    end
    local unknownCount = #(self.state.unknownTraits or {})
    local writCount = #(self.state.dailyWrits or {}) + #(self.state.writSummary or {})
    if ui.learnBtn then ui.learnBtn:SetText(unknownCount > 0 and string.format("Traits (%d)", unknownCount) or "Traits") end
    if ui.writsBtn then ui.writsBtn:SetText(writCount > 0 and string.format("Writs (%d)", writCount) or "Writs") end
    local tabs = {
        { key = "all", btn = ui.catalogBtn, bg = ui.catalogBg, ul = ui.catalogUnderline, active = (activeTab == "all") },
        { key = "favs", btn = ui.favsBtn, bg = ui.favsBg, ul = ui.favsUnderline, active = (activeTab == "favs") },
        { key = "recent", btn = ui.recentBtn, bg = ui.recentBg, ul = ui.recentUnderline, active = (activeTab == "recent") },
        { key = "learn", btn = ui.learnBtn, bg = ui.learnBg, ul = ui.learnUnderline, active = (activeTab == "learn") },
        { key = "writs", btn = ui.writsBtn, bg = ui.writsBg, ul = ui.writsUnderline, active = (activeTab == "writs") },
        { key = "mix", btn = ui.mixBtn, bg = ui.mixBg, ul = ui.mixUnderline, active = (activeTab == "mix") },
    }
    for _, t in ipairs(tabs) do
        if t.btn and type(t.btn.SetNormalFontColor) == "function" then
            if t.active then
                pcall(t.btn.SetNormalFontColor, t.btn, 0.88, 0.70, 0.16, 1.0)
                pcall(t.btn.SetMouseOverFontColor, t.btn, 1.0, 0.86, 0.42, 1.0)
                pcall(t.btn.SetPressedFontColor, t.btn, 0.88, 0.70, 0.16, 1.0)
            else
                pcall(t.btn.SetNormalFontColor, t.btn, 0.64, 0.61, 0.54, 1.0)
                pcall(t.btn.SetMouseOverFontColor, t.btn, 0.92, 0.88, 0.78, 1.0)
                pcall(t.btn.SetPressedFontColor, t.btn, 0.88, 0.70, 0.16, 1.0)
            end
        end
        if t.bg then
            if t.active then
                if t.bg.SetEdgeColor then pcall(t.bg.SetEdgeColor, t.bg, 0, 0, 0, 0) end
                if t.bg.SetCenterColor then pcall(t.bg.SetCenterColor, t.bg, 0.11, 0.09, 0.06, 0.90) end
            else
                if t.bg.SetEdgeColor then pcall(t.bg.SetEdgeColor, t.bg, 0, 0, 0, 0) end
                if t.bg.SetCenterColor then pcall(t.bg.SetCenterColor, t.bg, 0, 0, 0, 0) end
            end
        end
        if t.ul then t.ul:SetHidden(not t.active) end
    end
    if ui.allU51Btn and type(ui.allU51Btn.SetNormalFontColor) == "function" then
        local allOn = (self.state.showAllU51 == true)
        if allOn then
            pcall(ui.allU51Btn.SetNormalFontColor, ui.allU51Btn, 0.88, 0.70, 0.16, 1.0)
            if ui.allU51Bg and ui.allU51Bg.SetEdgeColor then pcall(ui.allU51Bg.SetEdgeColor, ui.allU51Bg, 0.88, 0.70, 0.16, 1.0) end
            if ui.allU51Bg and ui.allU51Bg.SetCenterColor then pcall(ui.allU51Bg.SetCenterColor, ui.allU51Bg, 0.14, 0.11, 0.06, 0.95) end
        else
            pcall(ui.allU51Btn.SetNormalFontColor, ui.allU51Btn, 0.80, 0.78, 0.72, 1.0)
            if ui.allU51Bg and ui.allU51Bg.SetEdgeColor then pcall(ui.allU51Bg.SetEdgeColor, ui.allU51Bg, 0.35, 0.29, 0.16, 0.45) end
            if ui.allU51Bg and ui.allU51Bg.SetCenterColor then pcall(ui.allU51Bg.SetCenterColor, ui.allU51Bg, 0.06, 0.06, 0.08, 0.55) end
        end
    end
    if ui.craftableBtn and type(ui.craftableBtn.SetNormalFontColor) == "function" then
        local readyOn = (self.state.craftableOnly == true)
        if readyOn then
            pcall(ui.craftableBtn.SetNormalFontColor, ui.craftableBtn, 0.88, 0.70, 0.16, 1.0)
            if ui.craftableBg and ui.craftableBg.SetEdgeColor then pcall(ui.craftableBg.SetEdgeColor, ui.craftableBg, 0.88, 0.70, 0.16, 1.0) end
            if ui.craftableBg and ui.craftableBg.SetCenterColor then pcall(ui.craftableBg.SetCenterColor, ui.craftableBg, 0.14, 0.11, 0.06, 0.95) end
        else
            pcall(ui.craftableBtn.SetNormalFontColor, ui.craftableBtn, 0.80, 0.78, 0.72, 1.0)
            if ui.craftableBg and ui.craftableBg.SetEdgeColor then pcall(ui.craftableBg.SetEdgeColor, ui.craftableBg, 0.35, 0.29, 0.16, 0.45) end
            if ui.craftableBg and ui.craftableBg.SetCenterColor then pcall(ui.craftableBg.SetCenterColor, ui.craftableBg, 0.06, 0.06, 0.08, 0.55) end
        end
    end
end

function KoSAlchemist:UpdateSelectedLabel()
    local lbl = self.state.ui.selectedLabel; if not lbl then return end
    local qCount = #self.state.queue
    local qSuffix = (qCount > 0) and string.format(" • Queue: %d", qCount) or ""
    local entry = self.state.selectedRecipe
    if not entry then
        lbl:SetText("No recipe picked yet — click any recipe above, then click Craft." .. qSuffix)
        return
    end
    local _, _, slotList, isFallback, goldCost, needsLab = self:ResolveBestCombo(entry, entry.forceTwoReag)
    local missing, counts = {}, {}
    for _, item in ipairs(slotList) do
        if not item.slot or item.amt <= 0 then
            missing[#missing + 1] = item.name
        else
            counts[#counts + 1] = string.format("%s (%d)", item.name, item.amt)
        end
    end
    local solv = self:FindFirstSolventSlot(entry.kind, nil, false)
    local solvAmt = solv and (solv.totalStack or solv.stack or 0) or 0
    local solvTxt = solv and string.format("%s (%d)", solv.name, solvAmt) or "|cE06666Missing Solvent|r"
    local altTag = isFallback and " |c77D8FF[Alt Combo]|r" or ""
    local twoTag = entry.forceTwoReag and " [2-Reag]" or ""
    local outMult = self:GetBatchMultiplier(entry.kind)
    local ownedCount = self:GetOwnedFinishedCount(entry)
    if needsLab then
        lbl:SetText(string.format("|cFFAD42Needs Laboratory Use:|r %s%s\nThis passive (Alchemy rank 15) unlocks the third reagent slot.", entry.name, qSuffix))
    elseif #missing == 0 and solv then
        lbl:SetText(string.format("|c5CE07AReady:|r %s (makes %d • In Bag: %d)%s%s%s\n%s • %s (~%dg)", entry.name, self.state.batchSize * outMult, ownedCount, altTag, twoTag, qSuffix, solvTxt, table.concat(counts, " + "), math.floor((goldCost or 0) + 0.5)))
    elseif #missing == 0 then
        lbl:SetText(string.format("|cFFAD42Need Solvent:|r %s (In Bag: %d)%s%s%s\nBuy or gather a higher/matching %s solvent.", entry.name, ownedCount, altTag, twoTag, qSuffix, (entry.kind == "poison") and "poison" or "potion"))
    else
        lbl:SetText(string.format("|cE06666Missing Ingredients:|r %s (In Bag: %d)%s%s%s\nNeed: %s", entry.name, ownedCount, altTag, twoTag, qSuffix, table.concat(missing, ", ")))
    end
end

-- Clamps the page to the list being shown and returns the index before its first row
function KoSAlchemist:PageOffset(total)
    local st = self.state
    local pages = math.max(1, math.ceil(total / st.pageSize))
    st.page = math.max(1, math.min(st.page, pages))
    if st.ui.pageLabel then st.ui.pageLabel:SetText(string.format("%d/%d", st.page, pages)) end
    return (st.page - 1) * st.pageSize
end

function KoSAlchemist:RenderList()
    self:EnsureRows()
    self:HighlightViewTabs()
    if self.state.viewMode ~= "writs" and self.state.ui and self.state.ui.writEmptyCard then
        self.state.ui.writEmptyCard:SetHidden(true)
    end
    local selectedName = self.state.selectedRecipe and self.state.selectedRecipe.name or nil

    if self.state.viewMode == "mixer" then
        local results = (self.state.mixer and self.state.mixer.results) or {}
        local offset = self:PageOffset(#results)
        for i = 1, #self.state.rows do
            local r = self.state.rows[i]
            local res = (i <= self.state.pageSize) and results[offset + i] or nil
            if i == 1 and #results == 0 then
                r.entry = nil
                r.frame:SetHidden(false)
                r.frame:SetEdgeColor(0.35, 0.30, 0.18, 0.85)
                r.frame:SetCenterColor(0.11, 0.11, 0.14, 0.94)
                if r.icon then r.icon:SetHidden(true) end
                local picked = self.state.mixer and #self.state.mixer.traits or 0
                if picked == 0 then
                    r.nameLabel:SetText("|cE0B229Pick 1 to 3 traits above|r to solve matching 2- or 3-herb combos.")
                else
                    r.nameLabel:SetText("|cE06666No combo gives all selected traits together.|r Try removing one.")
                end
                r.bagLabel:SetText("|c9E957E0 Matches|r")
                r.saveBtn:SetText("Clear")
                SetTooltipText(r.saveBtn, "Clear Traits", "Reset selected traits in the Trait Mixer.")
                r.saveBtn:SetHandler("OnClicked", function()
                    if self.state.mixer then self.state.mixer.traits = {}; self.state.mixer.results = {} end
                    self:SyncMixerUI()
                    self:RefreshStatus()
                    self:RenderList()
                end)
                r.loadBtn:SetText("Catalog")
                SetTooltipText(r.loadBtn, "Back to All", "Return to the recipe catalog.")
                r.loadBtn:SetHandler("OnClicked", function()
                    self.state.viewMode = "catalog"
                    self:ApplyWindowLayout()
                    self:RefreshStatus()
                end)
            elseif res then
                r.entry = res
                r.forceTwoReag = false
                r.frame:SetHidden(false)
                if res.canCraft then
                    r.frame:SetEdgeColor(0.24, 0.45, 0.28, 0.85)
                    r.frame:SetCenterColor(0.09, 0.12, 0.11, 0.94)
                else
                    r.frame:SetEdgeColor(0.28, 0.24, 0.16, 0.55)
                    r.frame:SetCenterColor(0.10, 0.10, 0.12, 0.85)
                end
                local rowIcon = self:GetRecipeIcon(res)
                r.icon:SetTexture(rowIcon or TEX_POTION)
                r.icon:SetHidden(false)
                local color = res.canCraft and "|cF5F1E6" or "|cA8A294"
                local learnTag = res.learnsTrait and " |cC586FF[+Trait]|r" or ""
                r.nameLabel:SetText(color .. res.reagents .. "|r" .. learnTag)
                local statusTxt
                if res.canCraft then
                    statusTxt = string.format("|c5CE07AReady (%d)|r • ~%dg", res.minReag or 0, math.floor((res.goldCost or 0) + 0.5))
                elseif res.missingNames and #res.missingNames > 0 then
                    statusTxt = string.format("|cE06666Miss: %s|r • ~%dg", res.missingNames[1], math.floor((res.goldCost or 0) + 0.5))
                else
                    statusTxt = string.format("|cFFAD42Need Solvent|r • ~%dg", math.floor((res.goldCost or 0) + 0.5))
                end
                r.bagLabel:SetText(statusTxt)
                r.saveBtn:SetText("Save")
                SetTooltipText(r.saveBtn, "Save Custom Recipe", "Save this mixed combo to your Saved tab so you can find and Restock it anytime.")
                r.saveBtn:SetHandler("OnClicked", function()
                    self:SaveMixerRecipe(res)
                end)
                r.loadBtn:SetText("Load")
                SetTooltipText(r.loadBtn, "Load Combo", "Put these herbs and solvent into the Alchemy station.")
                r.loadBtn:SetHandler("OnClicked", function()
                    self:SelectAndLoadRecipe(res, false)
                end)
            else
                r.entry = nil
                if r.icon then r.icon:SetHidden(true) end
                r.frame:SetHidden(true)
            end
        end
        return
    end

    if self.state.viewMode == "learn" then
        local unknowns = self.state.unknownTraits or {}
        local pairsList = self.state.discoveryPairs or {}
        local atStation = IsAtAlchemyStation()
        local offset = self:PageOffset(#unknowns)
        for i = 1, #self.state.rows do
            local r = self.state.rows[i]
            local u = (i <= self.state.pageSize) and unknowns[offset + i] or nil
            if i == 1 and #unknowns == 0 then
                r.entry = nil
                r.frame:SetHidden(false)
                r.frame:SetEdgeColor(0.32, 0.27, 0.16, 0.75)
                r.frame:SetCenterColor(0.11, 0.11, 0.14, 0.92)
                if r.icon then r.icon:SetHidden(true) end
                r.nameLabel:SetText("All traits known on the herbs in your bags & Craft Bag.")
                r.bagLabel:SetText("|c5CE07A0 Unknown|r")
                r.saveBtn:SetText("Refresh")
                SetTooltipText(r.saveBtn, "Refresh Traits", "Re-scan your bags to check for unknown reagent traits.")
                r.saveBtn:SetHandler("OnClicked", function()
                    self:ScanInventory()
                    self:RefreshStatus()
                    self:RenderList()
                end)
                r.loadBtn:SetText("Back")
                SetTooltipText(r.loadBtn, "Back to Recipes", "Return to the main recipe list.")
                r.loadBtn:SetHandler("OnClicked", function() self.state.viewMode = "catalog"; self:RenderList() end)
            elseif u then
                local target = nil
                for _, p in ipairs(pairsList) do
                    if p.r1 == u.reagent or p.r2 == u.reagent then
                        for _, sh in ipairs(p.shared or {}) do
                            if sh == u.trait then target = p break end
                        end
                    end
                    if target then break end
                end
                r.entry = nil
                r.frame:SetHidden(false)
                r.frame:SetEdgeColor(target and atStation and 0.24 or 0.32, target and atStation and 0.56 or 0.27, target and atStation and 0.34 or 0.16, 0.80)
                r.frame:SetCenterColor(0.11, 0.11, 0.14, 0.92)
                local rIcon = (u.reagent and self.state.itemSlots[u.reagent] and self.state.itemSlots[u.reagent].icon)
                    or self.state.defaultPotionIcon or self.state.defaultPotionSolventIcon or TEX_POTION
                r.icon:SetTexture(rIcon)
                if r.icon.SetTextureCoords then pcall(r.icon.SetTextureCoords, r.icon, 0, 1, 0, 1) end
                if r.icon.SetColor then pcall(r.icon.SetColor, r.icon, 1, 1, 1, 1) end
                if r.icon.SetAlpha then pcall(r.icon.SetAlpha, r.icon, 1.0) end
                r.icon:SetHidden(false)
                r.nameLabel:SetText(string.format("%s — %s", u.name, u.hint))
                if target and atStation then
                    r.bagLabel:SetText("|c5CE07AReady Pair|r")
                    r.loadBtn:SetText("Learn (1x)")
                    SetTooltipText(r.loadBtn, "Learn Trait Now", "Crafts 1x " .. tostring(target.combo) .. " at this Alchemy Table to unlock " .. tostring(u.trait) .. ".")
                elseif target then
                    r.bagLabel:SetText("|cE0B229At Table|r")
                    r.loadBtn:SetText("Learn (1x)")
                    SetTooltipText(r.loadBtn, "Open Alchemy Table", "Pair ready: " .. tostring(target.combo) .. ". Stand at an Alchemy Table and click to craft 1x and learn " .. tostring(u.trait) .. ".")
                else
                    r.bagLabel:SetText("|cFFAD42Need 2nd Herb|r")
                    r.loadBtn:SetText("Need Herb")
                    SetTooltipText(r.loadBtn, "Missing Partner Herb", "You need a second herb sharing " .. tostring(u.trait) .. ". " .. tostring(u.hint))
                end
                r.saveBtn:SetText("Info")
                SetTooltipText(r.saveBtn, "Print Hint", "Posts this trait's pairing hint into your chat window.")
                r.saveBtn:SetHandler("OnClicked", function() EmitChat("[KoS Clever Alchemy] " .. u.name .. ": " .. u.hint) end)
                r.loadBtn:SetHandler("OnClicked", function() self:DiscoverSingleTrait(u) end)
            else
                r.entry = nil
                if r.icon then r.icon:SetHidden(true) end
                r.frame:SetHidden(true)
            end
        end
        return
    end

    if self.state.viewMode == "writs" then
        local readyInfo = self:GetReadySealedWrits()
        local readyMap = readyInfo.readyMap or {}
        self:UpdateWritsBar(readyInfo)
        self:UpdateWritTurnInOverlay(readyInfo)
        local combined = {}
        local capOnly = (self.savedVars and self.savedVars.writsCapOnly == true)
        for _, dw in ipairs(self.state.dailyWrits or {}) do combined[#combined + 1] = dw end
        for _, mw in ipairs(self.state.writSummary or {}) do
            if not capOnly or not mw.overGpvCap then
                combined[#combined + 1] = mw
            end
        end
        local offset = self:PageOffset(#combined)
        local emptyCard = self.state.ui and self.state.ui.writEmptyCard
        self:UpdateWritTravelBar()
        if #combined == 0 and emptyCard then
            self:UpdateWritEmptyCard()
            emptyCard:SetHidden(false)
            for i = 1, #self.state.rows do
                local r = self.state.rows[i]
                r.entry = nil
                if r.icon then r.icon:SetHidden(true) end
                r.frame:SetHidden(true)
            end
            return
        elseif emptyCard then
            emptyCard:SetHidden(true)
        end
        for i = 1, #self.state.rows do
            local r = self.state.rows[i]
            local w = (i <= self.state.pageSize) and combined[offset + i] or nil
            if i == 1 and #combined == 0 then
                r.entry = nil
                r.frame:SetHidden(false)
                r.frame:SetEdgeColor(0.32, 0.27, 0.16, 0.75)
                r.frame:SetCenterColor(0.11, 0.11, 0.14, 0.92)
                if r.icon then r.icon:SetHidden(true) end
                r.nameLabel:SetText("|cE0B229No active Daily or Master Alchemy Writs found.|r")
                r.bagLabel:SetText("|c9E957E0 Writs|r")
                r.saveBtn:SetText("Refresh")
                SetTooltipText(r.saveBtn, "Refresh Writs", "Re-scan your quest journal and bags for Alchemy Writs.")
                r.saveBtn:SetHandler("OnClicked", function()
                    self:ScanActiveDailyWrits()
                    self:ScanMasterWrits()
                    self:RefreshStatus()
                    self:RenderList()
                end)
                r.loadBtn:SetText("Back")
                SetTooltipText(r.loadBtn, "Back to Recipes", "Return to the main recipe list.")
                r.loadBtn:SetHandler("OnClicked", function() self.state.viewMode = "catalog"; self:RenderList() end)
            elseif w then
                local isPreCrafted = (w.writType == "master" and w.bagId ~= nil and w.slotIndex ~= nil and readyMap[tostring(w.bagId) .. ":" .. tostring(w.slotIndex)] == true)
                r.entry = nil
                r.frame:SetHidden(false)
                if w.isComplete or isPreCrafted then
                    r.frame:SetEdgeColor(0.30, 0.65, 0.36, 0.95)
                    r.frame:SetCenterColor(0.08, 0.14, 0.10, 0.95)
                else
                    r.frame:SetEdgeColor(0.32, 0.27, 0.16, 0.75)
                    r.frame:SetCenterColor(0.11, 0.11, 0.14, 0.92)
                end
                local writIcon = w.recipe and self:GetRecipeIcon(w.recipe) or (self.state.defaultPotionIcon or self.state.defaultPotionSolventIcon or TEX_POTION)
                r.icon:SetTexture(writIcon)
                if r.icon.SetTextureCoords then pcall(r.icon.SetTextureCoords, r.icon, 0, 1, 0, 1) end
                if r.icon.SetColor then pcall(r.icon.SetColor, r.icon, 1, 1, 1, 1) end
                if r.icon.SetAlpha then pcall(r.icon.SetAlpha, r.icon, 1.0) end
                r.icon:SetHidden(false)
                local missingTip = nil
                if w.isComplete then
                    r.nameLabel:SetText("|c5CE07A" .. tostring(w.name) .. "|r")
                    r.bagLabel:SetText("|c5CE07AReady to Turn In|r")
                elseif w.isMaterial then
                    r.nameLabel:SetText(string.format("%s (%d/%d)", w.name, w.curCount, w.maxCount))
                    r.bagLabel:SetText(w.owned >= w.remaining and string.format("|c5CE07AYou have %d|r", w.owned) or string.format("|cE06666You have %d|r", w.owned))
                elseif w.writType == "master" then
                    local gpvTag = (type(w.goldPerVoucher) == "number" and w.goldPerVoucher > 0) and string.format(" ~%dg/v", math.floor(w.goldPerVoucher + 0.5)) or ""
                    local capTag = w.overGpvCap and " |cE06666[>Cap]|r" or ""
                    local vTag = (type(w.vouchers) == "number" and w.vouchers > 0) and string.format(" |cE0B229(%dv%s)|r%s", w.vouchers, gpvTag, capTag) or ""
                    r.nameLabel:SetText((isPreCrafted and "|c5CE07A" or "") .. w.name .. (isPreCrafted and "|r" or "") .. vTag)
                    local sol = w.solution
                    if isPreCrafted then
                        r.bagLabel:SetText("|c5CE07AReady to Turn In|r")
                        missingTip = "Already crafted in your backpack. Click Turn In or use the floating Turn-In button at Rolis Hlaalu / Faustina Curio."
                    elseif not self.state.thirdSlot then
                        r.bagLabel:SetText("|cFFAD42Needs Laboratory Use|r")
                    elseif sol and #sol.missing == 0 then
                        r.bagLabel:SetText("|c5CE07AYou have the herbs|r")
                        missingTip = table.concat(sol.names, " + ") .. ". Opens the writ, then crafts it if you're at a station."
                    elseif sol then
                        r.bagLabel:SetText("|cE06666Missing: " .. sol.missing[1] .. (#sol.missing > 1 and string.format(" +%d", #sol.missing - 1) or "") .. "|r")
                        missingTip = "Needs " .. table.concat(sol.names, " + ") .. "."
                    else
                        r.bagLabel:SetText("|cE0B229Sealed Master|r")
                    end
                else
                    r.nameLabel:SetText(string.format("%s (%d/%d)", w.name, w.curCount, w.maxCount))
                    local plan, reason = self:SolveQuestWrit(w)
                    if plan then
                        r.bagLabel:SetText("|c5CE07AReady to Craft|r")
                        missingTip = "Uses " .. table.concat(plan.names, " + ") .. " with " .. plan.solventName .. "."
                    else
                        r.bagLabel:SetText("|cE06666" .. tostring(reason) .. "|r")
                        missingTip = tostring(reason) .. ". Learn Traits can help if you own the herbs."
                    end
                end
                r.saveBtn:SetText("Check")
                SetTooltipText(r.saveBtn, "Writ Details", "Prints the full writ requirement to your chat window.")
                r.saveBtn:SetHandler("OnClicked", function()
                    EmitChat("[KoS Clever Alchemy] Writ: " .. tostring(w.name))
                    if w.writDesc and w.writDesc ~= "" then
                        EmitChat("[KoS Writ Detail] " .. w.writDesc)
                    end
                end)
                if w.isComplete then
                    r.loadBtn:SetText("Done")
                    SetTooltipText(r.loadBtn, "Ready to Turn In", "This writ is already crafted — deliver it to the writ drop-off crate!")
                    r.loadBtn:SetHandler("OnClicked", function()
                        EmitChat("[KoS Clever Alchemy] Ready to turn in: " .. tostring(w.questName or w.name))
                    end)
                elseif isPreCrafted then
                    r.loadBtn:SetText("Turn In")
                    SetTooltipText(r.loadBtn, "Open & Turn In Writ", missingTip)
                    r.loadBtn:SetHandler("OnClicked", function()
                        self:TurnInWrit(w)
                    end)
                elseif w.writType == "master" then
                    r.loadBtn:SetText("Open & Craft")
                    SetTooltipText(r.loadBtn, "Open & Craft Writ", missingTip or "Opens this sealed Master Writ, then crafts it if you have the herbs.")
                    r.loadBtn:SetHandler("OnClicked", function()
                        self:OpenAndCraftMasterWrit(w)
                    end)
                elseif not w.isMaterial then
                    r.loadBtn:SetText("Craft")
                    SetTooltipText(r.loadBtn, "Craft Writ", missingTip or "Makes exactly what this writ still needs.")
                    r.loadBtn:SetHandler("OnClicked", function() self:CraftWrit(w) end)
                else
                    r.loadBtn:SetText("Back")
                    SetTooltipText(r.loadBtn, "Back to Recipes", "Return to the main recipe list.")
                    r.loadBtn:SetHandler("OnClicked", function() self.state.viewMode = "catalog"; self:RenderList() end)
                end
            else
                r.entry = nil
                if r.icon then r.icon:SetHidden(true) end
                r.frame:SetHidden(true)
            end
        end
        return
    end

    local q = self.state.ui.searchBox and self.state.ui.searchBox:GetText() or ""
    local entries = self:GetCatalogEntries(q)
    local startIdx = self:PageOffset(#entries)
    for i = 1, #self.state.rows do
        local r = self.state.rows[i]
        if #entries == 0 then
            if i == 1 then
                r.entry = nil
                r.frame:SetHidden(false)
                r.frame:SetEdgeColor(0.35, 0.30, 0.18, 0.85)
                r.frame:SetCenterColor(0.11, 0.11, 0.14, 0.94)
                if r.icon then r.icon:SetHidden(true) end
                if self.state.recentOnly then
                    r.nameLabel:SetText("|cE0B229No recently crafted recipes yet.|r Craft any potion or poison to track it here.")
                elseif self.state.favoritesOnly then
                    r.nameLabel:SetText("|cE0B229No saved recipes yet.|r Click 'Save' on any recipe to bookmark it.")
                elseif self.state.craftableOnly then
                    r.nameLabel:SetText("|cE0B229Nothing ready to craft with current bags.|r Turn off Ready to see all.")
                else
                    r.nameLabel:SetText("|cE0B229No recipes match your search or filters.|r")
                end
                r.bagLabel:SetText("|c9E957E0 Shown|r")
                r.saveBtn:SetText("Refresh")
                SetTooltipText(r.saveBtn, "Refresh Bags", "Re-scan your bags and craft bag to update ingredient counts.")
                r.saveBtn:SetHandler("OnClicked", function()
                    self:ScanInventory()
                    self:RefreshStatus()
                    self:RenderList()
                end)
                r.loadBtn:SetText("Show All")
                SetTooltipText(r.loadBtn, "Clear Filters", "Reset search and filters to show every recipe.")
                r.loadBtn:SetHandler("OnClicked", function()
                    self.state.favoritesOnly = false
                    self.state.recentOnly = false
                    self.state.craftableOnly = false
                    self.state.kindFilter = "all"
                    self.state.presetIndex = 1
                    if self.state.ui.searchBox then self.state.ui.searchBox:SetText("") end
                    if self.state.ui.craftableBtn then self.state.ui.craftableBtn:SetText("Ready Only") end
                    if self.state.ui.kindBtn then self.state.ui.kindBtn:SetText("All Types") end
                    if self.state.ui.presetBtn then self.state.ui.presetBtn:SetText("Role: All") end
                    self.state.page = 1
                    self:RefreshStatus()
                    self:RenderList()
                end)
            else
                r.entry = nil
                if r.icon then r.icon:SetHidden(true) end
                r.frame:SetHidden(true)
            end
        else
            local entry = (i <= self.state.pageSize) and entries[startIdx + i] or nil
            if entry then
                r.entry = entry
                r.forceTwoReag = false
                r.frame:SetHidden(false)
                local isSelected = (selectedName ~= nil and entry.name == selectedName)
                if isSelected then
                    r.frame:SetEdgeColor(0.88, 0.70, 0.16, 1.0)
                    r.frame:SetCenterColor(0.13, 0.11, 0.08, 0.96)
                elseif entry.canCraft then
                    r.frame:SetEdgeColor(0.22, 0.19, 0.12, 0.65)
                    r.frame:SetCenterColor(0.06, 0.06, 0.08, 0.92)
                else
                    r.frame:SetEdgeColor(0.14, 0.12, 0.09, 0.45)
                    r.frame:SetCenterColor(0.05, 0.05, 0.07, 0.85)
                end
                local rowIcon = self:GetRecipeIcon(entry)
                if not rowIcon or rowIcon == "" then
                    rowIcon = (entry.kind == "poison")
                        and (self.state.defaultPoisonIcon or self.state.defaultPoisonSolventIcon or "/esoui/art/icons/crafting_poison_base_agra_001.dds")
                        or (self.state.defaultPotionIcon or self.state.defaultPotionSolventIcon or "/esoui/art/icons/consumable_potion_restore_health_001.dds")
                end
                r.icon:SetTexture(rowIcon)
                if r.icon.SetTextureCoords then pcall(r.icon.SetTextureCoords, r.icon, 0, 1, 0, 1) end
                if r.icon.SetColor then pcall(r.icon.SetColor, r.icon, 1, 1, 1, 1) end
                if r.icon.SetAlpha then pcall(r.icon.SetAlpha, r.icon, entry.canCraft and 1.0 or 0.75) end
                r.icon:SetHidden(false)
                local altTag = entry.isFallback and " |c77D8FF[Alt]|r" or ""
                local nameColor = entry.canCraft and "|cF5F1E6" or "|cA8A294"
                local favStar = entry.isFav and "|cE0B229 *|r" or ""
                local tagBadge = (entry.tag and entry.tag ~= "") and (" |cC586FF[" .. entry.tag .. "]|r") or ""
                r.nameLabel:SetText(nameColor .. entry.name .. "|r" .. favStar .. tagBadge .. altTag)
                local statusTxt
                local loadTip = "Put these ingredients into the alchemy station, then click Craft below."
                if entry.canCraft then
                    statusTxt = string.format("|c5CE07AReady (%d)|r • |cE6DEC8Bag: %d|r", entry.minReag or 0, entry.ownedCount or 0)
                elseif entry.needsLab then
                    statusTxt = string.format("|cFFAD42Needs Laboratory Use|r • |c9E957EBag: %d|r", entry.ownedCount or 0)
                    loadTip = "The Laboratory Use passive (Alchemy rank 15) unlocks the third reagent slot."
                elseif entry.missingNames and #entry.missingNames > 0 then
                    local extra = (#entry.missingNames > 1) and string.format(" +%d", #entry.missingNames - 1) or ""
                    statusTxt = string.format("|cE06666Missing: %s%s|r • |c9E957EBag: %d|r", entry.missingNames[1], extra, entry.ownedCount or 0)
                    loadTip = "Missing: " .. table.concat(entry.missingNames, ", ") .. ". Click to view full details below."
                else
                    local sType = (entry.kind == "poison") and "Poison Solvent" or "Potion Solvent"
                    statusTxt = string.format("|cFFAD42Need %s|r • |c9E957EBag: %d|r", sType, entry.ownedCount or 0)
                    loadTip = "Need a usable " .. string.lower(sType) .. " matching your Solvent Proficiency rank."
                end
                r.bagLabel:SetText(statusTxt)
                r.saveBtn:SetText(entry.isFav and "|cE0B229Saved|r" or "Save")
                SetTooltipText(r.saveBtn, entry.isFav and "Remove Saved" or "Save Recipe", entry.isFav and "Remove this recipe from your Saved tab." or "Bookmark this recipe under the Saved tab for quick access and Restock.")
                r.saveBtn:SetHandler("OnClicked", function()
                    if self.savedVars then
                        self.savedVars.favorites[entry.name] = (not self.savedVars.favorites[entry.name]) or nil
                        self:Invalidate()
                        self:RefreshStatus()
                        self:RenderList()
                    end
                end)
                r.loadBtn:SetText("Load")
                SetTooltipText(r.loadBtn, "Load Recipe", loadTip)
                r.loadBtn:SetHandler("OnClicked", function()
                    self:SelectAndLoadRecipe(entry, false)
                end)
            else
                r.entry = nil
                if r.icon then r.icon:SetHidden(true) end
                r.frame:SetHidden(true)
            end
        end
    end
end

function KoSAlchemist:CraftRecipe(recipe, iterations, forceTwoReagent)
    local target = recipe or self.state.selectedRecipe
    if not target then EmitChat("[KoS Clever Alchemy] Pick a recipe first."); return false end
    self:ScanInventory()
    local solv = self:FindFirstSolventSlot(target.kind, nil, false)
    if not solv then EmitChat("[KoS Clever Alchemy] No " .. target.kind .. " solvent you can use yet. Check your Solvent Proficiency rank."); return false end
    local _, crafts, slotList, _, _, needsLab = self:ResolveBestCombo(target, forceTwoReagent or target.forceTwoReag)
    self:UpdateSelectedLabel()
    if needsLab then EmitChat("[KoS Clever Alchemy] " .. target.name .. " uses 3 reagents, which needs the Laboratory Use passive."); return false end
    if crafts < 1 then
        local missing = {}
        for _, item in ipairs(slotList) do if item.amt <= 0 then missing[#missing + 1] = item.name end end
        EmitChat("[KoS Clever Alchemy] " .. target.name .. " is missing: " .. table.concat(missing, ", ") .. ".")
        return false
    end
    if not IsAtAlchemyStation() then EmitChat("[KoS Clever Alchemy] " .. target.name .. " is ready. Open an Alchemy station to craft it."); return false end
    local slots = {}
    for i, item in ipairs(slotList) do slots[i] = item.slot end
    local ok, info = self:CraftSlots(solv, slots, iterations or self.state.batchSize or 1)
    if ok then
        self:RecordRecentRecipe(target.name)
    else
        EmitChat("[KoS Clever Alchemy] " .. target.name .. ": " .. tostring(info))
    end
    return ok
end

function KoSAlchemist:QueueStep(run, stepName, delayMs)
    if run.pendingStep then return end
    run.pendingStep = true
    local token = self.state.automationToken
    zo_callLater(function() self[stepName](self, token) end, delayMs)
end

function KoSAlchemist:StopAllAutomation(reason, preserveSpPause)
    local st, ui = self.state, self.state.ui
    -- A new token makes every callback that is still waiting do nothing
    st.automationToken = (st.automationToken or 0) + 1
    st.confirmToken = (st.confirmToken or 0) + 1
    st.confirm = nil
    local keepPause = (preserveSpPause == true) and (st.autoLevel and st.autoLevel.pausedForSP == true)
    if ui.learnAllBtn then ui.learnAllBtn:SetText("Learn All Traits") end
    if ui.levelBtn and not keepPause then ui.levelBtn:SetText("Level 1-50") end
    if ui.restockBtn then ui.restockBtn:SetText("Restock") end
    if ui.writsPreCraftBtn then ui.writsPreCraftBtn:SetText("Pre-Craft All Writs") end
    local function Stop(run, label, btn, btnText)
        local wasActive = run.active or run.pausedForSP
        run.active, run.pendingStep = false, false
        if not wasActive then return end
        if btn then btn:SetText(btnText) end
        if reason then EmitChat(string.format("[KoS Clever Alchemy] %s: %s", label, reason)) end
    end
    if not keepPause then
        Stop(st.autoLevel, "Level 1-50", ui.levelBtn, "Level 1-50")
        st.autoLevel.pausedForSP = false
        st.autoLevel.autoResumeOnStation = false
    else
        st.autoLevel.active, st.autoLevel.pendingStep = false, false
    end
    Stop(st.autoLearn, "Learn All Traits", ui.learnAllBtn, "Learn All Traits")
    Stop(st.restock, "Restock", ui.restockBtn, "Restock")
    st.restock.queue = {}
    if st.preCraftWrits then
        Stop(st.preCraftWrits, "Pre-Craft Writs", ui.writsPreCraftBtn, "Pre-Craft All Writs")
        st.preCraftWrits.queue = {}
    end
    if st.autoOpenWrits and st.autoOpenWrits.active then
        st.autoOpenWrits.active = false
        st.autoOpenWrits.token = (st.autoOpenWrits.token or 0) + 1
        st.autoOpenWrits.stallCount = 0
        self:UpdateWritsBar()
    end
    Stop(st.queueRun, "Queue", nil, nil)
    self:UpdateQueueButton()
end

-- Best pair not yet tried in this run. A pair can only teach something once, so none is ever repeated.
function KoSAlchemist:NextDiscoveryPair(tried)
    for _, p in ipairs(self.state.discoveryPairs or {}) do
        if not tried[p.combo] then return p end
    end
    return nil
end

function KoSAlchemist:CraftPair(pair)
    local solv = self:FindLowestUsableSolvent()
    local r1, r2 = self:FindItemSlot(pair.r1), self:FindItemSlot(pair.r2)
    if not solv then return false, "No solvent you can use." end
    if not r1 or not r2 then return false, "Missing " .. pair.combo .. "." end
    return self:CraftSlots(solv, { r1, r2 }, 1)
end

function KoSAlchemist:DiscoverSingleTrait(unknownEntry)
    if not unknownEntry then return end
    self:ScanInventory()
    local target = nil
    for _, p in ipairs(self.state.discoveryPairs or {}) do
        if p.r1 == unknownEntry.reagent or p.r2 == unknownEntry.reagent then
            for _, sh in ipairs(p.shared) do if sh == unknownEntry.trait then target = p break end end
        end
        if target then break end
    end
    local msg
    if not target then
        msg = "You don't have a second herb that shares this trait: " .. unknownEntry.name .. "."
    elseif not IsAtAlchemyStation() then
        msg = "Open an Alchemy Table first, then click Learn (1x) again."
    else
        self:StopAllAutomation(nil)
        local ok, why = self:CraftPair(target)
        msg = ok and ("Crafting 1x " .. target.combo .. " to learn " .. tostring(unknownEntry.trait) .. ".") or tostring(why)
    end
    EmitChat("[KoS Discover] " .. msg)
    self:SetStatusBanner(msg, 8000)
end

function KoSAlchemist:OpenAndCraftMasterWrit(writEntry)
    if not writEntry or writEntry.slotIndex == nil then return end
    -- The bag may have changed since the list was drawn
    if GetItemType(writEntry.bagId, writEntry.slotIndex) ~= ITEMTYPE_MASTER_WRIT then
        EmitChat("[KoS Clever Alchemy] That writ has moved. Click Refresh and try again.")
        return
    end
    if type(IsUnitInCombat) == "function" and IsUnitInCombat("player") then
        EmitChat("[KoS Clever Alchemy] You can't open a writ in combat.")
        return
    end
    self.state.pendingWritOpen = { active = true, expiresMs = GetNowMs() + WRIT_OPEN_WINDOW_MS }
    local ok = true
    if type(IsProtectedFunction) == "function" and IsProtectedFunction("UseItem") then
        ok = CallSecureProtected("UseItem", writEntry.bagId, writEntry.slotIndex)
    else
        UseItem(writEntry.bagId, writEntry.slotIndex)
    end
    if ok == false then
        self.state.pendingWritOpen.active = false
        EmitChat("[KoS Clever Alchemy] The game didn't allow that. Open the writ from your bag instead.")
    end
end

local function CleanupWindowDrawers(ui)
    HideIdCard()
    if ui then
        local drawer = ui.drawer or SafeGetControl("KoSAlchemistWindowSettingsDrawer")
        if drawer then drawer:SetHidden(true) end
        local customDrawer = ui.customDrawer or SafeGetControl("KoSAlchemistWindowCustomComboDrawer")
        if customDrawer then customDrawer:SetHidden(true) end
        local shopDrawer = ui.shopDrawer or SafeGetControl("KoSAlchemistWindowShopDrawer")
        if shopDrawer then shopDrawer:SetHidden(true) end
    end
end

function KoSAlchemist:OpenAlchemySkillTree(preferSolventProf)
    local skillType, skillLineIndex = nil, nil
    if type(GetCraftingSkillLineIndices) == "function" and CRAFTING_TYPE_ALCHEMY then
        skillType, skillLineIndex = GetCraftingSkillLineIndices(CRAFTING_TYPE_ALCHEMY)
    end
    if (not skillType or not skillLineIndex) and SKILLS_DATA_MANAGER and type(SKILLS_DATA_MANAGER.GetCraftingSkillLineData) == "function" and CRAFTING_TYPE_ALCHEMY then
        local ok, lineData = pcall(SKILLS_DATA_MANAGER.GetCraftingSkillLineData, SKILLS_DATA_MANAGER, CRAFTING_TYPE_ALCHEMY)
        if ok and lineData and type(lineData.GetIndices) == "function" then
            skillType, skillLineIndex = lineData:GetIndices()
        end
    end
    local solventSkillIndex = nil
    if preferSolventProf ~= false and skillType and skillLineIndex and type(GetNumSkillAbilities) == "function" and type(GetSkillAbilityInfo) == "function" then
        local total = GetNumSkillAbilities(skillType, skillLineIndex) or 0
        for idx = 1, total do
            local name = GetSkillAbilityInfo(skillType, skillLineIndex, idx)
            if name and string.find(string.lower(name), "solvent", 1, true) then
                solventSkillIndex = idx
                break
            end
        end
    end
    local function doOpenSkills()
        if MAIN_MENU_KEYBOARD and type(MAIN_MENU_KEYBOARD.ShowScene) == "function" then
            pcall(MAIN_MENU_KEYBOARD.ShowScene, MAIN_MENU_KEYBOARD, "skills")
        elseif SCENE_MANAGER and type(SCENE_MANAGER.Show) == "function" then
            pcall(SCENE_MANAGER.Show, SCENE_MANAGER, "skills")
        end
        local function browse()
            if SKILLS_WINDOW and skillType and skillLineIndex then
                if solventSkillIndex and type(SKILLS_WINDOW.BrowseToSkill) == "function" then
                    return pcall(SKILLS_WINDOW.BrowseToSkill, SKILLS_WINDOW, skillType, skillLineIndex, solventSkillIndex)
                elseif type(SKILLS_WINDOW.BrowseToSkillLine) == "function" then
                    return pcall(SKILLS_WINDOW.BrowseToSkillLine, SKILLS_WINDOW, skillType, skillLineIndex)
                end
            end
            return false
        end
        local browsed = browse()
        if not browsed and type(zo_callLater) == "function" then
            zo_callLater(browse, 140)
        end
        EmitChat("[KoS Alchemy] Click + on Solvent Proficiency — Skills closes automatically and Level 1-50 resumes when you press E on the table.")
    end
    -- Close our overlay and exit the Alchemy station first so ESO allows opening Skills immediately
    local ui = self.state and self.state.ui
    if ui then
        CleanupWindowDrawers(ui)
        if ui.window and not ui.window:IsHidden() then
            if SCENE_MANAGER and SCENE_MANAGER.HideTopLevel and self.state.topLevelRegistered then
                SCENE_MANAGER:HideTopLevel(ui.window)
            else
                ui.window:SetHidden(true)
            end
        end
    end
    if IsAtAlchemyStation() and type(EndInteraction) == "function" and INTERACTION_CRAFT then
        if self.state and self.state.autoLevel and self.state.autoLevel.pausedForSP then
            self.state.autoLevel.autoResumeOnStation = true
        end
        pcall(EndInteraction, INTERACTION_CRAFT)
        if type(zo_callLater) == "function" then
            zo_callLater(doOpenSkills, 180)
        else
            doOpenSkills()
        end
    else
        doOpenSkills()
    end
    return true
end

function KoSAlchemist:TriggerSkillPointMilestone(ms)
    local al = self.state.autoLevel
    al.active = false
    al.pendingStep = false
    al.pausedForSP = true
    al.pausedMilestoneRank = ms.reqProfRank
    local alertMsg = "Alchemy Milestone! Spend 1 point in Solvent Proficiency to continue."
    PlayFeedbackSound("SKILL_GAINED")
    if (not self.savedVars or self.savedVars.soundAlerts ~= false) and type(ZO_Alert) == "function" and UI_ALERT_CATEGORY_ALERT and SOUNDS and SOUNDS.SKILL_GAINED then
        pcall(ZO_Alert, UI_ALERT_CATEGORY_ALERT, SOUNDS.SKILL_GAINED, alertMsg)
    end
    if self.state.ui.levelBtn then
        self.state.ui.levelBtn:SetText("|cE0B229Spend SP -> Open|r")
        SetTooltipText(self.state.ui.levelBtn, "Open Alchemy Skills", string.format("Click to open Skills -> Crafting -> Alchemy -> Solvent Proficiency Rank %d (%s). Auto-level resumes once you spend the point at the Alchemy Table.", ms.reqProfRank, ms.label))
    end
    local fullMsg = string.format("Milestone at Alchemy %d! Click 'Spend SP -> Open' to jump to Solvent Proficiency Rank %d (%s).", ms.alchemyRank, ms.reqProfRank, ms.label)
    EmitChat("[KoS Clever Alchemy] " .. fullMsg)
    self:SetStatusBanner(fullMsg, 0)
end

-- Feature 2: Fastest 1-50 Auto-Leveling Engine (2-reagent only, unknown traits first, SP milestone pause & auto-resume)
function KoSAlchemist:StepAutoLevel(expectedToken)
    local al = self.state.autoLevel
    if not al.active or (expectedToken ~= nil and expectedToken ~= self.state.automationToken) then return end
    al.pendingStep = false
    if not IsAtAlchemyStation() then self:StopAllAutomation("Left Alchemy station."); return end
    if IsBusyCrafting() then self:QueueStep(al, "StepAutoLevel", CRAFT_CHAIN_DELAY_MS); return end

    local function Finish(msg)
        self:StopAllAutomation(msg)
        self:SetStatusBanner(msg, 10000)
        self:RenderList()
    end
    self:ScanInventory()
    local rank, profRank = self.state.alchemyRank or 1, self.state.solventProfRank or 1
    if rank >= 50 then Finish(string.format("Alchemy reached level 50 in %d crafts!", al.crafted)); return end
    if al.crafted >= AUTO_CRAFT_CAP then Finish(string.format("Paused after %d crafts at level %d. Click Level 1-50 to go on.", al.crafted, rank)); return end
    for _, ms in ipairs(SOLVENT_MILESTONES) do
        if rank >= ms.alchemyRank and profRank < ms.reqProfRank and self:HasHigherTierSolvent(profRank) then
            self:TriggerSkillPointMilestone(ms)
            return
        end
    end
    local solv = self:FindHighestUsableSolvent()
    if not solv then Finish(string.format("Out of solvents for Solvent Proficiency rank %d.", profRank)); return end

    local maxCost = self:GetMaxPairCost()
    local pair = self:NextDiscoveryPair(al.tried)
    if pair and pair.cost > maxCost then pair = nil end
    local isDiscovery = pair ~= nil
    pair = pair or self:FindCheapestLevelingPair()
    if not pair then Finish("No two herbs in your bags make something together."); return end
    if pair.cost > maxCost then
        Finish(string.format("Stopped: the cheapest pair left costs about %dg (your limit is %dg). Change it with /kosalch maxcost.", pair.cost, maxCost))
        return
    end
    if isDiscovery then al.tried[pair.combo] = true end
    local ok, why = self:CraftSlots(solv, { self:FindItemSlot(pair.r1), self:FindItemSlot(pair.r2) }, 1)
    if not ok then
        if isDiscovery then self:QueueStep(al, "StepAutoLevel", CRAFT_CHAIN_DELAY_MS) else Finish(tostring(why)) end
        return
    end
    al.crafted = al.crafted + 1
end

-- First click queues & previews cost on the button label; second click within the window starts it
function KoSAlchemist:ConfirmSpend(what, msg, btn, confirmLabel, defaultLabel)
    local c, now = self.state.confirm, GetNowMs()
    if c and c.what == what and now - c.ms <= CONFIRM_WINDOW_MS then
        self.state.confirm = nil
        self.state.confirmToken = (self.state.confirmToken or 0) + 1
        if btn and defaultLabel then btn:SetText(defaultLabel) end
        return true
    end
    -- Reset any previously armed confirmation button
    if c and c.btn and c.defaultLabel and c.btn ~= btn then
        c.btn:SetText(c.defaultLabel)
    end
    self.state.confirmToken = (self.state.confirmToken or 0) + 1
    local tok = self.state.confirmToken
    self.state.confirm = { what = what, ms = now, btn = btn, defaultLabel = defaultLabel }
    if btn and confirmLabel then
        btn:SetText(confirmLabel)
    end
    if type(zo_callLater) == "function" then
        zo_callLater(function()
            if self.state.confirmToken == tok then
                self.state.confirm = nil
                if btn and defaultLabel and not self.state.autoLearn.active and not self.state.autoLevel.active and not self.state.restock.active and not (self.state.preCraftWrits and self.state.preCraftWrits.active) then
                    btn:SetText(defaultLabel)
                end
            end
        end, CONFIRM_WINDOW_MS)
    end
    EmitChat("[KoS Clever Alchemy] " .. msg .. " Click again to start.")
    self:SetStatusBanner(msg .. " Click again to start.", CONFIRM_WINDOW_MS)
    return false
end

function KoSAlchemist:GetMaxPairCost()
    return math.max(1, tonumber(self.savedVars and self.savedVars.maxPairCost) or DEFAULT_MAX_PAIR_COST)
end

function KoSAlchemist:GetLevelingSolventPrepNote()
    local profRank = self.state.solventProfRank or 1
    local alcRank = self.state.alchemyRank or 1
    local usableTotal = 0
    for _, info in pairs(self.state.solventSlots or {}) do
        local req = SOLVENT_RANK_BY_NAME[CleanEsoItemName(info.name)]
        if req and req <= profRank then
            usableTotal = usableTotal + (info.totalStack or info.stack or 0)
        end
    end
    local notes = {}
    if usableTotal < 15 then
        notes[#notes + 1] = string.format("low solvents (%d usable for Rank %d)", usableTotal, profRank)
    end
    for _, ms in ipairs(SOLVENT_MILESTONES) do
        if alcRank < ms.alchemyRank and profRank < ms.reqProfRank then
            notes[#notes + 1] = string.format("next tier at Alch %d: %s", ms.alchemyRank, ms.label)
            break
        end
    end
    if #notes == 0 then return "" end
    return " • Prep: " .. table.concat(notes, " | ")
end

function KoSAlchemist:StartAutoLevel()
    local al = self.state.autoLevel
    if al.active then
        self:StopAllAutomation("Cancelled by you.")
        self:SetStatusBanner(nil)
        return
    end
    self:ScanInventory()
    local function Say(msg, ms) EmitChat("[KoS Clever Alchemy] " .. msg); self:SetStatusBanner(msg, ms) end
    if (self.state.alchemyRank or 1) >= 50 then Say("Alchemy is already level 50.", 10000); return end
    if not IsAtAlchemyStation() then Say("Open an Alchemy station first, then click Level 1-50.", 8000); return end
    local resuming = al.pausedForSP
    if resuming then
        if (self.state.solventProfRank or 1) < (al.pausedMilestoneRank or 2) then
            Say("Opening Alchemy skills — put 1 point in Solvent Proficiency to auto-resume.", 0)
            self:OpenAlchemySkillTree(true)
            return
        end
    else
        local prepNote = self:GetLevelingSolventPrepNote()
        local previewPair = self:NextDiscoveryPair(al.tried) or self:FindCheapestLevelingPair()
        local burnNote = ""
        if previewPair and previewPair.r1 and previewPair.r2 then
            burnNote = self:GetExpensiveHerbWarning({ previewPair.r1, previewPair.r2 })
        end
        local confirmMsg = string.format("Up to %d crafts (max %dg/pair)%s%s.", AUTO_CRAFT_CAP, self:GetMaxPairCost(), prepNote, burnNote)
        if not self:ConfirmSpend("level", confirmMsg, self.state.ui.levelBtn, "|cE0B229Start?|r", "Level 1-50") then
            return
        end
    end
    local crafted, tried = al.crafted, al.tried
    self:StopAllAutomation(nil)
    al.active, al.pausedForSP = true, false
    al.crafted = resuming and crafted or 0
    al.tried = resuming and tried or {}
    self:SetStatusBanner(nil)
    if self.state.ui.levelBtn then
        self.state.ui.levelBtn:SetText("Stop")
        SetTooltipText(self.state.ui.levelBtn, "Auto-Level 1-50", "Crafts your cheapest herb pairs to level Alchemy. Click to cancel.")
    end
    EmitChat("[KoS Clever Alchemy] Leveling: undiscovered traits first, then your cheapest pairs.")
    self:StepAutoLevel()
end

-- Feature 3: 1-Button "Learn All Unknown Traits"
function KoSAlchemist:StepAutoLearn(expectedToken)
    local ln = self.state.autoLearn
    if not ln.active or (expectedToken ~= nil and expectedToken ~= self.state.automationToken) then return end
    ln.pendingStep = false
    if not IsAtAlchemyStation() then self:StopAllAutomation("Left Alchemy station."); return end
    if IsBusyCrafting() then self:QueueStep(ln, "StepAutoLearn", CRAFT_CHAIN_DELAY_MS); return end
    self:ScanInventory()
    local pair = self:NextDiscoveryPair(ln.tried)
    if not pair then
        self:StopAllAutomation(nil)
        local msg = self:DescribeUnknownTraits(ln.crafted)
        PlayFeedbackSound("QUEST_COMPLETED")
        EmitChat("[KoS Learn Traits] " .. msg)
        self:SetStatusBanner(msg, 10000)
        self:RenderList()
        return
    end
    ln.tried[pair.combo] = true
    local ok, why = self:CraftPair(pair)
    if ok then
        ln.crafted = ln.crafted + 1
        EmitChat(string.format("[KoS Learn Traits] #%d %s", ln.crafted, pair.combo), true)
    elseif self:FindLowestUsableSolvent() == nil then
        self:StopAllAutomation(tostring(why))
    else
        self:QueueStep(ln, "StepAutoLearn", CRAFT_CHAIN_DELAY_MS)
    end
end

function KoSAlchemist:DescribeUnknownTraits(crafted)
    local left = #(self.state.unknownTraits or {})
    if left == 0 then return "Every trait on the herbs you own is learned!" end
    return string.format("%d trait%s still unknown%s. You need other herbs that share %s.", left, left == 1 and "" or "s",
        (crafted or 0) > 0 and string.format(" after %d crafts", crafted) or "", left == 1 and "it" or "them")
end

function KoSAlchemist:StartAutoLearn()
    local ln = self.state.autoLearn
    if ln.active then
        self:StopAllAutomation("Cancelled by you.")
        self:SetStatusBanner(nil)
        return
    end
    self:ScanInventory()
    local pairsList = self.state.discoveryPairs or {}
    local function Say(msg, ms) EmitChat("[KoS Learn Traits] " .. msg); self:SetStatusBanner(msg, ms) end
    if #pairsList == 0 then Say(self:DescribeUnknownTraits(0), 10000); return end
    if not IsAtAlchemyStation() then Say("Open an Alchemy station first, then click Learn Traits.", 8000); return end
    local estGold = 0
    for _, p in ipairs(pairsList) do estGold = estGold + (p.cost or 0) end
    local qMsg = string.format("Queued %d pair(s) (~%dg) for %d unknown trait(s).", #pairsList, math.floor(estGold + 0.5), #self.state.unknownTraits)
    if not self:ConfirmSpend("learn", qMsg, self.state.ui.learnAllBtn, string.format("|cE0B229Start (%d)|r", #pairsList), "Learn All Traits") then return end
    self:StopAllAutomation(nil)
    ln.active, ln.crafted, ln.tried = true, 0, {}
    self:SetStatusBanner(nil)
    if self.state.ui.learnAllBtn then self.state.ui.learnAllBtn:SetText("Stop") end
    self:StepAutoLearn()
end

-- Feature 6: Restock Selected or Favorited Recipes to Target Count (with runaway guards)
function KoSAlchemist:StepRestock(expectedToken)
    local rs = self.state.restock
    if not rs.active or (expectedToken ~= nil and expectedToken ~= self.state.automationToken) then return end
    rs.pendingStep = false
    if not IsAtAlchemyStation() then self:StopAllAutomation("Left Alchemy station."); return end
    if IsBusyCrafting() then self:QueueStep(rs, "StepRestock", RESTOCK_COOLDOWN_MS); return end
    self:ScanInventory()
    while #rs.queue > 0 do
        local entry = rs.queue[1]
        local key = entry.name
        local owned = self:GetOwnedFinishedCount(entry)
        -- The plan is fixed when the recipe comes up, so a miscount can never make more than it called for
        if rs.planned[key] == nil then rs.planned[key] = math.max(0, rs.target - owned) end
        local deficit = math.min(rs.target - owned, rs.planned[key])
        local skip = nil
        if deficit <= 0 then
            skip = ""
        elseif rs.runCrafts >= rs.maxTotalCrafts then
            self:StopAllAutomation(string.format("Safety limit of %d crafting rounds reached.", rs.maxTotalCrafts))
            return
        else
            local solv = self:FindFirstSolventSlot(entry.kind, nil, false)
            local _, crafts, slotList, _, _, needsLab = self:ResolveBestCombo(entry, false)
            if needsLab then skip = "needs Laboratory Use"
            elseif not solv or crafts < 1 then skip = "missing solvent or herbs"
            else
                local yield = self:GetBatchMultiplier(entry.kind)
                local slots = {}
                for i, item in ipairs(slotList) do slots[i] = item.slot end
                local ok, info = self:CraftSlots(solv, slots, math.ceil(deficit / yield))
                if ok then
                    rs.runCrafts = rs.runCrafts + 1
                    rs.planned[key] = rs.planned[key] - info * yield
                    rs.crafted = rs.crafted + info * yield
                    EmitChat(string.format("[KoS Restock] %s: making %d (you have %d, goal %d).", key, info * yield, owned, rs.target), true)
                    return
                end
                skip = tostring(info)
            end
        end
        if skip ~= "" then EmitChat(string.format("[KoS Restock] Skipped %s: %s.", key, (string.gsub(skip, "%.$", ""))), true) end
        table.remove(rs.queue, 1)
    end
    PlayFeedbackSound("QUEST_COMPLETED")
    self:StopAllAutomation(string.format("Done. Made %d.", rs.crafted))
    self:RefreshStatus()
    self:RenderList()
end

function KoSAlchemist:GetRestockLimits()
    local sv = self.savedVars or {}
    local rMin = math.max(0, math.floor(tonumber(sv.restockMin) or DEFAULT_RESTOCK_MIN))
    local rMax = math.max(1, rMin, math.floor(tonumber(sv.restockMax) or DEFAULT_RESTOCK_MAX))
    return rMin, rMax
end

function KoSAlchemist:StartRestock(queue, target)
    self:StopAllAutomation(nil)
    local rs = self.state.restock
    rs.active, rs.target, rs.queue, rs.planned = true, target, queue, {}
    rs.runCrafts, rs.crafted, rs.maxTotalCrafts = 0, 0, RESTOCK_MAX_TOTAL_CRAFTS
    if self.state.ui.restockBtn then self.state.ui.restockBtn:SetText("Stop") end
    self:StepRestock()
end

function KoSAlchemist:RestockSelectedOrFavorites()
    if self.state.restock.active then self:StopAllAutomation("Cancelled by you."); return end
    local selected = self.state.selectedEntry
    if not selected then self:RestockFavorites(); return end
    self:ScanInventory()
    local _, rMax = self:GetRestockLimits()
    local owned = self:GetOwnedFinishedCount(selected)
    local msg = nil
    if owned >= rMax then msg = string.format("%s is already full (%d of %d).", selected.name, owned, rMax)
    elseif not IsAtAlchemyStation() then msg = string.format("%s: %d of %d. Open an Alchemy station to restock.", selected.name, owned, rMax) end
    if msg then EmitChat("[KoS Restock] " .. msg); self:SetStatusBanner(msg, 8000); return end
    local deficit = math.max(0, rMax - owned)
    if not self:ConfirmSpend("restock_sel", string.format("Queued %s: craft to reach %d (need %d more).", selected.name, rMax, deficit), self.state.ui.restockBtn, "|cE0B229Start?|r", "Restock") then return end
    self:StartRestock({ selected }, rMax)
end

-- Refills saved recipes that fell below the minimum. An explicit target ignores the minimum.
function KoSAlchemist:RestockFavorites(targetCount)
    if self.state.restock.active then self:StopAllAutomation("Cancelled by you."); return end
    self:ScanInventory()
    local rMin, rMax = self:GetRestockLimits()
    local target = tonumber(targetCount) or rMax
    local trigger = (targetCount or rMin == 0) and target or math.min(rMin, target)
    local favs = (self.savedVars and self.savedVars.favorites) or {}
    local queue, saved = {}, 0
    for _, entry in ipairs(self:GetAllCatalogEntries()) do
        if favs[entry.name] == true then
            saved = saved + 1
            if self:GetOwnedFinishedCount(entry) < trigger then queue[#queue + 1] = entry end
        end
    end
    local msg = nil
    if saved == 0 then msg = "Save a recipe or select one first."
    elseif #queue == 0 then msg = string.format("All saved recipes have at least %d.", trigger)
    elseif not IsAtAlchemyStation() then msg = string.format("%d saved recipe(s) below %d. Open an Alchemy station to restock.", #queue, trigger) end
    if msg then EmitChat("[KoS Restock] " .. msg); self:SetStatusBanner(msg, 8000); return end
    if not targetCount and not self:ConfirmSpend("restock_fav", string.format("Queued %d saved recipe(s) to restock up to %d.", #queue, target), self.state.ui.restockBtn, string.format("|cE0B229Start (%d)|r", #queue), "Restock") then return end
    self:StartRestock(queue, target)
end

function KoSAlchemist:SetBatchSize(n)
    self.state.batchSize = n
    self:HighlightBatchButtons()
    self:UpdateSelectedLabel()
end

function KoSAlchemist:GetIdCardDockMode()
    local mode = self.savedVars and self.savedVars.idCardDock
    if mode == "left" or mode == "off" or mode == "bottom" then return mode end
    return "bottom"
end

function KoSAlchemist:SetIdCardDockMode(mode)
    if not self.savedVars then return end
    if mode ~= "left" and mode ~= "off" then mode = "bottom" end
    self.savedVars.idCardDock = mode
    self:SyncSettingsDrawer()
    local drawer = self.state and self.state.ui and self.state.ui.drawer
    local customDrawer = self.state and self.state.ui and self.state.ui.customDrawer
    if mode == "off" then
        HideIdCard()
    elseif self.state and self.state.selectedEntry and (not drawer or drawer:IsHidden()) and (not customDrawer or customDrawer:IsHidden()) then
        ShowIdCard(self.state.ui and self.state.ui.window, self.state.selectedEntry)
    end
end

function KoSAlchemist:DetectPricingSource()
    local sources = {}
    local ttc = rawget(_G, "TamrielTradeCentrePrice")
    if ttc and type(ttc.GetPriceInfo) == "function" then sources[#sources + 1] = "TTC" end
    local mm = rawget(_G, "MasterMerchant")
    if mm and type(mm.itemStats) == "function" then sources[#sources + 1] = "MM" end
    local att = rawget(_G, "ArkadiusTradeTools")
    if att and att.Modules and att.Modules.Sales and type(att.Modules.Sales.GetAveragePricePerItem) == "function" then sources[#sources + 1] = "ATT" end
    local libPrice = rawget(_G, "LibPrice")
    if libPrice and type(libPrice.ItemLinkToPriceGold) == "function" then sources[#sources + 1] = "LibPrice" end
    if #sources > 0 then return table.concat(sources, " + ") end
    return "Tier Est."
end

function KoSAlchemist:ExportCustomCombosText()
    local parts = {}
    for rName, list in pairs((self.savedVars and self.savedVars.customCombos) or {}) do
        for _, c in ipairs(list) do parts[#parts + 1] = rName .. " = " .. c end
    end
    table.sort(parts)
    return table.concat(parts, " ; ")
end

function KoSAlchemist:ImportCustomCombosText(arg)
    local imported, failed = 0, 0
    for chunk in string.gmatch(tostring(arg or ""), "[^;]+") do
        local rName, cStr = string.match(chunk, "^%s*(.-)%s*=%s*(.-)%s*$")
        if rName then
            local ok, why = self:AddCustomCombo(rName, cStr)
            if ok then
                imported = imported + 1
            else
                failed = failed + 1
                EmitChat("[KoS Clever Alchemy] Skipped " .. rName .. ". " .. why)
            end
        end
    end
    self:RenderList()
    self:UpdateSelectedLabel()
    return imported, failed
end

function KoSAlchemist:SyncSettingsDrawer()
    local sv = self.savedVars; if not sv then return end
    if self.state.ui.autoOpenBtn then self.state.ui.autoOpenBtn:SetText(sv.autoOpen ~= false and "Auto-Open at Station: ON" or "Auto-Open at Station: OFF") end
    if self.state.ui.savePosBtn then self.state.ui.savePosBtn:SetText(sv.savePos ~= false and "Remember Position: ON" or "Remember Position: OFF") end
    if self.state.ui.autoCursorBtn then self.state.ui.autoCursorBtn:SetText(sv.autoRestoreCursor == true and "Auto Cursor After Turn-In: ON" or "Auto Cursor After Turn-In: OFF") end
    if self.state.ui.maxGpvBtn then
        local mg = self:GetMaxGoldPerVoucher()
        self.state.ui.maxGpvBtn:SetText(mg > 0 and string.format("Max g/v: %d", mg) or "Max g/v: Off")
    end
    if self.state.ui.herbRulesBtn then
        local bCnt = #self:GetBannedReagentsList()
        local pCnt = #self:GetPinnedReagentsList()
        if bCnt > 0 or pCnt > 0 then
            self.state.ui.herbRulesBtn:SetText(string.format("Herbs (%dP/%dB)", pCnt, bCnt))
        else
            self.state.ui.herbRulesBtn:SetText("Herb Rules (Pin / Ban)...")
        end
    end
    if self.state.ui.autoDailyBtn then
        self.state.ui.autoDailyBtn:SetText(sv.autoCraftDailyWrit == true and "Auto Daily: ON" or "Auto Daily: OFF")
    end
    if self.state.ui.yieldWritBtn then
        local others = self:DetectOtherWritAddons()
        self.state.ui.yieldWritBtn:SetText(sv.yieldToWritAddons ~= false and "Yield Writs: ON" or "Yield Writs: OFF")
        SetTooltipText(self.state.ui.yieldWritBtn, "Coexist with Writ Addons", (#others > 0 and ("Detected: " .. table.concat(others, ", ") .. ". ") or "No other writ addons detected. ") .. "When ON, skips auto-loading daily writ slots and yields NPC turn-in chatter unless you click the Turn-In Bar.")
    end
    if self.state.ui.bankPullBtn then
        self.state.ui.bankPullBtn:SetText(sv.autoBankPullWrits == true and "Bank Pull: ON" or "Bank Pull: OFF")
    end
    if self.state.ui.dockModeBtn then
        local dock = self:GetIdCardDockMode()
        local label = ID_CARD_DOCK_MODES[1].label
        for _, dm in ipairs(ID_CARD_DOCK_MODES) do
            if dm.id == dock then label = dm.label break end
        end
        self.state.ui.dockModeBtn:SetText(label)
    end
    if self.state.ui.solventTierBtn then
        self.state.ui.solventTierBtn:SetText(self:GetSolventTier() == "min" and "Solvent Tier: Lowest" or "Solvent Tier: Highest")
    end
    if self.state.ui.soundBtn then self.state.ui.soundBtn:SetText(sv.soundAlerts ~= false and "Alerts: ON" or "Alerts: OFF") end
    if self.state.ui.chatModeBtn then self.state.ui.chatModeBtn:SetText(sv.chatMode == "minimal" and "Chat: Minimal" or "Chat: Full") end
    if self.state.ui.priceSourceLabel then
        self.state.ui.priceSourceLabel:SetText("Prices: " .. self:DetectPricingSource())
    end
    local rMin = tonumber(sv.restockMin) or DEFAULT_RESTOCK_MIN
    local rMax = tonumber(sv.restockMax) or tonumber(sv.restockTarget) or DEFAULT_RESTOCK_MAX
    if self.state.ui.restockMinBtn then self.state.ui.restockMinBtn:SetText(string.format("Restock Min: %d", rMin)) end
    if self.state.ui.restockMaxBtn then self.state.ui.restockMaxBtn:SetText(string.format("Restock Max: %d", rMax)) end
    local scale = tonumber(sv.uiScale) or DEFAULT_UI_SCALE
    scale = math.max(0.70, math.min(1.50, scale))
    local scalePct = math.floor(scale * 100 + 0.5)
    if self.state.ui.scaleBtn then self.state.ui.scaleBtn:SetText(string.format("UI: %d%%", scalePct)) end
    local barScale = tonumber(sv.turnInScale) or DEFAULT_BAR_SCALE
    barScale = math.max(0.70, math.min(1.50, barScale))
    if self.state.ui.barScaleBtn then self.state.ui.barScaleBtn:SetText(string.format("HUD: %d%%", math.floor(barScale * 100 + 0.5))) end
    if self.state.ui.lockBarBtn then
        self.state.ui.lockBarBtn:SetText(sv.turnInLocked == true and "Lock HUD: ON" or "Lock HUD: OFF")
    end
    local mode = self:GetComboMode()
    local shortLabel = COMBO_MODES[1].shortLabel
    for _, cm in ipairs(COMBO_MODES) do
        if cm.id == mode then
            shortLabel = cm.shortLabel
            break
        end
    end
    if self.state.ui.comboModeBtn then self.state.ui.comboModeBtn:SetText(shortLabel) end
end

function KoSAlchemist:ApplyAddonScale(scale)
    local s = math.max(0.70, math.min(1.50, tonumber(scale) or DEFAULT_UI_SCALE))
    if self.savedVars then self.savedVars.uiScale = s end
    local win = rawget(_G, "KoSAlchemistWindow") or SafeGetControl("KoSAlchemistWindow")
    local screenW = (GuiRoot and GuiRoot.GetWidth and GuiRoot:GetWidth()) or 1920
    local screenH = (GuiRoot and GuiRoot.GetHeight and GuiRoot:GetHeight()) or 1080
    if win then
        local prevScale = (win.GetScale and win:GetScale()) or 1.0
        if prevScale <= 0 then prevScale = 1.0 end
        local maxW = math.max(800, math.floor((screenW - 36) / s))
        local cardReserve = math.floor(112 * s) + 40
        local maxH = math.max(500, math.floor((screenH - cardReserve) / s))
        local sv = self.savedVars
        local baseW = (sv and type(sv.winWidth) == "number" and sv.winWidth > 0) and math.floor(sv.winWidth)
            or math.floor(((win.GetWidth and win:GetWidth()) or 940) / prevScale + 0.5)
        local baseH = (sv and type(sv.winHeight) == "number" and sv.winHeight > 0) and math.floor(sv.winHeight)
            or math.floor(((win.GetHeight and win:GetHeight()) or 652) / prevScale + 0.5)
        local targetW = math.min(maxW, math.max(800, baseW))
        local targetH = math.min(maxH, math.max(500, baseH))
        if sv then
            sv.winWidth = targetW
            sv.winHeight = targetH
        end
        if win.SetDimensions then pcall(win.SetDimensions, win, targetW, targetH) end
        if win.SetScale then pcall(win.SetScale, win, s) end
        if win.SetClampedToScreen then pcall(win.SetClampedToScreen, win, true) end
        local scaledW = targetW * s
        local scaledH = targetH * s
        local ox = (sv and tonumber(sv.winOffsetX)) or math.floor((screenW - scaledW) * 0.5)
        local oy = (sv and tonumber(sv.winOffsetY)) or math.floor((screenH - scaledH) * 0.35)
        ox = math.max(18, math.min(math.max(18, screenW - scaledW - 18), ox))
        local bottomReserve = math.floor(112 * s) + 20
        oy = math.max(18, math.min(math.max(18, screenH - scaledH - bottomReserve), oy))
        if sv and sv.savePos ~= false then
            sv.winOffsetX = ox
            sv.winOffsetY = oy
        end
        if win.ClearAnchors and win.SetAnchor then
            win:ClearAnchors()
            win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ox, oy)
        end
    end
    local card = rawget(_G, "KoSAlchemistIdCard") or SafeGetControl("KoSAlchemistIdCard")
    if card and card.SetScale then pcall(card.SetScale, card, s) end
    -- SettingsDrawer is a child of KoSAlchemistWindow, so it inherits scale automatically (do not square it)
    local drawer = self.state and self.state.ui and self.state.ui.drawer
    if drawer and drawer.SetScale then pcall(drawer.SetScale, drawer, 1.0) end
    if self.ApplyWindowLayout then pcall(self.ApplyWindowLayout, self) end
    local sel = self.state and self.state.selectedEntry
    local customDrawer = self.state and self.state.ui and self.state.ui.customDrawer
    local shopDrawer = self.state and self.state.ui and self.state.ui.shopDrawer
    if sel and (not drawer or drawer:IsHidden()) and (not customDrawer or customDrawer:IsHidden()) and (not shopDrawer or shopDrawer:IsHidden()) then
        ShowIdCard(win, sel)
    end
    return s
end

function KoSAlchemist:RestoreWindowPosition()
    local sv = self.savedVars
    if not sv then return end
    local s = math.max(0.70, math.min(1.50, tonumber(sv.uiScale) or DEFAULT_UI_SCALE))
    self:ApplyAddonScale(s)
end

function KoSAlchemist:ToggleWindow()
    local win = rawget(_G, "KoSAlchemistWindow") or SafeGetControl("KoSAlchemistWindow")
    if win then
        local nextHidden = not win:IsHidden()
        if nextHidden then
            CleanupWindowDrawers(self.state.ui)
            if SCENE_MANAGER and SCENE_MANAGER.HideTopLevel and self.state.topLevelRegistered then
                SCENE_MANAGER:HideTopLevel(win)
            else
                win:SetHidden(true)
            end
        else
            if SCENE_MANAGER and SCENE_MANAGER.ShowTopLevel and self.state.topLevelRegistered then
                SCENE_MANAGER:ShowTopLevel(win)
            else
                win:SetHidden(false)
            end
            self:ScanInventory()
            self:RefreshStatus()
            self:RenderList()
            self:UpdateSelectedLabel()
        end
    end
end

function KoSAlchemist:BindUI()
    local ui = self.state.ui
    local win = rawget(_G, "KoSAlchemistWindow") or SafeGetControl("KoSAlchemistWindow")
    ui.window = win
    if win then
        if not self.state.topLevelRegistered and SCENE_MANAGER and SCENE_MANAGER.RegisterTopLevel then
            SCENE_MANAGER:RegisterTopLevel(win, false)
            self.state.topLevelRegistered = true
        end
        -- OnHide handler registered below after window controls are bound
    end
    if not win then return end
    ui.scanBtn = SafeGetControl("KoSAlchemistWindowScanBtn")
    ui.learnAllBtn = SafeGetControl("KoSAlchemistWindowTraitsBarLearnAllBtn")
    ui.traitsBar = SafeGetControl("KoSAlchemistWindowTraitsBar")
    ui.traitsSummaryLabel = SafeGetControl("KoSAlchemistWindowTraitsBarSummaryLabel")
    ui.tabBar = SafeGetControl("KoSAlchemistWindowTabBar")
    ui.filterBar = SafeGetControl("KoSAlchemistWindowFilterBar")
    ui.levelBtn = SafeGetControl("KoSAlchemistWindowLevelBtn")
    ui.settingsBtn = SafeGetControl("KoSAlchemistWindowSettingsBtn")
    ui.closeBtn = SafeGetControl("KoSAlchemistWindowCloseBtn")
    ui.drawer = SafeGetControl("KoSAlchemistWindowSettingsDrawer")
    ui.settingsCloseBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerCloseBtn")
    ui.autoOpenBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerAutoOpenBtn")
    ui.savePosBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerSavePosBtn")
    ui.autoCursorBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerAutoCursorBtn")
    ui.maxGpvBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerMaxGpvBtn")
    ui.herbRulesBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerHerbRulesBtn")
    ui.autoDailyBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerAutoDailyBtn")
    ui.yieldWritBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerYieldWritBtn")
    ui.bankPullBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerBankPullBtn")
    ui.lockBarBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerLockBarBtn")
    ui.dockModeBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerDockModeBtn")
    ui.solventTierBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerSolventTierBtn")
    ui.soundBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerSoundBtn")
    ui.chatModeBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerChatModeBtn")
    ui.priceSourceLabel = SafeGetControl("KoSAlchemistWindowSettingsDrawerPriceSourceLabel")
    ui.restockMinBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerRestockMinBtn")
    ui.restockMaxBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerRestockMaxBtn")
    ui.clearFavsBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerClearFavsBtn")
    ui.clearQueueBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerClearQueueBtn")
    ui.scaleBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerScaleBtn")
    ui.barScaleBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerBarScaleBtn")
    ui.scaleResetBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerScaleResetBtn")
    ui.customCombosBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerCustomCombosBtn")
    ui.shopBtn = SafeGetControl("KoSAlchemistWindowSettingsDrawerShopBtn")
    ui.customDrawer = SafeGetControl("KoSAlchemistWindowCustomComboDrawer")
    ui.customCloseBtn = SafeGetControl("KoSAlchemistWindowCustomComboDrawerCloseBtn")
    ui.customUseSelectedBtn = SafeGetControl("KoSAlchemistWindowCustomComboDrawerUseSelectedBtn")
    ui.customRecipeBox = SafeGetControl("KoSAlchemistWindowCustomComboDrawerRecipeBox")
    ui.customComboBox = SafeGetControl("KoSAlchemistWindowCustomComboDrawerComboBox")
    ui.customAddBtn = SafeGetControl("KoSAlchemistWindowCustomComboDrawerAddBtn")
    ui.customBulkBox = SafeGetControl("KoSAlchemistWindowCustomComboDrawerBulkBox")
    ui.customExportBtn = SafeGetControl("KoSAlchemistWindowCustomComboDrawerExportBtn")
    ui.customImportBtn = SafeGetControl("KoSAlchemistWindowCustomComboDrawerImportBtn")
    ui.customClearBtn = SafeGetControl("KoSAlchemistWindowCustomComboDrawerClearCustomBtn")
    ui.customStatus = SafeGetControl("KoSAlchemistWindowCustomComboDrawerStatus")
    ui.shopDrawer = SafeGetControl("KoSAlchemistWindowShopDrawer")
    ui.shopCloseBtn = SafeGetControl("KoSAlchemistWindowShopDrawerCloseBtn")
    ui.shopSummary = SafeGetControl("KoSAlchemistWindowShopDrawerSummaryLabel")
    ui.shopListBox = SafeGetControl("KoSAlchemistWindowShopDrawerListBox")
    ui.shopRefreshBtn = SafeGetControl("KoSAlchemistWindowShopDrawerRefreshBtn")
    ui.shopPostChatBtn = SafeGetControl("KoSAlchemistWindowShopDrawerPostChatBtn")
    ui.shopCopyHerbBtn = SafeGetControl("KoSAlchemistWindowShopDrawerCopyHerbBtn")
    ui.shopStatus = SafeGetControl("KoSAlchemistWindowShopDrawerStatus")
    ui.mixerPanel = SafeGetControl("KoSAlchemistWindowMixerPanel")
    ui.mixerKindBtn = SafeGetControl("KoSAlchemistWindowMixerPanelKindBtn")
    ui.mixerCountLabel = SafeGetControl("KoSAlchemistWindowMixerPanelCountLabel")
    ui.mixerClearBtn = SafeGetControl("KoSAlchemistWindowMixerPanelClearBtn")
    ui.mixerChipArea = SafeGetControl("KoSAlchemistWindowMixerPanelChipArea")
    ui.writsBar = SafeGetControl("KoSAlchemistWindowWritsBar")
    ui.writsPreCraftBtn = SafeGetControl("KoSAlchemistWindowWritsBarPreCraftBtn")
    ui.writsCapFilterBtn = SafeGetControl("KoSAlchemistWindowWritsBarCapFilterBtn")
    ui.writsOpenUnknownBtn = SafeGetControl("KoSAlchemistWindowWritsBarOpenUnknownBtn")
    ui.writsTurnInToggleBtn = SafeGetControl("KoSAlchemistWindowWritsBarTurnInToggleBtn")
    ui.writsSummaryLabel = SafeGetControl("KoSAlchemistWindowWritsBarSummaryLabel")
    ui.writTravelBar = SafeGetControl("KoSAlchemistWindowWritTravelBar")
    ui.portEldenBtn = SafeGetControl("KoSAlchemistWindowWritTravelBarEldenRootBtn")
    ui.portMournholdBtn = SafeGetControl("KoSAlchemistWindowWritTravelBarMournholdBtn")
    ui.portWayrestBtn = SafeGetControl("KoSAlchemistWindowWritTravelBarWayrestBtn")
    ui.writEmptyCard = SafeGetControl("KoSAlchemistWindowWritEmptyCard")
    ui.writEmptyRulesLabel = SafeGetControl("KoSAlchemistWindowWritEmptyCardRulesLabel")
    ui.writEmptyShopBtn = SafeGetControl("KoSAlchemistWindowWritEmptyCardShopBtn")
    ui.writEmptyRefreshBtn = SafeGetControl("KoSAlchemistWindowWritEmptyCardRefreshBtn")
    ui.turnInOverlay = rawget(_G, "KoSAlchemistWritTurnInBtn") or SafeGetControl("KoSAlchemistWritTurnInBtn")
    ui.turnInActionBtn = SafeGetControl("KoSAlchemistWritTurnInBtnActionBtn")
    ui.turnInStepLabel = SafeGetControl("KoSAlchemistWritTurnInBtnStepLabel")
    ui.turnInBg = SafeGetControl("KoSAlchemistWritTurnInBtnBg")
    ui.turnInDragGrip = SafeGetControl("KoSAlchemistWritTurnInBtnDragGrip")
    ui.catalogBg = SafeGetControl("KoSAlchemistWindowTabBarCatalogBg")
    ui.catalogBtn = SafeGetControl("KoSAlchemistWindowTabBarCatalogBtn")
    ui.catalogUnderline = SafeGetControl("KoSAlchemistWindowTabBarCatalogUnderline")
    ui.favsBg = SafeGetControl("KoSAlchemistWindowTabBarFavsBg")
    ui.favsBtn = SafeGetControl("KoSAlchemistWindowTabBarFavsBtn")
    ui.favsUnderline = SafeGetControl("KoSAlchemistWindowTabBarFavsUnderline")
    ui.recentBg = SafeGetControl("KoSAlchemistWindowTabBarRecentBg")
    ui.recentBtn = SafeGetControl("KoSAlchemistWindowTabBarRecentBtn")
    ui.recentUnderline = SafeGetControl("KoSAlchemistWindowTabBarRecentUnderline")
    ui.learnBg = SafeGetControl("KoSAlchemistWindowTabBarLearnBg")
    ui.learnBtn = SafeGetControl("KoSAlchemistWindowTabBarLearnBtn")
    ui.learnUnderline = SafeGetControl("KoSAlchemistWindowTabBarLearnUnderline")
    ui.writsBg = SafeGetControl("KoSAlchemistWindowTabBarWritsBg")
    ui.writsBtn = SafeGetControl("KoSAlchemistWindowTabBarWritsBtn")
    ui.writsUnderline = SafeGetControl("KoSAlchemistWindowTabBarWritsUnderline")
    ui.mixBg = SafeGetControl("KoSAlchemistWindowTabBarMixBg")
    ui.mixBtn = SafeGetControl("KoSAlchemistWindowTabBarMixBtn")
    ui.mixUnderline = SafeGetControl("KoSAlchemistWindowTabBarMixUnderline")
    ui.craftableBg = SafeGetControl("KoSAlchemistWindowFilterBarCraftableBg")
    ui.craftableBtn = SafeGetControl("KoSAlchemistWindowFilterBarCraftableBtn")
    ui.kindBtn = SafeGetControl("KoSAlchemistWindowFilterBarKindBtn")
    ui.presetBtn = SafeGetControl("KoSAlchemistWindowFilterBarPresetBtn")
    ui.comboModeBtn = SafeGetControl("KoSAlchemistWindowFilterBarComboModeBtn")
    ui.allU51Bg = SafeGetControl("KoSAlchemistWindowFilterBarAllU51Bg")
    ui.allU51Btn = SafeGetControl("KoSAlchemistWindowFilterBarAllU51Btn")
    ui.prevBtn = SafeGetControl("KoSAlchemistWindowStatusStripPrevBtn")
    ui.pageLabel = SafeGetControl("KoSAlchemistWindowStatusStripPageLabel")
    ui.nextBtn = SafeGetControl("KoSAlchemistWindowStatusStripNextBtn")
    ui.listPanel = SafeGetControl("KoSAlchemistWindowListPanel")
    ui.selectedLabel = SafeGetControl("KoSAlchemistWindowSelectedLabel")
    ui.clearBtn = SafeGetControl("KoSAlchemistWindowClearBtn")
    ui.restockBtn = SafeGetControl("KoSAlchemistWindowRestockBtn")
    ui.queueAddBtn = SafeGetControl("KoSAlchemistWindowQueueAddBtn")
    ui.batch1Bg = SafeGetControl("KoSAlchemistWindowBatch1Bg")
    ui.batch1Btn = SafeGetControl("KoSAlchemistWindowBatch1Btn")
    ui.batch10Bg = SafeGetControl("KoSAlchemistWindowBatch10Bg")
    ui.batch10Btn = SafeGetControl("KoSAlchemistWindowBatch10Btn")
    ui.batch25Bg = SafeGetControl("KoSAlchemistWindowBatch25Bg")
    ui.batch25Btn = SafeGetControl("KoSAlchemistWindowBatch25Btn")
    ui.craftBtn = SafeGetControl("KoSAlchemistWindowCraftBtn")
    ui.searchPlaceholder = SafeGetControl("KoSAlchemistWindowFilterBarSearchPlaceholder")
    ui.searchBox = SafeGetControl("KoSAlchemistWindowFilterBarSearchBox")
    ui.statusBar = SafeGetControl("KoSAlchemistWindowStatusStripStatusBar")

    if win.SetDimensionConstraints then
        pcall(win.SetDimensionConstraints, win, 800, 500, 0, 0)
    end

    win:SetHandler("OnMoveStop", function()
        if self.savedVars and self.savedVars.savePos ~= false then
            self.savedVars.winOffsetX = KoSAlchemistWindow:GetLeft()
            self.savedVars.winOffsetY = KoSAlchemistWindow:GetTop()
        end
    end)

    win:SetHandler("OnResizeStop", function()
        HideIdCard()
        if self.savedVars then
            local curScale = (win.GetScale and win:GetScale()) or 1.0
            if curScale <= 0 then curScale = 1.0 end
            self.savedVars.winWidth = math.max(800, math.floor(((win.GetWidth and win:GetWidth()) or 940) / curScale + 0.5))
            self.savedVars.winHeight = math.max(500, math.floor(((win.GetHeight and win:GetHeight()) or 652) / curScale + 0.5))
            if self.savedVars.savePos ~= false then
                self.savedVars.winOffsetX = win:GetLeft()
                self.savedVars.winOffsetY = win:GetTop()
            end
        end
        self:ApplyWindowLayout()
        local sel = self.state and self.state.selectedEntry
        if sel and (not ui.drawer or ui.drawer:IsHidden()) and (not ui.customDrawer or ui.customDrawer:IsHidden()) and (not ui.shopDrawer or ui.shopDrawer:IsHidden()) then
            ShowIdCard(win, sel)
        end
    end)

    win:SetHandler("OnHide", function()
        HideIdCard()
        if ui.drawer then ui.drawer:SetHidden(true) end
        if ui.customDrawer then ui.customDrawer:SetHidden(true) end
        if ui.shopDrawer then ui.shopDrawer:SetHidden(true) end
    end)

    if ui.listPanel then
        ui.listPanel:SetHandler("OnMouseWheel", function(_, delta)
            if delta > 0 then
                self.state.page = math.max(1, (self.state.page or 1) - 1)
            elseif delta < 0 then
                self.state.page = (self.state.page or 1) + 1
            end
            self:RenderList()
        end)
        ui.listPanel:SetHandler("OnMouseExit", function()
            local sel = self.state.selectedEntry
            if sel then
                ShowIdCard(ui.window, sel)
            else
                HideIdCard()
            end
        end)
    end

    if ui.scanBtn then
        ui.scanBtn:SetHandler("OnClicked", function()
            self.state.priceCacheMs = -PRICE_CACHE_MS
            self:ScanInventory()
            self:RefreshStatus()
            self:RenderList()
            self:UpdateSelectedLabel()
        end)
    end
    if ui.learnAllBtn then
        ui.learnAllBtn:SetHandler("OnClicked", function()
            self:StartAutoLearn()
        end)
    end
    if ui.levelBtn then
        ui.levelBtn:SetHandler("OnClicked", function()
            self:StartAutoLevel()
        end)
    end
    if ui.settingsBtn and ui.drawer then
        ui.settingsBtn:SetHandler("OnClicked", function()
            local willShow = ui.drawer:IsHidden()
            if willShow then HideIdCard() end
            ui.drawer:SetHidden(not willShow)
            if willShow then
                if ui.drawer.SetCenterTexture then pcall(ui.drawer.SetCenterTexture, ui.drawer, "") end
                if ui.drawer.SetCenterColor then pcall(ui.drawer.SetCenterColor, ui.drawer, 0.043, 0.047, 0.063, 0.99) end
                if ui.drawer.SetEdgeColor then pcall(ui.drawer.SetEdgeColor, ui.drawer, 0.898, 0.757, 0.408, 1.0) end
                if ui.drawer.SetAlpha then pcall(ui.drawer.SetAlpha, ui.drawer, 1.0) end
                if type(DT_HIGH) == "number" and ui.drawer.SetDrawTier then pcall(ui.drawer.SetDrawTier, ui.drawer, DT_HIGH) end
                if ui.drawer.SetDrawLevel then pcall(ui.drawer.SetDrawLevel, ui.drawer, 50) end
                if ui.drawer.BringToTop then pcall(ui.drawer.BringToTop, ui.drawer) end
            elseif self.state.selectedEntry then
                ShowIdCard(ui.window, self.state.selectedEntry)
            end
            self:SyncSettingsDrawer()
        end)
    end
    if ui.autoOpenBtn then
        ui.autoOpenBtn:SetHandler("OnClicked", function()
            if self.savedVars then
                self.savedVars.autoOpen = (self.savedVars.autoOpen == false)
                self:SyncSettingsDrawer()
            end
        end)
    end
    if ui.savePosBtn then
        ui.savePosBtn:SetHandler("OnClicked", function()
            if self.savedVars then
                self.savedVars.savePos = (self.savedVars.savePos == false)
                self:SyncSettingsDrawer()
            end
        end)
    end
    if ui.maxGpvBtn then
        SetTooltipText(ui.maxGpvBtn, "Max Gold per Voucher", "Skip sealed Master Writs that cost too much gold per Writ Voucher (helps avoid burning pricey herbs for small voucher rewards).")
        ui.maxGpvBtn:SetHandler("OnClicked", function()
            if not self.savedVars then return end
            if type(ClearMenu) == "function" and type(AddMenuItem) == "function" and type(ShowMenu) == "function" then
                pcall(ClearMenu)
                for _, v in ipairs(KoSAlchemist.MAX_GPV_PRESETS) do
                    local lbl = (v > 0) and string.format("%d g/voucher", v) or "Off (No Limit)"
                    pcall(AddMenuItem, lbl, function()
                        self.savedVars.maxGoldPerVoucher = v
                        self:SyncSettingsDrawer()
                        self:RenderList()
                    end)
                end
                pcall(ShowMenu, ui.maxGpvBtn)
            else
                local cur = self:GetMaxGoldPerVoucher()
                local nxt = KoSAlchemist.MAX_GPV_PRESETS[1]
                for idx, v in ipairs(KoSAlchemist.MAX_GPV_PRESETS) do
                    if v == cur then nxt = KoSAlchemist.MAX_GPV_PRESETS[(idx % #KoSAlchemist.MAX_GPV_PRESETS) + 1] break end
                end
                self.savedVars.maxGoldPerVoucher = nxt
                self:SyncSettingsDrawer()
                self:RenderList()
            end
        end)
    end
    if ui.herbRulesBtn then
        SetTooltipText(ui.herbRulesBtn, "Banned & Pinned Herbs", "View, unpin, or unban herbs currently pinned or banned from alchemy solvers.")
        ui.herbRulesBtn:SetHandler("OnClicked", function()
            self:ShowHerbRulesMenu(ui.herbRulesBtn)
        end)
    end
    if ui.autoDailyBtn then
        SetTooltipText(ui.autoDailyBtn, "Auto-Craft Daily Writ", "OPT-IN: When ON, opening an Alchemy table automatically crafts your first incomplete daily Alchemy writ (unless yielding to Lazy Writ Crafter).")
        ui.autoDailyBtn:SetHandler("OnClicked", function()
            if self.savedVars then
                self.savedVars.autoCraftDailyWrit = (self.savedVars.autoCraftDailyWrit ~= true)
                self:SyncSettingsDrawer()
            end
        end)
    end
    if ui.settingsCloseBtn and ui.drawer then
        SetTooltipText(ui.settingsCloseBtn, "Close Settings", "Hide the Settings panel and return to the recipe list.")
        ui.settingsCloseBtn:SetHandler("OnClicked", function()
            ui.drawer:SetHidden(true)
            if self.state.selectedEntry and (not ui.customDrawer or ui.customDrawer:IsHidden()) and (not ui.shopDrawer or ui.shopDrawer:IsHidden()) then
                ShowIdCard(ui.window, self.state.selectedEntry)
            end
        end)
    end
    if ui.yieldWritBtn then
        ui.yieldWritBtn:SetHandler("OnClicked", function()
            if self.savedVars then
                self.savedVars.yieldToWritAddons = (self.savedVars.yieldToWritAddons == false)
                self:SyncSettingsDrawer()
            end
        end)
    end
    if ui.bankPullBtn then
        SetTooltipText(ui.bankPullBtn, "Bank Auto-Pull for Daily Writs", "OPT-IN: When ON, opening your bank automatically withdraws pre-crafted potions or poisons needed by active daily Alchemy writs.")
        ui.bankPullBtn:SetHandler("OnClicked", function()
            if self.savedVars then
                self.savedVars.autoBankPullWrits = (self.savedVars.autoBankPullWrits ~= true)
                self:SyncSettingsDrawer()
                EmitChat("[KoS Bank] Auto-pull writ potions/poisons from bank: " .. (self.savedVars.autoBankPullWrits and "ON." or "OFF."))
            end
        end)
    end
    if ui.autoCursorBtn then
        SetTooltipText(ui.autoCursorBtn, "Auto Cursor After Turn-In", "OFF by default so right-click and normal camera controls never get stuck in ESO cursor mode after turning in a writ. Turn ON only if you want the cursor forced back on after each turn-in.")
        ui.autoCursorBtn:SetHandler("OnClicked", function()
            if self.savedVars then
                self.savedVars.autoRestoreCursor = (self.savedVars.autoRestoreCursor ~= true)
                if not self.savedVars.autoRestoreCursor then
                    self.state.cursorRestoreToken = (self.state.cursorRestoreToken or 0) + 1
                    self.state.addonOpenedCursor = false
                end
                self:SyncSettingsDrawer()
            end
        end)
    end
    if ui.lockBarBtn then
        ui.lockBarBtn:SetHandler("OnClicked", function()
            if not self.savedVars then return end
            local nextLock = not (self.savedVars.turnInLocked == true)
            self:SetTurnInBarLocked(nextLock)
            EmitChat("[KoS Clever Alchemy] Turn-In HUD drag " .. (nextLock and "locked." or "unlocked."))
        end)
    end
    if ui.dockModeBtn then
        ui.dockModeBtn:SetHandler("OnClicked", function()
            if type(ClearMenu) == "function" and type(AddMenuItem) == "function" and type(ShowMenu) == "function" then
                pcall(ClearMenu)
                for _, dm in ipairs(ID_CARD_DOCK_MODES) do
                    pcall(AddMenuItem, dm.label, function() self:SetIdCardDockMode(dm.id) end)
                end
                pcall(ShowMenu, ui.dockModeBtn)
            else
                local cur = self:GetIdCardDockMode()
                local nextMode = ID_CARD_DOCK_MODES[1].id
                for idx, dm in ipairs(ID_CARD_DOCK_MODES) do
                    if dm.id == cur then nextMode = ID_CARD_DOCK_MODES[(idx % #ID_CARD_DOCK_MODES) + 1].id break end
                end
                self:SetIdCardDockMode(nextMode)
            end
        end)
    end
    if ui.solventTierBtn then
        ui.solventTierBtn:SetHandler("OnClicked", function()
            if type(ClearMenu) == "function" and type(AddMenuItem) == "function" and type(ShowMenu) == "function" then
                pcall(ClearMenu)
                pcall(AddMenuItem, "Highest Usable Solvent", function() self:SetSolventTier("max") end)
                pcall(AddMenuItem, "Lowest Usable Solvent", function() self:SetSolventTier("min") end)
                pcall(ShowMenu, ui.solventTierBtn)
            else
                self:SetSolventTier(self:GetSolventTier() == "min" and "max" or "min")
            end
        end)
    end
    if ui.soundBtn then
        ui.soundBtn:SetHandler("OnClicked", function()
            if self.savedVars then
                self.savedVars.soundAlerts = (self.savedVars.soundAlerts == false)
                self:SyncSettingsDrawer()
            end
        end)
    end
    if ui.chatModeBtn then
        ui.chatModeBtn:SetHandler("OnClicked", function()
            if self.savedVars then
                self.savedVars.chatMode = (self.savedVars.chatMode == "minimal") and "full" or "minimal"
                self:SyncSettingsDrawer()
            end
        end)
    end
    if ui.shopBtn and ui.shopDrawer then
        ui.shopBtn:SetHandler("OnClicked", function()
            HideIdCard()
            if ui.drawer then ui.drawer:SetHidden(true) end
            if ui.customDrawer then ui.customDrawer:SetHidden(true) end
            ui.shopDrawer:SetHidden(false)
            if ui.shopDrawer.BringToTop then pcall(ui.shopDrawer.BringToTop, ui.shopDrawer) end
            self:RefreshShopDrawer()
        end)
    end
    if ui.shopCloseBtn and ui.shopDrawer then
        ui.shopCloseBtn:SetHandler("OnClicked", function()
            ui.shopDrawer:SetHidden(true)
            if self.state.selectedEntry then ShowIdCard(ui.window, self.state.selectedEntry) end
        end)
    end
    if ui.shopRefreshBtn then
        ui.shopRefreshBtn:SetHandler("OnClicked", function()
            self:RefreshShopDrawer()
        end)
    end
    if ui.shopPostChatBtn then
        ui.shopPostChatBtn:SetHandler("OnClicked", function()
            local _, _, chatParts, totalGold, missingCount = self:BuildShoppingList()
            if missingCount == 0 then
                EmitChat("[KoS Shop] Nothing missing for Saved recipes or active Writs!")
                return
            end
            local msg = "[KoS Need] " .. table.concat(chatParts, ", ") .. string.format(" (~%dg)", math.floor(totalGold + 0.5))
            if string.len(msg) > 250 then msg = string.sub(msg, 1, 247) .. "..." end
            if type(StartChatInput) == "function" then
                pcall(StartChatInput, msg)
            else
                EmitChat(msg)
            end
        end)
    end
    if ui.shopCopyHerbBtn then
        SetTooltipText(ui.shopCopyHerbBtn, "Copy Missing Herb for Guild Traders", "Cycles through missing herbs/solvents and opens chat pre-filled with the clean name so you can press Ctrl+C and paste it straight into a Guild Trader search.")
        ui.shopCopyHerbBtn:SetHandler("OnClicked", function()
            local items = self.state.lastMissingItems
            if not items or #items == 0 then
                self:RefreshShopDrawer()
                items = self.state.lastMissingItems
            end
            if not items or #items == 0 then
                EmitChat("[KoS Shop] Nothing missing right now!")
                return
            end
            local nextIdx = ((self.state.copyHerbIndex or 0) % #items) + 1
            self.state.copyHerbIndex = nextIdx
            local herb = items[nextIdx]
            if type(StartChatInput) == "function" then
                pcall(StartChatInput, herb)
            else
                EmitChat("[KoS Trader] " .. herb)
            end
            local peekIdx = (nextIdx % #items) + 1
            ui.shopCopyHerbBtn:SetText("Copy: " .. items[peekIdx])
        end)
    end
    if ui.writsPreCraftBtn then
        SetTooltipText(ui.writsPreCraftBtn, "Pre-Craft All Sealed Writs", "Queues and crafts the exact CP 150 solvent and reagents for every sealed Alchemy Master Writ in your bag.")
        ui.writsPreCraftBtn:SetHandler("OnClicked", function()
            self:StartPreCraftAllWrits()
        end)
    end
    if ui.writsOpenUnknownBtn then
        SetTooltipText(ui.writsOpenUnknownBtn, "Open Unknown Alchemy Writs", "Opens Unknown Alchemy Writ containers from your backpack one by one with a short delay. Click again to stop. Step away from any crafting table first.")
        ui.writsOpenUnknownBtn:SetHandler("OnClicked", function()
            self:ToggleAutoOpenUnknownWrits()
        end)
    end
    if ui.writsCapFilterBtn then
        SetTooltipText(ui.writsCapFilterBtn, "Hide Overpriced Writs", "When ON, hides sealed Master Writs that cost more gold per Writ Voucher than your Max g/v limit (set in Settings).")
        ui.writsCapFilterBtn:SetHandler("OnClicked", function()
            if self.savedVars then
                self.savedVars.writsCapOnly = (self.savedVars.writsCapOnly ~= true)
            end
            self.state.page = 1
            self:UpdateWritsBar()
            self:RenderList()
        end)
    end
    if ui.portEldenBtn then
        ui.portEldenBtn:SetHandler("OnClicked", function() self:PortToWritTurnIn("elden") end)
    end
    if ui.portMournholdBtn then
        ui.portMournholdBtn:SetHandler("OnClicked", function() self:PortToWritTurnIn("mournhold") end)
    end
    if ui.portWayrestBtn then
        ui.portWayrestBtn:SetHandler("OnClicked", function() self:PortToWritTurnIn("wayrest") end)
    end
    if ui.writEmptyShopBtn and ui.shopDrawer then
        SetTooltipText(ui.writEmptyShopBtn, "Shopping List", "View missing herbs and solvents across your Saved recipes and active Writs.")
        ui.writEmptyShopBtn:SetHandler("OnClicked", function()
            HideIdCard()
            if ui.drawer then ui.drawer:SetHidden(true) end
            if ui.customDrawer then ui.customDrawer:SetHidden(true) end
            ui.shopDrawer:SetHidden(false)
            if ui.shopDrawer.BringToTop then pcall(ui.shopDrawer.BringToTop, ui.shopDrawer) end
            self:RefreshShopDrawer()
        end)
    end
    if ui.writEmptyRefreshBtn then
        SetTooltipText(ui.writEmptyRefreshBtn, "Refresh Writs", "Re-scan your quest journal and bags for Daily and Master Alchemy Writs.")
        ui.writEmptyRefreshBtn:SetHandler("OnClicked", function()
            self:ScanActiveDailyWrits()
            self:ScanMasterWrits()
            self:RefreshStatus()
            self:RenderList()
        end)
    end
    if ui.writsTurnInToggleBtn then
        SetTooltipText(ui.writsTurnInToggleBtn, "Toggle Turn-In Overlay", "Shows or hides the floating Turn-In Bar with live Step 1 / Step 2 prompts whenever ready writs or an active Alchemy Master Writ quest exist.")
        ui.writsTurnInToggleBtn:SetHandler("OnClicked", function()
            if self.savedVars then
                self.savedVars.showTurnInOverlay = (self.savedVars.showTurnInOverlay == false)
            end
            self:UpdateWritsBar()
            self:UpdateWritTurnInOverlay()
        end)
    end
    local function OnTurnInBarRightClick(_, button)
        local rightBtn = MOUSE_BUTTON_INDEX_RIGHT or 2
        if button == rightBtn then
            self:ReleaseCursorMode(true)
        end
    end
    if ui.turnInOverlay then
        ui.turnInOverlay:SetHandler("OnMoveStop", function()
            if self.savedVars then
                self.savedVars.turnInX = ui.turnInOverlay:GetLeft()
                self.savedVars.turnInY = ui.turnInOverlay:GetTop()
            end
        end)
        ui.turnInOverlay:SetHandler("OnMouseUp", OnTurnInBarRightClick)
    end
    if ui.turnInActionBtn then
        if ui.turnInActionBtn.EnableMouseButton then
            pcall(ui.turnInActionBtn.EnableMouseButton, ui.turnInActionBtn, MOUSE_BUTTON_INDEX_RIGHT or 2, true)
        end
        SetTooltipText(ui.turnInActionBtn, "Turn In Next Master Writ", "Click to start next writ, then press E on Rolis Hlaalu or Faustina Curio. Right-click this bar (or type /kosalch cursor, or press your ESO cursor toggle key '.') to exit cursor mode. Drag the crimson bar on the left to move.")
        ui.turnInActionBtn:SetHandler("OnMouseUp", OnTurnInBarRightClick)
        ui.turnInActionBtn:SetHandler("OnClicked", function(_, button)
            local rightBtn = MOUSE_BUTTON_INDEX_RIGHT or 2
            if button == rightBtn then return end
            self:TurnInNextWrit()
        end)
    end
    if ui.mixerKindBtn then
        ui.mixerKindBtn:SetHandler("OnClicked", function()
            self.state.mixer.kind = (self.state.mixer.kind == "poison") and "potion" or "poison"
            self:ComputeMixerResults()
            self:SyncMixerUI()
            self.state.page = 1
            self:RefreshStatus()
            self:RenderList()
        end)
    end
    if ui.mixerClearBtn then
        ui.mixerClearBtn:SetHandler("OnClicked", function()
            self.state.mixer.traits = {}
            self.state.mixer.excluded = {}
            self.state.mixer.results = {}
            self:SyncMixerUI()
            self.state.page = 1
            self:RefreshStatus()
            self:RenderList()
        end)
    end
    if ui.customCombosBtn and ui.customDrawer then
        ui.customCombosBtn:SetHandler("OnClicked", function()
            HideIdCard()
            if ui.drawer then ui.drawer:SetHidden(true) end
            ui.customDrawer:SetHidden(false)
            if ui.customDrawer.BringToTop then pcall(ui.customDrawer.BringToTop, ui.customDrawer) end
            if self.state.selectedEntry and ui.customRecipeBox and (ui.customRecipeBox:GetText() or "") == "" then
                ui.customRecipeBox:SetText(self.state.selectedEntry.name)
            end
            if ui.customStatus then
                ui.customStatus:SetText("Add a validated 2 or 3 herb combo, or export/import.")
            end
        end)
    end
    if ui.customCloseBtn and ui.customDrawer then
        ui.customCloseBtn:SetHandler("OnClicked", function()
            ui.customDrawer:SetHidden(true)
            if self.state.selectedEntry then ShowIdCard(ui.window, self.state.selectedEntry) end
        end)
    end
    if ui.customUseSelectedBtn then
        ui.customUseSelectedBtn:SetHandler("OnClicked", function()
            local sel = self.state.selectedEntry
            if sel and ui.customRecipeBox then
                ui.customRecipeBox:SetText(sel.name)
                if ui.customStatus then ui.customStatus:SetText("Selected: " .. sel.name) end
            elseif ui.customStatus then
                ui.customStatus:SetText("|cFFAD42Pick a recipe row first.|r")
            end
        end)
    end
    if ui.customAddBtn then
        ui.customAddBtn:SetHandler("OnClicked", function()
            local rName = ui.customRecipeBox and ui.customRecipeBox:GetText() or ""
            local cStr = ui.customComboBox and ui.customComboBox:GetText() or ""
            local ok, info = self:AddCustomCombo(rName, cStr)
            if ui.customStatus then
                ui.customStatus:SetText(ok and ("|c5CE07AAdded to " .. info .. ".|r") or ("|cE06666" .. tostring(info) .. "|r"))
            end
            if ok then
                if ui.customComboBox then ui.customComboBox:SetText("") end
                self:RenderList()
                self:UpdateSelectedLabel()
            end
        end)
    end
    if ui.customExportBtn then
        ui.customExportBtn:SetHandler("OnClicked", function()
            local text = self:ExportCustomCombosText()
            if ui.customBulkBox then
                ui.customBulkBox:SetText(text)
                if ui.customBulkBox.TakeFocus then pcall(ui.customBulkBox.TakeFocus, ui.customBulkBox) end
                if ui.customBulkBox.SelectAll then pcall(ui.customBulkBox.SelectAll, ui.customBulkBox) end
            end
            if ui.customStatus then
                ui.customStatus:SetText(text ~= "" and "|c5CE07AExported! Press Ctrl+C to copy.|r" or "|c9E957ENo custom combos saved yet.|r")
            end
        end)
    end
    if ui.customImportBtn then
        ui.customImportBtn:SetHandler("OnClicked", function()
            local raw = ui.customBulkBox and ui.customBulkBox:GetText() or ""
            if raw == "" then
                if ui.customStatus then ui.customStatus:SetText("|cFFAD42Paste combos first: Recipe = Herb + Herb ; ...|r") end
                return
            end
            local imported, failed = self:ImportCustomCombosText(raw)
            if ui.customStatus then
                ui.customStatus:SetText(string.format("|c5CE07AImported %d|r, skipped %d.", imported, failed))
            end
        end)
    end
    if ui.customClearBtn then
        ui.customClearBtn:SetHandler("OnClicked", function()
            if not self.savedVars then return end
            if not self:ConfirmSpend("clearcustom", "Removes all custom combos you added.") then
                if ui.customStatus then ui.customStatus:SetText("|cFFAD42Click Clear All again to remove custom combos.|r") end
                return
            end
            self.savedVars.customCombos = {}
            self:Invalidate()
            self:RenderList()
            self:UpdateSelectedLabel()
            if ui.customStatus then ui.customStatus:SetText("|c5CE07ACleared all custom combos.|r") end
        end)
    end
    if ui.restockMinBtn then
        ui.restockMinBtn:SetHandler("OnClicked", function()
            if not self.savedVars then return end
            local cur = tonumber(self.savedVars.restockMin) or DEFAULT_RESTOCK_MIN
            local nextVal = RESTOCK_MIN_PRESETS[1]
            for idx, v in ipairs(RESTOCK_MIN_PRESETS) do
                if v == cur then nextVal = RESTOCK_MIN_PRESETS[(idx % #RESTOCK_MIN_PRESETS) + 1] break end
            end
            self.savedVars.restockMin = nextVal
            if (tonumber(self.savedVars.restockMax) or DEFAULT_RESTOCK_MAX) < nextVal then
                self.savedVars.restockMax = nextVal
                self.savedVars.restockTarget = nextVal
            end
            self:SyncSettingsDrawer()
        end)
    end
    if ui.restockMaxBtn then
        ui.restockMaxBtn:SetHandler("OnClicked", function()
            if not self.savedVars then return end
            local cur = tonumber(self.savedVars.restockMax) or DEFAULT_RESTOCK_MAX
            local nextVal = RESTOCK_MAX_PRESETS[1]
            for idx, v in ipairs(RESTOCK_MAX_PRESETS) do
                if v == cur then nextVal = RESTOCK_MAX_PRESETS[(idx % #RESTOCK_MAX_PRESETS) + 1] break end
            end
            self.savedVars.restockMax = nextVal
            self.savedVars.restockTarget = nextVal
            if (tonumber(self.savedVars.restockMin) or DEFAULT_RESTOCK_MIN) > nextVal then
                self.savedVars.restockMin = nextVal
            end
            self:SyncSettingsDrawer()
        end)
    end
    if ui.clearFavsBtn then
        ui.clearFavsBtn:SetHandler("OnClicked", function()
            if self.savedVars then
                self.savedVars.favorites = {}
                self:Invalidate()
                self:RefreshStatus()
                self:RenderList()
            end
        end)
    end
    if ui.scaleBtn then
        ui.scaleBtn:SetHandler("OnClicked", function()
            if not self.savedVars then return end
            local cur = tonumber(self.savedVars.uiScale) or DEFAULT_UI_SCALE
            local nextVal = UI_SCALE_PRESETS[1]
            for idx, v in ipairs(UI_SCALE_PRESETS) do
                if math.abs(v - cur) < 0.02 then
                    nextVal = UI_SCALE_PRESETS[(idx % #UI_SCALE_PRESETS) + 1]
                    break
                end
            end
            self.savedVars.uiScale = nextVal
            self:RestoreWindowPosition()
            self:SyncSettingsDrawer()
        end)
    end
    if ui.barScaleBtn then
        ui.barScaleBtn:SetHandler("OnClicked", function()
            if not self.savedVars then return end
            local cur = tonumber(self.savedVars.turnInScale) or DEFAULT_BAR_SCALE
            local nextVal = BAR_SCALE_PRESETS[1]
            for idx, v in ipairs(BAR_SCALE_PRESETS) do
                if math.abs(v - cur) < 0.02 then
                    nextVal = BAR_SCALE_PRESETS[(idx % #BAR_SCALE_PRESETS) + 1]
                    break
                end
            end
            self:ApplyTurnInBarScale(nextVal)
            self:SyncSettingsDrawer()
        end)
    end
    if ui.scaleResetBtn then
        ui.scaleResetBtn:SetHandler("OnClicked", function()
            if not self.savedVars then return end
            self:ResetLayoutAndHud()
        end)
    end
    if ui.clearQueueBtn then
        ui.clearQueueBtn:SetHandler("OnClicked", function()
            self:ClearQueue()
        end)
    end
    if ui.closeBtn then
        ui.closeBtn:SetHandler("OnClicked", function()
            CleanupWindowDrawers(ui)
            local win = ui.window or SafeGetControl("KoSAlchemistWindow")
            if win then
                if SCENE_MANAGER and SCENE_MANAGER.HideTopLevel and self.state.topLevelRegistered then
                    SCENE_MANAGER:HideTopLevel(win)
                else
                    win:SetHidden(true)
                end
            end
        end)
    end
    if ui.catalogBtn then
        ui.catalogBtn:SetHandler("OnClicked", function()
            self.state.viewMode = "catalog"
            self.state.showCatalog = true
            self.state.favoritesOnly = false
            self.state.recentOnly = false
            self.state.craftableOnly = false
            self.state.page = 1
            if ui.craftableBtn then ui.craftableBtn:SetText("Ready Only") end
            if ui.presetBtn then ui.presetBtn:SetText((ROLE_PRESETS[self.state.presetIndex] or ROLE_PRESETS[1]).label) end
            self:ApplyWindowLayout()
            self:RefreshStatus()
        end)
    end
    if ui.favsBtn then
        ui.favsBtn:SetHandler("OnClicked", function()
            self.state.viewMode = "catalog"
            self.state.showCatalog = false
            self.state.favoritesOnly = true
            self.state.recentOnly = false
            self.state.page = 1
            if ui.presetBtn then
                local tf = self.state.activeTagFilter or "all"
                ui.presetBtn:SetText(tf == "all" and "Tag: All" or ("Tag: " .. tf))
            end
            self:ApplyWindowLayout()
            self:RefreshStatus()
        end)
    end
    if ui.recentBtn then
        ui.recentBtn:SetHandler("OnClicked", function()
            self.state.viewMode = "catalog"
            self.state.showCatalog = false
            self.state.favoritesOnly = false
            self.state.recentOnly = true
            self.state.page = 1
            self:ApplyWindowLayout()
            self:RefreshStatus()
        end)
    end
    if ui.allU51Btn then
        SetTooltipText(ui.allU51Btn, "Curated (94) vs All Combos (888)", "Switch between 94 popular ready-to-pick recipes and all 888 valid combinations (444 potions + 444 poisons) in ESO Update 51.")
        ui.allU51Btn:SetHandler("OnClicked", function()
            self.state.viewMode = "catalog"
            self.state.showAllU51 = not (self.state.showAllU51 == true)
            if self.savedVars then self.savedVars.showAllU51 = self.state.showAllU51 end
            self.state.page = 1
            self:Invalidate()
            self:ApplyWindowLayout()
            self:RefreshStatus()
        end)
    end
    if ui.craftableBtn then
        ui.craftableBtn:SetHandler("OnClicked", function()
            self.state.viewMode = "catalog"
            self.state.craftableOnly = not self.state.craftableOnly
            ui.craftableBtn:SetText("Ready Only")
            self.state.page = 1
            self:ApplyWindowLayout()
            self:RefreshStatus()
        end)
    end
    if ui.kindBtn then
        ui.kindBtn:SetHandler("OnClicked", function()
            local function SetKind(k, lbl)
                self.state.viewMode = "catalog"
                self.state.kindFilter = k
                ui.kindBtn:SetText(lbl)
                self.state.page = 1
                self:ApplyWindowLayout()
                self:RefreshStatus()
            end
            if type(ClearMenu) == "function" and type(AddMenuItem) == "function" and type(ShowMenu) == "function" then
                pcall(ClearMenu)
                pcall(AddMenuItem, "All Types", function() SetKind("all", "All Types") end)
                pcall(AddMenuItem, "Potions Only", function() SetKind("potion", "Potions") end)
                pcall(AddMenuItem, "Poisons Only", function() SetKind("poison", "Poisons") end)
                pcall(ShowMenu, ui.kindBtn)
            else
                if self.state.kindFilter == "all" then SetKind("potion", "Potions")
                elseif self.state.kindFilter == "potion" then SetKind("poison", "Poisons")
                else SetKind("all", "All Types") end
            end
        end)
    end
    if ui.presetBtn then
        ui.presetBtn:SetHandler("OnClicked", function()
            if self.state.favoritesOnly then
                if type(ClearMenu) == "function" and type(AddMenuItem) == "function" and type(ShowMenu) == "function" then
                    pcall(ClearMenu)
                    pcall(AddMenuItem, "Tag: All", function()
                        self.state.activeTagFilter = "all"
                        ui.presetBtn:SetText("Tag: All")
                        self.state.page = 1
                        self:ApplyWindowLayout()
                        self:RefreshStatus()
                    end)
                    for _, tagName in ipairs(self:GetAvailableRecipeTags()) do
                        pcall(AddMenuItem, "Tag: " .. tagName, function()
                            self.state.activeTagFilter = tagName
                            ui.presetBtn:SetText("Tag: " .. tagName)
                            self.state.page = 1
                            self:ApplyWindowLayout()
                            self:RefreshStatus()
                        end)
                    end
                    pcall(ShowMenu, ui.presetBtn)
                    return
                end
            end
            if type(ClearMenu) == "function" and type(AddMenuItem) == "function" and type(ShowMenu) == "function" then
                pcall(ClearMenu)
                for idx, p in ipairs(ROLE_PRESETS) do
                    pcall(AddMenuItem, p.label, function()
                        self.state.viewMode = "catalog"
                        self.state.presetIndex = idx
                        ui.presetBtn:SetText(p.label)
                        self.state.page = 1
                        self:ApplyWindowLayout()
                        self:RefreshStatus()
                    end)
                end
                pcall(ShowMenu, ui.presetBtn)
            else
                self.state.viewMode = "catalog"
                self.state.presetIndex = (self.state.presetIndex % #ROLE_PRESETS) + 1
                ui.presetBtn:SetText(ROLE_PRESETS[self.state.presetIndex].label)
                self.state.page = 1
                self:ApplyWindowLayout()
                self:RefreshStatus()
            end
        end)
    end
    if ui.comboModeBtn then
        ui.comboModeBtn:SetHandler("OnClicked", function()
            if type(ClearMenu) == "function" and type(AddMenuItem) == "function" and type(ShowMenu) == "function" then
                pcall(ClearMenu)
                for _, cm in ipairs(COMBO_MODES) do
                    pcall(AddMenuItem, cm.label, function()
                        if self.savedVars then
                            self.savedVars.comboMode = cm.id
                            self.savedVars.scarcityMode = (cm.id == "scarcity")
                        end
                        self:Invalidate()
                        self:SyncSettingsDrawer()
                        self:RefreshStatus()
                        self:RenderList()
                        self:UpdateSelectedLabel()
                    end)
                end
                pcall(ShowMenu, ui.comboModeBtn)
            else
                self:CycleComboMode()
            end
        end)
    end
    if ui.learnBtn then
        ui.learnBtn:SetHandler("OnClicked", function()
            self.state.viewMode = (self.state.viewMode == "learn") and "catalog" or "learn"
            self.state.page = 1
            HideIdCard()
            self:ApplyWindowLayout()
            self:RefreshStatus()
        end)
    end
    if ui.writsBtn then
        ui.writsBtn:SetHandler("OnClicked", function()
            HideIdCard()
            local nextMode = (self.state.viewMode == "writs") and "catalog" or "writs"
            -- Run Daily & Master Writ scans synchronously BEFORE RenderList() so 1-click always populates
            if nextMode == "writs" then
                self:ScanActiveDailyWrits()
                self:ScanMasterWrits()
            end
            self.state.viewMode = nextMode
            self.state.page = 1
            self:ApplyWindowLayout()
            self:RefreshStatus()
        end)
    end
    if ui.mixBtn then
        ui.mixBtn:SetHandler("OnClicked", function()
            HideIdCard()
            local nextMode = (self.state.viewMode == "mixer") and "catalog" or "mixer"
            self.state.viewMode = nextMode
            self.state.page = 1
            if nextMode == "mixer" then
                self:ComputeMixerResults()
            end
            self:ApplyWindowLayout()
            self:RefreshStatus()
        end)
    end
    if ui.clearBtn then
        ui.clearBtn:SetHandler("OnClicked", function() self:ClearStation() end)
    end
    if ui.restockBtn then
        ui.restockBtn:SetHandler("OnClicked", function()
            self:RestockSelectedOrFavorites()
        end)
    end
    if ui.queueAddBtn then
        ui.queueAddBtn:SetHandler("OnClicked", function() self:QueueSelected() end)
    end
    if ui.prevBtn then
        ui.prevBtn:SetHandler("OnClicked", function()
            self.state.page = math.max(1, self.state.page - 1)
            self:RenderList()
        end)
    end
    if ui.nextBtn then
        ui.nextBtn:SetHandler("OnClicked", function()
            self.state.page = self.state.page + 1
            self:RenderList()
        end)
    end
    if ui.batch1Btn then
        ui.batch1Btn:SetHandler("OnClicked", function() self:SetBatchSize(1) end)
    end
    if ui.batch10Btn then
        ui.batch10Btn:SetHandler("OnClicked", function() self:SetBatchSize(10) end)
    end
    if ui.batch25Btn then
        ui.batch25Btn:SetHandler("OnClicked", function() self:SetBatchSize(25) end)
    end
    if ui.searchBox then
        local function SyncSearchPlaceholder(hasFocus)
            if not ui.searchPlaceholder then return end
            local txt = (ui.searchBox.GetText and ui.searchBox:GetText()) or ""
            ui.searchPlaceholder:SetHidden(hasFocus == true or txt ~= "")
        end
        SyncSearchPlaceholder(false)
        ui.searchBox:SetHandler("OnFocusGained", function()
            SyncSearchPlaceholder(true)
        end)
        ui.searchBox:SetHandler("OnFocusLost", function()
            SyncSearchPlaceholder(false)
        end)
        ui.searchBox:SetHandler("OnTextChanged", function()
            SyncSearchPlaceholder(ui.searchBox:HasFocus())
            HideIdCard()
            self.state.viewMode = "catalog"
            self.state.page = 1
            self:ApplyWindowLayout()
            self:RefreshStatus()
        end)
    end
    if ui.craftBtn then
        ui.craftBtn:SetHandler("OnClicked", function()
            local q = self.state.craftQueue or self.state.queue or {}
            if #q > 0 then
                self:StartQueuedCrafting()
            else
                local target = self.state.selectedRecipe or self.state.selectedEntry
                self:CraftRecipe(target, self.state.batchSize, target and target.forceTwoReag)
            end
        end)
    end

    AttachTooltip(ui.scanBtn, "Refresh Bags", "Re-scan your bags and craft bag to update ingredient counts.")
    AttachTooltip(ui.learnAllBtn, "Learn Missing Traits", "Stand at an Alchemy Table, then click twice to confirm. Crafts each ready herb pair once to unlock unknown traits.")
    AttachTooltip(ui.levelBtn, "Auto-Level 1-50", "Crafts your cheapest herb pairs to level Alchemy. Asks before it starts and skips expensive herbs.")
    AttachTooltip(ui.settingsBtn, "Settings", "Open options for UI scale, auto-open, restock targets, and combo rules.")
    AttachTooltip(ui.closeBtn, "Close", "Hide this window. Press your keybind or type /kosalch to reopen.")
    AttachTooltip(ui.autoOpenBtn, "Auto-Open at Station", "Automatically opens this helper when you use an Alchemy Table.")
    AttachTooltip(ui.savePosBtn, "Remember Position", "Saves where you drag or resize this window between sessions.")
    AttachTooltip(ui.lockBarBtn, "Lock Turn-In HUD Drag", "Locks or unlocks dragging the floating Master Writ Turn-In Bar.")
    AttachTooltip(ui.dockModeBtn, "Info Card Position", "Switch the recipe info card between Bottom strip, Left side panel, or Hidden.")
    AttachTooltip(ui.solventTierBtn, "Solvent Tier", "Choose Highest or Lowest usable solvent for normal crafting. Writs always use the exact required solvent.")
    AttachTooltip(ui.soundBtn, "Sound Alerts", "Toggle chimes for milestones and completed Restock or Learn Traits runs.")
    AttachTooltip(ui.chatModeBtn, "Chat Output", "Full shows progress updates. Minimal keeps only errors, warnings, and summaries.")
    AttachTooltip(ui.customCombosBtn, "Custom Combos", "Open the panel to add, export, import, or clear your own validated herb combos.")
    AttachTooltip(ui.shopBtn, "Shopping List", "View missing herbs and solvents across your Saved recipes and active Writs, with estimated cost and Post to Chat.")
    AttachTooltip(ui.restockMinBtn, "Restock Minimum", "Restock refills a saved recipe once you have fewer than this.")
    AttachTooltip(ui.restockMaxBtn, "Restock Goal", "Restock crafts until a saved recipe reaches this amount.")
    AttachTooltip(ui.scaleBtn, "Window UI Scale", "Click to cycle the main window and Info Card size from 70% up to 150%.")
    AttachTooltip(ui.barScaleBtn, "Turn-In HUD Scale", "Click to cycle the floating Master Writ Turn-In Bar size from 75% up to 150%.")
    AttachTooltip(ui.scaleResetBtn, "Reset Layout & HUD", "Return both the main window and Turn-In HUD bar to default size, scale (100%), and position.")
    AttachTooltip(ui.clearFavsBtn, "Clear Saved", "Removes all bookmarked recipes from your Saved tab.")
    AttachTooltip(ui.clearQueueBtn, "Clear Queue", "Empties the waiting craft list.")
    AttachTooltip(ui.catalogBtn, "All Recipes", "Show every potion and poison recipe (including saved custom mixes).")
    AttachTooltip(ui.favsBtn, "Saved Recipes", "Show only the recipes you clicked Save on.")
    AttachTooltip(ui.recentBtn, "Recent Crafted", "Show your last 8 crafted recipes for fast re-crafting.")
    AttachTooltip(ui.craftableBtn, "Ready Only", "Hide recipes you are missing ingredients or solvents for.")
    AttachTooltip(ui.kindBtn, "Potion / Poison Filter", "Switch between All Types, Potions only, or Poisons only.")
    AttachTooltip(ui.presetBtn, "Role Filter", "Filter recipes recommended for Healer, Support, DPS, PvP, or Writs.")
    AttachTooltip(ui.comboModeBtn, "Herb Picking Rule", "Save Rare protects expensive herbs • Most Stock burns your biggest stacks • Cheapest picks lowest live gold cost.")
    AttachTooltip(ui.priceSourceLabel, "Automatic Live Pricing", "Pulls prices automatically in order: Tamriel Trade Centre (TTC) -> MasterMerchant (MM) -> Arkadius' Trade Tools (ATT) -> LibPrice -> built-in Economy Tier estimate (Tier Est.). No setup needed.")
    AttachTooltip(ui.learnBtn, "Unknown Traits", "Show which reagent traits you still need to discover.")
    AttachTooltip(ui.writsBtn, "Alchemy Writs", "Show your active Daily and Master Alchemy Writs for 1-click crafting.")
    AttachTooltip(ui.mixBtn, "Trait Mixer", "Pick up to 3 traits to solve matching 2- or 3-herb combos and save custom recipes.")
    AttachTooltip(ui.prevBtn, "Previous Page", "Go to the previous page of recipes.")
    AttachTooltip(ui.nextBtn, "Next Page", "Go to the next page of recipes.")
    AttachTooltip(ui.clearBtn, "Clear", "Clear the current recipe and empty the crafting slots.")
    AttachTooltip(ui.restockBtn, "Restock", "Auto-craft your selected recipe (or saved recipes) up to your Restock Goal.")
    AttachTooltip(ui.queueAddBtn, "Add to Queue", "Queue the selected recipe and batch size so you can craft multiple items in a row.")
    AttachTooltip(ui.batch1Btn, "Craft 1 Time", "Run 1 craft (makes 4 potions or 16 poisons with full Chemistry passives).")
    AttachTooltip(ui.batch10Btn, "Craft 10 Times", "Run 10 crafts in a row.")
    AttachTooltip(ui.batch25Btn, "Craft 25 Times", "Run 25 crafts in a row.")
    AttachTooltip(ui.craftBtn, "Craft", "Starts crafting your loaded recipe (or runs everything in your Queue).")

    self:HighlightBatchButtons()
    self:HighlightViewTabs()
    self:UpdateQueueButton()
end

function KoSAlchemist:GetFavoriteLowStockWarning()
    local favs = (self.savedVars and self.savedVars.favorites) or {}
    local seen = {}
    local lowList = {}
    for _, entry in ipairs(U51_CATALOG) do
        if favs[entry.name] == true then
            local _, _, slotList = self:ResolveBestCombo(entry, false)
            for _, item in ipairs(slotList) do
                local key = CleanEsoItemName(item.name)
                local amt = item.amt or 0
                if amt < LOW_STOCK_THRESHOLD and not seen[key] then
                    seen[key] = true
                    lowList[#lowList + 1] = string.format("%s (%d)", item.name, amt)
                end
            end
        end
    end
    if #lowList == 0 then return "" end
    local shown = {}
    for i = 1, math.min(2, #lowList) do shown[#shown + 1] = lowList[i] end
    local extra = (#lowList > 2) and string.format(" +%d", #lowList - 2) or ""
    return " • |cFF9933LOW: " .. table.concat(shown, ", ") .. extra .. "|r"
end

function KoSAlchemist:RefreshStatus()
    local ui = self.state.ui; if not ui.statusBar then return end
    if self.state.statusBanner and self.state.statusBanner ~= "" then
        ui.statusBar:SetText("|cE0B229[KoS Clever Alchemy]|r " .. tostring(self.state.statusBanner))
        return
    end
    local catalog = self:GetCatalogEntries(ui.searchBox and ui.searchBox:GetText() or "")
    local readyCount = 0
    for _, e in ipairs(catalog) do
        if e.canCraft then readyCount = readyCount + 1 end
    end
    local preset = ROLE_PRESETS[self.state.presetIndex] or ROLE_PRESETS[1]
    local dailyDone, dailyTodo = 0, 0
    for _, dw in ipairs(self.state.dailyWrits or {}) do
        if dw.isComplete then dailyDone = dailyDone + 1 else dailyTodo = dailyTodo + 1 end
    end
    local sealedCount, totalVouchers = 0, 0
    for _, mw in ipairs(self.state.writSummary or {}) do
        sealedCount = sealedCount + 1
        if type(mw.vouchers) == "number" and mw.vouchers > 0 then
            totalVouchers = totalVouchers + mw.vouchers
        end
    end
    local writCount = #(self.state.dailyWrits or {}) + sealedCount
    local mode
    if self.state.viewMode == "learn" then
        mode = "Unknown Traits"
    elseif self.state.viewMode == "mixer" then
        local mCount = (self.state.mixer and #self.state.mixer.results) or 0
        mode = string.format("Trait Mixer (%d matches)", mCount)
    elseif self.state.viewMode == "writs" then
        local vSuffix = (totalVouchers > 0) and string.format(" • %dv", totalVouchers) or ""
        if dailyDone > 0 then
            mode = string.format("Writs (%d Ready • %d To Craft%s)", dailyDone, dailyTodo + sealedCount, vSuffix)
        else
            mode = string.format("Writs (%d%s)", writCount, vSuffix)
        end
    elseif self.state.recentOnly then
        mode = "Recent"
    else
        mode = (self.state.favoritesOnly and "Saved" or preset.label)
    end
    if self.state.showAllU51 and self.state.viewMode ~= "learn" and self.state.viewMode ~= "writs" and self.state.viewMode ~= "mixer" then mode = mode .. " • All 888" end
    if self.state.craftableOnly then mode = mode .. " • Ready Only" end
    local inStation = IsAtAlchemyStation()
    local potSol, poiSol = 0, 0
    for _, info in pairs(self.state.solventSlots or {}) do
        if info.category == "potion_solvent" then potSol = potSol + (info.totalStack or info.stack or 0)
        elseif info.category == "poison_solvent" then poiSol = poiSol + (info.totalStack or info.stack or 0) end
    end
    local lowWarn = self:GetFavoriteLowStockWarning()
    ui.statusBar:SetText(string.format("%s (%s) • |c5CE07ACan Make: %d/%d|r • Alchemy %d • Solvents: %d (Pot %d / Poi %d)%s", mode, inStation and "At Table" or "Browsing", readyCount, #catalog, self.state.alchemyRank or 1, self.state.solventCount, potSol, poiSol, lowWarn))
end

function KoSAlchemist:AutoQueueMasterWrits(notifyIfAdded)
    local info = self:GetReadySealedWrits()
    local prevSealed = self.state.lastSealedWritCount
    local curSealed = info.totalSealed or 0
    self.state.lastSealedWritCount = curSealed
    self.state.autoWritQueue = info.toCraft or {}
    if notifyIfAdded and type(prevSealed) == "number" and curSealed > prevSealed then
        local added = curSealed - prevSealed
        local readyCount = #info.ready
        local craftCount = #info.toCraft
        EmitChat(string.format("[KoS Writs] Queued %d new Master Alchemy Writ(s) (%d to pre-craft, %d ready to turn in).", added, craftCount, readyCount), true)
    end
    return info
end

function KoSAlchemist:ScheduleBagRefresh()
    if self.state.refreshPending then return end
    if type(zo_callLater) ~= "function" then
        self:ScanInventory()
        self:AutoQueueMasterWrits(true)
        self:UpdateWritsBar()
        self:UpdateWritTurnInOverlay()
        self:RefreshStatus()
        self:RenderList()
        self:UpdateSelectedLabel()
        return
    end
    self.state.refreshPending = true
    zo_callLater(function()
        self.state.refreshPending = false
        local win = rawget(_G, "KoSAlchemistWindow") or SafeGetControl("KoSAlchemistWindow")
        local isOpen = (win ~= nil and not win:IsHidden())
        if isOpen or IsAtAlchemyStation() then
            self:ScanInventory()
            local info = self:AutoQueueMasterWrits(true)
            self:UpdateWritsBar(info)
            self:UpdateWritTurnInOverlay(info)
            if isOpen then
                self:RefreshStatus()
                self:RenderList()
                self:UpdateSelectedLabel()
            end
        else
            -- Lightweight refresh while window is closed: only update sealed writs & turn-in overlay
            self:ScanMasterWrits()
            self:UpdateWritTurnInOverlay()
        end
    end, BAG_REFRESH_DEBOUNCE_MS)
end

local function OnInventorySlotUpdate(_, bagId, slotIndex)
    if bagId == BAG_BACKPACK or bagId == BAG_VIRTUAL or bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK then
        KoSAlchemist:ScheduleBagRefresh()
    end
end

local function IsWritTurnInNpc()
    if type(GetUnitName) ~= "function" then return false end
    local rawName = GetUnitName("interact")
    if not rawName or rawName == "" then return false end
    local name = CleanEsoItemName(rawName)
    return string.find(name, "rolis hlaalu", 1, true) ~= nil or string.find(name, "faustina curio", 1, true) ~= nil
end

local function OnQuestOffered()
    local now = GetNowMs()
    local turnIn = KoSAlchemist.state.pendingWritTurnIn
    if turnIn and turnIn.active and now <= (turnIn.expiresMs or 0) then
        if type(AcceptOfferedQuest) == "function" then
            AcceptOfferedQuest()
        end
        if type(zo_callLater) == "function" then
            zo_callLater(function()
                KoSAlchemist:ScanActiveDailyWrits()
                KoSAlchemist:UpdateWritTurnInOverlay()
                KoSAlchemist:ExitCursorModeForInteract()
            end, 150)
        else
            KoSAlchemist:ExitCursorModeForInteract()
        end
        return
    end
    if turnIn and turnIn.active and now > (turnIn.expiresMs or 0) then
        turnIn.active = false
    end

    local pending = KoSAlchemist.state.pendingWritOpen
    if not pending or not pending.active then return end
    pending.active = false
    -- Only the offer that follows our own click is accepted, never one from an NPC later on
    if now > (pending.expiresMs or 0) then return end
    local before = {}
    KoSAlchemist:ScanActiveDailyWrits()
    for _, w in ipairs(KoSAlchemist.state.dailyWrits) do before[(w.questIndex or 0) .. w.name] = true end
    if type(AcceptOfferedQuest) == "function" then
        AcceptOfferedQuest()
    end
    zo_callLater(function()
        KoSAlchemist:ScanInventory()
        KoSAlchemist:RefreshStatus()
        KoSAlchemist:RenderList()
        for _, w in ipairs(KoSAlchemist.state.dailyWrits) do
            if w.writType == "master_quest" and not w.isComplete and not before[(w.questIndex or 0) .. w.name] then
                KoSAlchemist:CraftWrit(w)
                return
            end
        end
    end, 600)
end

local function IsExcludedChatterOption(optText, optType)
    if CHATTER_START_SHOP ~= nil and optType == CHATTER_START_SHOP then return true end
    if CHATTER_GOODBYE ~= nil and optType == CHATTER_GOODBYE then return true end
    local lower = string.lower(tostring(optText or ""))
    if string.find(lower, "store", 1, true)
        or string.find(lower, "shop", 1, true)
        or string.find(lower, "wares", 1, true)
        or string.find(lower, "browse", 1, true)
        or string.find(lower, "buy", 1, true)
        or string.find(lower, "voucher", 1, true)
        or string.find(lower, "goodbye", 1, true)
        or string.find(lower, "never mind", 1, true)
        or string.find(lower, "leave", 1, true) then
        return true
    end
    return false
end

local function IsCompleteQuestChatterType(optType)
    if CHATTER_START_COMPLETE_QUEST ~= nil and optType == CHATTER_START_COMPLETE_QUEST then return true end
    if CHATTER_COMPLETE_QUEST ~= nil and optType == CHATTER_COMPLETE_QUEST then return true end
    return false
end

local function OnChatterBegin()
    if not IsWritTurnInNpc() then return end
    local turnIn = KoSAlchemist.state.pendingWritTurnIn
    local turnInActive = (turnIn and turnIn.active and GetNowMs() <= (turnIn.expiresMs or 0))
    local hasActiveMaster = KoSAlchemist:HasActiveAlchemyMasterWritQuest()
    if not turnInActive and not hasActiveMaster then return end
    if not turnInActive and KoSAlchemist:ShouldYieldToWritAddons() then return end
    if type(GetNumChatterOptions) ~= "function" or type(GetChatterOption) ~= "function" or type(SelectChatterOption) ~= "function" then return end
    local numOpts = GetNumChatterOptions()
    if type(numOpts) ~= "number" or numOpts < 1 then return end
    local chosen = nil
    -- Pass 1: exact ESO quest turn-in chatter types
    for i = 1, numOpts do
        local optText, optType = GetChatterOption(i)
        if not IsExcludedChatterOption(optText, optType) and IsCompleteQuestChatterType(optType) then
            chosen = i
            break
        end
    end
    -- Pass 2: important dialog flag (excluding talk/shop/goodbye) or explicit turn-in wording
    if not chosen then
        for i = 1, numOpts do
            local optText, optType, _, isImportant = GetChatterOption(i)
            if not IsExcludedChatterOption(optText, optType) then
                local isTalkOnly = (CHATTER_START_TALK ~= nil and optType == CHATTER_START_TALK)
                local lower = string.lower(tostring(optText or ""))
                local textMatch = string.find(lower, "masterful", 1, true)
                    or string.find(lower, "concoction", 1, true)
                    or string.find(lower, "complete", 1, true)
                    or string.find(lower, "turn in", 1, true)
                    or string.find(lower, "here is", 1, true)
                    or string.find(lower, "finished", 1, true)
                    or string.find(lower, "created", 1, true)
                    or string.find(lower, "deliver", 1, true)
                if (isImportant == true and not isTalkOnly) or textMatch then
                    chosen = i
                    break
                end
            end
        end
    end
    if chosen then
        SelectChatterOption(chosen)
    end
end

function KoSAlchemist:ReleaseCursorMode(force)
    local st = self.state
    if st then
        st.cursorRestoreToken = (st.cursorRestoreToken or 0) + 1
        st.addonOpenedCursor = false
    end
    if type(SetGameCameraUIMode) ~= "function" then return false end
    local uiActive = (type(IsGameCameraUIModeActive) ~= "function") or IsGameCameraUIModeActive()
    if not force and not uiActive then return false end
    SetGameCameraUIMode(false)
    return true
end

function KoSAlchemist:ExitCursorModeForInteract()
    if type(SetGameCameraUIMode) ~= "function" then return false end
    local uiActive = (type(IsGameCameraUIModeActive) ~= "function") or IsGameCameraUIModeActive()
    if not uiActive then return false end
    local win = (self.state.ui and self.state.ui.window) or SafeGetControl("KoSAlchemistWindow")
    if win and not win:IsHidden() then return false end
    if type(GetCraftingInteractionType) == "function" and CRAFTING_TYPE_INVALID ~= nil and GetCraftingInteractionType() ~= CRAFTING_TYPE_INVALID then
        return false
    end
    if SCENE_MANAGER and SCENE_MANAGER.IsShowing then
        if not (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")) then
            return false
        end
    end
    return self:ReleaseCursorMode(false)
end

function KoSAlchemist:RestoreCursorAfterWritTurnIn(expectedToken)
    local st = self.state
    if expectedToken ~= nil and st and expectedToken ~= (st.cursorRestoreToken or 0) then return false end
    if not (self.savedVars and self.savedVars.autoRestoreCursor == true) then return false end
    if type(IsUnitInCombat) == "function" and IsUnitInCombat("player") then return false end
    if IsAtAlchemyStation() then return false end
    if SCENE_MANAGER and SCENE_MANAGER.IsShowing then
        if not (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")) then
            return false
        end
    end
    local enabled = (not self.savedVars) or (self.savedVars.showTurnInOverlay ~= false)
    if not enabled then return false end
    local info = self:GetReadySealedWrits()
    if not info or #(info.ready or {}) <= 0 then return false end
    if type(SetGameCameraUIMode) == "function" then
        local uiActive = (type(IsGameCameraUIModeActive) == "function") and IsGameCameraUIModeActive()
        if not uiActive then
            if st then st.addonOpenedCursor = true end
            SetGameCameraUIMode(true)
            return true
        end
    end
    return false
end

local function OnQuestCompleteDialog()
    local turnIn = KoSAlchemist.state.pendingWritTurnIn
    local turnInActive = (turnIn and turnIn.active and GetNowMs() <= (turnIn.expiresMs or 0))
    local hasActiveMaster = KoSAlchemist:HasActiveAlchemyMasterWritQuest()
    if not turnInActive and not hasActiveMaster then return end
    if not turnInActive and KoSAlchemist:ShouldYieldToWritAddons() then return end
    KoSAlchemist.state.lastTurnInCompletedMs = GetNowMs()
    if type(CompleteQuest) == "function" then
        CompleteQuest()
    end
end

local function OnQuestRemoved(_, isCompleted, _, questName)
    local st = KoSAlchemist.state
    local turnIn = st.pendingWritTurnIn
    local wasTurnIn = (turnIn and turnIn.active) == true
    if turnIn then turnIn.active = false end
    local recentComplete = (type(st.lastTurnInCompletedMs) == "number") and ((GetNowMs() - st.lastTurnInCompletedMs) <= 3000)
    st.lastTurnInCompletedMs = nil
    local wasMasterAlch = (questName and st.alchemyQuestNames and st.alchemyQuestNames[questName] == "master_quest") == true
    local shouldRestoreCursor = (isCompleted == true) and (wasTurnIn or recentComplete or wasMasterAlch) and (KoSAlchemist.savedVars and KoSAlchemist.savedVars.autoRestoreCursor == true)
    local token = nil
    if shouldRestoreCursor then
        st.cursorRestoreToken = (st.cursorRestoreToken or 0) + 1
        token = st.cursorRestoreToken
    end
    if type(zo_callLater) == "function" then
        zo_callLater(function()
            KoSAlchemist:ScanInventory()
            KoSAlchemist:UpdateWritTurnInOverlay()
            local win = rawget(_G, "KoSAlchemistWindow") or SafeGetControl("KoSAlchemistWindow")
            if win and not win:IsHidden() then
                KoSAlchemist:RefreshStatus()
                KoSAlchemist:RenderList()
                if KoSAlchemist.state.viewMode == "writs" then KoSAlchemist:UpdateWritsBar() end
            end
            if shouldRestoreCursor then
                KoSAlchemist:RestoreCursorAfterWritTurnIn(token)
            end
        end, 200)
    else
        KoSAlchemist:ScanInventory()
        KoSAlchemist:UpdateWritTurnInOverlay()
        if shouldRestoreCursor then
            KoSAlchemist:RestoreCursorAfterWritTurnIn(token)
        end
    end
end

local function OnSkillPointsChanged()
    local al = KoSAlchemist.state.autoLevel
    if not al.pausedForSP then return end
    KoSAlchemist:DetectPassives()
    if (KoSAlchemist.state.solventProfRank or 1) >= (al.pausedMilestoneRank or 2) then
        if IsAtAlchemyStation() then
            al.autoResumeOnStation = false
            KoSAlchemist:StartAutoLevel()
        else
            al.autoResumeOnStation = true
            local curScene = (SCENE_MANAGER and SCENE_MANAGER.GetCurrentSceneName and SCENE_MANAGER:GetCurrentSceneName()) or ""
            if curScene == "skills" and SCENE_MANAGER.ShowBaseScene then
                pcall(SCENE_MANAGER.ShowBaseScene, SCENE_MANAGER)
            end
            local msg = "Solvent Proficiency upgraded! Press E on the Alchemy Table to auto-resume."
            PlayFeedbackSound("SKILL_GAINED")
            if (not KoSAlchemist.savedVars or KoSAlchemist.savedVars.soundAlerts ~= false) and type(ZO_Alert) == "function" and UI_ALERT_CATEGORY_ALERT and SOUNDS and SOUNDS.SKILL_GAINED then
                pcall(ZO_Alert, UI_ALERT_CATEGORY_ALERT, SOUNDS.SKILL_GAINED, msg)
            end
            EmitChat("[KoS Clever Alchemy] " .. msg)
            KoSAlchemist:SetStatusBanner(msg, 0)
        end
    end
end

local function OnCraftCompleted(_, craftSkill)
    if craftSkill ~= CRAFTING_TYPE_ALCHEMY then return end
    local st = KoSAlchemist.state
    if st.autoLevel.active then KoSAlchemist:QueueStep(st.autoLevel, "StepAutoLevel", CRAFT_CHAIN_DELAY_MS)
    elseif st.autoLearn.active then KoSAlchemist:QueueStep(st.autoLearn, "StepAutoLearn", CRAFT_CHAIN_DELAY_MS)
    elseif st.restock.active then KoSAlchemist:QueueStep(st.restock, "StepRestock", RESTOCK_COOLDOWN_MS)
    elseif st.preCraftWrits and st.preCraftWrits.active then KoSAlchemist:QueueStep(st.preCraftWrits, "StepPreCraftWrits", PRECRAFT_CHAIN_DELAY_MS)
    elseif st.queueRun.active then KoSAlchemist:QueueStep(st.queueRun, "StepQueuedCrafting", CRAFT_CHAIN_DELAY_MS) end
    KoSAlchemist:ScheduleBagRefresh()
end

local function OnCraftFailed(_, result)
    local st = KoSAlchemist.state
    if not (st.autoLevel.active or st.autoLearn.active or st.restock.active or (st.preCraftWrits and st.preCraftWrits.active) or st.queueRun.active) then return end
    local text = type(GetString) == "function" and GetString("SI_TRADESKILLRESULT", result) or ""
    KoSAlchemist:StopAllAutomation(text ~= "" and text or "The craft failed.")
end

-- Puts the first writ you can make into the station. Finished writs are left alone.
local function AutoLoadDailyWritIfActive()
    local st = KoSAlchemist.state
    if not IsAtAlchemyStation() or st.autoLevel.active or st.autoLearn.active or st.restock.active or st.queueRun.active then return end
    if KoSAlchemist:ShouldYieldToWritAddons() then return end
    local autoCraft = (KoSAlchemist.savedVars and KoSAlchemist.savedVars.autoCraftDailyWrit == true)
    for _, w in ipairs(st.dailyWrits or {}) do
        if w.writType == "daily" and not w.isComplete and not w.isMaterial then
            local plan = KoSAlchemist:SolveQuestWrit(w)
            if plan then
                if autoCraft and not (type(IsUnitInCombat) == "function" and IsUnitInCombat("player")) and not (type(IsPerformingCraftProcess) == "function" and IsPerformingCraftProcess()) then
                    KoSAlchemist:CraftWrit(w)
                else
                    KoSAlchemist:LoadSlots(plan.solv, plan.slots)
                    EmitChat("[KoS Clever Alchemy] Writ loaded: " .. table.concat(plan.names, " + ") .. ". Open the Writs tab and click Craft.", true)
                end
                return
            end
        end
    end
end

local function OnStationInteract(_, tradeSkill)
    if tradeSkill ~= CRAFTING_TYPE_ALCHEMY then return end
    if KoSAlchemist.state.autoOpenWrits and KoSAlchemist.state.autoOpenWrits.active then
        KoSAlchemist:StopAutoOpenUnknownWrits("Stopped opening: Alchemy station opened.")
    end
    KoSAlchemist.state.atAlchemyStation = true
    KoSAlchemist:ScanInventory()
    local writInfo = KoSAlchemist:AutoQueueMasterWrits(false)
    KoSAlchemist:UpdateWritsBar()
    KoSAlchemist:UpdateWritTurnInOverlay()
    KoSAlchemist:RefreshStatus()
    KoSAlchemist:RenderList()
    KoSAlchemist:UpdateSelectedLabel()
    if writInfo and #writInfo.toCraft > 0 then
        EmitChat(string.format("[KoS Writs] %d sealed Master Alchemy Writ(s) queued. Open the Writs tab and click Pre-Craft All.", #writInfo.toCraft), true)
    end
    -- Wait for the game's own alchemy screen, which clears its slots as it opens
    zo_callLater(function()
        if not IsAtAlchemyStation() then return end
        local win = KoSAlchemist.state.ui.window
        if win and KoSAlchemist.savedVars.autoOpen ~= false then
            win:SetDrawTier(DT_HIGH)
            if SCENE_MANAGER and SCENE_MANAGER.ShowTopLevel and KoSAlchemist.state.topLevelRegistered then
                SCENE_MANAGER:ShowTopLevel(win)
            else
                win:SetHidden(false)
            end
        end
        local al = KoSAlchemist.state and KoSAlchemist.state.autoLevel
        if al and al.pausedForSP and al.autoResumeOnStation then
            KoSAlchemist:DetectPassives()
            if (KoSAlchemist.state.solventProfRank or 1) >= (al.pausedMilestoneRank or 2) then
                al.autoResumeOnStation = false
                EmitChat("[KoS Clever Alchemy] Resuming auto-leveling automatically...")
                KoSAlchemist:StartAutoLevel()
                return
            end
        end
        AutoLoadDailyWritIfActive()
    end, 300)
end

local function OnStationEnd(_, tradeSkill)
    if tradeSkill ~= CRAFTING_TYPE_ALCHEMY then return end
    KoSAlchemist.state.atAlchemyStation = false
    local keepSpPause = (KoSAlchemist.state.autoLevel and KoSAlchemist.state.autoLevel.pausedForSP == true)
    KoSAlchemist:StopAllAutomation(keepSpPause and nil or "Left Alchemy station.", keepSpPause)
    KoSAlchemist:HideIdCard()
    local ui = KoSAlchemist.state.ui
    if ui.drawer then ui.drawer:SetHidden(true) end
    if ui.customDrawer then ui.customDrawer:SetHidden(true) end
    if ui.shopDrawer then ui.shopDrawer:SetHidden(true) end
    if ui.window then
        if SCENE_MANAGER and SCENE_MANAGER.HideTopLevel and KoSAlchemist.state.topLevelRegistered then
            SCENE_MANAGER:HideTopLevel(ui.window)
        else
            ui.window:SetHidden(true)
        end
    end
    KoSAlchemist:UpdateCharacterSnapshot()
    if KoSAlchemist.state.addonOpenedCursor then
        KoSAlchemist:ReleaseCursorMode(false)
    end
end

local function HasTraitLike(traits, q)
    for _, tr in ipairs(traits) do if string.find(tr, q, 1, true) then return true end end
    return false
end

function KoSAlchemist:SolveCombosForTrait(targetTrait, allowThreeReag)
    local q = NormalizeTraitName(targetTrait)
    q = ALIASES[q] or q
    if q == "" then return {} end
    local pool = {}
    for name, _ in pairs(REAGENT_TRAITS) do
        for _, tr in ipairs(REAGENT_TRAITS[name]) do
            if string.find(tr, q, 1, true) then
                pool[#pool + 1] = name
                break
            end
        end
    end
    table.sort(pool)
    local results = {}
    local maxPool = #pool
    for i = 1, maxPool do
        for j = i + 1, maxPool do
            local pair = { pool[i], pool[j] }
            local active = CountMatchingTraits(pair)
            if HasTraitLike(active, q) then
                local s1 = self:FindItemSlot(pool[i])
                local s2 = self:FindItemSlot(pool[j])
                local minAmt = math.min((s1 and (s1.totalStack or s1.stack or 0)) or 0, (s2 and (s2.totalStack or s2.stack or 0)) or 0)
                results[#results + 1] = {
                    combo = pool[i] .. " + " .. pool[j],
                    traits = active,
                    minAmt = minAmt,
                    reagCount = 2,
                    cost = self:GetReagentGoldValue(pool[i]) + self:GetReagentGoldValue(pool[j]),
                }
            end
            if allowThreeReag ~= false then
                for k = j + 1, maxPool do
                    local triple = { pool[i], pool[j], pool[k] }
                    local active3 = CountMatchingTraits(triple)
                    if #active3 > #active and HasTraitLike(active3, q) then
                        local s1 = self:FindItemSlot(pool[i])
                        local s2 = self:FindItemSlot(pool[j])
                        local s3 = self:FindItemSlot(pool[k])
                        local minAmt = math.min(
                            (s1 and (s1.totalStack or s1.stack or 0)) or 0,
                            (s2 and (s2.totalStack or s2.stack or 0)) or 0,
                            (s3 and (s3.totalStack or s3.stack or 0)) or 0
                        )
                        results[#results + 1] = {
                            combo = pool[i] .. " + " .. pool[j] .. " + " .. pool[k],
                            traits = active3,
                            minAmt = minAmt,
                            reagCount = 3,
                            cost = self:GetReagentGoldValue(pool[i]) + self:GetReagentGoldValue(pool[j]) + self:GetReagentGoldValue(pool[k]),
                        }
                    end
                end
            end
        end
    end
    table.sort(results, function(a, b)
        if a.minAmt ~= b.minAmt then return a.minAmt > b.minAmt end
        if #a.traits ~= #b.traits then return #a.traits > #b.traits end
        if a.cost ~= b.cost then return a.cost < b.cost end
        return a.combo < b.combo
    end)
    return results
end

local function PrintHelp()
    EmitChat("[KoS Clever Alchemy] /kosalch: all888 • ban/unban/bans • pin/unpin/pins • maxgpv <num|off> • tag <Recipe=Tag> • alts • yield <on|off> • autodaily <on|off> • bankpull <on|off> • port <elden|mournhold|wayrest> • skills • scale <70-150|reset> • barscale <75-150|reset> • lockbar <on|off> • resetui • card • solvent • shop • mix • recent • precraftwrits • openwrit • turnin • cursor • autocursor • level • learn • maxcost • restock • solve • selftest")
    EmitChat("[KoS Clever Alchemy] Custom combos: addcombo Recipe Name = Herb + Herb + Herb • exportcombos • importcombos <text> • Right-click any row for quick actions.")
end

local function RegisterSlashCommands()
    local commands = {}
    commands.help = PrintHelp
    commands["?"] = PrintHelp
    commands.level = function() KoSAlchemist:StartAutoLevel() end
    commands.skills = function() KoSAlchemist:OpenAlchemySkillTree(true) end
    commands.learn = function() KoSAlchemist:StartAutoLearn() end
    commands.learnall = commands.learn
    commands.precraftwrits = function() KoSAlchemist:StartPreCraftAllWrits() end
    commands.openwrit = function() KoSAlchemist:OpenNextUnknownWrit() end
    commands.turnin = function() KoSAlchemist:TurnInNextWrit() end
    commands.port = function(arg) KoSAlchemist:PortToWritTurnIn(arg) end
    commands.all888 = function(arg)
        local v = string.lower(arg or "")
        if v == "on" or v == "true" or v == "1" then KoSAlchemist.state.showAllU51 = true
        elseif v == "off" or v == "false" or v == "0" then KoSAlchemist.state.showAllU51 = false
        else KoSAlchemist.state.showAllU51 = not (KoSAlchemist.state.showAllU51 == true) end
        if KoSAlchemist.savedVars then KoSAlchemist.savedVars.showAllU51 = KoSAlchemist.state.showAllU51 end
        KoSAlchemist:Invalidate()
        KoSAlchemist:ApplyWindowLayout()
        KoSAlchemist:RefreshStatus()
        EmitChat("[KoS Clever Alchemy] All Update 51 Recipes (888): " .. (KoSAlchemist.state.showAllU51 and "ON" or "OFF") .. ".")
    end
    commands.ban = function(arg)
        local clean = CleanEsoItemName(arg or "")
        clean = ALIASES[clean] or clean
        if not REAGENT_TRAITS[clean] then EmitChat("[KoS Herbs] Unknown reagent: " .. tostring(arg)); return end
        KoSAlchemist.savedVars.bannedReagents = KoSAlchemist.savedVars.bannedReagents or {}
        KoSAlchemist.savedVars.bannedReagents[clean] = true
        KoSAlchemist:Invalidate()
        if KoSAlchemist.state.viewMode == "mixer" then KoSAlchemist:ComputeMixerResults() end
        KoSAlchemist:RefreshStatus()
        KoSAlchemist:RenderList()
        EmitChat("[KoS Herbs] Banned " .. clean .. " from solvers.")
    end
    commands.unban = function(arg)
        local clean = CleanEsoItemName(arg or "")
        clean = ALIASES[clean] or clean
        if clean == "all" then
            KoSAlchemist.savedVars.bannedReagents = {}
            KoSAlchemist:Invalidate()
            if KoSAlchemist.state.viewMode == "mixer" then KoSAlchemist:ComputeMixerResults() end
            KoSAlchemist:RefreshStatus()
            KoSAlchemist:RenderList()
            EmitChat("[KoS Herbs] Cleared all banned reagents.")
            return
        end
        if KoSAlchemist.savedVars.bannedReagents then KoSAlchemist.savedVars.bannedReagents[clean] = nil end
        KoSAlchemist:Invalidate()
        if KoSAlchemist.state.viewMode == "mixer" then KoSAlchemist:ComputeMixerResults() end
        KoSAlchemist:RefreshStatus()
        KoSAlchemist:RenderList()
        EmitChat("[KoS Herbs] Unbanned " .. clean .. ".")
    end
    commands.pin = function(arg)
        local clean = CleanEsoItemName(arg or "")
        clean = ALIASES[clean] or clean
        if not REAGENT_TRAITS[clean] then EmitChat("[KoS Herbs] Unknown reagent: " .. tostring(arg)); return end
        KoSAlchemist.savedVars.pinnedReagents = KoSAlchemist.savedVars.pinnedReagents or {}
        KoSAlchemist.savedVars.bannedReagents = KoSAlchemist.savedVars.bannedReagents or {}
        KoSAlchemist.savedVars.pinnedReagents[clean] = true
        KoSAlchemist.savedVars.bannedReagents[clean] = nil
        KoSAlchemist:Invalidate()
        if KoSAlchemist.state.viewMode == "mixer" then KoSAlchemist:ComputeMixerResults(); KoSAlchemist:SyncMixerUI() end
        KoSAlchemist:SyncSettingsDrawer()
        KoSAlchemist:RefreshStatus()
        KoSAlchemist:RenderList()
        EmitChat("[KoS Herbs] Pinned " .. clean .. " (must-use in solvers).")
    end
    commands.unpin = function(arg)
        local clean = CleanEsoItemName(arg or "")
        clean = ALIASES[clean] or clean
        if clean == "all" then
            KoSAlchemist.savedVars.pinnedReagents = {}
            EmitChat("[KoS Herbs] Cleared all pinned herbs.")
        elseif KoSAlchemist.savedVars.pinnedReagents then
            KoSAlchemist.savedVars.pinnedReagents[clean] = nil
            EmitChat("[KoS Herbs] Unpinned " .. clean .. ".")
        end
        KoSAlchemist:Invalidate()
        if KoSAlchemist.state.viewMode == "mixer" then KoSAlchemist:ComputeMixerResults(); KoSAlchemist:SyncMixerUI() end
        KoSAlchemist:SyncSettingsDrawer()
        KoSAlchemist:RefreshStatus()
        KoSAlchemist:RenderList()
    end
    commands.pins = function()
        local list = KoSAlchemist:GetPinnedReagentsList()
        EmitChat("[KoS Herbs] Pinned: " .. (#list > 0 and table.concat(list, ", ") or "none") .. ".")
    end
    commands.maxgpv = function(arg)
        local v = string.lower(arg or "")
        if v == "off" or v == "0" or v == "none" then
            KoSAlchemist.savedVars.maxGoldPerVoucher = 0
        elseif tonumber(v) and tonumber(v) > 0 then
            KoSAlchemist.savedVars.maxGoldPerVoucher = math.floor(tonumber(v))
        else
            local cur = KoSAlchemist:GetMaxGoldPerVoucher()
            EmitChat("[KoS Writs] Max g/v is " .. (cur > 0 and tostring(cur) or "OFF") .. ". Try /kosalch maxgpv 500 or off.")
            return
        end
        KoSAlchemist:SyncSettingsDrawer()
        KoSAlchemist:RenderList()
        local cur = KoSAlchemist:GetMaxGoldPerVoucher()
        EmitChat("[KoS Writs] Max g/v: " .. (cur > 0 and (tostring(cur) .. "g/voucher") or "OFF") .. ".")
    end
    commands.tag = function(arg)
        local rName, tName = string.match(arg or "", "^(.-)%s*[|=]+%s*(.+)$")
        if not rName then EmitChat("[KoS Tags] Try /kosalch tag Essence of Health = Raid (or none to clear)."); return end
        local entry = FindCatalogEntry(rName)
        if not entry then EmitChat("[KoS Tags] No recipe called: " .. rName); return end
        KoSAlchemist:SetRecipeTag(entry.name, tName)
        KoSAlchemist:RefreshStatus()
        KoSAlchemist:RenderList()
        local cur = KoSAlchemist:GetRecipeTag(entry.name)
        EmitChat("[KoS Tags] " .. entry.name .. " -> " .. (cur or "cleared") .. ".")
    end
    commands.alts = function()
        KoSAlchemist:UpdateCharacterSnapshot()
        local chars = (KoSAlchemist.savedVars and KoSAlchemist.savedVars.characters) or {}
        local names = {}
        for k in pairs(chars) do names[#names + 1] = k end
        table.sort(names)
        if #names == 0 then EmitChat("[KoS Alts] No character snapshots saved yet."); return end
        for _, cn in ipairs(names) do
            local d = chars[cn]
            EmitChat(string.format("[KoS Alts] %s: Alch %d • %d unk traits • %d sealed (%d ready)", cn, d.alchemyRank or 1, d.unknownTraits or 0, d.sealedWrits or 0, d.readyWrits or 0))
        end
    end
    commands.yield = function(arg)
        local v = string.lower(arg or "")
        if v == "on" or v == "true" or v == "1" then KoSAlchemist.savedVars.yieldToWritAddons = true
        elseif v == "off" or v == "false" or v == "0" then KoSAlchemist.savedVars.yieldToWritAddons = false
        else EmitChat("[KoS Writs] Yield to writ addons is " .. (KoSAlchemist.savedVars.yieldToWritAddons ~= false and "ON" or "OFF") .. "."); return end
        KoSAlchemist:SyncSettingsDrawer()
        EmitChat("[KoS Writs] Yield to other writ addons: " .. (KoSAlchemist.savedVars.yieldToWritAddons and "ON" or "OFF") .. ".")
    end
    commands.autodaily = function(arg)
        local v = string.lower(arg or "")
        if v == "on" or v == "true" or v == "1" then KoSAlchemist.savedVars.autoCraftDailyWrit = true
        elseif v == "off" or v == "false" or v == "0" then KoSAlchemist.savedVars.autoCraftDailyWrit = false
        else EmitChat("[KoS Writs] Auto Daily Writ Craft is " .. (KoSAlchemist.savedVars.autoCraftDailyWrit == true and "ON" or "OFF") .. "."); return end
        KoSAlchemist:SyncSettingsDrawer()
        EmitChat("[KoS Writs] Auto Daily Writ Craft: " .. (KoSAlchemist.savedVars.autoCraftDailyWrit and "ON" or "OFF") .. ".")
    end
    commands.bans = function()
        local list = {}
        for k, v in pairs((KoSAlchemist.savedVars and KoSAlchemist.savedVars.bannedReagents) or {}) do
            if v then list[#list + 1] = k end
        end
        table.sort(list)
        EmitChat("[KoS Herbs] Banned: " .. (#list > 0 and table.concat(list, ", ") or "none") .. ".")
    end
    commands.cursor = function()
        KoSAlchemist:ReleaseCursorMode(true)
        EmitChat("[KoS Clever Alchemy] Released mouse cursor mode.")
    end
    commands.autocursor = function(arg)
        local v = string.lower(arg or "")
        if v == "on" or v == "true" or v == "1" then
            KoSAlchemist.savedVars.autoRestoreCursor = true
        elseif v == "off" or v == "false" or v == "0" then
            KoSAlchemist.savedVars.autoRestoreCursor = false
            KoSAlchemist.state.cursorRestoreToken = (KoSAlchemist.state.cursorRestoreToken or 0) + 1
            KoSAlchemist.state.addonOpenedCursor = false
        else
            EmitChat("[KoS Clever Alchemy] Auto Cursor After Turn-In is " .. (KoSAlchemist.savedVars.autoRestoreCursor == true and "ON" or "OFF") .. ". Try /kosalch autocursor on or off.")
            return
        end
        KoSAlchemist:SyncSettingsDrawer()
        EmitChat("[KoS Clever Alchemy] Auto Cursor After Turn-In: " .. (KoSAlchemist.savedVars.autoRestoreCursor == true and "ON" or "OFF") .. ".")
    end
    commands.writdebug = function()
        KoSAlchemist:ScanInventory()
        local info = KoSAlchemist:GetReadySealedWrits()
        local hasActive, activeName = KoSAlchemist:HasActiveAlchemyMasterWritQuest()
        local enabled = (not KoSAlchemist.savedVars) or (KoSAlchemist.savedVars.showTurnInOverlay ~= false)
        local overlay = (KoSAlchemist.state.ui and KoSAlchemist.state.ui.turnInOverlay) or SafeGetControl("KoSAlchemistWritTurnInBtn")
        local hid = overlay and overlay:IsHidden()
        EmitChat(string.format("[KoS WritDebug] Sealed: %d | Ready: %d | ToCraft: %d | ActiveQuest: %s | BarToggle: %s | OverlayHidden: %s | FinishedStacks: %d",
            info.totalSealed or 0, #(info.ready or {}), #(info.toCraft or {}),
            hasActive and tostring(activeName or "yes") or "no",
            enabled and "ON" or "OFF",
            tostring(hid),
            #(KoSAlchemist.state.finishedItems or {})))
        for idx, w in ipairs(KoSAlchemist.state.writSummary or {}) do
            EmitChat(string.format("[KoS WritDebug #%d] %s | kind=%s | req=%d | key=%s | mode=%s | desc=%s",
                idx, tostring(w.name), tostring(w.kind), KoSAlchemist:ParseWritRequiredCount(w.writDesc),
                tostring(KoSAlchemist:GetWritKey(w) or "nil"), tostring(w.matchMode or "unmatched"),
                tostring(w.writDesc or "")))
        end
        KoSAlchemist:UpdateWritTurnInOverlay()
    end
    commands.selftest = function()
        KoSAlchemist:ScanInventory()
        local st = KoSAlchemist.state
        local bad = 0
        for _, e in ipairs(U51_CATALOG) do for _, c in ipairs(e.combos) do if not ComboMakesRecipe(e, c) then bad = bad + 1 end end end
        EmitChat(string.format("[KoS SelfTest] %s • API %s • Alchemy %d • Solvent rank %d • 3rd slot %s (%s) • Yield %d potions / %d poisons • %d herbs • %d unknown traits • %d writs, %d sealed • %d recipes, %d outdated combos",
            ADDON_VERSION_LABEL, tostring(type(GetAPIVersion) == "function" and GetAPIVersion() or "?"), st.alchemyRank, st.solventProfRank, st.thirdSlot and "yes" or "no", tostring(st.thirdSlotDiag or ""),
            KoSAlchemist:GetBatchMultiplier("potion"), KoSAlchemist:GetBatchMultiplier("poison"),
            NonContiguousCount and NonContiguousCount(st.itemSlots) or 0, #st.unknownTraits, #st.dailyWrits, #st.writSummary, #U51_CATALOG, bad))
    end
    commands.scale = function(arg)
        local num = tonumber(arg)
        if arg == "reset" then num = DEFAULT_UI_SCALE elseif num and num > 2 then num = num / 100 end
        if not num then EmitChat("[KoS Clever Alchemy] Try /kosalch scale 90 (70-150), or /kosalch scale reset."); return end
        local applied = KoSAlchemist:ApplyAddonScale(num)
        KoSAlchemist:SyncSettingsDrawer()
        EmitChat(string.format("[KoS Clever Alchemy] Window UI scale: %d%%.", math.floor(applied * 100 + 0.5)))
    end
    commands.barscale = function(arg)
        local num = tonumber(arg)
        if arg == "reset" then num = DEFAULT_BAR_SCALE elseif num and num > 2 then num = num / 100 end
        if not num then EmitChat("[KoS Clever Alchemy] Try /kosalch barscale 115 (70-150), or /kosalch barscale reset."); return end
        local applied = KoSAlchemist:ApplyTurnInBarScale(num)
        KoSAlchemist:SyncSettingsDrawer()
        EmitChat(string.format("[KoS Clever Alchemy] Turn-In HUD scale: %d%%.", math.floor(applied * 100 + 0.5)))
    end
    commands.lockbar = function(arg)
        local v = string.lower(arg or "")
        local nextLock
        if v == "on" or v == "true" or v == "1" then
            nextLock = true
        elseif v == "off" or v == "false" or v == "0" then
            nextLock = false
        else
            nextLock = not (KoSAlchemist.savedVars and KoSAlchemist.savedVars.turnInLocked == true)
        end
        KoSAlchemist:SetTurnInBarLocked(nextLock)
        EmitChat("[KoS Clever Alchemy] Turn-In HUD drag " .. (nextLock and "locked." or "unlocked."))
    end
    commands.resetui = function()
        KoSAlchemist:ResetLayoutAndHud()
        EmitChat("[KoS Clever Alchemy] Window and Turn-In HUD reset to default size and position.")
    end
    commands.bankpull = function(arg)
        local v = string.lower(arg or "")
        if v == "on" or v == "true" or v == "1" then
            KoSAlchemist.savedVars.autoBankPullWrits = true
        elseif v == "off" or v == "false" or v == "0" then
            KoSAlchemist.savedVars.autoBankPullWrits = false
        else
            EmitChat("[KoS Bank] Auto-pull writ potions/poisons from bank is " .. (KoSAlchemist.savedVars.autoBankPullWrits and "ON" or "OFF") .. ". Try /kosalch bankpull on or off.")
            return
        end
        EmitChat("[KoS Bank] Auto-pull writ potions/poisons from bank: " .. (KoSAlchemist.savedVars.autoBankPullWrits and "ON." or "OFF."))
    end
    commands.card = function(arg)
        local v = string.lower(arg or "")
        if v ~= "bottom" and v ~= "left" and v ~= "off" then
            EmitChat("[KoS Clever Alchemy] Try /kosalch card bottom, /kosalch card left, or /kosalch card off.")
            return
        end
        KoSAlchemist:SetIdCardDockMode(v)
        EmitChat("[KoS Clever Alchemy] Info card mode: " .. v .. ".")
    end
    commands.solvent = function(arg)
        local v = string.lower(arg or "")
        if v ~= "max" and v ~= "min" and v ~= "lowest" and v ~= "highest" then
            EmitChat("[KoS Clever Alchemy] Solvent tier is '" .. KoSAlchemist:GetSolventTier() .. "'. Try /kosalch solvent max or /kosalch solvent min.")
            return
        end
        KoSAlchemist:SetSolventTier((v == "min" or v == "lowest") and "min" or "max")
        EmitChat("[KoS Clever Alchemy] Solvent tier: " .. (KoSAlchemist:GetSolventTier() == "min" and "Lowest usable" or "Highest usable") .. ".")
    end
    commands.shop = function()
        local ui = KoSAlchemist.state.ui
        if ui.window and ui.window:IsHidden() then KoSAlchemist:ToggleWindow() end
        if ui.shopDrawer then
            if ui.drawer then ui.drawer:SetHidden(true) end
            if ui.customDrawer then ui.customDrawer:SetHidden(true) end
            ui.shopDrawer:SetHidden(false)
            if ui.shopDrawer.BringToTop then pcall(ui.shopDrawer.BringToTop, ui.shopDrawer) end
            KoSAlchemist:RefreshShopDrawer()
        end
    end
    commands.mix = function()
        local ui = KoSAlchemist.state.ui
        if ui.window and ui.window:IsHidden() then KoSAlchemist:ToggleWindow() end
        KoSAlchemist.state.viewMode = "mixer"
        KoSAlchemist.state.page = 1
        KoSAlchemist:ComputeMixerResults()
        KoSAlchemist:ApplyWindowLayout()
        KoSAlchemist:RefreshStatus()
    end
    commands.recent = function()
        local ui = KoSAlchemist.state.ui
        if ui.window and ui.window:IsHidden() then KoSAlchemist:ToggleWindow() end
        KoSAlchemist.state.viewMode = "catalog"
        KoSAlchemist.state.favoritesOnly = false
        KoSAlchemist.state.recentOnly = true
        KoSAlchemist.state.page = 1
        KoSAlchemist:ApplyWindowLayout()
        KoSAlchemist:RefreshStatus()
    end
    commands.maxcost = function(arg)
        local num = tonumber(arg)
        if num and num >= 1 then KoSAlchemist.savedVars.maxPairCost = math.floor(num) end
        EmitChat(string.format("[KoS Clever Alchemy] Leveling spends at most %dg of herbs a craft.", KoSAlchemist:GetMaxPairCost()))
    end
    commands.restock = function(arg)
        local a, b = string.match(arg, "^(%d+)%s*(%d*)$")
        if arg ~= "" and not a then EmitChat("[KoS Restock] Try /kosalch restock 100, or /kosalch restock 25 100."); return end
        if a and b ~= "" then
            local sv = KoSAlchemist.savedVars
            sv.restockMin = math.min(9999, tonumber(a))
            sv.restockMax = math.max(1, sv.restockMin, math.min(9999, tonumber(b)))
            KoSAlchemist:SyncSettingsDrawer()
            EmitChat(string.format("[KoS Restock] Minimum %d, goal %d.", sv.restockMin, sv.restockMax))
        elseif a then
            KoSAlchemist:RestockFavorites(math.max(1, math.min(9999, tonumber(a))))
        else
            KoSAlchemist:RestockSelectedOrFavorites()
        end
    end
    commands.solve = function(arg)
        local matches = KoSAlchemist:SolveCombosForTrait(arg, true)
        if #matches == 0 then EmitChat("[KoS Clever Alchemy] No combo found for: " .. arg); return end
        for idx = 1, math.min(5, #matches) do
            local m = matches[idx]
            EmitChat(string.format("[KoS Solve] %s (%s) • can make %d • about %dg", m.combo, table.concat(m.traits, ", "), m.minAmt, math.floor(m.cost + 0.5)))
        end
    end
    commands.addcombo = function(arg)
        local recipeName, comboStr = string.match(arg, "^(.-)%s*[|=]+%s*(.+)$")
        if not recipeName then EmitChat("[KoS Clever Alchemy] Try /kosalch addcombo Essence of Health = Bugloss + Columbine"); return end
        local ok, info = KoSAlchemist:AddCustomCombo(recipeName, comboStr)
        EmitChat("[KoS Clever Alchemy] " .. (ok and ("Combo added to " .. info .. ".") or ("Not added. " .. info)))
        KoSAlchemist:RenderList()
        KoSAlchemist:UpdateSelectedLabel()
    end
    commands.exportcombos = function()
        local text = KoSAlchemist:ExportCustomCombosText()
        EmitChat("[KoS Clever Alchemy] " .. (text ~= "" and text or "You have no combos of your own."))
    end
    commands.importcombos = function(arg)
        local imported, failed = KoSAlchemist:ImportCustomCombosText(arg)
        EmitChat(string.format("[KoS Clever Alchemy] Imported %d combo(s), skipped %d.", imported, failed))
    end

    SLASH_COMMANDS["/kosalch"] = function(args)
        local name, arg = string.match(tostring(args or ""), "^%s*(%S*)%s*(.-)%s*$")
        name = string.lower(name or "")
        if name == "" then KoSAlchemist:ToggleWindow()
        elseif commands[name] then commands[name](arg)
        else EmitChat("[KoS Clever Alchemy] Unknown command: " .. name); PrintHelp() end
    end
end

local function OnPlayerActivated()
    KoSAlchemist:ScanInventory()
    local info = KoSAlchemist:AutoQueueMasterWrits(false)
    KoSAlchemist:UpdateWritsBar()
    KoSAlchemist:RefreshStatus()
    KoSAlchemist:RenderList()
    KoSAlchemist:UpdateSelectedLabel()
    KoSAlchemist:UpdateCharacterSnapshot()
    KoSAlchemist:UpdateWritTurnInOverlay()
    local hasActive = KoSAlchemist:HasActiveAlchemyMasterWritQuest()
    if info and ((info.totalSealed or 0) > 0 or hasActive) then
        local enabled = (not KoSAlchemist.savedVars) or (KoSAlchemist.savedVars.showTurnInOverlay ~= false)
        EmitChat(string.format("[KoS Writs] Sealed: %d | Ready: %d | To Craft: %d | Turn-In Bar: %s",
            info.totalSealed or 0, #(info.ready or {}), #(info.toCraft or {}), enabled and "ON" or "OFF"), true)
    end
end


local RENAMED_RECIPES = {
    ["Ravage Health Poison IX"] = "Damage Health Poison IX",
    ["Ravage Stamina Poison IX"] = "Damage Stamina Poison IX",
    ["Double Ravage Health Poison IX (3-Reag)"] = "Double Damage Health Poison IX (3-Reag)",
}

local function OnAddonLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    if EVENT_MANAGER and EVENT_MANAGER.UnregisterForEvent then EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED) end
    RegisterSlashCommands()
    local defaults = {
        favorites = {},
        customCombos = {},
        customRecipes = {},
        recentRecipes = {},
        autoOpen = true,
        savePos = true,
        scarcityMode = true,
        comboMode = "scarcity",
        solventTier = "max",
        restockMin = DEFAULT_RESTOCK_MIN,
        restockMax = DEFAULT_RESTOCK_MAX,
        restockTarget = DEFAULT_RESTOCK_MAX,
        uiScale = DEFAULT_UI_SCALE,
        idCardDock = "bottom",
        soundAlerts = true,
        chatMode = "full",
        showTurnInOverlay = true,
        autoRestoreCursor = false,
        turnInX = nil,
        turnInY = nil,
        turnInScale = DEFAULT_BAR_SCALE,
        turnInLocked = false,
        potionKeys = {},
        bannedReagents = {},
        pinnedReagents = {},
        recipeTags = {},
        characters = {},
        maxGoldPerVoucher = 0,
        yieldToWritAddons = true,
        autoCraftDailyWrit = false,
        autoBankPullWrits = false,
        writsCapOnly = false,
        learnedWritTraitIds = {},
        showAllU51 = false,
        maxPairCost = DEFAULT_MAX_PAIR_COST,
    }
    if ZO_SavedVars and ZO_SavedVars.NewAccountWide then
        KoSAlchemist.savedVars = ZO_SavedVars:NewAccountWide("KoSAlchemistSavedVars", 1, nil, defaults)
    end
    KoSAlchemist.savedVars = KoSAlchemist.savedVars or defaults
    local sv = KoSAlchemist.savedVars
    if type(sv.favorites) ~= "table" then sv.favorites = {} end
    if type(sv.customCombos) ~= "table" then sv.customCombos = {} end
    if type(sv.customRecipes) ~= "table" then sv.customRecipes = {} end
    if type(sv.recentRecipes) ~= "table" then sv.recentRecipes = {} end
    if type(sv.bannedReagents) ~= "table" then sv.bannedReagents = {} end
    if type(sv.pinnedReagents) ~= "table" then sv.pinnedReagents = {} end
    if type(sv.recipeTags) ~= "table" then sv.recipeTags = {} end
    if type(sv.characters) ~= "table" then sv.characters = {} end
    if type(sv.maxGoldPerVoucher) ~= "number" or sv.maxGoldPerVoucher < 0 then sv.maxGoldPerVoucher = 0 end
    if type(sv.yieldToWritAddons) ~= "boolean" then sv.yieldToWritAddons = true end
    if type(sv.autoCraftDailyWrit) ~= "boolean" then sv.autoCraftDailyWrit = false end
    if type(sv.learnedWritTraitIds) ~= "table" then sv.learnedWritTraitIds = {} end
    if type(sv.showAllU51) ~= "boolean" then sv.showAllU51 = false end
    KoSAlchemist.state.showAllU51 = sv.showAllU51
    if sv.solventTier ~= "max" and sv.solventTier ~= "min" then sv.solventTier = "max" end
    -- 1.7.1 used names the game doesn't: carry saved recipes and combos over
    for oldName, newName in pairs(RENAMED_RECIPES) do
        if sv.favorites[oldName] then sv.favorites[newName] = true end
        if sv.customCombos[oldName] and not sv.customCombos[newName] then sv.customCombos[newName] = sv.customCombos[oldName] end
        sv.favorites[oldName], sv.customCombos[oldName] = nil, nil
    end
    -- What a recipe makes can change with a game update: learn it again
    local api = (type(GetAPIVersion) == "function") and GetAPIVersion() or 0
    if type(sv.potionKeys) ~= "table" or sv.potionKeysApi ~= api then sv.potionKeys, sv.potionKeysApi = {}, api end
    if type(sv.autoOpen) ~= "boolean" then sv.autoOpen = true end
    if type(sv.savePos) ~= "boolean" then sv.savePos = true end
    local mode = sv.comboMode
    if mode ~= "scarcity" and mode ~= "maxstack" and mode ~= "cheapest" then
        sv.comboMode = (sv.scarcityMode == false) and "maxstack" or "scarcity"
    end
    sv.scarcityMode = (sv.comboMode == "scarcity")
    local rMin = math.floor(tonumber(sv.restockMin) or DEFAULT_RESTOCK_MIN)
    rMin = math.max(0, math.min(9999, rMin))
    local rMax = math.floor(tonumber(sv.restockMax) or tonumber(sv.restockTarget) or DEFAULT_RESTOCK_MAX)
    rMax = math.max(rMin, math.max(1, math.min(9999, rMax)))
    sv.restockMin = rMin
    sv.restockMax = rMax
    sv.restockTarget = nil
    local uiScale = tonumber(sv.uiScale) or DEFAULT_UI_SCALE
    sv.uiScale = math.max(0.70, math.min(1.50, uiScale))
    local barScale = tonumber(sv.turnInScale) or DEFAULT_BAR_SCALE
    sv.turnInScale = math.max(0.70, math.min(1.50, barScale))
    if type(sv.turnInLocked) ~= "boolean" then sv.turnInLocked = false end
    if type(sv.autoBankPullWrits) ~= "boolean" then sv.autoBankPullWrits = false end
    if type(sv.writsCapOnly) ~= "boolean" then sv.writsCapOnly = false end
    if sv.idCardDock ~= "bottom" and sv.idCardDock ~= "left" and sv.idCardDock ~= "off" then
        sv.idCardDock = "bottom"
    end
    if type(sv.soundAlerts) ~= "boolean" then sv.soundAlerts = true end
    if type(sv.showTurnInOverlay) ~= "boolean" then sv.showTurnInOverlay = true end
    if type(sv.autoRestoreCursor) ~= "boolean" then sv.autoRestoreCursor = false end
    if sv.chatMode ~= "full" and sv.chatMode ~= "minimal" then sv.chatMode = "full" end
    KoSAlchemist:BindUI()
    KoSAlchemist:HookMasterWritTooltips()
    KoSAlchemist:RestoreWindowPosition()
    KoSAlchemist:RestoreTurnInPosition()
    KoSAlchemist:SyncSettingsDrawer()
    KoSAlchemist:ScanInventory()
    KoSAlchemist:RefreshStatus()
    KoSAlchemist:RenderList()
    KoSAlchemist:UpdateWritTurnInOverlay()
    if EVENT_MANAGER and EVENT_MANAGER.RegisterForEvent then
        if EVENT_PLAYER_ACTIVATED then EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated) end
        if EVENT_CRAFTING_STATION_INTERACT then EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_CRAFTING_STATION_INTERACT, OnStationInteract) end
        if EVENT_END_CRAFTING_STATION_INTERACT then EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_END_CRAFTING_STATION_INTERACT, OnStationEnd) end
        if EVENT_CRAFT_COMPLETED then EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_CRAFT_COMPLETED, OnCraftCompleted) end
        if EVENT_CRAFT_FAILED then EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_CRAFT_FAILED, OnCraftFailed) end
        if EVENT_INVENTORY_SINGLE_SLOT_UPDATE then
            EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnInventorySlotUpdate)
            if EVENT_MANAGER.AddFilterForEvent and REGISTER_FILTER_INVENTORY_UPDATE_REASON and INVENTORY_UPDATE_REASON_DEFAULT then
                pcall(EVENT_MANAGER.AddFilterForEvent, EVENT_MANAGER, ADDON_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
            end
        end
        if EVENT_SKILL_POINTS_CHANGED then
            EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_SKILL_POINTS_CHANGED, OnSkillPointsChanged)
        end
        if EVENT_NON_COMBAT_BONUS_CHANGED then
            EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_NON_COMBAT_BONUS_CHANGED, function()
                KoSAlchemist:DetectPassives()
                KoSAlchemist:Invalidate()
                KoSAlchemist:RefreshStatus()
                KoSAlchemist:RenderList()
                KoSAlchemist:UpdateSelectedLabel()
            end)
        end
        if EVENT_QUEST_OFFERED then
            EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_QUEST_OFFERED, OnQuestOffered)
        end
        if EVENT_CHATTER_BEGIN then
            EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_CHATTER_BEGIN, OnChatterBegin)
        end
        if EVENT_QUEST_COMPLETE_DIALOG then
            EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_QUEST_COMPLETE_DIALOG, OnQuestCompleteDialog)
        end
        if EVENT_QUEST_ADDED then
            EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_QUEST_ADDED, function()
                local turnIn = KoSAlchemist.state.pendingWritTurnIn
                local fromTurnIn = (turnIn and turnIn.active and GetNowMs() <= (turnIn.expiresMs or 0)) == true
                if type(zo_callLater) == "function" then
                    zo_callLater(function()
                        KoSAlchemist:ScanActiveDailyWrits()
                        KoSAlchemist:UpdateWritTurnInOverlay()
                        if fromTurnIn then
                            KoSAlchemist:ExitCursorModeForInteract()
                        end
                    end, 150)
                else
                    KoSAlchemist:ScanActiveDailyWrits()
                    KoSAlchemist:UpdateWritTurnInOverlay()
                    if fromTurnIn then
                        KoSAlchemist:ExitCursorModeForInteract()
                    end
                end
            end)
        end
        if EVENT_QUEST_REMOVED then
            EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_QUEST_REMOVED, OnQuestRemoved)
        end
        if EVENT_OPEN_BANK then
            EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_OPEN_BANK, function()
                if KoSAlchemist.savedVars and KoSAlchemist.savedVars.autoBankPullWrits == true then
                    KoSAlchemist:PullDailyWritItemsFromBank()
                end
            end)
        end
    end
    if SCENE_MANAGER and SCENE_MANAGER.RegisterCallback and not KoSAlchemist.state.sceneCallbackRegistered then
        KoSAlchemist.state.sceneCallbackRegistered = true
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, oldState, newState)
            if scene and scene.GetName and scene:GetName() == "hud" and newState == SCENE_SHOWN and KoSAlchemist.state.addonOpenedCursor then
                local win = (KoSAlchemist.state.ui and KoSAlchemist.state.ui.window) or SafeGetControl("KoSAlchemistWindow")
                if not win or win:IsHidden() then
                    KoSAlchemist:ReleaseCursorMode(false)
                end
            end
        end)
    end
    EmitChat("[KoS Clever Alchemy] " .. ADDON_VERSION_LABEL .. " loaded.")
end

if EVENT_MANAGER and EVENT_MANAGER.RegisterForEvent then
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
end
