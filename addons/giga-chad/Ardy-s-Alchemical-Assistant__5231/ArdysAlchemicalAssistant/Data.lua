-- Ardy's Alchemical Assistant: static alchemy data
-- Current as of Update 51 (38 reagents, 34 effects), from UESP's Alchemy Ingredients page.
-- To rename an effect, change its "name" (used in the list and on the reagents).
-- Type /alch check in game to compare this file against the game's own item data.

ArdysAlchemicalAssistant = {}
local AA = ArdysAlchemicalAssistant

-- positive = true  -> soft green in the list
-- positive = false -> soft red in the list
AA.EFFECTS = {
    { key = "BREACH",                name = "Breach",                 short = "Breach",           positive = false },
    { key = "COWARDICE",             name = "Cowardice",              short = "Cowardice",        positive = false },
    { key = "CRITICAL",              name = "Critical",               short = "Critical",         positive = true  },
    { key = "DAMAGE_SHIELD",         name = "Damage Shield",          short = "Damage Shield",    positive = true  },
    { key = "DEFILE",                name = "Defile",                 short = "Defile",           positive = false },
    { key = "DETECTION",             name = "Detection",              short = "Detection",        positive = true  },
    { key = "ENERVATION",            name = "Enervation",             short = "Enervation",       positive = false },
    { key = "ENTRAPMENT",            name = "Entrapment",             short = "Entrapment",       positive = false },
    { key = "FORCE",                 name = "Force",                  short = "Force",            positive = true  },
    { key = "FRACTURE",              name = "Fracture",               short = "Fracture",         positive = false },
    { key = "GRADUAL_RAVAGE_HEALTH", name = "Gradual Ravage Health",  short = "Grad. Ravage HP",  positive = false },
    { key = "HEAL_ABSORPTION",       name = "Heal Absorption",        short = "Heal Absorption",  positive = false },
    { key = "HEROISM",               name = "Heroism",                short = "Heroism",          positive = true  },
    { key = "HINDRANCE",             name = "Hindrance",              short = "Hindrance",        positive = false },
    { key = "INCREASE_ARMOR",        name = "Increase Armor",         short = "Armor",            positive = true  },
    { key = "INCREASE_POWER",        name = "Increase Power",         short = "Power",            positive = true  },
    { key = "INCREASE_SPELL_RESIST", name = "Increase Spell Resist",  short = "Spell Resist",     positive = true  },
    { key = "INVISIBLE",             name = "Invisible",              short = "Invisible",        positive = true  },
    { key = "LINGERING_HEALTH",      name = "Lingering Health",       short = "Lingering Health", positive = true  },
    { key = "MENDING",               name = "Mending",                short = "Mending",          positive = true  },
    { key = "PROTECTION",            name = "Protection",             short = "Protection",       positive = true  },
    { key = "RAVAGE_HEALTH",         name = "Ravage Health",          short = "Ravage Health",    positive = false },
    { key = "RAVAGE_MAGICKA",        name = "Ravage Magicka",         short = "Ravage Magicka",   positive = false },
    { key = "RAVAGE_STAMINA",        name = "Ravage Stamina",         short = "Ravage Stamina",   positive = false },
    { key = "RESTORE_HEALTH",        name = "Restore Health",         short = "Restore Health",   positive = true  },
    { key = "RESTORE_MAGICKA",       name = "Restore Magicka",        short = "Restore Magicka",  positive = true  },
    { key = "RESTORE_STAMINA",       name = "Restore Stamina",        short = "Restore Stamina",  positive = true  },
    { key = "SPEED",                 name = "Speed",                  short = "Speed",            positive = true  },
    { key = "TIMIDITY",              name = "Timidity",               short = "Timidity",         positive = false },
    { key = "UNCERTAINTY",           name = "Uncertainty",            short = "Uncertainty",      positive = false },
    { key = "UNSTOPPABLE",           name = "Unstoppable",            short = "Unstoppable",      positive = true  },
    { key = "VEXATION",              name = "Vexation",               short = "Vexation",         positive = false },
    { key = "VITALITY",              name = "Vitality",               short = "Vitality",         positive = true  },
    { key = "VULNERABILITY",         name = "Vulnerability",          short = "Vulnerability",    positive = false },
}

