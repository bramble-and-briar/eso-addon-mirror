local ADDON_NAME = "KoSGamingHub"
local ADDON_VERSION = "1.2.13"

local KOS_LOGO_DDS_PATH = "KoSGamingHub/Textures/kos_logo.dds"

ZO_CreateStringId("SI_BINDING_NAME_KOS_TOGGLE_HUB", "Toggle KoS Gaming Hub")

KoSGamingHub = {
    name = ADDON_NAME,
    version = ADDON_VERSION,
    ui = {},
    tabs = {},
    tabBGs = {},
    tabIndicators = {},
    mapBarButtons = {},
    panels = {},
    roleButtons = {},
    zoneModeButtons = {},
    zoneRows = {},
    groupMemberRows = {},
    pledgeRows = {},
    vendorRows = {},
    publicDungeonRows = {},
    activeTab = "guildhalls",
    zonePage = 1,
    groupPage = 1,
    publicDungeonPage = 1,
    pledgesSubView = "pledges",
    pvpStripExpanded = false,
    zoneFilterMode = "all",
    activeQueueLabel = nil,
    activeQueueKind = nil,
    openedWithMap = false,
    isDockedUnderBMU = false,
    pendingConfirmKey = nil,
    pendingConfirmSeq = 0,
    cache = {
        targets = nil,
        targetsTime = 0,
        lastFilter = nil,
        lastMode = nil,
        lastSearchRaw = "",
        lastScanLabel = nil,
        questSummaryText = "",
        fastTravelNodes = nil,
        fastTravelNodesCount = 0,
    },
}
local KoS = KoSGamingHub

local DEFAULTS = {
    point = CENTER,
    relPoint = CENTER,
    offsetX = 0,
    offsetY = 0,
    mapWinHasCustomPos = false,
    mapWinOffsetX = 0,
    mapWinOffsetY = 0,
    mapBarHasCustomPos = false,
    mapBarOffsetX = 0,
    mapBarOffsetY = 0,
    mapBarWidth = 400,
    chatBtnUnlocked = false,
    chatBtnOffsetX = 0,
    chatBtnOffsetY = 0,
    activeTab = "guildhalls",
    autoOpenWithMap = true,
    mapMode = "compact_bar", -- "compact_bar" | "right_dock" | "full_panel" | "off"
    favoriteZones = {},
    favoritePlayers = {},
    queueDifficulty = "normal",
    bgQueueName = nil,
    publicDungeonDone = {},
    publicDungeonFilter = "all",
    publicDungeonSummaryByChar = {},
    pledgesSubViewByChar = {},
    completedPledgesByChar = {},
    lastPortTarget = nil,
    uiScale = 1.0,
}

-- Refined native ESO palette (reduces neon red/yellow/mint/cyan glare)
local KOS_COLORS = {
    winBG      = { 0.067, 0.067, 0.075, 0.96 }, -- #111113
    cardBG     = { 0.088, 0.086, 0.098, 0.84 },
    border     = { 0.435, 0.388, 0.278, 0.72 }, -- #6F6347 muted bronze
    borderSoft = { 0.435, 0.388, 0.278, 0.50 },
    gold       = { 0.914, 0.722, 0.141, 1.00 }, -- #E9B824 KoS gold
    text       = { 0.918, 0.894, 0.847, 1.00 }, -- #EAE4D8 warm parchment
    muted      = { 0.639, 0.608, 0.545, 1.00 }, -- #A39B8B
    crimson    = { 0.659, 0.012, 0.012, 0.95 }, -- #A80303 KoS red
    rowSelect  = { 0.231, 0.196, 0.129, 1.00 }, -- #3B3221
    rowHover   = { 0.290, 0.245, 0.160, 1.00 },
    dropdownBG = { 0.067, 0.067, 0.075, 1.00 }, -- 100% opaque
}

local PUBLIC_DUNGEONS = {
    -- Base Game (16)
    { id = "bad_mans_hallows", name = "Bad Man's Hallows", zone = "Glenumbra" },
    { id = "bonesnap_ruins", name = "Bonesnap Ruins", zone = "Stormhaven" },
    { id = "obsidian_scar", name = "Obsidian Scar", zone = "Rivenspire" },
    { id = "lost_city_na_totambu", name = "Lost City of the Na-Totambu", zone = "Alik'r Desert" },
    { id = "razaks_wheel", name = "Razak's Wheel", zone = "Bangkorai" },
    { id = "crows_wood", name = "Crow's Wood", zone = "Stonefalls" },
    { id = "forgotten_crypts", name = "Forgotten Crypts", zone = "Deshaan" },
    { id = "sanguines_demesne", name = "Sanguine's Demesne", zone = "Shadowfen" },
    { id = "hall_of_the_dead", name = "Hall of the Dead", zone = "Eastmarch" },
    { id = "the_lions_den", name = "The Lion's Den", zone = "The Rift" },
    { id = "toothmaul_gully", name = "Toothmaul Gully", zone = "Auridon" },
    { id = "root_sunder_ruins", name = "Root Sunder Ruins", zone = "Grahtwood" },
    { id = "rulanyils_fall", name = "Rulanyil's Fall", zone = "Greenshade" },
    { id = "crimson_cove", name = "Crimson Cove", zone = "Malabal Tor" },
    { id = "the_vile_manse", name = "The Vile Manse", zone = "Reaper's March" },
    { id = "village_of_the_lost", name = "Village of the Lost", zone = "Coldharbour" },
    -- Chapters & DLCs (20)
    { id = "old_orsinium", name = "Old Orsinium", zone = "Wrothgar" },
    { id = "rkindaleft", name = "Rkindaleft", zone = "Wrothgar" },
    { id = "forgotten_wastes", name = "Forgotten Wastes", zone = "Vvardenfell" },
    { id = "nchuleftingth", name = "Nchuleftingth", zone = "Vvardenfell" },
    { id = "karnwasten", name = "Karnwasten", zone = "Summerset" },
    { id = "sunhold", name = "Sunhold", zone = "Summerset" },
    { id = "orcrest", name = "Orcrest", zone = "Northern Elsweyr" },
    { id = "rimmen_necropolis", name = "Rimmen Necropolis", zone = "Northern Elsweyr" },
    { id = "labyrinthian", name = "Labyrinthian", zone = "Western Skyrim" },
    { id = "nchuthnkarst", name = "Nchuthnkarst", zone = "Blackreach: Greymoor Caverns", fallbackZone = "Western Skyrim" },
    { id = "the_silent_halls", name = "The Silent Halls", zone = "Blackwood" },
    { id = "zenithars_abbey", name = "Zenithar's Abbey", zone = "Blackwood" },
    { id = "ghost_haven_bay", name = "Ghost Haven Bay", zone = "High Isle" },
    { id = "spire_of_crimson_coin", name = "Spire of the Crimson Coin", zone = "High Isle" },
    { id = "gorne", name = "Gorne", zone = "Telvanni Peninsula" },
    { id = "the_underweave", name = "The Underweave", zone = "Apocrypha" },
    { id = "leftwheal_trading_post", name = "Leftwheal Trading Post", zone = "West Weald" },
    { id = "silorn", name = "Silorn", zone = "West Weald" },
    { id = "deetra_grotto", name = "Deetra Grotto", zone = "Solstice" },
    { id = "calindvale_gardens", name = "Calindvale Gardens", zone = "Solstice" },
}

local GUILD_HOUSES = {
    {
        name = "Poet's House",
        owner = "@sinisterpoet",
        houseId = 114,
        desc = "Dueling, Basic Crafting Stations, Hangout & Event Spot",
        category = "Guild Hall",
        badge = "|cE9B824[Guild Hall]|r",
    },
    {
        name = "Ssyzyil's Crafting Hall",
        owner = "@Ssyzyil",
        houseId = 121,
        desc = "All Master Crafting Tables",
        category = "Crafting",
        badge = "|c5BB988[Crafting]|r",
    },
    {
        name = "Lady Souris' Crafting Hall",
        owner = "@LadySouris",
        houseId = 112,
        desc = "All Master Crafting Tables",
        category = "Crafting",
        badge = "|c5BB988[Crafting]|r",
    },
    {
        name = "Parse at Ssyzyil's House",
        owner = "@Ssyzyil",
        houseId = 29,
        desc = "Aetherian Well, Trial Dummy, Armory & Banker (Clean Parse)",
        category = "Parse",
        badge = "|cA80303[Parse]|r",
    },
    {
        name = "SneakySnacks' Mundus House",
        owner = "@SneakySnacks",
        houseId = 57,
        desc = "All Mundus Stones",
        category = "Mundus",
        badge = "|cA6C8FF[Mundus]|r",
    },
}

local function GetAllianceClosestWayshrine(kind)
    local alliance = GetUnitAlliance("player")
    if kind == "event" then
        if alliance == ALLIANCE_ALDMERI_DOMINION then
            return "Vulkhel Guard Wayshrine", "Auridon"
        elseif alliance == ALLIANCE_EBONHEART_PACT then
            return "Davon's Watch Wayshrine", "Stonefalls"
        else
            return "Daggerfall Wayshrine", "Glenumbra"
        end
    elseif kind == "writs" then
        if alliance == ALLIANCE_ALDMERI_DOMINION then
            return "Elden Root Wayshrine", "Grahtwood"
        elseif alliance == ALLIANCE_EBONHEART_PACT then
            return "Mournhold Wayshrine", "Deshaan"
        else
            return "Wayrest Wayshrine", "Stormhaven"
        end
    end
    return nil, nil
end

local SPECIALTY_VENDORS = {
    {
        name = "Zanil Theran (Luxury Furnisher)",
        zoneName = "Coldharbour",
        fallbackZoneNames = { "Coldharbour", "Hollow City", "Craglorn" },
        wayshrineNames = { "The Hollow City Wayshrine", "Hollow City Wayshrine", "Belkarth Wayshrine" },
        shortPortLabel = "Port (Hollow City / Belkarth)",
        subLocation = "The Hollow City (Cicero's) / Belkarth Festival Grounds",
        schedule = "Fri 8:00 PM ET – Mon 8:00 AM ET (Weekend Only)",
        shortSchedule = "Fri–Mon Weekend",
        badge = "|cE9B824[Luxury]|r",
        category = "Weekend",
    },
    {
        name = "Adhazabi Aba-daro (The Golden)",
        shortName = "Adhazabi Aba-daro",
        zoneName = "Cyrodiil",
        subLocation = "Alliance Base Gates (Western Elsweyr / Northern High Rock / Southern Morrowind)",
        schedule = "Fri 8:00 PM ET – Mon 8:00 AM ET (Weekend Only)",
        shortSchedule = "Fri–Mon Weekend",
        badge = "|cE9B824[The Golden]|r",
        category = "Weekend",
    },
    {
        name = "Filer Ool (Infinite Archive Vendor)",
        zoneName = "Infinite Archive",
        allowUnknownNode = true,
        wayshrineNames = { "Infinite Archive" },
        shortPortLabel = "Port (IA)",
        subLocation = "Infinite Archive — Indexer's Pavilion (Archival Fortunes)",
        schedule = "Weekly Rotation (Tuesdays)",
        shortSchedule = "Weekly Reset",
        badge = "|cA6C8FF[IA Vendor]|r",
        category = "Archive",
    },
    {
        name = "Filer Tezurs & Esraj (IA Class/Set Vendors)",
        zoneName = "Infinite Archive",
        allowUnknownNode = true,
        wayshrineNames = { "Infinite Archive" },
        shortPortLabel = "Port (IA)",
        subLocation = "Infinite Archive — Indexer's Pavilion (Class Sets, Curios & Upgrades)",
        schedule = "Always Available",
        shortSchedule = "Always Open",
        badge = "|cA6C8FF[IA Vendor]|r",
        category = "Archive",
    },
    {
        name = "The Impresario (Event Merchant)",
        zoneName = "Event Hub",
        allianceKind = "event",
        wayshrineNames = { "Daggerfall Wayshrine", "Davon's Watch Wayshrine", "Vulkhel Guard Wayshrine" },
        shortPortLabel = "Port (Event Hub)",
        subLocation = "Daggerfall / Davon's Watch / Vulkhel Guard Event Tent",
        schedule = "During Active In-Game Events Only",
        shortSchedule = "Events Only",
        badge = "|cDD98B8[Event]|r",
        category = "Event",
    },
    {
        name = "Nenulaure (Indrik Vendor)",
        zoneName = "Craglorn",
        wayshrineNames = { "Belkarth Wayshrine" },
        shortPortLabel = "Port (Belkarth)",
        subLocation = "Belkarth Festival Grounds (Event Tickets)",
        schedule = "During Active In-Game Events Only",
        shortSchedule = "Events Only",
        badge = "|cDD98B8[Indrik]|r",
        category = "Event",
    },
    {
        name = "Philius Dormier (Assistant)",
        zoneName = "Event Hub",
        allianceKind = "event",
        wayshrineNames = { "Daggerfall Wayshrine", "Davon's Watch Wayshrine", "Vulkhel Guard Wayshrine" },
        shortPortLabel = "Port (Event Hub)",
        subLocation = "Daggerfall / Davon's Watch / Vulkhel Guard Event Tent",
        schedule = "During Active In-Game Events Only",
        shortSchedule = "Events Only",
        badge = "|cDD98B8[Event]|r",
        category = "Event",
    },
    {
        name = "Faustina Curio (Achievement Mediator)",
        zoneName = "Alliance Capital",
        allianceKind = "writs",
        wayshrineNames = { "Mournhold Wayshrine", "Wayrest Wayshrine", "Elden Root Wayshrine" },
        shortPortLabel = "Port (Writ Hub)",
        subLocation = "Mournhold / Wayrest / Elden Root Writ Turn-In",
        schedule = "Always Available",
        shortSchedule = "Always Open",
        badge = "|c5BB988[Writs]|r",
        category = "Writs",
    },
    {
        name = "Rolis Hlaalu (Mastercraft Mediator)",
        zoneName = "Alliance Capital",
        allianceKind = "writs",
        wayshrineNames = { "Mournhold Wayshrine", "Wayrest Wayshrine", "Elden Root Wayshrine" },
        shortPortLabel = "Port (Writ Hub)",
        subLocation = "Mournhold / Wayrest / Elden Root Writ Turn-In",
        schedule = "Always Available",
        shortSchedule = "Always Open",
        badge = "|c5BB988[Writs]|r",
        category = "Writs",
    },
    {
        name = "Tel Var General & Lockbox Merchants",
        zoneName = "Imperial City",
        subLocation = "Alliance Sewer Base (Tel Var Stones)",
        schedule = "Always Available",
        shortSchedule = "Always Open",
        badge = "|cA9AAFF[Tel Var]|r",
        category = "PvP",
    },
    {
        name = "Chronicler Firandil (Scribing Vendor)",
        zoneName = "West Weald",
        wayshrineNames = { "Skingrad City Wayshrine", "West Weald Vineyard Wayshrine" },
        shortPortLabel = "Port (Skingrad)",
        subLocation = "The Scholarium / Skingrad (Grimoires & Scripts)",
        schedule = "Weekly Rotation (Tuesdays)",
        shortSchedule = "Weekly Reset",
        badge = "|c8FC7D9[Scribing]|r",
        category = "Scribing",
    },
    {
        name = "Aderene (Fargrave Dregs Dealer)",
        zoneName = "Fargrave",
        fallbackZoneNames = { "Fargrave", "The Shambles", "The Deadlands", "Deadlands" },
        wayshrineNames = { "Fargrave Wayshrine", "Fargrave City Wayshrine", "Fargrave Outskirts Wayshrine", "The Shambles Wayshrine", "Wretched Spire Wayshrine", "Deadlands Wayshrine" },
        shortPortLabel = "Port (Fargrave)",
        subLocation = "Fargrave City — Plaza of Portals (Dregs & Curios)",
        schedule = "Always Available",
        shortSchedule = "Always Open",
        badge = "|cD8A8D8[Fargrave]|r",
        category = "Specialty",
    },
}

local PLEDGE_QUEST_GIVERS = {
    {
        key = "maj",
        giver = "Maj al-Ragath",
        location = "Undaunted Enclave (Mournhold / Wayrest / Elden Root)",
        focus = "Base Game Starter Dungeon Pledges",
        keywords = { "banished cells", "darkshade", "elden hollow", "fungal grotto", "spindleclutch", "wayrest sewers" },
    },
    {
        key = "glirion",
        giver = "Glirion the Redbeard",
        location = "Undaunted Enclave (Mournhold / Wayrest / Elden Root)",
        focus = "Base Game Dungeon Pledges",
        keywords = { "arx corinium", "blackheart haven", "blessed crucible", "city of ash", "crypt of hearts", "direfrost", "selene", "tempest island", "vaults of madness", "volenfell" },
    },
    {
        key = "urgarlag",
        giver = "Urgarlag Chief-bane",
        location = "Undaunted Enclave (Mournhold / Wayrest / Elden Root)",
        focus = "DLC & Veteran Pledge Rotation",
        keywords = {},
    },
}

local function GetPledgeGiverInfoByKey(key)
    for _, info in ipairs(PLEDGE_QUEST_GIVERS) do
        if info.key == key then
            return info
        end
    end
    return nil
end

local function ClassifyPledgeGiver(questName, extraText)
    local lower = (tostring(questName or "") .. " " .. tostring(extraText or "")):lower()
    if lower == "" then return nil end
    if lower:find("maj al-ragath", 1, true) or lower:find("maj al ragath", 1, true) then
        return "maj"
    end
    if lower:find("glirion", 1, true) then
        return "glirion"
    end
    if lower:find("urgarlag", 1, true) then
        return "urgarlag"
    end
    for _, info in ipairs(PLEDGE_QUEST_GIVERS) do
        if info.key ~= "urgarlag" and info.keywords then
            for _, keyword in ipairs(info.keywords) do
                if lower:find(keyword, 1, true) then
                    return info.key
                end
            end
        end
    end
    if lower:find("pledge", 1, true) then
        return "urgarlag"
    end
    return nil
end

local function BuildDailyGiverTracker(snap)
    local states = {}
    for _, info in ipairs(PLEDGE_QUEST_GIVERS) do
        states[info.key] = {
            info = info,
            active = {},
            activeReady = {},
            completed = {},
            status = "grab",
        }
    end

    for _, pledge in ipairs((snap and snap.pledges) or {}) do
        local key = pledge.giverKey or ClassifyPledgeGiver(pledge.name, nil)
        local state = key and states[key]
        if state then
            table.insert(state.active, pledge.name)
            if pledge.isTurnInReady then
                table.insert(state.activeReady, pledge.name)
            end
        end
    end

    for _, rawName in ipairs((snap and snap.completedToday) or {}) do
        local key = ClassifyPledgeGiver(rawName, nil)
        local state = key and states[key]
        if state then
            table.insert(state.completed, rawName)
        end
    end

    local allClaimed = true
    for _, info in ipairs(PLEDGE_QUEST_GIVERS) do
        local state = states[info.key]
        if #state.activeReady > 0 then
            state.status = "turnin"
        elseif #state.active > 0 then
            state.status = "active"
        elseif #state.completed > 0 then
            state.status = "claimed"
        else
            state.status = "grab"
        end
        if state.status ~= "claimed" then
            allClaimed = false
        end
    end

    return states, allClaimed
end

local INSTANCE_KEYWORDS = {
    "dungeon", "delve", "trial", "arena", "archive", "sanctum", "citadel",
    "spire", "vault", "crypt", "cavern", "caverns", "hold", "keep", "bastion",
    "ruins", "catacombs", "foundry", "forge", "shipyard", "asylum",
    "halls of fabrication", "cloudrest", "sunspire", "kyne's aegis", "rockgrove",
    "dreadsail reef", "sanity's edge", "lucent citadel", "maarselok", "icereach",
    "unhallowed grave", "stone garden", "black drake villa", "the cauldron",
    "red petal bastion", "coral aerie", "shipwright's regret", "bal sunnar",
    "scrivener's hall", "oathsworn pit", "bedlam veil", "exiled redoubt",
    "lep seclusa", "maelstrom", "vateshran", "blackrose", "dragonstar",
}

local TAMRIEL_ZONES = {
    "auridon", "grahtwood", "greenshade", "malabal tor", "reaper's march",
    "stonefalls", "deshaan", "shadowfen", "eastmarch", "the rift",
    "glenumbra", "stormhaven", "rivenspire", "alik'r desert", "bangkorai",
    "cyrodiil", "craglorn", "coldharbour", "wrothgar", "hew's bane",
    "gold coast", "vvardenfell", "clockwork city", "summerset", "murkmire",
    "northern elsweyr", "southern elsweyr", "western skyrim", "blackreach",
    "markarth", "blackwood", "deadlands", "high isle", "galen",
    "telvanni peninsula", "apocrypha", "west weald", "solstice",
}

local function ChatMsg(text)
    d("|cA80303[KoS Hub]|r " .. tostring(text))
end

function KoS:ConfigureLogoSlot(texControl, badgeLabel)
    if not texControl then
        if badgeLabel then
            badgeLabel:SetHidden(false)
            badgeLabel:SetText("KoS")
        end
        return
    end

    texControl:SetTexture(KOS_LOGO_DDS_PATH)
    local w = texControl:GetTextureFileDimensions()
    local hasAsset = (type(w) == "number" and w > 0)

    if hasAsset then
        texControl:SetHidden(false)
        if badgeLabel then
            badgeLabel:SetHidden(true)
        end
    else
        texControl:SetHidden(true)
        if badgeLabel then
            badgeLabel:SetHidden(false)
            badgeLabel:SetText("KoS")
        end
    end
end

function KoS:GetCurrentZoneInfo()
    local zoneName = GetUnitZone("player")
    if zoneName == "" then zoneName = "Unknown Zone" end
    local subZone = GetPlayerActiveSubzoneName()
    if subZone ~= "" and subZone:lower() ~= zoneName:lower() then
        return string.format("%s — %s", zoneName, subZone), zoneName
    end
    return zoneName, zoneName
end

local function IsInstanceLikeZone(zoneName)
    if not zoneName or zoneName == "" then return false end
    local lower = zoneName:lower()
    for _, kw in ipairs(INSTANCE_KEYWORDS) do
        if lower:find(kw, 1, true) then
            return true
        end
    end
    return false
end

local function ExtractZoneTokens(text)
    local found = {}
    if not text or text == "" then return found end
    local lower = text:lower()
    for _, z in ipairs(TAMRIEL_ZONES) do
        if lower:find(z, 1, true) then
            table.insert(found, z)
        end
    end
    return found
end

