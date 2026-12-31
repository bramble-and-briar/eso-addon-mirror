-- AttunableStationChecklistData.lua: where each craftable set's crafting site is. The one table the
-- add-on ships; the game gives the rest (which sets exist, their names, the names of zones and wayshrines).
-- Sources and the cross-check: README.md, "Where the table comes from".
local ASC = AttunableStationChecklist
local Data = {}

-- One row per crafting site: item set id, zone id, the nearest wayshrine's node index (0: none), the site's name,
-- the map that shows the site best, and its place on that map (0 to 1 from the left, 0 to 1 from the top).
-- Orgnum's Scales: the door to its room, on the map of The Earth Forge.
Data.SITES = {
    -- Alik'r Desert
    { 82, 104, 155, "Alezer Kotu", 30, 0.353, 0.563 }, -- Alessia's Bulwark
    { 81, 104, 137, "Rkulftzel", 30, 0.594, 0.378 }, -- Song of Lamae
    { 44, 104, 58, "Artisan's Oasis", 30, 0.569, 0.535 }, -- Vampire's Kiss
    -- Apocrypha
    { 697, 1413, 546, "Versicolor Carrels", 2275, 0.286, 0.451 }, -- Seeker Synthesis
    { 695, 1413, 542, "Artisan's Hermitage", 2275, 0.657, 0.481 }, -- Shattered Fate
    -- Artaeum
    { 386, 1027, 360, "Artaeum Craftworks", 1429, 0.625, 0.498 }, -- Sload's Semblance
    -- Auridon
    { 54, 381, 175, "Beacon Falls", 143, 0.475, 0.136 }, -- Ashen Grip
    { 37, 381, 177, "Eastshore Islets Camp", 143, 0.709, 0.853 }, -- Death's Wind
    { 40, 381, 121, "Hightide Keep", 143, 0.732, 0.489 }, -- Night's Silence
    -- Bangkorai
    { 80, 92, 39, "Wethers' Cleft", 20, 0.588, 0.615 }, -- Hunding's Rage
    { 51, 92, 34, "Silaseli Ruins", 20, 0.571, 0.252 }, -- Night Mother's Gaze
    { 79, 92, 35, "Viridian Hideaway", 20, 0.713, 0.371 }, -- Willow's Path
    -- Blackreach: Arkthzand Cavern
    { 541, 1208, 446, "Philosopher's Cradle", 1850, 0.084, 0.563 }, -- Aetherial Ascension
    -- Blackreach: Greymoor Caverns
    { 506, 1161, 430, "Parasite's Cave", 1747, 0.081, 0.464 }, -- Spell Parasite
    -- Blackwood
    { 584, 1261, 461, "Pentric Run", 1887, 0.455, 0.285 }, -- Diamond's Victory
    { 583, 1261, 483, "Sariellen's Sword", 1887, 0.640, 0.425 }, -- Heartland Conqueror
    { 582, 1261, 484, "Withered Root", 1887, 0.707, 0.791 }, -- Hist Whisperer
    -- Clockwork City
    { 352, 980, 337, "Restricted Brassworks", 1348, 0.277, 0.557 }, -- Fortified Brass
    { 351, 980, 339, "The Refurbishing Yard", 1313, 0.669, 0.537 }, -- Innate Axiom
    { 353, 980, 338, "Pavilion of Artifice", 1313, 0.498, 0.701 }, -- Mechanical Acuity
    -- Coldharbour
    { 73, 347, 135, "Font of Schemes", 255, 0.391, 0.824 }, -- Oblivion's Foe
    { 74, 347, 133, "Deathspinner's Lair", 255, 0.640, 0.673 }, -- Spectre's Eye
    -- Craglorn
    { 161, 888, 234, "Atelier of the Twice-Born Star", 1126, 0.375, 0.412 }, -- Twice-Born Star
    { 148, 888, 217, "Lanista's Waystation", 1126, 0.493, 0.486 }, -- Way of the Arena
    -- Cyrodiil
    { 480, 181, 0, "Vlastarus Armory", 16, 0.301, 0.666 }, -- Critical Riposte
    { 482, 181, 0, "Cropsford Armory", 16, 0.671, 0.641 }, -- Dauntless Combatant
    { 481, 181, 0, "Bruma Armory", 16, 0.482, 0.184 }, -- Unchained Aggressor
    -- Deshaan
    { 43, 57, 32, "Berezan's Mine", 13, 0.394, 0.393 }, -- Armor of the Seducer
    { 75, 57, 24, "Lake Hlaalu Retreat", 13, 0.178, 0.481 }, -- Torug's Pact
    { 38, 57, 205, "Avayan's Farm", 13, 0.663, 0.401 }, -- Twilight's Embrace
    -- Eastmarch
    { 82, 101, 95, "Hammerhome", 61, 0.738, 0.672 }, -- Alessia's Bulwark
    { 81, 101, 89, "Tinkerer Tobin's Workshop", 61, 0.478, 0.488 }, -- Song of Lamae
    { 44, 101, 93, "Crimson Kada's Crafting Cavern", 61, 0.348, 0.572 }, -- Vampire's Kiss
    -- Eyevea
    { 87, 267, 215, "Mara's Eye Manufactory", 108, 0.320, 0.443 }, -- Eyes of Mara
    { 95, 267, 215, "Shalidor's Cursed Manufactory", 108, 0.561, 0.714 }, -- Shalidor's Curse
    -- Fargrave
    { 612, 1283, 489, "Forgotten Feretory", 2082, 0.280, 0.551 }, -- Iron Flask
    -- Galen
    { 677, 1383, 528, "Fort Avrippe", 2212, 0.140, 0.355 }, -- Chimera's Rebuke
    { 679, 1383, 527, "Oaken Forge", 2212, 0.412, 0.354 }, -- Claw of the Forest Wraith
    { 678, 1383, 530, "Old Port Mornard", 2212, 0.392, 0.698 }, -- Old Growth Brewer
    -- Glenumbra
    { 54, 3, 7, "Par Molag", 1, 0.684, 0.121 }, -- Ashen Grip
    { 37, 3, 1, "Chill House", 1, 0.364, 0.601 }, -- Death's Wind
    { 40, 3, 216, "Mesanthano's Tower", 1, 0.793, 0.393 }, -- Night's Silence
    -- Gold Coast
    { 240, 823, 254, "Marja's Mill", 1006, 0.755, 0.272 }, -- Kvatch Gladiator
    { 242, 823, 254, "Colovian Revolt Forge Yard", 1006, 0.318, 0.175 }, -- Pelinal's Wrath
    { 241, 823, 251, "Strid River Artisans Camp", 1006, 0.542, 0.722 }, -- Varen's Legacy
    -- Grahtwood
    { 43, 383, 164, "Temple of the Eight", 9, 0.448, 0.400 }, -- Armor of the Seducer
    { 75, 383, 165, "Fisherman's Isle", 9, 0.853, 0.756 }, -- Torug's Pact
    { 38, 383, 169, "Vineshade Lodge", 9, 0.690, 0.625 }, -- Twilight's Embrace
    -- Greenshade
    { 78, 108, 154, "Rootwatch Tower", 300, 0.360, 0.525 }, -- Hist Bark
    { 48, 108, 148, "Arananga", 300, 0.568, 0.709 }, -- Magnus' Gift
    { 41, 108, 151, "Lanalda Pond", 300, 0.405, 0.266 }, -- Whitestrake's Retribution
    -- Hew's Bane
    { 225, 816, 257, "No Shira Workshop", 994, 0.644, 0.780 }, -- Clever Alchemist
    { 226, 816, 255, "The Lost Pavilion", 994, 0.418, 0.455 }, -- Eternal Hunt
    { 224, 816, 257, "Forebear's Junction", 994, 0.386, 0.727 }, -- Tava's Favor
    -- High Isle
    { 642, 1318, 511, "Hidden Foundry", 2114, 0.650, 0.362 }, -- Druid's Braid
    { 640, 1318, 503, "Steadfast Hammer and Saw", 2114, 0.340, 0.800 }, -- Order's Wrath
    { 641, 1318, 507, "Stonelore Forge and Craft", 2114, 0.424, 0.521 }, -- Serpent's Disdain
    -- Imperial City
    { 178, 584, 0, "Memorial Armory", 660, 0.461, 0.146 }, -- Armor Master
    { 176, 584, 0, "Nobles Armory", 660, 0.170, 0.656 }, -- Noble's Conquest
    { 177, 584, 0, "Arboretum Armory", 660, 0.749, 0.759 }, -- Redistributor
    -- Malabal Tor
    { 82, 58, 105, "Chancel of Divine Entreaty", 22, 0.637, 0.425 }, -- Alessia's Bulwark
    { 81, 58, 103, "Sleepy Senche Overlook", 22, 0.715, 0.658 }, -- Song of Lamae
    { 44, 58, 101, "Matthild's Last Venture", 22, 0.293, 0.611 }, -- Vampire's Kiss
    -- Murkmire
    { 408, 726, 375, "Sweet Breeze Overlook", 1484, 0.725, 0.441 }, -- Grave-Stake Collector
    { 410, 726, 379, "Ruined Village", 1484, 0.544, 0.626 }, -- Might of the Lost Legion
    { 409, 726, 376, "Deep Swamp Forge", 1484, 0.131, 0.430 }, -- Naga Shaman
    -- Northern Elsweyr
    { 437, 1086, 386, "Valenwood Border Artisan Camp", 1555, 0.163, 0.722 }, -- Coldharbour's Favorite
    { 438, 1086, 397, "Starlight Adeptorium", 1555, 0.363, 0.300 }, -- Senche-raht's Grit
    { 439, 1086, 382, "Rimmen Masterworks", 1555, 0.691, 0.331 }, -- Vastarie's Tutelage
    -- Reaper's March
    { 80, 382, 161, "Broken Arch", 256, 0.327, 0.725 }, -- Hunding's Rage
    { 51, 382, 156, "Old Town Cavern", 256, 0.352, 0.126 }, -- Night Mother's Gaze
    { 79, 382, 144, "Greenspeaker's Grove", 256, 0.333, 0.345 }, -- Willow's Path
    -- Rivenspire
    { 78, 20, 9, "Trader's Rest", 10, 0.525, 0.672 }, -- Hist Bark
    { 48, 20, 13, "Veawend Ede", 10, 0.488, 0.269 }, -- Magnus' Gift
    { 41, 20, 82, "Westwind Lighthouse", 10, 0.603, 0.154 }, -- Whitestrake's Retribution
    -- Shadowfen
    { 78, 117, 51, "Hatchling's Crown", 26, 0.628, 0.816 }, -- Hist Bark
    { 48, 117, 48, "Xal Haj-Ei Shrine", 26, 0.608, 0.230 }, -- Magnus' Gift
    { 41, 117, 78, "Weeping Wamasu Falls", 26, 0.296, 0.500 }, -- Whitestrake's Retribution
    -- Solstice
    { 810, 1502, 612, "Fellowship Forge", 2603, 0.759, 0.622 }, -- Fellowship's Fortitude
    { 808, 1502, 608, "Salt-Air Station", 2603, 0.727, 0.361 }, -- Shared Burden
    { 809, 1502, 594, "Tide-Born Foundry", 2603, 0.363, 0.397 }, -- Tide-Born Wildstalker
    -- Southern Elsweyr
    { 468, 1133, 403, "Cat's-Claw Station", 1654, 0.679, 0.653 }, -- Daring Corsair
    { 470, 1133, 406, "Fur-Forge Cove", 1654, 0.415, 0.398 }, -- New Moon Acolyte
    -- Stonefalls
    { 54, 41, 77, "Magmaflow Overlook", 7, 0.332, 0.663 }, -- Ashen Grip
    { 37, 41, 71, "Armature's Upheaval", 7, 0.511, 0.612 }, -- Death's Wind
    { 40, 41, 65, "Steamfont Cavern", 7, 0.769, 0.415 }, -- Night's Silence
    -- Stormhaven
    { 43, 19, 23, "Fisherman's Island", 12, 0.642, 0.587 }, -- Armor of the Seducer
    { 75, 19, 19, "Hammerdeath Workshop", 12, 0.415, 0.459 }, -- Torug's Pact
    { 38, 19, 15, "Windridge Warehouse", 12, 0.249, 0.308 }, -- Twilight's Embrace
    -- Summerset Isle
    { 385, 1011, 359, "Shimmerene Dockworks", 1349, 0.604, 0.390 }, -- Adept Rider
    { 387, 1011, 354, "Augury Basin", 1349, 0.257, 0.354 }, -- Nocturnal's Favor
    -- Telvanni Peninsula
    { 696, 1414, 535, "Tel Hlurag Ven", 2274, 0.677, 0.455 }, -- Telvanni Efficiency
    -- The Deadlands
    { 611, 1286, 494, "The Razorworks", 2021, 0.535, 0.706 }, -- Deadlands Demolisher
    { 610, 1286, 478, "Stormwright's Cleft", 2021, 0.905, 0.450 }, -- Wretched Vitality
    -- The Earth Forge
    { 92, 208, 0, "The Earth Forge", 583, 0.409, 0.233 }, -- Kagrenac's Hope
    { 84, 208, 0, "Pressure Room III", 583, 0.686, 0.464 }, -- Orgnum's Scales
    -- The Reach
    { 540, 1207, 442, "Druadach Redoubt", 1814, 0.399, 0.204 }, -- Legacy of Karth
    { 539, 1207, 447, "Red Eagle Redoubt", 1814, 0.588, 0.478 }, -- Red Eagle's Fury
    -- The Rift
    { 80, 103, 113, "Trollslayer's Gully", 125, 0.473, 0.576 }, -- Hunding's Rage
    { 51, 103, 118, "Eldbjorg's Hideaway", 125, 0.292, 0.328 }, -- Night Mother's Gaze
    { 79, 103, 111, "Smokefrost Vigil", 125, 0.748, 0.679 }, -- Willow's Path
    -- Tideholm
    { 469, 1133, 407, "Dragonguard Armory on Tideholm (needs the achievement Restoring the Order)", 1684, 0.553, 0.216 }, -- Ancient Dragonguard
    -- Vvardenfell
    { 323, 849, 276, "Marandus", 1060, 0.536, 0.668 }, -- Assassin's Guile
    { 324, 849, 329, "Randas Ancestral Tomb", 1060, 0.303, 0.434 }, -- Daedric Trickery
    { 325, 849, 282, "Zergonipal", 1060, 0.566, 0.280 }, -- Shacklebreaker
    -- West Weald
    { 764, 1443, 579, "Leftwheal Granary", 2427, 0.351, 0.529 }, -- Highland Sentinel
    { 763, 1443, 560, "Singer's Outpost", 2427, 0.416, 0.770 }, -- Tharriker's Strike
    { 765, 1443, 580, "Deserter's Lagoon", 2427, 0.637, 0.245 }, -- Threads of War
    -- Western Skyrim
    { 491, 1160, 417, "Dragon's Belly", 1719, 0.247, 0.453 }, -- Dragon's Appetite
    { 490, 1160, 418, "Hunter's House", 1719, 0.471, 0.585 }, -- Stuhn's Favor
    -- Wrothgar
    { 207, 684, 241, "Boreal Forge", 667, 0.289, 0.805 }, -- Law of Julianos
    { 219, 684, 237, "Morkuldin Forge", 667, 0.703, 0.441 }, -- Morkuldin
    { 208, 684, 237, "Malacath Statue", 667, 0.869, 0.546 }, -- Trial by Fire
}

-- Zones a wayshrine does not simply lead to, by zone id: how to get there. A row there shows this text.
Data.WAYS = {
    [181] = "Enter a Cyrodiil campaign. Your alliance must hold the town to use its armory.",
    [208] = "Finish the Fighters Guild quests. Then look for The Earth Forge on the Tamriel map, or take the portal in a Fighters Guild hall.",
    [267] = "Finish the Mages Guild quests. Then take the portal in a Mages Guild hall.",
    [584] = "Enter the Imperial City from the Campaigns menu.",
}

ASC.Data = Data