-- Every reagent and its four effects, whether you own it or not.
-- "id" is used for the icon/tooltip of reagents you don't own and for /alch check.
-- The add-on checks each id against the reagent name in game and ignores any that don't match.
AA.REAGENTS = {
    { name = "Beetle Scuttle",              id = 77583,  effects = { "BREACH", "INCREASE_ARMOR", "PROTECTION", "VITALITY" } },
    { name = "Blessed Thistle",             id = 30157,  effects = { "RESTORE_STAMINA", "INCREASE_POWER", "HEAL_ABSORPTION", "SPEED" } },
    { name = "Blue Entoloma",               id = 30148,  effects = { "RAVAGE_MAGICKA", "HEAL_ABSORPTION", "RESTORE_HEALTH", "INVISIBLE" } },
    { name = "Bugloss",                     id = 30160,  effects = { "INCREASE_SPELL_RESIST", "RESTORE_HEALTH", "MENDING", "RESTORE_MAGICKA" } },
    { name = "Butterfly Wing",              id = 77585,  effects = { "RESTORE_HEALTH", "DAMAGE_SHIELD", "LINGERING_HEALTH", "VITALITY" } },
    { name = "Chaurus Egg",                 id = 150669, effects = { "TIMIDITY", "RAVAGE_MAGICKA", "VEXATION", "DETECTION" } },
    { name = "Clam Gall",                   id = 139020, effects = { "INCREASE_SPELL_RESIST", "HINDRANCE", "VULNERABILITY", "DEFILE" } },
    { name = "Columbine",                   id = 30164,  effects = { "RESTORE_HEALTH", "RESTORE_MAGICKA", "RESTORE_STAMINA", "UNSTOPPABLE" } },
    { name = "Corn Flower",                 id = 30161,  effects = { "RESTORE_MAGICKA", "INCREASE_POWER", "RAVAGE_HEALTH", "DETECTION" } },
    { name = "Crimson Nirnroot",            id = 150672, effects = { "TIMIDITY", "FORCE", "GRADUAL_RAVAGE_HEALTH", "RESTORE_HEALTH" } },
    { name = "Cultivated Cryptpods",        id = 224357, effects = { "HEROISM", "INCREASE_POWER", "MENDING", "DAMAGE_SHIELD" } },
    { name = "Daedra-Blood Maggots",        id = 224358, effects = { "DEFILE", "HEAL_ABSORPTION", "COWARDICE", "ENTRAPMENT" } },
    { name = "Dragon's Bile",               id = 150789, effects = { "HEROISM", "VULNERABILITY", "INVISIBLE", "VITALITY" } },
    { name = "Dragon's Blood",              id = 150731, effects = { "LINGERING_HEALTH", "RESTORE_STAMINA", "HEROISM", "DEFILE" } },
    { name = "Dragon Rheum",                id = 150671, effects = { "RESTORE_MAGICKA", "UNCERTAINTY", "HEROISM", "SPEED" } },
    { name = "Dragonthorn",                 id = 30162,  effects = { "INCREASE_POWER", "RESTORE_STAMINA", "FRACTURE", "CRITICAL" } },
    { name = "Emetic Russula",              id = 30151,  effects = { "RAVAGE_HEALTH", "RAVAGE_MAGICKA", "RAVAGE_STAMINA", "ENTRAPMENT" } },
    { name = "Fleshfly Larva",              id = 77587,  effects = { "RAVAGE_STAMINA", "VULNERABILITY", "GRADUAL_RAVAGE_HEALTH", "VITALITY" } },
    { name = "Fossilized Verminous Bones",  id = 224359, effects = { "HEROISM", "RESTORE_STAMINA", "FORCE", "DETECTION" } },
    { name = "Imp Stool",                   id = 30156,  effects = { "COWARDICE", "RAVAGE_STAMINA", "INCREASE_ARMOR", "ENERVATION" } },
    { name = "Lady's Smock",                id = 30158,  effects = { "FORCE", "RESTORE_MAGICKA", "BREACH", "CRITICAL" } },
    { name = "Luminous Russula",            id = 30155,  effects = { "RAVAGE_STAMINA", "RESTORE_HEALTH", "HINDRANCE", "COWARDICE" } },
    { name = "Mountain Flower",             id = 30163,  effects = { "INCREASE_ARMOR", "RESTORE_HEALTH", "COWARDICE", "RESTORE_STAMINA" } },
    { name = "Mudcrab Chitin",              id = 77591,  effects = { "INCREASE_SPELL_RESIST", "INCREASE_ARMOR", "PROTECTION", "DEFILE" } },
    { name = "Namira's Rot",                id = 30153,  effects = { "ENERVATION", "SPEED", "INVISIBLE", "UNSTOPPABLE" } },
    { name = "Nightshade",                  id = 77590,  effects = { "RAVAGE_HEALTH", "PROTECTION", "GRADUAL_RAVAGE_HEALTH", "DEFILE" } },
    { name = "Nirnroot",                    id = 30165,  effects = { "RAVAGE_HEALTH", "UNCERTAINTY", "INVISIBLE", "HEAL_ABSORPTION" } },
    { name = "Powdered Mother of Pearl",    id = 139019, effects = { "MENDING", "SPEED", "VITALITY", "PROTECTION" } },
    { name = "Scrib Jelly",                 id = 77589,  effects = { "VEXATION", "SPEED", "VULNERABILITY", "LINGERING_HEALTH" } },
    { name = "Spider Egg",                  id = 77584,  effects = { "HINDRANCE", "INVISIBLE", "DAMAGE_SHIELD", "DEFILE" } },
    { name = "Stinkhorn",                   id = 30149,  effects = { "FRACTURE", "RAVAGE_HEALTH", "FORCE", "RAVAGE_STAMINA" } },
    { name = "Torchbug Thorax",             id = 77581,  effects = { "FRACTURE", "UNCERTAINTY", "DETECTION", "MENDING" } },
    { name = "Vile Coagulant",              id = 150670, effects = { "TIMIDITY", "RAVAGE_HEALTH", "RESTORE_MAGICKA", "PROTECTION" } },
    { name = "Violet Coprinus",             id = 30152,  effects = { "BREACH", "RAVAGE_HEALTH", "INCREASE_POWER", "RAVAGE_MAGICKA" } },
    { name = "Water Hyacinth",              id = 30159,  effects = { "RESTORE_HEALTH", "CRITICAL", "ENTRAPMENT", "DAMAGE_SHIELD" } },
    { name = "White Cap",                   id = 30154,  effects = { "ENERVATION", "RAVAGE_MAGICKA", "INCREASE_SPELL_RESIST", "DETECTION" } },
    { name = "Winter's Grave Tongue",       id = 224360, effects = { "VEXATION", "HEAL_ABSORPTION", "DEFILE", "BREACH" } },
    { name = "Wormwood",                    id = 30166,  effects = { "CRITICAL", "HINDRANCE", "DETECTION", "UNSTOPPABLE" } },
}

