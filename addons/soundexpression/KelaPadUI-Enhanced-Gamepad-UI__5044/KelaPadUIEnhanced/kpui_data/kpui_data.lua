-- KelaPadUI trial and arena achievement/portal data.
-- Pulled from Pithka's Achievement Tracker; moved from KelaPadUI.lua.

local KelaPadUI = KelaPadUI

-- Trials and Arenas pulled from Pithka's Achievement Tracker
KelaPadUI.TrialsData = {
    -- Trials
    ["VHRC"] = {NAME="Hel Ra Citadel",         ABBV="VHRC", VET=1474, PHM1=nil,  PHM1NAME="",         PHM2=nil,  PHM2NAME="",        HM=1136,  HMNAME="Celest. Warrior", TRI=nil,  TRINAME="",                    EXT=nil,  EXTNAME="",                      DLC=false,   LBINDEX=1,   portID= 230,  TYPE="trial"},
    ["VAA"] =  {NAME="Aetherian Archive",      ABBV="VAA",  VET=1503, PHM1=nil,  PHM1NAME="",         PHM2=nil,  PHM2NAME="",        HM=1137,  HMNAME="Celest. Mage",    TRI=nil,  TRINAME="",                    EXT=nil,  EXTNAME="",                      DLC=false,   LBINDEX=2,   portID= 231,  TYPE="trial"},
    ["VSO"] =  {NAME="Sanctum Ophidia",        ABBV="VSO",  VET=1462, PHM1=nil,  PHM1NAME="",         PHM2=nil,  PHM2NAME="",        HM=1138,  HMNAME="Celest. Serpent", TRI=nil,  TRINAME="",                    EXT=nil,  EXTNAME="",                      DLC=false,   LBINDEX=3,   portID= 232,  TYPE="trial"},
    ["VMOL"] = {NAME="Maw of Lorkhaj",         ABBV="VMOL", VET=1368, PHM1=nil,  PHM1NAME="",         PHM2=nil,  PHM2NAME="",        HM=1344,  HMNAME="Rakkhat",         TRI=nil,  TRINAME="",                    EXT=1391, EXTNAME="Dro-m'Athra Destroyer", DLC=true,    LBINDEX=5,   portID= 258,  TYPE="trial"},
    ["VHOF"] = {NAME="Halls of Fabrication",   ABBV="VHOF", VET=1810, PHM1=nil,  PHM1NAME="",         PHM2=nil,  PHM2NAME="",        HM=1829,  HMNAME="Assembly Gen.",   TRI=1838, TRINAME="Tick-Tock Tormentor", EXT=1836, EXTNAME="The Dynamo",            DLC=true,    LBINDEX=7,   portID= 331,  TYPE="trial"},
    ["VAS"] =  {NAME="Asylum Sanctorium",      ABBV="VAS",  VET=2077, PHM1=2085, PHM1NAME="+Llothis", PHM2=2086, PHM2NAME="+Felms",  HM=2079,  HMNAME="vAS +2",          TRI=2087, TRINAME="Saintly Savior",      EXT=2075, EXTNAME="Immortal Redeemer",     DLC=true,    LBINDEX=8,   portID= 346,  TYPE="trial"},
    ["VCR"] =  {NAME="Cloudrest",              ABBV="VCR",  VET=2133, PHM1=2134, PHM1NAME="vCR +1",   PHM2=2135, PHM2NAME="vCR +2",  HM=2136,  HMNAME="vCR +3",          TRI=2139, TRINAME="Gryphon Heart",       EXT=2140, EXTNAME="Welkynar Liberator",    DLC=true,    LBINDEX=9,   portID= 364,  TYPE="trial"},

    ["VSS"] =  {NAME="Sunspire",               ABBV="VSS",  VET=2435, PHM1=2469, PHM1NAME="Yolna",    PHM2=2470, PHM2NAME="Lokke",   HM=2466,  HMNAME="Nahvi",           TRI=2467, TRINAME="Godslayer",           EXT=2468, EXTNAME="Hand of Alkosh",        DLC=true,    LBINDEX=12,  portID= 399,  TYPE="trial"},
    ["VKA"] =  {NAME="Kyne's Aegis",           ABBV="VKA",  VET=2734, PHM1=2736, PHM1NAME="Yandir",   PHM2=2737, PHM2NAME="Vrol",    HM=2739,  HMNAME="Falgravn",        TRI=2740, TRINAME="Kyne's Wrath",        EXT=2746, EXTNAME="Dawnbringer",           DLC=true,    LBINDEX=13,  portID= 434,  TYPE="trial"},
    ["VRG"] =  {NAME="Rockgrove",              ABBV="VRG",  VET=2987, PHM1=3005, PHM1NAME="Oaxiltso", PHM2=3006, PHM2NAME="Bahsei",  HM=3007,  HMNAME="Xalvakka",        TRI=3003, TRINAME="Planesbreaker",       EXT=3004, EXTNAME="Daedric Bane",          DLC=true,    LBINDEX=15,  portID= 468,  TYPE="trial"},
    ["VDSR"] = {NAME="Dreadsail Reef",         ABBV="VDSR", VET=3244, PHM1=3250, PHM1NAME="Twins",    PHM2=3251, PHM2NAME="Reef",    HM=3252,  HMNAME="Taleria",         TRI=3248, TRINAME="Soul of the Squall",  EXT=3249, EXTNAME="Swashbuckler Supreme",  DLC=true,    LBINDEX=16,  portID= 488,  TYPE="trial"},
    ["VSE"] =  {NAME="Sanity's Edge",          ABBV="VSE",  VET=3560, PHM1=3566, PHM1NAME="Yaseyla",  PHM2=3567, PHM2NAME="Twelvane",HM=3568,  HMNAME="Ansuul",          TRI=3564, TRINAME="Dream Master",        EXT=3565, EXTNAME="Mindmender",            DLC=true,    LBINDEX=17,  portID= 534,  TYPE="trial"},
	["VLC"] =  {NAME="Lucent Citadel",         ABBV="VLC",  VET=4015, PHM1=4021, PHM1NAME="Count",    PHM2=4022, PHM2NAME="Orphic",  HM=4023,  HMNAME="Arcane Knot",     TRI=4019, TRINAME="Unstoppable",         EXT=4020, EXTNAME="Arcane Stabilizer",     DLC=true,    LBINDEX=18,  portID= 568,  TYPE="trial"},
	["VOC"] =  {NAME="Ossein Cage",            ABBV="VOC",  VET=4268, PHM1=4274, PHM1NAME="Shapers",  PHM2=4275, PHM2NAME="Jynorah", HM=4276, HMNAME="Kazpian",         TRI=4272, TRINAME="Misery's Master",     EXT=4273, EXTNAME="Cista Breaker",         DLC=true,    LBINDEX=19,  portID= 589,    TYPE="trial"},

    -- Arenas   
    ["VDSA"] = {NAME="Dragonstar Arena",       ABBV="VDSA",  VET=1140, TRI=nil,   TRINAME="",                   EXT=nil,  EXTNAME="",                      DLC=false,   LBINDEX=4,   portID= 270,  TYPE="arena"},    
    ["VBRP"] = {NAME="Blackrose Prison",       ABBV="VBRP",  VET=2363, TRI=2368,  TRINAME="Unchained",          EXT=2372, EXTNAME="A Thrilling Trifecta",  DLC=false,   LBINDEX=11,  portID= 378,  TYPE="arena"},
}

