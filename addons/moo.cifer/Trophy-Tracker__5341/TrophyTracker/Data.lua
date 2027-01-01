TrophyTracker = TrophyTracker or {}

-- Creature and location data summarised from the UESP wiki (en.uesp.net, CC BY-SA).
--
-- name       Trophy item name. Also the key used in saved variables, so don't rename.
-- enemy      Text for the "Enemy" column.
-- match      Whole words looked for anywhere in an enemy's name: "wolf" matches
--            "Dire Wolf" but not "Werewolf". The longest match wins, so "Ice Wraith"
--            is never counted as a "Wraith".
-- exact      Full names of enemies that `match` can't identify.
-- locations  Known places to find them (not exhaustive).
--
-- Write match/exact in lower case, with apostrophes removed and hyphens as spaces.
TrophyTracker.ACHIEVEMENTS = {
    {
        name = "Atronach Element Collector",
        trophies = {
            { name = "Smoldering Ember Heart", enemy = "Flame Atronach", match = { "flame atronach" },
              locations = { "Alik'r Desert", "Vvardenfell", "Abandoned Mine", "Mehrunes' Spite", "City of Ash I & II", "The Banished Cells II", "Aetherian Archive" } },
            { name = "Fleshy Symbiont", enemy = "Flesh Atronach", match = { "flesh atronach" },
              exact = { "dread flesh colossus", "the iron swathed glutton" },
              locations = { "Malabal Tor", "Alik'r Desert", "Village of the Lost", "Crypt of Hearts" } },
            { name = "Everfrost", enemy = "Frost Atronach", match = { "frost atronach" },
              locations = { "Craglorn", "Alik'r Desert" } },
            { name = "Crackling Lodestone", enemy = "Storm Atronach", match = { "storm atronach" },
              locations = { "Craglorn", "Rubble Butte", "Vault of Umbrage" } },
        },
    },
    {
        name = "Chitin Accumulator",
        trophies = {
            { name = "Petrified Spider Egg", enemy = "Spider", match = { "spider", "spindlekin" },
              locations = { "Grahtwood", "Wrothgar", "Bonerock Cavern", "Entila's Folly", "Mephala's Nest", "Old Orsinium", "Spindleclutch I", "Fungal Grotto II", "Crypt of Hearts II", "Cradle of Shadows" } },
            { name = "Calcified Cuttle", enemy = "Kwama", match = { "kwama" }, exact = { "the hive lord" },
              locations = { "Stonefalls", "Vvardenfell", "Matus-Akin Egg Mine", "Darkshade Caverns I & II" } },
            { name = "Razor-Edged Mandible", enemy = "Shalk, Thunderbug, Assassin Beetle",
              match = { "shalk", "thunderbug", "assassin beetle", "nix ox" }, exact = { "old stomper" },
              locations = { "Stonefalls", "Greenshade", "Khenarthi's Roost", "Gold Coast", "Vvardenfell", "Bad Man's Hallows", "Lost City of the Na-Totambu" } },
            { name = "Luminous Blood Sac", enemy = "Hoarvor", match = { "hoarvor" }, exact = { "bloatgut" },
              locations = { "Coldharbour", "Grahtwood", "Greenshade", "Bad Man's Hallows", "Selene's Web" } },
            { name = "Polished Shell Shard", enemy = "Mudcrab", match = { "mudcrab" },
              locations = { "Auridon", "Khenarthi's Roost", "Wayrest Sewers I", "Ruins of Mazzatun" } },
            { name = "Prized Barb", enemy = "Scorpion", match = { "scorpion" },
              locations = { "Reaper's March", "Hew's Bane", "Scorpion Ravine" } },
            { name = "Multifaceted Eye", enemy = "Nix-Hound", match = { "nix hound" },
              exact = { "tarra suj", "nilthog the unbroken" },
              locations = { "Stonefalls", "Bal Foyen", "Deshaan", "Vvardenfell", "Emberflint Mine", "Pulk", "Zainsipilu", "Dragonstar Arena" } },
            { name = "Gossamer Winglet", enemy = "Wasp", match = { "wasp" },
              locations = { "Greenshade", "Reaper's March", "Shadowfen", "Entila's Folly", "Silent Mire" } },
        },
    },
    {
        name = "Dwarven Secrets Gatherer",
        trophies = {
            { name = "Perfectly Balanced Gyro", enemy = "Dwarven Sphere", match = { "dwarven sphere", "cutting sphere" },
              locations = { "Inner Sea Armature", "Klathzgar", "Lower Bthanual", "Nchuleft Depths", "Nchuleftingth", "Volenfell", "Darkshade Caverns I & II" } },
            { name = "Whirring Dynamo", enemy = "Dwarven Spider", match = { "dwarven spider", "refabricated spider" },
              locations = { "Stros M'Kai", "Vvardenfell", "Aldunz", "Bthzark", "Klathzgar", "Lower Bthanual", "Mzithumz", "Mzulft", "Nchuleftingth", "Razak's Wheel", "Rkindaleft", "Yldzuun", "Volenfell", "Darkshade Caverns I & II", "Halls of Fabrication" } },
        },
    },
    {
        name = "Monstrous Component Collector",
        trophies = {
            { name = "Werewolf's Cameo", enemy = "Werewolf", match = { "werewolf" },
              exact = { "arienne kerbol", "camlorn refugee" },
              locations = { "Glenumbra", "Aldcroft", "Bangkorai", "Argent Mine", "Hircine's Haunt", "Silumm", "Weeping Wind Cave" } },
            { name = "Nose Shackle", enemy = "Ogrim", match = { "ogrim" },
              locations = { "Bangkorai", "Coldharbour", "Ashalmawia", "Ashurnibibi", "Obsidian Scar", "Sanguine's Demesne" } },
            { name = "Troll Skull", enemy = "Troll", match = { "troll" },
              locations = { "Grahtwood", "Wrothgar", "Vvardenfell", "Exarch's Stronghold", "Troll's Toothpick" } },
            { name = "Ogre Toe Ring", enemy = "Ogre", match = { "ogre" },
              locations = { "Bonesnap Ruins", "Maw of Lorkhaj" } },
            { name = "Stony Heart", enemy = "Gargoyle", match = { "gargoyle" },
              locations = { "The Shadow Cleft" } },
            { name = "Second Skin", enemy = "Lamia", match = { "lamia" },
              locations = { "Loriasel", "Sea Cave", "The Underroot", "Arx Corinium", "Tempest Island" } },
            { name = "Flawless Tail Feather", enemy = "Harpy", match = { "harpy" },
              locations = { "Glenumbra", "Alik'r Desert", "Ilessan Tower", "Hircine's Hunting Grounds", "The Howling Sepulchers", "Blackheart Haven" } },
        },
    },
    {
        name = "Nature Collector",
        trophies = {
            { name = "Primal Sproutling", enemy = "Spriggan", match = { "spriggan" },
              locations = { "Bangkorai", "Eastmarch", "Greenshade", "Elden Root", "Hectahame Grotto" } },
            { name = "Lashing Tentacle", enemy = "Strangler", match = { "strangler" },
              locations = { "Malabal Tor", "Elden Root", "Elden Hollow I", "City of Ash II" } },
            { name = "Brass Anklets", enemy = "Nereid", match = { "nereid" },
              locations = { "Reaper's March", "Elden Root", "Zenithar's Abbey" } },
            { name = "Imp's Effigy", enemy = "Imp", match = { "imp" },
              locations = { "Glenumbra", "Broken Helm Hollow", "Toothmaul Gully" } },
            { name = "Icebound Vertebra", enemy = "Ice Wraith", match = { "ice wraith" },
              locations = { "Wrothgar", "Hall of the Dead", "Mistwatch Crevasse" } },
            { name = "Knotted Heart", enemy = "Lurcher", match = { "lurcher" },
              locations = { "Rootwater Grove", "Arx Corinium" } },
            { name = "Glowing Remnant", enemy = "Wisp", match = { "wisp" },
              locations = { "Bangkorai", "Grahtwood", "Greenshade", "Shadowfen", "Crow's Wood", "The Chill Hollow" } },
        },
    },
    {
        name = "Oblivion Shard Gatherer",
        trophies = {
            { name = "Banekin Horn", enemy = "Banekin", match = { "banekin" },
              locations = { "Stonefalls", "Deshaan", "Coldharbour", "Mehrunes' Spite", "Obsidian Scar", "Sanguine's Demesne", "The Banished Cells I", "City of Ash I", "Crypt of Hearts I", "Vaults of Madness" } },
            { name = "Daedric Dewclaw", enemy = "Clannfear", match = { "clannfear" },
              locations = { "Stonefalls", "Eastmarch", "Reaper's March", "Vvardenfell", "Ashalmawia", "The Banished Cells I & II" } },
            { name = "Burning Daedroth Eye", enemy = "Daedroth", match = { "daedroth" }, exact = { "the ancient one" },
              locations = { "Bangkorai", "Rivenspire", "Coldharbour", "Harena Hypogeum", "Vaults of Madness" } },
            { name = "Blighted Iron Collar", enemy = "Scamp", match = { "scamp" },
              locations = { "Stonefalls", "Stormhaven", "Vvardenfell", "Emberflint Mine", "Wormroot Depths", "Bal Ur", "The Banished Cells I", "City of Ash I & II", "Elden Hollow II" } },
            { name = "Spider's Crown", enemy = "Spider Daedra", match = { "spider daedra" },
              locations = { "Shrine of Kyne" } },
        },
    },
    {
        name = "Tamriel Beast Collector",
        trophies = {
            { name = "Shimmering Alit Bezoar", enemy = "Alit", match = { "alit" },
              locations = { "Stonefalls", "Ebonheart", "Elden Hollow I", "Darkshade Caverns I" } },
            { name = "Magnificent Bat Pelt", enemy = "Giant Bat", match = { "giant bat", "werebat" },
              locations = { "Rivenspire", "Ondil", "Shademist Moors" } },
            { name = "Gnarled Bear Claw", enemy = "Bear", match = { "bear" },
              locations = { "Auridon", "Greenshade", "The Rift", "Serpent Hollow Cave" } },
            { name = "Wolf's Tooth Necklace", enemy = "Wolf", match = { "wolf" },
              locations = { "Auridon", "Bangkorai", "Betnikh", "Bleakrock Isle", "Eastmarch", "Glenumbra", "Grahtwood", "Stros M'Kai" } },
            { name = "Cat's Claw", enemy = "Senche-Tiger, Sabre Cat, Lion",
              match = { "senche tiger", "sabre cat", "lion", "lioness" },
              locations = { "Greenshade", "Reaper's March", "Eastmarch", "The Rift", "Volenfell", "City of Ash II" } },
            { name = "Inert Egg", enemy = "Giant Snake", match = { "giant snake" },
              locations = { "Auridon", "Arx Corinium" } },
            { name = "Malformed Kagouti Tusk", enemy = "Kagouti", match = { "kagouti" }, exact = { "king razor tusk" },
              locations = { "Deshaan", "Shadowfen", "Vvardenfell", "Zainsipilu", "Nchuleftingth", "Dragonstar Arena" } },
            { name = "Huge Mammoth's Tooth", enemy = "Mammoth", match = { "mammoth" },
              locations = { "Eastmarch", "The Rift" } },
            { name = "Buzzing Spine", enemy = "Wamasu", match = { "wamasu" },
              locations = { "Shadowfen" } },
            { name = "Bile Gilt", enemy = "Netch", match = { "netch" }, exact = { "cavern patriarch", "ozzacha" },
              locations = { "Bal Foyen", "Stonefalls", "Darkshade Caverns I" } },
            { name = "Cruel Collar", enemy = "Jackal", match = { "jackal" },
              locations = { "Craglorn" } },
            { name = "Scaly Durzog Hide", enemy = "Durzog", match = { "durzog" },
              locations = { "Deshaan", "Reaper's March", "Wrothgar", "Vvardenfell", "Bonesnap Ruins", "Divad's Chagrin Mine", "Toothmaul Gully", "Fungal Grotto I", "Blessed Crucible" } },
        },
    },
    {
        name = "Undead Hoarder",
        trophies = {
            { name = "Hand of Glory", enemy = "Zombie", match = { "zombie", "ra netu" }, exact = { "flu victim" },
              locations = { "Glenumbra", "Bangkorai", "Coldharbour", "Sentinel", "Rawl'kha Temple", "Thukhozod's Sanctum", "Crypt of Hearts I", "Wayrest Sewers II" } },
            { name = "Chattering Skull", enemy = "Skeleton", match = { "skeleton", "skeletal", "bone colossus" },
              locations = { "Glenumbra", "Greenshade", "Malabal Tor", "The Rift", "Hall of the Dead", "Forgotten Crypts", "Sancre Tor", "The Vile Manse", "Skyreach Catacombs", "Crypt of Hearts I", "Wayrest Sewers II" } },
            { name = "Wraith Shackle", enemy = "Wraith", match = { "wraith" }, exact = { "hollow heart" },
              locations = { "Rulanyil's Fall", "Veloth Ancestral Tomb", "Blackheart Haven", "Crypt of Hearts I" } },
            { name = "Crypt Jar", enemy = "Mummy", match = { "mummy", "na totambu" },
              exact = { "consecrated archer", "consecrated swordmaster", "consecrated whirlwind", "exiled guardian", "exiled strongarm",
                        "exiled warrior", "ancient blademaster", "ancient knight", "ancient warrior" },
              locations = { "Tu'whacca's Throne", "Impervious Vault", "Crypt of the Exiles", "Gandranen Ruins", "Loriasel", "Lost City of the Na-Totambu" } },
            { name = "Twitching Draugr Hand", enemy = "Draugr", match = { "draugr" },
              locations = { "Eastmarch", "Glenumbra", "Rivenspire", "Hall of the Dead", "The Bastard's Tomb", "Shroud Hearth Barrow", "Dragon Cult Temple", "Direfrost Keep" } },
            { name = "Ectoplasmic Discharge", enemy = "Ghost", match = { "ghost", "spectral" },
              exact = { "ancient soldier", "spirit warrior" },
              locations = { "Auridon", "Betnikh", "Grahtwood", "Stormhaven", "Ezduiin Undercroft", "Shael Ruins" } },
        },
    },
}

-- People who work with creatures aren't creatures ("Banekin Handler").
TrophyTracker.IGNORED_WORDS = { "handler", "trainer", "tamer", "wrangler", "herder" }
