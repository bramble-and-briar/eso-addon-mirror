--[[
  Tamriel Splits — default splits from share codes
  Paste share codes here (Settings > Splits > Export splits), one per line, each in quotes with a comma.
  These become the built-in splits for that instance and difficulty, replacing the simple boss list
  in Data.lua, and including split names, "Ends when" types and trigger text.

  - A code for one difficulty is also used for the other one if that one has no code of its own
    (normal trials automatically drop the "Trial complete" split).
  - Places not in Data.lua are added as new built-in instances under the type in the code.
  - Players' own edits and records are never changed; "Restore built-in splits" gives these.

  Example:
    TamrielSplits.DefaultSplitCodes = {
        "TS1~Fungal Grotto I~dungeon~v~War Chief Ozozai^boss^~Kra'gh the Dreugh King^boss^",
        "TS1~Dreadsail Reef~trial~v~Lylanar & Turlassil^boss^Lylanar, Turlassil~Reef Guardian^boss^~...",
    }
]]

TamrielSplits = TamrielSplits or {}
local TS = TamrielSplits

TS.DefaultSplitCodes = {
    -------------------------------------------------------------------------------------------------
    -- Dungeons
    -------------------------------------------------------------------------------------------------
    "TS1~Fungal Grotto I~dungeon~n~Trash^pull^~Tazkad the Packmaster^boss^^all^combatEnd^~Trash^pull^~War Chief Ozozai^boss^^all^combatEnd^~Trash^pull^~Broodbirther^boss^^all^combatEnd^~Trash^pull^~Clatterclaw^boss^^all^combatEnd^~Trash^pull^~Kra'gh the Dreugh King^boss^^all^combatEnd^",
    "TS1~Fungal Grotto II~dungeon~n~Trash^pull^~Mephala's Fang^boss^^all^combatEnd^~Trash^pull^~Gamyne Bandu^boss^^all^combatEnd^~Trash^pull^~Ciirenas the Shepherd^boss^^all^combatEnd^~Trash^pull^~Spawn of Mephala^boss^^all^combatEnd^~Trash^pull^~Reggr Dark-Dawn^boss^^all^combatEnd^~Trash^pull^~Vila Theran^boss^^all^combatEnd^",
    "TS1~Spindleclutch I~dungeon~n~Trash^pull^~Spindlekin^boss^^all^combatEnd^~Trash^pull^~Swarm Mother^boss^^all^combatEnd^~Trash^pull^~Cerise the Widow-Maker^boss^Cerise the Widow-Maker^all^combatEnd^~Trash^pull^~Big Rabbu^boss^Big Rabbu^all^combatEnd^~Trash^pull^~The Whisperer^boss^^all^combatEnd^",
    "TS1~Banished Cells I~dungeon~n~Trash^pull^~Cell Haunter^boss^^all^combatEnd^~Trash^pull^~Shadowrend^boss^^all^combatEnd^~Trash^pull^~Angata the Clannfear Handler^boss^^all^combatEnd^~Trash^pull^~Skeletal Destroyer^boss^^all^combatEnd^~Trash^pull^~High Kinlord Rilis^boss^^all^combatEnd^",
    "TS1~Banished Cells II~dungeon~n~Trash^pull^~Keeper Areldur^boss^^all^combatEnd^~Trash^pull^~Maw of the Infernal^boss^^all^combatEnd^~Trash^pull^~Keeper Voranil^boss^^all^combatEnd^~Trash^pull^~Keeper Imiril^boss^^all^combatEnd^~Trash^pull^~Sister Sihna^boss^Sister Sihna, Sister Vera^all^combatEnd^~Trash^pull^~High Kinlord Rilis^boss^^all^combatEnd^",
    -- Darkshade Caverns I
    -- Darkshade Caverns II
    -- Elden Hollow I
    -- Elden Hollow II
    -- Wayrest Sewers I
    -- Wayrest Sewers II
    -- Crypt of Hearts I
    -- Crypt of Hearts II
    "TS1~City of Ash I~dungeon~v~Trash^pull^~Infernal Guardian^boss^^all^combatEnd^~Trash^pull^~Golor the Banekin Handler^boss^^all^combatEnd^~Trash^pull^~Warden of the Shrine^boss^^all^combatEnd^~Trash^pull^~Dark Ember^boss^^all^combatEnd^~Rothariel Flameheart^boss^^all^combatEnd^~Razor Master Erthas^boss^^all^combatEnd^",
    -- City of Ash II
    -- Arx Corinium
    -- Direfrost Keep
    -- Volenfell
    -- Tempest Island
    -- Blessed Crucible
    -- Selene's Web
    -- Vaults of Madness
    -- Imperial City Prison
    -- White-Gold Tower
    -- Cradle of Shadows
    -- Ruins of Mazzatun
    -- Bloodroot Forge
    -- Falkreath Hold
    -- Fang Lair
    -- Scalecaller Peak
    -- March of Sacrifices
    -- Moon Hunter Keep
    -- Depths of Malatar
    -- Frostvault
    -- Lair of Maarselok
    -- Moongrave Fange
    -- Icereach
    -- Unhallowed Grave
    -- Castle Thorn
    -- Stone Garden
    -- Black Drake Villa
    -- The Cauldron
    -- Red Petal Bastion
    -- The Dread Cellar
    -- Coral Aerie
    -- Shipwright's Regret
    -- Earthen Root Enclave
    -- Graven Deep
    -- Bal Sunnar
    -- Scrivener's Hall
    -- Oathsworn Pit
    -- Bedlam Veil
    -- Exiled Redoubt
    -- Lep Seclusa

    -------------------------------------------------------------------------------------------------
    -- Trials
    -------------------------------------------------------------------------------------------------
    -- Hel Ra Citadel
    -- Aetherian Archive
    -- Sanctum Ophidia
    -- Maw of Lorkhaj
    -- Halls of Fabrication
    -- Asylum Sanctorium
    -- Cloudrest
    -- Sunspire
    -- Kyne's Aegis
    -- Rockgrove
    -- Dreadsail Reef
    -- Sanity's Edge
    -- Lucent Citadel
    -- Ossein Cage
    -------------------------------------------------------------------------------------------------
    -- Arenas
    -------------------------------------------------------------------------------------------------
    -- Dragonstar Arena
    -- Maelstrom Arena
    -- Blackrose Prison
    -- Vateshran Hollows
    -- Infinite Archive
}
