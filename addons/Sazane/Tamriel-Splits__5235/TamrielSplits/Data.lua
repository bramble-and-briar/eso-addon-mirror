--[[
  Tamriel Splits — built-in split lists
  Keyed by the English zone name. Each entry is the boss list in run order.
  A row with several bosses ("A and B") is one fight; killing them fills that row.
  "@trial" marks the official trial completion as the final split.
  Zones not listed here learn their splits from your first run.
  Source: UESP wiki boss lists (dungeons) + trial achievements.
]]

TamrielSplits = TamrielSplits or {}
local TS = TamrielSplits

TS.Presets = {
    -- Base game dungeons
    ["Arx Corinium"]          = { "Ganakton the Tempest", "Sliklenia the Songstress", "Sellistrix the Lamia Queen" },
    ["Banished Cells I"]      = { "Shadowrend", "High Kinlord Rilis" },
    ["Banished Cells II"]     = { "Maw of the Infernal", "Keeper Imiril", "High Kinlord Rilis" },
    ["Blessed Crucible"]      = { "Nusana", "Kayd at-Sal", "Dynus Aralas", "Snagg gro-Mashul", "The Beast Master", "The Lava Queen" },
    ["City of Ash I"]         = { "Infernal Guardian", "Warden of the Shrine", "Razor Master Erthas" },
    ["City of Ash II"]        = { "Horvantud the Fire Maw", "Ash Titan", "Valkyn Skoria" },
    ["Crypt of Hearts I"]     = { "Archmaster Siniel", "Death's Leviathan", "Ilambris-Zaven and Ilambris-Athor" },
    ["Crypt of Hearts II"]    = { "Ruzozuzalpamaz", "Ilambris Amalgam", "Nerien'eth" },
    ["Darkshade Caverns I"]   = { "Foreman Llothan", "The Hive Lord", "Sentinel of Rkugamz" },
    ["Darkshade Caverns II"]  = { "Transmuted Hive Lord", "Grobull the Transmuted", "The Engine Guardian" },
    ["Direfrost Keep"]        = { "Guardian of the Flame", "Iceheart", "Drodda of Icereach" },
    ["Elden Hollow I"]        = { "Akash gra-Mal", "Chokethorn", "Canonreeve Oraneth" },
    ["Elden Hollow II"]       = { "Dark Root", "Murklight", "Bogdan the Nightflame" },
    ["Fungal Grotto I"]       = { "War Chief Ozozai", "Kra'gh the Dreugh King" },
    ["Fungal Grotto II"]      = { "Gamyne Bandu", "Spawn of Mephala", "Vila Theran" },
    ["Selene's Web"]          = { "Longclaw", "Foulhide", "Selene" },
    ["Spindleclutch I"]       = { "Swarm Mother", "The Whisperer" },
    ["Spindleclutch II"]      = { "Blood Spawn", "Praxin Douare", "Vorenor Winterbourne" },
    ["Tempest Island"]        = { "Valaran Stormcaller", "Stormfist", "Stormreeve Neidir" },
    ["Vaults of Madness"]     = { "Ulguna Soul-Reaver", "Grothdarr", "Iskra the Omen", "Mad Architect" },
    ["Volenfell"]             = { "Quintus Verres", "Tremorscale", "Guardian Council" },
    ["Wayrest Sewers I"]      = { "Investigator Garron", "Varaine Pellingare", "Allene Pellingare" },
    ["Wayrest Sewers II"]     = { "Malubeth the Scourger", "Garron the Returned", "Allene Pellingare and Varaine Pellingare" },

    -- DLC dungeons
    ["Imperial City Prison"]  = { "Ibomez the Flesh Sculptor", "Flesh Abomination", "Lord Warden Dusk" },
    ["White-Gold Tower"]      = { "The Adjudicator", "The Planar Inhibitor", "Molag Kena" },
    ["Cradle of Shadows"]     = { "Khephidaen", "Dranos Velador", "Velidreth" },
    ["Ruins of Mazzatun"]     = { "Mighty Chudan", "Xal-Nur the Slaver", "Tree-Minder Na-Kesh" },
    ["Bloodroot Forge"]       = { "Caillaoife", "Galchobhar", "Earthgore Amalgam" },
    ["Falkreath Hold"]        = { "Siege Mammoth", "Cernunnon", "Domihaus the Bloody-Horned" },
    ["Fang Lair"]             = { "Cadaverous Menagerie", "Caluurion", "Ulfnor", "Thurvokun" },
    ["Scalecaller Peak"]      = { "Orzun the Foul-Smelling and Rinaerus the Rancid", "Matriarch Aldis", "Zaan the Scalecaller" },
    ["March of Sacrifices"]   = { "Aghaedh of the Solstice", "Tarcyr", "Balorgh" },
    ["Moon Hunter Keep"]      = { "Jailer Melitus", "Hedge Maze Guardian", "Mylenne Moon-Caller", "Archivist Ernarde", "Vykosa the Ascendant" },
    ["Depths of Malatar"]     = { "The Scavenging Maw", "The Weeping Woman", "The Dark Orb", "King Narilmor", "The Symphony of Blades" },
    ["Frostvault"]            = { "Icestalker", "Warlord Tzogvin", "The Vault Protector", "Rizzuk Bonechill", "The Stonekeeper" },
    ["Lair of Maarselok"]     = { "Selene's Claws", "Selene's Fangs", "Azureblight Lurcher", "Azureblight Cancroid", "Maarselok" },
    ["Moongrave Fane"]        = { "Risen Ruins", "Dro'zakar", "Kujo Kethba", "Nisaazda", "Grundwulf" },
    ["Icereach"]              = { "Kjarg the Tuskscraper", "Sister Skelga", "Vearogh the Shambler", "Stormborn Revenant", "Mother Ciannait" },
    ["Unhallowed Grave"]      = { "Eternal Aegis", "Hakgrym the Howler", "Keeper of the Kiln", "Ondagore the Mad", "Kjalnar Tombskald" },
    ["Castle Thorn"]          = { "Dread Tindulra", "Blood Twilight", "Vaduroth", "Talfyg", "Lady Thorn" },
    ["Stone Garden"]          = { "Exarch Kraglen", "Stone Behemoth", "Arkasis the Mad Alchemist" },
    ["Black Drake Villa"]     = { "Kinras Ironeye", "Captain Geminus", "Pyroturge Encratis" },
    ["The Cauldron"]          = { "Oxblood the Depraved", "Taskmaster Viccia", "Molten Guardian", "Baron Zaudrus" },
    ["The Dread Cellar"]      = { "Scorion Broodlord", "Cyronin Artellian", "Magma Incarnate" },
    ["Red Petal Bastion"]     = { "Rogerain the Sly", "Eliam Merick", "Prior Thierric Sarazen" },
    ["Coral Aerie"]           = { "Maligalig", "Sarydil", "Varallion" },
    ["Shipwright's Regret"]   = { "Foreman Bradiggan", "Nazaray", "Captain Numirril" },
    ["Earthen Root Enclave"]  = { "Corruption of Stone", "Corruption of Root", "Archdruid Devyric" },
    ["Graven Deep"]           = { "The Euphotic Gatekeeper", "Varzunon", "Zelvraak the Unbreathing" },
    ["Scrivener's Hall"]      = { "Riftmaster Naqri", "Ozezan the Inferno", "Valinna" },
    ["Bal Sunnar"]            = { "Kovan Giryon", "Roksa the Warped", "Matriarch Lladi Telvanni" },
    ["Bedlam Veil"]           = { "Shattered Champion", "Darkshard", "The Blind" },
    ["Oathsworn Pit"]         = { "Packmaster Rethelros", "Anthelmir", "Aradros the Awakened" },
    ["Exiled Redoubt"]        = { "Executioner Jerensi", "Prime Sorcerer Vandorallen", "Squall of Retribution" },
    ["Lep Seclusa"]           = { "Garvin the Tracker", "Noriwen", "Orpheon the Tactician" },

    -- Trials
    ["Hel Ra Citadel"]        = { "Ra Kotu", "Yokeda Rok'dun and Yokeda Kai", "The Warrior", "@trial" },
    ["Aetherian Archive"]     = { "Lightning Storm Atronach", "Foundation Stone Atronach", "Varlariel", "The Mage", "@trial" },
    ["Sanctum Ophidia"]       = { "Possessed Mantikora", "Stonebreaker", "Ozara", "The Serpent", "@trial" },
    ["Maw of Lorkhaj"]        = { "Zhaj'hassa the Forgotten", "Vashai and S'kinrai", "Rakkhat", "@trial" },
    ["Halls of Fabrication"]  = { "Hunter-Killer Negatrix and Hunter-Killer Positrox", "Pinnacle Factotum", "Archcustodian", "Assembly General", "@trial" },
    ["Asylum Sanctorium"]     = { "Saint Olms the Just", "@trial" },
    ["Cloudrest"]             = { "Z'Maja", "@trial" },
    ["Sunspire"]              = { "Lokkestiiz", "Yolnahkriin", "Nahviintaas", "@trial" },
    ["Kyne's Aegis"]          = { "Yandir the Butcher", "Captain Vrol", "Lord Falgravn", "@trial" },
    ["Rockgrove"]             = { "Oaxiltso", "Flame-Herald Bahsei", "Xalvakka", "@trial" },
    ["Dreadsail Reef"]        = { "Lylanar and Turlassil", "Reef Guardian", "Tideborn Taleria", "@trial" },
    ["Sanity's Edge"]         = { "Exarchanic Yaseyla", "Archwizard Twelvane", "Ansuul the Tormentor", "@trial" },
    ["Lucent Citadel"]        = { "Count Ryelaz and Zilyesset", "Orphic Shattered Shard", "@trial" },
    ["Ossein Cage"]           = { "Shaper of Flesh", "Jynorah and Skorkhif", "Overfiend Kazpian", "@trial" },
}