-- Solvents. Water makes potions, oil makes poisons.
-- "level" is the item level the solvent makes ("CP" values are Champion Points).
AA.SOLVENTS = {
    { name = "Natural Water",   id = 883,   kind = "potion", level = "Lv 3" },
    { name = "Clear Water",     id = 1187,  kind = "potion", level = "Lv 10" },
    { name = "Pristine Water",  id = 4570,  kind = "potion", level = "Lv 20" },
    { name = "Cleansed Water",  id = 23265, kind = "potion", level = "Lv 30" },
    { name = "Filtered Water",  id = 23266, kind = "potion", level = "Lv 40" },
    { name = "Purified Water",  id = 23267, kind = "potion", level = "CP 10" },
    { name = "Cloud Mist",      id = 23268, kind = "potion", level = "CP 50" },
    { name = "Star Dew",        id = 64500, kind = "potion", level = "CP 100" },
    { name = "Lorkhan's Tears", id = 64501, kind = "potion", level = "CP 150" },
    { name = "Grease",          id = 75357, kind = "poison", level = "Lv 3" },
    { name = "Ichor",           id = 75358, kind = "poison", level = "Lv 10" },
    { name = "Slime",           id = 75359, kind = "poison", level = "Lv 20" },
    { name = "Gall",            id = 75360, kind = "poison", level = "Lv 30" },
    { name = "Terebinthine",    id = 75361, kind = "poison", level = "Lv 40" },
    { name = "Pitch-Bile",      id = 75362, kind = "poison", level = "CP 10" },
    { name = "Tarblack",        id = 75363, kind = "poison", level = "CP 50" },
    { name = "Night-Oil",       id = 75364, kind = "poison", level = "CP 100" },
    { name = "Alkahest",        id = 75365, kind = "poison", level = "CP 150" },
}
