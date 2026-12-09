-- Static alchemy data. Pure Lua.
--
-- Solvent item ids per tier (potion water and poison oil). Everything else about a solvent (the
-- Solvent Proficiency rank it needs, its name, its price) is read from the game at runtime.
--
-- Reagent traits: the four traits of each reagent (38 reagents, game update 51), from LibAlchemy's
-- database, listed in the game's own order: trait i here is trait i of
-- GetItemLinkReagentTraitInfo(link, i), which is how the addon reads which traits a character
-- knows. That order comes from LazyAlchemyLearner's table, which was dumped from the game;
-- LibAlchemy's own order differs for 7 reagents, so its live table is used only for trait sets
-- (which pairs make a potion), never for knowledge. /alchtrain info checks the order against the game
-- on an English client.

local NS = TrainerCore_Target
NS.Data = NS.Data or {}
local Data = NS.Data

Data.SOLVENTS = {
    -- tier = { potion, poison }
    { 883,   75357 }, -- Natural Water / Grease (level 3)
    { 1187,  75358 }, -- Clear Water / Ichor (10)
    { 4570,  75359 }, -- Pristine Water / Slime (20)
    { 23265, 75360 }, -- Cleansed Water / Gall (30)
    { 23266, 75361 }, -- Filtered Water / Terebinthine (40)
    { 23267, 75362 }, -- Purified Water / Pitch-Bile (CP10)
    { 23268, 75363 }, -- Cloud Mist / Tarblack (CP50)
    { 64500, 75364 }, -- Star Dew / Night-Oil (CP100)
    { 64501, 75365 }, -- Lorkhan's Tears / Alkahest (CP150)
}

Data.REAGENTS = {
    [30148] = { "RavageMagicka", "HealAbsorption", "RestoreHealth", "Invisible" }, -- Blue Entoloma
    [30149] = { "Fracture", "RavageHealth", "Force", "RavageStamina" }, -- Stinkhorn
    [30151] = { "RavageHealth", "RavageMagicka", "RavageStamina", "Entrapment" }, -- Emetic Russula
    [30152] = { "Breach", "RavageHealth", "IncreasePower", "RavageMagicka" }, -- Violet Coprinus
    [30153] = { "Enervation", "Speed", "Invisible", "Unstoppable" }, -- Namira's Rot
    [30154] = { "Enervation", "RavageMagicka", "IncreaseSpellResist", "Detection" }, -- White Cap
    [30155] = { "RavageStamina", "RestoreHealth", "Hindrance", "Cowardice" }, -- Luminous Russula
    [30156] = { "Cowardice", "RavageStamina", "IncreaseArmor", "Enervation" }, -- Imp Stool
    [30157] = { "RestoreStamina", "IncreasePower", "HealAbsorption", "Speed" }, -- Blessed Thistle
    [30158] = { "Force", "RestoreMagicka", "Breach", "Critical" }, -- Lady's Smock
    [30159] = { "Critical", "Hindrance", "Detection", "Unstoppable" }, -- Wormwood
    [30160] = { "IncreaseSpellResist", "RestoreHealth", "Mending", "RestoreMagicka" }, -- Bugloss
    [30161] = { "RestoreMagicka", "IncreasePower", "RavageHealth", "Detection" }, -- Corn Flower
    [30162] = { "IncreasePower", "RestoreStamina", "Fracture", "Critical" }, -- Dragonthorn
    [30163] = { "IncreaseArmor", "RestoreHealth", "Cowardice", "RestoreStamina" }, -- Mountain Flower
    [30164] = { "RestoreHealth", "RestoreMagicka", "RestoreStamina", "Unstoppable" }, -- Columbine
    [30165] = { "RavageHealth", "Uncertainty", "Invisible", "HealAbsorption" }, -- Nirnroot
    [30166] = { "RestoreHealth", "Critical", "Entrapment", "DamageShield" }, -- Water Hyacinth
    [77581] = { "Fracture", "Uncertainty", "Detection", "Mending" }, -- Torchbug Thorax
    [77583] = { "Breach", "IncreaseArmor", "Protection", "Vitality" }, -- Beetle Scuttle
    [77584] = { "Hindrance", "Invisible", "DamageShield", "Defile" }, -- Spider Egg
    [77585] = { "RestoreHealth", "DamageShield", "LingeringHealth", "Vitality" }, -- Butterfly Wing
    [77587] = { "RavageStamina", "Vulnerability", "GradualRavageHealth", "Vitality" }, -- Fleshfly Larva
    [77589] = { "Vexation", "Speed", "Vulnerability", "LingeringHealth" }, -- Scrib Jelly
    [77590] = { "RavageHealth", "Protection", "GradualRavageHealth", "Defile" }, -- Nightshade
    [77591] = { "IncreaseSpellResist", "IncreaseArmor", "Protection", "Defile" }, -- Mudcrab Chitin
    [139019] = { "Mending", "Speed", "Vitality", "Protection" }, -- Powdered Mother of Pearl
    [139020] = { "IncreaseSpellResist", "Hindrance", "Vulnerability", "Defile" }, -- Clam Gall
    [150669] = { "Timidity", "RavageMagicka", "Vexation", "Detection" }, -- Chaurus Egg
    [150670] = { "Timidity", "RavageHealth", "RestoreMagicka", "Protection" }, -- Vile Coagulant
    [150671] = { "RestoreMagicka", "Uncertainty", "Heroism", "Speed" }, -- Dragon Rheum
    [150672] = { "Timidity", "Force", "GradualRavageHealth", "RestoreHealth" }, -- Crimson Nirnroot
    [150731] = { "LingeringHealth", "RestoreStamina", "Heroism", "Defile" }, -- Dragon's Blood
    [150789] = { "Heroism", "Vulnerability", "Invisible", "Vitality" }, -- Dragon's Bile
    [224357] = { "Heroism", "IncreasePower", "Mending", "DamageShield" }, -- Cultivated Cryptpods
    [224358] = { "Defile", "HealAbsorption", "Cowardice", "Entrapment" }, -- Daedra-Blood Maggots
    [224359] = { "Heroism", "RestoreStamina", "Force", "Detection" }, -- Fossilized Verminous Bones
    [224360] = { "Vexation", "HealAbsorption", "Defile", "Breach" }, -- Winter's Grave Tongue
}

-- Opposing traits cancel: a trait shared by two reagents has no effect, and is not learned, when
-- another reagent in the mix has its opposite (LibAlchemy's table).
Data.OPPOSITES = {}
for _, pair in ipairs({
    { "RestoreHealth", "RavageHealth" }, { "RestoreStamina", "RavageStamina" },
    { "RestoreMagicka", "RavageMagicka" }, { "Detection", "Invisible" }, { "Heroism", "Timidity" },
    { "LingeringHealth", "GradualRavageHealth" }, { "IncreaseSpellResist", "Breach" },
    { "IncreasePower", "Cowardice" }, { "Vitality", "Defile" }, { "Force", "Enervation" },
    { "Unstoppable", "Entrapment" }, { "IncreaseArmor", "Fracture" }, { "Speed", "Hindrance" },
    { "DamageShield", "HealAbsorption" }, { "Protection", "Vulnerability" },
    { "Critical", "Uncertainty" }, { "Mending", "Vexation" },
}) do
    Data.OPPOSITES[pair[1]], Data.OPPOSITES[pair[2]] = pair[2], pair[1]
end