function KoS:CollectQuestAndLeadHints()
    local hints = {}
    local questNames = {}

    local numQuests = GetNumJournalQuests()
    for q = 1, numQuests do
        local questName, _, activeStepText, _, _, completed = GetJournalQuestInfo(q)
        local zoneName = GetJournalQuestLocationInfo(q)
        local stepDetails = {}
        local stepCount = GetJournalQuestNumSteps(q)
        for s = 1, stepCount do
            local condCount = GetJournalQuestNumConditions(q, s)
            for c = 1, condCount do
                local condText = GetJournalQuestConditionInfo(q, s, c)
                if condText and condText ~= "" then
                    table.insert(stepDetails, condText)
                end
            end
        end

        local combined = table.concat({
            tostring(questName or ""),
            tostring(activeStepText or ""),
            tostring(zoneName or ""),
            table.concat(stepDetails, " "),
        }, " "):lower()

        local zoneTokens = ExtractZoneTokens(combined)
        if zoneName and zoneName ~= "" then
            table.insert(zoneTokens, zoneName:lower())
        end

        if questName and questName ~= "" then
            table.insert(questNames, questName)
        end

        table.insert(hints, {
            kind = "Quest",
            label = questName or ("Quest #" .. tostring(q)),
            zoneName = zoneName or "",
            zoneTokens = zoneTokens,
            haystack = combined,
            completed = completed,
        })
    end

    local antiquityId = GetNextAntiquityId()
    while antiquityId do
        if DoesAntiquityHaveLead(antiquityId) then
            local leadName = GetAntiquityName(antiquityId)
            local zoneId = GetAntiquityZoneId(antiquityId)
            local zoneName = GetZoneNameById(zoneId)
            if leadName ~= "" then
                local combined = (leadName .. " " .. zoneName):lower()
                local zoneTokens = ExtractZoneTokens(combined)
                if zoneName ~= "" then
                    table.insert(zoneTokens, zoneName:lower())
                end
                table.insert(hints, {
                    kind = "Lead",
                    label = leadName,
                    zoneName = zoneName,
                    zoneTokens = zoneTokens,
                    haystack = combined,
                })
            end
        end
        antiquityId = GetNextAntiquityId(antiquityId)
    end

    local summary
    if #questNames > 0 then
        local previewCount = math.min(3, #questNames)
        local sample = {}
        for i = 1, previewCount do
            table.insert(sample, questNames[i])
        end
        local extra = (#questNames > previewCount) and (" +" .. tostring(#questNames - previewCount) .. " more") or ""
        summary = string.format("Quests (%d): %s%s", #questNames, table.concat(sample, ", "), extra)
    else
        summary = "Quests (0): No journal quests detected"
    end

    return hints, summary
end

local function MatchHintForTarget(target, hints, mode)
    if not target or not hints or #hints == 0 then return nil end
    local tZone = (target.zoneName or ""):lower()
    local tName = (target.displayName or ""):lower()

    for _, h in ipairs(hints) do
        if (mode == "all" or (mode == "quests" and h.kind == "Quest") or (mode == "leads" and h.kind == "Lead")) then
            if h.zoneTokens then
                for _, zToken in ipairs(h.zoneTokens) do
                    if zToken ~= "" and tZone ~= "" and (tZone:find(zToken, 1, true) or zToken:find(tZone, 1, true)) then
                        return h
                    end
                end
            end
            if tZone ~= "" and h.haystack:find(tZone, 1, true) then
                return h
            end
            if tName ~= "" and h.haystack:find(tName, 1, true) then
                return h
            end
        end
    end

    return nil
end

local function CreateSectionCard(parent, name, width, height, anchorPoint, anchorTarget, anchorRelPoint, x, y, bgAlpha)
    local wm = WINDOW_MANAGER
    local card = wm:CreateControl(name, parent, CT_BACKDROP)
    card:SetDimensions(width, height)
    card:SetAnchor(anchorPoint, anchorTarget, anchorRelPoint, x or 0, y or 0)
    card:SetCenterColor(KOS_COLORS.cardBG[1], KOS_COLORS.cardBG[2], KOS_COLORS.cardBG[3], bgAlpha or KOS_COLORS.cardBG[4])
    card:SetEdgeColor(KOS_COLORS.borderSoft[1], KOS_COLORS.borderSoft[2], KOS_COLORS.borderSoft[3], KOS_COLORS.borderSoft[4])
    card:SetEdgeTexture("", 1, 1, 1)
    return card
end

local function StyleActionButton(btn, isPrimary, isQuiet)
    if not btn then return end
    local bg = btn.kosTierBG
    if isPrimary then
        btn:SetNormalFontColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
        if bg then bg:SetAlpha(1.0) end
    elseif isQuiet then
        btn:SetNormalFontColor(KOS_COLORS.muted[1], KOS_COLORS.muted[2], KOS_COLORS.muted[3], 1)
        if bg then bg:SetAlpha(0.0) end
    else
        btn:SetNormalFontColor(KOS_COLORS.text[1], KOS_COLORS.text[2], KOS_COLORS.text[3], 1)
        if bg then bg:SetAlpha(0.55) end
    end
    if btn.SetMouseOverFontColor then
        btn:SetMouseOverFontColor(1.0, 0.90, 0.62, 1)
    end
end

local function SetActionEnabled(btn, isEnabled)
    if not btn then return end
    btn:SetEnabled(isEnabled and true or false)
    btn:SetAlpha(isEnabled and 1.0 or 0.48)
end

local function AttachTooltip(control, tooltipText)
    if not control or not tooltipText or tooltipText == "" then return end
    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseEnter", function(ctrl)
        InitializeTooltip(InformationTooltip, ctrl, TOP, 0, -4)
        SetTooltipText(InformationTooltip, tooltipText)
    end)
    control:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)
end

function KoS:IsFavoriteZone(zoneName)
    if not zoneName or not self.sv or not self.sv.favoriteZones then return false end
    return self.sv.favoriteZones[zoneName] == true or self.sv.favoriteZones[zoneName:lower()] == true
end

local function NormalizePlayerKey(displayName)
    if not displayName or displayName == "" then return "" end
    return displayName:lower():gsub("^@", "")
end

function KoS:IsFavoritePlayer(displayName)
    if not displayName or not self.sv or not self.sv.favoritePlayers then return false end
    local lowerKey = displayName:lower()
    local plainKey = NormalizePlayerKey(displayName)
    local atKey = "@" .. plainKey
    if self.sv.favoritePlayers[atKey] == true
        or self.sv.favoritePlayers[lowerKey] == true
        or self.sv.favoritePlayers[plainKey] == true
        or self.sv.favoritePlayers[displayName] == true then
        return true
    end
    for k, pinned in pairs(self.sv.favoritePlayers) do
        if pinned == true and type(k) == "string" and NormalizePlayerKey(k) == plainKey then
            return true
        end
    end
    return false
end

local function CompareTeleportTargets(a, b)
    if a.isFavorite ~= b.isFavorite then
        return a.isFavorite
    end
    if a.priority ~= b.priority then
        return a.priority > b.priority
    end
    if a.zoneName == b.zoneName then
        return a.displayName < b.displayName
    end
    return a.zoneName < b.zoneName
end

function KoS:ToggleFavoriteTarget(target)
    if not target or not self.sv or not target.displayName or target.displayName == "" then return end
    self.sv.favoritePlayers = self.sv.favoritePlayers or {}
    self.sv.favoriteZones = self.sv.favoriteZones or {}

    local lowerKey = target.displayName:lower()
    local plainKey = NormalizePlayerKey(target.displayName)
    local atKey = "@" .. plainKey
    local nowPinned
    if self:IsFavoritePlayer(target.displayName) then
        for k in pairs(self.sv.favoritePlayers) do
            if type(k) == "string" and NormalizePlayerKey(k) == plainKey then
                self.sv.favoritePlayers[k] = nil
            end
        end
        if target.zoneName and target.zoneName ~= "" then
            self.sv.favoriteZones[target.zoneName] = nil
            self.sv.favoriteZones[target.zoneName:lower()] = nil
        end
        nowPinned = false
        ChatMsg(string.format("Unpinned player |cE9B824%s|r from favorites.", target.displayName))
    else
        self.sv.favoritePlayers[atKey] = true
        if lowerKey ~= atKey then self.sv.favoritePlayers[lowerKey] = nil end
        if plainKey ~= atKey then self.sv.favoritePlayers[plainKey] = nil end
        if target.displayName ~= atKey then self.sv.favoritePlayers[target.displayName] = nil end
        nowPinned = true
        ChatMsg(string.format("Pinned player |c00FFAA%s|r to favorites.", target.displayName))
    end

    target.isFavorite = nowPinned
    if self.cache.targets then
        if self.zoneFilterMode == "favs" and not nowPinned then
            local filtered = {}
            for _, entry in ipairs(self.cache.targets) do
                if not (entry.displayName and NormalizePlayerKey(entry.displayName) == plainKey) then
                    table.insert(filtered, entry)
                end
            end
            self.cache.targets = filtered
        else
            for _, entry in ipairs(self.cache.targets) do
                if entry.displayName and NormalizePlayerKey(entry.displayName) == plainKey then
                    entry.isFavorite = nowPinned
                end
            end
        end
        table.sort(self.cache.targets, CompareTeleportTargets)
        self:RenderZonePortRows(self.cache.targets)
        local panel = self.panels.zoneports
        if panel and panel.countLabel then
            panel.countLabel:SetText(string.format(
                "%d matches  •  %d guild(s)  •  Updated %s",
                #self.cache.targets, GetNumGuilds(), KoS.cache.lastScanLabel or "Now"
            ))
        end
    end
end

local function GetOnlineTeleportTargets(filterText, forceRefresh, filterMode)
    local now = GetGameTimeMilliseconds()
    local cleanFilter = (filterText or ""):lower()
    local mode = filterMode or "all"

    if not forceRefresh
        and KoS.cache.targets
        and KoS.cache.lastFilter == cleanFilter
        and KoS.cache.lastMode == mode
        and (now - (KoS.cache.targetsTime or 0)) < 2500 then
        return KoS.cache.targets
    end

    local targets = {}
    local seen = {}
    local myName = GetDisplayName()
    local hints, questSummary = KoS:CollectQuestAndLeadHints()

    local function TryAddTarget(displayName, zoneName, sourceTag, priorityBoost)
        if not displayName or displayName == "" or displayName == myName then return end
        if seen[displayName] then return end
        if not zoneName or zoneName == "" or zoneName == "Offline" then return end

        local isFav = KoS:IsFavoritePlayer(displayName)
        local isInstance = IsInstanceLikeZone(zoneName)

        local candidate = {
            displayName = displayName,
            zoneName = zoneName,
            source = sourceTag,
            isFavorite = isFav,
            isInstance = isInstance,
            priority = priorityBoost or 0,
        }

        local matchedHint = MatchHintForTarget(candidate, hints, mode)
        candidate.matchedHint = matchedHint

        if mode == "favs" and not isFav then return end
        if mode == "quests" and (not matchedHint or matchedHint.kind ~= "Quest") then return end
        if mode == "leads" and (not matchedHint or matchedHint.kind ~= "Lead") then return end
        if mode == "instances" and not isInstance then return end

        if cleanFilter ~= "" then
            local matchName = displayName:lower():find(cleanFilter, 1, true)
            local matchZone = zoneName:lower():find(cleanFilter, 1, true)
            local matchSource = (sourceTag or ""):lower():find(cleanFilter, 1, true)
            local matchHintText = matchedHint and (matchedHint.label or ""):lower():find(cleanFilter, 1, true)
            if not matchName and not matchZone and not matchSource and not matchHintText then
                return
            end
        end

        seen[displayName] = true
        table.insert(targets, candidate)
    end

    if IsUnitGrouped("player") then
        local gSize = GetGroupSize()
        for i = 1, gSize do
            local unitTag = GetGroupUnitTagByIndex(i)
            if unitTag ~= "player" and not AreUnitsEqual("player", unitTag) then
                local isOnline = IsUnitOnline(unitTag)
                local dName = GetUnitDisplayName(unitTag)
                if dName == "" then dName = GetUnitName(unitTag) end
                local zName = GetUnitZone(unitTag)
                if isOnline and dName ~= "" and zName ~= "" then
                    TryAddTarget(dName, zName, "Group", 10)
                end
            end
        end
    end

    local numGuilds = GetNumGuilds()
    for g = 1, numGuilds do
        local guildId = GetGuildId(g)
        if guildId then
            local guildName = GetGuildName(guildId)
            local numMembers = GetNumGuildMembers(guildId)
            for m = 1, numMembers do
                local name, _, _, playerStatus = GetGuildMemberInfo(guildId, m)
                local isOffline = (playerStatus == PLAYER_STATUS_OFFLINE)
                if not isOffline then
                    local hasChar, _, zoneName = GetGuildMemberCharacterInfo(guildId, m)
                    if hasChar and zoneName and zoneName ~= "" and zoneName ~= "Offline" then
                        TryAddTarget(name, zoneName, guildName, 5)
                    end
                end
            end
        end
    end

    local numFriends = GetNumFriends()
    for f = 1, numFriends do
        local displayName, _, playerStatus = GetFriendInfo(f)
        if playerStatus ~= PLAYER_STATUS_OFFLINE then
            local hasChar, _, zoneName = GetFriendCharacterInfo(f)
            if hasChar and zoneName and zoneName ~= "" and zoneName ~= "Offline" then
                TryAddTarget(displayName, zoneName, "Friend", 2)
            end
        end
    end

    table.sort(targets, CompareTeleportTargets)

    local timestampStr = GetTimeString()
    KoS.cache.targets = targets
    KoS.cache.targetsTime = now
    KoS.cache.lastFilter = cleanFilter
    KoS.cache.lastMode = mode
    KoS.cache.lastScanLabel = timestampStr
    KoS.cache.questSummaryText = questSummary

    return targets
end

local function IsCurrentPlayerHouseOwner(ownerName)
    if not ownerName or ownerName == "" then return false end
    local myName = GetDisplayName()
    if not myName or myName == "" then return false end
    return ownerName:lower() == myName:lower()
end

local function PortToOwnHouse(houseInfo)
    if houseInfo and houseInfo.houseId then
        RequestJumpToHouse(houseInfo.houseId)
        return true
    end
    return false
end

function KoS:CloseWindowAfterTeleport()
    if self.ui.window and not self.ui.window:IsHidden() then
        self.openedWithMap = false
        self.ui.window:SetHidden(true)
    end
end

function KoS:PortToHouse(houseInfo)
    if not houseInfo then return end

    if IsCurrentPlayerHouseOwner(houseInfo.owner) then
        ChatMsg(string.format("Traveling to your own house: |cE9B824%s|r...", houseInfo.name))
        if not PortToOwnHouse(houseInfo) then
            JumpToSpecificHouse(houseInfo.owner, houseInfo.houseId)
        end
        self:CloseWindowAfterTeleport()
        return
    end

    ChatMsg(string.format("Jumping to |cE9B824%s|r (%s)...", houseInfo.name, houseInfo.owner))
    JumpToSpecificHouse(houseInfo.owner, houseInfo.houseId)
    self:CloseWindowAfterTeleport()
end

local INSTANCE_WAYSHRINE_HINTS = {
    ["bedlam veil"] = { "Cipher's Midden Wayshrine", "Apocrypha", "Necrom Wayshrine" },
    ["oathsworn pit"] = { "Skingrad City Wayshrine", "West Weald", "Kvatch Wayshrine" },
    ["scrivener's hall"] = { "Telvanni Peninsula", "Necrom Wayshrine", "Apocrypha" },
    ["bal sunnar"] = { "Telvanni Peninsula", "Necrom Wayshrine", "Apocrypha" },
    ["shipwright's regret"] = { "Leyawiin Wayshrine", "Blackwood" },
    ["coral aerie"] = { "Gonfalon Bay Wayshrine", "High Isle" },
    ["dreadsail reef"] = { "Gonfalon Bay Wayshrine", "High Isle" },
    ["sanity's edge"] = { "Necrom Wayshrine", "Telvanni Peninsula" },
    ["lucent citadel"] = { "Skingrad City Wayshrine", "West Weald" },
}

local function IsUnitCurrentlyGroupedWithTarget(target)
    if not target or not target.displayName then return false end
    if target.source == "Group" then return true end
    if not IsUnitGrouped("player") then return false end
    local gSize = GetGroupSize()
    for i = 1, gSize do
        local unitTag = GetGroupUnitTagByIndex(i)
        local dName = GetUnitDisplayName(unitTag)
        if dName ~= "" and dName:lower() == target.displayName:lower() then
            return true
        end
    end
    return false
end

local ZONE_WAYSHRINE_HINTS = {
    ["blackreach"] = {
        "Western Greymoor Wayshrine",
        "Dwarven Run Wayshrine",
        "Dark Moon Grotto Wayshrine",
        "Grotto Falls Wayshrine",
        "Dusktown Wayshrine",
        "Deep Overlook Wayshrine",
        "Lightless Hollow Wayshrine",
        "Greymoor Keep Wayshrine",
        "Morthal Wayshrine",
    },
    ["apocrypha"] = { "Cipher's Midden Wayshrine", "Apocrypha Wayshrine", "Necrom Wayshrine" },
    ["west weald"] = { "Skingrad City Wayshrine", "West Weald Vineyard Wayshrine" },
    ["the deadlands"] = { "Fargrave Wayshrine", "Deadlands Wayshrine" },
    ["coldharbour"] = { "The Hollow City Wayshrine", "Hollow City Wayshrine" },
    ["craglorn"] = { "Belkarth Wayshrine" },
    ["deshaan"] = { "Mournhold Wayshrine" },
    ["glenumbra"] = { "Daggerfall Wayshrine" },
    ["stormhaven"] = { "Wayrest Wayshrine" },
    ["grahtwood"] = { "Elden Root Wayshrine" },
    ["auridon"] = { "Vulkhel Guard Wayshrine" },
    ["stonefalls"] = { "Davon's Watch Wayshrine" },
    ["telvanni peninsula"] = { "Necrom Wayshrine" },
    ["high isle"] = { "Gonfalon Bay Wayshrine" },
    ["blackwood"] = { "Leyawiin Wayshrine" },
    ["vvardenfell"] = { "Vivec City Wayshrine" },
    ["summerset"] = { "Alinor Wayshrine" },
    ["northern elsweyr"] = { "Rimmen Wayshrine" },
    ["southern elsweyr"] = { "Senchal Wayshrine" },
    ["western skyrim"] = { "Solitude Wayshrine" },
    ["the reach"] = { "Markarth Wayshrine" },
}

function KoS:FindClosestWayshrineForZoneOrInstance(zoneName)
    if not zoneName or zoneName == "" then return nil, nil end
    local zLower = zoneName:lower()

    -- 1. Check specific instance -> closest wayshrine mapping first
    for instKey, hints in pairs(INSTANCE_WAYSHRINE_HINTS) do
        if zLower:find(instKey, 1, true) then
            for _, hName in ipairs(hints) do
                local idx, actualName = self:FindFastTravelNodeByName(hName, true)
                if idx then
                    return idx, actualName or hName
                end
            end
        end
    end

    -- 2. Check zone-specific wayshrine hints (e.g., Blackreach -> Greymoor Caverns Wayshrine)
    for zoneKey, hints in pairs(ZONE_WAYSHRINE_HINTS) do
        if zLower:find(zoneKey, 1, true) then
            for _, hName in ipairs(hints) do
                local idx, actualName = self:FindFastTravelNodeByName(hName, true)
                if idx then
                    return idx, actualName or hName
                end
            end
        end
    end

    -- 3. Prefer a known wayshrine containing the zone name
    local directIdx, directName = self:FindFastTravelNodeByName(zoneName .. " Wayshrine", true)
    if directIdx then
        return directIdx, directName or zoneName
    end

    local anyZoneIdx, anyZoneName = self:FindFastTravelNodeByName(zoneName, true)
    if anyZoneIdx then
        return anyZoneIdx, anyZoneName or zoneName
    end

    -- No matching instance or zone wayshrine unlocked; return nil rather than porting randomly
    return nil, nil
end

function KoS:PortToPlayer(target)
    if not target then return end
    if self.sv then
        self.sv.lastPortTarget = {
            displayName = target.displayName,
            zoneName = target.zoneName,
            source = target.source,
        }
    end

    local isInstance = target.isInstance or IsInstanceLikeZone(target.zoneName or "")
    local isGroupedWith = IsUnitCurrentlyGroupedWithTarget(target)

    -- If in an instance and NOT grouped together, direct player port into the instance can fail/block:
    -- send to the closest available wayshrine instead!
    if isInstance and not isGroupedWith then
        local nodeIndex, shrineName = self:FindClosestWayshrineForZoneOrInstance(target.zoneName)
        if not nodeIndex then
            self:GetFastTravelNodesCache(true)
            nodeIndex, shrineName = self:FindClosestWayshrineForZoneOrInstance(target.zoneName)
        end
        if nodeIndex then
            ChatMsg(string.format("|cE9B824%s|r is in |c00FFAA%s|r (ungrouped instance) — porting to closest wayshrine: |cE9B824%s|r...", target.displayName, target.zoneName, shrineName or "Wayshrine"))
            self:ShowClickFeedback(nil, "Wayshrine: " .. (shrineName or "Closest"))
            FastTravelToNode(nodeIndex)
            self:CloseWindowAfterTeleport()
            return
        end
        ChatMsg(string.format("|cE9B824%s|r is in |c00FFAA%s|r (ungrouped instance), and no matching zone wayshrine is unlocked yet.", target.displayName, target.zoneName))
        return
    end

    if isGroupedWith and target.displayName then
        ChatMsg(string.format("Jumping to group member |cE9B824%s|r in |c00FFAA%s|r...", target.displayName, target.zoneName))
        self:ShowClickFeedback(nil, "Group Port: " .. target.displayName)
        JumpToGroupMember(target.displayName)
        self:CloseWindowAfterTeleport()
        return
    end

    if target.source == "Friend" then
        ChatMsg(string.format("Jumping to friend |cE9B824%s|r in |c00FFAA%s|r...", target.displayName, target.zoneName))
        self:ShowClickFeedback(nil, "Friend Port: " .. target.zoneName)
        JumpToFriend(target.displayName)
        self:CloseWindowAfterTeleport()
        return
    end

    ChatMsg(string.format("Jumping to |cE9B824%s|r in |c00FFAA%s|r...", target.displayName, target.zoneName))
    self:ShowClickFeedback(nil, "Porting: " .. target.zoneName)
    JumpToGuildMember(target.displayName)
    self:CloseWindowAfterTeleport()
end

function KoS:PortToLastTarget()
    local last = self.sv and self.sv.lastPortTarget
    if not last or not last.displayName then
        ChatMsg("No previous zone teleport target recorded yet.")
        return
    end
    self:PortToPlayer(last)
end

function KoS:FindOnlineTargetForZone(zoneName, preloadedTargets)
    if not zoneName or zoneName == "" then return nil end
    local targets = preloadedTargets or GetOnlineTeleportTargets("", false, "all")
    local want = zoneName:lower()
    for _, t in ipairs(targets) do
        if t.zoneName and t.zoneName:lower() == want then
            return t
        end
    end
    for _, t in ipairs(targets) do
        if t.zoneName and t.zoneName:lower():find(want, 1, true) then
            return t
        end
    end
    return nil
end

function KoS:GetFastTravelNodesCache(forceRefresh)
    local total = GetNumFastTravelNodes()
    if not forceRefresh and self.cache.fastTravelNodes and self.cache.fastTravelNodesCount == total then
        return self.cache.fastTravelNodes
    end

    local nodes = {}
    for nodeIndex = 1, total do
        local known, name, _, _, _, _, _, _, locked = GetFastTravelNodeInfo(nodeIndex)
        if name and name ~= "" and not locked then
            table.insert(nodes, {
                index = nodeIndex,
                name = name,
                lowerName = name:lower(),
                known = (known == true),
            })
        end
    end

    self.cache.fastTravelNodes = nodes
    self.cache.fastTravelNodesCount = total
    return nodes
end

function KoS:FindFastTravelNodeByName(nodeSearchName, requireKnown)
    if not nodeSearchName or nodeSearchName == "" then return nil end
    local want = nodeSearchName:lower()
    local nodes = self:GetFastTravelNodesCache(false)
    local partialMatch = nil

    for _, node in ipairs(nodes) do
        local isUsable = (not requireKnown) or node.known
        if isUsable then
            if node.lowerName == want then
                return node.index, node.name, node.known
            elseif not partialMatch and node.lowerName:find(want, 1, true) then
                partialMatch = node
            end
        end
    end

    if partialMatch then
        return partialMatch.index, partialMatch.name, partialMatch.known
    end
    return nil
end

function KoS:ResolveVendorWayshrine(vendorInfo)
    if not vendorInfo then return nil, nil, nil end

    local candidates = {}
    local preferredZone = vendorInfo.zoneName

    if vendorInfo.allianceKind then
        local allianceShrine, allianceZone = GetAllianceClosestWayshrine(vendorInfo.allianceKind)
        if allianceShrine then
            table.insert(candidates, allianceShrine)
            preferredZone = allianceZone or preferredZone
        end
    end

    if vendorInfo.wayshrineNames then
        for _, sName in ipairs(vendorInfo.wayshrineNames) do
            table.insert(candidates, sName)
        end
    end

    -- Pass 1: Look for an unlocked/discovered closest wayshrine so FastTravelToNode succeeds immediately
    for _, shrineName in ipairs(candidates) do
        local idx, actualName = self:FindFastTravelNodeByName(shrineName, true)
        if idx then
            return idx, actualName or shrineName, preferredZone
        end
    end

    -- Pass 2: Only allow undiscovered map-entry nodes (like Infinite Archive) where ESO permits recall without discovery.
    -- Returning an undiscovered standard wayshrine causes FastTravelToNode() to fail silently instead of using player fallback.
    if vendorInfo.allowUnknownNode then
        for _, shrineName in ipairs(candidates) do
            local idx, actualName = self:FindFastTravelNodeByName(shrineName, false)
            if idx then
                return idx, actualName or shrineName, preferredZone
            end
        end
    end

    return nil, candidates[1], preferredZone
end

function KoS:QueueImperialCityCampaign()
    -- Queue directly using cached campaign selection data (refreshed on load & Vendors tab open)

    local bestCampaignId = nil
    local bestCampaignName = nil
    local fallbackCampaignId = nil
    local fallbackCampaignName = nil

    local numCampaigns = GetNumSelectionCampaigns()
    for i = 1, numCampaigns do
        local campaignId = GetSelectionCampaignId(i)
        if campaignId and campaignId > 0 then
            local cName = GetCampaignName(campaignId)
            local isIC = IsImperialCityCampaign(campaignId) or cName:lower():find("imperial city", 1, true)
            if isIC then
                if not fallbackCampaignId then
                    fallbackCampaignId = campaignId
                    fallbackCampaignName = cName
                end
                local rulesetId = GetCampaignRulesetId(campaignId)
                local rulesetName = (rulesetId and rulesetId > 0 and GetCampaignRulesetName(rulesetId)) or ""
                local rulesetLower = rulesetName:lower()
                local nameLower = cName:lower()
                local isNoCP = rulesetLower:find("no-cp", 1, true)
                    or rulesetLower:find("no cp", 1, true)
                    or rulesetLower:find("no-champion", 1, true)
                    or nameLower:find("no-cp", 1, true)
                    or nameLower:find("no cp", 1, true)
                if not isNoCP and not bestCampaignId then
                    bestCampaignId = campaignId
                    bestCampaignName = cName
                end
            end
        end
    end

    local chosenId = bestCampaignId or fallbackCampaignId
    local chosenName = bestCampaignName or fallbackCampaignName or "Imperial City"
    if chosenId then
        QueueForCampaign(chosenId, false)
        ChatMsg(string.format("Queuing for |cE9B824%s|r (Imperial City)...", chosenName))
        return true
    end

    return false
end

function KoS:QueueCyrodiilCampaign()
    -- Prefer home or guest campaign before scanning selection campaigns

    local homeId = GetAssignedCampaignId()
    if homeId > 0 then
        local cName = GetCampaignName(homeId)
        QueueForCampaign(homeId, false)
        ChatMsg(string.format("Queuing for Home Campaign: |cE9B824%s|r (Cyrodiil)...", cName))
        return true
    end

    if type(GetGuestCampaignId) == "function" then
        local guestId = GetGuestCampaignId()
        if guestId and guestId > 0 then
            local cName = GetCampaignName(guestId)
            QueueForCampaign(guestId, false)
            ChatMsg(string.format("Queuing for Guest Campaign: |cE9B824%s|r (Cyrodiil)...", cName))
            return true
        end
    end

    local bestCampaignId = nil
    local bestCampaignName = nil
    local fallbackCampaignId = nil
    local fallbackCampaignName = nil

    local numCampaigns = GetNumSelectionCampaigns()
    for i = 1, numCampaigns do
        local campaignId = GetSelectionCampaignId(i)
        if campaignId and campaignId > 0 then
            local cName = GetCampaignName(campaignId)
            local isIC = IsImperialCityCampaign(campaignId) or cName:lower():find("imperial city", 1, true)
            if not isIC then
                if not fallbackCampaignId then
                    fallbackCampaignId = campaignId
                    fallbackCampaignName = cName
                end
                local rulesetId = GetCampaignRulesetId(campaignId)
                local rulesetName = (rulesetId and rulesetId > 0 and GetCampaignRulesetName(rulesetId)) or ""
                local rulesetLower = rulesetName:lower()
                local nameLower = cName:lower()
                local isNoCP = rulesetLower:find("no-cp", 1, true)
                    or rulesetLower:find("no cp", 1, true)
                    or rulesetLower:find("no-champion", 1, true)
                    or nameLower:find("no-cp", 1, true)
                    or nameLower:find("no cp", 1, true)
                if not isNoCP and not bestCampaignId then
                    bestCampaignId = campaignId
                    bestCampaignName = cName
                end
            end
        end
    end

    local chosenId = bestCampaignId or fallbackCampaignId
    local chosenName = bestCampaignName or fallbackCampaignName or "Cyrodiil"
    if chosenId then
        QueueForCampaign(chosenId, false)
        ChatMsg(string.format("Queuing for |cE9B824%s|r (Cyrodiil)...", chosenName))
        return true
    end

    return false
end

function KoS:ShowClickFeedback(control, msgText)
    if control then
        control:SetAlpha(0.65)
        zo_callLater(function()
            control:SetAlpha(1.0)
        end, 160)
    end

    if msgText and msgText ~= "" and self.ui and self.ui.window then
        local win = self.ui.window
        local wm = WINDOW_MANAGER
        if not self.ui.actionToast and wm then
            local toast = wm:CreateControl("KoSActionToast", win, CT_LABEL)
            toast:SetFont("ZoFontGameSmall")
            toast:SetAnchor(BOTTOM, win, BOTTOM, 0, -10)
            toast:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            toast:SetColor(1.0, 0.85, 0.25, 1.0)
            self.ui.actionToast = toast
        end
        if self.ui.actionToast then
            local toast = self.ui.actionToast
            toast:SetText(msgText)
            toast:SetHidden(false)
            self.actionToastSeq = (self.actionToastSeq or 0) + 1
            local seq = self.actionToastSeq
            zo_callLater(function()
                if self.ui and self.ui.actionToast and self.actionToastSeq == seq then
                    self.ui.actionToast:SetHidden(true)
                end
            end, 1800)
        end
    end
end

function KoS:PortToVendor(vendorInfo)
    if not vendorInfo then return end

    local zLower = (vendorInfo.zoneName or ""):lower()

    if zLower == "imperial city" then
        if self:QueueImperialCityCampaign() then
            return true
        end
        ChatMsg("Could not auto-detect an Imperial City campaign—opening Alliance War menu.")
        SCENE_MANAGER:Show("campaignOverview")
        return false
    end

    if zLower == "cyrodiil" then
        if self:QueueCyrodiilCampaign() then
            return true
        end
        ChatMsg("Could not auto-detect a Cyrodiil campaign—opening Alliance War menu.")
        SCENE_MANAGER:Show("campaignOverview")
        return false
    end

    -- Direct wayshrine recall to the exact closest wayshrine for this vendor
    local nodeIndex, shrineName, targetZone = self:ResolveVendorWayshrine(vendorInfo)
    if not nodeIndex then
        -- Refresh cached node discovery state once in case the player unlocked a wayshrine this session
        self:GetFastTravelNodesCache(true)
        nodeIndex, shrineName, targetZone = self:ResolveVendorWayshrine(vendorInfo)
    end
    if nodeIndex then
        ChatMsg(string.format("Porting directly to |cE9B824%s|r for |c00FFAA%s|r...", shrineName or "Closest Wayshrine", vendorInfo.name))
        FastTravelToNode(nodeIndex)
        self:CloseWindowAfterTeleport()
        return true
    end

    -- Fallback only if the character hasn't discovered that wayshrine yet: check all fallback zone names for an online player
    local fallbackZones = vendorInfo.fallbackZoneNames or { targetZone or vendorInfo.zoneName }
    local searchZone = fallbackZones[1] or targetZone or vendorInfo.zoneName
    local target = nil
    for _, fZone in ipairs(fallbackZones) do
        target = self:FindOnlineTargetForZone(fZone)
        if target then
            searchZone = fZone
            break
        end
    end
    if target then
        ChatMsg(string.format("Wayshrine locked for |c00FFAA%s|r — porting to |c00FFAA%s|r via |cE9B824%s|r (%s)...", vendorInfo.name, searchZone, target.displayName, target.source))
        self:PortToPlayer(target)
        return true
    end

    ChatMsg(string.format("Wayshrine locked for |c00FFAA%s|r and no online player in |c00FFAA%s|r. Opening |cE9B824Zone Ports|r...", vendorInfo.name, searchZone))
    self:SelectTab("zoneports")
    if self.panels.zoneports and self.panels.zoneports.searchBox then
        self.panels.zoneports.searchBox:SetText(searchZone)
    end
    return false
end

local function SetVendorRowIcon(row, mode, active)
    if not row or not row.actionBtn then return end
    row.actionMode = mode
    if active then
        row.hoverCenter = { 0.24, 0.10, 0.09, 0.92 }
        row.hoverEdge = { KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.95 }
    else
        row.hoverCenter = { 0.10, 0.10, 0.13, 0.80 }
        row.hoverEdge = { KOS_COLORS.borderSoft[1], KOS_COLORS.borderSoft[2], KOS_COLORS.borderSoft[3], 0.60 }
    end
    if mode == "wayshrine" then
        row.actionTooltip = "Wayshrine port available — click to travel directly."
    elseif mode == "queue" then
        row.actionTooltip = "Queue available — click to queue for this vendor's zone."
    elseif mode == "player" then
        row.actionTooltip = "Player port available — click to travel via an online player in that zone."
    else
        row.actionTooltip = "No direct route found — click to try again or open Zone Ports."
    end
    if row.btnBG then
        row.btnBG:SetCenterColor(row.hoverCenter[1], row.hoverCenter[2], row.hoverCenter[3], row.hoverCenter[4])
        row.btnBG:SetEdgeColor(row.hoverEdge[1], row.hoverEdge[2], row.hoverEdge[3], row.hoverEdge[4])
    end

    if mode == "wayshrine" then
        if row.shrineIcon then
            row.shrineIcon:SetTexture("/esoui/art/icons/poi/poi_wayshrine_complete.dds")
            row.shrineIcon:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
            row.shrineIcon:SetHidden(false)
        end
        if row.fallbackGlyph then row.fallbackGlyph:SetHidden(true) end
    elseif mode == "queue" then
        if row.shrineIcon then
            row.shrineIcon:SetTexture("/esoui/art/icons/poi/poi_wayshrine_complete.dds")
            row.shrineIcon:SetColor(0.357, 0.725, 0.533, 1)
            row.shrineIcon:SetHidden(false)
        end
        if row.fallbackGlyph then row.fallbackGlyph:SetHidden(true) end
    elseif mode == "player" then
        if row.shrineIcon then
            row.shrineIcon:SetTexture("/esoui/art/icons/poi/poi_wayshrine_complete.dds")
            row.shrineIcon:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
            row.shrineIcon:SetHidden(false)
        end
        if row.fallbackGlyph then row.fallbackGlyph:SetHidden(true) end
    else
        if row.shrineIcon then row.shrineIcon:SetHidden(true) end
        if row.fallbackGlyph then
            row.fallbackGlyph:SetColor(KOS_COLORS.muted[1], KOS_COLORS.muted[2], KOS_COLORS.muted[3], 1)
            row.fallbackGlyph:SetText("?")
            row.fallbackGlyph:SetHidden(false)
        end
    end
end

function KoS:RefreshVendors(forceRefresh)
    local panel = self.panels.vendors
    if not panel then return end

    if forceRefresh then
        self:GetFastTravelNodesCache(true)
        QueryCampaignSelectionData()
    end
    local cachedTargets = GetOnlineTeleportTargets("", forceRefresh == true, "all")

    local readyCount = 0
    for idx, vendor in ipairs(SPECIALTY_VENDORS) do
        local row = self.vendorRows[idx]
        if row then
            local zLower = (vendor.zoneName or ""):lower()
            local nodeIndex, shrineName, targetZone = self:ResolveVendorWayshrine(vendor)
            local schedTag = vendor.shortSchedule and (" |c888894(" .. vendor.shortSchedule .. ")|r") or ""

            if zLower == "imperial city" then
                readyCount = readyCount + 1
                row.statusLabel:SetText("|c5BB988Queue:|r Alliance Sewer Base" .. schedTag)
                SetVendorRowIcon(row, "queue", true)
            elseif zLower == "cyrodiil" then
                readyCount = readyCount + 1
                local homeId = GetAssignedCampaignId()
                local homeName = (homeId > 0 and GetCampaignName(homeId)) or ""
                local campaignText
                if homeName ~= "" then
                    campaignText = "Home Campaign — " .. homeName
                else
                    campaignText = "Cyrodiil Campaign (Auto-Select)"
                end
                row.statusLabel:SetText("|c5BB988Queue:|r " .. campaignText .. schedTag)
                SetVendorRowIcon(row, "queue", true)
            elseif nodeIndex then
                readyCount = readyCount + 1
                row.statusLabel:SetText("|c5BB988Wayshrine:|r " .. (shrineName or "Closest Wayshrine") .. schedTag)
                SetVendorRowIcon(row, "wayshrine", true)
            else
                local fallbackZones = vendor.fallbackZoneNames or { targetZone or vendor.zoneName }
                local fallbackZone = fallbackZones[1] or targetZone or vendor.zoneName
                local target = nil
                for _, fZone in ipairs(fallbackZones) do
                    target = self:FindOnlineTargetForZone(fZone, cachedTargets)
                    if target then
                        fallbackZone = fZone
                        break
                    end
                end
                if target then
                    readyCount = readyCount + 1
                    row.statusLabel:SetText(string.format("|cE9B824Player Port:|r %s (%s)%s", target.displayName, fallbackZone, schedTag))
                    SetVendorRowIcon(row, "player", true)
                else
                    row.statusLabel:SetText(string.format("|cA39B8BShrine locked (%s)|r%s", fallbackZone, schedTag))
                    SetVendorRowIcon(row, "locked", false)
                end
            end
        end
    end

    if panel.summaryLabel then
        panel.summaryLabel:SetText(string.format("|c5BB988%d / %d Ready|r", readyCount, #SPECIALTY_VENDORS))
    end
end

local function GetRoleBadge(isDps, isHealer, isTank)
    if isTank then return "|cA6C8FF[Tank]|r" end
    if isHealer then return "|c5BB988[Healer]|r" end
    if isDps then return "|cFF8E6E[DPS]|r" end
    return "|cA39B8B[Member]|r"
end

function KoS:GetMyCurrentRoleKey()
    local role = GetSelectedLFGRole()
    if role == LFG_ROLE_TANK then return "tank" end
    if role == LFG_ROLE_HEAL then return "healer" end
    if role == LFG_ROLE_DPS then return "dps" end
    return nil
end

function KoS:GetMyCurrentRoleLabel(roleEnum)
    local role = roleEnum
    if role == nil then role = GetSelectedLFGRole() end
    if role == LFG_ROLE_TANK then return "|cA6C8FFTank|r" end
    if role == LFG_ROLE_HEAL then return "|c5BB988Healer|r" end
    if role == LFG_ROLE_DPS then return "|cFF8E6EDPS|r" end
    return "|cA39B8BUnknown|r"
end

function KoS:GetGroupSnapshot()
    local members = {}
    local isGrouped = IsUnitGrouped("player")
    local groupSize = isGrouped and GetGroupSize() or 0
    local leaderTag = GetGroupLeaderUnitTag()
    local playerIsLeader = isGrouped and (IsUnitGroupLeader("player") or leaderTag == "player") or false
    local tankCount, healCount, dpsCount = 0, 0, 0

    if isGrouped and groupSize > 0 then
        for i = 1, groupSize do
            local unitTag = GetGroupUnitTagByIndex(i)
            local charName = GetUnitName(unitTag)
            local displayName = GetUnitDisplayName(unitTag)
            local zoneName = GetUnitZone(unitTag)
            local online = IsUnitOnline(unitTag)
            local isLeader = (leaderTag ~= "" and unitTag == leaderTag) or IsUnitGroupLeader(unitTag)
            local isSelf = (unitTag == "player") or AreUnitsEqual("player", unitTag)
            local isDps, isHealer, isTank = GetGroupMemberRoles(unitTag)
            if isTank then tankCount = tankCount + 1 end
            if isHealer then healCount = healCount + 1 end
            if isDps then dpsCount = dpsCount + 1 end

            table.insert(members, {
                unitTag = unitTag,
                charName = charName,
                displayName = displayName,
                zoneName = zoneName,
                online = online,
                isLeader = isLeader,
                isSelf = isSelf,
                roleBadge = GetRoleBadge(isDps, isHealer, isTank),
            })
        end
    end

    return {
        isGrouped = isGrouped,
        groupSize = groupSize,
        playerIsLeader = playerIsLeader,
        tankCount = tankCount,
        healCount = healCount,
        dpsCount = dpsCount,
        members = members,
    }
end

function KoS:RequestTwoClickConfirm(confirmKey, promptMsg)
    if self.pendingConfirmKey == confirmKey then
        self.pendingConfirmKey = nil
        self.pendingConfirmSeq = self.pendingConfirmSeq + 1
        return true
    end

    self.pendingConfirmKey = confirmKey
    self.pendingConfirmSeq = self.pendingConfirmSeq + 1
    local seq = self.pendingConfirmSeq
    ChatMsg(promptMsg)
    self:ShowClickFeedback(nil, "Click again within 5s to confirm")
    zo_callLater(function()
        if self.pendingConfirmSeq == seq then
            self.pendingConfirmKey = nil
        end
    end, 5000)
    return false
end

function KoS:StartReadyCheck()
    if not IsUnitGrouped("player") then
        ChatMsg("You must be in a group for this function to work.")
        return
    end
    BeginGroupReadyCheck()
    ChatMsg("Started |cE9B824Ready Check|r for your group.")
end

function KoS:DisbandOrLeaveGroup()
    if not IsUnitGrouped("player") then
        ChatMsg("You must be in a group for this function to work.")
        return
    end
    if IsUnitGroupLeader("player") then
        if not self:RequestTwoClickConfirm("disband", "Click |cFF6666Disband Group|r again within 5s to confirm disbanding.") then
            return
        end
        GroupDisband()
        ChatMsg("Disbanded the group.")
    else
        GroupLeave()
        ChatMsg("Left the group.")
    end
end

function KoS:RegroupAtLeader()
    if not IsUnitGrouped("player") then
        ChatMsg("You must be in a group for this function to work.")
        return
    end
    local leaderTag = GetGroupLeaderUnitTag()
    if leaderTag == "" or leaderTag == "player" then
        ChatMsg("You are already the group leader.")
        return
    end
    local leaderDisplay = GetUnitDisplayName(leaderTag)
    local leaderTarget = (leaderDisplay ~= "" and leaderDisplay) or GetUnitName(leaderTag)
    if leaderTarget ~= "" then
        JumpToGroupMember(leaderTarget)
        ChatMsg(string.format("Traveling to group leader |cE9B824%s|r...", leaderTarget))
        self:CloseWindowAfterTeleport()
    else
        ChatMsg("Could not travel directly to group leader.")
    end
end

function KoS:PromoteMember(member)
    if not member or not member.unitTag or member.isSelf then return end
    GroupPromote(member.unitTag)
    ChatMsg(string.format("Promoted |cE9B824%s|r to group leader.", member.displayName ~= "" and member.displayName or member.charName))
end

function KoS:KickMember(member)
    if not member or not member.unitTag then return end
    if member.isSelf then
        self:DisbandOrLeaveGroup()
        return
    end
    local label = member.displayName ~= "" and member.displayName or member.charName
    local confirmKey = "kick:" .. ((label and label ~= "") and label:lower() or member.unitTag)
    if not self:RequestTwoClickConfirm(confirmKey, string.format("Click |cFF6666Kick|r again within 5s to remove |cE9B824%s|r.", label)) then
        return
    end
    GroupKick(member.unitTag)
    ChatMsg(string.format("Removed |cE9B824%s|r from the group.", label))
end

function KoS:PortToGroupMember(member)
    if not member or member.isSelf then return end
    local targetName = (member.displayName and member.displayName ~= "" and member.displayName) or member.charName
    if targetName and targetName ~= "" then
        JumpToGroupMember(targetName)
        ChatMsg(string.format("Traveling to |cE9B824%s|r in |c00FFAA%s|r...", targetName, member.zoneName))
        self:CloseWindowAfterTeleport()
    end
end

function KoS:SetMyRole(roleType)
    local targetRole = nil
    local roleLabel = nil
    if roleType == "tank" then
        targetRole = LFG_ROLE_TANK
        roleLabel = "|cA6C8FFTank|r"
    elseif roleType == "healer" then
        targetRole = LFG_ROLE_HEAL
        roleLabel = "|c5BB988Healer|r"
    elseif roleType == "dps" then
        targetRole = LFG_ROLE_DPS
        roleLabel = "|cFF8E6EDPS|r"
    end
    if not targetRole then return end

    if not CanUpdateSelectedLFGRole() then
        ChatMsg("Cannot change your LFG role right now (queued, in combat, or locked).")
        self:SyncRoleButtons()
        return
    end

    UpdateSelectedLFGRole(targetRole)
    PREFERRED_ROLES:RefreshRoles()
    ZO_ACTIVITY_FINDER_ROOT_MANAGER:UpdateLocationData()
    self:SyncRoleButtons()

    local actualKey = self:GetMyCurrentRoleKey()
    if actualKey == roleType then
        ChatMsg("Set your LFG/Group role to " .. roleLabel .. ".")
    else
        ChatMsg("Requested role " .. roleLabel .. ", but ESO kept your current role.")
    end
end

function KoS:SyncRoleButtons()
    local activeRole = self:GetMyCurrentRoleKey()
    for roleKey, info in pairs(self.roleButtons) do
        if info and info.btn and info.bg then
            local isSelected = (activeRole == roleKey)
            if isSelected then
                info.bg:SetCenterColor(info.activeR, info.activeG, info.activeB, 0.35)
                info.bg:SetEdgeColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.90)
                info.btn:SetNormalFontColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
            else
                info.bg:SetCenterColor(0.085, 0.085, 0.105, 0.65)
                info.bg:SetEdgeColor(0.35, 0.35, 0.42, 0.45)
                info.btn:SetNormalFontColor(info.idleR, info.idleG, info.idleB, 1)
            end
        end
    end
end

function KoS:SyncZoneModeButtons()
    for modeKey, info in pairs(self.zoneModeButtons) do
        if info and info.btn and info.bg then
            local active = (self.zoneFilterMode == modeKey)
            if active then
                info.bg:SetCenterColor(KOS_COLORS.rowSelect[1], KOS_COLORS.rowSelect[2], KOS_COLORS.rowSelect[3], 0.88)
                info.bg:SetEdgeColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.85)
                info.btn:SetNormalFontColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
            else
                info.bg:SetCenterColor(0.078, 0.078, 0.102, 0.62)
                info.bg:SetEdgeColor(KOS_COLORS.borderSoft[1], KOS_COLORS.borderSoft[2], KOS_COLORS.borderSoft[3], 0.45)
                info.btn:SetNormalFontColor(KOS_COLORS.muted[1], KOS_COLORS.muted[2], KOS_COLORS.muted[3], 1)
            end
        end
    end
end

local MAP_MODE_ORDER = { "compact_bar", "right_dock", "full_panel", "off" }
local MAP_MODE_LABELS = {
    compact_bar = "Compact Bar (docked under BeamMeUp, stays closed until clicked)",
    right_dock  = "Right Sidebar (docked under the right-hand quest list)",
    full_panel  = "Auto-Open Full Panel (legacy)",
    off         = "Off (stays hidden when opening the map)",
}

function KoS:GetMapMode()
    local mode = self.sv and self.sv.mapMode
    if mode and MAP_MODE_LABELS[mode] then
        return mode
    end
    if self.sv and self.sv.autoOpenWithMap == false then
        return "off"
    end
    return "compact_bar"
end

function KoS:SetMapMode(mode)
    if not self.sv or not MAP_MODE_LABELS[mode] then return end
    self.sv.mapMode = mode
    self.sv.autoOpenWithMap = (mode ~= "off")
    if self.mapBarFragment and self.mapBarFragment.Refresh then
        self.mapBarFragment:Refresh()
    end
    if self.mapFragment and self.mapFragment.Refresh then
        self.mapFragment:Refresh()
    end
    if SCENE_MANAGER:IsShowing("worldMap") or SCENE_MANAGER:IsShowing("gamepad_worldMap") then
        self:ApplyCurrentMapState()
    end
    ChatMsg("Map mode set to |cE9B824" .. MAP_MODE_LABELS[mode] .. "|r.")
end

function KoS:ToggleAutoOpenWithMap(explicitMode)
    if not self.sv then return end
    local arg = tostring(explicitMode or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if arg == "bar" or arg == "compact" or arg == "compact_bar" then
        self:SetMapMode("compact_bar")
        return
    elseif arg == "right" or arg == "sidebar" or arg == "right_dock" then
        self:SetMapMode("right_dock")
        return
    elseif arg == "full" or arg == "open" or arg == "full_panel" then
        self:SetMapMode("full_panel")
        return
    elseif arg == "off" or arg == "hide" or arg == "none" then
        self:SetMapMode("off")
        return
    end

    local cur = self:GetMapMode()
    local nextMode = MAP_MODE_ORDER[1]
    for i, m in ipairs(MAP_MODE_ORDER) do
        if m == cur then
            nextMode = MAP_MODE_ORDER[(i % #MAP_MODE_ORDER) + 1]
            break
        end
    end
    self:SetMapMode(nextMode)
end

local function IsPledgeQuestName(name)
    if not name or name == "" then return false end
    local lower = name:lower()
    return lower:find("pledge:", 1, true) ~= nil
        or lower:find("pledge of ", 1, true) ~= nil
        or lower:find("daily pledge", 1, true) ~= nil
        or lower:find("^pledge%s") ~= nil
end

local function NormalizePledgeKey(name)
    if type(name) ~= "string" then return "" end
    return name:lower():gsub("^%s+", ""):gsub("%s+$", "")
end

-- Post-Update 37 daily resets match Daily Login Rewards: NA 10:00 UTC (05:00 EST / 06:00 EDT), EU 03:00 UTC (04:00 CET / 05:00 CEST).
local SECONDS_PER_DAY = 86400

local function IsEUMegaserver()
    local world = GetWorldName()
    return type(world) == "string" and world:lower():find("eu", 1, true) ~= nil
end

local function GetDailyPledgeResetOffsetSec()
    return IsEUMegaserver() and 10800 or 36000
end

local function GetDailyPledgeResetShortLabel()
    return IsEUMegaserver() and "03:00 UTC" or "10:00 UTC"
end

local function GetDailyPledgeResetLongLabel()
    return IsEUMegaserver() and "03:00 UTC / 04:00 CET / 05:00 CEST" or "10:00 UTC / 05:00 EST / 06:00 EDT"
end

local function GetDailyPledgeResetDayKey()
    local ts = GetTimeStamp()
    return math.floor((ts - GetDailyPledgeResetOffsetSec()) / SECONDS_PER_DAY)
end

local function GetSecondsUntilDailyPledgeReset()
    local ts = GetTimeStamp()
    local elapsed = (ts - GetDailyPledgeResetOffsetSec()) % SECONDS_PER_DAY
    local remaining = SECONDS_PER_DAY - elapsed
    if remaining <= 0 then
        remaining = SECONDS_PER_DAY
    end
    return remaining
end

local function FormatPledgeResetCountdown()
    local remaining = GetSecondsUntilDailyPledgeReset()
    if not remaining then
        return nil
    end
    remaining = math.floor(remaining)
    local hours = math.floor(remaining / 3600)
    local minutes = math.floor((remaining % 3600) / 60)
    if hours > 0 then
        return string.format("%dh %02dm", hours, minutes)
    end
    if minutes > 0 then
        return string.format("%dm", minutes)
    end
    return "under 1m"
end

local function GetPledgeCharacterKey()
    local charId = GetCurrentCharacterId()
    if charId ~= "" then
        return charId
    end
    return GetUnitName("player"):lower()
end

function KoS:GetCompletedPledgesToday()
    local completedMap = {}
    local completedList = {}
    if not self.sv then
        return completedMap, completedList
    end
    if type(self.sv.completedPledgesByChar) ~= "table" then
        self.sv.completedPledgesByChar = {}
    end

    local charKey = GetPledgeCharacterKey()
    local dayKey = GetDailyPledgeResetDayKey()
    local record = self.sv.completedPledgesByChar[charKey]

    if type(record) ~= "table" or record.dayKey ~= dayKey or type(record.names) ~= "table" then
        record = { dayKey = dayKey, names = {} }
        self.sv.completedPledgesByChar[charKey] = record
        return completedMap, completedList
    end

    for normKey, rawName in pairs(record.names) do
        if type(normKey) == "string" and normKey ~= "" and type(rawName) == "string" and rawName ~= "" then
            completedMap[normKey] = rawName
            table.insert(completedList, rawName)
        end
    end
    table.sort(completedList)
    return completedMap, completedList
end

function KoS:RecordCompletedPledge(questName)
    if not self.sv or not IsPledgeQuestName(questName) then
        return
    end
    local normKey = NormalizePledgeKey(questName)
    if normKey == "" then
        return
    end
    if type(self.sv.completedPledgesByChar) ~= "table" then
        self.sv.completedPledgesByChar = {}
    end

    local charKey = GetPledgeCharacterKey()
    local dayKey = GetDailyPledgeResetDayKey()
    local record = self.sv.completedPledgesByChar[charKey]
    if type(record) ~= "table" or record.dayKey ~= dayKey or type(record.names) ~= "table" then
        record = { dayKey = dayKey, names = {} }
        self.sv.completedPledgesByChar[charKey] = record
    end
    record.names[normKey] = questName
end

local PLEDGE_TURN_IN_MARKERS = {
    "return to",
    "report to",
    "turn in",
    "speak to maj",
    "speak with maj",
    "talk to maj",
    "talk with maj",
    "speak to glirion",
    "speak with glirion",
    "talk to glirion",
    "talk with glirion",
    "speak to urgarlag",
    "speak with urgarlag",
    "talk to urgarlag",
    "talk with urgarlag",
    "return to the undaunted enclave",
}

local QUEST_TURN_IN_MARKERS = {
    "return to",
    "report to",
    "turn in",
}

local function HasTurnInObjectiveText(text, isPledge)
    if type(text) ~= "string" or text == "" then
        return false
    end
    local lower = text:lower()
    local markers = isPledge and PLEDGE_TURN_IN_MARKERS or QUEST_TURN_IN_MARKERS
    for _, marker in ipairs(markers) do
        if lower:find(marker, 1, true) then
            return true
        end
    end
    return false
end

local function IsTurnInOrCompletedStep(questIndex, completedFlag, stepText, overrideText, isPledge)
    if completedFlag then
        return true
    end
    if HasTurnInObjectiveText(overrideText, isPledge) then
        return true
    end

    local stepCount = GetJournalQuestNumSteps(questIndex)
    if stepCount <= 0 then
        return HasTurnInObjectiveText(stepText, isPledge)
    end

    -- Inspect the active (latest revealed) step only so earlier finished steps or narrative prose
    -- mentioning an Undaunted quest giver cannot falsely flag an in-progress quest as turn-in ready.
    local activeStepIndex = stepCount
    local _, _, _, sOverrideText = GetJournalQuestStepInfo(questIndex, activeStepIndex)
    if HasTurnInObjectiveText(sOverrideText, isPledge) then
        return true
    end

    local visibleNonFail = 0
    local visibleComplete = 0
    local condCount = GetJournalQuestNumConditions(questIndex, activeStepIndex)
    for c = 1, condCount do
        local condText, curVal, maxVal, isFail, isComplete, _, isVisible = GetJournalQuestConditionInfo(questIndex, activeStepIndex, c)
        if condText and condText ~= "" and isVisible ~= false then
            if HasTurnInObjectiveText(condText, isPledge) then
                return true
            end
            if not isFail then
                visibleNonFail = visibleNonFail + 1
                local metCount = (type(maxVal) == "number" and maxVal > 0 and (curVal or 0) >= maxVal)
                if isComplete == true or metCount then
                    visibleComplete = visibleComplete + 1
                end
            end
        end
    end

    if visibleNonFail > 0 and visibleComplete == visibleNonFail then
        return true
    end
    return false
end

function KoS:GetDailyPledgesSnapshot()
    local activePledges = {}
    local activeNameMap = {}
    local numQuests = GetNumJournalQuests()

    for q = 1, numQuests do
        local questName, _, activeStepText, _, activeStepOverrideText, completed = GetJournalQuestInfo(q)
        if IsPledgeQuestName(questName) then
            local stepCount = GetJournalQuestNumSteps(q)
            local conditions = {}
            for s = 1, stepCount do
                local condCount = GetJournalQuestNumConditions(q, s)
                for c = 1, condCount do
                    local condText, curVal, maxVal, _, _, _, isVisible = GetJournalQuestConditionInfo(q, s, c)
                    if condText and condText ~= "" and isVisible ~= false then
                        if maxVal and maxVal > 0 then
                            table.insert(conditions, string.format("%s (%d/%d)", condText, curVal or 0, maxVal))
                        else
                            table.insert(conditions, condText)
                        end
                    end
                end
            end

            local isTurnInReady = IsTurnInOrCompletedStep(q, completed, activeStepText, activeStepOverrideText, true)
            local normName = NormalizePledgeKey(questName)
            if normName ~= "" then
                activeNameMap[normName] = true
            end

            local giverKey = ClassifyPledgeGiver(questName, (activeStepText or "") .. " " .. (activeStepOverrideText or ""))
            table.insert(activePledges, {
                index = q,
                name = questName,
                completed = completed,
                isTurnInReady = isTurnInReady,
                stepText = activeStepText or "",
                summary = (#conditions > 0) and table.concat(conditions, " | ") or (activeStepText or "Active Pledge"),
                giverKey = giverKey,
            })
        end
    end

    local completedMap, allCompletedToday = self:GetCompletedPledgesToday()
    local completedToday = {}
    for _, rawName in ipairs(allCompletedToday) do
        local normName = NormalizePledgeKey(rawName)
        if not activeNameMap[normName] then
            table.insert(completedToday, rawName)
        end
    end

    local undauntedRank = 0
    do
        local numTypes = GetNumSkillTypes()
        local foundUndaunted = false
        for st = 1, numTypes do
            local numLines = GetNumSkillLines(st)
            for sl = 1, numLines do
                local lineName, rank = GetSkillLineInfo(st, sl)
                if lineName and lineName:lower():find("undaunted", 1, true) then
                    undauntedRank = rank or 0
                    foundUndaunted = true
                    break
                end
            end
            if foundUndaunted then
                break
            end
        end
    end

    return {
        pledges = activePledges,
        completedToday = completedToday,
        completedMap = completedMap,
        undauntedRank = undauntedRank,
    }
end

function KoS:PortToUndauntedEnclave()
    local shrineName, zoneName = GetAllianceClosestWayshrine("writs")
    if shrineName and self.FindFastTravelNodeByName then
        local nodeIndex, actualName = self:FindFastTravelNodeByName(shrineName, true)
        if not nodeIndex then
            self:GetFastTravelNodesCache(true)
            nodeIndex, actualName = self:FindFastTravelNodeByName(shrineName, true)
        end
        if nodeIndex then
            ChatMsg(string.format("Porting to Undaunted Enclave via |cE9B824%s|r (%s)...", actualName or shrineName, zoneName or "Capital"))
            FastTravelToNode(nodeIndex)
            self:CloseWindowAfterTeleport()
            return true
        end
    end

    if zoneName and self.FindOnlineTargetForZone then
        local target = self:FindOnlineTargetForZone(zoneName)
        if target then
            ChatMsg(string.format("Enclave wayshrine locked—porting to |c00FFAA%s|r via |cE9B824%s|r...", zoneName, target.displayName))
            self:PortToPlayer(target)
            return true
        end
    end

    ChatMsg("Opening |cE9B824Zone Ports|r so you can travel to an Undaunted Enclave city.")
    self:SelectTab("zoneports")
    if self.panels.zoneports and self.panels.zoneports.searchBox then
        self.panels.zoneports.searchBox:SetText(zoneName or "Mournhold")
    end
    return false
end


local function NormalizeDungeonMatchText(text)
    if not text or text == "" then return "" end
    local s = text:lower()
    s = s:gsub("^pledge:%s*", "")
    s = s:gsub("^veteran%s+", "")
    s = s:gsub("^normal%s+", "")
    s = s:gsub("^the%s+", "")
    s = s:gsub("%s+", " ")
    s = s:gsub("^%s+", ""):gsub("%s+$", "")
    return s
end

local function GetRomanNumeralSuffix(s)
    if s:match("%s+ii$") then return 2 end
    if s:match("%s+i$") then return 1 end
    return nil
end

local function GetLocationZoneNameNorm(location)
    local zoneId = GetActivityZoneId(location:GetId())
    if zoneId and zoneId > 0 then
        local zName = GetZoneNameById(zoneId)
        if zName and zName ~= "" then
            return NormalizeDungeonMatchText(zName)
        end
    end
    return ""
end

local function IsBaseMatchOfVersionedDungeon(query, target)
    if #query < 4 or #target <= #query then return false end
    if target:sub(1, #query) ~= query then return false end
    local rest = target:sub(#query + 1)
    return rest == " i" or rest == " ii"
end

local function DoesQueryMatchCandidate(q, target)
    if q == "" or target == "" or #q < 4 then
        return false, false
    end

    if target == q then
        return true, true
    end

    local qSuffix = GetRomanNumeralSuffix(q)
    local tSuffix = GetRomanNumeralSuffix(target)
    if (qSuffix == 1 and tSuffix == 2) or (qSuffix == 2 and tSuffix == 1) then
        return false, false
    end

    -- Match unnumbered base name (e.g. "Spindleclutch") against "Spindleclutch I/II"
    -- without letting overland zones (e.g. "Imperial City") match "Imperial City Prison".
    if not qSuffix and IsBaseMatchOfVersionedDungeon(q, target) then
        return true, false
    end

    -- Allow full dungeon name contained inside a longer quest/pledge title with word boundaries.
    if #target >= 4 and #q > #target then
        local startIdx, endIdx = q:find(target, 1, true)
        if startIdx then
            local beforeOk = (startIdx == 1) or (q:sub(startIdx - 1, startIdx - 1):match("[%s:%-%(]") ~= nil)
            local afterOk = (endIdx == #q) or (q:sub(endIdx + 1, endIdx + 1):match("[%s:%-%)%.,]") ~= nil)
            if beforeOk and afterOk then
                return true, false
            end
        end
    end

    return false, false
end

local function DoesQueryMatchLocation(rawQuery, location)
    local q = NormalizeDungeonMatchText(rawQuery)
    if q == "" or #q < 4 then
        return false, false
    end

    local locRaw = NormalizeDungeonMatchText(location:GetRawName())
    local locZone = GetLocationZoneNameNorm(location)

    local matchedRaw, exactRaw = DoesQueryMatchCandidate(q, locRaw)
    local matchedZone, exactZone = DoesQueryMatchCandidate(q, locZone)

    if exactRaw or exactZone then
        return true, true
    end
    if matchedRaw or matchedZone then
        return true, false
    end
    return false, false
end

function KoS:GetQueueDifficulty()
    local diff = self.sv and self.sv.queueDifficulty
    if diff == "vet" or diff == "both" then
        return diff
    end
    return "normal"
end

function KoS:GetQueueDifficultyLabel()
    local diff = self:GetQueueDifficulty()
    if diff == "vet" then return "Veteran" end
    if diff == "both" then return "Both (N+V)" end
    return "Normal"
end

function KoS:GetQueueActivityType()
    if self:GetQueueDifficulty() == "vet" then
        return LFG_ACTIVITY_MASTER_DUNGEON
    end
    return LFG_ACTIVITY_DUNGEON
end

function KoS:ToggleQueueDifficulty()
    local cur = self:GetQueueDifficulty()
    local nextDiff = (cur == "normal") and "vet" or ((cur == "vet") and "both" or "normal")
    if self.sv then
        self.sv.queueDifficulty = nextDiff
    end
    self:SyncQueueButtons()
    if nextDiff == "both" then
        ChatMsg("Dungeon queue mode set to |c5BB988Both (Normal + Veteran)|r — queues whichever pops first for pledges & Dungeon SP (Random Daily uses Normal).")
    else
        ChatMsg(string.format("Dungeon queue mode set to |cE9B824%s|r.", self:GetQueueDifficultyLabel()))
    end
end

function KoS:IsRandomDailyRewardAvailable(activityType)
    return IsActivityEligibleForDailyReward(activityType)
end

function KoS:FindRandomDungeonSetLocation(activityType)
    ZO_ACTIVITY_FINDER_ROOT_MANAGER:UpdateLocationData()
    local locations = ZO_ACTIVITY_FINDER_ROOT_MANAGER:GetLocationsData(activityType)
    if not locations then
        return nil
    end

    local firstSet = nil
    for _, location in ipairs(locations) do
        if location:GetEntryType() == ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SET then
            if not firstSet then
                firstSet = location
            end
            local rawName = location:GetRawName()
            if rawName and rawName:lower():find("random", 1, true) then
                return location
            end
        end
    end
    return firstSet
end

local function MatchQueryAgainstLocations(rawQuery, locations)
    local exactUnlocked, exactLocked = {}, {}
    local fuzzyUnlocked, fuzzyLocked = {}, {}
    if not locations or not rawQuery or rawQuery == "" then
        return exactUnlocked, exactLocked
    end

    for _, location in ipairs(locations) do
        if location:GetEntryType() == ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SPECIFIC then
            local isMatch, isExact = DoesQueryMatchLocation(rawQuery, location)
            if isMatch then
                if isExact then
                    if location:IsLocked() then
                        table.insert(exactLocked, location)
                    else
                        table.insert(exactUnlocked, location)
                    end
                else
                    if location:IsLocked() then
                        table.insert(fuzzyLocked, location)
                    else
                        table.insert(fuzzyUnlocked, location)
                    end
                end
            end
        end
    end

    if #exactUnlocked > 0 or #exactLocked > 0 then
        return exactUnlocked, exactLocked
    end
    return fuzzyUnlocked, fuzzyLocked
end

function KoS:MatchDungeonLocationsForNames(nameList, activityType)
    ZO_ACTIVITY_FINDER_ROOT_MANAGER:UpdateLocationData()
    local locations = ZO_ACTIVITY_FINDER_ROOT_MANAGER:GetLocationsData(activityType)
    local matched = {}
    local lockedMatches = {}
    local seenIds = {}
    local seenLockedIds = {}
    if not locations then
        return matched, lockedMatches
    end

    for _, rawQuery in ipairs(nameList) do
        local uList, lList = MatchQueryAgainstLocations(rawQuery, locations)
        for _, loc in ipairs(uList) do
            local id = loc:GetId()
            if not seenIds[id] then
                seenIds[id] = true
                table.insert(matched, loc)
            end
        end
        for _, loc in ipairs(lList) do
            local id = loc:GetId()
            if not seenLockedIds[id] then
                seenLockedIds[id] = true
                table.insert(lockedMatches, loc)
            end
        end
    end

    return matched, lockedMatches
end

local function FormatQueueErrorResult(result)
    local reason = GetString("SI_ACTIVITYQUEUERESULT", result)
    if reason and reason ~= "" then
        return reason
    end
    return string.format("Activity Finder rejected queue (code %s)", tostring(result))
end

local function FormatLockedSummary(lockedMatches)
    local parts = {}
    for _, loc in ipairs(lockedMatches) do
        local lockReason = loc:GetLockReasonText()
        if lockReason and lockReason ~= "" then
            table.insert(parts, string.format("%s (%s)", loc:GetRawName(), lockReason))
        else
            table.insert(parts, loc:GetRawName())
        end
    end
    return table.concat(parts, "; ")
end

function KoS:QueueSpecificLocations(locations, label)
    if IsCurrentlySearchingForGroup() then
        ChatMsg("Already in the Activity Finder queue. Click |cFF8866Cancel|r first to change your queue.")
        self:RefreshQueueStatus()
        return false
    end

    if not locations or #locations == 0 then
        return false
    end

    local validLocations = {}
    local seenIds = {}
    for _, location in ipairs(locations) do
        if location:GetEntryType() == ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SPECIFIC and not location:IsLocked() then
            local id = location:GetId()
            if not seenIds[id] then
                seenIds[id] = true
                table.insert(validLocations, location)
            end
        end
    end

    if #validLocations == 0 then
        ChatMsg(string.format("|cFFAA66%s:|r No unlocked specific dungeons available to queue.", label))
        return false
    end

    -- Capture & verify the player's active LFG role before submitting the search
    local roleBefore = GetSelectedLFGRole()
    local roleTextBefore = self:GetMyCurrentRoleLabel(roleBefore)
    if IsUnitGrouped("player") and CanUpdateSelectedLFGRole() then
        local isDps, isHealer, isTank = GetGroupMemberRoles("player")
        local groupRole = isTank and LFG_ROLE_TANK or (isHealer and LFG_ROLE_HEAL or (isDps and LFG_ROLE_DPS or nil))
        if groupRole and roleBefore ~= groupRole then
            UpdateSelectedLFGRole(groupRole)
            PREFERRED_ROLES:RefreshRoles()
            ChatMsg(string.format("Synced LFG role to match your Group tab (%s -> %s) before queuing.", roleTextBefore, self:GetMyCurrentRoleLabel(groupRole)))
            roleBefore = GetSelectedLFGRole()
            roleTextBefore = self:GetMyCurrentRoleLabel(roleBefore)
        end
    end

    -- Only replace ESO's live Activity Finder UI checkboxes once the queue succeeds
    ClearActivityFinderSearch()

    local queuedNames = {}
    for _, location in ipairs(validLocations) do
        AddActivityFinderSpecificSearchEntry(location:GetId())
        table.insert(queuedNames, location:GetRawName())
    end

    local result = StartActivityFinderSearch()
    if result == ACTIVITY_QUEUE_RESULT_SUCCESS then
        local roleAfter = GetSelectedLFGRole()
        if roleBefore ~= roleAfter then
            ChatMsg(string.format("|cFF8866Warning:|r ESO changed your LFG role while queuing (%s -> %s)!", roleTextBefore, self:GetMyCurrentRoleLabel(roleAfter)))
        end
        ZO_ACTIVITY_FINDER_ROOT_MANAGER:ClearSelections()
        for _, location in ipairs(validLocations) do
            ZO_ACTIVITY_FINDER_ROOT_MANAGER:SetLocationSelected(location, true)
        end
        local modeText = self:GetQueueDifficultyLabel()
        local summaryNames
        if #queuedNames > 6 then
            local preview = {}
            for i = 1, 5 do
                table.insert(preview, queuedNames[i])
            end
            summaryNames = string.format("%d dungeon(s): %s (+%d more)", #queuedNames, table.concat(preview, ", "), #queuedNames - 5)
        else
            summaryNames = table.concat(queuedNames, ", ")
        end
        self.activeQueueLabel = string.format("%s (%d %s)", label, #queuedNames, modeText)
        self.activeQueueKind = "specific"
        ChatMsg(string.format("Queued |c00FFAA%s (%s)|r as %s: %s", label, modeText, self:GetMyCurrentRoleLabel(GetSelectedLFGRole()), summaryNames))
        self:RefreshQueueStatus()
        return true
    end

    ChatMsg(string.format("|cFF6666Queue failed:|r %s", FormatQueueErrorResult(result)))
    self:RefreshQueueStatus()
    return false
end

function KoS:QueueActivePledges()
    local snap = self:GetDailyPledgesSnapshot()
    if #snap.pledges == 0 then
        if snap.completedToday and #snap.completedToday > 0 then
            ChatMsg("All tracked Undaunted pledges are already completed today!")
        else
            ChatMsg("No active Undaunted pledges found in your journal.")
        end
        return false
    end

    local completedMap = snap.completedMap or {}
    local incompleteNames = {}
    for _, pledge in ipairs(snap.pledges) do
        local normName = NormalizePledgeKey(pledge.name)
        local alreadyTurnedIn = completedMap[normName] ~= nil
        local isReady = (pledge.isTurnInReady == true) or IsTurnInOrCompletedStep(pledge.index, pledge.completed, pledge.stepText, nil, true)
        if not isReady and not alreadyTurnedIn then
            table.insert(incompleteNames, pledge.name)
        end
    end

    if #incompleteNames == 0 then
        ChatMsg("All active Undaunted pledges are already completed or ready to turn in!")
        return false
    end

    local matched, lockedMatches = {}, {}
    local seenIds, seenLockedIds = {}, {}
    local actTypes = (self:GetQueueDifficulty() == "both")
        and { LFG_ACTIVITY_DUNGEON, LFG_ACTIVITY_MASTER_DUNGEON }
        or { self:GetQueueActivityType() }
    for _, actType in ipairs(actTypes) do
        local uList, lList = self:MatchDungeonLocationsForNames(incompleteNames, actType)
        for _, loc in ipairs(uList) do
            local id = loc:GetId()
            if not seenIds[id] then
                seenIds[id] = true
                table.insert(matched, loc)
            end
        end
        for _, loc in ipairs(lList) do
            local id = loc:GetId()
            if not seenLockedIds[id] then
                seenLockedIds[id] = true
                table.insert(lockedMatches, loc)
            end
        end
    end
    if #matched == 0 then
        if #lockedMatches > 0 then
            ChatMsg(string.format("|cFFAA66Pledge dungeon(s) locked:|r %s", FormatLockedSummary(lockedMatches)))
        else
            ChatMsg("Could not match incomplete pledges to dungeons for the selected difficulty.")
        end
        return false
    end

    return self:QueueSpecificLocations(matched, "Pledges")
end

function KoS:QueueRandomDailyDungeon()
    if IsCurrentlySearchingForGroup() then
        ChatMsg("Already in the Activity Finder queue. Click |cFF8866Cancel|r first to change your queue.")
        self:RefreshQueueStatus()
        return false
    end

    local activityType = self:GetQueueActivityType()
    local isBothMode = (self:GetQueueDifficulty() == "both")
    local modeText = (self:GetQueueDifficulty() == "vet") and "Veteran" or "Normal"
    if isBothMode then
        ChatMsg("Random Daily uses |cEAE4D8Normal|r in Both (N+V) mode — ESO only allows one random difficulty per queue.")
    end
    local randomLoc = self:FindRandomDungeonSetLocation(activityType)

    if not randomLoc then
        ChatMsg(string.format("|cFF6666Queue failed:|r Could not find Random %s Dungeon entry in Activity Finder.", modeText))
        return false
    end

    if randomLoc:IsLocked() then
        local lockReason = randomLoc:GetLockReasonText()
        ChatMsg(string.format("|cFFAA66Random %s Dungeon locked:|r %s", modeText, (lockReason and lockReason ~= "") and lockReason or "Requirements not met."))
        return false
    end

    local roleBefore = GetSelectedLFGRole()
    local roleTextBefore = self:GetMyCurrentRoleLabel(roleBefore)
    if IsUnitGrouped("player") and CanUpdateSelectedLFGRole() then
        local isDps, isHealer, isTank = GetGroupMemberRoles("player")
        local groupRole = isTank and LFG_ROLE_TANK or (isHealer and LFG_ROLE_HEAL or (isDps and LFG_ROLE_DPS or nil))
        if groupRole and roleBefore ~= groupRole then
            UpdateSelectedLFGRole(groupRole)
            PREFERRED_ROLES:RefreshRoles()
            ChatMsg(string.format("Synced LFG role to match your Group tab (%s -> %s) before queuing.", roleTextBefore, self:GetMyCurrentRoleLabel(groupRole)))
            roleBefore = GetSelectedLFGRole()
            roleTextBefore = self:GetMyCurrentRoleLabel(roleBefore)
        end
    end

    local rewardReady = self:IsRandomDailyRewardAvailable(activityType)
    ZO_ACTIVITY_FINDER_ROOT_MANAGER:ClearSelections()
    ZO_ACTIVITY_FINDER_ROOT_MANAGER:SetLocationSelected(randomLoc, true)
    ClearActivityFinderSearch()
    randomLoc:AddActivitySearchEntry()

    local result = StartActivityFinderSearch()
    if result == ACTIVITY_QUEUE_RESULT_SUCCESS then
        local roleAfter = GetSelectedLFGRole()
        if roleBefore ~= roleAfter then
            ChatMsg(string.format("|cFF8866Warning:|r ESO changed your LFG role while queuing (%s -> %s)!", roleTextBefore, self:GetMyCurrentRoleLabel(roleAfter)))
        end
        local rewardNote = rewardReady and "bonus XP & Transmute unclaimed" or "daily bonus already claimed"
        self.activeQueueLabel = string.format("Random %s", modeText)
        self.activeQueueKind = "random"
        ChatMsg(string.format("Queued |c00FFAA%s Random Dungeon|r as %s (%s).", modeText, self:GetMyCurrentRoleLabel(GetSelectedLFGRole()), rewardNote))
        self:RefreshQueueStatus()
        return true
    end

    ChatMsg(string.format("|cFF6666Random %s queue failed:|r %s", modeText, FormatQueueErrorResult(result)))
    self:RefreshQueueStatus()
    return false
end

local function BuildDungeonLookupByZone(locations)
    local byZoneId = {}
    local byNormName = {}
    for _, loc in ipairs(locations) do
        if loc:GetEntryType() == ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SPECIFIC then
            local id = loc:GetId()
            local zoneId = GetActivityZoneId(id)
            if zoneId and zoneId > 0 then
                byZoneId[zoneId] = byZoneId[zoneId] or {}
                table.insert(byZoneId[zoneId], loc)
                local zName = GetZoneNameById(zoneId)
                if zName and zName ~= "" then
                    local zNorm = NormalizeDungeonMatchText(zName)
                    if zNorm ~= "" then
                        byNormName[zNorm] = byNormName[zNorm] or {}
                        table.insert(byNormName[zNorm], loc)
                    end
                end
            end
            local rawNorm = NormalizeDungeonMatchText(loc:GetRawName())
            if rawNorm ~= "" then
                byNormName[rawNorm] = byNormName[rawNorm] or {}
                table.insert(byNormName[rawNorm], loc)
            end
        end
    end
    return byZoneId, byNormName
end

local function MarkLocationsDone(doneIds, matchedList)
    if not matchedList then return false end
    local markedAny = false
    for _, loc in ipairs(matchedList) do
        local id = loc:GetId()
        if not doneIds[id] then
            doneIds[id] = true
            markedAny = true
        end
    end
    return markedAny
end

-- Direct lookup of verified ESO dungeon Skill Point quest IDs -> activity zoneId.
-- Checked first via GetCompletedQuestInfo(questId) to bypass overland entrance zone mismatches.
-- Only verified numeric IDs should be added here (zero guessed IDs).
local DUNGEON_SP_QUEST_BY_ZONE_ID = {
}

-- Verified exact dungeon Skill Point quest titles -> normalized dungeon name.
-- Matched directly against GetCompletedQuestInfo(questId) (independent of overland qZoneIndex).
-- Covers all 58 verified 4-player group dungeons (24 base-game + 34 DLC through Feast of Shadows).
local DUNGEON_SP_QUEST_BY_TITLE = {
    -- Base Game (24 / 24 verified)
    ["banishing the banished"]        = "the banished cells i",
    ["the plan"]                      = "the banished cells ii",
    ["ancient remains"]               = "elden hollow i",
    ["consuming darkness"]            = "elden hollow ii",
    ["razor's edge"]                  = "city of ash i",
    ["return to ash"]                 = "city of ash ii",
    ["eye of the storm"]              = "tempest island",
    ["knowledge gained"]              = "selene's web",
    ["deadly whispers"]               = "spindleclutch i",
    ["blood relations"]               = "spindleclutch ii",
    ["deception in the dark"]         = "wayrest sewers i",
    ["no second chances"]             = "wayrest sewers ii",
    ["lover's torment"]               = "crypt of hearts i",
    ["edge of darkness"]              = "crypt of hearts ii",
    ["blood and sand"]                = "volenfell",
    ["jumping ship"]                  = "blackheart haven",
    ["kings of the grotto"]           = "fungal grotto i",
    ["lighting the shadows"]          = "fungal grotto ii",
    ["mine all mine"]                 = "darkshade caverns i",
    ["what was lost"]                 = "darkshade caverns ii",
    ["force of nature"]               = "arx corinium",
    ["nobles' rest"]                  = "direfrost keep",
    ["fires of battle"]               = "blessed crucible",
    ["mind of madness"]               = "vaults of madness",
    -- Imperial City (2 / 2)
    ["summary execution"]             = "imperial city prison",
    ["planemeld obverse"]             = "white-gold tower",
    -- Shadows of the Hist (2 / 2)
    ["silk and shadow"]               = "cradle of shadows",
    ["sap and stone"]                 = "ruins of mazzatun",
    -- Horns of the Reach (2 / 2)
    ["blood for blood"]               = "bloodroot forge",
    ["falkreath's demise"]            = "falkreath hold",
    -- Dragon Bones (2 / 2)
    ["casting the bones"]             = "fang lair",
    ["plans of pestilence"]           = "scalecaller peak",
    -- Wolfhunter (2 / 2)
    ["the great hunt"]                = "march of sacrifices",
    ["moonlight ascent"]              = "moon hunter keep",
    -- Wrathstone (2 / 2)
    ["the guiding light"]             = "depths of malatar",
    ["lock and keystone"]             = "frostvault",
    -- Scalebreaker (2 / 2)
    ["the azure blight"]              = "lair of maarselok",
    ["the sanguine successor"]        = "moongrave fane",
    -- Harrowstorm (2 / 2)
    ["the frozen isle"]               = "icereach",
    ["unhallowed grave"]              = "unhallowed grave",
    -- Stonethorn (2 / 2)
    ["method and madness"]            = "stone garden",
    ["blood of the past"]             = "castle thorn",
    -- Flames of Ambition (2 / 2)
    ["burning secrets"]               = "black drake villa",
    ["into the deep"]                 = "the cauldron",
    -- Waking Flame (2 / 2)
    ["a rose of many thorns"]         = "red petal bastion",
    ["quaking dread"]                 = "the dread cellar",
    -- Ascending Tide (2 / 2)
    ["an order gone awry"]            = "coral aerie",
    ["wright of passage"]             = "shipwright's regret",
    -- Lost Depths (2 / 2)
    ["the stonelore defense"]         = "earthen root enclave",
    ["haunted depths"]                = "graven deep",
    -- Scribes of Fate (2 / 2)
    ["unstuck from time"]             = "bal sunnar",
    ["a war of scribes"]              = "scrivener's hall",
    -- Scions of Ithelia (2 / 2)
    ["victory through strife"]        = "oathsworn pit",
    ["the forgotten vault"]           = "bedlam veil",
    -- Fallen Banners (2 / 2)
    ["undying requiem"]               = "exiled redoubt",
    ["upstart emperor"]               = "lep seclusa",
    -- Feast of Shadows (2 / 2)
    ["unearthed and unexplored"]      = "naj-caldeesh",
    ["deadly armaments"]              = "black gem foundry",
}

local function BuildCompletedDungeonSet(locations)
    local byZoneId, byNormName = BuildDungeonLookupByZone(locations)
    local doneIds = {}
    local totalScanned = 0
    local sampleMatches = {}

    -- Pass 1: Direct zoneId -> questId lookup via GetCompletedQuestInfo(questId)
    for zoneId, questIds in pairs(DUNGEON_SP_QUEST_BY_ZONE_ID) do
        local matchedLocs = byZoneId[zoneId]
        if matchedLocs and type(questIds) == "table" then
            for _, qId in ipairs(questIds) do
                local qName = GetCompletedQuestInfo(qId)
                if qName and qName ~= "" then
                    if MarkLocationsDone(doneIds, matchedLocs) and #sampleMatches < 3 then
                        table.insert(sampleMatches, string.format("%s -> %s", qName, matchedLocs[1]:GetRawName()))
                    end
                    break
                end
            end
        end
    end

    -- Pass 2: Exact quest-title lookup via GetCompletedQuestInfo(questId) + safe zone fallbacks
    local questId = GetNextCompletedQuestId()
    while questId do
        totalScanned = totalScanned + 1
        local qName = GetCompletedQuestInfo(questId)
        if qName and qName ~= "" and not IsPledgeQuestName(qName) then
            local matchedLocs = nil
            local titleKey = qName:lower():gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
            local targetDungeon = DUNGEON_SP_QUEST_BY_TITLE[titleKey]
            if targetDungeon then
                local normTarget = NormalizeDungeonMatchText(targetDungeon)
                if byNormName[normTarget] then
                    matchedLocs = byNormName[normTarget]
                end
            end

            if not matchedLocs then
                local qZoneName, qObjectiveName, qZoneIndex = GetCompletedQuestLocationInfo(questId)

                if qZoneIndex and qZoneIndex > 0 then
                    local zId = GetZoneId(qZoneIndex)
                    if zId and zId > 0 and byZoneId[zId] then
                        matchedLocs = byZoneId[zId]
                    end
                end

                if not matchedLocs and qZoneName and qZoneName ~= "" then
                    local zNorm = NormalizeDungeonMatchText(qZoneName)
                    if byNormName[zNorm] then
                        matchedLocs = byNormName[zNorm]
                    end
                end

                if not matchedLocs and qObjectiveName and qObjectiveName ~= "" then
                    local oNorm = NormalizeDungeonMatchText(qObjectiveName)
                    if byNormName[oNorm] then
                        matchedLocs = byNormName[oNorm]
                    end
                end
            end

            if matchedLocs and MarkLocationsDone(doneIds, matchedLocs) and #sampleMatches < 3 then
                table.insert(sampleMatches, string.format("%s -> %s", qName, matchedLocs[1]:GetRawName()))
            end
        end
        questId = GetNextCompletedQuestId(questId)
    end

    return doneIds, totalScanned, sampleMatches
end

local function BuildTurnInDungeonSet(locations)
    local turnInIds = {}
    local numQuests = GetNumJournalQuests()

    for q = 1, numQuests do
        local questName, _, activeStepText, _, activeStepOverrideText, completed = GetJournalQuestInfo(q)
        local questZone = GetJournalQuestLocationInfo(q)
        if questName and questName ~= "" and not IsPledgeQuestName(questName) and IsTurnInOrCompletedStep(q, completed, activeStepText, activeStepOverrideText, false) then
            local u, l = MatchQueryAgainstLocations(questZone, locations)
            if #u == 0 and #l == 0 then
                u, l = MatchQueryAgainstLocations(questName, locations)
            end
            for _, loc in ipairs(u) do
                turnInIds[loc:GetId()] = true
            end
            for _, loc in ipairs(l) do
                turnInIds[loc:GetId()] = true
            end
        end
    end

    return turnInIds
end

local function CollectUndoneQuestDungeons(locations)
    local doneIds, completedScanned, sampleMatches = BuildCompletedDungeonSet(locations)
    local turnInIds = BuildTurnInDungeonSet(locations)
    local todoUnlocked = {}
    local todoLocked = {}
    local doneCount = 0
    local turnInCount = 0

    for _, loc in ipairs(locations) do
        if loc:GetEntryType() == ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SPECIFIC then
            local id = loc:GetId()
            if doneIds[id] then
                doneCount = doneCount + 1
            elseif turnInIds[id] then
                turnInCount = turnInCount + 1
            elseif loc:IsLocked() then
                table.insert(todoLocked, loc)
            else
                table.insert(todoUnlocked, loc)
            end
        end
    end

    return todoUnlocked, todoLocked, doneCount, turnInCount, completedScanned, sampleMatches
end

function KoS:QueueDungeonQuestsAndSkillPoints()
    ZO_ACTIVITY_FINDER_ROOT_MANAGER:UpdateLocationData()
    local actTypes = (self:GetQueueDifficulty() == "both")
        and { LFG_ACTIVITY_DUNGEON, LFG_ACTIVITY_MASTER_DUNGEON }
        or { self:GetQueueActivityType() }
    local todoUnlocked, todoLocked = {}, {}
    local seenIds, seenLockedIds = {}, {}
    local doneCount, turnInCount, loadedAny = 0, 0, false
    for idx, actType in ipairs(actTypes) do
        local locations = ZO_ACTIVITY_FINDER_ROOT_MANAGER:GetLocationsData(actType)
        if locations then
            loadedAny = true
            local uList, lList, dCnt, tCnt = CollectUndoneQuestDungeons(locations)
            if idx == 1 then
                doneCount = dCnt
                turnInCount = tCnt
            end
            for _, loc in ipairs(uList) do
                local id = loc:GetId()
                if not seenIds[id] then
                    seenIds[id] = true
                    table.insert(todoUnlocked, loc)
                end
            end
            for _, loc in ipairs(lList) do
                local id = loc:GetId()
                if not seenLockedIds[id] then
                    seenLockedIds[id] = true
                    table.insert(todoLocked, loc)
                end
            end
        end
    end
    if not loadedAny then
        ChatMsg("Activity Finder dungeon list is not ready yet. Try again in a moment.")
        return false
    end

    if #todoUnlocked == 0 then
        if #todoLocked > 0 then
            ChatMsg(string.format(
                "|cFFAA66All undone dungeon quest(s) are locked (%d done, %d turn-in ready):|r %s",
                doneCount, turnInCount, FormatLockedSummary(todoLocked)
            ))
        elseif turnInCount > 0 then
            ChatMsg(string.format("All remaining dungeon quest(s) (%d) are ready to turn in!", turnInCount))
        else
            ChatMsg(string.format("All %d dungeon Skill Point quests are already completed on this character!", doneCount))
        end
        return false
    end

    local queuedNames = {}
    local maxShown = 8
    for i = 1, math.min(#todoUnlocked, maxShown) do
        local loc = todoUnlocked[i]
        queuedNames[#queuedNames + 1] = (loc.GetRawName and loc:GetRawName()) or ("Dungeon " .. tostring(loc:GetId()))
    end
    local suffix = (#todoUnlocked > maxShown) and string.format(" (+%d more)", #todoUnlocked - maxShown) or ""
    ChatMsg(string.format("Quests / SP queued %d dungeon(s): %s%s.", #todoUnlocked, table.concat(queuedNames, ", "), suffix))

    return self:QueueSpecificLocations(todoUnlocked, "Quests / SP")
end

local function FormatShortBattlegroundName(rawName)
    if not rawName or rawName == "" then return "Battleground" end
    return rawName
end

function KoS:PrintQueueDiagnostics()
    local activityType = self:GetQueueActivityType()
    local modeText = self:GetQueueDifficultyLabel()
    local status = GetActivityFinderStatus()
    local searching = IsCurrentlySearchingForGroup()
    local randomLoc = self:FindRandomDungeonSetLocation(activityType)
    local allLocs = ZO_ACTIVITY_FINDER_ROOT_MANAGER:GetLocationsData(activityType)
    local setCount, specCount = 0, 0
    local selectedNames = {}
    if allLocs then
        for _, loc in ipairs(allLocs) do
            if loc:GetEntryType() == ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SET then
                setCount = setCount + 1
            else
                specCount = specCount + 1
            end
            if loc:IsSelected() then
                table.insert(selectedNames, loc:GetRawName())
            end
        end
    end
    local rInfo = "none"
    if randomLoc then
        rInfo = string.format("%s (locked=%s%s)",
            randomLoc:GetRawName(),
            tostring(randomLoc:IsLocked()),
            randomLoc:IsLocked() and (", reason=" .. tostring(randomLoc:GetLockReasonText())) or ""
        )
    end
    local spSummary = "none"
    if allLocs then
        local todoU, todoL, doneC, turnInC, scannedC, samples = CollectUndoneQuestDungeons(allLocs)
        local sampleText = (#samples > 0) and table.concat(samples, "; ") or "none"
        spSummary = string.format("scanned=%d, done=%d, turnIn=%d, todo=%d, lockedTodo=%d, sample=[%s]",
            scannedC, doneC, turnInC, #todoU, #todoL, sampleText
        )
    end
    local bgSummary = "none"
    local bgEntries = self:GetBattlegroundLocations()
    if #bgEntries > 0 then
        local bgParts = {}
        for _, b in ipairs(bgEntries) do
            table.insert(bgParts, string.format("%s[id=%s,t=%s,a=%s,s=%s,l=%s]",
                FormatShortBattlegroundName(b.name),
                tostring(b.location:GetId()),
                tostring(b.location:GetEntryType()),
                tostring(b.activityType),
                tostring(b.location:IsSelected()),
                tostring(b.location:IsLocked())
            ))
        end
        bgSummary = table.concat(bgParts, "; ")
    end
    local _, pdDoneCount, pdTotalCount = self:GetFilteredPublicDungeons()
    local pdAutoCount = self.publicDungeonAutoCount or 0
    local gDps, gHeal, gTank = GetGroupMemberRoles("player")
    local groupRoleStr = gTank and "tank" or (gHeal and "healer" or (gDps and "dps" or "none"))
    ChatMsg(string.format(
        "|cE9B824Queue Diag:|r mode=%s, searching=%s, status=%s, role=%s, groupRole=%s, sets=%d, dungeons=%d, selected=%d, random=%s, sp=%s, pd=%d/%d(auto=%d), bg=[%s]",
        modeText,
        tostring(searching),
        tostring(status),
        tostring(GetSelectedLFGRole()),
        groupRoleStr,
        setCount,
        specCount,
        #selectedNames,
        rInfo,
        spSummary,
        pdDoneCount,
        pdTotalCount,
        pdAutoCount,
        bgSummary
    ))
end

function KoS:GetBattlegroundActivityTypesForLevel()
    if GetUnitLevel("player") < 50 then
        return { LFG_ACTIVITY_BATTLE_GROUND_LOW_LEVEL }
    end
    return {
        LFG_ACTIVITY_BATTLE_GROUND_NON_CHAMPION,
        LFG_ACTIVITY_BATTLE_GROUND_CHAMPION,
    }
end

local function GetBattlegroundSortOrder(rawName)
    local lower = tostring(rawName or ""):lower()
    if lower:find("4 vs 4", 1, true) and lower:find("solo", 1, true) then return 1 end
    if lower:find("4 vs 4", 1, true) and lower:find("group", 1, true) then return 2 end
    if lower:find("big team", 1, true) and lower:find("solo", 1, true) then return 3 end
    if lower:find("big team", 1, true) and lower:find("group", 1, true) then return 4 end
    return 10
end

local function IsBattlegroundEntryVisibleInFinder(loc, rawName)
    if not loc then return false end
    if type(loc.IsVisible) == "function" and loc:IsVisible() == false then
        return false
    end
    if type(loc.IsHidden) == "function" and loc:IsHidden() == true then
        return false
    end
    if type(loc.IsLockedByEvent) == "function" and loc:IsLockedByEvent() == true then
        return false
    end
    if type(loc.IsLockedByTime) == "function" and loc:IsLockedByTime() == true then
        return false
    end

    local lower = tostring(rawName or ""):lower()
    local isSpotlight = (lower:find("spotlight", 1, true) ~= nil)
    if isSpotlight then
        local isLocked = (type(loc.IsLocked) == "function") and (loc:IsLocked() == true) or false
        local isActive = (type(loc.IsActive) ~= "function") or (loc:IsActive() ~= false)
        if isLocked or not isActive then
            return false
        end
    end
    return true
end

function KoS:GetBattlegroundLocations()
    ZO_ACTIVITY_FINDER_ROOT_MANAGER:UpdateLocationData()
    local results = {}
    local seenByName = {}
    for _, actType in ipairs(self:GetBattlegroundActivityTypesForLevel()) do
        local locs = ZO_ACTIVITY_FINDER_ROOT_MANAGER:GetLocationsData(actType)
        if locs then
            for _, loc in ipairs(locs) do
                local eType = loc:GetEntryType()
                if eType == ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SET then
                    local rawName = loc:GetRawName()
                    if IsBattlegroundEntryVisibleInFinder(loc, rawName) then
                        local nameKey = tostring(rawName or ""):lower()
                        local isLocked = (type(loc.IsLocked) == "function") and (loc:IsLocked() == true) or false
                        local existingIdx = seenByName[nameKey]
                        if not existingIdx then
                            seenByName[nameKey] = #results + 1
                            table.insert(results, { location = loc, activityType = actType, entryType = eType, name = rawName, isLocked = isLocked })
                        elseif results[existingIdx].isLocked and not isLocked then
                            results[existingIdx] = { location = loc, activityType = actType, entryType = eType, name = rawName, isLocked = isLocked }
                        end
                    end
                end
            end
        end
    end
    table.sort(results, function(a, b)
        local oa = GetBattlegroundSortOrder(a.name)
        local ob = GetBattlegroundSortOrder(b.name)
        if oa ~= ob then return oa < ob end
        return tostring(a.name or "") < tostring(b.name or "")
    end)
    return results
end

function KoS:GetSelectedBattlegroundEntry()
    local entries = self:GetBattlegroundLocations()
    if #entries == 0 then
        return nil, entries
    end

    local savedName = self.sv and self.sv.bgQueueName
    if savedName and savedName ~= "" then
        for _, entry in ipairs(entries) do
            if entry.name == savedName then
                return entry, entries
            end
        end
    end

    for _, entry in ipairs(entries) do
        if not entry.location:IsLocked() then
            return entry, entries
        end
    end
    return entries[1], entries
end

function KoS:CloseBattlegroundDropdown()
    local panel = self.panels.pledges
    if not panel then return end
    local menuHidden = (not panel.bgDropdownMenu) or panel.bgDropdownMenu:IsHidden()
    local catcherHidden = (not panel.bgDropdownCatcher) or panel.bgDropdownCatcher:IsHidden()
    if not self.bgDropdownOpen and menuHidden and catcherHidden then
        return
    end
    if panel.bgDropdownMenu then
        panel.bgDropdownMenu:SetHidden(true)
    end
    if panel.bgDropdownCatcher then
        panel.bgDropdownCatcher:SetHidden(true)
    end
    self.bgDropdownOpen = false
    self:SyncBattlegroundDropdownText()
end

function KoS:SyncBattlegroundDropdownText(preSelected, preEntries)
    local panel = self.panels.pledges
    if not panel or not panel.bgDropdownBtn then return nil, preEntries or {} end

    local selected, entries = preSelected, preEntries
    if entries == nil then
        selected, entries = self:GetSelectedBattlegroundEntry()
    end
    if panel.bgDropdownArrow then
        panel.bgDropdownArrow:SetTexture(self.bgDropdownOpen
            and "/esoui/art/buttons/scrollbox_uparrow_up.dds"
            or "/esoui/art/buttons/scrollbox_downarrow_up.dds")
    end
    if #entries == 0 or not selected then
        panel.bgDropdownBtn:SetText("Battlegrounds Loading...")
        return nil, entries
    end

    local shortName = FormatShortBattlegroundName(selected.name)
    if selected.location:IsLocked() then
        panel.bgDropdownBtn:SetText(shortName .. " |c999999(Locked)|r")
    else
        panel.bgDropdownBtn:SetText(shortName)
    end
    return selected, entries
end

function KoS:SelectBattlegroundByName(bgName)
    if not bgName or bgName == "" then return end
    if self.sv then
        self.sv.bgQueueName = bgName
    end
    self:CloseBattlegroundDropdown()
    self:SyncQueueButtons()
end

function KoS:PopulateBattlegroundDropdownMenu()
    local panel = self.panels.pledges
    if not panel or not panel.bgDropdownMenu or not panel.bgDropdownOptions then return nil, {} end

    local selected, entries = self:GetSelectedBattlegroundEntry()
    local maxOpts = #panel.bgDropdownOptions
    local visibleCount = math.min(#entries, maxOpts)
    local rowHeight = 24

    for i = 1, maxOpts do
        local opt = panel.bgDropdownOptions[i]
        local entry = (i <= visibleCount) and entries[i] or nil
        if entry then
            local isLocked = entry.location:IsLocked()
            local isSelected = selected and entry.location:GetId() == selected.location:GetId() and entry.entryType == selected.entryType
            local shortName = FormatShortBattlegroundName(entry.name)
            local prefix = isSelected and "|cE9B824> |r" or "   "
            local suffix = isLocked and " |c6E6A60(Locked)|r" or ""

            opt.bgName = isLocked and nil or entry.name
            opt.isLocked = isLocked
            opt.isSelected = isSelected
            SetActionEnabled(opt.btn, not isLocked)
            opt.label:SetText(prefix .. shortName .. suffix)
            if isLocked then
                opt.label:SetColor(0.45, 0.43, 0.40, 1)
            elseif isSelected then
                opt.label:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
            else
                opt.label:SetColor(KOS_COLORS.text[1], KOS_COLORS.text[2], KOS_COLORS.text[3], 1)
            end
            opt.highlight:SetCenterColor(KOS_COLORS.rowSelect[1], KOS_COLORS.rowSelect[2], KOS_COLORS.rowSelect[3], 1.0)
            opt.highlight:SetHidden(not isSelected)
            opt.btn:SetHidden(false)
        else
            opt.bgName = nil
            opt.isLocked = false
            opt.isSelected = false
            opt.btn:SetHidden(true)
        end
    end

    if visibleCount == 0 then
        local opt = panel.bgDropdownOptions[1]
        if opt then
            opt.bgName = nil
            opt.isLocked = true
            opt.isSelected = false
            SetActionEnabled(opt.btn, false)
            opt.label:SetText("   No Battleground queues found")
            opt.label:SetColor(0.55, 0.53, 0.48, 1)
            opt.highlight:SetHidden(true)
            opt.btn:SetHidden(false)
        end
        panel.bgDropdownMenu:SetHeight(rowHeight + 8)
    else
        panel.bgDropdownMenu:SetHeight((visibleCount * rowHeight) + 8)
    end

    return selected, entries
end

function KoS:ToggleBattlegroundDropdown()
    local panel = self.panels.pledges
    if not panel or not panel.bgDropdownMenu then return end

    if self.bgDropdownOpen then
        self:CloseBattlegroundDropdown()
        return
    end

    local selected, entries = self:PopulateBattlegroundDropdownMenu()
    self.bgDropdownOpen = true
    if panel.bgDropdownCatcher then
        panel.bgDropdownCatcher:SetHidden(false)
    end
    panel.bgDropdownMenu:SetHidden(false)
    self:SyncBattlegroundDropdownText(selected, entries)
end

function KoS:SyncBattlegroundDropdown()
    if self.bgDropdownOpen then
        local selected, entries = self:PopulateBattlegroundDropdownMenu()
        self:SyncBattlegroundDropdownText(selected, entries)
        return selected, entries
    end
    return self:SyncBattlegroundDropdownText()
end

function KoS:QueueSelectedBattleground()
    self:CloseBattlegroundDropdown()
    if IsCurrentlySearchingForGroup() then
        ChatMsg("Already in the Activity Finder queue. Click |cFF8866Cancel|r first to change your queue.")
        self:RefreshQueueStatus()
        return false
    end

    local entry = self:GetSelectedBattlegroundEntry()
    if not entry or not entry.location then
        ChatMsg("|cFF6666Battleground queue failed:|r No Battleground queue options available.")
        return false
    end

    local bgLoc = entry.location
    if bgLoc:IsLocked() then
        local lockReason = bgLoc:GetLockReasonText()
        ChatMsg(string.format("|cFFAA66%s locked:|r %s", entry.name, (lockReason and lockReason ~= "") and lockReason or "Requirements not met."))
        return false
    end

    local rewardReady = IsActivityEligibleForDailyReward(entry.activityType)
    local bgId = bgLoc:GetId()
    local eType = bgLoc:GetEntryType()

    ZO_ACTIVITY_FINDER_ROOT_MANAGER:ClearSelections()
    ZO_ACTIVITY_FINDER_ROOT_MANAGER:SetLocationSelected(bgLoc, true)
    ClearActivityFinderSearch()

    if eType == ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SET then
        AddActivityFinderSetSearchEntry(bgId)
    else
        AddActivityFinderSpecificSearchEntry(bgId)
    end

    local result = StartActivityFinderSearch()
    if result == ACTIVITY_QUEUE_RESULT_SUCCESS then
        local rewardNote = rewardReady and "daily bonus unclaimed" or "daily bonus claimed"
        self.activeQueueLabel = FormatShortBattlegroundName(entry.name)
        self.activeQueueKind = "bg"
        ChatMsg(string.format("Queued |c00FFAA%s|r (%s).", entry.name, rewardNote))
        self:RefreshQueueStatus()
        return true
    end

    ChatMsg(string.format(
        "|cFF6666Battleground queue failed:|r %s (id=%s, type=%s, act=%s, sel=%s)",
        FormatQueueErrorResult(result),
        tostring(bgId),
        tostring(eType),
        tostring(entry.activityType),
        tostring(bgLoc:IsSelected())
    ))
    self:RefreshQueueStatus()
    return false
end

local PUBLIC_DUNGEON_ACH_ALIASES = {
    bad_mans_hallows = { "bad mans" },
    lost_city_na_totambu = { "na totambu" },
    sanguines_demesne = { "sanguines" },
}

local function NormalizeAchText(text)
    local s = text:lower()
    s = s:gsub("'", "")
    s = s:gsub("[^%w]+", " ")
    s = s:gsub("^the%s+", "")
    s = s:gsub("^%s+", ""):gsub("%s+$", "")
    return s
end

local function DoesAchievementMatchPublicDungeon(achTextPadded, pd)
    local pdNorm = NormalizeAchText(pd.name)
    if pdNorm ~= "" and achTextPadded:find(" " .. pdNorm .. " ", 1, true) then
        return true
    end
    local aliases = PUBLIC_DUNGEON_ACH_ALIASES[pd.id]
    if aliases then
        for _, alias in ipairs(aliases) do
            if achTextPadded:find(" " .. alias .. " ", 1, true) then
                return true
            end
        end
    end
    return false
end

function KoS:GetPublicDungeonCharKey()
    local charId = GetCurrentCharacterId()
    if charId ~= "" then
        return charId
    end
    return GetUnitName("player")
end

function KoS:ScanPublicDungeonGroupEvents(force)
    local charKey = self:GetPublicDungeonCharKey()
    self.autoPublicDungeonDone = self.autoPublicDungeonDone or {}
    if not force and not self.publicDungeonScanDirty and self.autoPublicDungeonDone[charKey] then
        return self.autoPublicDungeonDone[charKey]
    end

    local found = {}
    local matchedCount = 0

    local function CheckAchievement(achId)
        if achId == 0 then return end
        if GetAchievementPersistenceLevel(achId) ~= ACHIEVEMENT_PERSISTENCE_CHARACTER then
            return
        end
        local achName, achDesc, _, _, completed = GetAchievementInfo(achId)
        if not completed then return end
        local lowerName = achName:lower()
        if not (lowerName:find("group event", 1, true) or lowerName:find("group challenge", 1, true)) then
            return
        end
        local achTextPadded = " " .. NormalizeAchText(achName .. " " .. achDesc) .. " "
        for _, pd in ipairs(PUBLIC_DUNGEONS) do
            if not found[pd.id] and DoesAchievementMatchPublicDungeon(achTextPadded, pd) then
                found[pd.id] = true
                matchedCount = matchedCount + 1
                break
            end
        end
    end

    local numCategories = GetNumAchievementCategories()
    for catIdx = 1, numCategories do
        local _, numSubCats, numTopAchs = GetAchievementCategoryInfo(catIdx)
        for achIdx = 1, numTopAchs do
            CheckAchievement(GetAchievementId(catIdx, nil, achIdx))
        end
        for subIdx = 1, numSubCats do
            local _, numSubAchs = GetAchievementSubCategoryInfo(catIdx, subIdx)
            for achIdx = 1, numSubAchs do
                CheckAchievement(GetAchievementId(catIdx, subIdx, achIdx))
            end
        end
    end

    self.autoPublicDungeonDone[charKey] = found
    self.publicDungeonAutoCount = matchedCount
    self.publicDungeonScanDirty = false
    return found
end

function KoS:IsPublicDungeonDone(dungeonId, autoMap)
    local charKey = self:GetPublicDungeonCharKey()
    local resolvedAuto = autoMap or (self.autoPublicDungeonDone and self.autoPublicDungeonDone[charKey])
    if resolvedAuto and resolvedAuto[dungeonId] == true then
        return true, "auto"
    end
    if self.sv and self.sv.publicDungeonDone then
        local charTable = self.sv.publicDungeonDone[charKey]
        if charTable and charTable[dungeonId] == true then
            return true, "skillpoint"
        end
    end
    return false, nil
end

function KoS:SetPublicDungeonDone(dungeonId, isDone, silent)
    if not self.sv then return end
    self.sv.publicDungeonDone = self.sv.publicDungeonDone or {}
    local charKey = self:GetPublicDungeonCharKey()
    self.sv.publicDungeonDone[charKey] = self.sv.publicDungeonDone[charKey] or {}
    if isDone then
        self.sv.publicDungeonDone[charKey][dungeonId] = true
    else
        self.sv.publicDungeonDone[charKey][dungeonId] = nil
    end
    if not silent then
        self:RefreshPublicDungeons()
    end
end

function KoS:GetFilteredPublicDungeons(forceScan)
    local autoMap = self:ScanPublicDungeonGroupEvents(forceScan)
    local filter = (self.sv and self.sv.publicDungeonFilter) or "all"
    local remaining = {}
    local completed = {}
    local doneCount = 0
    for _, pd in ipairs(PUBLIC_DUNGEONS) do
        local isDone, source = self:IsPublicDungeonDone(pd.id, autoMap)
        if isDone then
            doneCount = doneCount + 1
            if filter == "all" then
                table.insert(completed, { data = pd, done = true, source = source })
            end
        else
            table.insert(remaining, { data = pd, done = false, source = nil })
        end
    end
    -- Always list remaining dungeons first, with completed entries dimmed at the bottom
    local filtered = {}
    for _, entry in ipairs(remaining) do
        table.insert(filtered, entry)
    end
    for _, entry in ipairs(completed) do
        table.insert(filtered, entry)
    end
    return filtered, doneCount, #PUBLIC_DUNGEONS
end

function KoS:TogglePublicDungeonFilter()
    if not self.sv then return end
    local current = self.sv.publicDungeonFilter or "all"
    self.sv.publicDungeonFilter = (current == "all") and "undone" or "all"
    self.publicDungeonPage = 1
    self:RefreshPublicDungeons()
end

function KoS:PortToPublicDungeon(pd)
    if not pd then return end

    local nodeIndex, shrineName = self:FindClosestWayshrineForZoneOrInstance(pd.zone)
    if not nodeIndex and pd.fallbackZone then
        nodeIndex, shrineName = self:FindClosestWayshrineForZoneOrInstance(pd.fallbackZone)
    end
    if not nodeIndex then
        self:GetFastTravelNodesCache(true)
        nodeIndex, shrineName = self:FindClosestWayshrineForZoneOrInstance(pd.zone)
        if not nodeIndex and pd.fallbackZone then
            nodeIndex, shrineName = self:FindClosestWayshrineForZoneOrInstance(pd.fallbackZone)
        end
    end
    if nodeIndex then
        ChatMsg(string.format("Porting to |cE9B824%s|r for |c00FFAA%s|r (%s)...", shrineName or "Wayshrine", pd.name, pd.zone))
        FastTravelToNode(nodeIndex)
        self:CloseWindowAfterTeleport()
        return true
    end

    local target = self:FindOnlineTargetForZone(pd.zone)
    local searchZone = pd.zone
    if not target and pd.fallbackZone then
        target = self:FindOnlineTargetForZone(pd.fallbackZone)
        searchZone = pd.fallbackZone
    end
    if target then
        ChatMsg(string.format("No unlocked wayshrine in |cE9B824%s|r — porting via |c00FFAA%s|r (%s) for |cE9B824%s|r...", searchZone, target.displayName, target.source, pd.name))
        self:PortToPlayer(target)
        return true
    end

    ChatMsg(string.format("|cFFAA66No unlocked wayshrine or online guildmate found in %s|r for %s.", pd.zone, pd.name))
    return false
end

function KoS:HandleSkillPointsChangedForPublicDungeon(pointsBefore, pointsNow, partialBefore, partialNow)
    if not pointsNow or not pointsBefore or pointsNow <= pointsBefore then return end
    -- Skip full skill points granted by completing a 3rd skyshard (partial counter wraps downward)
    if partialBefore and partialNow and partialNow < partialBefore then return end

    local locNorm = NormalizeDungeonMatchText(GetPlayerLocationName())
    local zoneNorm = NormalizeDungeonMatchText(GetUnitZone("player"))
    if locNorm == "" and zoneNorm == "" then return end

    for _, pd in ipairs(PUBLIC_DUNGEONS) do
        local pdNorm = NormalizeDungeonMatchText(pd.name)
        if pdNorm ~= "" and (locNorm == pdNorm or zoneNorm == pdNorm) then
            if not self:IsPublicDungeonDone(pd.id) then
                self:SetPublicDungeonDone(pd.id, true, false)
                ChatMsg(string.format("Public Dungeon SP tracked: marked |c00FF99%s|r done on this character!", pd.name))
            end
            return
        end
    end
end

function KoS:RefreshPledgeResetLabel(allClaimed)
    local panel = self.panels.pledges
    if not panel or not panel.resetLabel then return end
    if allClaimed == nil then
        allClaimed = self.pledgeAllClaimed == true
    end
    local countdown = FormatPledgeResetCountdown()
    local claimedPrefix = allClaimed and "|c5BB988All Claimed|r  •  " or ""
    if countdown then
        panel.resetLabel:SetText(claimedPrefix .. "|cA39B8BReset in " .. countdown .. "|r")
    else
        panel.resetLabel:SetText(claimedPrefix .. "|cA39B8BResets " .. GetDailyPledgeResetShortLabel() .. "|r")
    end
end

function KoS:ApplyPledgesLayout()
    local panel = self.panels.pledges
    if not panel then return end

    local isPublic = (self.pledgesSubView == "publicsp")
    local pvpExpanded = (not isPublic) and (self.pvpStripExpanded == true)

    if panel.pvpCard then
        panel.pvpCard:SetHidden(isPublic)
        panel.pvpCard:SetHeight(pvpExpanded and 68 or 34)
    end
    if panel.giversCard then
        panel.giversCard:SetHidden(isPublic)
    end
    if panel.trackerCard then
        if isPublic then
            panel.trackerCard:SetHeight(535)
        else
            panel.trackerCard:SetHeight(pvpExpanded and 419 or 453)
        end
    end
    if panel.pledgeList then
        panel.pledgeList:SetHidden(isPublic)
        if not isPublic then
            panel.pledgeList:SetHeight(pvpExpanded and 170 or 204)
        end
    end
    if panel.publicFrame then
        panel.publicFrame:SetHidden(not isPublic)
    end
    if isPublic and panel.emptyLabel then
        panel.emptyLabel:SetHidden(true)
    end
    if panel.pvpToggleBtn then
        panel.pvpToggleBtn:SetText(pvpExpanded and "Hide" or "Show")
    end
    if panel.bgDropdownBtn then
        panel.bgDropdownBtn:SetHidden(not pvpExpanded)
    end
    if panel.queueBgBtn then
        panel.queueBgBtn:SetHidden(not pvpExpanded)
    end
    if panel.activeHeader then
        panel.activeHeader:SetText(isPublic
            and "|cE9B824PUBLIC DUNGEON SKILL POINTS|r"
            or "|cE9B824ACTIVE PLEDGE QUESTS|r")
    end
    if panel.subPledgesBtn then
        StyleActionButton(panel.subPledgesBtn, not isPublic, isPublic)
        if panel.subPledgesBar then panel.subPledgesBar:SetHidden(isPublic) end
    end
    if panel.subPublicBtn then
        StyleActionButton(panel.subPublicBtn, isPublic, not isPublic)
        if panel.subPublicBar then panel.subPublicBar:SetHidden(not isPublic) end
    end
end

function KoS:TogglePvPStrip()
    self:CloseBattlegroundDropdown()
    self.pvpStripExpanded = not (self.pvpStripExpanded == true)
    self:ApplyPledgesLayout()
end

function KoS:SetPledgesSubView(subView)
    self:CloseBattlegroundDropdown()
    self.pledgesSubView = (subView == "publicsp") and "publicsp" or "pledges"
    if self.sv then
        self.sv.pledgesSubViewByChar = self.sv.pledgesSubViewByChar or {}
        self.sv.pledgesSubViewByChar[self:GetPublicDungeonCharKey()] = self.pledgesSubView
    end
    self:ApplyPledgesLayout()

    if self.pledgesSubView == "publicsp" then
        self:RefreshPublicDungeons()
    else
        self:RefreshPledges()
    end
end

function KoS:RefreshDailyGiverTracker(snap)
    local panel = self.panels.pledges
    if not panel or not panel.giverSlots then return end

    local states, allClaimed = BuildDailyGiverTracker(snap)
    self.pledgeAllClaimed = allClaimed

    for idx, info in ipairs(PLEDGE_QUEST_GIVERS) do
        local slot = panel.giverSlots[idx]
        local state = states[info.key]
        if slot and state then
            local activeNames = state.active or {}
            local readyNames = state.activeReady or {}
            local completedNames = state.completed or {}
            local statusText = "Grab Pledge"
            local statusR, statusG, statusB = KOS_COLORS.text[1], KOS_COLORS.text[2], KOS_COLORS.text[3]
            local centerColor = { 0.082, 0.082, 0.098, 0.78 }
            local edgeColor = { KOS_COLORS.borderSoft[1], KOS_COLORS.borderSoft[2], KOS_COLORS.borderSoft[3], 0.40 }
            local tipStatus

            if state.status == "turnin" then
                statusText = (#readyNames > 1) and string.format("Turn In Ready (%d)", #readyNames) or "Turn In Ready"
                statusR, statusG, statusB = 0.357, 0.725, 0.533
                centerColor = { 0.155, 0.140, 0.085, 0.92 }
                edgeColor = { KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.95 }
                tipStatus = "Turn in ready: " .. table.concat(readyNames, ", ")
            elseif state.status == "active" then
                statusText = (#activeNames > 1) and string.format("Active (%d)", #activeNames) or "Active"
                statusR, statusG, statusB = KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3]
                centerColor = { 0.125, 0.115, 0.098, 0.88 }
                edgeColor = { KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.62 }
                tipStatus = "Active pledge: " .. table.concat(activeNames, ", ")
            elseif state.status == "claimed" then
                statusText = "Claimed"
                statusR, statusG, statusB = 0.357, 0.725, 0.533
                centerColor = { 0.074, 0.078, 0.084, 0.78 }
                edgeColor = { 0.36, 0.37, 0.40, 0.48 }
                tipStatus = "Turned in today: " .. table.concat(completedNames, ", ")
            else
                statusText = "Grab Pledge"
                statusR, statusG, statusB = KOS_COLORS.text[1], KOS_COLORS.text[2], KOS_COLORS.text[3]
                centerColor = { 0.082, 0.082, 0.098, 0.78 }
                edgeColor = { KOS_COLORS.borderSoft[1], KOS_COLORS.borderSoft[2], KOS_COLORS.borderSoft[3], 0.40 }
                tipStatus = "No pledge tracked for this giver yet. Visit the Enclave to grab today's pledge."
            end

            if slot.bg then
                slot.bg:SetCenterColor(centerColor[1], centerColor[2], centerColor[3], centerColor[4])
                slot.bg:SetEdgeColor(edgeColor[1], edgeColor[2], edgeColor[3], edgeColor[4])
            end
            if slot.statusLabel then
                slot.statusLabel:SetText(statusText)
                slot.statusLabel:SetColor(statusR, statusG, statusB, 1)
            end

            local tipLines = {
                string.format("|cE9B824%s|r — %s", info.giver, info.focus),
                info.location,
                "",
                tipStatus,
            }
            if #completedNames > 0 and state.status ~= "claimed" and state.status ~= "grab" then
                table.insert(tipLines, "Turned in today: " .. table.concat(completedNames, ", "))
            end
            table.insert(tipLines, "Daily reset: " .. GetDailyPledgeResetLongLabel())
            slot.tooltipText = table.concat(tipLines, "\n")
        end
    end

    self:RefreshPledgeResetLabel(allClaimed)
end

function KoS:PortToNextRemainingPublicDungeon()
    local filtered = self:GetFilteredPublicDungeons()
    local remaining = {}
    for _, entry in ipairs(filtered) do
        if not entry.done then
            table.insert(remaining, entry.data)
        end
    end
    if #remaining == 0 then
        ChatMsg("All public dungeon Skill Points are already complete on this character!")
        return false
    end

    self:GetFastTravelNodesCache(true)
    for _, pd in ipairs(remaining) do
        local nodeIndex, shrineName = self:FindClosestWayshrineForZoneOrInstance(pd.zone)
        if not nodeIndex and pd.fallbackZone then
            nodeIndex, shrineName = self:FindClosestWayshrineForZoneOrInstance(pd.fallbackZone)
        end
        if nodeIndex then
            ChatMsg(string.format("Porting to |cE9B824%s|r for next remaining: |c00FFAA%s|r (%s)...", shrineName, pd.name, pd.zone))
            FastTravelToNode(nodeIndex)
            self:CloseWindowAfterTeleport()
            return true
        end
    end

    for _, pd in ipairs(remaining) do
        local target = self:FindOnlineTargetForZone(pd.zone)
        local searchZone = pd.zone
        if not target and pd.fallbackZone then
            target = self:FindOnlineTargetForZone(pd.fallbackZone)
            searchZone = pd.fallbackZone
        end
        if target then
            ChatMsg(string.format("No unlocked wayshrine for remaining dungeons — porting via |c00FFAA%s|r (%s) for |cE9B824%s|r...", target.displayName, searchZone, pd.name))
            self:PortToPlayer(target)
            return true
        end
    end

    ChatMsg("|cFFAA66No unlocked wayshrine or online guildmate found for remaining public dungeons.|r")
    return false
end

function KoS:BuildPublicDungeonAltSummaryTooltip(currentCharKey, doneCount, totalCount)
    local rows = {}
    local summaryMap = (self.sv and self.sv.publicDungeonSummaryByChar) or {}
    for charKey, rec in pairs(summaryMap) do
        if type(rec) == "table" and type(rec.done) == "number" and type(rec.total) == "number" then
            table.insert(rows, {
                charKey = charKey,
                name = (type(rec.name) == "string" and rec.name ~= "") and rec.name or "Character",
                done = rec.done,
                total = rec.total,
                left = math.max(0, rec.total - rec.done),
                isCurrent = (charKey == currentCharKey),
            })
        end
    end
    table.sort(rows, function(a, b)
        if a.isCurrent ~= b.isCurrent then return a.isCurrent end
        if a.left ~= b.left then return a.left > b.left end
        return a.name:lower() < b.name:lower()
    end)

    local lines = {
        "|cE9B824Public Dungeon SP — Characters|r",
        string.format("This character: |c5BB988%d / %d|r done  ·  |cE9B824%d|r left", doneCount, totalCount, math.max(0, totalCount - doneCount)),
    }
    if #rows > 1 then
        table.insert(lines, "")
        for _, r in ipairs(rows) do
            if not r.isCurrent then
                local statusColor = (r.left == 0) and "|c5BB988" or "|cEAE4D8"
                table.insert(lines, string.format("%s%s|r  —  %d/%d  (%d left)", statusColor, r.name, r.done, r.total, r.left))
            end
        end
    else
        table.insert(lines, "")
        table.insert(lines, "|cA39B8BLog in on alts and open Public SP to track them here.|r")
    end
    return table.concat(lines, "\n")
end

function KoS:RefreshPublicDungeons(forceScan)
    local panel = self.panels.pledges
    if not panel or not panel.publicFrame then return end

    local filtered, doneCount, totalCount = self:GetFilteredPublicDungeons(forceScan)
    local remainingCount = math.max(0, totalCount - doneCount)
    local charKey = self:GetPublicDungeonCharKey()

    if self.sv then
        self.sv.publicDungeonSummaryByChar = self.sv.publicDungeonSummaryByChar or {}
        self.sv.publicDungeonSummaryByChar[charKey] = {
            name = GetUnitName("player"),
            done = doneCount,
            total = totalCount,
        }
    end

    local nextRemaining = nil
    for _, entry in ipairs(filtered) do
        if not entry.done then
            nextRemaining = entry.data
            break
        end
    end

    local perPage = 9
    local totalPages = math.max(1, math.ceil(#filtered / perPage))
    if self.publicDungeonPage > totalPages then self.publicDungeonPage = totalPages end
    if self.publicDungeonPage < 1 then self.publicDungeonPage = 1 end

    if panel.pdProgressLabel then
        panel.pdProgressLabel:SetText(string.format("|c5BB988%d/%d|r done  ·  |cE9B824%d|r left", doneCount, totalCount, remainingCount))
        panel.pdProgressLabel.altTooltip = self:BuildPublicDungeonAltSummaryTooltip(charKey, doneCount, totalCount)
    end
    if panel.pdPortNextBtn then
        SetActionEnabled(panel.pdPortNextBtn, nextRemaining ~= nil)
        panel.pdPortNextBtn.nextTooltip = nextRemaining
            and string.format("|cE9B824Port Next Remaining|r\n%s · %s\n\nPorts to the closest unlocked wayshrine (or online guildmate/friend).", nextRemaining.name, nextRemaining.zone)
            or "|c5BB988All 36 public dungeon Skill Points complete on this character.|r"
    end
    if panel.pdProgressFill then
        if doneCount <= 0 or totalCount <= 0 then
            panel.pdProgressFill:SetHidden(true)
        else
            local ratio = math.min(1, doneCount / totalCount)
            panel.pdProgressFill:SetWidth(math.max(4, math.floor((534 * ratio) + 0.5)))
            if doneCount >= totalCount then
                panel.pdProgressFill:SetColor(0.357, 0.725, 0.533, 0.95)
            else
                panel.pdProgressFill:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.95)
            end
            panel.pdProgressFill:SetHidden(false)
        end
    end
    if panel.pdFilterBtn then
        local filter = (self.sv and self.sv.publicDungeonFilter) or "all"
        panel.pdFilterBtn:SetText(filter == "all" and "Show: All" or "Show: Left")
    end
    if panel.pdPageLabel then
        panel.pdPageLabel:SetText(string.format("%d/%d", self.publicDungeonPage, totalPages))
    end
    if panel.pdPrevBtn then
        SetActionEnabled(panel.pdPrevBtn, self.publicDungeonPage > 1)
    end
    if panel.pdNextBtn then
        SetActionEnabled(panel.pdNextBtn, self.publicDungeonPage < totalPages)
    end

    local startIdx = (self.publicDungeonPage - 1) * perPage
    for i = 1, perPage do
        local row = self.publicDungeonRows[i]
        local entry = filtered[startIdx + i]
        if row then
            if entry then
                local pd = entry.data
                row.dungeonData = pd
                if entry.done then
                    row.checkIcon:SetHidden(false)
                    row.todoMarker:SetHidden(true)
                    row.nameLabel:SetText(string.format("|c8C8C94%s|r  |c6F6F76· %s|r", pd.name, pd.zone))
                    if row.portIcon then row.portIcon:SetColor(0.55, 0.55, 0.58, 0.62) end
                    if row.portBG then row.portBG:SetEdgeColor(KOS_COLORS.borderSoft[1], KOS_COLORS.borderSoft[2], KOS_COLORS.borderSoft[3], 0.35) end
                    if entry.source == "auto" then
                        row.statusTooltip = string.format("|c5BB988%s|r\nZone: %s\n\nAuto-tracked from this character's Group Event achievement.", pd.name, pd.zone)
                    else
                        row.statusTooltip = string.format("|c5BB988%s|r\nZone: %s\n\nAuto-tracked from a Skill Point earned inside this dungeon.", pd.name, pd.zone)
                    end
                else
                    row.checkIcon:SetHidden(true)
                    row.todoMarker:SetHidden(false)
                    row.nameLabel:SetText(string.format("|cE9B824%s|r  |c9A9AA4· %s|r", pd.name, pd.zone))
                    if row.portIcon then row.portIcon:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1) end
                    if row.portBG then row.portBG:SetEdgeColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.72) end
                    row.statusTooltip = string.format("|cE9B824%s|r\nZone: %s\n\nSkill Point remaining on this character.\nUpdates automatically when you complete the Group Event.", pd.name, pd.zone)
                end
                row:SetHidden(false)
            else
                row.dungeonData = nil
                row.statusTooltip = nil
                row:SetHidden(true)
            end
        end
    end

    if panel.pdEmptyLabel then
        panel.pdEmptyLabel:SetHidden(#filtered > 0)
    end
end

function KoS:CancelDungeonQueue()
    CancelGroupSearches()
    self.activeQueueLabel = nil
    self.activeQueueKind = nil
    ChatMsg("Cancelled Activity Finder queue search.")
    self:RefreshQueueStatus()
end

function KoS:SyncQueueButtons(snap)
    local panel = self.panels.pledges
    if not panel then return end

    snap = snap or self:GetDailyPledgesSnapshot()
    local isVet = (self:GetQueueDifficulty() == "vet")
    local activityType = self:GetQueueActivityType()
    local rewardAvailable = self:IsRandomDailyRewardAvailable(activityType)

    local completedMap = snap.completedMap or {}
    local queueableCount = 0
    for _, pledge in ipairs(snap.pledges or {}) do
        local normName = NormalizePledgeKey(pledge.name)
        local isReady = (pledge.isTurnInReady == true) or IsTurnInOrCompletedStep(pledge.index, pledge.completed, pledge.stepText, nil, true)
        if not isReady and completedMap[normName] == nil then
            queueableCount = queueableCount + 1
        end
    end

    local isBoth = (self:GetQueueDifficulty() == "both")
    if panel.diffToggleBtn then
        if isBoth then
            panel.diffToggleBtn:SetText("|c5BB988Both (N+V)|r")
        elseif isVet then
            panel.diffToggleBtn:SetText("|cE9B824Veteran|r")
        else
            panel.diffToggleBtn:SetText("|cEAE4D8Normal|r")
        end
    end

    if panel.queuePledgesBtn then
        if queueableCount > 0 then
            local btnText = isBoth
                and string.format("Queue (%d N+V)", queueableCount)
                or string.format("Queue Pledges (%d)", queueableCount)
            panel.queuePledgesBtn:SetText(btnText)
            StyleActionButton(panel.queuePledgesBtn, true)
            SetActionEnabled(panel.queuePledgesBtn, true)
        else
            panel.queuePledgesBtn:SetText("Queue Pledges")
            StyleActionButton(panel.queuePledgesBtn, false, true)
            SetActionEnabled(panel.queuePledgesBtn, false)
        end
    end

    if panel.portEnclaveBtn then
        if #(snap.pledges or {}) == 0 then
            StyleActionButton(panel.portEnclaveBtn, true)
        else
            StyleActionButton(panel.portEnclaveBtn, false)
        end
    end

    if panel.randomDailyBtn then
        local modeShort = isVet and "V" or "N"
        if rewardAvailable then
            panel.randomDailyBtn:SetText(string.format("|cE9B824Random (%s)|r", modeShort))
        else
            panel.randomDailyBtn:SetText(string.format("|cA39B8BRandom (%s)|r", modeShort))
        end
    end

    if panel.bgDropdownBtn or panel.queueBgBtn or panel.pvpSummaryLabel then
        local bgEntry, bgEntries = self:SyncBattlegroundDropdown()
        if not bgEntry and bgEntries == nil then
            bgEntry = self:GetSelectedBattlegroundEntry()
        end
        local bgReward = bgEntry and IsActivityEligibleForDailyReward(bgEntry.activityType) or false
        if panel.queueBgBtn then
            if bgReward then
                panel.queueBgBtn:SetText("|cE9B824Queue BG|r")
            else
                panel.queueBgBtn:SetText("|cA39B8BQueue BG|r")
            end
        end
        if panel.pvpSummaryLabel then
            if bgEntry then
                local shortName = FormatShortBattlegroundName(bgEntry.name)
                local lockTag = bgEntry.location:IsLocked() and "  |cA39B8B(Locked)|r" or ""
                local dailyTag = bgReward and "|c5BB988Daily: Unclaimed|r" or "|cA39B8BDaily: Claimed|r"
                panel.pvpSummaryLabel:SetText("Selected: |cE9B824" .. shortName .. "|r" .. lockTag .. "  •  " .. dailyTag)
            else
                panel.pvpSummaryLabel:SetText("|cA39B8BLoading battlegrounds...|r")
            end
        end
    end

    if panel.rankLabel and self.lastPledgeRankText then
        local dailyTag = rewardAvailable and "|c5BB988Unclaimed|r" or "|cA39B8BClaimed|r"
        local roleTag = self:GetMyCurrentRoleLabel(GetSelectedLFGRole())
        panel.rankLabel:SetText(self.lastPledgeRankText .. "   •   Daily: " .. dailyTag .. "   •   Role: " .. roleTag)
    end
end

function KoS:GetFallbackActiveQueueLabel()
    local candidates = {
        { act = LFG_ACTIVITY_DUNGEON, tag = "Normal" },
        { act = LFG_ACTIVITY_MASTER_DUNGEON, tag = "Vet" },
        { act = LFG_ACTIVITY_BATTLE_GROUND_LOW_LEVEL, tag = "BG" },
        { act = LFG_ACTIVITY_BATTLE_GROUND_NON_CHAMPION, tag = "BG" },
        { act = LFG_ACTIVITY_BATTLE_GROUND_CHAMPION, tag = "BG" },
    }
    local normSpec, vetSpec = 0, 0
    for _, c in ipairs(candidates) do
        local locs = ZO_ACTIVITY_FINDER_ROOT_MANAGER:GetLocationsData(c.act)
        if locs then
            local selectedSpec = 0
            for _, loc in ipairs(locs) do
                if loc:IsSelected() then
                    if loc:GetEntryType() == ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SET then
                        if c.tag == "BG" then
                            return FormatShortBattlegroundName(loc:GetRawName()), "bg"
                        end
                        return "Random " .. c.tag, "random"
                    else
                        selectedSpec = selectedSpec + 1
                    end
                end
            end
            if c.act == LFG_ACTIVITY_DUNGEON then
                normSpec = selectedSpec
            elseif c.act == LFG_ACTIVITY_MASTER_DUNGEON then
                vetSpec = selectedSpec
            elseif selectedSpec > 0 then
                return string.format("Specific (%d %s)", selectedSpec, c.tag), "specific"
            end
        end
    end
    if normSpec > 0 and vetSpec > 0 then
        return string.format("Specific (%d N+V)", normSpec + vetSpec), "specific"
    elseif normSpec > 0 then
        return string.format("Specific (%d Normal)", normSpec), "specific"
    elseif vetSpec > 0 then
        return string.format("Specific (%d Vet)", vetSpec), "specific"
    end
    return nil, nil
end

function KoS:RefreshQueueStatus()
    local panel = self.panels.pledges
    if not panel or not panel.queueStatusBar then return end

    local status = GetActivityFinderStatus()
    local isQueued = IsCurrentlySearchingForGroup()
        or status == ACTIVITY_FINDER_STATUS_QUEUED
        or status == ACTIVITY_FINDER_STATUS_READY_CHECK
        or status == ACTIVITY_FINDER_STATUS_FORMING_GROUP

    if not isQueued then
        self.activeQueueLabel = nil
        self.activeQueueKind = nil
        panel.queueStatusBar:SetHidden(true)
        return
    end

    local label = self.activeQueueLabel
    if not label or label == "" then
        local fbLabel, fbKind = self:GetFallbackActiveQueueLabel()
        if fbLabel then
            label = fbLabel
            self.activeQueueLabel = fbLabel
            self.activeQueueKind = fbKind
        end
    end

    local suffix = label and (" — |cE9B824" .. label .. "|r") or ""
    local statusText = "Queue: |cE9B824Searching...|r" .. suffix
    if status == ACTIVITY_FINDER_STATUS_READY_CHECK then
        statusText = "Queue: |c5BB988Ready Check!|r" .. suffix
    elseif status == ACTIVITY_FINDER_STATUS_FORMING_GROUP then
        statusText = "Queue: |cE9B824Forming Group...|r" .. suffix
    end

    panel.queueStatusLabel:SetText(statusText)
    panel.queueStatusBar:SetHidden(false)
end

function KoS:OpenActivityFinderPledges()
    local kind = self.activeQueueKind
    if not kind and IsCurrentlySearchingForGroup() then
        local _, fbKind = self:GetFallbackActiveQueueLabel()
        kind = fbKind
    end

    SCENE_MANAGER:Show("groupMenuKeyboard")
    if kind == "bg" then
        GROUP_MENU_KEYBOARD:ShowCategory(BATTLEGROUND_FINDER_KEYBOARD:GetFragment())
        ChatMsg("Opening |cE9B824Battlegrounds Finder|r.")
        return
    end

    GROUP_MENU_KEYBOARD:ShowCategory(DUNGEON_FINDER_KEYBOARD:GetFragment())
    if kind == "specific" then
        local combo = DUNGEON_FINDER_KEYBOARD.filterComboBox
        if combo and combo.SetSelectedItemByEval then
            combo:SetSelectedItemByEval(function(item)
                local itemName = item and item.name
                return type(itemName) == "string" and itemName:lower():find("specific", 1, true) ~= nil
            end)
        end
    end

    if kind == "specific" then
        ChatMsg("Opening |cE9B824Dungeon Finder (Specific)|r.")
    else
        ChatMsg("Opening |cE9B824Activity Finder|r.")
    end
end

function KoS:RenderZonePortRows(targets)
    local panel = self.panels.zoneports
    if not panel or not panel.listContainer or not targets then return end

    local rowsPerPage = 15
    local totalPages = math.max(1, math.ceil(#targets / rowsPerPage))
    if self.zonePage > totalPages then
        self.zonePage = totalPages
    elseif self.zonePage < 1 then
        self.zonePage = 1
    end

    local startIdx = (self.zonePage - 1) * rowsPerPage + 1

    for i = 1, rowsPerPage do
        local row = self.zoneRows[i]
        local data = targets[startIdx + i - 1]
        if row then
            if data then
                row.targetData = data
                row.favBtn.targetData = data
                local tags = ""
                if data.isFavorite then tags = tags .. "|cE9B824*|r" end
                if data.isInstance then tags = tags .. "|cFF8E6E[Inst]|r " end
                if data.matchedHint then
                    local hintColor = (data.matchedHint.kind == "Quest") and "|cA6C8FF" or "|cFFB86B"
                    tags = tags .. string.format("%s[%s]|r ", hintColor, data.matchedHint.kind)
                end
                local zoneText = tags .. data.zoneName
                local nameText = string.format("%s |c888888(%s)|r", data.displayName, data.source)
                local favText = data.isFavorite and "|cE9B824Unpin|r" or "Pin"
                if row.lastZoneText ~= zoneText then
                    row.zoneLabel:SetText(zoneText)
                    row.lastZoneText = zoneText
                end
                if row.lastNameText ~= nameText then
                    row.nameLabel:SetText(nameText)
                    row.lastNameText = nameText
                end
                if row.lastFavText ~= favText then
                    row.favBtn:SetText(favText)
                    row.lastFavText = favText
                end
                if row.lastHidden ~= false then
                    row:SetHidden(false)
                    row.lastHidden = false
                end
            else
                row.targetData = nil
                row.favBtn.targetData = nil
                if row.lastHidden ~= true then
                    row:SetHidden(true)
                    row.lastHidden = true
                end
            end
        end
    end

    if panel.emptyNoticeLabel then
        if #targets == 0 then
            if self.zoneFilterMode == "quests" then
                panel.emptyNoticeLabel:SetText(string.format(
                    "No online players found in your active quest zones right now.\n%s\nClick 'All' to view all online guild/group/friend ports.",
                    KoS.cache.questSummaryText or ""
                ))
            elseif self.zoneFilterMode == "leads" then
                panel.emptyNoticeLabel:SetText("No online players found in your antiquity lead zones right now. Click 'All' to view all online ports.")
            else
                panel.emptyNoticeLabel:SetText("No matching online players found. Try clearing your filter or clicking Refresh.")
            end
            panel.emptyNoticeLabel:SetHidden(false)
        else
            panel.emptyNoticeLabel:SetHidden(true)
        end
    end

    if panel.prevBtn then
        SetActionEnabled(panel.prevBtn, self.zonePage > 1)
    end
    if panel.nextBtn then
        SetActionEnabled(panel.nextBtn, self.zonePage < totalPages)
    end
    if panel.pageLabel then
        panel.pageLabel:SetText(string.format("Page %d/%d", self.zonePage, totalPages))
    end
end

function KoS:RefreshZonePorts(forceRefresh)
    local panel = self.panels.zoneports
    if not panel or not panel.listContainer then return end

    self:SyncZoneModeButtons()

    local curDisplay = self:GetCurrentZoneInfo()
    if panel.currentZoneLabel then
        panel.currentZoneLabel:SetText(string.format("Current Zone: |cE9B824%s|r", curDisplay))
    end

    local filterText = ""
    if panel.searchBox then
        filterText = panel.searchBox:GetText() or ""
    end

    local targets = GetOnlineTeleportTargets(filterText, forceRefresh, self.zoneFilterMode)
    self:RenderZonePortRows(targets)
    if panel.lastPortBtn then
        local last = self.sv and self.sv.lastPortTarget
        if last and last.zoneName then
            local zoneName = tostring(last.zoneName)
            local shortZone = (#zoneName > 12) and (string.sub(zoneName, 1, 10) .. "..") or zoneName
            panel.lastPortBtn:SetText("Re-Port: " .. shortZone)
            SetActionEnabled(panel.lastPortBtn, true)
        else
            panel.lastPortBtn:SetText("Re-Port Last")
            SetActionEnabled(panel.lastPortBtn, false)
        end
    end

    local guildCount = GetNumGuilds()
    local scanLabel = KoS.cache.lastScanLabel or "Now"
    if panel.countLabel then
        panel.countLabel:SetText(string.format(
            "%d matches  •  %d guild(s)  •  Updated %s",
            #targets, guildCount, scanLabel
        ))
    end
end

function KoS:RefreshGroupTools()
    local panel = self.panels.group
    if not panel then return end

    local snap = self:GetGroupSnapshot()
    self:SyncRoleButtons()

    if panel.statusLabel then
        if not snap.isGrouped then
            panel.statusLabel:SetText("|cA39B8BNot in a group|r")
        else
            local leaderText = snap.playerIsLeader and "|cE9B824You are Leader|r" or "|cA39B8BIn Group|r"
            panel.statusLabel:SetText(string.format(
                "%s  |  |cE9B824%d|r members  |  |cA6C8FFT:%d|r |c5BB988H:%d|r |cFF8E6ED:%d|r",
                leaderText, snap.groupSize, snap.tankCount, snap.healCount, snap.dpsCount
            ))
        end
    end

    if panel.emptyRosterLabel then
        panel.emptyRosterLabel:SetHidden(snap.isGrouped and snap.groupSize > 0)
    end

    SetActionEnabled(panel.readyBtn, snap.isGrouped)
    SetActionEnabled(panel.regroupBtn, snap.isGrouped and not (snap.playerIsLeader and snap.groupSize <= 1))
    if panel.leaveBtn then
        SetActionEnabled(panel.leaveBtn, snap.isGrouped)
        panel.leaveBtn:SetText(snap.playerIsLeader and "Disband Group" or "Leave Group")
        panel.leaveBtn:SetNormalFontColor(KOS_COLORS.crimson[1], KOS_COLORS.crimson[2], KOS_COLORS.crimson[3], 1)
    end

    local rowsPerPage = 12
    local totalPages = math.max(1, math.ceil(#snap.members / rowsPerPage))
    if not self.groupPage or self.groupPage < 1 then
        self.groupPage = 1
    elseif self.groupPage > totalPages then
        self.groupPage = totalPages
    end
    local startIdx = (self.groupPage - 1) * rowsPerPage

    if panel.prevBtn then
        SetActionEnabled(panel.prevBtn, self.groupPage > 1)
        panel.prevBtn:SetHidden(totalPages <= 1)
    end
    if panel.nextBtn then
        SetActionEnabled(panel.nextBtn, self.groupPage < totalPages)
        panel.nextBtn:SetHidden(totalPages <= 1)
    end
    if panel.pageLabel then
        panel.pageLabel:SetText(string.format("%d/%d", self.groupPage, totalPages))
        panel.pageLabel:SetHidden(totalPages <= 1)
    end

    for i = 1, rowsPerPage do
        local row = self.groupMemberRows[i]
        local m = snap.members[startIdx + i]
        if row then
            if m then
                row.memberData = m
                local labelName = m.displayName ~= "" and string.format("%s (%s)", m.charName, m.displayName) or m.charName
                local crown = m.isLeader and "|cE9B824[Lead]|r " or ""
                local statusColor = m.online and "|cEFEFEF" or "|c777777"
                row.nameLabel:SetText(string.format("%s%s%s%s|r", crown, m.roleBadge .. " ", statusColor, labelName))
                row.zoneLabel:SetText(m.online and m.zoneName or "Offline")

                local canManage = snap.playerIsLeader and (not m.isSelf)
                SetActionEnabled(row.leadBtn, canManage and (not m.isLeader))
                SetActionEnabled(row.kickBtn, canManage)
                local rowEnabled = (not m.isSelf) and m.online
                row:SetEnabled(rowEnabled)
                row:SetHidden(false)
            else
                row.memberData = nil
                row:SetHidden(true)
            end
        end
    end
end

function KoS:RefreshPledges()
    local panel = self.panels.pledges
    if not panel then return end

    local snap = self:GetDailyPledgesSnapshot()
    local completedCount = snap.completedToday and #snap.completedToday or 0
    if completedCount > 0 then
        self.lastPledgeRankText = string.format(
            "Undaunted: |cEAE4D8%d|r   •   Active: |cEAE4D8%d|r   •   Done: |c5BB988%d|r",
            snap.undauntedRank, #snap.pledges, completedCount
        )
    else
        self.lastPledgeRankText = string.format(
            "Undaunted: |cEAE4D8%d|r   •   Pledges: |cEAE4D8%d|r",
            snap.undauntedRank, #snap.pledges
        )
    end
    self:RefreshDailyGiverTracker(snap)
    self:SyncQueueButtons(snap)
    self:RefreshQueueStatus()

    local displayRows = {}
    for _, p in ipairs(snap.pledges) do
        local isReady = (p.isTurnInReady == true)
        local statusTag = isReady and "|c5BB988[Turn In Ready]|r " or "|cE9B824[Active]|r "
        local tipSuffix = isReady and "\n\nReady to turn in at the Undaunted Enclave (excluded from Queue Pledges)." or ""
        table.insert(displayRows, {
            title = statusTag .. p.name,
            detail = p.summary,
            tooltip = p.name .. "\n\n" .. (p.summary or "") .. tipSuffix,
        })
    end
    if snap.completedToday then
        for _, rawName in ipairs(snap.completedToday) do
            table.insert(displayRows, {
                title = "|c5BB988[Completed Today]|r " .. rawName,
                detail = "Turned in today — clears at daily pledge reset (" .. GetDailyPledgeResetShortLabel() .. ").",
                tooltip = rawName .. "\n\nTurned in today. Clears automatically at daily reset (" .. GetDailyPledgeResetLongLabel() .. ").",
            })
        end
    end

    local rowCount = #displayRows
    local useExpandedRows = (rowCount <= 3)
    local rowHeight = useExpandedRows and 48 or 25
    local detailHeight = useExpandedRows and 28 or 0

    for i = 1, 6 do
        local row = self.pledgeRows[i]
        local entry = displayRows[i]
        if row then
            if entry then
                row:ClearAnchors()
                row:SetAnchor(TOPLEFT, panel.pledgeList, TOPLEFT, 0, (i - 1) * rowHeight)
                row:SetDimensions(540, rowHeight - 2)
                if useExpandedRows then
                    row.titleLabel:ClearAnchors()
                    row.titleLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 2, 0)
                    row.titleLabel:SetDimensions(532, 16)
                    row.titleLabel:SetVerticalAlignment(TEXT_ALIGN_TOP)
                    row.titleLabel:SetText(entry.title)
                    row.detailLabel:SetDimensions(532, detailHeight)
                    row.detailLabel:SetText(entry.detail)
                    row.detailLabel:SetHidden(false)
                else
                    local inlineDetail = (entry.detail and entry.detail ~= "") and ("  |cA39B8B— " .. entry.detail .. "|r") or ""
                    row.titleLabel:ClearAnchors()
                    row.titleLabel:SetAnchor(LEFT, row, LEFT, 2, 0)
                    row.titleLabel:SetDimensions(532, rowHeight - 2)
                    row.titleLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
                    row.titleLabel:SetText(entry.title .. inlineDetail)
                    row.detailLabel:SetText("")
                    row.detailLabel:SetHidden(true)
                end
                row.fullTooltip = entry.tooltip
                row:SetHidden(false)
            else
                row.fullTooltip = nil
                row:SetHidden(true)
            end
        end
    end

    if panel.emptyLabel then
        panel.emptyLabel:SetHidden(rowCount > 0 or self.pledgesSubView == "publicsp")
    end
    if self.pledgesSubView == "publicsp" then
        self:RefreshPublicDungeons()
    end
end

function KoS:SelectTab(tabKey)
    self:CloseBattlegroundDropdown()
    self.activeTab = tabKey
    if self.sv then
        self.sv.activeTab = tabKey
    end

    for key, panel in pairs(self.panels) do
        if panel and panel.frame then
            panel.frame:SetHidden(key ~= tabKey)
        end
    end

    for key, btn in pairs(self.tabs) do
        local isSelected = (key == tabKey)
        local bg = self.tabBGs[key]
        local bar = self.tabIndicators[key]
        if btn then
            if isSelected then
                btn:SetNormalFontColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
            else
                btn:SetNormalFontColor(KOS_COLORS.muted[1], KOS_COLORS.muted[2], KOS_COLORS.muted[3], 1)
            end
        end
        if bg then
            if isSelected then
                bg:SetCenterColor(KOS_COLORS.rowSelect[1], KOS_COLORS.rowSelect[2], KOS_COLORS.rowSelect[3], 0.55)
                bg:SetEdgeColor(KOS_COLORS.border[1], KOS_COLORS.border[2], KOS_COLORS.border[3], 0.35)
            else
                bg:SetCenterColor(0, 0, 0, 0)
                bg:SetEdgeColor(0, 0, 0, 0)
            end
        end
        if bar then
            bar:SetHidden(not isSelected)
        end
    end

    -- Keep slim map bar active highlight and chevron synced
    self:SyncMapBarSelection()

    if tabKey == "zoneports" then
        self:RefreshZonePorts(true)
    elseif tabKey == "group" then
        self:RefreshGroupTools()
    elseif tabKey == "pledges" then
        self:RefreshPledges()
    elseif tabKey == "vendors" then
        self:RefreshVendors()
    end
end

function KoS:SyncChatButtonWithWindow()
    local btn = self.ui.chatBtn
    if not btn then return end

    btn:ClearAnchors()
    local parent = ZO_ChatWindow or GuiRoot
    if parent == ZO_ChatWindow then
        btn:SetAnchor(BOTTOMRIGHT, ZO_ChatWindow, TOPRIGHT, -8 + ((self.sv and self.sv.chatBtnOffsetX) or 0), -6 + ((self.sv and self.sv.chatBtnOffsetY) or 0))
    else
        btn:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, -8 + ((self.sv and self.sv.chatBtnOffsetX) or 0), -330 + ((self.sv and self.sv.chatBtnOffsetY) or 0))
    end
    btn:SetHidden(false)
end

function KoS:CreateChatButton()
    local wm = WINDOW_MANAGER
    local parent = ZO_ChatWindow or GuiRoot

    local btn = wm:CreateControl("KoSChatLauncherBtn", parent, CT_BUTTON)
    btn:SetDimensions(68, 28)
    btn:SetFont("ZoFontGameBold")
    btn:SetText("KoS")
    btn:SetNormalFontColor(1.0, 0.84, 0.15, 1)
    btn:SetMouseOverFontColor(1.0, 1.0, 0.5, 1)
    btn:SetMouseEnabled(true)
    btn:SetClampedToScreen(true)

    local bg = wm:CreateControl("KoSChatLauncherBtnBG", btn, CT_BACKDROP)
    bg:SetAnchorFill(btn)
    bg:SetDrawLevel(0)
    bg:SetCenterColor(0.06, 0.06, 0.08, 0.92)
    bg:SetEdgeColor(0.88, 0.70, 0.16, 0.85)
    bg:SetEdgeTexture("", 1, 1, 1)

    btn:SetHandler("OnMouseEnter", function(control)
        bg:SetCenterColor(0.22, 0.06, 0.06, 0.95)
        bg:SetEdgeColor(1.0, 0.84, 0.15, 1.0)
        InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -4)
        SetTooltipText(InformationTooltip, "|cA80303KoS|r |cE9B824Gaming Hub|r\nClick to open Guild Hub\nRight-click to toggle drag lock")
    end)

    btn:SetHandler("OnMouseExit", function()
        bg:SetCenterColor(0.06, 0.06, 0.08, 0.92)
        bg:SetEdgeColor(0.88, 0.70, 0.16, 0.85)
        ClearTooltip(InformationTooltip)
    end)

    btn:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if not upInside then return end
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            self:ToggleWindow(false)
        elseif mouseButton == MOUSE_BUTTON_INDEX_RIGHT then
            self.sv.chatBtnUnlocked = not self.sv.chatBtnUnlocked
            control:SetMovable(self.sv.chatBtnUnlocked)
            ChatMsg(self.sv.chatBtnUnlocked and "Chat button |c00FF00UNLOCKED|r — drag to move." or "Chat button |cFF4444LOCKED|r.")
        end
    end)

    btn:SetMovable(self.sv and self.sv.chatBtnUnlocked == true)
    btn:SetHandler("OnMoveStop", function(control)
        if not ZO_ChatWindow or not self.sv then return end
        local expectedRight = (ZO_ChatWindow:GetRight() or 0) - 8
        local expectedBottom = (ZO_ChatWindow:GetTop() or 0) - 6
        local actualRight = control:GetRight() or expectedRight
        local actualBottom = control:GetBottom() or expectedBottom
        self.sv.chatBtnOffsetX = math.floor((actualRight - expectedRight) + 0.5)
        self.sv.chatBtnOffsetY = math.floor((actualBottom - expectedBottom) + 0.5)
        self:SyncChatButtonWithWindow()
    end)

    self.ui.chatBtn = btn
    self:SyncChatButtonWithWindow()
end

function KoS:BuildGuildHallsPanel(win, contentAnchor)
    local wm = WINDOW_MANAGER
    local frame = wm:CreateControl("KoSPanelGuildHalls", win, CT_CONTROL)
    frame:SetDimensions(564, 505)
    frame:SetAnchor(TOPLEFT, contentAnchor, BOTTOMLEFT, 0, 12)
    frame:SetHidden(true)

    local houseCard = CreateSectionCard(frame, "KoSHouseCard", 564, 292, TOPLEFT, frame, TOPLEFT, 0, 0, 0.76)

    local houseHeader = wm:CreateControl("KoSGamingHubHouseHeader", houseCard, CT_LABEL)
    houseHeader:SetFont("ZoFontWinH4")
    houseHeader:SetAnchor(TOPLEFT, houseCard, TOPLEFT, 12, 10)
    houseHeader:SetText("|cE9B824GUILD HALLS & UTILITY HOUSES|r")

    for idx, house in ipairs(GUILD_HOUSES) do
        local rowY = 38 + (idx - 1) * 50
        local row = wm:CreateControl("KoSHouseBtn" .. idx, houseCard, CT_BUTTON)
        row:SetDimensions(540, 46)
        row:SetAnchor(TOPLEFT, houseCard, TOPLEFT, 12, rowY)
        row:SetMouseEnabled(true)

        local rowBG = wm:CreateControl("KoSHouseRowBG" .. idx, row, CT_BACKDROP)
        rowBG:SetAnchorFill(row)
        rowBG:SetCenterColor(0.075, 0.075, 0.095, 0.72)
        rowBG:SetEdgeColor(0.36, 0.33, 0.28, 0.32)
        rowBG:SetEdgeTexture("", 1, 1, 1)

        local badgeLabel = wm:CreateControl("KoSHouseBadge" .. idx, row, CT_LABEL)
        badgeLabel:SetFont("ZoFontGameSmall")
        badgeLabel:SetDimensions(100, 22)
        badgeLabel:SetAnchor(LEFT, row, LEFT, 10, 0)
        badgeLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        badgeLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        badgeLabel:SetText(house.badge or "")

        local nameLabel = wm:CreateControl("KoSHouseName" .. idx, row, CT_LABEL)
        nameLabel:SetFont("ZoFontGame")
        nameLabel:SetDimensions(330, 20)
        nameLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 112, 5)
        nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        nameLabel:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
        nameLabel:SetText(house.name or "")

        local subLabel = wm:CreateControl("KoSHouseSub" .. idx, row, CT_LABEL)
        subLabel:SetFont("ZoFontGameSmall")
        subLabel:SetDimensions(338, 16)
        subLabel:SetAnchor(TOPLEFT, nameLabel, BOTTOMLEFT, 0, 1)
        subLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        subLabel:SetColor(KOS_COLORS.muted[1], KOS_COLORS.muted[2], KOS_COLORS.muted[3], 1)
        subLabel:SetText(string.format("%s  •  %s", house.owner or "", house.desc or ""))

        local cueLabel = wm:CreateControl("KoSHouseCue" .. idx, row, CT_LABEL)
        cueLabel:SetFont("ZoFontGameSmall")
        cueLabel:SetDimensions(62, 20)
        cueLabel:SetAnchor(RIGHT, row, RIGHT, -12, 0)
        cueLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        cueLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        cueLabel:SetColor(KOS_COLORS.muted[1], KOS_COLORS.muted[2], KOS_COLORS.muted[3], 0.85)
        cueLabel:SetText("Port  >")

        local tooltipText = string.format("|cE9B824%s|r\n%s  •  %s\n\n|cA39B8BClick to port to this house.|r",
            house.name or "", house.owner or "", house.desc or "")

        local function SetHouseRowHover(isHover)
            if isHover then
                rowBG:SetCenterColor(KOS_COLORS.rowHover[1], KOS_COLORS.rowHover[2], KOS_COLORS.rowHover[3], 0.62)
                rowBG:SetEdgeColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.72)
                cueLabel:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
                InitializeTooltip(InformationTooltip, row, TOP, 0, -4)
                SetTooltipText(InformationTooltip, tooltipText)
            else
                rowBG:SetCenterColor(0.075, 0.075, 0.095, 0.72)
                rowBG:SetEdgeColor(0.36, 0.33, 0.28, 0.32)
                cueLabel:SetColor(KOS_COLORS.muted[1], KOS_COLORS.muted[2], KOS_COLORS.muted[3], 0.85)
                ClearTooltip(InformationTooltip)
            end
        end

        row:SetHandler("OnMouseEnter", function() SetHouseRowHover(true) end)
        row:SetHandler("OnMouseExit", function() SetHouseRowHover(false) end)
        row:SetHandler("OnClicked", function(btnCtrl)
            self:ShowClickFeedback(btnCtrl, "Traveling to " .. house.name .. "...")
            self:PortToHouse(house)
        end)
    end

    self.panels.guildhalls = { frame = frame }
end

function KoS:BuildZonePortsPanel(win, contentAnchor)
    local wm = WINDOW_MANAGER
    local frame = wm:CreateControl("KoSPanelZonePorts", win, CT_CONTROL)
    frame:SetDimensions(564, 505)
    frame:SetAnchor(TOPLEFT, contentAnchor, BOTTOMLEFT, 0, 12)
    frame:SetHidden(true)

    local zoneCard = CreateSectionCard(frame, "KoSZoneCard", 564, 505, TOPLEFT, frame, TOPLEFT, 0, 0, 0.78)

    local zoneHeader = wm:CreateControl("KoSGamingHubZoneHeader", zoneCard, CT_LABEL)
    zoneHeader:SetFont("ZoFontWinH4")
    zoneHeader:SetAnchor(TOPLEFT, zoneCard, TOPLEFT, 12, 8)
    zoneHeader:SetText("|cE9B824ONLINE ZONE TELEPORTER|r")

    local currentZoneLabel = wm:CreateControl("KoSCurrentZoneLabel", zoneCard, CT_LABEL)
    currentZoneLabel:SetFont("ZoFontGameSmall")
    currentZoneLabel:SetDimensions(340, 20)
    currentZoneLabel:SetAnchor(LEFT, zoneHeader, RIGHT, 10, 0)
    currentZoneLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    currentZoneLabel:SetColor(KOS_COLORS.muted[1], KOS_COLORS.muted[2], KOS_COLORS.muted[3], 1)
    currentZoneLabel:SetText("Current Zone: ...")

    local searchBG = wm:CreateControlFromVirtual("KoSSearchBoxBG", zoneCard, "ZO_SingleLineEditBackdrop_Keyboard")
    searchBG:SetDimensions(296, 25)
    searchBG:SetAnchor(TOPLEFT, zoneHeader, BOTTOMLEFT, 0, 6)

    local searchBox = wm:CreateControlFromVirtual("KoSSearchBox", searchBG, "ZO_DefaultEditForBackdrop")
    searchBox:SetDefaultText("Filter zone, @player, guild, or quest/lead...")
    searchBox:SetHandler("OnTextChanged", function(editCtrl)
        local currentText = editCtrl and editCtrl:GetText() or ""
        if currentText == self.cache.lastSearchRaw then
            return
        end
        self.cache.lastSearchRaw = currentText
        self.zonePage = 1
        self:RefreshZonePorts(false)
    end)

    local lastPortBtn = wm:CreateControlFromVirtual("KoSLastPortBtn", zoneCard, "ZO_DefaultButton")
    lastPortBtn:SetDimensions(160, 25)
    lastPortBtn:SetAnchor(LEFT, searchBG, RIGHT, 6, 0)
    lastPortBtn:SetText("Re-Port Last")
    StyleActionButton(lastPortBtn, true)
    lastPortBtn:SetHandler("OnClicked", function()
        self:PortToLastTarget()
    end)
    lastPortBtn:SetHandler("OnMouseEnter", function(ctrl)
        local last = self.sv and self.sv.lastPortTarget
        if last and last.zoneName then
            InitializeTooltip(InformationTooltip, ctrl, TOP, 0, -4)
            SetTooltipText(InformationTooltip, string.format("|cE9B824Re-Port|r\nReturn to |cEAE4D8%s|r.", tostring(last.zoneName)))
        end
    end)
    lastPortBtn:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)

    local refreshBtn = wm:CreateControlFromVirtual("KoSRefreshBtn", zoneCard, "ZO_DefaultButton")
    refreshBtn:SetDimensions(72, 25)
    refreshBtn:SetAnchor(LEFT, lastPortBtn, RIGHT, 6, 0)
    refreshBtn:SetText("Refresh")
    StyleActionButton(refreshBtn, false, true)
    refreshBtn:SetHandler("OnClicked", function()
        self:RefreshZonePorts(true)
    end)

    local function CreateModeChip(modeKey, labelText, width, anchorPoint, anchorTarget, anchorRelPoint, ox, oy)
        local btn = wm:CreateControlFromVirtual("KoSZoneModeBtn_" .. modeKey, zoneCard, "ZO_DefaultButton")
        btn:SetDimensions(width, 23)
        btn:SetAnchor(anchorPoint, anchorTarget, anchorRelPoint, ox, oy)
        btn:SetText(labelText)
        StyleActionButton(btn, false, true)

        local bg = wm:CreateControl("KoSZoneModeBG_" .. modeKey, btn, CT_BACKDROP)
        bg:SetAnchorFill(btn)
        bg:SetCenterColor(0.078, 0.078, 0.102, 0.62)
        bg:SetEdgeColor(KOS_COLORS.borderSoft[1], KOS_COLORS.borderSoft[2], KOS_COLORS.borderSoft[3], 0.45)
        bg:SetEdgeTexture("", 1, 1, 1)

        btn:SetHandler("OnClicked", function()
            self.zoneFilterMode = modeKey
            self.zonePage = 1
            self:RefreshZonePorts(false)
        end)

        self.zoneModeButtons[modeKey] = { btn = btn, bg = bg }
        return btn
    end

    local mAll = CreateModeChip("all", "All", 64, TOPLEFT, searchBG, BOTTOMLEFT, 0, 5)
    local mFav = CreateModeChip("favs", "Favorites", 92, LEFT, mAll, RIGHT, 5, 0)
    local mQst = CreateModeChip("quests", "Quests", 84, LEFT, mFav, RIGHT, 5, 0)
    local mLds = CreateModeChip("leads", "Leads", 78, LEFT, mQst, RIGHT, 5, 0)
    CreateModeChip("instances", "Dungeons / Trials", 136, LEFT, mLds, RIGHT, 5, 0)

    local listContainer = wm:CreateControl("KoSPlayerListContainer", zoneCard, CT_CONTROL)
    listContainer:SetDimensions(540, 376)
    listContainer:SetAnchor(TOPLEFT, mAll, BOTTOMLEFT, 0, 6)

    local emptyNoticeLabel = wm:CreateControl("KoSZoneEmptyNotice", listContainer, CT_LABEL)
    emptyNoticeLabel:SetFont("ZoFontGameSmall")
    emptyNoticeLabel:SetDimensions(528, 64)
    emptyNoticeLabel:SetAnchor(TOPLEFT, listContainer, TOPLEFT, 6, 12)
    emptyNoticeLabel:SetColor(0.82, 0.82, 0.86, 1)
    emptyNoticeLabel:SetHidden(true)

    local rowsPerPage = 15
    for i = 1, rowsPerPage do
        local row = wm:CreateControl("KoSPlayerRow" .. i, listContainer, CT_BUTTON)
        row:SetDimensions(470, 23)
        row:SetAnchor(TOPLEFT, listContainer, TOPLEFT, 0, (i - 1) * 25)
        row:SetDrawLevel(2)

        local highlight = wm:CreateControl("KoSPlayerRowHL" .. i, row, CT_BACKDROP)
        highlight:SetAnchorFill(row)
        highlight:SetCenterColor(KOS_COLORS.rowHover[1], KOS_COLORS.rowHover[2], KOS_COLORS.rowHover[3], 0.55)
        highlight:SetEdgeColor(0, 0, 0, 0)
        highlight:SetEdgeTexture("", 1, 1, 1)
        highlight:SetHidden(true)

        local zoneLabel = wm:CreateControl("KoSPlayerRowZone" .. i, row, CT_LABEL)
        zoneLabel:SetFont("ZoFontGameSmall")
        zoneLabel:SetDimensions(220, 21)
        zoneLabel:SetAnchor(LEFT, row, LEFT, 6, 0)
        zoneLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        zoneLabel:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)

        local nameLabel = wm:CreateControl("KoSPlayerRowName" .. i, row, CT_LABEL)
        nameLabel:SetFont("ZoFontGameSmall")
        nameLabel:SetDimensions(234, 21)
        nameLabel:SetAnchor(LEFT, zoneLabel, RIGHT, 6, 0)
        nameLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        nameLabel:SetColor(KOS_COLORS.text[1], KOS_COLORS.text[2], KOS_COLORS.text[3], 1)

        local favBtn = wm:CreateControlFromVirtual("KoSPlayerFavBtn" .. i, listContainer, "ZO_DefaultButton")
        favBtn:SetDimensions(58, 21)
        favBtn:SetAnchor(LEFT, row, RIGHT, 8, 0)
        favBtn:SetDrawLayer(DL_CONTROLS)
        favBtn:SetDrawLevel(5)
        favBtn:SetMouseEnabled(true)
        favBtn:SetHitInsets(0, 0, 0, 0)
        favBtn:SetText("Pin")
        favBtn:SetHandler("OnClicked", function(ctrl)
            local target = ctrl.targetData or row.targetData
            if target then
                self:ToggleFavoriteTarget(target)
            end
        end)

        row.zoneLabel = zoneLabel
        row.nameLabel = nameLabel
        row.favBtn = favBtn

        row:SetHandler("OnMouseEnter", function() highlight:SetHidden(false) end)
        row:SetHandler("OnMouseExit", function() highlight:SetHidden(true) end)
        row:SetHandler("OnClicked", function(ctrl)
            if ctrl.targetData then
                self:ShowClickFeedback(ctrl, nil)
                self:PortToPlayer(ctrl.targetData)
            end
        end)

        local origSetHidden = row.SetHidden
        row.SetHidden = function(selfRow, hidden)
            origSetHidden(selfRow, hidden)
            favBtn:SetHidden(hidden)
        end

        self.zoneRows[i] = row
    end

    local footer = wm:CreateControl("KoSZoneFooter", zoneCard, CT_CONTROL)
    footer:SetDimensions(540, 22)
    footer:SetAnchor(BOTTOMLEFT, zoneCard, BOTTOMLEFT, 12, -7)

    local countLabel = wm:CreateControl("KoSCountLabel", footer, CT_LABEL)
    countLabel:SetFont("ZoFontGameSmall")
    countLabel:SetDimensions(338, 22)
    countLabel:SetAnchor(LEFT, footer, LEFT, 0, 0)
    countLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    countLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    countLabel:SetColor(0.76, 0.76, 0.80, 1)

    local nextBtn = wm:CreateControlFromVirtual("KoSZoneNextBtn", footer, "ZO_DefaultButton")
    nextBtn:SetDimensions(58, 22)
    nextBtn:SetAnchor(RIGHT, footer, RIGHT, 0, 0)
    nextBtn:SetText("Next >")
    StyleActionButton(nextBtn, false, true)
    nextBtn:SetHandler("OnClicked", function()
        self.zonePage = self.zonePage + 1
        self:RefreshZonePorts(false)
    end)

    local pageLabel = wm:CreateControl("KoSZonePageLabel", footer, CT_LABEL)
    pageLabel:SetFont("ZoFontGameSmall")
    pageLabel:SetDimensions(64, 22)
    pageLabel:SetAnchor(RIGHT, nextBtn, LEFT, -4, 0)
    pageLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    pageLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    pageLabel:SetColor(0.88, 0.88, 0.90, 1)
    pageLabel:SetText("Page 1/1")

    local prevBtn = wm:CreateControlFromVirtual("KoSZonePrevBtn", footer, "ZO_DefaultButton")
    prevBtn:SetDimensions(58, 22)
    prevBtn:SetAnchor(RIGHT, pageLabel, LEFT, -4, 0)
    prevBtn:SetText("< Prev")
    StyleActionButton(prevBtn, false, true)
    prevBtn:SetHandler("OnClicked", function()
        if self.zonePage > 1 then
            self.zonePage = self.zonePage - 1
            self:RefreshZonePorts(false)
        end
    end)

    self.panels.zoneports = {
        frame = frame,
        currentZoneLabel = currentZoneLabel,
        searchBox = searchBox,
        lastPortBtn = lastPortBtn,
        prevBtn = prevBtn,
        nextBtn = nextBtn,
        pageLabel = pageLabel,
        listContainer = listContainer,
        emptyNoticeLabel = emptyNoticeLabel,
        countLabel = countLabel,
    }
end

function KoS:BuildGroupToolsPanel(win, contentAnchor)
    local wm = WINDOW_MANAGER
    local frame = wm:CreateControl("KoSPanelGroupTools", win, CT_CONTROL)
    frame:SetDimensions(564, 505)
    frame:SetAnchor(TOPLEFT, contentAnchor, BOTTOMLEFT, 0, 12)
    frame:SetHidden(true)

    local cmdCard = CreateSectionCard(frame, "KoSGroupCmdCard", 564, 132, TOPLEFT, frame, TOPLEFT, 0, 0, 0.76)

    local header = wm:CreateControl("KoSGroupHeader", cmdCard, CT_LABEL)
    header:SetFont("ZoFontWinH4")
    header:SetAnchor(TOPLEFT, cmdCard, TOPLEFT, 12, 8)
    header:SetText("|cE9B824GROUP COMMANDS & ROLE SELECTION|r")

    local statusLabel = wm:CreateControl("KoSGroupStatusLabel", cmdCard, CT_LABEL)
    statusLabel:SetFont("ZoFontGame")
    statusLabel:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 4)
    statusLabel:SetText("|cA39B8BNot in a group|r")

    local readyBtn = wm:CreateControlFromVirtual("KoSReadyCheckBtn", cmdCard, "ZO_DefaultButton")
    readyBtn:SetDimensions(136, 28)
    readyBtn:SetAnchor(TOPLEFT, statusLabel, BOTTOMLEFT, 0, 6)
    readyBtn:SetText("Ready Check")
    StyleActionButton(readyBtn, true)
    readyBtn:SetHandler("OnClicked", function() self:StartReadyCheck() end)

    local regroupBtn = wm:CreateControlFromVirtual("KoSRegroupBtn", cmdCard, "ZO_DefaultButton")
    regroupBtn:SetDimensions(136, 28)
    regroupBtn:SetAnchor(LEFT, readyBtn, RIGHT, 6, 0)
    regroupBtn:SetText("Port to Crown")
    regroupBtn:SetHandler("OnClicked", function() self:RegroupAtLeader() end)

    local refreshGrpBtn = wm:CreateControlFromVirtual("KoSRefreshGrpBtn", cmdCard, "ZO_DefaultButton")
    refreshGrpBtn:SetDimensions(92, 28)
    refreshGrpBtn:SetAnchor(LEFT, regroupBtn, RIGHT, 6, 0)
    refreshGrpBtn:SetText("Refresh")
    StyleActionButton(refreshGrpBtn, false, true)
    refreshGrpBtn:SetHandler("OnClicked", function() self:RefreshGroupTools() end)

    local leaveBtn = wm:CreateControlFromVirtual("KoSLeaveGrpBtn", cmdCard, "ZO_DefaultButton")
    leaveBtn:SetDimensions(158, 28)
    leaveBtn:SetAnchor(LEFT, refreshGrpBtn, RIGHT, 6, 0)
    leaveBtn:SetText("Leave Group")
    leaveBtn:SetNormalFontColor(KOS_COLORS.crimson[1], KOS_COLORS.crimson[2], KOS_COLORS.crimson[3], 1)
    leaveBtn:SetHandler("OnClicked", function() self:DisbandOrLeaveGroup() end)

    local roleHeader = wm:CreateControl("KoSRoleHeader", cmdCard, CT_LABEL)
    roleHeader:SetFont("ZoFontGameSmall")
    roleHeader:SetAnchor(TOPLEFT, readyBtn, BOTTOMLEFT, 0, 11)
    roleHeader:SetColor(KOS_COLORS.muted[1], KOS_COLORS.muted[2], KOS_COLORS.muted[3], 1)
    roleHeader:SetText("Active Role:")

    local function CreateRolePill(roleKey, labelText, anchorTo, r, g, b, ar, ag, ab)
        local btn = wm:CreateControlFromVirtual("KoSRoleBtn_" .. roleKey, cmdCard, "ZO_DefaultButton")
        btn:SetDimensions(112, 26)
        btn:SetAnchor(LEFT, anchorTo, RIGHT, 8, 0)
        btn:SetText(labelText)
        btn:SetNormalFontColor(r, g, b, 1)

        local bg = wm:CreateControl("KoSRoleBG_" .. roleKey, btn, CT_BACKDROP)
        bg:SetAnchorFill(btn)
        bg:SetDrawLevel(0)
        bg:SetCenterColor(0.085, 0.085, 0.105, 0.65)
        bg:SetEdgeColor(0.35, 0.35, 0.42, 0.45)
        bg:SetEdgeTexture("", 1, 1, 1)

        btn:SetHandler("OnClicked", function() self:SetMyRole(roleKey) end)

        self.roleButtons[roleKey] = {
            btn = btn,
            bg = bg,
            idleR = r, idleG = g, idleB = b,
            activeR = ar, activeG = ag, activeB = ab,
        }
        return btn
    end

    local tankBtn = CreateRolePill("tank", "Tank", roleHeader, 0.65, 0.78, 1.00, 0.16, 0.20, 0.30)
    local healBtn = CreateRolePill("healer", "Healer", tankBtn, 0.357, 0.725, 0.533, 0.10, 0.22, 0.15)
    CreateRolePill("dps", "DPS", healBtn, 1.00, 0.557, 0.431, 0.30, 0.14, 0.11)

    AttachTooltip(self.roleButtons.tank.btn, "Set your LFG and group role to Tank. Click again if ESO has not updated it yet.")
    AttachTooltip(self.roleButtons.healer.btn, "Set your LFG and group role to Healer. Click again if ESO has not updated it yet.")
    AttachTooltip(self.roleButtons.dps.btn, "Set your LFG and group role to DPS. Click again if ESO has not updated it yet.")

    local rosterCard = CreateSectionCard(frame, "KoSGroupRosterCard", 564, 363, TOPLEFT, cmdCard, BOTTOMLEFT, 0, 10, 0.76)

    local rosterHeader = wm:CreateControl("KoSRosterHeader", rosterCard, CT_LABEL)
    rosterHeader:SetFont("ZoFontWinH4")
    rosterHeader:SetAnchor(TOPLEFT, rosterCard, TOPLEFT, 12, 8)
    rosterHeader:SetText("|cE9B824GROUP ROSTER (CLICK A MEMBER TO PORT)|r")

    local grpNextBtn = wm:CreateControlFromVirtual("KoSGroupNextBtn", rosterCard, "ZO_DefaultButton")
    grpNextBtn:SetDimensions(50, 20)
    grpNextBtn:SetAnchor(TOPRIGHT, rosterCard, TOPRIGHT, -12, 7)
    grpNextBtn:SetText(">")
    grpNextBtn:SetHidden(true)
    grpNextBtn:SetHandler("OnClicked", function()
        self.groupPage = (self.groupPage or 1) + 1
        self:RefreshGroupTools()
    end)

    local grpPageLabel = wm:CreateControl("KoSGroupPageLabel", rosterCard, CT_LABEL)
    grpPageLabel:SetFont("ZoFontGameSmall")
    grpPageLabel:SetDimensions(38, 18)
    grpPageLabel:SetAnchor(RIGHT, grpNextBtn, LEFT, -4, 0)
    grpPageLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    grpPageLabel:SetColor(0.88, 0.88, 0.90, 1)
    grpPageLabel:SetText("1/1")
    grpPageLabel:SetHidden(true)

    local grpPrevBtn = wm:CreateControlFromVirtual("KoSGroupPrevBtn", rosterCard, "ZO_DefaultButton")
    grpPrevBtn:SetDimensions(50, 20)
    grpPrevBtn:SetAnchor(RIGHT, grpPageLabel, LEFT, -4, 0)
    grpPrevBtn:SetText("<")
    grpPrevBtn:SetHidden(true)
    grpPrevBtn:SetHandler("OnClicked", function()
        if (self.groupPage or 1) > 1 then
            self.groupPage = self.groupPage - 1
            self:RefreshGroupTools()
        end
    end)

    local listContainer = wm:CreateControl("KoSGroupListContainer", rosterCard, CT_CONTROL)
    listContainer:SetDimensions(540, 318)
    listContainer:SetAnchor(TOPLEFT, rosterHeader, BOTTOMLEFT, 0, 6)

    local emptyRosterLabel = wm:CreateControl("KoSEmptyRosterLabel", listContainer, CT_LABEL)
    emptyRosterLabel:SetFont("ZoFontGameSmall")
    emptyRosterLabel:SetDimensions(516, 48)
    emptyRosterLabel:SetAnchor(TOPLEFT, listContainer, TOPLEFT, 6, 10)
    emptyRosterLabel:SetColor(0.76, 0.76, 0.80, 1)
    emptyRosterLabel:SetText("You must be in a group to use group tools.\nOnce grouped, members appear here for quick port, leadership, and kick controls.")

    for i = 1, 12 do
        local row = wm:CreateControl("KoSGroupRow" .. i, listContainer, CT_BUTTON)
        row:SetDimensions(366, 22)
        row:SetAnchor(TOPLEFT, listContainer, TOPLEFT, 0, (i - 1) * 24)

        local highlight = wm:CreateControl("KoSGroupRowHL" .. i, row, CT_BACKDROP)
        highlight:SetAnchorFill(row)
        highlight:SetCenterColor(KOS_COLORS.rowHover[1], KOS_COLORS.rowHover[2], KOS_COLORS.rowHover[3], 0.55)
        highlight:SetEdgeColor(0, 0, 0, 0)
        highlight:SetEdgeTexture("", 1, 1, 1)
        highlight:SetHidden(true)

        local nameLabel = wm:CreateControl("KoSGroupRowName" .. i, row, CT_LABEL)
        nameLabel:SetFont("ZoFontGameSmall")
        nameLabel:SetDimensions(222, 20)
        nameLabel:SetAnchor(LEFT, row, LEFT, 4, 0)

        local zoneLabel = wm:CreateControl("KoSGroupRowZone" .. i, row, CT_LABEL)
        zoneLabel:SetFont("ZoFontGameSmall")
        zoneLabel:SetDimensions(134, 20)
        zoneLabel:SetAnchor(LEFT, nameLabel, RIGHT, 4, 0)
        zoneLabel:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.90)

        local leadBtn = wm:CreateControlFromVirtual("KoSGroupLeadBtn" .. i, listContainer, "ZO_DefaultButton")
        leadBtn:SetDimensions(84, 20)
        leadBtn:SetAnchor(LEFT, row, RIGHT, 4, 0)
        leadBtn:SetText("Make Lead")
        leadBtn:SetHandler("OnClicked", function()
            if row.memberData then
                self:PromoteMember(row.memberData)
                self:RefreshGroupTools()
            end
        end)

        local kickBtn = wm:CreateControlFromVirtual("KoSGroupKickBtn" .. i, listContainer, "ZO_DefaultButton")
        kickBtn:SetDimensions(80, 20)
        kickBtn:SetAnchor(LEFT, leadBtn, RIGHT, 4, 0)
        kickBtn:SetText("Kick")
        kickBtn:SetHandler("OnClicked", function()
            if row.memberData then
                self:KickMember(row.memberData)
                self:RefreshGroupTools()
            end
        end)

        row.nameLabel = nameLabel
        row.zoneLabel = zoneLabel
        row.leadBtn = leadBtn
        row.kickBtn = kickBtn

        row:SetHandler("OnMouseEnter", function() highlight:SetHidden(false) end)
        row:SetHandler("OnMouseExit", function() highlight:SetHidden(true) end)
        row:SetHandler("OnClicked", function(ctrl)
            if ctrl.memberData then
                self:PortToGroupMember(ctrl.memberData)
            end
        end)

        local origSetHidden = row.SetHidden
        row.SetHidden = function(selfRow, hidden)
            origSetHidden(selfRow, hidden)
            leadBtn:SetHidden(hidden)
            kickBtn:SetHidden(hidden)
        end

        self.groupMemberRows[i] = row
    end

    self.panels.group = {
        frame = frame,
        statusLabel = statusLabel,
        emptyRosterLabel = emptyRosterLabel,
        readyBtn = readyBtn,
        regroupBtn = regroupBtn,
        leaveBtn = leaveBtn,
        prevBtn = grpPrevBtn,
        nextBtn = grpNextBtn,
        pageLabel = grpPageLabel,
    }
end

function KoS:BuildPledgesPanel(win, contentAnchor)
    local wm = WINDOW_MANAGER
    local frame = wm:CreateControl("KoSPanelPledges", win, CT_CONTROL)
    frame:SetDimensions(564, 505)
    frame:SetAnchor(TOPLEFT, contentAnchor, BOTTOMLEFT, 0, 12)
    frame:SetHidden(true)

    local trackerCard = CreateSectionCard(frame, "KoSPledgeTrackerCard", 564, 453, TOPLEFT, frame, TOPLEFT, 0, 0, 0.76)

    local header = wm:CreateControl("KoSPledgeHeader", trackerCard, CT_LABEL)
    header:SetFont("ZoFontWinH4")
    header:SetDimensions(360, 22)
    header:SetAnchor(TOPLEFT, trackerCard, TOPLEFT, 12, 8)
    header:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    header:SetText("|cE9B824DAILY UNDAUNTED PLEDGES & QUEUE|r")

    local resetLabel = wm:CreateControl("KoSPledgeResetLabel", trackerCard, CT_LABEL)
    resetLabel:SetFont("ZoFontGameSmall")
    resetLabel:SetDimensions(230, 18)
    resetLabel:SetAnchor(TOPRIGHT, trackerCard, TOPRIGHT, -12, 10)
    resetLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    resetLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    resetLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    resetLabel:SetColor(KOS_COLORS.muted[1], KOS_COLORS.muted[2], KOS_COLORS.muted[3], 1)
    resetLabel:SetText("Resets " .. GetDailyPledgeResetShortLabel())
    local lastResetUpdate = GetFrameTimeSeconds()
    resetLabel:SetHandler("OnUpdate", function()
        local now = GetFrameTimeSeconds()
        if (now - lastResetUpdate) >= 15 then
            lastResetUpdate = now
            self:RefreshPledgeResetLabel()
        end
    end)

    local rankLabel = wm:CreateControl("KoSPledgeRankLabel", trackerCard, CT_LABEL)
    rankLabel:SetFont("ZoFontGame")
    rankLabel:SetDimensions(540, 18)
    rankLabel:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 2)
    rankLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    rankLabel:SetText("Undaunted: Checking...")

    local giverSlots = {}
    for idx, gInfo in ipairs(PLEDGE_QUEST_GIVERS) do
        local slot = wm:CreateControl("KoSPledgeGiverSlot" .. idx, trackerCard, CT_CONTROL)
        slot:SetDimensions(174, 40)
        slot:SetAnchor(TOPLEFT, rankLabel, BOTTOMLEFT, (idx - 1) * 183, 6)
        slot:SetMouseEnabled(true)

        local slotBG = wm:CreateControl("KoSPledgeGiverSlotBG" .. idx, slot, CT_BACKDROP)
        slotBG:SetAnchorFill(slot)
        slotBG:SetCenterColor(0.082, 0.082, 0.098, 0.78)
        slotBG:SetEdgeColor(KOS_COLORS.borderSoft[1], KOS_COLORS.borderSoft[2], KOS_COLORS.borderSoft[3], 0.40)
        slotBG:SetEdgeTexture("", 1, 1, 1)

        local nameLabel = wm:CreateControl("KoSPledgeGiverSlotName" .. idx, slot, CT_LABEL)
        nameLabel:SetFont("ZoFontGameSmall")
        nameLabel:SetDimensions(160, 16)
        nameLabel:SetAnchor(TOPLEFT, slot, TOPLEFT, 8, 4)
        nameLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        nameLabel:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
        nameLabel:SetText(gInfo.giver)

        local statusLabel = wm:CreateControl("KoSPledgeGiverSlotStatus" .. idx, slot, CT_LABEL)
        statusLabel:SetFont("ZoFontGameSmall")
        statusLabel:SetDimensions(160, 16)
        statusLabel:SetAnchor(TOPLEFT, slot, TOPLEFT, 8, 20)
        statusLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        statusLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        statusLabel:SetColor(KOS_COLORS.text[1], KOS_COLORS.text[2], KOS_COLORS.text[3], 1)
        statusLabel:SetText("Grab Pledge")

        slot.bg = slotBG
        slot.nameLabel = nameLabel
        slot.statusLabel = statusLabel
        slot.tooltipText = nil
        slot:SetHandler("OnMouseEnter", function(ctrl)
            if ctrl.tooltipText and ctrl.tooltipText ~= "" then
                InitializeTooltip(InformationTooltip, ctrl, TOP, 0, -4)
                SetTooltipText(InformationTooltip, ctrl.tooltipText)
            end
        end)
        slot:SetHandler("OnMouseExit", function()
            ClearTooltip(InformationTooltip)
        end)

        giverSlots[idx] = slot
    end

    -- Main action row: 98 + 6 + 150 + 6 + 130 + 6 + 144 = 540
    local mainRow = wm:CreateControl("KoSPledgeMainRow", trackerCard, CT_CONTROL)
    mainRow:SetDimensions(540, 28)
    mainRow:SetAnchor(TOPLEFT, giverSlots[1], BOTTOMLEFT, 0, 12)

    local diffToggleBtn = wm:CreateControlFromVirtual("KoSQueueDiffBtn", mainRow, "ZO_DefaultButton")
    diffToggleBtn:SetDimensions(98, 28)
    diffToggleBtn:SetAnchor(LEFT, mainRow, LEFT, 0, 0)
    diffToggleBtn:SetDrawLayer(DL_CONTROLS)
    diffToggleBtn:SetDrawLevel(5)
    diffToggleBtn:SetMouseEnabled(true)
    diffToggleBtn:SetHitInsets(0, 0, 0, 0)
    diffToggleBtn:SetText("|cEAE4D8Normal|r")
    StyleActionButton(diffToggleBtn, false)
    AttachTooltip(diffToggleBtn, "|cE9B824Queue Difficulty Mode|r\nClick to cycle: Normal -> Veteran -> Both (N+V).\n\n|c5BB988Both (N+V)|r queues Normal and Veteran specific pledges / Dungeon SP together (whichever pops first). Random Daily uses Normal.")
    diffToggleBtn:SetHandler("OnClicked", function() self:ToggleQueueDifficulty() end)

    local queuePledgesBtn = wm:CreateControlFromVirtual("KoSQueuePledgesBtn", mainRow, "ZO_DefaultButton")
    queuePledgesBtn:SetDimensions(150, 28)
    queuePledgesBtn:SetAnchor(LEFT, diffToggleBtn, RIGHT, 6, 0)
    queuePledgesBtn:SetDrawLayer(DL_CONTROLS)
    queuePledgesBtn:SetDrawLevel(5)
    queuePledgesBtn:SetMouseEnabled(true)
    queuePledgesBtn:SetHitInsets(0, 0, 0, 0)
    queuePledgesBtn:SetText("Queue Pledges")
    StyleActionButton(queuePledgesBtn, true)
    queuePledgesBtn:SetHandler("OnClicked", function() self:QueueActivePledges() end)

    local randomDailyBtn = wm:CreateControlFromVirtual("KoSQueueRandomBtn", mainRow, "ZO_DefaultButton")
    randomDailyBtn:SetDimensions(130, 28)
    randomDailyBtn:SetAnchor(LEFT, queuePledgesBtn, RIGHT, 6, 0)
    randomDailyBtn:SetDrawLayer(DL_CONTROLS)
    randomDailyBtn:SetDrawLevel(5)
    randomDailyBtn:SetMouseEnabled(true)
    randomDailyBtn:SetHitInsets(0, 0, 0, 0)
    randomDailyBtn:SetText("|cE9B824Random (N)|r")
    StyleActionButton(randomDailyBtn, false)
    randomDailyBtn:SetHandler("OnClicked", function() self:QueueRandomDailyDungeon() end)

    local questsSpBtn = wm:CreateControlFromVirtual("KoSQueueQuestsBtn", mainRow, "ZO_DefaultButton")
    questsSpBtn:SetDimensions(144, 28)
    questsSpBtn:SetAnchor(LEFT, randomDailyBtn, RIGHT, 6, 0)
    questsSpBtn:SetDrawLayer(DL_CONTROLS)
    questsSpBtn:SetDrawLevel(5)
    questsSpBtn:SetMouseEnabled(true)
    questsSpBtn:SetHitInsets(0, 0, 0, 0)
    questsSpBtn:SetText("Dungeon SP")
    StyleActionButton(questsSpBtn, false)
    AttachTooltip(questsSpBtn, "|cE9B824Queue Undone 4-Player Dungeon SP|r\nQueues unlocked group dungeons whose Skill Point quest is incomplete on this character.\n\n|cA39B8BSeparate from the overland Public SP tracker below.|r")
    questsSpBtn:SetHandler("OnClicked", function() self:QueueDungeonQuestsAndSkillPoints() end)

    -- Utility row: Activity Finder + Refresh (left), Port to Enclave (right)
    local utilRow = wm:CreateControl("KoSPledgeUtilRow", trackerCard, CT_CONTROL)
    utilRow:SetDimensions(540, 24)
    utilRow:SetAnchor(TOPLEFT, mainRow, BOTTOMLEFT, 0, 11)

    local openFinderBtn = wm:CreateControlFromVirtual("KoSOpenFinderBtn", utilRow, "ZO_DefaultButton")
    openFinderBtn:SetDimensions(150, 24)
    openFinderBtn:SetAnchor(LEFT, utilRow, LEFT, 0, 0)
    openFinderBtn:SetText("Open Activity Finder")
    StyleActionButton(openFinderBtn, false, true)
    openFinderBtn:SetHandler("OnClicked", function() self:OpenActivityFinderPledges() end)

    local refreshPledgeBtn = wm:CreateControlFromVirtual("KoSRefreshPledgeBtn", utilRow, "ZO_DefaultButton")
    refreshPledgeBtn:SetDimensions(72, 24)
    refreshPledgeBtn:SetAnchor(LEFT, openFinderBtn, RIGHT, 6, 0)
    refreshPledgeBtn:SetText("Refresh")
    StyleActionButton(refreshPledgeBtn, false, true)
    refreshPledgeBtn:SetHandler("OnClicked", function()
        if self.pledgesSubView == "publicsp" then
            self:RefreshPublicDungeons(true)
        else
            self:RefreshPledges()
        end
    end)

    local portEnclaveBtn = wm:CreateControlFromVirtual("KoSPortEnclaveBtn", utilRow, "ZO_DefaultButton")
    portEnclaveBtn:SetDimensions(150, 24)
    portEnclaveBtn:SetAnchor(RIGHT, utilRow, RIGHT, 0, 0)
    portEnclaveBtn:SetText("Port to Enclave")
    StyleActionButton(portEnclaveBtn, true)
    portEnclaveBtn:SetHandler("OnClicked", function(btnCtrl)
        if self:PortToUndauntedEnclave() then
            self:ShowClickFeedback(btnCtrl, "Porting to Undaunted Enclave...")
        else
            self:ShowClickFeedback(btnCtrl, "Select an Enclave city")
        end
    end)

    -- Conditional live Queue Status + Cancel line (visible ONLY while actively queued)
    local queueStatusBar = wm:CreateControl("KoSQueueStatusBar", trackerCard, CT_CONTROL)
    queueStatusBar:SetDimensions(540, 22)
    queueStatusBar:SetAnchor(TOPLEFT, utilRow, BOTTOMLEFT, 0, 9)
    queueStatusBar:SetHidden(true)

    local queueStatusLabel = wm:CreateControl("KoSQueueStatusLabel", queueStatusBar, CT_LABEL)
    queueStatusLabel:SetFont("ZoFontGameSmall")
    queueStatusLabel:SetDimensions(452, 22)
    queueStatusLabel:SetAnchor(LEFT, queueStatusBar, LEFT, 2, 0)
    queueStatusLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    queueStatusLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    queueStatusLabel:SetText("Queue: |cE9B824Searching...|r")

    local cancelQueueBtn = wm:CreateControlFromVirtual("KoSCancelQueueBtn", queueStatusBar, "ZO_DefaultButton")
    cancelQueueBtn:SetDimensions(80, 22)
    cancelQueueBtn:SetAnchor(RIGHT, queueStatusBar, RIGHT, 0, 0)
    cancelQueueBtn:SetText("|cD45555Cancel|r")
    StyleActionButton(cancelQueueBtn, false, true)
    cancelQueueBtn:SetHandler("OnClicked", function() self:CancelDungeonQueue() end)

    -- Header row with clean segmented toggle: Pledges | Public SP
    local activeHeader = wm:CreateControl("KoSActivePledgesHeader", trackerCard, CT_LABEL)
    activeHeader:SetFont("ZoFontWinH4")
    activeHeader:SetDimensions(348, 22)
    activeHeader:SetAnchor(TOPLEFT, queueStatusBar, BOTTOMLEFT, 0, 10)
    activeHeader:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    activeHeader:SetText("|cE9B824ACTIVE PLEDGE QUESTS|r")

    local subPledgesBtn = wm:CreateControlFromVirtual("KoSSubPledgesBtn", trackerCard, "ZO_DefaultButton")
    subPledgesBtn:SetDimensions(82, 22)
    subPledgesBtn:SetAnchor(LEFT, activeHeader, RIGHT, 8, 0)
    subPledgesBtn:SetDrawLayer(DL_CONTROLS)
    subPledgesBtn:SetDrawLevel(5)
    subPledgesBtn:SetMouseEnabled(true)
    subPledgesBtn:SetHitInsets(0, 0, 0, 0)
    subPledgesBtn:SetText("Pledges")
    StyleActionButton(subPledgesBtn, true)
    local subPledgesBar = wm:CreateControl("KoSSubPledgesBar", subPledgesBtn, CT_TEXTURE)
    subPledgesBar:SetDimensions(68, 2)
    subPledgesBar:SetAnchor(BOTTOM, subPledgesBtn, BOTTOM, 0, -1)
    subPledgesBar:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.95)
    subPledgesBtn:SetHandler("OnClicked", function() self:SetPledgesSubView("pledges") end)

    local subPublicBtn = wm:CreateControlFromVirtual("KoSSubPublicBtn", trackerCard, "ZO_DefaultButton")
    subPublicBtn:SetDimensions(96, 22)
    subPublicBtn:SetAnchor(LEFT, subPledgesBtn, RIGHT, 6, 0)
    subPublicBtn:SetDrawLayer(DL_CONTROLS)
    subPublicBtn:SetDrawLevel(5)
    subPublicBtn:SetMouseEnabled(true)
    subPublicBtn:SetHitInsets(0, 0, 0, 0)
    subPublicBtn:SetText("Public SP")
    StyleActionButton(subPublicBtn, false, true)
    local subPublicBar = wm:CreateControl("KoSSubPublicBar", subPublicBtn, CT_TEXTURE)
    subPublicBar:SetDimensions(82, 2)
    subPublicBar:SetAnchor(BOTTOM, subPublicBtn, BOTTOM, 0, -1)
    subPublicBar:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.95)
    subPublicBar:SetHidden(true)
    subPublicBtn:SetHandler("OnClicked", function() self:SetPledgesSubView("publicsp") end)

    -- Active Pledges list with proper 2-line wrapping + ellipsis (fixes clipped descriptions)
    local pledgeList = wm:CreateControl("KoSPledgeListContainer", trackerCard, CT_CONTROL)
    pledgeList:SetDimensions(540, 204)
    pledgeList:SetAnchor(TOPLEFT, activeHeader, BOTTOMLEFT, 0, 8)

    for i = 1, 6 do
        local row = wm:CreateControl("KoSPledgeRow" .. i, pledgeList, CT_CONTROL)
        row:SetDimensions(540, 46)
        row:SetAnchor(TOPLEFT, pledgeList, TOPLEFT, 0, (i - 1) * 48)
        row:SetMouseEnabled(true)

        local titleLabel = wm:CreateControl("KoSPledgeRowTitle" .. i, row, CT_LABEL)
        titleLabel:SetFont("ZoFontGameSmall")
        titleLabel:SetDimensions(532, 16)
        titleLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 2, 0)
        titleLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        titleLabel:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)

        local detailLabel = wm:CreateControl("KoSPledgeRowDetail" .. i, row, CT_LABEL)
        detailLabel:SetFont("ZoFontGameSmall")
        detailLabel:SetDimensions(532, 28)
        detailLabel:SetAnchor(TOPLEFT, titleLabel, BOTTOMLEFT, 0, 1)
        detailLabel:SetVerticalAlignment(TEXT_ALIGN_TOP)
        detailLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        detailLabel:SetColor(KOS_COLORS.text[1], KOS_COLORS.text[2], KOS_COLORS.text[3], 0.88)

        row:SetHandler("OnMouseEnter", function(ctrl)
            if ctrl.fullTooltip and ctrl.fullTooltip ~= "" then
                InitializeTooltip(InformationTooltip, ctrl, TOP, 0, -4)
                SetTooltipText(InformationTooltip, ctrl.fullTooltip)
            end
        end)
        row:SetHandler("OnMouseExit", function()
            ClearTooltip(InformationTooltip)
        end)

        row.titleLabel = titleLabel
        row.detailLabel = detailLabel
        row:SetHidden(true)
        self.pledgeRows[i] = row
    end

    local emptyLabel = wm:CreateControl("KoSPledgeEmptyLabel", pledgeList, CT_LABEL)
    emptyLabel:SetFont("ZoFontGameSmall")
    emptyLabel:SetDimensions(516, 68)
    emptyLabel:SetAnchor(CENTER, pledgeList, CENTER, 0, 0)
    emptyLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    emptyLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    emptyLabel:SetColor(0.80, 0.80, 0.84, 1)
    emptyLabel:SetText("No active Undaunted pledges in your journal.\nUse Port to Enclave or Activity Finder to grab today's pledges.\n|cA39B8BTip: Switch to Public SP above to track all 36 public dungeon skill points.|r")

    -- Public Dungeon SP tracker (shown in "publicsp" sub-view; expands cleanly into full 505px card)
    local publicFrame = wm:CreateControl("KoSPublicDungeonContainer", trackerCard, CT_CONTROL)
    publicFrame:SetDimensions(540, 286)
    publicFrame:SetAnchor(TOPLEFT, activeHeader, BOTTOMLEFT, 0, 8)
    publicFrame:SetHidden(true)

    local pdProgressLabel = wm:CreateControl("KoSPdProgressLabel", publicFrame, CT_LABEL)
    pdProgressLabel:SetFont("ZoFontGameSmall")
    pdProgressLabel:SetDimensions(188, 22)
    pdProgressLabel:SetAnchor(TOPLEFT, publicFrame, TOPLEFT, 2, 0)
    pdProgressLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    pdProgressLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    pdProgressLabel:SetMouseEnabled(true)
    pdProgressLabel:SetText("0/36 done  ·  36 left")
    pdProgressLabel:SetHandler("OnMouseEnter", function(ctrl)
        if ctrl.altTooltip then
            InitializeTooltip(InformationTooltip, ctrl, TOP, 0, -4)
            SetTooltipText(InformationTooltip, ctrl.altTooltip)
        end
    end)
    pdProgressLabel:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)

    local pdPortNextBtn = wm:CreateControlFromVirtual("KoSPdPortNextBtn", publicFrame, "ZO_DefaultButton")
    pdPortNextBtn:SetDimensions(76, 22)
    pdPortNextBtn:SetAnchor(LEFT, pdProgressLabel, RIGHT, 4, 0)
    pdPortNextBtn:SetDrawLayer(DL_CONTROLS)
    pdPortNextBtn:SetDrawLevel(5)
    pdPortNextBtn:SetMouseEnabled(true)
    pdPortNextBtn:SetHitInsets(0, 0, 0, 0)
    pdPortNextBtn:SetText("Port Next")
    StyleActionButton(pdPortNextBtn, true)
    pdPortNextBtn:SetHandler("OnClicked", function(btnCtrl)
        if self:PortToNextRemainingPublicDungeon() then
            self:ShowClickFeedback(btnCtrl, "Porting...")
        end
    end)
    pdPortNextBtn:SetHandler("OnMouseEnter", function(ctrl)
        if ctrl.nextTooltip then
            InitializeTooltip(InformationTooltip, ctrl, TOP, 0, -4)
            SetTooltipText(InformationTooltip, ctrl.nextTooltip)
        end
    end)
    pdPortNextBtn:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)

    local pdFilterBtn = wm:CreateControlFromVirtual("KoSPdFilterBtn", publicFrame, "ZO_DefaultButton")
    pdFilterBtn:SetDimensions(102, 22)
    pdFilterBtn:SetAnchor(LEFT, pdPortNextBtn, RIGHT, 4, 0)
    pdFilterBtn:SetDrawLayer(DL_CONTROLS)
    pdFilterBtn:SetDrawLevel(5)
    pdFilterBtn:SetMouseEnabled(true)
    pdFilterBtn:SetHitInsets(0, 0, 0, 0)
    pdFilterBtn:SetText("Show: All")
    StyleActionButton(pdFilterBtn, false)
    pdFilterBtn:SetHandler("OnClicked", function() self:TogglePublicDungeonFilter() end)

    local pdPrevBtn = wm:CreateControlFromVirtual("KoSPdPrevBtn", publicFrame, "ZO_DefaultButton")
    pdPrevBtn:SetDimensions(56, 22)
    pdPrevBtn:SetAnchor(LEFT, pdFilterBtn, RIGHT, 4, 0)
    pdPrevBtn:SetDrawLayer(DL_CONTROLS)
    pdPrevBtn:SetDrawLevel(5)
    pdPrevBtn:SetMouseEnabled(true)
    pdPrevBtn:SetHitInsets(0, 0, 0, 0)
    pdPrevBtn:SetText("< Prev")
    StyleActionButton(pdPrevBtn, false, true)
    pdPrevBtn:SetHandler("OnClicked", function()
        if self.publicDungeonPage > 1 then
            self.publicDungeonPage = self.publicDungeonPage - 1
            self:RefreshPublicDungeons()
        end
    end)

    local pdPageLabel = wm:CreateControl("KoSPdPageLabel", publicFrame, CT_LABEL)
    pdPageLabel:SetFont("ZoFontGameSmall")
    pdPageLabel:SetDimensions(34, 22)
    pdPageLabel:SetAnchor(LEFT, pdPrevBtn, RIGHT, 4, 0)
    pdPageLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    pdPageLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    pdPageLabel:SetText("1/4")

    local pdNextBtn = wm:CreateControlFromVirtual("KoSPdNextBtn", publicFrame, "ZO_DefaultButton")
    pdNextBtn:SetDimensions(56, 22)
    pdNextBtn:SetAnchor(LEFT, pdPageLabel, RIGHT, 4, 0)
    pdNextBtn:SetDrawLayer(DL_CONTROLS)
    pdNextBtn:SetDrawLevel(5)
    pdNextBtn:SetMouseEnabled(true)
    pdNextBtn:SetHitInsets(0, 0, 0, 0)
    pdNextBtn:SetText("Next >")
    StyleActionButton(pdNextBtn, false, true)
    pdNextBtn:SetHandler("OnClicked", function()
        self.publicDungeonPage = self.publicDungeonPage + 1
        self:RefreshPublicDungeons()
    end)

    local pdProgressTrack = wm:CreateControl("KoSPdProgressTrack", publicFrame, CT_BACKDROP)
    pdProgressTrack:SetDimensions(536, 5)
    pdProgressTrack:SetAnchor(TOPLEFT, publicFrame, TOPLEFT, 2, 24)
    pdProgressTrack:SetCenterColor(0.08, 0.08, 0.09, 0.95)
    pdProgressTrack:SetEdgeColor(0.435, 0.388, 0.278, 0.45)
    pdProgressTrack:SetEdgeTexture("", 1, 1, 1, 0)

    local pdProgressFill = wm:CreateControl("KoSPdProgressFill", pdProgressTrack, CT_TEXTURE)
    pdProgressFill:SetDimensions(4, 3)
    pdProgressFill:SetAnchor(LEFT, pdProgressTrack, LEFT, 1, 0)
    pdProgressFill:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.95)
    pdProgressFill:SetHidden(true)

    for i = 1, 9 do
        local row = wm:CreateControl("KoSPdRow" .. i, publicFrame, CT_CONTROL)
        row:SetDimensions(540, 25)
        row:SetAnchor(TOPLEFT, publicFrame, TOPLEFT, 0, 33 + (i - 1) * 27)
        row:SetMouseEnabled(true)
        row:SetHandler("OnMouseEnter", function(ctrl)
            if ctrl.statusTooltip then
                InitializeTooltip(InformationTooltip, ctrl, TOP, 0, -4)
                SetTooltipText(InformationTooltip, ctrl.statusTooltip)
            end
        end)
        row:SetHandler("OnMouseExit", function()
            ClearTooltip(InformationTooltip)
        end)

        local statusSlot = wm:CreateControl("KoSPdStatusSlot" .. i, row, CT_CONTROL)
        statusSlot:SetDimensions(28, 23)
        statusSlot:SetAnchor(LEFT, row, LEFT, 2, 0)

        local checkIcon = wm:CreateControl("KoSPdCheckIcon" .. i, statusSlot, CT_TEXTURE)
        checkIcon:SetDimensions(18, 18)
        checkIcon:SetAnchor(CENTER, statusSlot, CENTER, 0, 0)
        checkIcon:SetTexture("/esoui/art/cadwell/check.dds")
        checkIcon:SetColor(0.357, 0.725, 0.533, 1)
        checkIcon:SetHidden(true)

        local todoMarker = wm:CreateControl("KoSPdTodoMarker" .. i, statusSlot, CT_BACKDROP)
        todoMarker:SetDimensions(10, 10)
        todoMarker:SetAnchor(CENTER, statusSlot, CENTER, 0, 0)
        todoMarker:SetCenterColor(0, 0, 0, 0)
        todoMarker:SetEdgeColor(KOS_COLORS.border[1], KOS_COLORS.border[2], KOS_COLORS.border[3], 0.75)
        todoMarker:SetEdgeTexture("", 1, 1, 1, 0)

        local nameLabel = wm:CreateControl("KoSPdNameLabel" .. i, row, CT_LABEL)
        nameLabel:SetFont("ZoFontGameSmall")
        nameLabel:SetDimensions(468, 23)
        nameLabel:SetAnchor(LEFT, statusSlot, RIGHT, 6, 0)
        nameLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        nameLabel:SetText("")

        local portBtn = wm:CreateControl("KoSPdPortBtn" .. i, row, CT_BUTTON)
        portBtn:SetDimensions(30, 23)
        portBtn:SetAnchor(RIGHT, row, RIGHT, 0, 0)
        portBtn:SetDrawLayer(DL_CONTROLS)
        portBtn:SetDrawLevel(5)
        portBtn:SetMouseEnabled(true)
        local portBG = wm:CreateControl("KoSPdPortBG" .. i, portBtn, CT_BACKDROP)
        portBG:SetAnchorFill(portBtn)
        portBG:SetCenterColor(0.12, 0.12, 0.15, 0.85)
        portBG:SetEdgeColor(KOS_COLORS.border[1], KOS_COLORS.border[2], KOS_COLORS.border[3], 0.65)
        portBG:SetEdgeTexture("", 1, 1, 1)
        local portIcon = wm:CreateControl("KoSPdPortIcon" .. i, portBtn, CT_TEXTURE)
        portIcon:SetDimensions(17, 17)
        portIcon:SetAnchor(CENTER, portBtn, CENTER, 0, 0)
        portIcon:SetTexture("/esoui/art/icons/poi/poi_wayshrine_complete.dds")
        portBtn:SetHandler("OnMouseEnter", function(ctrl)
            if row.dungeonData then
                portBG:SetEdgeColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1.0)
                InitializeTooltip(InformationTooltip, ctrl, TOP, 0, -4)
                SetTooltipText(InformationTooltip, "Port to closest wayshrine for |cE9B824" .. row.dungeonData.name .. "|r")
            end
        end)
        portBtn:SetHandler("OnMouseExit", function()
            portBG:SetEdgeColor(KOS_COLORS.border[1], KOS_COLORS.border[2], KOS_COLORS.border[3], 0.65)
            ClearTooltip(InformationTooltip)
        end)
        row.portIcon = portIcon
        row.portBG = portBG
        portBtn:SetHandler("OnClicked", function(btnCtrl)
            if row.dungeonData then
                if self:PortToPublicDungeon(row.dungeonData) then
                    self:ShowClickFeedback(btnCtrl, "Porting to " .. row.dungeonData.zone .. "...")
                else
                    self:ShowClickFeedback(btnCtrl, "No port found")
                end
            end
        end)

        row.checkIcon = checkIcon
        row.todoMarker = todoMarker
        row.nameLabel = nameLabel
        row.portBtn = portBtn
        row:SetHidden(true)
        self.publicDungeonRows[i] = row
    end

    local pdEmptyLabel = wm:CreateControl("KoSPdEmptyLabel", publicFrame, CT_LABEL)
    pdEmptyLabel:SetFont("ZoFontGameSmall")
    pdEmptyLabel:SetDimensions(528, 40)
    pdEmptyLabel:SetAnchor(TOPLEFT, publicFrame, TOPLEFT, 4, 42)
    pdEmptyLabel:SetColor(0.76, 0.76, 0.80, 1)
    pdEmptyLabel:SetText("All public dungeon Skill Points are complete on this character!")
    pdEmptyLabel:SetHidden(true)

    -- Single-line Enclave Givers footer (cities + full details in tooltip)
    local giversCard = CreateSectionCard(frame, "KoSPledgeGiversCard", 564, 28, TOPLEFT, trackerCard, BOTTOMLEFT, 0, 6, 0.76)
    giversCard:SetMouseEnabled(true)

    local giversLabel = wm:CreateControl("KoSPledgeGiversLabel", giversCard, CT_LABEL)
    giversLabel:SetFont("ZoFontGameSmall")
    giversLabel:SetDimensions(540, 28)
    giversLabel:SetAnchor(LEFT, giversCard, LEFT, 12, 0)
    giversLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    giversLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    giversLabel:SetText("|cE9B824Enclave Givers:|r  Maj al-Ragath  •  Glirion the Redbeard  •  Urgarlag Chief-bane")

    local giversTooltip = "|cE9B824Undaunted Enclave Cities|r\nMournhold (Deshaan)  •  Wayrest (Stormhaven)  •  Elden Root (Grahtwood)\n\n|cA39B8BUse Port to Enclave to travel to your alliance's Enclave.|r"
    giversCard:SetHandler("OnMouseEnter", function(ctrl)
        InitializeTooltip(InformationTooltip, ctrl, TOP, 0, -4)
        SetTooltipText(InformationTooltip, giversTooltip)
    end)
    giversCard:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)

    -- Compact PvP strip: collapsed 34px / expanded 68px
    local pvpCard = CreateSectionCard(frame, "KoSBattlegroundCard", 564, 34, TOPLEFT, giversCard, BOTTOMLEFT, 0, 6, 0.76)

    local pvpHeader = wm:CreateControl("KoSBattlegroundHeader", pvpCard, CT_LABEL)
    pvpHeader:SetFont("ZoFontWinH4")
    pvpHeader:SetDimensions(190, 22)
    pvpHeader:SetAnchor(TOPLEFT, pvpCard, TOPLEFT, 12, 6)
    pvpHeader:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    pvpHeader:SetText("|cE9B824PVP BATTLEGROUNDS|r")

    local pvpToggleBtn = wm:CreateControlFromVirtual("KoSBattlegroundToggleBtn", pvpCard, "ZO_DefaultButton")
    pvpToggleBtn:SetDimensions(72, 22)
    pvpToggleBtn:SetAnchor(LEFT, pvpHeader, RIGHT, 10, 0)
    pvpToggleBtn:SetText("Show")
    StyleActionButton(pvpToggleBtn, false)
    pvpToggleBtn:SetHandler("OnClicked", function() self:TogglePvPStrip() end)

    local pvpSummaryLabel = wm:CreateControl("KoSBattlegroundSummaryLabel", pvpCard, CT_LABEL)
    pvpSummaryLabel:SetFont("ZoFontGameSmall")
    pvpSummaryLabel:SetDimensions(260, 22)
    pvpSummaryLabel:SetAnchor(LEFT, pvpToggleBtn, RIGHT, 8, 0)
    pvpSummaryLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    pvpSummaryLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    pvpSummaryLabel:SetText("")

    local bgDropdownBtn = wm:CreateControlFromVirtual("KoSBgDropdownBtn", pvpCard, "ZO_DefaultButton")
    bgDropdownBtn:SetDimensions(372, 26)
    bgDropdownBtn:SetAnchor(TOPLEFT, pvpCard, TOPLEFT, 12, 36)
    bgDropdownBtn:SetDrawLayer(DL_CONTROLS)
    bgDropdownBtn:SetDrawLevel(5)
    bgDropdownBtn:SetMouseEnabled(true)
    bgDropdownBtn:SetHitInsets(0, 0, 0, 0)
    bgDropdownBtn:SetText("Battlegrounds Loading...")
    StyleActionButton(bgDropdownBtn, false)
    bgDropdownBtn:SetHandler("OnClicked", function() self:ToggleBattlegroundDropdown() end)

    local bgDropdownArrow = wm:CreateControl("KoSBgDropdownArrow", bgDropdownBtn, CT_TEXTURE)
    bgDropdownArrow:SetDimensions(14, 14)
    bgDropdownArrow:SetAnchor(RIGHT, bgDropdownBtn, RIGHT, -8, 0)
    bgDropdownArrow:SetTexture("/esoui/art/buttons/scrollbox_downarrow_up.dds")
    bgDropdownArrow:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
    bgDropdownArrow:SetDrawLayer(DL_CONTROLS)
    bgDropdownArrow:SetDrawLevel(6)

    -- Click-outside catcher & opaque floating menu matching expanded dropdown button width
    local bgDropdownCatcher = wm:CreateControl("KoSBgDropdownCatcher", win, CT_BUTTON)
    bgDropdownCatcher:SetAnchorFill(win)
    bgDropdownCatcher:SetDrawLayer(DL_OVERLAY)
    bgDropdownCatcher:SetDrawTier(DT_HIGH)
    bgDropdownCatcher:SetDrawLevel(90)
    bgDropdownCatcher:SetMouseEnabled(true)
    bgDropdownCatcher:SetHidden(true)
    bgDropdownCatcher:SetHandler("OnClicked", function() self:CloseBattlegroundDropdown() end)

    local bgDropdownMenu = wm:CreateControl("KoSBgDropdownMenu", win, CT_BACKDROP)
    bgDropdownMenu:SetDimensions(372, 104)
    bgDropdownMenu:SetAnchor(TOPLEFT, bgDropdownBtn, BOTTOMLEFT, 0, 2)
    bgDropdownMenu:SetCenterColor(KOS_COLORS.dropdownBG[1], KOS_COLORS.dropdownBG[2], KOS_COLORS.dropdownBG[3], 1.0)
    bgDropdownMenu:SetEdgeColor(KOS_COLORS.border[1], KOS_COLORS.border[2], KOS_COLORS.border[3], 0.92)
    bgDropdownMenu:SetEdgeTexture("", 1, 1, 1)
    bgDropdownMenu:SetDrawLayer(DL_OVERLAY)
    bgDropdownMenu:SetDrawTier(DT_HIGH)
    bgDropdownMenu:SetDrawLevel(100)
    bgDropdownMenu:SetMouseEnabled(true)
    bgDropdownMenu:SetHidden(true)

    local bgDropdownOptions = {}
    for i = 1, 10 do
        local optBtn = wm:CreateControl("KoSBgDropdownOption" .. i, bgDropdownMenu, CT_BUTTON)
        optBtn:SetDimensions(364, 24)
        optBtn:SetAnchor(TOPLEFT, bgDropdownMenu, TOPLEFT, 4, 4 + ((i - 1) * 24))
        optBtn:SetDrawLayer(DL_OVERLAY)
        optBtn:SetDrawTier(DT_HIGH)
        optBtn:SetDrawLevel(102)
        optBtn:SetMouseEnabled(true)
        optBtn:SetHidden(true)

        local optHL = wm:CreateControl("KoSBgDropdownOptionHL" .. i, optBtn, CT_BACKDROP)
        optHL:SetAnchorFill(optBtn)
        optHL:SetCenterColor(KOS_COLORS.rowSelect[1], KOS_COLORS.rowSelect[2], KOS_COLORS.rowSelect[3], 1.0)
        optHL:SetEdgeColor(0, 0, 0, 0)
        optHL:SetEdgeTexture("", 1, 1, 1)
        optHL:SetDrawLayer(DL_OVERLAY)
        optHL:SetDrawTier(DT_HIGH)
        optHL:SetDrawLevel(101)
        optHL:SetHidden(true)

        local optLabel = wm:CreateControl("KoSBgDropdownOptionLabel" .. i, optBtn, CT_LABEL)
        optLabel:SetFont("ZoFontGameSmall")
        optLabel:SetDimensions(350, 24)
        optLabel:SetAnchor(LEFT, optBtn, LEFT, 6, 0)
        optLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        optLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        optLabel:SetDrawLayer(DL_OVERLAY)
        optLabel:SetDrawTier(DT_HIGH)
        optLabel:SetDrawLevel(104)
        optLabel:SetColor(KOS_COLORS.text[1], KOS_COLORS.text[2], KOS_COLORS.text[3], 1)

        local opt = {
            btn = optBtn,
            highlight = optHL,
            label = optLabel,
            bgName = nil,
            isLocked = false,
            isSelected = false,
        }
        optBtn:SetHandler("OnMouseEnter", function()
            if opt.isLocked then return end
            optHL:SetCenterColor(KOS_COLORS.rowHover[1], KOS_COLORS.rowHover[2], KOS_COLORS.rowHover[3], 1.0)
            optHL:SetHidden(false)
        end)
        optBtn:SetHandler("OnMouseExit", function()
            if opt.isSelected then
                optHL:SetCenterColor(KOS_COLORS.rowSelect[1], KOS_COLORS.rowSelect[2], KOS_COLORS.rowSelect[3], 1.0)
                optHL:SetHidden(false)
            else
                optHL:SetHidden(true)
            end
        end)
        optBtn:SetHandler("OnClicked", function()
            if opt.isLocked then return end
            if opt.bgName then
                self:SelectBattlegroundByName(opt.bgName)
            else
                self:CloseBattlegroundDropdown()
            end
        end)
        bgDropdownOptions[i] = opt
    end

    local queueBgBtn = wm:CreateControlFromVirtual("KoSQueueBgBtn", pvpCard, "ZO_DefaultButton")
    queueBgBtn:SetDimensions(150, 26)
    queueBgBtn:SetAnchor(LEFT, bgDropdownBtn, RIGHT, 6, 0)
    queueBgBtn:SetDrawLayer(DL_CONTROLS)
    queueBgBtn:SetDrawLevel(5)
    queueBgBtn:SetMouseEnabled(true)
    queueBgBtn:SetHitInsets(0, 0, 0, 0)
    queueBgBtn:SetText("Queue BG")
    StyleActionButton(queueBgBtn, false)
    queueBgBtn:SetHandler("OnClicked", function() self:QueueSelectedBattleground() end)

    self.panels.pledges = {
        frame = frame,
        trackerCard = trackerCard,
        giversCard = giversCard,
        giversLabel = giversLabel,
        pvpCard = pvpCard,
        pvpHeader = pvpHeader,
        pvpToggleBtn = pvpToggleBtn,
        pvpSummaryLabel = pvpSummaryLabel,
        activeHeader = activeHeader,
        subPledgesBtn = subPledgesBtn,
        subPledgesBar = subPledgesBar,
        subPublicBtn = subPublicBtn,
        subPublicBar = subPublicBar,
        header = header,
        resetLabel = resetLabel,
        rankLabel = rankLabel,
        giverSlots = giverSlots,
        mainRow = mainRow,
        utilRow = utilRow,
        openFinderBtn = openFinderBtn,
        refreshPledgeBtn = refreshPledgeBtn,
        portEnclaveBtn = portEnclaveBtn,
        queuePledgesBtn = queuePledgesBtn,
        questsSpBtn = questsSpBtn,
        pledgeList = pledgeList,
        publicFrame = publicFrame,
        pdProgressLabel = pdProgressLabel,
        pdProgressFill = pdProgressFill,
        pdPortNextBtn = pdPortNextBtn,
        pdFilterBtn = pdFilterBtn,
        pdPrevBtn = pdPrevBtn,
        pdPageLabel = pdPageLabel,
        pdNextBtn = pdNextBtn,
        pdEmptyLabel = pdEmptyLabel,
        emptyLabel = emptyLabel,
        diffToggleBtn = diffToggleBtn,
        randomDailyBtn = randomDailyBtn,
        bgDropdownBtn = bgDropdownBtn,
        bgDropdownArrow = bgDropdownArrow,
        bgDropdownCatcher = bgDropdownCatcher,
        bgDropdownMenu = bgDropdownMenu,
        bgDropdownOptions = bgDropdownOptions,
        queueBgBtn = queueBgBtn,
        queueStatusBar = queueStatusBar,
        queueStatusLabel = queueStatusLabel,
        cancelQueueBtn = cancelQueueBtn,
    }

    self:ApplyPledgesLayout()
end

function KoS:BuildVendorsPanel(win, contentAnchor)
    local wm = WINDOW_MANAGER
    local frame = wm:CreateControl("KoSPanelVendors", win, CT_CONTROL)
    frame:SetDimensions(564, 505)
    frame:SetAnchor(TOPLEFT, contentAnchor, BOTTOMLEFT, 0, 12)
    frame:SetHidden(true)

    local card = CreateSectionCard(frame, "KoSVendorsCard", 564, 505, TOPLEFT, frame, TOPLEFT, 0, 0, 0.76)

    local header = wm:CreateControl("KoSVendorsHeader", card, CT_LABEL)
    header:SetFont("ZoFontWinH4")
    header:SetAnchor(TOPLEFT, card, TOPLEFT, 12, 9)
    header:SetText("|cE9B824SPECIALTY VENDORS|r")

    local summaryLabel = wm:CreateControl("KoSVendorsSummary", card, CT_LABEL)
    summaryLabel:SetFont("ZoFontGameSmall")
    summaryLabel:SetAnchor(LEFT, header, RIGHT, 10, 0)
    summaryLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    summaryLabel:SetText("")

    local refreshBtn = wm:CreateControlFromVirtual("KoSRefreshVendorsBtn", card, "ZO_DefaultButton")
    refreshBtn:SetDimensions(104, 24)
    refreshBtn:SetAnchor(TOPRIGHT, card, TOPRIGHT, -12, 6)
    refreshBtn:SetText("Refresh")
    StyleActionButton(refreshBtn, false, true)
    refreshBtn:SetHandler("OnClicked", function(btnCtrl)
        self:ShowClickFeedback(btnCtrl, "Refreshing vendor destinations...")
        self:RefreshVendors(true)
    end)

    local listContainer = wm:CreateControl("KoSVendorsList", card, CT_CONTROL)
    listContainer:SetDimensions(540, 456)
    listContainer:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 10)

    for idx, vendor in ipairs(SPECIALTY_VENDORS) do
        local row = wm:CreateControl("KoSVendorRow" .. idx, listContainer, CT_BUTTON)
        row:SetDimensions(540, 35)
        row:SetAnchor(TOPLEFT, listContainer, TOPLEFT, 0, (idx - 1) * 37)
        row:SetMouseEnabled(true)

        local rowBG = wm:CreateControl("KoSVendorRowBG" .. idx, row, CT_BACKDROP)
        rowBG:SetAnchorFill(row)
        rowBG:SetCenterColor(0.075, 0.075, 0.095, 0.72)
        rowBG:SetEdgeColor(0.36, 0.33, 0.28, 0.32)
        rowBG:SetEdgeTexture("", 1, 1, 1)

        local titleLabel = wm:CreateControl("KoSVendorTitle" .. idx, row, CT_LABEL)
        titleLabel:SetFont("ZoFontGameSmall")
        titleLabel:SetDimensions(482, 15)
        titleLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 10, 3)
        titleLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        titleLabel:SetText(string.format("%s |cE9B824%s|r — |cA39B8B%s|r", vendor.badge, vendor.shortName or vendor.name, vendor.zoneName or ""))

        local statusLabel = wm:CreateControl("KoSVendorStatus" .. idx, row, CT_LABEL)
        statusLabel:SetFont("ZoFontGameSmall")
        statusLabel:SetDimensions(482, 14)
        statusLabel:SetAnchor(TOPLEFT, titleLabel, BOTTOMLEFT, 0, 1)
        statusLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        statusLabel:SetText("")

        -- Streamlined wayshrine / action icon button on the right instead of verbose "Port to ..." text
        local actionBtn = wm:CreateControl("KoSVendorActionBtn" .. idx, row, CT_BUTTON)
        actionBtn:SetDimensions(34, 28)
        actionBtn:SetAnchor(RIGHT, row, RIGHT, -8, 0)
        actionBtn:SetMouseEnabled(true)

        local btnBG = wm:CreateControl("KoSVendorActionBG" .. idx, actionBtn, CT_BACKDROP)
        btnBG:SetAnchorFill(actionBtn)
        btnBG:SetCenterColor(0.14, 0.14, 0.18, 0.90)
        btnBG:SetEdgeColor(KOS_COLORS.border[1], KOS_COLORS.border[2], KOS_COLORS.border[3], 0.75)
        btnBG:SetEdgeTexture("", 1, 1, 1)

        local shrineIcon = wm:CreateControl("KoSVendorShrineIcon" .. idx, actionBtn, CT_TEXTURE)
        shrineIcon:SetDimensions(22, 22)
        shrineIcon:SetAnchor(CENTER, actionBtn, CENTER, 0, 0)
        shrineIcon:SetTexture("/esoui/art/icons/poi/poi_wayshrine_complete.dds")

        local fallbackGlyph = wm:CreateControl("KoSVendorGlyph" .. idx, actionBtn, CT_LABEL)
        fallbackGlyph:SetFont("ZoFontWinH4")
        fallbackGlyph:SetAnchor(CENTER, actionBtn, CENTER, 0, 0)
        fallbackGlyph:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        fallbackGlyph:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        fallbackGlyph:SetText("")

        row.isHoverable = true
        row.baseCenter = { 0.14, 0.14, 0.18, 0.90 }
        row.baseEdge = { KOS_COLORS.border[1], KOS_COLORS.border[2], KOS_COLORS.border[3], 0.75 }
        row.actionTooltip = nil
        row.actionMode = nil

        local baseRowCenter = { 0.075, 0.075, 0.095, 0.72 }
        local baseRowEdge = { 0.36, 0.33, 0.28, 0.32 }
        local hoverRowCenter = { KOS_COLORS.rowHover[1], KOS_COLORS.rowHover[2], KOS_COLORS.rowHover[3], 0.62 }
        local hoverRowEdge = { KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.68 }

        row.tooltipBase = string.format(
            "|cE9B824%s|r\n%s  |cA39B8B%s|r\n%s\n%s",
            vendor.name, vendor.badge, vendor.zoneName or "", vendor.subLocation or "", vendor.schedule or ""
        )

        local function ShowVendorTooltip(anchorCtrl)
            local lines = { row.tooltipBase }
            if row.actionTooltip and row.actionTooltip ~= "" then
                table.insert(lines, "")
                table.insert(lines, "|cE9B824" .. row.actionTooltip .. "|r")
            end
            InitializeTooltip(InformationTooltip, anchorCtrl, TOP, 0, -4)
            SetTooltipText(InformationTooltip, table.concat(lines, "\n"))
        end

        local function SetRowHover(isHover)
            if isHover then
                rowBG:SetCenterColor(hoverRowCenter[1], hoverRowCenter[2], hoverRowCenter[3], hoverRowCenter[4])
                rowBG:SetEdgeColor(hoverRowEdge[1], hoverRowEdge[2], hoverRowEdge[3], hoverRowEdge[4])
            else
                rowBG:SetCenterColor(baseRowCenter[1], baseRowCenter[2], baseRowCenter[3], baseRowCenter[4])
                rowBG:SetEdgeColor(baseRowEdge[1], baseRowEdge[2], baseRowEdge[3], baseRowEdge[4])
            end
        end

        local function HandleVendorClick(btnCtrl)
            if self:PortToVendor(vendor) then
                local zLower = (vendor.zoneName or ""):lower()
                local label = (zLower == "imperial city" or zLower == "cyrodiil")
                    and ("Queued: " .. (vendor.zoneName or ""))
                    or ("Porting: " .. (vendor.name or ""))
                self:ShowClickFeedback(btnCtrl, label)
            else
                self:ShowClickFeedback(btnCtrl, "No direct port")
            end
        end

        row:SetHandler("OnMouseEnter", function(ctrl)
            SetRowHover(true)
            ShowVendorTooltip(ctrl)
        end)
        row:SetHandler("OnMouseExit", function()
            SetRowHover(false)
            ClearTooltip(InformationTooltip)
        end)
        row:SetHandler("OnClicked", function(ctrl)
            HandleVendorClick(ctrl)
        end)

        actionBtn:SetHandler("OnMouseEnter", function()
            if btnBG then
                btnBG:SetCenterColor(0.32, 0.12, 0.12, 0.98)
                btnBG:SetEdgeColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1.0)
            end
            SetRowHover(true)
            if shrineIcon and not shrineIcon:IsHidden() then
                shrineIcon:SetDimensions(25, 25)
            end
            ShowVendorTooltip(actionBtn)
        end)

        actionBtn:SetHandler("OnMouseExit", function()
            local c = row.hoverCenter or row.baseCenter
            local e = row.hoverEdge or row.baseEdge
            if btnBG and c and e then
                btnBG:SetCenterColor(c[1], c[2], c[3], c[4])
                btnBG:SetEdgeColor(e[1], e[2], e[3], e[4])
            end
            SetRowHover(false)
            if shrineIcon and not shrineIcon:IsHidden() then
                shrineIcon:SetDimensions(22, 22)
            end
            ClearTooltip(InformationTooltip)
        end)

        actionBtn:SetHandler("OnClicked", function(btnCtrl)
            HandleVendorClick(btnCtrl)
        end)

        row.statusLabel = statusLabel
        row.actionBtn = actionBtn
        row.btnBG = btnBG
        row.shrineIcon = shrineIcon
        row.fallbackGlyph = fallbackGlyph
        row.rowBG = rowBG
        self.vendorRows[idx] = row
    end

    self.panels.vendors = {
        frame = frame,
        summaryLabel = summaryLabel,
    }