KelaPadUI.CompanionData = {
    -- Bastion Hallix
    [1] = {
        "+125:  Complete a Mages Guild daily offered by Alvur Baren",
        "+10:  Visit or pass by a Mages Guild guildhall within Alliance zones [20 hours]",
        "+10:  Visit Artaeum via portal in Keep of the Eleven Forces, the Grand Psijic Villa, quest specific zone, by stepping one meter away from the wayshrine, or Eyevea (cooldown shared across both) [20 hours]",
        "+10:  Completing random Encounters that help people such as rescuing merchants from bandits, summoners from Daedra, and travelers during Ambushes. not sure about other encounters",
        "+5:  Scry an Antiquity [5 minutes]",
        "+5:  Loot a Psijic portal",
        "+1:  Kill a Worm Cultist at the start of a Dark Anchor [5-10 minutes(?)]",
        "+1:  Kill any Cultist [1 minute]",
        "+1:  Killing bandits anywhere [1 minute]",
        "+1:  Read a book [15 minutes]",
        "-1:  Cooking food with cheese",
        "-1:  Attempting to flee from guards",
        "-5:  Killing passive animals",
        "-5:  Stealing",
        "-5:  Pickpocketing",
        "-10:  Getting caught stealing or pickpocketing",
        "-10:  Attacking innocents",
        "-25:  Murder"
    },
    -- Mirri Elendis
    [2] = {
        "+125:  Returning Dark Anchor contract offered by Cardea Gallus in Fighters Guild",
        "+125:  Returning Numani-Rasi relics daily in Vvardenfell while unmounted",
        "+10:  Mirri commenting Clockwork City while visiting it.",
        "+10:  Enter certain daedric delves and public dungeons, such as Ashalmawia, Broken Tusk, Mehrunes' Spite, Sanguine's Demesne, The Cave of Trophies and The Grotto of Depravity [30 minutes]",
        "+10:  Talking to Sotha Sil",
        "+5:  Excavate an Antiquity [5 minutes]",
        "+75/+5:  View a completed Khajiit of the Moons [20 hours]",
        "+75/+5:  View a completed Library of Vivec [20 hours]",
        "+75/+5:  View a completed Kari's Hit List [20 hours]",
        "+75/+5:  View a completed House of Orsimer Glories [20 hours]",
        "+75/+5:  View a completed Vault of Moawita [20 hours]",
        "+75/+5:  View a completed Rithana-di-Renada [20 hours]",
        "+1:  Kill a goblin [5 minutes]",
        "+1:  Kill a riekling [5 minutes]",
        "+1:  Kill a snake. Includes passive snakes, giant snakes and others (cooldown shared across all snake types) [150 seconds]",
        "+1:  Craft an alcoholic beverage [5 minutes]",
        "+1:  Reading a book from a shelf [> 30 minutes]",
        "+1:  Summoning a Daedric pet",
        "-1:  Harvest a torchbug or butterfly",
        "-10:  Enter the Dark Brotherhood Sanctuary",
        "-25/-5:  Use the Blade of Woe, including against enemies"
    },
    -- Ember
    [5] = {
        "+125:  Returning Thieves Guild heist with or without the time bonus [Daily]",
        "+125:  Returning relic retrieving quest offered by Alvur Baren in Mages Guild [Daily]",
        "+125:  Returning delve quest offered by Wayllod at High Isle [Daily]",
        "+25/+5:  Fence a purple-quality stolen item [24 hours]",
        "+10/+1:  Win a game of Tales of Tribute [1 hour]",
        "+10/+1:  Pickpocket a guard [1 hour]",
        "+10:  Using clemency [24 hours]",
        "+5/+1:  Loot a thieves trove or safebox [1 hour]",
        "+5:  Using a Counterfeit Pardon Edict",
        "+5:  Returning a Thieves Guild job from a Tip Board [1 hour]",
        "+1:  Visit outlaws refuges or Thieves Guild [1 hour]",
        "+1:  Harvest a runestone [5 minutes]",
        "+1:  Kill a werewolf [5 minutes]",
        "+1:  Kill a wolf [5 minutes]",
        "+1:  Summon the Big-Eared Ginger Kitten or Witch's Infernal Familiar pet [24 hours]",
        "+1:  Sell a purple-quality item to a vendor",
        "+1:  Successfully flee from the guard",
        "+1:  Trespass a restricted area",
        "-5/-1:  Start fishing [5 minutes]",
        "-5:  Pay a bounty to a guard after being caught while the other bounty rapport cooldown is active",
        "-10:  Get caught committing a crime",
        "-10:  Get spotted while trespassing in a restricted area",
        "-10:  Entering The Halls of Colossus",
        "-25/-5:  Pay a bounty to a guard after being caught [1 hour]"
    },
    -- Isobel Veloise
    [6] = {
        "+125:  Return a Undaunted daily challenge offered by Bolgrul [Daily]",
        "+125:  Return High Isle group boss daily offered by Parisse Plouff [Daily]",
        "+25/+5:  Visit an Undaunted Enclave [20 hours]",
        "+10/+5/+1:  Talk to an alliance leader (Emeric / Ayrenn / Jorunn) [1 hour]",
        "+10:  Talk to Lyris Titanborn [1 hour]",
        "+10:  Complete a volcanic vent",
        "+5:  Craft sweet delicacies or fruit dishes [1 hour]",
        "+5:  Craft an item at a blacksmithing station [1 hour]",
        "+5:  Kill a world boss [1 hour]",
        "+5:  Kill a delve boss or group dungeon boss",
        "+5:  Kill a daedric boss [1 hour]",
        "+1:  Kill a daedra [210 seconds]",
        "+1:  Use a repair kit [Daily]",
        "+1:  Accept a duel",
        "+1:  Summoning a dog non-combat pet [1 hour]",
        "-1:  Steal from container or loot a thieves trove",
        "-1:  Enter an Outlaw's Refuge",
        "-5:  Enter the Dark Brotherhood Sanctuary [20 hours]",
        "-10/-1:  Murder"
    },
    -- Azandar Al-Cybiades
    [9] = {
        "+500:  Completing each part of his companion quest",
        "+125:  Doing the Daily Enchanting crafting writ",
        "+125:  Returning Daily Delve quest offered by Ordinator Tilena in Necrom",
        "+10:  Visiting mundus stones",
        "+10:  Destroying end mechanism in Blackwood portals",
        "+10:  Going to Coldharbour / Fargrave / Brass Fortress",
        "+5:  Master enchanting writ",
        "+5:  Harvesting psijic portal",
        "+5:  Scrying an antiquity",
        "+5:  Finding a lead",
        "+5:  Activating ayleid wells",
        "+5:  Doing a regular (non-daily) enchanting writ",
        "+5:  Stealing a ritual object / oddity / magical curiosity",
        "+5:  Finding a new lorebook",
        "+1:  Killing mudcrabs/dreughs/chaurus/ogres/trolls/harpies/nix-oxen/dunerippers",
        "+1:  Crafting tea",
        "+?:  Skills Respec at the respec shrine",
        "-1:  Playing a ToT match",
        "-1:  Crafting coffee",
        "-1:  Harvesting mushrooms",
        "-10:  Going to Artaeum or Eyevea"
    },
    -- Sharp-As-Night
    [8] = {
        "+500:  Returning companion quests",
        "+125:  Returning Daily Boss quest offered by Ordinator Nelyn in Necrom [Daily]",
        "+125:  Completing an Ashlander daily quest offered by Huntmaster Sorim-Nakar or Numani-Rasi in Vvardenfell [Daily]",
        "+10:  Obtain monster trophy",
        "+10:  Visiting a Hist tree",
        "+10:  Talking to M'aiq the Liar",
        "+5:  Eat a meal [1 hour]",
        "+5:  Craft a poison",
        "+1/+5:  Find Treasure Map Chest",
        "+1/+5:  Find Heavy Sack",
        "+1/+5:  Catch a rare fish (green or better)",
        "+1:  Kill a Ghost [5 minutes]",
        "+1:  Kill a Fabricant or Dwarven Construct [5 minutes]",
        "+1:  Repair Gear (Can be done at a merchant as well as repair kit) [Daily]",
        "+1:  Recharge Weapon with Soul Gem",
        "+1:  Travel via Wayshrine",
        "+1:  Using soul gem to resurrect Sharp-as-Night",
        "+1:  Go fishing",
        "+1:  Harvest a material [1 hour]",
        "-?:  Let your gear break",
        "-1:  Change your outfit at an outfitting station",
        "-5:  Destroy Item in Inventory",
        "-5:  Pickpocket a beggar, laborer, or fisher",
        "-10:  Pay a Bounty to a guard"
    },
    -- Tanlorin
    [12] = {
        "+500:  Returning companion quests",
        "+125 Complete a Fighters Guild Daily Quest",
        "+125 Complete an Alchemy Crafting Writ Daily Quest",
        "+5 Craft any Furnishing item",
        "+5 Drink wine",
        "+5 Successfully lockpick any container",
        "+5 Use an Ayleid Well",
        "+5 Visit Alinor",
        "+5/+1 Harvest a flower",
        "+5 Use the Antiquarian’s Eye Tool at a dig site",
        "+5 Absorb a Skyshard",
        "+1 Learn a Furnishing Recipe",
        "+1 Craft a wine at a Provisioning Station",
        "+1 Mount an Indrik",
        "+1 Kill Daedra",
        "+1 Kill Maormer",
        "+1 Obtain a Verse in the Infinite Archive",
        "+1 Obtain a Scribing Script (+5?)",
        "-1 Enter a Mages Guildhall",
        "-1 Read a Mages Guild Lorebook",
        "-1 Harvest Nirnroot or Crimson Nirnroot",
        "-1 Kill an Indrik (including World Bosses?)",
        "-1 Kill a Gryphon (including World Bosses?)",
        "-5 Visit Eyevea",
        "-5 Visit Artaeum",
        "-10/-1 Murder civilians"
    },
    -- Zerith-var
    [13] = {
        "+500:  Returning companion quests",
        "+125 Complete a Northern Elsweyr Defence Force Daily Quest (Elsweyr Prologue in Grahtwood)",
        "+125 Complete a Tales of Tribute Daily Quest",
        "+10 Complete a Tales of Tribute match (doesn’t matter if you win or lose)",
        "+10 Consume a Purifying Bloody Mara",
        "+10 Heal yourself while in a critical state",
        "+10 Acquire the Werewolf Skill Line",
        "+10 Destroy a Dark Anchor",
        "+5 Defeat Tho’at Replicanum in the Infinite Archive",
        "+5 Visit the Baandari Trading Post in Malabal Tor",
        "+5 Harvest from a Water node",
        "+5 Loot a Heavy Sack",
        "+1 Kill a Vampire",
        "+1 Defeat a Cycle Boss in the Infinite Archive",
        "+1 Kill a Skeleton",
        "+1 Kill a dro-m’Athra",
        "-1 Fill a Soul Gem with Soul Trap or with the Oblivion’s Edge set",
        "-1 Murder civilians",
        "-1 Use the Blade of Woe on civilians",
        "-5 Sell or Launder stolen items",
        "-5 Get a bounty from using Necromancer ‘s Criminal Act skills",
        "-5 Consume a Corrupting Bloody Mara"
    }
}

-- The arenas, by zone id (the ids other add-ons such as CrutchAlerts and
-- Raidificator use). The game counts them as raids, like trials, so Fight Stats
-- tells them apart by zone.
KelaPadUI.ArenaZoneIds =
{
    [635] = true,  -- Dragonstar Arena
    [677] = true,  -- Maelstrom Arena
    [1082] = true, -- Blackrose Prison
    [1227] = true, -- Vateshran Hollows
}
