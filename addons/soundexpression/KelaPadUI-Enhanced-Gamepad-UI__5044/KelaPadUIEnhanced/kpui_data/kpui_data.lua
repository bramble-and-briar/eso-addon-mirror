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

-- Rapport sources per companion id, from UESP (Online:Companions, CC BY-SA 2.5). Each row is
-- { amount = text, action = number, cooldown = value }. The action is the number of a
-- KELA_COMPANION_ACT<n> string (the text, in every language). A cooldown value is "none",
-- "unknown", "daily", "once", seconds, or a table: { seconds, approx }, { from, to, approx }, { daily, approx },
-- { over, approx }, or { first, second } for rows whose first and later gains differ.
KelaPadUI.CompanionData = {
    -- Bastian Hallix
    [1] = {
        { amount = "+500", action = 216, cooldown = "once" },
        { amount = "+125", action = 2, cooldown = "none" },
        { amount = "+10", action = 3, cooldown = 72000 },
        { amount = "+10", action = 4, cooldown = 72000 },
        { amount = "+10", action = 5, cooldown = "unknown" },
        { amount = "+5", action = 6, cooldown = 300 },
        { amount = "+5", action = 7, cooldown = "unknown" },
        { amount = "+5", action = 8, cooldown = { from = 300, to = 600, approx = true } },
        { amount = "+1", action = 9, cooldown = 60 },
        { amount = "+1", action = 10, cooldown = 60 },
        { amount = "+1", action = 11, cooldown = 900 },
        { amount = "-25", action = 12, cooldown = "unknown" },
        { amount = "-10", action = 13, cooldown = "unknown" },
        { amount = "-10", action = 14, cooldown = "unknown" },
        { amount = "-5", action = 15, cooldown = "unknown" },
        { amount = "-5", action = 16, cooldown = "unknown" },
        { amount = "-5", action = 17, cooldown = "unknown" },
        { amount = "-1", action = 18, cooldown = "unknown" },
        { amount = "-1", action = 19, cooldown = "unknown" },
    },
    -- Mirri Elendis
    [2] = {
        { amount = "+500", action = 216, cooldown = "once" },
        { amount = "+125", action = 21, cooldown = "none" },
        { amount = "+125", action = 22, cooldown = "daily" },
        { amount = "+10", action = 23, cooldown = { from = 86400, to = 158400 } },
        { amount = "+10", action = 24, cooldown = 1800 },
        { amount = "+10", action = 25, cooldown = "unknown" },
        { amount = "+10/+1", action = 26, cooldown = { first = 3600, second = "none" } },
        { amount = "+5", action = 27, cooldown = 300 },
        { amount = "+75/+5", action = 28, cooldown = 72000 },
        { amount = "+75/+5", action = 29, cooldown = 72000 },
        { amount = "+75/+5", action = 30, cooldown = 72000 },
        { amount = "+75/+5", action = 31, cooldown = 72000 },
        { amount = "+75/+5", action = 32, cooldown = 72000 },
        { amount = "+75/+5", action = 33, cooldown = 72000 },
        { amount = "+75/+5", action = 34, cooldown = 72000 },
        { amount = "+1", action = 35, cooldown = 300 },
        { amount = "+1", action = 36, cooldown = 300 },
        { amount = "+1", action = 37, cooldown = 150 },
        { amount = "+1", action = 38, cooldown = 300 },
        { amount = "+1", action = 39, cooldown = { over = 1800, approx = true } },
        { amount = "+1", action = 40, cooldown = "unknown" },
        { amount = "-25/-5", action = 41, cooldown = { first = 300, second = "none" } },
        { amount = "-10", action = 42, cooldown = "unknown" },
        { amount = "-1", action = 43, cooldown = "unknown" },
    },
    -- Ember
    [5] = {
        { amount = "+500", action = 216, cooldown = "once" },
        { amount = "+125", action = 45, cooldown = "daily" },
        { amount = "+125", action = 46, cooldown = "daily" },
        { amount = "+125", action = 47, cooldown = "daily" },
        { amount = "+25/+5", action = 48, cooldown = 86400 },
        { amount = "+10/+1", action = 49, cooldown = 3600 },
        { amount = "+10/+1", action = 50, cooldown = 86400 },
        { amount = "+10/+1", action = 51, cooldown = 3600 },
        { amount = "+10", action = 52, cooldown = "none" },
        { amount = "+5/+1", action = 53, cooldown = 3600 },
        { amount = "+5", action = 54, cooldown = "unknown" },
        { amount = "+5", action = 55, cooldown = 3600 },
        { amount = "+1", action = 56, cooldown = 3600 },
        { amount = "+1", action = 57, cooldown = 300 },
        { amount = "+1", action = 58, cooldown = 300 },
        { amount = "+1", action = 59, cooldown = 300 },
        { amount = "+1", action = 60, cooldown = 86400 },
        { amount = "+1", action = 61, cooldown = 86400 },
        { amount = "+1", action = 62, cooldown = "unknown" },
        { amount = "+1", action = 63, cooldown = "unknown" },
        { amount = "+1", action = 64, cooldown = "unknown" },
        { amount = "-25/-5", action = 65, cooldown = 3600 },
        { amount = "-10", action = 66, cooldown = 300 },
        { amount = "-10", action = 67, cooldown = "unknown" },
        { amount = "-10", action = 68, cooldown = "unknown" },
        { amount = "-5/-1", action = 69, cooldown = 300 },
    },
    -- Isobel Veloise
    [6] = {
        { amount = "+500", action = 216, cooldown = "once" },
        { amount = "+125", action = 71, cooldown = "daily" },
        { amount = "+125", action = 72, cooldown = "daily" },
        { amount = "+25/+5", action = 73, cooldown = 72000 },
        { amount = "+10", action = 217, cooldown = 3600 },
        { amount = "+10", action = 75, cooldown = 3600 },
        { amount = "+10", action = 76, cooldown = "unknown" },
        { amount = "+10", action = 77, cooldown = 300 },
        { amount = "+5", action = 218, cooldown = 3600 },
        { amount = "+5", action = 78, cooldown = 3600 },
        { amount = "+5", action = 79, cooldown = 3600 },
        { amount = "+5", action = 80, cooldown = "unknown" },
        { amount = "+5", action = 81, cooldown = 3600 },
        { amount = "+1", action = 219, cooldown = 3600 },
        { amount = "+1", action = 82, cooldown = 210 },
        { amount = "+1", action = 83, cooldown = "daily" },
        { amount = "+1", action = 84, cooldown = "unknown" },
        { amount = "+1", action = 85, cooldown = 3600 },
        { amount = "-10/-1", action = 12, cooldown = "none" },
        { amount = "-5", action = 42, cooldown = 72000 },
        { amount = "-1", action = 86, cooldown = "unknown" },
        { amount = "-1", action = 87, cooldown = "unknown" },
    },
    -- Azandar al-Cybiades
    [9] = {
        { amount = "+500", action = 216, cooldown = "once" },
        { amount = "+125", action = 89, cooldown = "daily" },
        { amount = "+125", action = 90, cooldown = "daily" },
        { amount = "+15", action = 91, cooldown = { seconds = 900, approx = true } },
        { amount = "+15", action = 92, cooldown = { seconds = 900, approx = true } },
        { amount = "+10", action = 93, cooldown = { daily = true, approx = true } },
        { amount = "+10", action = 94, cooldown = { daily = true, approx = true } },
        { amount = "+5", action = 95, cooldown = "none" },
        { amount = "+5", action = 96, cooldown = { seconds = 3600, approx = true } },
        { amount = "+5", action = 97, cooldown = { seconds = 3600, approx = true } },
        { amount = "+5", action = 98, cooldown = "unknown" },
        { amount = "+5", action = 99, cooldown = "unknown" },
        { amount = "+5", action = 100, cooldown = { seconds = 900, approx = true } },
        { amount = "+5", action = 101, cooldown = { seconds = 3600, approx = true } },
        { amount = "+5/+1", action = 102, cooldown = "unknown" },
        { amount = "+5?/+1", action = 103, cooldown = { seconds = 3600, approx = true } },
        { amount = "+5/+1", action = 104, cooldown = "unknown" },
        { amount = "+1", action = 105, cooldown = { seconds = 900, approx = true } },
        { amount = "+1", action = 106, cooldown = { seconds = 900, approx = true } },
        { amount = "+1", action = 107, cooldown = { seconds = 900, approx = true } },
        { amount = "+1", action = 108, cooldown = { seconds = 900, approx = true } },
        { amount = "+1", action = 109, cooldown = { seconds = 900, approx = true } },
        { amount = "+1", action = 110, cooldown = { seconds = 900, approx = true } },
        { amount = "+1", action = 111, cooldown = { seconds = 900, approx = true } },
        { amount = "+1", action = 112, cooldown = { seconds = 900, approx = true } },
        { amount = "-10", action = 113, cooldown = 900 },
        { amount = "-10", action = 114, cooldown = "unknown" },
        { amount = "-10", action = 115, cooldown = "unknown" },
        { amount = "-5", action = 116, cooldown = "unknown" },
        { amount = "-1", action = 117, cooldown = { seconds = 900, approx = true } },
        { amount = "-1", action = 118, cooldown = "unknown" },
        { amount = "-1", action = 119, cooldown = "unknown" },
    },
    -- Sharp-as-Night
    [8] = {
        { amount = "+500", action = 216, cooldown = "once" },
        { amount = "+125", action = 121, cooldown = "daily" },
        { amount = "+125", action = 122, cooldown = "daily" },
        { amount = "+10", action = 123, cooldown = 600 },
        { amount = "+10", action = 124, cooldown = 600 },
        { amount = "+10", action = 125, cooldown = "unknown" },
        { amount = "+5", action = 126, cooldown = 3600 },
        { amount = "+5", action = 127, cooldown = 3600 },
        { amount = "+5/+1", action = 128, cooldown = "none" },
        { amount = "+5/+1", action = 129, cooldown = "none" },
        { amount = "+5/+1", action = 130, cooldown = { first = 3600, second = "none" } },
        { amount = "+1", action = 131, cooldown = 300 },
        { amount = "+1", action = 132, cooldown = 300 },
        { amount = "+1", action = 133, cooldown = "daily" },
        { amount = "+1", action = 134, cooldown = "unknown" },
        { amount = "+1", action = 135, cooldown = "unknown" },
        { amount = "+1", action = 136, cooldown = "unknown" },
        { amount = "+1", action = 137, cooldown = 600 },
        { amount = "+1", action = 138, cooldown = 3600 },
        { amount = "-10", action = 139, cooldown = "unknown" },
        { amount = "-5", action = 140, cooldown = { over = 300 } },
        { amount = "-5", action = 141, cooldown = "unknown" },
        { amount = "-1", action = 142, cooldown = "unknown" },
        { amount = "-1", action = 143, cooldown = "unknown" },
    },
    -- Tanlorin
    [12] = {
        { amount = "+500", action = 216, cooldown = "once" },
        { amount = "+125", action = 145, cooldown = "daily" },
        { amount = "+125", action = 21, cooldown = "daily" },
        { amount = "+25", action = 146, cooldown = "unknown" },
        { amount = "+10", action = 94, cooldown = "daily" },
        { amount = "+10", action = 147, cooldown = "unknown" },
        { amount = "+10", action = 148, cooldown = "unknown" },
        { amount = "+10/+1", action = 51, cooldown = { first = "unknown", second = "none" } },
        { amount = "+10/+1", action = 149, cooldown = { first = "unknown", second = "none" } },
        { amount = "+5", action = 150, cooldown = "unknown" },
        { amount = "+5", action = 151, cooldown = "unknown" },
        { amount = "+5", action = 152, cooldown = "unknown" },
        { amount = "+5", action = 153, cooldown = 3600 },
        { amount = "+5", action = 154, cooldown = 3600 },
        { amount = "+5", action = 155, cooldown = "unknown" },
        { amount = "+5", action = 156, cooldown = "unknown" },
        { amount = "+5/+1", action = 157, cooldown = "unknown" },
        { amount = "+5", action = 158, cooldown = "unknown" },
        { amount = "+5", action = 159, cooldown = 3600 },
        { amount = "+5", action = 160, cooldown = 300 },
        { amount = "+5/+1", action = 161, cooldown = { first = 3600, second = "none" } },
        { amount = "+5/+1", action = 162, cooldown = { first = 3600, second = "none" } },
        { amount = "+5/+1", action = 163, cooldown = { first = "unknown", second = "none" } },
        { amount = "+5/+1", action = 164, cooldown = { first = "unknown", second = "none" } },
        { amount = "+5/+1", action = 165, cooldown = { first = "unknown", second = "unknown" } },
        { amount = "+5/+1", action = 166, cooldown = { first = "unknown", second = "none" } },
        { amount = "+5/+1", action = 167, cooldown = { first = 3600, second = "none" } },
        { amount = "+1", action = 168, cooldown = 3600 },
        { amount = "+1", action = 169, cooldown = 3600 },
        { amount = "+1", action = 170, cooldown = 3600 },
        { amount = "+1", action = 171, cooldown = "unknown" },
        { amount = "+1", action = 63, cooldown = "unknown" },
        { amount = "+1", action = 172, cooldown = 240 },
        { amount = "+1", action = 173, cooldown = 300 },
        { amount = "+1", action = 174, cooldown = "none" },
        { amount = "+1", action = 175, cooldown = "unknown" },
        { amount = "-10/-1", action = 12, cooldown = { first = 10800, second = "none" } },
        { amount = "-10/-1", action = 41, cooldown = { first = 300, second = "none" } },
        { amount = "-5", action = 176, cooldown = "unknown" },
        { amount = "-1", action = 7, cooldown = "unknown" },
        { amount = "-1", action = 177, cooldown = "unknown" },
        { amount = "-1", action = 178, cooldown = 3600 },
        { amount = "-1", action = 179, cooldown = 3600 },
        { amount = "-1", action = 104, cooldown = "unknown" },
        { amount = "-1", action = 180, cooldown = "unknown" },
    },
    -- Zerith-var
    [13] = {
        { amount = "+500", action = 216, cooldown = "once" },
        { amount = "+150", action = 182, cooldown = "unknown" },
        { amount = "+125", action = 183, cooldown = "daily" },
        { amount = "+125", action = 184, cooldown = "daily" },
        { amount = "+25", action = 185, cooldown = 3600 },
        { amount = "+10/+1", action = 186, cooldown = 3600 },
        { amount = "+10/+1", action = 187, cooldown = 3600 },
        { amount = "+10/+1", action = 188, cooldown = { seconds = 600, approx = true } },
        { amount = "+10", action = 189, cooldown = "unknown" },
        { amount = "+10", action = 190, cooldown = "unknown" },
        { amount = "+10", action = 191, cooldown = "unknown" },
        { amount = "+10", action = 192, cooldown = "unknown" },
        { amount = "+10", action = 193, cooldown = 3600 },
        { amount = "+10", action = 114, cooldown = "unknown" },
        { amount = "+10", action = 194, cooldown = "unknown" },
        { amount = "+5", action = 195, cooldown = "unknown" },
        { amount = "+5", action = 196, cooldown = { from = 7200, to = 18000, approx = true } },
        { amount = "+5", action = 197, cooldown = 3600 },
        { amount = "+5", action = 198, cooldown = "unknown" },
        { amount = "+5-10", action = 199, cooldown = "unknown" },
        { amount = "+1", action = 200, cooldown = 180 },
        { amount = "+1", action = 201, cooldown = 120 },
        { amount = "+1", action = 202, cooldown = "unknown" },
        { amount = "-50", action = 203, cooldown = "unknown" },
        { amount = "-25", action = 204, cooldown = "unknown" },
        { amount = "-10", action = 205, cooldown = "unknown" },
        { amount = "-5/-1", action = 206, cooldown = { first = { seconds = 3600, approx = true }, second = "none" } },
        { amount = "-5", action = 207, cooldown = "unknown" },
        { amount = "-5", action = 208, cooldown = "unknown" },
        { amount = "-5", action = 209, cooldown = "unknown" },
        { amount = "-5", action = 210, cooldown = "unknown" },
        { amount = "-5", action = 211, cooldown = "unknown" },
        { amount = "-1", action = 212, cooldown = "unknown" },
        { amount = "-1", action = 213, cooldown = "unknown" },
        { amount = "-1", action = 214, cooldown = "unknown" },
        { amount = "-1", action = 215, cooldown = "unknown" },
    },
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

-- Undaunted pledge quest id -> the zone id of its dungeon. Quest and zone ids are the same in every
-- language, so pledges match the dungeon finder (activity zone id) without comparing names. The quest
-- ids are the game's own, read from the "Pledge: ..." quest names; zone ids are the finder dungeon zones.
KelaPadUI.PledgeQuestZones = {
	[5244] = 380, -- Banished Cells I
	[5246] = 935, -- Banished Cells II
	[5247] = 283, -- Fungal Grotto I
	[5248] = 934, -- Fungal Grotto II
	[5260] = 144, -- Spindleclutch I
	[5273] = 936, -- Spindleclutch II
	[5274] = 63, -- Darkshade Caverns I
	[5275] = 930, -- Darkshade II
	[5276] = 126, -- Elden Hollow I
	[5277] = 931, -- Elden Hollow II
	[5278] = 146, -- Wayrest Sewers I
	[5282] = 933, -- Wayrest Sewers II
	[5283] = 130, -- Crypt of Hearts I
	[5284] = 932, -- Crypt of Hearts II
	[5288] = 148, -- Arx Corinium
	[5290] = 176, -- City of Ash I
	[5291] = 449, -- Direfrost Keep
	[5301] = 131, -- Tempest Island
	[5303] = 22, -- Volenfell
	[5305] = 38, -- Blackheart Haven
	[5306] = 64, -- Blessed Crucible
	[5307] = 31, -- Selene's Web
	[5309] = 11, -- Vaults of Madness
	[5381] = 681, -- City of Ash II
	[5382] = 678, -- Imperial City Prison
	[5431] = 688, -- White-Gold Tower
	[5636] = 843, -- Ruins of Mazzatun
	[5780] = 848, -- Cradle of Shadows
	[6053] = 973, -- Bloodroot Forge
	[6054] = 974, -- Falkreath Hold
	[6154] = 1010, -- Scalecaller Peak
	[6155] = 1009, -- Fang Lair
	[6187] = 1052, -- Moon Hunter Keep
	[6189] = 1055, -- March of Sacrifices
	[6250] = 1080, -- Frostvault
	[6252] = 1081, -- Depths of Malatar
	[6350] = 1122, -- Moongrave Fane
	[6352] = 1123, -- Lair of Maarselok
	[6415] = 1152, -- Icereach
	[6417] = 1153, -- Unhallowed Grave
	[6506] = 1197, -- Stone Garden
	[6508] = 1201, -- Castle Thorn
	[6577] = 1228, -- Black Drake Villa
	[6579] = 1229, -- The Cauldron
	[6684] = 1267, -- Red Petal Bastion
	[6686] = 1268, -- The Dread Cellar
	[6741] = 1301, -- Coral Aerie
	[6743] = 1302, -- Shipwright's Regret
	[6836] = 1360, -- Earthen Root Enclave
	[6838] = 1361, -- Graven Deep
	[6897] = 1389, -- Bal Sunnar
	[7028] = 1390, -- Scrivener's Hall
	[7106] = 1470, -- Oathsworn Pit
	[7156] = 1471, -- Bedlam Veil
	[7236] = 1496, -- Exiled Redoubt
	[7238] = 1497, -- Lep Seclusa
	[7321] = 1551, -- Naj-Caldeesh
	[7324] = 1552, -- Black Gem Foundry
}
