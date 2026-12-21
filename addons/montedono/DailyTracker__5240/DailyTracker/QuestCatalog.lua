-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- QuestCatalog.lua: Hybrid quest classifier using NPC giver name, ESO quest type,
-- repeat type, zone name, and quest name/ID patterns.
-- Designed to handle all existing ESO dailies and future DLC/event/zone dailies automatically.

local DT = DailyTracker

local QuestCatalog = {}
DT.QuestCatalog = QuestCatalog

-- Crafting writ certification quest IDs (used for HasCompletedQuest auto-detection).
-- Verified against LibQuestData v2.79 (all questType=4 QUEST_TYPE_CRAFTING, repeat=0).
-- Run `/dt verifyids` in-game to inspect resolved quest names from the live client.
QuestCatalog.CRAFT_CERT_QUESTS = {
    blacksmithing = 5249, -- Blacksmith Certification
    clothing      = 5310, -- Clothier Certification
    woodworking   = 5302, -- Woodworker Certification
    alchemy       = 5315, -- Alchemist Certification
    enchanting    = 5314, -- Enchanter Certification
    provisioning  = 5289, -- Provisioner Certification
    jewelry       = 6171, -- Jewelry Crafting Certification
}

QuestCatalog.CRAFT_KEYS_ORDER = {
    "blacksmithing", "clothing", "woodworking", "jewelry", "alchemy", "enchanting", "provisioning",
}

-- Unlock quests for Dragonguard Sanctum & Tales of Tribute
-- (Also auto-unlocked if the character ever accepts/completes a matching daily)
-- Southern Elsweyr story chain (verified via USPF + LibQuestData): 6401 ("The Dragon's Lair") only unlocks Tideholm;
-- 6409 ("Reformation") unlocks Dragonguard dailies, followed by 6394, 6399, 6403, 6404, 6393, 6397, 6402.
-- Tales of Tribute intro quest verified via LibQuestData v2.79: 6799 ("Tales of Tribute", questType=17, repeat=0).
QuestCatalog.UNLOCK_QUESTS = {
    dragonguard    = { 6409, 6394, 6399, 6403, 6404, 6393, 6397, 6402 },
    talesOfTribute = { 6799 },
}

-- "Dragonguard Operative" achievement ID (30 Dragonguard quests -> Supply Chest)
-- Verified via LibAchievementsArchive criteria chain (2609=4, 2610=12, 2611=20, 2612=30).
-- Run `/dt verifyids` in-game to confirm live on the client.
QuestCatalog.DRAGONGUARD_OPERATIVE_IDS = { 2612 }

-- Verified ESO Zone IDs (LibZone) for locale-independent matching
local ZONE_ID_CYRODIIL          = 181
local ZONE_ID_IMPERIAL_CITY     = 584
local ZONE_ID_IMPERIAL_SEWERS_1 = 643
local ZONE_ID_IMPERIAL_SEWERS_2 = 1236
local ZONE_ID_HEWS_BANE         = 816
local ZONE_ID_GOLD_COAST        = 823
local ZONE_ID_SUMMERSET         = 1011
local ZONE_ID_NORTHERN_ELSWEYR  = 1086
local ZONE_ID_SOUTHERN_ELSWEYR  = 1133
local ZONE_ID_TIDEHOLM          = 1146
local ZONE_ID_INFINITE_ARCHIVE  = 1436
local ZONE_ID_SOLSTICE          = 1502

-- Locale-independent CRAFTING_TYPE_* -> DailyTracker craftKey lookup
local CRAFT_TYPE_TO_KEY = {}
if CRAFTING_TYPE_BLACKSMITHING   then CRAFT_TYPE_TO_KEY[CRAFTING_TYPE_BLACKSMITHING]   = "blacksmithing" end
if CRAFTING_TYPE_CLOTHIER        then CRAFT_TYPE_TO_KEY[CRAFTING_TYPE_CLOTHIER]        = "clothing" end
if CRAFTING_TYPE_WOODWORKING     then CRAFT_TYPE_TO_KEY[CRAFTING_TYPE_WOODWORKING]     = "woodworking" end
if CRAFTING_TYPE_JEWELRYCRAFTING then CRAFT_TYPE_TO_KEY[CRAFTING_TYPE_JEWELRYCRAFTING] = "jewelry" end
if CRAFTING_TYPE_ALCHEMY         then CRAFT_TYPE_TO_KEY[CRAFTING_TYPE_ALCHEMY]         = "alchemy" end
if CRAFTING_TYPE_ENCHANTING      then CRAFT_TYPE_TO_KEY[CRAFTING_TYPE_ENCHANTING]      = "enchanting" end
if CRAFTING_TYPE_PROVISIONING    then CRAFT_TYPE_TO_KEY[CRAFTING_TYPE_PROVISIONING]    = "provisioning" end

-- Verified daily Crafting Writ quest IDs across all 7 professions & tiers (LibQuestData v2.79;
-- all questType=4 QUEST_TYPE_CRAFTING, repeat=2 QUEST_REPEAT_DAILY). Locale-independent even on
-- the "Deliver Goods" step when GetQuestConditionItemInfo returns craftType == 0 and LibQuestData is absent.
local CRAFT_WRIT_QUEST_ID_TO_KEY = {
    -- Blacksmithing
    [5368] = "blacksmithing",
    [5377] = "blacksmithing",
    [5392] = "blacksmithing",
    -- Clothing
    [5374] = "clothing",
    [5388] = "clothing",
    [5389] = "clothing",
    -- Woodworking
    [5394] = "woodworking",
    [5395] = "woodworking",
    [5396] = "woodworking",
    -- Enchanting
    [5400] = "enchanting",
    [5406] = "enchanting",
    [5407] = "enchanting",
    -- Provisioning
    [5409] = "provisioning",
    [5412] = "provisioning",
    [5413] = "provisioning",
    [5414] = "provisioning",
    -- Alchemy
    [5415] = "alchemy",
    [5416] = "alchemy",
    [5417] = "alchemy",
    [5418] = "alchemy",
    [6098] = "alchemy",
    [6099] = "alchemy",
    [6100] = "alchemy",
    [6101] = "alchemy",
    [6102] = "alchemy",
    [6103] = "alchemy",
    [6104] = "alchemy",
    [6105] = "alchemy",
    -- Jewelry Crafting
    [6218] = "jewelry",
    [6227] = "jewelry",
    [6228] = "jewelry",
}

local ALCHEMY_LOW_TIER_WRIT_IDS = {
    [5415] = true,
    [5416] = true,
    [5417] = true,
    [5418] = true,
}

local CRAFT_WRIT_DEFAULT_CYCLE_DAYS = {
    blacksmithing = 3,
    clothing      = 3,
    woodworking   = 3,
    jewelry       = 3,
    enchanting    = 3,
    provisioning  = 3,
    alchemy       = 8,
}

-- ESO daily crafting writ rotation cycle length (days):
--   3 days: Blacksmithing, Clothing, Woodworking, Jewelry, Enchanting, Provisioning
--   4 days: lower-tier Alchemy writs (quest IDs 5415-5418)
--   8 days: max-tier Alchemy writs (quest IDs 6098-6105) and default when questId is unknown
function QuestCatalog.GetCraftingWritCycleDays(craftKey, questId)
    if craftKey == "alchemy" then
        if type(questId) == "number" and ALCHEMY_LOW_TIER_WRIT_IDS[questId] then
            return 4
        end
        return 8
    end
    return CRAFT_WRIT_DEFAULT_CYCLE_DAYS[craftKey]
end

-- Verified base-game Undaunted Pledge quest IDs (locale-independent; Maj & Glirion = 12 each).
-- All other group-dungeon pledges map to Urgarlag.
local PLEDGE_QUEST_ID_TO_TASK = {
    -- Maj al-Ragath
    [5244] = "undaunted_maj", -- The Banished Cells I
    [5246] = "undaunted_maj", -- The Banished Cells II
    [5247] = "undaunted_maj", -- Fungal Grotto I
    [5248] = "undaunted_maj", -- Fungal Grotto II
    [5260] = "undaunted_maj", -- Spindleclutch I
    [5273] = "undaunted_maj", -- Spindleclutch II
    [5274] = "undaunted_maj", -- Darkshade Caverns I
    [5275] = "undaunted_maj", -- Darkshade Caverns II
    [5276] = "undaunted_maj", -- Elden Hollow I
    [5277] = "undaunted_maj", -- Elden Hollow II
    [5278] = "undaunted_maj", -- Wayrest Sewers I
    [5282] = "undaunted_maj", -- Wayrest Sewers II
    -- Glirion the Redbeard
    [5283] = "undaunted_glirion", -- Crypt of Hearts I
    [5284] = "undaunted_glirion", -- Crypt of Hearts II
    [5288] = "undaunted_glirion", -- Arx Corinium
    [5290] = "undaunted_glirion", -- City of Ash I
    [5291] = "undaunted_glirion", -- Direfrost Keep
    [5301] = "undaunted_glirion", -- Tempest Island
    [5303] = "undaunted_glirion", -- Volenfell
    [5305] = "undaunted_glirion", -- Blackheart Haven
    [5306] = "undaunted_glirion", -- Blessed Crucible
    [5307] = "undaunted_glirion", -- Selene's Web
    [5309] = "undaunted_glirion", -- Vaults of Madness
    [5381] = "undaunted_glirion", -- City of Ash II
}

-- Undaunted Pledge base-game dungeon lists (Maj vs Glirion); all other "Pledge:" quests map to Urgarlag
local MAJ_DUNGEONS = {
    "spindleclutch",
    "banished cells",
    "fungal grotto",
    "wayrest sewers",
    "elden hollow",
    "darkshade",
}

local GLIRION_DUNGEONS = {
    "crypt of hearts",
    "city of ash",
    "tempest island",
    "blackheart haven",
    "arx corinium",
    "selene's web",
    "volenfell",
    "blessed crucible",
    "direfrost keep",
    "vaults of madness",
}