end

function KoS:ApplyHubScale(scaleVal)
    local win = self.ui and self.ui.window
    if not win then return end

    -- Original baseline size (1.0) is fixed as the minimum; only scale larger (1.0, 1.15, 1.3)
    local s = tonumber(scaleVal) or 1.0
    if s < 1.0 then s = 1.0 end
    if s > 1.3 then s = 1.3 end

    if self.sv then
        self.sv.uiScale = s
    end

    if win.SetScale then
        win:SetScale(s)
    end

    if self.ui.scaleBtn then
        local pct = math.floor((s * 100) + 0.5)
        self.ui.scaleBtn:SetText(string.format("Size: %d%%", pct))
    end
end

function KoS:CycleHubScale()
    local cur = (self.sv and tonumber(self.sv.uiScale)) or 1.0
    local nextScale = 1.15
    if cur >= 1.29 then
        nextScale = 1.0
    elseif cur >= 1.14 then
        nextScale = 1.3
    else
        nextScale = 1.15
    end
    self:ApplyHubScale(nextScale)
    local pct = math.floor((nextScale * 100) + 0.5)
    ChatMsg(string.format("KoS Gaming Hub size set to |cE9B824%d%%|r (base 100%% is fixed minimum).", pct))
end

function KoS:CreateUI()
    local wm = WINDOW_MANAGER

    local win = wm:CreateTopLevelWindow("KoSGamingHubWindow")
    win:SetDimensions(600, 654)
    if win.SetDrawLayer then win:SetDrawLayer(DL_OVERLAY) end
    if win.SetDrawTier then win:SetDrawTier(DT_HIGH) end
    win:SetAnchor(self.sv.point, GuiRoot, self.sv.relPoint, self.sv.offsetX, self.sv.offsetY)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    win:SetHandler("OnHide", function()
        self:CloseBattlegroundDropdown()
        self:SyncMapBarSelection()
    end)

    win:SetHandler("OnMoveStop", function(control)
        local cx, cy = control:GetCenter()
        local gx, gy = GuiRoot:GetCenter()
        local ox = math.floor(((cx or gx) - (gx or 0)) + 0.5)
        local oy = math.floor(((cy or gy) - (gy or 0)) + 0.5)
        local isMapShowing = self.openedWithMap or (SCENE_MANAGER and (SCENE_MANAGER:IsShowing("worldMap") or SCENE_MANAGER:IsShowing("gamepad_worldMap")))
        if isMapShowing then
            self.sv.mapWinHasCustomPos = true
            self.sv.mapWinOffsetX = ox
            self.sv.mapWinOffsetY = oy
        else
            self.sv.point = CENTER
            self.sv.relPoint = CENTER
            self.sv.offsetX = ox
            self.sv.offsetY = oy
        end
        control:ClearAnchors()
        control:SetAnchor(CENTER, GuiRoot, CENTER, ox, oy)
    end)

    local bg = wm:CreateControl("KoSGamingHubWindowBG", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(KOS_COLORS.winBG[1], KOS_COLORS.winBG[2], KOS_COLORS.winBG[3], KOS_COLORS.winBG[4])
    bg:SetEdgeColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.88)
    bg:SetEdgeTexture("", 1, 1, 2)

    local topAccent = wm:CreateControl("KoSGamingHubTopAccent", win, CT_TEXTURE)
    topAccent:SetDimensions(596, 2)
    topAccent:SetAnchor(TOPLEFT, win, TOPLEFT, 2, 2)
    topAccent:SetColor(KOS_COLORS.crimson[1], KOS_COLORS.crimson[2], KOS_COLORS.crimson[3], 0.90)

    local headerCrestBadge = wm:CreateControl("KoSGamingHubHeaderCrest", win, CT_LABEL)
    headerCrestBadge:SetFont("ZoFontWinH3")
    headerCrestBadge:SetDimensions(44, 44)
    headerCrestBadge:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 12)
    headerCrestBadge:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    headerCrestBadge:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    local headerLogo = wm:CreateControl("KoSGamingHubHeaderLogo", win, CT_TEXTURE)
    headerLogo:SetDimensions(44, 44)
    headerLogo:SetAnchor(TOPLEFT, win, TOPLEFT, 16, 12)
    self:ConfigureLogoSlot(headerLogo, headerCrestBadge)
    self.ui.headerLogo = headerLogo

    local title = wm:CreateControl("KoSGamingHubTitle", win, CT_LABEL)
    title:SetFont("ZoFontWinH2")
    title:SetAnchor(LEFT, headerCrestBadge, RIGHT, 10, -8)
    title:SetText("|cA80303KoS|r |cEAE4D8Gaming Hub|r |cA39B8Bv" .. ADDON_VERSION .. "|r")

    local subtitle = wm:CreateControl("KoSGamingHubSubtitle", win, CT_LABEL)
    subtitle:SetFont("ZoFontGameSmall")
    subtitle:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 2)
    subtitle:SetText("|cA39B8BPrecision. Teamwork. Growth. — Kill On Sight Gaming|r")

    local closeBtn = wm:CreateControlFromVirtual("KoSGamingHubCloseBtn", win, "ZO_CloseButton")
    closeBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)
    closeBtn:SetHandler("OnClicked", function()
        self.openedWithMap = false
        win:SetHidden(true)
        self:SyncMapBarSelection()
    end)

    local scaleBtn = wm:CreateControlFromVirtual("KoSHubSizeBtn", win, "ZO_DefaultButton")
    scaleBtn:SetDimensions(92, 24)
    scaleBtn:SetAnchor(RIGHT, closeBtn, LEFT, -10, 0)
    scaleBtn:SetText("Size: 100%")
    StyleActionButton(scaleBtn, false)
    scaleBtn:SetHandler("OnClicked", function()
        self:CycleHubScale()
    end)
    self.ui.scaleBtn = scaleBtn

    local function CreateStyledTab(key, labelText, anchorPoint, anchorTarget, anchorRelPoint, offsetX, offsetY)
        local btn = wm:CreateControlFromVirtual("KoSTab_" .. key, win, "ZO_DefaultButton")
        btn:SetDimensions(108, 30)
        btn:SetAnchor(anchorPoint, anchorTarget, anchorRelPoint, offsetX, offsetY)
        btn:SetText(labelText)

        local tabBG = wm:CreateControl("KoSTabBG_" .. key, btn, CT_BACKDROP)
        tabBG:SetAnchorFill(btn)
        tabBG:SetCenterColor(0, 0, 0, 0)
        tabBG:SetEdgeColor(0, 0, 0, 0)
        tabBG:SetEdgeTexture("", 1, 1, 1)

        local bar = wm:CreateControl("KoSTabBar_" .. key, btn, CT_TEXTURE)
        bar:SetDimensions(100, 2)
        bar:SetAnchor(BOTTOM, btn, BOTTOM, 0, -1)
        bar:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.95)
        bar:SetHidden(true)

        btn:SetHandler("OnClicked", function() self:SelectTab(key) end)

        self.tabs[key] = btn
        self.tabBGs[key] = tabBG
        self.tabIndicators[key] = bar
        return btn
    end

    local tabGuildHalls = CreateStyledTab("guildhalls", "Guild Halls", TOPLEFT, headerCrestBadge, BOTTOMLEFT, 0, 12)
    local tabZonePorts = CreateStyledTab("zoneports", "Zone Ports", LEFT, tabGuildHalls, RIGHT, 6, 0)
    local tabVendors = CreateStyledTab("vendors", "Vendors", LEFT, tabZonePorts, RIGHT, 6, 0)
    local tabGroup = CreateStyledTab("group", "Group Tools", LEFT, tabVendors, RIGHT, 6, 0)
    CreateStyledTab("pledges", "Pledges", LEFT, tabGroup, RIGHT, 6, 0)

    self:BuildGuildHallsPanel(win, tabGuildHalls)
    self:BuildZonePortsPanel(win, tabGuildHalls)
    self:BuildVendorsPanel(win, tabGuildHalls)
    self:BuildGroupToolsPanel(win, tabGuildHalls)
    self:BuildPledgesPanel(win, tabGuildHalls)

    local initialTab = self.sv.activeTab or "guildhalls"
    if initialTab == "teleports" then initialTab = "guildhalls" end
    self:SelectTab(initialTab)
    self.ui.window = win
    local initialScale = (self.sv and tonumber(self.sv.uiScale)) or 1.0
    if initialScale < 1.0 then initialScale = 1.0 end
    self:ApplyHubScale(initialScale)
    self:CreateMapBar()
