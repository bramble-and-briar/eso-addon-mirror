local ADDON_NAME = "DungeonQuestTracker"

-- Base Game 4-player Group Dungeon quests
local BASE_DUNGEON_QUESTS = {
    { dungeon = "The Banished Cells I",     quest = "Banishing the Banished" },
    { dungeon = "The Banished Cells II",    quest = "The Plan" },
    { dungeon = "Fungal Grotto I",          quest = "Kings of the Grotto" },
    { dungeon = "Fungal Grotto II",         quest = "Lighting the Shadows" },
    { dungeon = "Spindleclutch I",          quest = "Deadly Whispers" },
    { dungeon = "Spindleclutch II",         quest = "Blood Relations" },
    { dungeon = "Darkshade Caverns I",      quest = "Mine All Mine" },
    { dungeon = "Darkshade Caverns II",     quest = "What Was Lost" },
    { dungeon = "Elden Hollow I",           quest = "Ancient Remains" },
    { dungeon = "Elden Hollow II",          quest = "Consuming Darkness" },
    { dungeon = "Wayrest Sewers I",         quest = "Deception in the Dark" },
    { dungeon = "Wayrest Sewers II",        quest = "No Second Chances" },
    { dungeon = "Arx Corinium",             quest = "Force of Nature" },
    { dungeon = "City of Ash I",            quest = "Razor's Edge" },
    { dungeon = "City of Ash II",           quest = "Return to Ash" },
    { dungeon = "Crypt of Hearts I",        quest = "Lover's Torment" },
    { dungeon = "Crypt of Hearts II",       quest = "Edge of Darkness" },
    { dungeon = "Direfrost Keep",           quest = "Nobles' Rest" },
    { dungeon = "Tempest Island",           quest = "Eye of the Storm" },
    { dungeon = "Volenfell",                quest = "Blood and Sand" },
    { dungeon = "Blackheart Haven",         quest = "Jumping Ship" },
    { dungeon = "Blessed Crucible",         quest = "Fires of Battle" },
    { dungeon = "Selene's Web",             quest = "Knowledge Gained" },
    { dungeon = "Vaults of Madness",        quest = "Mind of Madness" },
}

-- DLC 4-player Group Dungeon quests
local DLC_DUNGEON_QUESTS = {
    { dungeon = "Imperial City Prison",     quest = "Summary Execution" },
    { dungeon = "White-Gold Tower",         quest = "Planemeld Obverse" },
    { dungeon = "Ruins of Mazzatun",        quest = "Sap and Stone" },
    { dungeon = "Cradle of Shadows",        quest = "Silk and Shadow" },
    { dungeon = "Bloodroot Forge",          quest = "Blood for Blood" },
    { dungeon = "Falkreath Hold",           quest = "Falkreath's Demise" },
    { dungeon = "Fang Lair",                quest = "Casting the Bones" },
    { dungeon = "Scalecaller Peak",         quest = "Plans of Pestilence" },
    { dungeon = "Moon Hunter Keep",         quest = "Moonlight Ascent" },
    { dungeon = "March of Sacrifices",      quest = "The Great Hunt" },
    { dungeon = "Depths of Malatar",        quest = "The Guiding Light" },
    { dungeon = "Frostvault",               quest = "Lock and Keystone" },
    { dungeon = "Moongrave Fane",           quest = "The Sanguine Successor" },
    { dungeon = "Lair of Maarselok",        quest = "The Azure Blight" },
    { dungeon = "Icereach",                 quest = "The Frozen Isle" },
    { dungeon = "Unhallowed Grave",         quest = "Unhallowed Grave" },
    { dungeon = "Stone Garden",             quest = "Method and Madness" },
    { dungeon = "Castle Thorn",             quest = "Blood of the Past" },
    { dungeon = "Black Drake Villa",        quest = "Burning Secrets" },
    { dungeon = "The Cauldron",             quest = "Into the Deep" },
    { dungeon = "Red Petal Bastion",        quest = "A Rose of Many Things" },
    { dungeon = "The Dread Cellar",         quest = "Quaking Dread" },
    { dungeon = "Coral Aerie",              quest = "An Order Gone Awry" },
    { dungeon = "Shipwright's Regret",      quest = "Wright of Passage" },
    { dungeon = "Earthen Root Enclave",     quest = "The Stonelore Defense" },
    { dungeon = "Graven Deep",              quest = "Haunted Depths" },
    { dungeon = "Bal Sunnar",               quest = "Unstuck From Time" },
    { dungeon = "Scrivener's Hall",         quest = "A War of Scribes" },
    { dungeon = "Oathsworn Pit",            quest = "Victory Through Strife" },
    { dungeon = "Bedlam Veil",              quest = "The Forgotten Vault" },
    { dungeon = "Exiled Redoubt",           quest = "Undying Requiem" },
    { dungeon = "Lep Seclusa",              quest = "Upstart Emperor" },
}