-- Verified Dragonguard Sanctum daily quest IDs (LibQuestData v2.79, locale-independent)
local DRAGONGUARD_DAILY_QUEST_IDS = {
    [6405] = true, -- Taking Them to Tusk
    [6406] = true, -- A Lonely Grave
    [6428] = true, -- Sticks and Bones
    [6429] = true, -- Digging Up the Garden
    [6430] = true, -- File Under D
    [6433] = true, -- Rude Awakening
    [6434] = true, -- The Dragonguard's Quarry
    [6435] = true, -- The Dragonguard's Quarry
}

-- Known Dragonguard Sanctum daily quest titles (Dirge Truptor & Chizbari the Chipper)
-- O(1) exact lookup set; fallback when questId is unavailable
local DRAGONGUARD_DAILY_SET = {
    ["the dragonguard's quarry"] = true,
    ["file under d"]             = true,
    ["sticks and bones"]         = true,
    ["digging up the garden"]    = true,
    ["taking them to tusk"]      = true,
    ["a lonely grave"]           = true,
    ["rude awakening"]           = true,
}

-- Verified Cyrodiil town daily quest IDs (all 48 dailies across 5 hubs, LibQuestData v2.79).
-- Matched before HOLIDAY_PATTERNS so quests like 4507 ("Offerings to Zenithar") stay in Cropsford.
local CYRO_EVT_BRUMA      = { key = "evt_cyro_bruma",      label = "Event: Bruma" }
local CYRO_EVT_CHEYDINHAL = { key = "evt_cyro_cheydinhal", label = "Event: Cheydinhal" }
local CYRO_EVT_CHORROL    = { key = "evt_cyro_chorrol",    label = "Event: Chorrol" }
local CYRO_EVT_CROPSFORD  = { key = "evt_cyro_cropsford",  label = "Event: Cropsford" }
local CYRO_EVT_VLASTARUS  = { key = "evt_cyro_vlastarus",  label = "Event: Vlastarus" }

local CYRODIIL_TOWN_QUEST_IDS = {
    -- Bruma (Grigerda + Hjorik, 10 quests)
    [4561] = CYRO_EVT_BRUMA, -- Dangerously Low
    [4563] = CYRO_EVT_BRUMA, -- Capstone Caps
    [4564] = CYRO_EVT_BRUMA, -- Lost and Alone
    [4568] = CYRO_EVT_BRUMA, -- The Standing Stones
    [4569] = CYRO_EVT_BRUMA, -- Enemy Reinforcements
    [4570] = CYRO_EVT_BRUMA, -- Know thy Enemy
    [4572] = CYRO_EVT_BRUMA, -- Requests for Aid
    [4579] = CYRO_EVT_BRUMA, -- Bring Down the Magister
    [4581] = CYRO_EVT_BRUMA, -- The Unseen
    [4591] = CYRO_EVT_BRUMA, -- Timely Intervention
    -- Cheydinhal (Sylvian Herius + Vyctoria Girien, 10 quests)
    [4417] = CYRO_EVT_CHEYDINHAL, -- Bloodied Waters
    [4420] = CYRO_EVT_CHEYDINHAL, -- Keepsake
    [4421] = CYRO_EVT_CHEYDINHAL, -- Thorns in Our Side
    [4422] = CYRO_EVT_CHEYDINHAL, -- Spice
    [4424] = CYRO_EVT_CHEYDINHAL, -- A Debt Come Due
    [4425] = CYRO_EVT_CHEYDINHAL, -- Prisoners of War
    [4426] = CYRO_EVT_CHEYDINHAL, -- Stacking the Odds
    [4430] = CYRO_EVT_CHEYDINHAL, -- The Burned Estate
    [4433] = CYRO_EVT_CHEYDINHAL, -- Ayleid Treasure
    [4434] = CYRO_EVT_CHEYDINHAL, -- For Piety's Sake
    -- Chorrol & Weynon Priory (Lliae the Quick + Mael, 10 quests)
    [4224] = CYRO_EVT_CHORROL, -- Abominations
    [4226] = CYRO_EVT_CHORROL, -- Death to the Black Daggers!
    [4228] = CYRO_EVT_CHORROL, -- Claw of Akatosh
    [4238] = CYRO_EVT_CHORROL, -- Overdue Supplies
    [4242] = CYRO_EVT_CHORROL, -- The Lich
    [4244] = CYRO_EVT_CHORROL, -- Black Dagger Supplies
    [4247] = CYRO_EVT_CHORROL, -- Guard Work is Never Done
    [4263] = CYRO_EVT_CHORROL, -- Field of Fire
    [4265] = CYRO_EVT_CHORROL, -- The High Cost of Lying
    [4270] = CYRO_EVT_CHORROL, -- The Cache
    -- Cropsford (Prefect Antias + Ufgra gra-Gum, 9 quests)
    [4505] = CYRO_EVT_CROPSFORD, -- Seeds of Hope
    [4507] = CYRO_EVT_CROPSFORD, -- Offerings to Zenithar
    [4509] = CYRO_EVT_CROPSFORD, -- Harvest Time
    [4512] = CYRO_EVT_CROPSFORD, -- The Dead of Culotte
    [4517] = CYRO_EVT_CROPSFORD, -- Crown Point
    [4520] = CYRO_EVT_CROPSFORD, -- Bloody Hand Spies!
    [4522] = CYRO_EVT_CROPSFORD, -- The Hedoran Estate
    [4527] = CYRO_EVT_CROPSFORD, -- Securing Knowledge
    [4540] = CYRO_EVT_CROPSFORD, -- Timberscar Troubles
    -- Vlastarus (Jurana + Nelerien, 9 quests)
    [4048] = CYRO_EVT_VLASTARUS, -- The Direct Approach
    [4052] = CYRO_EVT_VLASTARUS, -- Death to the Crone
    [4065] = CYRO_EVT_VLASTARUS, -- An Evil Presence
    [4066] = CYRO_EVT_VLASTARUS, -- Bear Essentials
    [4068] = CYRO_EVT_VLASTARUS, -- Mementos
    [4072] = CYRO_EVT_VLASTARUS, -- Rock Bone Diplomacy
    [4074] = CYRO_EVT_VLASTARUS, -- For a Friend
    [4079] = CYRO_EVT_VLASTARUS, -- Essence of Flame
    [4081] = CYRO_EVT_VLASTARUS, -- Silver Scales
}

-- NPC / interactable giver attribution (lowercase substring match against captured interact name)
local NPC_TO_FIXED_TASK = {
    ["maj al-ragath"]        = "undaunted_maj",
    ["glirion the redbeard"] = "undaunted_glirion",
    ["urgarlag chief-bane"]  = "undaunted_urgarlag",
    ["bolgrul"]              = "undaunted_delve",
    ["cardea gallus"]        = "fighters_daily",
    ["alvur baren"]          = "mages_daily",
    ["dirge truptor"]        = "dragonguard",
    ["chizbari the chipper"] = "dragonguard",
    ["kishka"]               = "tales_of_tribute",
    ["marunji"]              = "tales_of_tribute",
    ["master malkhest"]      = "infinite_archive",
    ["destozuno"]            = "infinite_archive",
    ["speaker terenus"]      = "db_daily",
    ["heist board"]          = "thieves_daily",
    ["fa'ren-dar"]           = "thieves_daily",
}

-- Cyrodiil town & recurring event NPCs (maps to dynamic Event section)
-- `exact = true` prevents short names like "mael" from matching unrelated NPCs (e.g., Ismael/Samael)
local CYRODIIL_TOWN_NPCS = {
    -- Bruma
    ["grigerda"]             = CYRO_EVT_BRUMA,
    ["hjorik"]               = CYRO_EVT_BRUMA,
    -- Cropsford
    ["prefect antias"]       = CYRO_EVT_CROPSFORD,
    ["ufgra gra-gum"]        = CYRO_EVT_CROPSFORD,
    -- Vlastarus
    ["nelerien"]             = CYRO_EVT_VLASTARUS,
    ["jurana"]               = CYRO_EVT_VLASTARUS,
    -- Cheydinhal
    ["vyctoria girien"]      = CYRO_EVT_CHEYDINHAL,
    ["sylvian herius"]       = CYRO_EVT_CHEYDINHAL,
    -- Chorrol & Weynon Priory
    ["lliae the quick"]      = CYRO_EVT_CHORROL,
    ["mael"]                 = { key = CYRO_EVT_CHORROL.key, label = CYRO_EVT_CHORROL.label, exact = true },
}

-- Verified New Life Festival individual daily quest IDs (Breda: 9, Anicus Novius: 8).
-- Matched before HOLIDAY_EVENT_GROUPS so each quest tracks in its own row regardless of client locale.
local NEW_LIFE_QUEST_IDS = {
    -- Breda (9 quests)
    [5845] = { key = "evt_nl_castle_charm",  label = "Breda: Castle Charm" },         -- Castle Charm Challenge
    [5855] = { key = "evt_nl_fish_boon",     label = "Breda: Fish Boon Feast" },      -- Fish Boon Feast
    [5837] = { key = "evt_nl_lava_foot",     label = "Breda: Lava Foot Stomp" },      -- Lava Foot Stomp
    [5838] = { key = "evt_nl_mud_ball",      label = "Breda: Mud Ball Merriment" },   -- Mud Ball Merriment
    [5839] = { key = "evt_nl_signal_fire",   label = "Breda: Signal Fire Sprint" },   -- Signal Fire Sprint
    [5811] = { key = "evt_nl_snow_bear",     label = "Breda: Snow Bear Plunge" },     -- Snow Bear Plunge
    [5856] = { key = "evt_nl_stonetooth",    label = "Breda: Stonetooth Bash" },      -- Stonetooth Bash
    [5834] = { key = "evt_nl_five_clawed",   label = "Breda: Five-Clawed Guile" },    -- The Trial of Five-Clawed Guile
    [5852] = { key = "evt_nl_war_orphan",    label = "Breda: War Orphan's Sojourn" }, -- War Orphan's Sojourn
    -- Anicus Novius (8 quests; Quest 7364 is spelled "Betnihk's Boon" in ESO)
    [7364] = { key = "evt_nl_betnikh",       label = "Anicus: Betnikh's Boon" },      -- Betnihk's Boon
    [7334] = { key = "evt_nl_cold_war",      label = "Anicus: Cold War" },            -- Cold War
    [7346] = { key = "evt_nl_food",          label = "Anicus: Food for New Life" },   -- Food for New Life
    [7366] = { key = "evt_nl_desert_sea",    label = "Anicus: Desert and the Sea" },  -- The Desert and the Sea
    [7355] = { key = "evt_nl_dragons_hoard", label = "Anicus: Dragon's Hoard" },      -- The Dragon's Hoard
    [7361] = { key = "evt_nl_dakoi",         label = "Anicus: Hunt for Dakoi" },      -- The Hunt for Dakoi
    [7365] = { key = "evt_nl_garth",         label = "Anicus: Judgment of Garth" },   -- The Judgment of Garth
    [7362] = { key = "evt_nl_mudman",        label = "Anicus: The Mudman" },          -- The Mudman
}