end

function KoS:SyncMapBarSelection()
    local isOpen = (self.ui and self.ui.window and not self.ui.window:IsHidden()) or false
    local activeKey = isOpen and (self.activeTab or (self.sv and self.sv.activeTab)) or nil
    for key, btn in pairs(self.mapBarButtons) do
        local isSelected = (activeKey ~= nil and key == activeKey)
        if isSelected then
            btn:SetNormalFontColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
        else
            btn:SetNormalFontColor(0.831, 0.800, 0.737, 1) -- #D4CCBC
        end
        if btn.activeBG then
            btn.activeBG:SetHidden(not isSelected)
        end
    end
    if self.ui and self.ui.mapBarChevronIcon then
        self.ui.mapBarChevronIcon:SetTexture(isOpen
            and "/esoui/art/buttons/scrollbox_uparrow_up.dds"
            or "/esoui/art/buttons/scrollbox_downarrow_up.dds")
    end
end

function KoS:CreateMapBar()
    local wm = WINDOW_MANAGER
    local bar = wm:CreateTopLevelWindow("KoSGamingHubMapBar")
    bar:SetDimensions(400, 38)
    if bar.SetDrawLayer then bar:SetDrawLayer(DL_OVERLAY) end
    if bar.SetDrawTier then bar:SetDrawTier(DT_HIGH) end
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:SetMouseEnabled(true)
    bar:SetHidden(true)
    bar:SetHandler("OnMoveStop", function(control)
        local cx, cy = control:GetCenter()
        local gx, gy = GuiRoot:GetCenter()
        local ox = math.floor(((cx or gx) - (gx or 0)) + 0.5)
        local oy = math.floor(((cy or gy) - (gy or 0)) + 0.5)
        if self.sv then
            self.sv.mapBarHasCustomPos = true
            self.sv.mapBarOffsetX = ox
            self.sv.mapBarOffsetY = oy
            self.sv.mapBarWidth = math.floor((control:GetWidth() or 400) + 0.5)
        end
        control:ClearAnchors()
        control:SetAnchor(CENTER, GuiRoot, CENTER, ox, oy)
    end)

    local bg = wm:CreateControl("KoSGamingHubMapBarBG", bar, CT_BACKDROP)
    bg:SetAnchorFill(bar)
    bg:SetCenterColor(0.043, 0.043, 0.051, 0.96) -- deep matte charcoal #0B0B0D
    bg:SetEdgeColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.88) -- crisp antique gold border
    bg:SetEdgeTexture("", 1, 1, 2)

    local topAccent = wm:CreateControl("KoSGamingHubMapBarTopAccent", bar, CT_TEXTURE)
    topAccent:SetHeight(2)
    topAccent:SetAnchor(TOPLEFT, bar, TOPLEFT, 2, 2)
    topAccent:SetAnchor(TOPRIGHT, bar, TOPRIGHT, -2, 2)
    topAccent:SetColor(KOS_COLORS.crimson[1], KOS_COLORS.crimson[2], KOS_COLORS.crimson[3], 0.90)

    -- Left brand button: crimson shield icon + bold warm-white KoS label
    local brandBtn = wm:CreateControl("KoSMapBarBrand", bar, CT_BUTTON)
    brandBtn:SetDimensions(52, 28)
    brandBtn:SetAnchor(LEFT, bar, LEFT, 12, 0)
    brandBtn:SetMouseEnabled(true)

    local shieldIcon = wm:CreateControl("KoSMapBarShield", brandBtn, CT_TEXTURE)
    shieldIcon:SetDimensions(16, 16)
    shieldIcon:SetAnchor(LEFT, brandBtn, LEFT, 0, 0)
    shieldIcon:SetTexture("/esoui/art/lfg/gamepad/lfg_roleicon_tank.dds")
    shieldIcon:SetColor(KOS_COLORS.crimson[1], KOS_COLORS.crimson[2], KOS_COLORS.crimson[3], 1) -- #A80303 KoS red
    local shieldW = shieldIcon:GetTextureFileDimensions()
    local hasShield = (type(shieldW) == "number" and shieldW > 0)
    if not hasShield then
        shieldIcon:SetTexture(KOS_LOGO_DDS_PATH)
        local lw = shieldIcon:GetTextureFileDimensions()
        hasShield = (type(lw) == "number" and lw > 0)
        if hasShield then
            shieldIcon:SetColor(1, 1, 1, 1)
        else
            shieldIcon:SetHidden(true)
        end
    end

    local brandLabel = wm:CreateControl("KoSMapBarBrandLabel", brandBtn, CT_LABEL)
    brandLabel:SetFont("ZoFontGameBold")
    brandLabel:SetText("KoS")
    brandLabel:SetColor(0.918, 0.894, 0.847, 1) -- #EAE4D8 warm white
    if hasShield then
        brandLabel:SetAnchor(LEFT, shieldIcon, RIGHT, 5, 0)
    else
        brandLabel:SetAnchor(LEFT, brandBtn, LEFT, 2, 0)
    end

    brandBtn:SetHandler("OnMouseEnter", function()
        brandLabel:SetColor(1, 1, 1, 1)
        if hasShield then
            shieldIcon:SetColor(0.840, 0.160, 0.160, 1)
        end
    end)
    brandBtn:SetHandler("OnMouseExit", function()
        brandLabel:SetColor(0.918, 0.894, 0.847, 1)
        if hasShield then
            shieldIcon:SetColor(KOS_COLORS.crimson[1], KOS_COLORS.crimson[2], KOS_COLORS.crimson[3], 1)
        end
    end)
    brandBtn:SetHandler("OnClicked", function()
        local mapOpen = SCENE_MANAGER:IsShowing("worldMap") or SCENE_MANAGER:IsShowing("gamepad_worldMap")
        if mapOpen and self:GetMapMode() == "compact_bar" then
            local win = self.ui.window
            if not win then return end
            if not win:IsHidden() then
                self.openedWithMap = false
                win:SetHidden(true)
            else
                self.openedWithMap = true
                self:SelectTab(self.activeTab or (self.sv and self.sv.activeTab) or "guildhalls")
                self:PositionExpandedWindowForMap()
                win:SetHidden(false)
            end
        else
            self:ToggleWindow(false)
        end
        self:SyncMapBarSelection()
    end)

    -- Right expand/collapse chevron button
    local chevronBtn = wm:CreateControl("KoSMapBarChevron", bar, CT_BUTTON)
    chevronBtn:SetDimensions(26, 26)
    chevronBtn:SetAnchor(RIGHT, bar, RIGHT, -10, 0)
    chevronBtn:SetMouseEnabled(true)

    local chevronIcon = wm:CreateControl("KoSMapBarChevronIcon", chevronBtn, CT_TEXTURE)
    chevronIcon:SetDimensions(14, 14)
    chevronIcon:SetAnchor(CENTER, chevronBtn, CENTER, 0, 0)
    chevronIcon:SetTexture("/esoui/art/buttons/scrollbox_downarrow_up.dds")
    chevronIcon:SetColor(0.784, 0.741, 0.655, 1) -- #C8BDA7
    chevronBtn:SetHandler("OnMouseEnter", function()
        chevronIcon:SetColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
    end)
    chevronBtn:SetHandler("OnMouseExit", function()
        chevronIcon:SetColor(0.784, 0.741, 0.655, 1)
    end)
    chevronBtn:SetHandler("OnClicked", function()
        local win = self.ui.window
        if not win then return end
        if not win:IsHidden() then
            self.openedWithMap = false
            win:SetHidden(true)
        else
            self.openedWithMap = true
            self:SelectTab(self.activeTab or (self.sv and self.sv.activeTab) or "guildhalls")
            self:PositionExpandedWindowForMap()
            win:SetHidden(false)
        end
        self:SyncMapBarSelection()
    end)

    -- Centered tab strip that flexes evenly across BeamMeUp widths
    local tabStrip = wm:CreateControl("KoSMapBarTabStrip", bar, CT_CONTROL)
    tabStrip:SetAnchor(TOPLEFT, brandBtn, TOPRIGHT, 4, -5)
    tabStrip:SetAnchor(BOTTOMRIGHT, chevronBtn, BOTTOMLEFT, -4, 5)

    local items = {
        { key = "guildhalls", label = "Halls",   width = 46 },
        { key = "zoneports",  label = "Ports",   width = 44 },
        { key = "vendors",    label = "Vendors", width = 62 },
        { key = "group",      label = "Group",   width = 48 },
        { key = "pledges",    label = "Pledges", width = 60 },
    }
    local gap = 8
    local totalTabsW = 0
    for idx, item in ipairs(items) do
        totalTabsW = totalTabsW + item.width + (idx > 1 and gap or 0)
    end

    local tabsInner = wm:CreateControl("KoSMapBarTabsInner", tabStrip, CT_CONTROL)
    tabsInner:SetDimensions(totalTabsW, 24)
    tabsInner:SetAnchor(CENTER, tabStrip, CENTER, 0, 0)

    local prev = nil
    for _, item in ipairs(items) do
        local b = wm:CreateControl("KoSMapBarBtn_" .. item.key, tabsInner, CT_BUTTON)
        b:SetDimensions(item.width, 24)
        if not prev then
            b:SetAnchor(LEFT, tabsInner, LEFT, 0, 0)
        else
            b:SetAnchor(LEFT, prev, RIGHT, gap, 0)
        end
        b:SetFont("ZoFontGame")
        b:SetText(item.label)
        b:SetNormalFontColor(0.831, 0.800, 0.737, 1)    -- #D4CCBC
        b:SetMouseOverFontColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)
        b:SetPressedFontColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 1)

        local activeBG = wm:CreateControl("KoSMapBarBtnBG_" .. item.key, b, CT_BACKDROP)
        activeBG:SetAnchorFill(b)
        activeBG:SetCenterColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.16)
        activeBG:SetEdgeColor(KOS_COLORS.gold[1], KOS_COLORS.gold[2], KOS_COLORS.gold[3], 0.55)
        activeBG:SetEdgeTexture("", 1, 1, 1)
        activeBG:SetDrawLevel(0)
        activeBG:SetHidden(true)
        b.activeBG = activeBG

        b:SetHandler("OnClicked", function()
            local win = self.ui.window
            if not win then return end
            if (not win:IsHidden()) and self.activeTab == item.key then
                self.openedWithMap = false
                win:SetHidden(true)
            else
                self.openedWithMap = true
                self:SelectTab(item.key)
                self:PositionExpandedWindowForMap()
                win:SetHidden(false)
            end
            self:SyncMapBarSelection()
        end)
        self.mapBarButtons[item.key] = b
        prev = b
    end

    self.ui.mapBar = bar
    self.ui.mapBarChevronIcon = chevronIcon
    self:SyncMapBarSelection()