local function BuildCompletedQuestSet()
    local completed = {}
    local questId = GetNextCompletedQuestId(nil)

    while questId do
        local name = GetCompletedQuestInfo(questId)
        if name and name ~= "" then
            completed[string.lower(name)] = true
        end
        questId = GetNextCompletedQuestId(questId)
    end

    return completed
end

local function BuildActiveJournalSet()
    local active = {}
    for i = 1, GetNumJournalQuests() do
        local name = GetJournalQuestName(i)
        if name and name ~= "" then
            active[string.lower(name)] = true
        end
    end
    return active
end

local function GetMissingEntries(questList, completed, active)
    local missing = {}
    for _, entry in ipairs(questList) do
        local key = string.lower(entry.quest)
        if not completed[key] then
            local statusTag = active[key] and " |cFFD700(In Journal)|r" or ""
            table.insert(missing, string.format("  • |cFFFFFF%s|r — %s%s", entry.dungeon, entry.quest, statusTag))
        end
    end
    return missing
end

local function PrintCategorySection(categoryTitle, missingList, totalCount)
    d(string.format("|cFFA500%s|r (%d / %d incomplete):", categoryTitle, #missingList, totalCount))
    if #missingList == 0 then
        d("  |c00FF00All quests in this category are complete!|r")
    else
        for _, line in ipairs(missingList) do
            d(line)
        end
    end
end

local function HandleDungeonQuestCommand(arg)
    local filter = string.lower(zo_strtrim(arg or ""))

    if filter ~= "" and filter ~= "base" and filter ~= "dlc" then
        d(string.format("|c00FFFF[%s]|r Usage: |cFFFFFF/dquests|r (all), |cFFFFFF/dquests base|r, or |cFFFFFF/dquests dlc|r", ADDON_NAME))
        return
    end

    local charName = GetUnitName("player")
    local completed = BuildCompletedQuestSet()
    local active = BuildActiveJournalSet()

    local showBase = (filter == "" or filter == "base")
    local showDlc  = (filter == "" or filter == "dlc")

    local missingBase = showBase and GetMissingEntries(BASE_DUNGEON_QUESTS, completed, active) or nil
    local missingDlc  = showDlc  and GetMissingEntries(DLC_DUNGEON_QUESTS, completed, active)  or nil

    local totalIncomplete = (missingBase and #missingBase or 0) + (missingDlc and #missingDlc or 0)

    d(string.format("|c00FFFF[%s]|r Incomplete dungeon quests for |c00FF00%s|r (%d total):", ADDON_NAME, charName, totalIncomplete))

    if showBase then
        PrintCategorySection("Base Game Dungeons", missingBase, #BASE_DUNGEON_QUESTS)
    end

    if showDlc then
        PrintCategorySection("DLC Dungeons", missingDlc, #DLC_DUNGEON_QUESTS)
    end
end

SLASH_COMMANDS["/dquests"] = HandleDungeonQuestCommand

local function OnAddonLoaded(eventCode, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)