local HOLIDAY_EVENT_GROUPS = {
    -- Witches Festival (repeatable dailies only; one-time intro "The Witchmother's Bargain" excluded)
    { key = "evt_witches_crow",       label = "Event: Crowborne Horror",     patterns = { "plucking the crow" } },
    { key = "evt_witches_hollowjack", label = "Event: Hollowjack",           patterns = { "the lord of fear", "hollowjack" } },
    -- Old Life Festival (Petronius Galenus)
    { key = "evt_old_life",           label = "Event: Old Life",             patterns = { "old life" } },
    -- New Life Festival: Breda's 9 individual dailies
    { key = "evt_nl_castle_charm",    label = "Breda: Castle Charm",         patterns = { "castle charm" } },
    { key = "evt_nl_fish_boon",       label = "Breda: Fish Boon Feast",      patterns = { "fish boon" } },
    { key = "evt_nl_lava_foot",       label = "Breda: Lava Foot Stomp",      patterns = { "lava foot" } },
    { key = "evt_nl_mud_ball",        label = "Breda: Mud Ball Merriment",   patterns = { "mud ball" } },
    { key = "evt_nl_signal_fire",     label = "Breda: Signal Fire Sprint",   patterns = { "signal fire" } },
    { key = "evt_nl_snow_bear",       label = "Breda: Snow Bear Plunge",     patterns = { "snow bear" } },
    { key = "evt_nl_stonetooth",      label = "Breda: Stonetooth Bash",      patterns = { "stonetooth" } },
    { key = "evt_nl_five_clawed",     label = "Breda: Five-Clawed Guile",    patterns = { "trial of five" } },
    { key = "evt_nl_war_orphan",      label = "Breda: War Orphan's Sojourn", patterns = { "war orphan" } },
    -- New Life Festival: Anicus Novius's 8 individual dailies (Quest 7364 is spelled "Betnihk's Boon" in ESO)
    { key = "evt_nl_betnikh",         label = "Anicus: Betnikh's Boon",      patterns = { "betnihk's boon", "betnikh's boon" } },
    { key = "evt_nl_cold_war",        label = "Anicus: Cold War",            patterns = { "cold war" } },
    { key = "evt_nl_food",            label = "Anicus: Food for New Life",   patterns = { "food for new life" } },
    { key = "evt_nl_desert_sea",      label = "Anicus: Desert and the Sea",  patterns = { "the desert and the sea" } },
    { key = "evt_nl_dragons_hoard",   label = "Anicus: Dragon's Hoard",      patterns = { "the dragon's hoard" } },
    { key = "evt_nl_dakoi",           label = "Anicus: Hunt for Dakoi",      patterns = { "the hunt for dakoi" } },
    { key = "evt_nl_garth",           label = "Anicus: Judgment of Garth",   patterns = { "the judgment of garth" } },
    { key = "evt_nl_mudman",          label = "Anicus: The Mudman",          patterns = { "the mudman" } },
    -- Generic New Life fallback (must come after individual quests such as "Food for New Life")
    { key = "evt_new_life",           label = "Event: New Life",             patterns = { "new life" } },
    -- Jester's Festival
    {
        key = "evt_jesters",
        label = "Event: Jester's Festival",
        patterns = {
            "jester", "a noble guest", "springtime flair", "royal revelry",
            "getting the band together", "a foe most porcine", "the king's spoils", "prankster's carnival",
        },
    },
    -- Anniversary Jubilee (one-time cake intros "Ache for Cake"/"For Cake's Sake" excluded)
    { key = "evt_jubilee",            label = "Event: Anniversary Jubilee", patterns = { "jubilee" } },
    -- Zeal of Zenithar
    { key = "evt_zenithar",           label = "Event: Zeal of Zenithar",    patterns = { "zenithar", "honest toil" } },
}

-- Holiday NPC exact-name lookup (O(1) fast path before substring fallback)
local HOLIDAY_NPC_EXACT = {
    ["breda"]                  = { key = "evt_new_life",           label = "Event: New Life" },
    ["anicus novius"]          = { key = "evt_new_life",           label = "Event: New Life" },
    ["petronius galenus"]      = { key = "evt_old_life",           label = "Event: Old Life" },
    ["priest maxien roudille"] = { key = "evt_witches_hollowjack", label = "Event: Hollowjack", substr = "maxien roudille" },
}

local SafeLower = DT.SafeLower or function(s) return type(s) == "string" and s:lower() or "" end

--------------------------------------------------------------------------------
-- Optional / Defensively Guarded LibQuestData Integration
--------------------------------------------------------------------------------

local lqdNameIndexCache = nil
local lqdNameIndexLang = nil
local lqdResolvedByNameCache = {}
local lqdResolvedByNameCount = 0
local LQD_RESOLVED_CACHE_MAX = 512
local GetNativeCatalogQuestIdByName

local function CacheResolvedQuestId(name, qid)
    if lqdResolvedByNameCount >= LQD_RESOLVED_CACHE_MAX then
        lqdResolvedByNameCache = {}
        lqdResolvedByNameCount = 0
    end
    lqdResolvedByNameCache[name] = qid or false
    lqdResolvedByNameCount = lqdResolvedByNameCount + 1
    return qid
end

function QuestCatalog.IsLibQuestDataAvailable()
    return type(LibQuestData) == "table"
end

local function GetLqdClientLang()
    local lqd = LibQuestData
    if type(lqd) == "table" then
        if type(lqd.effective_lang) == "string" and lqd.effective_lang ~= "" then
            return lqd.effective_lang
        end
        if type(lqd.client_lang) == "string" and lqd.client_lang ~= "" then
            return lqd.client_lang
        end
    end
    local lang = GetCVar("Language.2")
    if type(lang) == "string" and lang ~= "" then
        return lang
    end
    return "en"
end

local function IsLqdUnknownName(lqd, name, lang)
    if type(name) ~= "string" or name == "" or name == "Unknown Name" then
        return true
    end
    if type(lqd) == "table" and type(lqd.unknown_quest_name_string) == "table" then
        local unkTbl = lqd.unknown_quest_name_string
        if lang and unkTbl[lang] == name then return true end
        if lqd.effective_lang and unkTbl[lqd.effective_lang] == name then return true end
        if unkTbl["en"] == name then return true end
    end
    return false
end

local function GetLqdQuestName(questId, lang)
    local lqd = LibQuestData
    if type(lqd) ~= "table" or type(questId) ~= "number" or questId <= 0 then
        return nil
    end

    -- Direct quest_names table read avoids localized "Unknown Name" sentinel strings
    if type(lqd.quest_names) == "table" and type(lang) == "string" then
        local langTbl = lqd.quest_names[lang]
        if type(langTbl) == "table" then
            local val = langTbl[questId]
            if type(val) == "string" and not IsLqdUnknownName(lqd, val, lang) then
                return val
            end
        end
    end

    if type(lqd.get_quest_name) == "function" then
        local ok, val = pcall(lqd.get_quest_name, lqd, questId, lang)
        if ok and type(val) == "string" and not IsLqdUnknownName(lqd, val, lang) then
            return val
        end
    end

    return nil
end

local function GetLqdQuestRepeat(questId)
    local lqd = LibQuestData
    if type(lqd) ~= "table" or type(questId) ~= "number" or questId <= 0 then
        return nil
    end

    -- LibQuestData:get_quest_repeat returns -1 when undefined; only accept >= 0
    if type(lqd.get_quest_repeat) == "function" then
        local ok, val = pcall(lqd.get_quest_repeat, lqd, questId)
        if ok and type(val) == "number" and val >= 0 then
            return val
        end
    end

    -- Direct quest_data fallback (index 2 = quest_data_index.quest_repeat)
    if type(lqd.quest_data) == "table" then
        local row = lqd.quest_data[questId]
        if type(row) == "table" then
            local repIdx = (type(lqd.quest_data_index) == "table" and lqd.quest_data_index.quest_repeat) or 2
            local val = row[repIdx]
            if type(val) == "number" and val >= 0 then
                return val
            end
        end
    end

    return nil
end

function QuestCatalog.GetLibQuestDataInfo(questId)
    if not QuestCatalog.IsLibQuestDataAvailable() then
        return { available = false, enName = nil, localName = nil, repeatType = nil }
    end
    local clientLang = GetLqdClientLang()
    local enName = GetLqdQuestName(questId, "en")
    local localName = (clientLang == "en") and enName or GetLqdQuestName(questId, clientLang)
    local repeatType = GetLqdQuestRepeat(questId)
    return {
        available = true,
        enName = enName,
        localName = localName,
        repeatType = repeatType,
    }
end

local function ExtractUnambiguousQuestId(result)
    if type(result) == "number" and result > 0 then
        return result, false
    end
    if type(result) ~= "table" then
        return nil, false
    end
    local foundId = nil
    for k, v in pairs(result) do
        local qid = nil
        if type(v) == "number" and v > 0 then
            qid = v
        elseif type(k) == "number" and k > 0 and v == true then
            qid = k
        end
        if qid then
            if foundId == nil then
                foundId = qid
            elseif foundId ~= qid then
                return nil, true -- ambiguous (multiple quest IDs share this name)
            end
        end
    end
    return foundId, false
end