end

local function FindBeamMeUpWindow()
    -- Check BeamMeUp's runtime table first, then fallback to known global frame names
    local bmuTable = rawget(_G, "BMU")
    if type(bmuTable) == "table" and type(bmuTable.win) == "table" then
        local ctrl = bmuTable.win.Main_Control or bmuTable.win.control
        if type(ctrl) == "userdata" and type(ctrl.GetBottom) == "function" and type(ctrl.GetLeft) == "function" and type(ctrl.IsHidden) == "function" then
            if not ctrl:IsHidden() then
                return ctrl
            end
        end
    end

    local candidates = {
        "BMU_Main_Control",
        "TeleporterWin",
        "BMU_MainWindow",
        "BeamMeUp_MainWindow",
        "BMU_Window",
        "BeamMeUpWindow",
        "BMU_Main_Window",
        "BMU_TopLevel",
    }
    for _, name in ipairs(candidates) do
        local ctrl = rawget(_G, name) or (WINDOW_MANAGER and WINDOW_MANAGER:GetControlByName(name))
        if type(ctrl) == "userdata" and type(ctrl.GetBottom) == "function" and type(ctrl.GetLeft) == "function" and type(ctrl.IsHidden) == "function" then
            if not ctrl:IsHidden() then
                return ctrl
            end
        end
    end
    return nil