-- Arenas: no built-in split lists (they're round-based); splits are learned or set up in the editor.
TS.Arenas = {
    ["Dragonstar Arena"] = true,
    ["Maelstrom Arena"] = true,
    ["Blackrose Prison"] = true,
    ["Vateshran Hollows"] = true,
    ["Infinite Archive"] = true,
}

-- Release order, used to sort the editor's lists. Places not listed here go last.
TS.ReleaseOrder = {
    -- Base game (2014): version I dungeons, then version II
    "Fungal Grotto I", "Fungal Grotto II", "Spindleclutch I", "Spindleclutch II", "Banished Cells I", "Banished Cells II", "Darkshade Caverns I", "Darkshade Caverns II", "Elden Hollow I", "Elden Hollow II",
    "Wayrest Sewers I", "Wayrest Sewers II", "Crypt of Hearts I", "Crypt of Hearts II", "City of Ash I", "City of Ash II", "Arx Corinium", "Direfrost Keep",
    "Volenfell", "Tempest Island", "Blessed Crucible", "Selene's Web", "Vaults of Madness",
      
    -- DLC dungeons
    "Imperial City Prison", "White-Gold Tower",              -- Imperial City (2015)
    "Cradle of Shadows", "Ruins of Mazzatun",                -- Shadows of the Hist (2016)
    "Bloodroot Forge", "Falkreath Hold",                     -- Horns of the Reach (2017)
    "Fang Lair", "Scalecaller Peak",                         -- Dragon Bones (2018)
    "March of Sacrifices", "Moon Hunter Keep",               -- Wolfhunter (2018)
    "Depths of Malatar", "Frostvault",                       -- Wrathstone (2019)
    "Lair of Maarselok", "Moongrave Fane",                   -- Scalebreaker (2019)
    "Icereach", "Unhallowed Grave",                          -- Harrowstorm (2020)
    "Castle Thorn", "Stone Garden",                          -- Stonethorn (2020)
    "Black Drake Villa", "The Cauldron",                     -- Flames of Ambition (2021)
    "Red Petal Bastion", "The Dread Cellar",                 -- Waking Flame (2021)
    "Coral Aerie", "Shipwright's Regret",                    -- Ascending Tide (2022)
    "Earthen Root Enclave", "Graven Deep",                   -- Lost Depths (2022)
    "Bal Sunnar", "Scrivener's Hall",                        -- Scribes of Fate (2023)
    "Oathsworn Pit", "Bedlam Veil",                          -- Scions of Ithelia (2024)
    "Exiled Redoubt", "Lep Seclusa",                         -- Fallen Banners (2025)
    -- Trials
    "Hel Ra Citadel", "Aetherian Archive", "Sanctum Ophidia", "Maw of Lorkhaj", "Halls of Fabrication",
    "Asylum Sanctorium", "Cloudrest", "Sunspire", "Kyne's Aegis", "Rockgrove", "Dreadsail Reef",
    "Sanity's Edge", "Lucent Citadel", "Ossein Cage",
    -- Arenas
    "Dragonstar Arena", "Maelstrom Arena", "Blackrose Prison", "Vateshran Hollows", "Infinite Archive",
}