function QuestCatalog.ResolveQuestIdByName(questName)
    if type(questName) ~= "string" or questName == "" then
        return nil
    end

    local cached = lqdResolvedByNameCache[questName]
    if cached ~= nil then
        return cached or nil
    end

    if QuestCatalog.IsLibQuestDataAvailable() then
        local lqd = LibQuestData
        local clientLang = GetLqdClientLang()

        -- LibQuestData v2.79 exports plural `get_questids_table(name, lang)` (prebuilt for effective_lang only).
        local lookupFn = (type(lqd.get_questids_table) == "function" and lqd.get_questids_table)
            or (type(lqd.get_questid_table) == "function" and lqd.get_questid_table)
            or nil

        local lookupCoveredClientLang = false
        if lookupFn then
            local ok, tbl = pcall(lookupFn, lqd, questName, clientLang)
            if ok then
                if lqd.effective_lang == nil or lqd.effective_lang == clientLang then
                    lookupCoveredClientLang = true
                end
                local qid, isAmbiguous = ExtractUnambiguousQuestId(tbl)
                if qid then return CacheResolvedQuestId(questName, qid) end
                if isAmbiguous then return CacheResolvedQuestId(questName, nil) end
            end
            if clientLang ~= "en" then
                local okEn, tblEn = pcall(lookupFn, lqd, questName, "en")
                if okEn then
                    local qidEn, isAmbiguousEn = ExtractUnambiguousQuestId(tblEn)
                    if qidEn then return CacheResolvedQuestId(questName, qidEn) end
                    if isAmbiguousEn then return CacheResolvedQuestId(questName, nil) end
                end
            end
        end

        -- Fallback reverse index from LibQuestData.quest_names (only when lookupFn is unavailable or lacks clientLang)
        if not lookupCoveredClientLang and type(lqd.quest_names) == "table" then
            local langTbl = lqd.quest_names[clientLang] or lqd.quest_names["en"]
            local activeLang = lqd.quest_names[clientLang] and clientLang or "en"
            if type(langTbl) == "table" then
                if lqdNameIndexLang ~= activeLang or not lqdNameIndexCache then
                    local idx = {}
                    for qid, qName in pairs(langTbl) do
                        if type(qid) == "number" and qid > 0 and type(qName) == "string" and qName ~= "" then
                            local key = SafeLower(qName)
                            if idx[key] == nil then
                                idx[key] = qid
                            elseif idx[key] ~= qid then
                                idx[key] = false -- mark ambiguous
                            end
                        end
                    end
                    lqdNameIndexCache = idx
                    lqdNameIndexLang = activeLang
                end
                local resolved = lqdNameIndexCache[SafeLower(questName)]
                if type(resolved) == "number" and resolved > 0 then
                    return CacheResolvedQuestId(questName, resolved)
                end
            end
        end
    end

    -- Native, locale-independent fallback via ESO's GetQuestName(qid) across our cataloged quest IDs
    -- (works on Console and PC without LibQuestData whenever questId == 0)
    if GetNativeCatalogQuestIdByName then
        local nativeId = GetNativeCatalogQuestIdByName(questName)
        if nativeId then
            return CacheResolvedQuestId(questName, nativeId)
        end
    end

    return CacheResolvedQuestId(questName, nil)
end

-- Build a safe ASCII slug with numeric fallback so non-ASCII locales (RU/JP/ZH) never collide
local function MakeSafeSlug(rawText, maxLen, fallbackId)
    local slug = (rawText or ""):lower():gsub("[^a-z0-9]+", "_"):gsub("^_+", ""):gsub("_+$", "")
    if maxLen and #slug > maxLen then
        slug = slug:sub(1, maxLen):gsub("_+$", "")
    end
    if slug == "" then
        local validId = (type(fallbackId) == "number" and fallbackId > 0) and fallbackId or 0
        slug = "id_" .. tostring(validId)
    end
    return slug
end

local function MakeSafeKey(prefix, rawText, maxLen, fallbackId)
    return prefix .. MakeSafeSlug(rawText, maxLen, fallbackId)
end

-- Lazily cached localized crafting skill names from ESO's GetCraftingSkillName(CRAFTING_TYPE_*)
local localizedCraftSkillList = nil

local function GetLocalizedCraftSkillList()
    if localizedCraftSkillList ~= nil then
        return localizedCraftSkillList
    end
    localizedCraftSkillList = {}
    if type(GetCraftingSkillName) == "function" then
        for cType, craftKey in pairs(CRAFT_TYPE_TO_KEY) do
            local raw = GetCraftingSkillName(cType)
            if type(raw) == "string" and raw ~= "" then
                local formatted = zo_strformat and zo_strformat("<<1>>", raw) or raw
                local lower = SafeLower(formatted)
                if lower ~= "" then
                    table.insert(localizedCraftSkillList, { name = lower, key = craftKey })
                end
            end
        end
        table.sort(localizedCraftSkillList, function(a, b)
            return #a.name > #b.name
        end)
    end
    return localizedCraftSkillList
end

-- Classify crafting writ profession from quest name (localized GetCraftingSkillName first, English fallback)
local function ClassifyCraftingWrit(questName)
    local lower = SafeLower(questName)
    if lower == "" then return nil end

    -- 1. Match localized crafting skill name from the active client locale
    local locList = GetLocalizedCraftSkillList()
    for i = 1, #locList do
        if lower:find(locList[i].name, 1, true) then
            return locList[i].key
        end
    end

    -- 2. English substring fallback
    if lower:find("blacksmith", 1, true) then return "blacksmithing" end
    if lower:find("clothier", 1, true) or lower:find("clothing", 1, true) then return "clothing" end
    if lower:find("woodwork", 1, true) then return "woodworking" end
    if lower:find("jewelry", 1, true) then return "jewelry" end
    if lower:find("alchem", 1, true) then return "alchemy" end
    if lower:find("enchant", 1, true) then return "enchanting" end
    if lower:find("provision", 1, true) then return "provisioning" end
    return nil
end

local function MatchAnyTitle(lowerName, enLowerName, pattern, plain)
    if lowerName ~= "" and lowerName:find(pattern, 1, plain) then
        return true
    end
    if enLowerName ~= "" and enLowerName ~= lowerName and enLowerName:find(pattern, 1, plain) then
        return true
    end
    return false
end