end

function KoS:PositionMapBar()
    local bar = self.ui.mapBar
    if not bar then return end
    bar:ClearAnchors()

    -- If player dragged the slim bar to a custom spot, always honor it
    if self.sv and self.sv.mapBarHasCustomPos then
        local targetW = math.min(540, math.max(400, tonumber(self.sv.mapBarWidth) or 400))
        local ox = tonumber(self.sv.mapBarOffsetX) or 0
        local oy = tonumber(self.sv.mapBarOffsetY) or 0
        bar:SetWidth(targetW)
        bar:SetAnchor(CENTER, GuiRoot, CENTER, ox, oy)
        self.isDockedUnderBMU = false
        return
    end

    local gx, gy = GuiRoot:GetCenter()
    local barH = bar:GetHeight() or 38

    local bmu = FindBeamMeUpWindow()
    if bmu then
        local bmuW = (type(bmu.GetWidth) == "function") and bmu:GetWidth() or nil
        local bmuL = (type(bmu.GetLeft) == "function") and bmu:GetLeft() or nil
        local bmuB = (type(bmu.GetBottom) == "function") and bmu:GetBottom() or nil
        local targetW = (bmuW and bmuW >= 320) and math.min(540, math.max(400, bmuW)) or 400
        bar:SetWidth(targetW)
        if bmuL and bmuB then
            -- 24px gap clears BeamMeUp's outer dark backdrop cleanly
            local ox = math.floor(((bmuL + (targetW * 0.5)) - gx) + 0.5)
            local oy = math.floor(((bmuB + 24 + (barH * 0.5)) - gy) + 0.5)
            bar:SetAnchor(CENTER, GuiRoot, CENTER, ox, oy)
        else
            bar:SetAnchor(TOPLEFT, bmu, BOTTOMLEFT, 0, 24)
        end
        self.isDockedUnderBMU = true
        return
    end

    local fallbackW = 400
    bar:SetWidth(fallbackW)
    local mapL = ZO_WorldMap:GetLeft()
    local mapT = ZO_WorldMap:GetTop()
    if mapL and mapT then
        local centerX = (mapL < fallbackW + 20)
            and (mapL + 12 + (fallbackW * 0.5))
            or (mapL - 10 - (fallbackW * 0.5))
        local ox = math.floor((centerX - gx) + 0.5)
        local oy = math.floor(((mapT + (barH * 0.5)) - gy) + 0.5)
        bar:SetAnchor(CENTER, GuiRoot, CENTER, ox, oy)
        self.isDockedUnderBMU = false
        return
    end
    bar:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 16, 48)
    self.isDockedUnderBMU = false
end

function KoS:RestoreStandaloneWindowPosition()
    local win = self.ui and self.ui.window
    if not win then return end
    win:ClearAnchors()
    local point = (self.sv and self.sv.point) or CENTER
    local relPoint = (self.sv and self.sv.relPoint) or CENTER
    local ox = (self.sv and tonumber(self.sv.offsetX)) or 0
    local oy = (self.sv and tonumber(self.sv.offsetY)) or 0
    win:SetAnchor(point, GuiRoot, relPoint, ox, oy)
end

function KoS:PositionExpandedWindowForMap()
    local win = self.ui.window
    if not win then return end
    win:ClearAnchors()
    self.isDockedUnderBMU = false

    -- Always anchor directly to GuiRoot so dragging on the map never snaps back
    if self.sv and self.sv.mapWinHasCustomPos then
        local ox = tonumber(self.sv.mapWinOffsetX) or 0
        local oy = tonumber(self.sv.mapWinOffsetY) or 0
        win:SetAnchor(CENTER, GuiRoot, CENTER, ox, oy)
        return
    end

    local mode = self:GetMapMode()
    local gx, gy = GuiRoot:GetCenter()
    local winW, winH = win:GetDimensions()
    local scale = win.GetScale and win:GetScale() or 1.0
    local halfW = (winW * scale) * 0.5
    local halfH = (winH * scale) * 0.5

    if mode == "right_dock" then
        local right = ZO_WorldMapInfo:GetRight()
        local top = ZO_WorldMapInfo:GetTop()
        if right and top then
            local ox = math.floor(((right - 4 - halfW) - gx) + 0.5)
            local oy = math.floor(((top + 140 + halfH) - gy) + 0.5)
            win:SetAnchor(CENTER, GuiRoot, CENTER, ox, oy)
            return
        end
    end

    local left = ZO_WorldMap:GetLeft()
    local top = ZO_WorldMap:GetTop()
    if left and top then
        local ox = math.floor(((left + 12 + halfW) - gx) + 0.5)
        local oy = math.floor(((top + 12 + halfH) - gy) + 0.5)
        win:SetAnchor(CENTER, GuiRoot, CENTER, ox, oy)
        return
    end

    self:RestoreStandaloneWindowPosition()