-- Verified DLC & chapter Zone Daily quest IDs -> category ("Delve", "World Boss", or World Event).
-- Locale-independent and deterministic even when a quest is already in the journal on login (npcName == "").
-- Cross-checked against LibQuestData v2.79. Evaluated BEFORE title keyword heuristics so quests like
-- 6884 ("Volcanic Virtuoso", Galen Delve) are never misclassified as Volcanic Vents.
local ZONE_DAILY_QUEST_ID_TO_CATEGORY = {
    -- Wrothgar (Guruzug = Delve, Arzorag = World Boss)
    [5504] = "Delve",      -- The Skin Trade
    [5505] = "Delve",      -- Fire in the Hold
    [5507] = "Delve",      -- Breakfast of the Bizarre
    [5509] = "Delve",      -- Parts of the Whole
    [5514] = "Delve",      -- Getting a Bellyful
    [5515] = "Delve",      -- Free Spirits
    [5518] = "World Boss", -- Meat for the Masses
    [5519] = "World Boss", -- Scholarly Salvage
    [5521] = "World Boss", -- Nature's Bounty
    [5522] = "World Boss", -- Heresy of Ignorance
    [5523] = "World Boss", -- Snow and Steam
    [5524] = "World Boss", -- Reeking of Foul Play
    -- Gold Coast (Anvil Bounty Board = Delve, Kvatch Bounty Board = World Boss)
    [5603] = "Delve",      -- Buried Evil
    [5604] = "Delve",      -- The Common Good
    [5605] = "World Boss", -- Looming Shadows
    [5606] = "World Boss", -- The Roar of the Crowds
    -- Vvardenfell (Traylan Omoril = Delve, Beleru Omoril = World Boss)
    [5915] = "Delve",      -- Tribal Troubles
    [5934] = "Delve",      -- Tax Deduction
    [5956] = "Delve",      -- Daedric Disruptions
    [5958] = "Delve",      -- Unsettled Syndicate
    [5961] = "Delve",      -- Planting Misinformation
    [5962] = "Delve",      -- Kwama Conundrum
    [5865] = "World Boss", -- Culling the Swarm
    [5866] = "World Boss", -- Oxen Free
    [5904] = "World Boss", -- Salothan's Curse
    [5906] = "World Boss", -- Siren's Song
    [5916] = "World Boss", -- The Anxious Apprentice
    [5918] = "World Boss", -- A Creeping Hunger
    -- Clockwork City (Novice Holli = Delve, Clockwork Facilitator = World Boss)
    [6073] = "Delve",      -- A Shadow Misplaced
    [6079] = "Delve",      -- Again Into the Shadows
    [6080] = "Delve",      -- A Shadow Malfunction
    [6081] = "Delve",      -- Oiling the Fans
    [6088] = "Delve",      -- Changing the Filters
    [6089] = "Delve",      -- Replacing the Commutators
    [6076] = "World Boss", -- Inciting the Imperfect
    [6077] = "World Boss", -- A Fine-Feathered Foe
    -- Summerset (Justiciar Tanorian = Delve, Justiciar Farowel = World Boss, Battlereeve Tanerline = Abyssal Geyser)
    [6152] = "Delve",          -- Pilgrimage's End
    [6156] = "Delve",          -- Snuffing Out the Light
    [6157] = "Delve",          -- A Rose's Beauty
    [6158] = "Delve",          -- Relic Runaround
    [6159] = "Delve",          -- Culling Serpents
    [6160] = "Delve",          -- Struck from Memory
    [6082] = "World Boss",     -- The Sickening Sea
    [6083] = "World Boss",     -- Taming the Wild
    [6084] = "World Boss",     -- The Abyssal Alchemist
    [6085] = "World Boss",     -- Birds of a Feather
    [6086] = "World Boss",     -- Never Forgotten
    [6087] = "World Boss",     -- Run Aground
    [6166] = "Abyssal Geyser", -- Sinking Summerset
    [6202] = "Abyssal Geyser", -- Sinking Summerset
    -- Murkmire (Bolu = Delve, Varo Hosidias = World Boss)
    [6233] = "Delve",      -- Grave Circumstances
    [6234] = "Delve",      -- Old Growth
    [6235] = "Delve",      -- Old Baubles
    [6236] = "Delve",      -- Grave Expectations
    [6237] = "Delve",      -- Grave Mementos
    [6238] = "Delve",      -- Old Enemies
    [6247] = "World Boss", -- The Weight of Words
    [6248] = "World Boss", -- Old Scrolls
    [6253] = "World Boss", -- Antique Armor
    [6264] = "World Boss", -- Sacred Candles
    [6267] = "World Boss", -- Tools of Slaughter
    [6268] = "World Boss", -- Grave Subject Matter
    -- Northern Elsweyr (Nisuzi = Delve, Ri'hirr = World Boss, Battlereeve Tanerline = Dragon Hunt)
    [6356] = "Delve",       -- Dousing the Daedric Flame
    [6359] = "Delve",       -- Wisdom in the Winds
    [6360] = "Delve",       -- Rifling Through Ruins
    [6361] = "Delve",       -- The Hungry Cat's Favor
    [6362] = "Delve",       -- The Serpent's Stampede
    [6363] = "Delve",       -- Tangled Tea Leaves
    [6377] = "World Boss",  -- Sword of the Serpent
    [6378] = "World Boss",  -- The Traders' Terror
    [6379] = "World Boss",  -- A Waking Nightmare
    [6380] = "World Boss",  -- Another Day, Another Death
    [6381] = "World Boss",  -- A Dastardly Duo
    [6382] = "World Boss",  -- The Senche of Decay
    [6357] = "Dragon Hunt", -- Dragon Hunt
    [6384] = "Dragon Hunt", -- Dragon Hunt
    -- Southern Elsweyr (Guybert Flaubert = Delve, Bruccius Baenius = World Boss)
    [6419] = "Delve",      -- Tomes of the Tsaesci
    [6431] = "Delve",      -- Sourcing the Ensorcelled
    [6432] = "Delve",      -- Solace By Candlelight
    [6436] = "Delve",      -- Lilies for Remembrance
    [6437] = "Delve",      -- Moonlit Mushrooms
    [6438] = "Delve",      -- An Answer in Blood
    [6376] = "World Boss", -- Goutfang Pariah
    [6421] = "World Boss", -- Helping the Healers
    [6422] = "World Boss", -- A Rogue and His Rice
    [6423] = "World Boss", -- Dust Smote
    [6424] = "World Boss", -- Scholarly Observations
    [6425] = "World Boss", -- Fletching Fetching
    -- Western Skyrim (Tinzen = Delve, Hidaver = World Boss, Swordthane Jylta = Harrowstorm)
    [6493] = "Delve",       -- The Strength of Giants
    [6494] = "Delve",       -- A Trail Gone Cold
    [6495] = "Delve",       -- The Preservation of Life
    [6520] = "Delve",       -- Precious Bark
    [6523] = "Delve",       -- Dwemer Disassembly
    [6524] = "Delve",       -- Spiritual Release
    [6509] = "World Boss",  -- Lost Along the Shore
    [6517] = "World Boss",  -- Moonlight Kidnapping
    [6518] = "World Boss",  -- Circle of Cheaters
    [6519] = "World Boss",  -- Mother of Shadows
    [6526] = "World Boss",  -- Feasting in the Dark
    [6527] = "World Boss",  -- Problem Growth
    [6512] = "Harrowstorm", -- Halt the Harrowstorms
    [6528] = "Harrowstorm", -- Halt the Harrowstorms
    -- The Reach (Bralthahawn = Delve, Gwenyfe = World Boss, Nelldena = Harrowstorm)
    [6557] = "Delve",       -- Wild Talismans
    [6567] = "Delve",       -- The Tainted Briarheart
    [6569] = "Delve",       -- What's Hers is Ours
    [6571] = "Delve",       -- Magic Mycology
    [6572] = "Delve",       -- Strange Contamination
    [6573] = "Delve",       -- Unhatched Menace
    [6556] = "World Boss",  -- Namira's Perversions
    [6581] = "World Boss",  -- Notes of the Void
    [6582] = "World Boss",  -- Ruptures in the Reach
    [6583] = "World Boss",  -- The Scholar's Request
    [6584] = "World Boss",  -- Guides to the Deep
    [6585] = "World Boss",  -- Discarded Treasures
    [6558] = "Harrowstorm", -- Halt the Harrowstorms
    [6559] = "Harrowstorm", -- Halt the Harrowstorms
    -- Blackwood (Deetum-Jas = Delve, Britta Silanus = World Boss)
    [6644] = "Delve",      -- A Proper Blessing
    [6665] = "Delve",      -- Shadow Tactics
    [6668] = "Delve",      -- Beauty Amid Danger
    [6673] = "Delve",      -- Conflict of Interest
    [6674] = "Delve",      -- Breaking the Chain
    [6675] = "Delve",      -- Insect Savior
    [6645] = "World Boss", -- Legend of the Man-Bull
    [6649] = "World Boss", -- Goblin Research
    [6650] = "World Boss", -- Rites of the Sul-Xan
    [6651] = "World Boss", -- A Reign of Frogs
    [6652] = "World Boss", -- The Trophy-Taker
    [6653] = "World Boss", -- Call of the Ruinach
    -- The Deadlands (Luna Beriel = Delve, Vaveli Indavel = World Boss)
    [6710] = "Delve",      -- Propaganda Suppressed
    [6711] = "Delve",      -- Brandfire Reformatory Relics
    [6712] = "Delve",      -- Forgotten Grave Goods
    [6713] = "Delve",      -- Flowers in the Folly
    [6714] = "Delve",      -- Clandestine Communications
    [6715] = "Delve",      -- A Discreet Pickup
    [6716] = "World Boss", -- Dangerous Business
    [6717] = "World Boss", -- The Mind's Eye
    [6718] = "World Boss", -- Unmaker's Hoard
    [6719] = "World Boss", -- Careless Contamination
    [6720] = "World Boss", -- Retrieval Gone Awry
    [6721] = "World Boss", -- A Paralyzing Lesson
    -- High Isle (Wayllod = Delve, Parisse Plouff = World Boss, Druid Peeska = Volcanic Vent)
    [6805] = "Delve",         -- A Final Peace
    [6815] = "Delve",         -- Seek and Destroy
    [6818] = "Delve",         -- Prison Problems
    [6821] = "Delve",         -- Ascendant Shadows
    [6825] = "Delve",         -- Pirate Problems
    [6826] = "Delve",         -- Druidic Research
    [6803] = "World Boss",    -- Avarice of the Eldertide
    [6807] = "World Boss",    -- The Sable Knight
    [6808] = "World Boss",    -- Wildhorn's Wrath
    [6809] = "World Boss",    -- Arcane Research
    [6816] = "World Boss",    -- The Serpent Caller
    [6822] = "World Boss",    -- A Special Reagent
    [6812] = "Volcanic Vent", -- Venting the Threat
    [6813] = "Volcanic Vent", -- Venting the Threat
    -- Galen (Juline Courcelles = Delve, Druid Laurel = World Boss, Druid Aishabeh = Volcanic Vent)
    [6883] = "Delve",         -- Radiant Souvenirs
    [6884] = "Delve",         -- Volcanic Virtuoso
    [6885] = "Delve",         -- Critter Capture
    [6886] = "Delve",         -- Flower Fancier
    [6887] = "Delve",         -- Helpful Handbills
    [6888] = "Delve",         -- Marking the Path
    [6878] = "World Boss",    -- Sunflower Stamina
    [6881] = "World Boss",    -- A Wailing Wood
    [6889] = "World Boss",    -- The Moth Study
    [6890] = "World Boss",    -- Recovered Relics
    [6891] = "World Boss",    -- Three-Pronged Approach
    [6892] = "World Boss",    -- Shrines on Shaky Ground
    [6899] = "Volcanic Vent", -- Imminent Hazard
    [6901] = "Volcanic Vent", -- Imminent Hazard
    -- Telvanni Peninsula / Apocrypha (Ordinator Tilena = Delve, Ordinator Nelyn = World Boss, Ordinator Tandasea = Bastion Nymic)
    [7033] = "Delve",         -- Egg Raider
    [7034] = "Delve",         -- Snatch and Run
    [7035] = "Delve",         -- Bound in Secrecy
    [7036] = "Delve",         -- Secrets Reclaimed
    [7037] = "Delve",         -- Secret Protection
    [7038] = "Delve",         -- Manifesting Hope
    [7039] = "World Boss",    -- Reenactment Gone Awry
    [7040] = "World Boss",    -- Tracking Nightmares
    [7041] = "World Boss",    -- Devourer of Dreams
    [7042] = "World Boss",    -- An Ancient Omniscience
    [7043] = "World Boss",    -- Arcane Residue
    [7044] = "World Boss",    -- Breaking the Chains
    [7056] = "Bastion Nymic", -- Bastion Nymic - Fungal Downs
    [7057] = "Bastion Nymic", -- Bastion Nymic - Writhing Wastes
    [7058] = "Bastion Nymic", -- Bastion Nymic - Fallen Hues
    -- West Weald (Commandant Salerius = Delve, Lieutenant Agrance = World Boss, Legionary Jaida = Mirrormoor)
    [7108] = "Delve",      -- Venom Hunt
    [7111] = "Delve",      -- Loan Recall
    [7112] = "Delve",      -- Trinkets from the Reach
    [7113] = "Delve",      -- A Calamitous Error
    [7114] = "Delve",      -- A Study in Tharriker
    [7115] = "Delve",      -- Ruinous Evaluation
    [7109] = "World Boss", -- Spinning Out
    [7116] = "World Boss", -- Fate-Eater
    [7117] = "World Boss", -- Training Camp
    [7118] = "World Boss", -- Baleful Bluffs
    [7119] = "World Boss", -- Recollection Rendezvous
    [7120] = "World Boss", -- Hazardous Waters
    [7110] = "Mirrormoor", -- Mirrormoor Incursion
    [7182] = "Mirrormoor", -- Mirrormoor Incursion
    -- Solstice (Lector Volonaro = Delve, Morlia = World Boss, General Zasimba = Siege Camp)
    [7261] = "Delve",      -- Save the Ruins!
    [7262] = "Delve",      -- Sanguine's Solace
    [7263] = "Delve",      -- Candleflies for the Dead
    [7267] = "Delve",      -- Samples Needed
    [7268] = "Delve",      -- Black Worm Relics
    [7269] = "Delve",      -- Fragments of Fear
    [7264] = "World Boss", -- Gaulm's Lair
    [7265] = "World Boss", -- Guardians Gone Bad
    [7266] = "World Boss", -- Tidewash Stranded
    [7270] = "World Boss", -- Ghishzor's Ritual
    [7271] = "World Boss", -- Soulcaller's Curse
    [7272] = "World Boss", -- Wo-Xeeth's Wrath
    [7275] = "Siege Camp", -- Protecting the Besieged
    [7471] = "Siege Camp", -- Protecting the Besieged
}

-- Lazily built native reverse index (SafeLower(GetQuestName(qid)) -> qid) over all cataloged
-- quest IDs so quest-ID tables work on Console and PC without LibQuestData whenever questId == 0.
local nativeCatalogNameIndex = nil

local function AddCatalogQuestIdToIndex(idx, qid)
    if type(qid) ~= "number" or qid <= 0 then return end
    local rawName = GetQuestName(qid)
    if type(rawName) ~= "string" or rawName == "" then return end
    local key = SafeLower(rawName)
    if key == "" then return end
    if idx[key] == nil then
        idx[key] = qid
    elseif idx[key] ~= qid then
        idx[key] = false -- ambiguous across multiple cataloged quest IDs
    end
end

GetNativeCatalogQuestIdByName = function(questName)
    if type(questName) ~= "string" or questName == "" then return nil end
    if nativeCatalogNameIndex == nil then
        local idx = {}
        if type(GetQuestName) == "function" then
            for qid in pairs(CRAFT_WRIT_QUEST_ID_TO_KEY) do
                AddCatalogQuestIdToIndex(idx, qid)
            end
            for qid in pairs(PLEDGE_QUEST_ID_TO_TASK) do
                AddCatalogQuestIdToIndex(idx, qid)
            end
            for qid in pairs(DRAGONGUARD_DAILY_QUEST_IDS) do
                AddCatalogQuestIdToIndex(idx, qid)
            end
            for qid in pairs(CYRODIIL_TOWN_QUEST_IDS) do
                AddCatalogQuestIdToIndex(idx, qid)
            end
            for qid in pairs(NEW_LIFE_QUEST_IDS) do
                AddCatalogQuestIdToIndex(idx, qid)
            end
            for qid in pairs(ZONE_DAILY_QUEST_ID_TO_CATEGORY) do
                AddCatalogQuestIdToIndex(idx, qid)
            end
            for _, qid in pairs(QuestCatalog.CRAFT_CERT_QUESTS) do
                AddCatalogQuestIdToIndex(idx, qid)
            end
            for _, qidList in pairs(QuestCatalog.UNLOCK_QUESTS) do
                if type(qidList) == "table" then
                    for _, qid in ipairs(qidList) do
                        AddCatalogQuestIdToIndex(idx, qid)
                    end
                end
            end
        end
        nativeCatalogNameIndex = idx
    end
    local resolved = nativeCatalogNameIndex[SafeLower(questName)]
    if type(resolved) == "number" and resolved > 0 then
        return resolved
    end
    return nil
end

-- Verified Zone Daily NPC givers -> category (O(1) exact lowercase fallback for new/unlisted quests)
local ZONE_DAILY_NPC_TO_CATEGORY = {
    -- Delve givers
    ["guruzug"]               = "Delve",      -- Wrothgar
    ["traylan omoril"]        = "Delve",      -- Vvardenfell
    ["novice holli"]          = "Delve",      -- Clockwork City
    ["justiciar tanorian"]    = "Delve",      -- Summerset
    ["bolu"]                  = "Delve",      -- Murkmire
    ["nisuzi"]                = "Delve",      -- Northern Elsweyr
    ["guybert flaubert"]      = "Delve",      -- Southern Elsweyr
    ["tinzen"]                = "Delve",      -- Western Skyrim
    ["bralthahawn"]           = "Delve",      -- The Reach
    ["deetum-jas"]            = "Delve",      -- Blackwood
    ["luna beriel"]           = "Delve",      -- The Deadlands
    ["wayllod"]               = "Delve",      -- High Isle
    ["juline courcelles"]     = "Delve",      -- Galen
    ["ordinator tilena"]      = "Delve",      -- Telvanni Peninsula / Apocrypha
    ["commandant salerius"]   = "Delve",      -- West Weald
    ["lector volonaro"]       = "Delve",      -- Solstice
    -- World Boss givers
    ["arzorag"]               = "World Boss", -- Wrothgar
    ["beleru omoril"]         = "World Boss", -- Vvardenfell
    ["clockwork facilitator"] = "World Boss", -- Clockwork City
    ["justiciar farowel"]     = "World Boss", -- Summerset
    ["varo hosidias"]         = "World Boss", -- Murkmire
    ["ri'hirr"]               = "World Boss", -- Northern Elsweyr
    ["bruccius baenius"]      = "World Boss", -- Southern Elsweyr
    ["hidaver"]               = "World Boss", -- Western Skyrim
    ["gwenyfe"]               = "World Boss", -- The Reach
    ["britta silanus"]        = "World Boss", -- Blackwood
    ["vaveli indavel"]        = "World Boss", -- The Deadlands
    ["parisse plouff"]        = "World Boss", -- High Isle
    ["druid laurel"]          = "World Boss", -- Galen
    ["ordinator nelyn"]       = "World Boss", -- Telvanni Peninsula / Apocrypha
    ["lieutenant agrance"]    = "World Boss", -- West Weald
    ["morlia"]                = "World Boss", -- Solstice
    -- World Event / Incursion givers
    ["druid peeska"]          = "Volcanic Vent", -- High Isle
    ["druid aishabeh"]        = "Volcanic Vent", -- Galen
    ["swordthane jylta"]      = "Harrowstorm",   -- Western Skyrim
    ["nelldena"]              = "Harrowstorm",   -- The Reach
    ["ordinator tandasea"]    = "Bastion Nymic", -- Telvanni Peninsula / Apocrypha
    ["legionary jaida"]       = "Mirrormoor",    -- West Weald
    ["general zasimba"]       = "Siege Camp",    -- Solstice
}

-- Classify a repeatable zone daily into a stable category:
-- 1. Verified quest ID (locale-independent, works on login when npcName == "")
-- 2. Verified NPC giver name (fallback for unlisted/future quests from known givers)
-- 3. Known World Event title keywords (future-proof fallback)
-- 4. "Daily" fallback for other/unknown zone dailies
local function InferZoneDailyCategory(questId, questName, zoneName, npcName, zoneId, enLowerName)
    if type(questId) == "number" and questId > 0 then
        local byId = ZONE_DAILY_QUEST_ID_TO_CATEGORY[questId]
        if byId then
            return byId
        end
    end

    local n = SafeLower(npcName)
    local z = SafeLower(zoneName)
    if n ~= "" then
        local byNpc = ZONE_DAILY_NPC_TO_CATEGORY[n]
        if byNpc then
            return byNpc
        end
        if n == "battlereeve tanerline" then
            if zoneId == ZONE_ID_NORTHERN_ELSWEYR or zoneId == ZONE_ID_SOUTHERN_ELSWEYR or z:find("elsweyr", 1, true) then
                return "Dragon Hunt"
            elseif zoneId == ZONE_ID_SUMMERSET or z:find("summerset", 1, true) then
                return "Abyssal Geyser"
            end
        end
    end

    local q = SafeLower(questName)
    local eq = enLowerName or ""

    -- Known World Event / Incursion dailies across chapters & DLCs
    if MatchAnyTitle(q, eq, "bastion nymic", true) or MatchAnyTitle(q, eq, "nymic", true) or n:find("tandasea", 1, true) then
        return "Bastion Nymic"
    end
    if MatchAnyTitle(q, eq, "mirrormoor", true) or MatchAnyTitle(q, eq, "mosaic", true) then
        return "Mirrormoor"
    end
    if MatchAnyTitle(q, eq, "siege camp", true) or MatchAnyTitle(q, eq, "protecting the besieged", true) or n:find("zasimba", 1, true)
        or (zoneId == ZONE_ID_SOLSTICE and MatchAnyTitle(q, eq, "writhing", true))
    then
        return "Siege Camp"
    end
    -- Word-bounded "vent"/"vents" (prevents false matches on "event", "prevent", "covenant", "adventure")
    if MatchAnyTitle(q, eq, "volcanic", true)
        or MatchAnyTitle(q, eq, "imminent hazard", true)
        or (" " .. q .. " "):find("[^%a]vents?[^%a]")
        or (eq ~= "" and eq ~= q and (" " .. eq .. " "):find("[^%a]vents?[^%a]"))
    then
        return "Volcanic Vent"
    end
    if MatchAnyTitle(q, eq, "harrowstorm", true) then
        return "Harrowstorm"
    end
    if MatchAnyTitle(q, eq, "abyssal", true) or MatchAnyTitle(q, eq, "geyser", true) or MatchAnyTitle(q, eq, "sinking summerset", true) then
        return "Abyssal Geyser"
    end
    if MatchAnyTitle(q, eq, "oblivion portal", true)
        or (MatchAnyTitle(q, eq, "deadlands", true) and MatchAnyTitle(q, eq, "portal", true))
    then
        return "World Event"
    end
    if MatchAnyTitle(q, eq, "dragon", true)
        and (zoneId == ZONE_ID_NORTHERN_ELSWEYR or zoneId == ZONE_ID_SOUTHERN_ELSWEYR or z:find("elsweyr", 1, true))
    then
        return "Dragon Hunt"
    end

    return "Daily"
end

local function ClassifyBaseDungeonPledgeByName(lowerName, enLowerName)
    for _, dName in ipairs(MAJ_DUNGEONS) do
        if MatchAnyTitle(lowerName, enLowerName, dName, true) then
            return "undaunted_maj"
        end
    end
    for _, dName in ipairs(GLIRION_DUNGEONS) do
        if MatchAnyTitle(lowerName, enLowerName, dName, true) then
            return "undaunted_glirion"
        end
    end
    return "undaunted_urgarlag"
end

local function IsInCyrodiilZone(zoneId, lowerZone)
    return (zoneId == ZONE_ID_CYRODIIL)
        or (zoneId == 0 and (lowerZone == "" or lowerZone:find("cyrodiil", 1, true) ~= nil))
end

local function BuildZoneDailyResult(questId, questName, zoneName, npcName, zoneId, enLowerName, explicitCategory)
    local cleanZone = (zoneName ~= "" and zoneName) or "Tamriel"
    local category = explicitCategory or InferZoneDailyCategory(questId, questName, cleanZone, npcName, zoneId, enLowerName)
    local catSlug = MakeSafeSlug(category, nil, 0)
    local key
    if zoneId > 0 then
        key = string.format("zone_%d_%s", zoneId, catSlug)
    else
        key = "zone_" .. MakeSafeSlug(cleanZone, nil, questId) .. "_" .. catSlug
    end
    return {
        kind = "zone",
        key = key,
        zone = cleanZone,
        category = category,
        label = string.format("%s: %s", cleanZone, category),
    }
end

-- Main quest classifier.
-- `info` fields (all optional except quest metadata):
--   questId, questName/name, questType, repeatType, isRepeatable,
--   zoneName, zoneId (<= 0 treated as unknown), npcName,
--   instanceType (11th return of GetJournalQuestInfo),
--   craftType (from GetQuestConditionItemInfo), isMasterWrit (from GetQuestConditionMasterWritInfo)
-- Returns a descriptor table or nil if this quest is not tracked by DailyTracker:
--   { kind = "crafting", craftKey = "blacksmithing" }
--   { kind = "task",     taskKey  = "undaunted_maj" }
--   { kind = "event",    key = "evt_...", label = "Event: ..." }
--   { kind = "zone",     key = "zone_...", zone = "...", category = "...", label = "Zone: Category" }
function QuestCatalog.ClassifyQuest(info)
    if not info then return nil end

    local questName  = info.questName or info.name or ""
    local lowerName  = SafeLower(questName)
    local questId    = (type(info.questId) == "number" and info.questId > 0) and info.questId or 0
    local questType  = info.questType or 0
    local repeatType = info.repeatType or 0
    local zoneName   = info.zoneName or ""
    local lowerZone  = SafeLower(zoneName)
    local zoneId     = (type(info.zoneId) == "number" and info.zoneId > 0) and info.zoneId or 0
    local npcLower   = SafeLower(info.npcName)

    -- LibQuestData enrichment: resolve missing questId by name, and fetch canonical English title + repeatType
    if questId == 0 and questName ~= "" then
        local resolvedId = QuestCatalog.ResolveQuestIdByName(questName)
        if resolvedId and resolvedId > 0 then
            questId = resolvedId
        end
    end

    local enLowerName = ""
    local lqdRepeatType = nil
    if questId > 0 and QuestCatalog.IsLibQuestDataAvailable() then
        local enName = GetLqdQuestName(questId, "en")
        if enName and enName ~= "" then
            enLowerName = SafeLower(enName)
        end
        lqdRepeatType = GetLqdQuestRepeat(questId)
    end

    if info.isRepeatable == nil and (info.repeatType == nil or info.repeatType == 0) and type(lqdRepeatType) == "number" then
        repeatType = lqdRepeatType
    end

    local isRepeatable
    if info.isRepeatable ~= nil then
        isRepeatable = (info.isRepeatable == true)
    else
        -- Strictly repeatable quests only (excludes both QUEST_REPEAT_NOT_REPEATABLE [0]
        -- and once-per-event holiday intros QUEST_REPEAT_EVENT_RESET [3])
        isRepeatable = (repeatType == QUEST_REPEAT_DAILY or repeatType == QUEST_REPEAT_REPEATABLE)
    end

    -- 1. Daily Crafting Writs (exclude Master Writs and one-time Certifications)
    if questType == QUEST_TYPE_CRAFTING then
        if info.isMasterWrit then
            return nil
        end
        local knownWritCraft = (questId > 0) and CRAFT_WRIT_QUEST_ID_TO_KEY[questId] or nil
        if knownWritCraft or repeatType == QUEST_REPEAT_DAILY or (isRepeatable and MatchAnyTitle(lowerName, enLowerName, "writ", true)) then
            local isMasterFallback = (info.isMasterWrit == nil)
                and (MatchAnyTitle(lowerName, enLowerName, "masterful", true)
                    or MatchAnyTitle(lowerName, enLowerName, "sealed", true))
            if not isMasterFallback and not MatchAnyTitle(lowerName, enLowerName, "certification", true) then
                local craftKey = (info.craftType and CRAFT_TYPE_TO_KEY[info.craftType]) or knownWritCraft or nil
                if not craftKey and (info.craftType == nil or info.craftType == 0) then
                    craftKey = ClassifyCraftingWrit(questName)
                    if not craftKey and enLowerName ~= "" and enLowerName ~= lowerName then
                        craftKey = ClassifyCraftingWrit(enLowerName)
                    end
                end
                if craftKey then
                    return { kind = "crafting", craftKey = craftKey }
                end
            end
        end
        return nil
    end

    -- 2. Intrinsic Quest-ID & Quest-Type Matching (evaluated BEFORE transient npcName so group-shared
    --    quests accepted during NPC chatter cannot be misattributed to the NPC)

    -- 2a. Undaunted Pledges & Delve (locale-independent via questId + instanceType)
    if questId > 0 and PLEDGE_QUEST_ID_TO_TASK[questId] then
        return { kind = "task", taskKey = PLEDGE_QUEST_ID_TO_TASK[questId] }
    end
    local hasPledgePrefix = MatchAnyTitle(lowerName, enLowerName, "^pledge:", false)
    if questType == QUEST_TYPE_UNDAUNTED_PLEDGE or hasPledgePrefix then
        if info.instanceType ~= nil then
            local dungeonInstanceType = ZONE_DISPLAY_TYPE_DUNGEON or INSTANCE_DISPLAY_TYPE_DUNGEON or INSTANCE_TYPE_GROUP
            if dungeonInstanceType and info.instanceType == dungeonInstanceType then
                if hasPledgePrefix then
                    return { kind = "task", taskKey = ClassifyBaseDungeonPledgeByName(lowerName, enLowerName) }
                end
                return { kind = "task", taskKey = "undaunted_urgarlag" }
            else
                return { kind = "task", taskKey = "undaunted_delve" }
            end
        elseif hasPledgePrefix then
            return { kind = "task", taskKey = ClassifyBaseDungeonPledgeByName(lowerName, enLowerName) }
        elseif npcLower ~= "" and NPC_TO_FIXED_TASK[npcLower] then
            return { kind = "task", taskKey = NPC_TO_FIXED_TASK[npcLower] }
        elseif npcLower:find("bolgrul", 1, true) then
            return { kind = "task", taskKey = "undaunted_delve" }
        elseif npcLower:find("urgarlag", 1, true)
            or MatchAnyTitle(lowerName, enLowerName, "urgarlag", true)
            or lowerName:find(":", 1, true)
            or lowerName:find("\239\188\154", 1, true)
        then
            return { kind = "task", taskKey = "undaunted_urgarlag" }
        else
            return { kind = "task", taskKey = "undaunted_delve" }
        end
    end

    -- 2b. Guild & Fixed Daily Quests (prefer numeric zoneId / questType ahead of English/LQD name fallback)
    if isRepeatable and MatchAnyTitle(lowerName, enLowerName, "^dark anchors in ", false) then
        return { kind = "task", taskKey = "fighters_daily" }
    end
    if isRepeatable and MatchAnyTitle(lowerName, enLowerName, "^madness in ", false) then
        return { kind = "task", taskKey = "mages_daily" }
    end
    if (isRepeatable and MatchAnyTitle(lowerName, enLowerName, "^sacrament:", false))
        or (questType == QUEST_TYPE_GUILD and repeatType == QUEST_REPEAT_DAILY
            and (zoneId == ZONE_ID_GOLD_COAST or lowerZone:find("gold coast", 1, true)))
    then
        return { kind = "task", taskKey = "db_daily" }
    end
    if (isRepeatable and MatchAnyTitle(lowerName, enLowerName, "^heist:", false))
        or (questType == QUEST_TYPE_GUILD and repeatType == QUEST_REPEAT_DAILY
            and (zoneId == ZONE_ID_HEWS_BANE or lowerZone:find("hew's bane", 1, true)))
    then
        return { kind = "task", taskKey = "thieves_daily" }
    end
    if isRepeatable and ((QUEST_TYPE_TRIBUTE and questType == QUEST_TYPE_TRIBUTE)
        or MatchAnyTitle(lowerName, enLowerName, "cards across the continent", true)
        or MatchAnyTitle(lowerName, enLowerName, "dueling tributes", true))
    then
        return { kind = "task", taskKey = "tales_of_tribute" }
    end
    if isRepeatable and (zoneId == ZONE_ID_INFINITE_ARCHIVE or lowerZone:find("infinite archive", 1, true)) then
        return { kind = "task", taskKey = "infinite_archive" }
    end
    if isRepeatable then
        if (questId > 0 and DRAGONGUARD_DAILY_QUEST_IDS[questId])
            or zoneId == ZONE_ID_TIDEHOLM
            or lowerZone:find("dragonguard sanctum", 1, true)
            or lowerZone:find("tideholm", 1, true)
            or DRAGONGUARD_DAILY_SET[lowerName]
            or (enLowerName ~= "" and DRAGONGUARD_DAILY_SET[enLowerName])
        then
            return { kind = "task", taskKey = "dragonguard" }
        end
    end

    -- 2c. Cyrodiil Town Dailies (all 48 verified quest IDs; evaluated BEFORE HOLIDAY_PATTERNS so e.g.
    --     4507 "Offerings to Zenithar" maps to Cropsford rather than Zeal of Zenithar)
    if questId > 0 and CYRODIIL_TOWN_QUEST_IDS[questId] then
        local evt = CYRODIIL_TOWN_QUEST_IDS[questId]
        return { kind = "event", key = evt.key, label = evt.label }
    end

    -- 2d. Imperial City & Sewers Dailies (locale-independent via zoneId 584/643/1236)
    if isRepeatable
        and (zoneId == ZONE_ID_IMPERIAL_CITY
            or zoneId == ZONE_ID_IMPERIAL_SEWERS_1
            or zoneId == ZONE_ID_IMPERIAL_SEWERS_2
            or lowerZone:find("imperial city", 1, true)
            or lowerZone:find("imperial sewers", 1, true))
    then
        return { kind = "event", key = "evt_imperial_city", label = "Event: Imperial City" }
    end

    -- 3. Known Repeatable Holiday Quest IDs & Patterns (repeatable only; excludes intros & non-repeatable holiday writs)
    if isRepeatable and not info.isMasterWrit then
        if questId > 0 and NEW_LIFE_QUEST_IDS[questId] then
            local nl = NEW_LIFE_QUEST_IDS[questId]
            return { kind = "event", key = nl.key, label = nl.label }
        end
        for _, group in ipairs(HOLIDAY_EVENT_GROUPS) do
            for _, pattern in ipairs(group.patterns) do
                if MatchAnyTitle(lowerName, enLowerName, pattern, true) then
                    return { kind = "event", key = group.key, label = group.label }
                end
            end
        end
    end

    -- 4. NPC Giver Attribution (O(1) exact lookup first, substring fallback only on miss)
    if npcLower ~= "" and isRepeatable and not info.isMasterWrit then
        local exactTask = NPC_TO_FIXED_TASK[npcLower]
        if exactTask then
            return { kind = "task", taskKey = exactTask }
        end
        local exactCyro = CYRODIIL_TOWN_NPCS[npcLower]
        if exactCyro then
            if not exactCyro.exact or IsInCyrodiilZone(zoneId, lowerZone) then
                return { kind = "event", key = exactCyro.key, label = exactCyro.label }
            end
        end
        local exactHoliday = HOLIDAY_NPC_EXACT[npcLower]
        if exactHoliday then
            return { kind = "event", key = exactHoliday.key, label = exactHoliday.label }
        end

        -- Substring fallback only when exact lookup misses
        for npcKey, taskKey in pairs(NPC_TO_FIXED_TASK) do
            if npcLower:find(npcKey, 1, true) then
                return { kind = "task", taskKey = taskKey }
            end
        end
        for npcKey, evt in pairs(CYRODIIL_TOWN_NPCS) do
            if not evt.exact and npcLower:find(npcKey, 1, true) then
                return { kind = "event", key = evt.key, label = evt.label }
            end
        end
        for npcKey, evt in pairs(HOLIDAY_NPC_EXACT) do
            if npcLower:find(evt.substr or npcKey, 1, true) then
                return { kind = "event", key = evt.key, label = evt.label }
            end
        end
    end

    -- 4b. Explicitly Cataloged Zone Dailies (evaluated BEFORE Step 5 generic holiday fallback so
    --     event-tagged zone dailies like Solstice 7275 "Protecting the Besieged" [type=12, rep=1]
    --     route to their canonical zone daily row rather than evt_holiday_7275)
    if questId > 0 and isRepeatable and not info.isMasterWrit then
        local explicitCategory = ZONE_DAILY_QUEST_ID_TO_CATEGORY[questId]
        if explicitCategory then
            return BuildZoneDailyResult(questId, questName, zoneName, info.npcName, zoneId, enLowerName, explicitCategory)
        end
    end

    -- 5. Generic Repeatable Holiday Events (auto-detects future seasonal events without capturing one-time intros/writs)
    if questType == QUEST_TYPE_HOLIDAY_EVENT and isRepeatable and not info.isMasterWrit then
        local safeKey = (questId > 0)
            and ("evt_holiday_" .. tostring(questId))
            or MakeSafeKey("evt_holiday_", questName, 28, 0)
        return { kind = "event", key = safeKey, label = "Event: " .. questName }
    end

    -- 6. Dynamic Zone Dailies: any other QUEST_REPEAT_DAILY quest
    -- Keyed by numeric zoneId when available (locale-safe and collision-free on RU/JP/ZH clients).
    if repeatType == QUEST_REPEAT_DAILY then
        return BuildZoneDailyResult(questId, questName, zoneName, info.npcName, zoneId, enLowerName, nil)
    end

    return nil
end

-- ============================================================================
-- Undaunted Curated Monster Shoulder Coffers (8-key targeted 2-set coffers)
-- ============================================================================
-- Verified against LibSets v0.94 (API 101050/101051: setType=LIBSETS_SETTYPE_MONSTER
-- with undauntedChestId 1=Glirion, 2=Maj, 3=Urgarlag) and ESO-Hub / UESP vendor tables.
-- Excludes 1-key Mystery coffers, Imperial City Tel Var monster sets (598-600, 634-636),
-- Cyrodiil AP monster sets (711-713), Night Market Season 0 monster sets (849-851),
-- and Solo Dungeon monster sets (876-877).
QuestCatalog.UNDAUNTED_COFFER_COST = 8

QuestCatalog.UNDAUNTED_COFFER_NPCS = {
    {
        key = "maj",
        name = "Maj al-Ragath",
        coffers = {
            { id = "coffer_maj_banished_cells",    name = "Banished Cells",    setIds = { 265, 170 } }, -- Shadowrend (I), Maw of the Infernal (II)
            { id = "coffer_maj_darkshade_caverns", name = "Darkshade Caverns", setIds = { 268, 166 } }, -- Sentinel of Rkugamz (I), Engine Guardian (II)
            { id = "coffer_maj_elden_hollow",      name = "Elden Hollow",      setIds = { 269, 167 } }, -- Chokethorn (I), Nightflame (II)
            { id = "coffer_maj_fungal_grotto",     name = "Fungal Grotto",     setIds = { 266, 162 } }, -- Kra'gh (I), Spawn of Mephala (II)
            { id = "coffer_maj_spindleclutch",     name = "Spindleclutch",     setIds = { 267, 163 } }, -- Swarm Mother (I), Bloodspawn (II)
            { id = "coffer_maj_wayrest_sewers",    name = "Wayrest Sewers",    setIds = { 270, 165 } }, -- Slimecraw (I), Scourge Harvester (II)
        },
    },
    {
        key = "glirion",
        name = "Glirion the Redbeard",
        coffers = {
            { id = "coffer_glirion_city_of_ash",          name = "City of Ash",          setIds = { 272, 169 } }, -- Infernal Guardian (I), Valkyn Skoria (II)
            { id = "coffer_glirion_crypt_of_hearts",      name = "Crypt of Hearts",      setIds = { 273, 168 } }, -- Ilambris (I), Nerien'eth (II)
            { id = "coffer_glirion_frigid_crucible",      name = "Frigid Crucible",      setIds = { 274, 278 } }, -- Iceheart (Direfrost Keep), The Troll King (Blessed Crucible)
            { id = "coffer_glirion_sands_and_madness",    name = "Sands and Madness",    setIds = { 276, 280 } }, -- Tremorscale (Volenfell), Grothdarr (Vaults of Madness)
            { id = "coffer_glirion_serpents_and_sailors", name = "Serpents and Sailors", setIds = { 271, 277 } }, -- Sellistrix (Arx Corinium), Pirate Skeleton (Blackheart Haven)
            { id = "coffer_glirion_winds_and_webs",       name = "Winds and Webs",       setIds = { 275, 279 } }, -- Stormfist (Tempest Island), Selene (Selene's Web)
        },
    },
    {
        key = "urgarlag",
        name = "Urgarlag Chief-bane",
        coffers = {
            { id = "coffer_urgarlag_imperial_city",      name = "Imperial City",      setIds = { 164, 183 } }, -- Lord Warden (ICP), Molag Kena (WGT)
            { id = "coffer_urgarlag_shadows_of_the_hist", name = "Shadows of the Hist", setIds = { 256, 257 } }, -- Mighty Chudan (RoM), Velidreth (CoS)
            { id = "coffer_urgarlag_horns_of_the_reach", name = "Horns of the Reach", setIds = { 341, 342 } }, -- Earthgore (BRF), Domihaus (FH)
            { id = "coffer_urgarlag_dragon_bones",       name = "Dragon Bones",       setIds = { 349, 350 } }, -- Thurvokun (FL), Zaan (SCP)
            { id = "coffer_urgarlag_wolfhunter",         name = "Wolfhunter",         setIds = { 397, 398 } }, -- Balorgh (MoS), Vykosa (MHK)
            { id = "coffer_urgarlag_wrathstone",         name = "Wrathstone",         setIds = { 432, 436 } }, -- Stonekeeper (FV), Symphony of Blades (DoM)
            { id = "coffer_urgarlag_scalebreaker",       name = "Scalebreaker",       setIds = { 458, 459 } }, -- Grundwulf (MGF), Maarselok (LoM)
            { id = "coffer_urgarlag_harrowstorm",        name = "Harrowstorm",        setIds = { 478, 479 } }, -- Mother Ciannait (IR), Kjalnar's Nightmare (UG)
            { id = "coffer_urgarlag_stonethorn",         name = "Stonethorn",         setIds = { 534, 535 } }, -- Stone Husk (SG), Lady Thorn (CT)
            { id = "coffer_urgarlag_flames_of_ambition", name = "Flames of Ambition", setIds = { 577, 578 } }, -- Encratis's Behemoth (BDV), Baron Zaudrus (TC)
            { id = "coffer_urgarlag_waking_flame",       name = "Waking Flame",       setIds = { 608, 609 } }, -- Prior Thierric (RPB), Magma Incarnate (TDC)
            { id = "coffer_urgarlag_ascending_tide",     name = "Ascending Tide",     setIds = { 632, 633 } }, -- Kargaeda (CA), Nazaray (SR)
            { id = "coffer_urgarlag_lost_depths",        name = "Lost Depths",        setIds = { 666, 667 } }, -- Archdruid Devyric (ERE), Euphotic Gatekeeper (GD)
            { id = "coffer_urgarlag_scribes_of_fate",    name = "Scribes of Fate",    setIds = { 683, 687 } }, -- Roksa the Warped (BS), Ozezan the Inferno (SH)
            { id = "coffer_urgarlag_scions_of_ithelia",  name = "Scions of Ithelia",  setIds = { 734, 738 } }, -- Anthelmir's Construct (OP), The Blind (BV)
            { id = "coffer_urgarlag_fallen_banners",     name = "Fallen Banners",     setIds = { 797, 801 } }, -- Squall of Retribution (ER), Orpheon the Tactician (LS)
            { id = "coffer_urgarlag_feast_of_shadows",   name = "Feast of Shadows",   setIds = { 828, 829 } }, -- Black Gem Monstrosity (BGF), Bar-Sakka (NC)
        },
    },
}