end

function KoS:PositionUnderBeamMeUpOrDefault()
    self:PositionMapBar()
    if self:GetMapMode() == "full_panel" then
        self:PositionExpandedWindowForMap()
    end
end

function KoS:ApplyCurrentMapState()
    local mode = self:GetMapMode()
    local win = self.ui.window
    local bar = self.ui.mapBar
    if not win or not bar then return end

    if mode == "compact_bar" then
        self:PositionMapBar()
        bar:SetHidden(false)
        win:SetHidden(true)
        self.openedWithMap = false
        self:SyncMapBarSelection()
    elseif mode == "right_dock" then
        bar:SetHidden(true)
        self:PositionExpandedWindowForMap()
        win:SetHidden(false)
        self.openedWithMap = true
    elseif mode == "full_panel" then
        bar:SetHidden(true)
        self:PositionExpandedWindowForMap()
        win:SetHidden(false)
        self.openedWithMap = true
    else
        bar:SetHidden(true)
        win:SetHidden(true)
        self.openedWithMap = false
    end
end

function KoS:RegisterMapIntegration()
    if not self.ui or not self.ui.window or not self.ui.mapBar then return end

    if not self.mapBarFragment then
        local barFrag = ZO_SimpleSceneFragment:New(self.ui.mapBar)
        barFrag:SetConditional(function()
            return self:GetMapMode() == "compact_bar"
        end)
        barFrag:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_FRAGMENT_SHOWING and self:GetMapMode() == "compact_bar" then
                self:PositionMapBar()
                self:SyncMapBarSelection()
                zo_callLater(function()
                    if self:GetMapMode() == "compact_bar" and (SCENE_MANAGER:IsShowing("worldMap") or SCENE_MANAGER:IsShowing("gamepad_worldMap")) then
                        self:PositionMapBar()
                        self:SyncMapBarSelection()
                    end
                end, 100)
                zo_callLater(function()
                    if self:GetMapMode() == "compact_bar" and (SCENE_MANAGER:IsShowing("worldMap") or SCENE_MANAGER:IsShowing("gamepad_worldMap")) then
                        self:PositionMapBar()
                        self:SyncMapBarSelection()
                    end
                end, 300)
            elseif newState == SCENE_FRAGMENT_HIDING then
                self:CloseBattlegroundDropdown()
                if self.openedWithMap and self.ui.window and not self.ui.window:IsHidden() then
                    self.ui.window:SetHidden(true)
                end
                self.openedWithMap = false
                self.isDockedUnderBMU = false
                self:RestoreStandaloneWindowPosition()
                self:SyncMapBarSelection()
            end
        end)
        self.mapBarFragment = barFrag

        for _, sceneName in ipairs({ "worldMap", "gamepad_worldMap" }) do
            local scene = SCENE_MANAGER:GetScene(sceneName)
            if scene then
                scene:AddFragment(barFrag)
            end
        end
    end

    if not self.mapFragment then
        local fragment = ZO_SimpleSceneFragment:New(self.ui.window)
        fragment:SetConditional(function()
            local m = self:GetMapMode()
            return m == "right_dock" or m == "full_panel"
        end)
        self.mapFragment = fragment

        fragment:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_FRAGMENT_SHOWING then
                local m = self:GetMapMode()
                if m == "right_dock" or m == "full_panel" then
                    self.openedWithMap = true
                    self:SelectTab(self.activeTab or (self.sv and self.sv.activeTab) or "guildhalls")
                    self:PositionExpandedWindowForMap()
                end
            elseif newState == SCENE_FRAGMENT_HIDING then
                self:CloseBattlegroundDropdown()
                self.openedWithMap = false
                self.isDockedUnderBMU = false
                self:RestoreStandaloneWindowPosition()
                self:SyncMapBarSelection()
            end
        end)

        for _, sceneName in ipairs({ "worldMap", "gamepad_worldMap" }) do
            local scene = SCENE_MANAGER:GetScene(sceneName)
            if scene then
                scene:AddFragment(fragment)
            end
        end
    end
end

function KoS:ToggleWindow(fromKeybind)
    if not self.ui.window then return end
    local isHidden = self.ui.window:IsHidden()
    if isHidden then
        self.openedWithMap = false
        self.isDockedUnderBMU = false
        self:RestoreStandaloneWindowPosition()
        self:SelectTab(self.activeTab or self.sv.activeTab or "guildhalls")
        self.ui.window:SetHidden(false)
        if fromKeybind then
            ChatMsg("Opened |cE9B824KoS Gaming Hub|r.")
        end
    else
        self.openedWithMap = false
        self.isDockedUnderBMU = false
        self:CloseBattlegroundDropdown()
        self.ui.window:SetHidden(true)
    end
    self:SyncMapBarSelection()
end

function KoSGamingHub.ToggleHubFromKeybind()
    KoS:ToggleWindow(true)
end

local function OnAddonLoaded(event, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    KoS.sv = ZO_SavedVars:NewAccountWide("KoSGamingHub_SV", 1, nil, DEFAULTS, GetWorldName())
    if not KoS.sv.migratedV120 then
        if KoS.sv.autoOpenWithMap == false then
            KoS.sv.mapMode = "off"
        else
            KoS.sv.mapMode = "compact_bar"
        end
        KoS.sv.uiScale = 1.0
        KoS.sv.migratedV120 = true
    end
    if not KoS.sv.posFixedV120 then
        KoS.sv.point = CENTER
        KoS.sv.relPoint = CENTER
        KoS.sv.offsetX = 0
        KoS.sv.offsetY = 0
        KoS.sv.posFixedV120 = true
    end
    if not KoS.sv.mapMode or not MAP_MODE_LABELS[KoS.sv.mapMode] then
        KoS.sv.mapMode = "compact_bar"
    end
    if not KoS.sv.favoritesMigratedV109 then
        local normalizedPlayers = {}
        if KoS.sv.favoritePlayers then
            for name, pinned in pairs(KoS.sv.favoritePlayers) do
                if pinned == true and type(name) == "string" and name ~= "" then
                    normalizedPlayers[name:lower()] = true
                end
            end
        end
        KoS.sv.favoritePlayers = normalizedPlayers
        KoS.sv.favoriteZones = {}
        KoS.sv.favoritesMigratedV109 = true
    end
    if not KoS.sv.migratedV1211 then
        KoS.sv.publicDungeonDone = {}
        KoS.sv.publicDungeonSummaryByChar = {}
        KoS.sv.migratedV1211 = true
    end
    if KoS.sv.pledgesSubViewByChar then
        local savedSubView = KoS.sv.pledgesSubViewByChar[KoS:GetPublicDungeonCharKey()]
        if savedSubView == "publicsp" or savedSubView == "pledges" then
            KoS.pledgesSubView = savedSubView
        end
    end
    KoS:GetCompletedPledgesToday()
    KoS:CreateUI()
    KoS:CreateChatButton()
    KoS:RegisterMapIntegration()
    QueryCampaignSelectionData()

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_ZoneChange", EVENT_PLAYER_ACTIVATED, function()
        KoS:SyncChatButtonWithWindow()
        if KoS.ui.window and not KoS.ui.window:IsHidden() then
            if KoS.activeTab == "zoneports" then
                KoS:RefreshZonePorts(true)
            elseif KoS.activeTab == "vendors" then
                KoS:RefreshVendors()
            end
        end
    end)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_GroupUpdate", EVENT_GROUP_UPDATE, function()
        if KoS.ui.window and not KoS.ui.window:IsHidden() then
            if KoS.activeTab == "group" then
                KoS:RefreshGroupTools()
            elseif KoS.activeTab == "zoneports" then
                KoS:RefreshZonePorts(true)
            end
        end
    end)

    local function OnRoleStateChanged()
        if KoS.ui.window and not KoS.ui.window:IsHidden() then
            if KoS.activeTab == "group" then
                KoS:SyncRoleButtons()
            elseif KoS.activeTab == "pledges" then
                KoS:SyncQueueButtons()
            end
        end
    end

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_RoleUpdate", EVENT_GROUP_MEMBER_ROLE_CHANGED, function()
        if KoS.ui.window and not KoS.ui.window:IsHidden() then
            if KoS.activeTab == "group" then
                KoS:RefreshGroupTools()
            elseif KoS.activeTab == "pledges" then
                KoS:SyncQueueButtons()
            end
        end
    end)

    ZO_PostHook("UpdateSelectedLFGRole", OnRoleStateChanged)
    ZO_PostHook(PREFERRED_ROLES, "RefreshRoles", OnRoleStateChanged)

    ZO_PreHook("ZO_SceneManager_ToggleGameMenuBinding", function()
        local win = KoS.ui.window
        if not win or win:IsHidden() then
            return false
        end
        if KoS.openedWithMap and KoS:GetMapMode() == "compact_bar" then
            KoS.openedWithMap = false
            win:SetHidden(true)
            KoS:SyncMapBarSelection()
            return true
        end
        if KoS.openedWithMap or KoS.isDockedUnderBMU then
            return false
        end
        if SCENE_MANAGER:IsShowing("worldMap") or SCENE_MANAGER:IsShowing("gamepad_worldMap") then
            return false
        end
        KoS:ToggleWindow(false)
        return true
    end)

    local function OnQuestChanged()
        if KoS.ui.window and not KoS.ui.window:IsHidden() and KoS.activeTab == "pledges" then
            KoS:RefreshPledges()
        end
    end

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QuestUpdate", EVENT_QUEST_ADDED, OnQuestChanged)
    local function OnQuestRemoved(_, isCompleted, _, questName)
        if isCompleted == true and IsPledgeQuestName(questName) then
            KoS:RecordCompletedPledge(questName)
        end
        OnQuestChanged()
    end

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QuestRemoved", EVENT_QUEST_REMOVED, OnQuestRemoved)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QuestComplete", EVENT_QUEST_COMPLETE, OnQuestChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QuestCondition", EVENT_QUEST_CONDITION_COUNTER_CHANGED, OnQuestChanged)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_LFGStatus", EVENT_ACTIVITY_FINDER_STATUS_UPDATE, function()
        KoS:RefreshQueueStatus()
    end)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_SkillPoints", EVENT_SKILL_POINTS_CHANGED, function(_, pointsBefore, pointsNow, partialBefore, partialNow)
        KoS:HandleSkillPointsChangedForPublicDungeon(pointsBefore, pointsNow, partialBefore, partialNow)
    end)

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AchievementUpdated", EVENT_ACHIEVEMENT_UPDATED, function(_, achievementId)
        if GetAchievementPersistenceLevel(achievementId) == ACHIEVEMENT_PERSISTENCE_CHARACTER then
            KoS.publicDungeonScanDirty = true
            if KoS.ui.window and not KoS.ui.window:IsHidden() and KoS.activeTab == "pledges" and KoS.pledgesSubView == "publicsp" then
                KoS:RefreshPublicDungeons(true)
            end
        end
    end)

    SLASH_COMMANDS["/kos"] = function(args)
        local raw = tostring(args or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        if raw == "debug" then
            KoS:PrintQueueDiagnostics()
            return
        end
        KoS:ToggleWindow(false)
    end
    SLASH_COMMANDS["/kosgaming"] = function() KoS:ToggleWindow(false) end
    SLASH_COMMANDS["/kosmap"] = function(args) KoS:ToggleAutoOpenWithMap(args) end
    SLASH_COMMANDS["/kosresetbtn"] = function()
        if KoS.sv then
            KoS.sv.chatBtnOffsetX = 0
            KoS.sv.chatBtnOffsetY = 0
            KoS.sv.chatBtnUnlocked = false
        end
        KoS:SyncChatButtonWithWindow()
        ChatMsg("Reset chat button position above the chat window.")
    end

    SLASH_COMMANDS["/kosresetpos"] = function()
        if KoS.sv then
            KoS.sv.point = CENTER
            KoS.sv.relPoint = CENTER
            KoS.sv.offsetX = 0
            KoS.sv.offsetY = 0
            KoS.sv.mapWinHasCustomPos = false
            KoS.sv.mapWinOffsetX = 0
            KoS.sv.mapWinOffsetY = 0
            KoS.sv.mapBarHasCustomPos = false
            KoS.sv.mapBarOffsetX = 0
            KoS.sv.mapBarOffsetY = 0
            KoS.sv.mapBarWidth = 400
        end
        KoS:RestoreStandaloneWindowPosition()
        KoS:PositionMapBar()
        ChatMsg("Reset KoS hub window and compact map bar positions to defaults.")
    end

    SLASH_COMMANDS["/kossize"] = function(args)
        local raw = tostring(args or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if raw == "" then
            KoS:CycleHubScale()
            return
        end
        local num = tonumber(raw)
        if num then
            if num > 10 then num = num / 100 end
            if num < 1.0 then num = 1.0 end
            KoS:ApplyHubScale(num)
            local pct = math.floor(((KoS.sv and KoS.sv.uiScale) or 1.0) * 100 + 0.5)
            ChatMsg(string.format("KoS Gaming Hub size set to |cE9B824%d%%|r (base 100%% is fixed minimum).", pct))
        else
            ChatMsg("|cFFAA66Usage:|r /kossize [100|115|130] (or no argument to cycle).")
        end
    end

    SLASH_COMMANDS["/koshelp"] = function()
        ChatMsg("|cE9B824Kill On Sight Gaming (KoS) Hub Commands:|r")
        ChatMsg("|cE9B824/kos|r or |cE9B824/kosgaming|r — Toggle the KoS Gaming Hub window.")
        ChatMsg("|cE9B824/kos debug|r — Print live Activity Finder & dungeon SP queue diagnostics.")
        ChatMsg("|cE9B824/kosmap [bar|right|full|off]|r — Cycle or set map mode (default: compact bar).")
        ChatMsg("|cE9B824/kosresetpos|r — Reset hub window and map bar positions to defaults.")
        ChatMsg("|cE9B824/kosresetbtn|r — Reset the KoS chat launcher button above chat.")
        ChatMsg("|cE9B824/kossize [100|115|130]|r — Cycle or set larger hub size (100% base is fixed minimum).")
        ChatMsg("|cE9B824/koshelp|r — Show this command summary.")
    end

    ChatMsg("Loaded v" .. ADDON_VERSION .. " — Compact map bar enabled (/kosmap to change, /koshelp for commands).")
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
