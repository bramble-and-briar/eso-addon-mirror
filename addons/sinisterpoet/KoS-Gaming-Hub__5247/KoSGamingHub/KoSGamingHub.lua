local ADDON_NAME = "KoSGamingHub"
local ADDON_VERSION = "1.0.11"

local KOS_LOGO_DDS_PATH = "KoSGamingHub/Textures/kos_logo.dds"

ZO_CreateStringId("SI_BINDING_NAME_KOS_TOGGLE_HUB", "Toggle KoS Gaming Hub")

KoSGamingHub = {
    name = ADDON_NAME,
    version = ADDON_VERSION,
    ui = {},
    tabs = {},
    tabBGs = {},
    tabIndicators = {},
    panels = {},
    roleButtons = {},
    zoneModeButtons = {},
    zoneRows = {},
    groupMemberRows = {},
    pledgeRows = {},
    vendorRows = {},
    activeTab = "guildhalls",
    zonePage = 1,
    groupPage = 1,
    zoneFilterMode = "all",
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
    chatBtnUnlocked = false,
    chatBtnOffsetX = 0,
    chatBtnOffsetY = 0,
    activeTab = "guildhalls",
    autoOpenWithMap = true,
    favoriteZones = {},
    favoritePlayers = {},
    lastPortTarget = nil,
    uiScale = 1.0,
}

local GUILD_HOUSES = {
    {
        name = "Poet's House",
        owner = "@sinisterpoet",
        houseId = 114,
        desc = "Dueling, Basic Crafting Stations, Hangout & Event Spot",
        category = "Guild Hall",
        badge = "|cFFD700[Guild Hall]|r",
    },
    {
        name = "Ssyzyil's Crafting Hall",
        owner = "@Ssyzyil",
        houseId = 121,
        desc = "All Master Crafting Tables",
        category = "Crafting",
        badge = "|c66FF99[Crafting]|r",
    },
    {
        name = "Lady Souris' Crafting Hall",
        owner = "@LadySouris",
        houseId = 112,
        desc = "All Master Crafting Tables",
        category = "Crafting",
        badge = "|c66FF99[Crafting]|r",
    },
    {
        name = "Parse at Ssyzyil's House",
        owner = "@Ssyzyil",
        houseId = 29,
        desc = "Aetherian Well, Trial Dummy, Armory & Banker (Clean Parse)",
        category = "Parse",
        badge = "|cFF6666[Parse]|r",
    },
    {
        name = "SneakySnacks' Mundus House",
        owner = "@SneakySnacks",
        houseId = 57,
        desc = "All Mundus Stones",
        category = "Mundus",
        badge = "|c4DA6FF[Mundus]|r",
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
        badge = "|cFFD700[Luxury]|r",
        category = "Weekend",
    },
    {
        name = "Adhazabi Aba-daro (The Golden)",
        zoneName = "Cyrodiil",
        subLocation = "Alliance Base Gates (Western Elsweyr / Northern High Rock / Southern Morrowind)",
        schedule = "Fri 8:00 PM ET – Mon 8:00 AM ET (Weekend Only)",
        shortSchedule = "Fri–Mon Weekend",
        badge = "|cFFAA00[The Golden]|r",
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
        badge = "|c4DA6FF[IA Vendor]|r",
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
        badge = "|c4DA6FF[IA Vendor]|r",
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
        badge = "|cFF66CC[Event]|r",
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
        badge = "|cFF66CC[Indrik]|r",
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
        badge = "|cFF66CC[Event]|r",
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
        badge = "|c66FF99[Writs]|r",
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
        badge = "|c66FF99[Writs]|r",
        category = "Writs",
    },
    {
        name = "Tel Var General & Lockbox Merchants",
        zoneName = "Imperial City",
        subLocation = "Alliance Sewer Base (Tel Var Stones)",
        schedule = "Always Available",
        shortSchedule = "Always Open",
        badge = "|c9999FF[Tel Var]|r",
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
        badge = "|c66EEFF[Scribing]|r",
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
        badge = "|cEE88FF[Fargrave]|r",
        category = "Specialty",
    },
}

local PLEDGE_QUEST_GIVERS = {
    {
        giver = "Maj al-Ragath",
        location = "Undaunted Enclave (Mournhold / Wayrest / Elden Root)",
        focus = "Base Game & Early Dungeon Pledges",
    },
    {
        giver = "Glirion the Redbeard",
        location = "Undaunted Enclave (Mournhold / Wayrest / Elden Root)",
        focus = "Base Game Dungeon Pledges",
    },
    {
        giver = "Urgarlag Chief-bane",
        location = "Undaunted Enclave (Mournhold / Wayrest / Elden Root)",
        focus = "DLC & Veteran Pledge Rotation",
    },
}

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
    d("|cFF0000[KoS Hub]|r " .. tostring(text))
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
    card:SetCenterColor(0.09, 0.09, 0.12, bgAlpha or 0.78)
    card:SetEdgeColor(0.45, 0.37, 0.14, 0.55)
    card:SetEdgeTexture("", 1, 1, 1)
    return card
end

local function StyleActionButton(btn, isPrimary)
    if not btn then return end
    if isPrimary then
        btn:SetNormalFontColor(1.0, 0.84, 0.15, 1)
    else
        btn:SetNormalFontColor(0.92, 0.92, 0.95, 1)
    end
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
        ChatMsg(string.format("Unpinned player |cFFD700%s|r from favorites.", target.displayName))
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
        for _, entry in ipairs(self.cache.targets) do
            if entry.displayName and NormalizePlayerKey(entry.displayName) == plainKey then
                entry.isFavorite = nowPinned
            end
        end
        table.sort(self.cache.targets, CompareTeleportTargets)
        self:RenderZonePortRows(self.cache.targets)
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
    if RequestJumpToHouse and houseInfo and houseInfo.houseId then
        RequestJumpToHouse(houseInfo.houseId)
        return true
    end
    if JumpToHouse and houseInfo and houseInfo.houseId then
        JumpToHouse(houseInfo.houseId)
        return true
    end
    if HOUSING_EDITOR_STATE and HOUSING_EDITOR_STATE.JumpToHouse and houseInfo and houseInfo.houseId then
        HOUSING_EDITOR_STATE:JumpToHouse(houseInfo.houseId)
        return true
    end
    return false
end

function KoS:PortToHouse(houseInfo)
    if not houseInfo then return end

    if IsCurrentPlayerHouseOwner(houseInfo.owner) then
        ChatMsg(string.format("Traveling to your own house: |cFFD700%s|r...", houseInfo.name))
        if not PortToOwnHouse(houseInfo) then
            JumpToSpecificHouse(houseInfo.owner, houseInfo.houseId)
        end
        return
    end

    ChatMsg(string.format("Jumping to |cFFD700%s|r (%s)...", houseInfo.name, houseInfo.owner))
    JumpToSpecificHouse(houseInfo.owner, houseInfo.houseId)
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
        if nodeIndex then
            ChatMsg(string.format("|cFFD700%s|r is in |c00FFAA%s|r (ungrouped instance) — porting to closest wayshrine: |cFFD700%s|r...", target.displayName, target.zoneName, shrineName or "Wayshrine"))
            self:ShowClickFeedback(nil, "Wayshrine: " .. (shrineName or "Closest"))
            FastTravelToNode(nodeIndex)
            return
        end
        ChatMsg(string.format("|cFFD700%s|r is in |c00FFAA%s|r (ungrouped instance), and no matching zone wayshrine is unlocked yet.", target.displayName, target.zoneName))
        return
    end

    if isGroupedWith and target.displayName then
        ChatMsg(string.format("Jumping to group member |cFFD700%s|r in |c00FFAA%s|r...", target.displayName, target.zoneName))
        self:ShowClickFeedback(nil, "Group Port: " .. target.displayName)
        JumpToGroupMember(target.displayName)
        return
    end

    if target.source == "Friend" then
        ChatMsg(string.format("Jumping to friend |cFFD700%s|r in |c00FFAA%s|r...", target.displayName, target.zoneName))
        self:ShowClickFeedback(nil, "Friend Port: " .. target.zoneName)
        JumpToFriend(target.displayName)
        return
    end

    ChatMsg(string.format("Jumping to |cFFD700%s|r in |c00FFAA%s|r...", target.displayName, target.zoneName))
    self:ShowClickFeedback(nil, "Porting: " .. target.zoneName)
    JumpToGuildMember(target.displayName)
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
        ChatMsg(string.format("Queuing for |cFFD700%s|r (Imperial City)...", chosenName))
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
        ChatMsg(string.format("Queuing for Home Campaign: |cFFD700%s|r (Cyrodiil)...", cName))
        return true
    end

    local guestId = GetGuestCampaignId()
    if guestId > 0 then
        local cName = GetCampaignName(guestId)
        QueueForCampaign(guestId, false)
        ChatMsg(string.format("Queuing for Guest Campaign: |cFFD700%s|r (Cyrodiil)...", cName))
        return true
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
        ChatMsg(string.format("Queuing for |cFFD700%s|r (Cyrodiil)...", chosenName))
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
            return
        end
        ChatMsg("Could not auto-detect an Imperial City campaign—opening Alliance War menu.")
        SCENE_MANAGER:Show("campaignOverview")
        return
    end

    if zLower == "cyrodiil" then
        if self:QueueCyrodiilCampaign() then
            return
        end
        ChatMsg("Could not auto-detect a Cyrodiil campaign—opening Alliance War menu.")
        SCENE_MANAGER:Show("campaignOverview")
        return
    end

    -- Direct wayshrine recall to the exact closest wayshrine for this vendor
    local nodeIndex, shrineName, targetZone = self:ResolveVendorWayshrine(vendorInfo)
    if not nodeIndex then
        -- Refresh cached node discovery state once in case the player unlocked a wayshrine this session
        self:GetFastTravelNodesCache(true)
        nodeIndex, shrineName, targetZone = self:ResolveVendorWayshrine(vendorInfo)
    end
    if nodeIndex then
        ChatMsg(string.format("Porting directly to |cFFD700%s|r for |c00FFAA%s|r...", shrineName or "Closest Wayshrine", vendorInfo.name))
        FastTravelToNode(nodeIndex)
        return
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
        ChatMsg(string.format("Wayshrine locked for |c00FFAA%s|r — porting to |c00FFAA%s|r via |cFFD700%s|r (%s)...", vendorInfo.name, searchZone, target.displayName, target.source))
        self:PortToPlayer(target)
        return
    end

    ChatMsg(string.format("Wayshrine locked for |c00FFAA%s|r and no online player in |c00FFAA%s|r. Opening |cFFD700Zone Ports|r...", vendorInfo.name, searchZone))
    self:SelectTab("zoneports")
    if self.panels.zoneports and self.panels.zoneports.searchBox then
        self.panels.zoneports.searchBox:SetText(searchZone)
    end
end

local function SetVendorRowIcon(row, mode, active)
    if not row or not row.actionBtn then return end
    if active then
        row.hoverCenter = { 0.24, 0.08, 0.08, 0.92 }
        row.hoverEdge = { 0.95, 0.76, 0.20, 0.95 }
    else
        row.hoverCenter = { 0.10, 0.10, 0.13, 0.80 }
        row.hoverEdge = { 0.35, 0.35, 0.42, 0.50 }
    end
    if row.btnBG then
        row.btnBG:SetCenterColor(row.hoverCenter[1], row.hoverCenter[2], row.hoverCenter[3], row.hoverCenter[4])
        row.btnBG:SetEdgeColor(row.hoverEdge[1], row.hoverEdge[2], row.hoverEdge[3], row.hoverEdge[4])
    end

    if mode == "wayshrine" then
        if row.shrineIcon then
            row.shrineIcon:SetTexture("/esoui/art/icons/poi/poi_wayshrine_complete.dds")
            row.shrineIcon:SetColor(1, 0.85, 0.25, 1)
            row.shrineIcon:SetHidden(false)
        end
        if row.fallbackGlyph then row.fallbackGlyph:SetHidden(true) end
    elseif mode == "queue" then
        if row.shrineIcon then
            row.shrineIcon:SetTexture("/esoui/art/icons/poi/poi_wayshrine_complete.dds")
            row.shrineIcon:SetColor(0.40, 1.0, 0.65, 1)
            row.shrineIcon:SetHidden(false)
        end
        if row.fallbackGlyph then row.fallbackGlyph:SetHidden(true) end
    elseif mode == "player" then
        if row.shrineIcon then
            row.shrineIcon:SetTexture("/esoui/art/icons/poi/poi_wayshrine_complete.dds")
            row.shrineIcon:SetColor(1.0, 0.80, 0.35, 1)
            row.shrineIcon:SetHidden(false)
        end
        if row.fallbackGlyph then row.fallbackGlyph:SetHidden(true) end
    else
        if row.shrineIcon then row.shrineIcon:SetHidden(true) end
        if row.fallbackGlyph then
            row.fallbackGlyph:SetColor(0.65, 0.65, 0.72, 1)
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
                row.statusLabel:SetText("|c66FF99Auto-Queue:|r Alliance Sewer Base" .. schedTag)
                SetVendorRowIcon(row, "queue", true)
            elseif zLower == "cyrodiil" then
                readyCount = readyCount + 1
                local homeId = GetAssignedCampaignId()
                local cLabel = (homeId > 0 and GetCampaignName(homeId)) or "Cyrodiil"
                row.statusLabel:SetText("|c66FF99Auto-Queue:|r " .. cLabel .. schedTag)
                SetVendorRowIcon(row, "queue", true)
            elseif nodeIndex then
                readyCount = readyCount + 1
                row.statusLabel:SetText("|c66FF99Wayshrine:|r " .. (shrineName or "Closest Wayshrine") .. schedTag)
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
                    row.statusLabel:SetText(string.format("|cFFCC66Player Port:|r %s (%s)%s", target.displayName, fallbackZone, schedTag))
                    SetVendorRowIcon(row, "player", true)
                else
                    row.statusLabel:SetText(string.format("|c9999A4Shrine locked (%s)%s|r", fallbackZone, schedTag))
                    SetVendorRowIcon(row, "locked", false)
                end
            end
        end
    end

    if panel.summaryLabel then
        panel.summaryLabel:SetText(string.format("|c66FF99%d / %d Ready|r", readyCount, #SPECIALTY_VENDORS))
    end
end

local function GetRoleBadge(isDps, isHealer, isTank)
    if isTank then return "|c4DA6FF[Tank]|r" end
    if isHealer then return "|c66FF99[Healer]|r" end
    if isDps then return "|cFF6666[DPS]|r" end
    return "|cAAAAAA[Member]|r"
end

function KoS:GetMyCurrentRoleKey()
    local role = GetSelectedLFGRole()
    if role == LFG_ROLE_TANK then return "tank" end
    if role == LFG_ROLE_HEAL then return "healer" end
    if role == LFG_ROLE_DPS then return "dps" end
    return nil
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
            local unitTag = GetGroupUnitTagByIndex and GetGroupUnitTagByIndex(i) or ("group" .. i)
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
    ChatMsg("Started |cFFD700Ready Check|r for your group.")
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
        ChatMsg(string.format("Traveling to group leader |cFFD700%s|r...", leaderTarget))
    else
        ChatMsg("Could not travel directly to group leader.")
    end
end

function KoS:PromoteMember(member)
    if not member or not member.unitTag or member.isSelf then return end
    GroupPromote(member.unitTag)
    ChatMsg(string.format("Promoted |cFFD700%s|r to group leader.", member.displayName ~= "" and member.displayName or member.charName))
end

function KoS:KickMember(member)
    if not member or not member.unitTag then return end
    if member.isSelf then
        self:DisbandOrLeaveGroup()
        return
    end
    local label = member.displayName ~= "" and member.displayName or member.charName
    if not self:RequestTwoClickConfirm("kick:" .. member.unitTag, string.format("Click |cFF6666Kick|r again within 5s to remove |cFFD700%s|r.", label)) then
        return
    end
    GroupKick(member.unitTag)
    ChatMsg(string.format("Removed |cFFD700%s|r from the group.", label))
end

function KoS:PortToGroupMember(member)
    if not member or member.isSelf then return end
    local targetName = (member.displayName and member.displayName ~= "" and member.displayName) or member.charName
    if targetName and targetName ~= "" then
        JumpToGroupMember(targetName)
        ChatMsg(string.format("Traveling to |cFFD700%s|r in |c00FFAA%s|r...", targetName, member.zoneName))
    end
end

function KoS:SetMyRole(roleType)
    local targetRole = nil
    local roleLabel = nil
    if roleType == "tank" then
        targetRole = LFG_ROLE_TANK
        roleLabel = "|c4DA6FFTank|r"
    elseif roleType == "healer" then
        targetRole = LFG_ROLE_HEAL
        roleLabel = "|c66FF99Healer|r"
    elseif roleType == "dps" then
        targetRole = LFG_ROLE_DPS
        roleLabel = "|cFF6666DPS|r"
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
                info.bg:SetEdgeColor(1.0, 0.84, 0.15, 0.95)
                info.btn:SetNormalFontColor(1.0, 0.92, 0.45, 1)
            else
                info.bg:SetCenterColor(0.11, 0.11, 0.14, 0.7)
                info.bg:SetEdgeColor(0.35, 0.35, 0.42, 0.5)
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
                info.bg:SetCenterColor(0.24, 0.07, 0.07, 0.95)
                info.bg:SetEdgeColor(1.0, 0.82, 0.18, 0.95)
                info.btn:SetNormalFontColor(1.0, 0.88, 0.35, 1)
            else
                info.bg:SetCenterColor(0.09, 0.09, 0.12, 0.75)
                info.bg:SetEdgeColor(0.35, 0.35, 0.42, 0.45)
                info.btn:SetNormalFontColor(0.84, 0.84, 0.88, 1)
            end
        end
    end
end

function KoS:ToggleAutoOpenWithMap()
    if not self.sv then return end
    self.sv.autoOpenWithMap = not (self.sv.autoOpenWithMap == true)
    if self.mapFragment and self.mapFragment.Refresh then
        self.mapFragment:Refresh()
    end
    ChatMsg(self.sv.autoOpenWithMap
        and "Auto-open with Map (M) is now |c00FF99ON|r."
        or "Auto-open with Map (M) is now |cFFAA66OFF|r.")
end

local function IsPledgeQuestName(name)
    if not name or name == "" then return false end
    local lower = name:lower()
    return lower:find("pledge:", 1, true) ~= nil
        or lower:find("pledge of ", 1, true) ~= nil
        or lower:find("daily pledge", 1, true) ~= nil
        or lower:find("^pledge%s") ~= nil
end

function KoS:GetDailyPledgesSnapshot()
    local activePledges = {}
    local numQuests = GetNumJournalQuests()

    for q = 1, numQuests do
        local questName, _, activeStepText, _, _, completed = GetJournalQuestInfo(q)
        if IsPledgeQuestName(questName) then
            local stepCount = GetJournalQuestNumSteps(q)
            local conditions = {}
            for s = 1, stepCount do
                local condCount = GetJournalQuestNumConditions(q, s)
                for c = 1, condCount do
                    local condText, curVal, maxVal, _, _, isVisible = GetJournalQuestConditionInfo(q, s, c)
                    if condText and condText ~= "" and (isVisible == nil or isVisible) then
                        if maxVal and maxVal > 0 then
                            table.insert(conditions, string.format("%s (%d/%d)", condText, curVal or 0, maxVal))
                        else
                            table.insert(conditions, condText)
                        end
                    end
                end
            end

            table.insert(activePledges, {
                index = q,
                name = questName,
                completed = completed,
                stepText = activeStepText or "",
                summary = (#conditions > 0) and table.concat(conditions, " | ") or (activeStepText or "Active Pledge"),
            })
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
        undauntedRank = undauntedRank,
    }
end

function KoS:PortToUndauntedEnclave()
    local shrineName, zoneName = GetAllianceClosestWayshrine("writs")
    if shrineName and self.FindFastTravelNodeByName and FastTravelToNode then
        local nodeIndex, actualName = self:FindFastTravelNodeByName(shrineName, true)
        if nodeIndex then
            ChatMsg(string.format("Porting to Undaunted Enclave via |cFFD700%s|r (%s)...", actualName or shrineName, zoneName or "Capital"))
            FastTravelToNode(nodeIndex)
            return
        end
    end

    if zoneName and self.FindOnlineTargetForZone then
        local target = self:FindOnlineTargetForZone(zoneName)
        if target then
            ChatMsg(string.format("Enclave wayshrine locked—porting to |c00FFAA%s|r via |cFFD700%s|r...", zoneName, target.displayName))
            self:PortToPlayer(target)
            return
        end
    end

    ChatMsg("Opening |cFFD700Zone Ports|r so you can travel to an Undaunted Enclave city.")
    self:SelectTab("zoneports")
    if self.panels.zoneports and self.panels.zoneports.searchBox then
        self.panels.zoneports.searchBox:SetText(zoneName or "Mournhold")
    end
end

function KoS:OpenActivityFinderPledges()
    SCENE_MANAGER:Show("groupMenuKeyboard")
    ChatMsg("Opening |cFFD700Activity Finder|r.")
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
                if data.isFavorite then tags = tags .. "|cFFD700*|r" end
                if data.isInstance then tags = tags .. "|cFF8844[Inst]|r " end
                if data.matchedHint then
                    tags = tags .. string.format("|c66FF99[%s]|r ", data.matchedHint.kind)
                end
                local zoneText = tags .. data.zoneName
                local nameText = string.format("%s |c888888(%s)|r", data.displayName, data.source)
                local favText = data.isFavorite and "|cFFD700Unpin|r" or "Pin"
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
        panel.prevBtn:SetEnabled(self.zonePage > 1)
    end
    if panel.nextBtn then
        panel.nextBtn:SetEnabled(self.zonePage < totalPages)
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
        panel.currentZoneLabel:SetText(string.format("Current Zone: |c00FFAA%s|r", curDisplay))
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
            panel.lastPortBtn:SetText(string.format("Re-Port: %s", last.zoneName))
            panel.lastPortBtn:SetEnabled(true)
        else
            panel.lastPortBtn:SetText("Re-Port Last")
            panel.lastPortBtn:SetEnabled(false)
        end
    end

    local guildCount = GetNumGuilds()
    local scanLabel = KoS.cache.lastScanLabel or "Now"
    if panel.countLabel then
        panel.countLabel:SetText(string.format(
            "%d matches across %d guild(s), group & friends  •  Updated: %s",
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
            panel.statusLabel:SetText("|cFFAA66You must be in a group for this function to work.|r")
        else
            local leaderText = snap.playerIsLeader and "|c00FFAAYou are Leader|r" or "|cFFD700In Group|r"
            panel.statusLabel:SetText(string.format(
                "%s  |  |cFFD700%d|r members  |  |c4DA6FFT:%d|r |c66FF99H:%d|r |cFF6666D:%d|r",
                leaderText, snap.groupSize, snap.tankCount, snap.healCount, snap.dpsCount
            ))
        end
    end

    if panel.emptyRosterLabel then
        panel.emptyRosterLabel:SetHidden(snap.isGrouped and snap.groupSize > 0)
    end

    if panel.readyBtn then
        panel.readyBtn:SetEnabled(snap.isGrouped)
    end
    if panel.regroupBtn then
        panel.regroupBtn:SetEnabled(snap.isGrouped and not (snap.playerIsLeader and snap.groupSize <= 1))
    end
    if panel.leaveBtn then
        panel.leaveBtn:SetEnabled(snap.isGrouped)
        panel.leaveBtn:SetText(snap.playerIsLeader and "Disband Group" or "Leave Group")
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
        panel.prevBtn:SetEnabled(self.groupPage > 1)
        panel.prevBtn:SetHidden(totalPages <= 1)
    end
    if panel.nextBtn then
        panel.nextBtn:SetEnabled(self.groupPage < totalPages)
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
                local crown = m.isLeader and "|cFFD700[Lead]|r " or ""
                local statusColor = m.online and "|cEFEFEF" or "|c777777"
                row.nameLabel:SetText(string.format("%s%s%s%s|r", crown, m.roleBadge .. " ", statusColor, labelName))
                row.zoneLabel:SetText(m.online and m.zoneName or "Offline")

                local canManage = snap.playerIsLeader and (not m.isSelf)
                row.leadBtn:SetEnabled(canManage and (not m.isLeader))
                row.kickBtn:SetEnabled(canManage)
                row:SetEnabled(not m.isSelf and m.online)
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
    if panel.rankLabel then
        panel.rankLabel:SetText(string.format(
            "Undaunted Rank: |cFFD700%d|r   •   Active Pledges: |c00FFAA%d|r",
            snap.undauntedRank, #snap.pledges
        ))
    end

    for i = 1, 6 do
        local row = self.pledgeRows[i]
        local p = snap.pledges[i]
        if row then
            if p then
                local statusTag = p.completed and "|c00FF00[Turn In Ready]|r " or "|cFFD700[Active]|r "
                row.titleLabel:SetText(statusTag .. p.name)
                row.detailLabel:SetText(p.summary)
                row:SetHidden(false)
            else
                row:SetHidden(true)
            end
        end
    end

    if panel.emptyLabel then
        panel.emptyLabel:SetHidden(#snap.pledges > 0)
    end
end

function KoS:SelectTab(tabKey)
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
            btn:SetNormalFontColor(isSelected and 1.0 or 0.78, isSelected and 0.84 or 0.78, isSelected and 0.2 or 0.82, 1)
        end
        if bg then
            if isSelected then
                bg:SetCenterColor(0.22, 0.06, 0.06, 0.95)
                bg:SetEdgeColor(0.95, 0.76, 0.2, 0.95)
            else
                bg:SetCenterColor(0.08, 0.08, 0.1, 0.75)
                bg:SetEdgeColor(0.35, 0.35, 0.4, 0.45)
            end
        end
        if bar then
            bar:SetHidden(not isSelected)
        end
    end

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
        SetTooltipText(InformationTooltip, "|cFF0000KoS|r |cFFD700Gaming Hub|r\nClick to open Guild Hub\nRight-click to toggle drag lock")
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

    local houseCard = CreateSectionCard(frame, "KoSHouseCard", 564, 340, TOPLEFT, frame, TOPLEFT, 0, 0, 0.76)

    local houseHeader = wm:CreateControl("KoSGamingHubHouseHeader", houseCard, CT_LABEL)
    houseHeader:SetFont("ZoFontWinH4")
    houseHeader:SetAnchor(TOPLEFT, houseCard, TOPLEFT, 14, 12)
    houseHeader:SetText("|cFFD700GUILD HALLS & UTILITY HOUSES|r")

    local prevControl = houseHeader
    for idx, house in ipairs(GUILD_HOUSES) do
        local btn = wm:CreateControlFromVirtual("KoSHouseBtn" .. idx, houseCard, "ZO_DefaultButton")
        btn:SetDimensions(536, 46)
        btn:SetAnchor(TOPLEFT, prevControl, BOTTOMLEFT, 0, (idx == 1) and 12 or 8)
        btn:SetText(string.format("%s |cFFD700%s|r |cA0A8B8(%s)|r — |cE4E4E8%s|r", house.badge, house.name, house.owner, house.desc))
        StyleActionButton(btn, idx == 1)
        btn:SetHandler("OnClicked", function(btnCtrl)
            self:ShowClickFeedback(btnCtrl, "Traveling to " .. house.name .. "...")
            self:PortToHouse(house)
        end)
        prevControl = btn
    end

    local footerNote = wm:CreateControl("KoSHouseFooterNote", houseCard, CT_LABEL)
    footerNote:SetFont("ZoFontGameSmall")
    footerNote:SetAnchor(BOTTOMLEFT, houseCard, BOTTOMLEFT, 14, -10)
    footerNote:SetColor(0.65, 0.65, 0.70, 1)
    footerNote:SetText("Tip: Toggle anytime with |cFFD700/kos|r, the chat launcher button, or a keybind under Controls > KoS Gaming Hub.")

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
    zoneHeader:SetText("|cFFD700ONLINE ZONE TELEPORTER|r")

    local currentZoneLabel = wm:CreateControl("KoSCurrentZoneLabel", zoneCard, CT_LABEL)
    currentZoneLabel:SetFont("ZoFontGameSmall")
    currentZoneLabel:SetDimensions(340, 20)
    currentZoneLabel:SetAnchor(LEFT, zoneHeader, RIGHT, 10, 0)
    currentZoneLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    currentZoneLabel:SetText("Current Zone: ...")

    local searchBG = wm:CreateControlFromVirtual("KoSSearchBoxBG", zoneCard, "ZO_SingleLineEditBackdrop_Keyboard")
    searchBG:SetDimensions(322, 25)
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
    lastPortBtn:SetDimensions(124, 25)
    lastPortBtn:SetAnchor(LEFT, searchBG, RIGHT, 6, 0)
    lastPortBtn:SetText("Re-Port Last")
    StyleActionButton(lastPortBtn, true)
    lastPortBtn:SetHandler("OnClicked", function()
        self:PortToLastTarget()
    end)

    local refreshBtn = wm:CreateControlFromVirtual("KoSRefreshBtn", zoneCard, "ZO_DefaultButton")
    refreshBtn:SetDimensions(84, 25)
    refreshBtn:SetAnchor(LEFT, lastPortBtn, RIGHT, 6, 0)
    refreshBtn:SetText("Refresh")
    refreshBtn:SetHandler("OnClicked", function()
        self:RefreshZonePorts(true)
    end)

    local function CreateModeChip(modeKey, labelText, width, anchorPoint, anchorTarget, anchorRelPoint, ox, oy)
        local btn = wm:CreateControlFromVirtual("KoSZoneModeBtn_" .. modeKey, zoneCard, "ZO_DefaultButton")
        btn:SetDimensions(width, 23)
        btn:SetAnchor(anchorPoint, anchorTarget, anchorRelPoint, ox, oy)
        btn:SetText(labelText)

        local bg = wm:CreateControl("KoSZoneModeBG_" .. modeKey, btn, CT_BACKDROP)
        bg:SetAnchorFill(btn)
        bg:SetCenterColor(0.09, 0.09, 0.12, 0.75)
        bg:SetEdgeColor(0.35, 0.35, 0.42, 0.45)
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
    local mInst = CreateModeChip("instances", "Dungeons / Trials", 136, LEFT, mLds, RIGHT, 5, 0)

    local prevBtn = wm:CreateControlFromVirtual("KoSZonePrevBtn", zoneCard, "ZO_DefaultButton")
    prevBtn:SetDimensions(74, 23)
    prevBtn:SetAnchor(TOPLEFT, mAll, BOTTOMLEFT, 0, 5)
    prevBtn:SetText("< Prev")
    prevBtn:SetHandler("OnClicked", function()
        if self.zonePage > 1 then
            self.zonePage = self.zonePage - 1
            self:RefreshZonePorts(false)
        end
    end)

    local pageLabel = wm:CreateControl("KoSZonePageLabel", zoneCard, CT_LABEL)
    pageLabel:SetFont("ZoFontGameSmall")
    pageLabel:SetDimensions(94, 21)
    pageLabel:SetAnchor(LEFT, prevBtn, RIGHT, 6, 0)
    pageLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    pageLabel:SetColor(0.88, 0.88, 0.90, 1)
    pageLabel:SetText("Page 1/1")

    local nextBtn = wm:CreateControlFromVirtual("KoSZoneNextBtn", zoneCard, "ZO_DefaultButton")
    nextBtn:SetDimensions(74, 23)
    nextBtn:SetAnchor(LEFT, pageLabel, RIGHT, 6, 0)
    nextBtn:SetText("Next >")
    nextBtn:SetHandler("OnClicked", function()
        self.zonePage = self.zonePage + 1
        self:RefreshZonePorts(false)
    end)

    local listContainer = wm:CreateControl("KoSPlayerListContainer", zoneCard, CT_CONTROL)
    listContainer:SetDimensions(540, 342)
    listContainer:SetAnchor(TOPLEFT, prevBtn, BOTTOMLEFT, 0, 6)

    local emptyNoticeLabel = wm:CreateControl("KoSZoneEmptyNotice", listContainer, CT_LABEL)
    emptyNoticeLabel:SetFont("ZoFontGameSmall")
    emptyNoticeLabel:SetDimensions(528, 64)
    emptyNoticeLabel:SetAnchor(TOPLEFT, listContainer, TOPLEFT, 6, 12)
    emptyNoticeLabel:SetColor(0.82, 0.82, 0.86, 1)
    emptyNoticeLabel:SetHidden(true)

    local rowsPerPage = 15
    for i = 1, rowsPerPage do
        local row = wm:CreateControl("KoSPlayerRow" .. i, listContainer, CT_BUTTON)
        row:SetDimensions(470, 21)
        row:SetAnchor(TOPLEFT, listContainer, TOPLEFT, 0, (i - 1) * 22)
        row:SetDrawLevel(2)

        local highlight = wm:CreateControl("KoSPlayerRowHL" .. i, row, CT_TEXTURE)
        highlight:SetAnchorFill(row)
        highlight:SetColor(1, 0.84, 0, 0.16)
        highlight:SetDrawLevel(1)
        highlight:SetHidden(true)

        local zoneLabel = wm:CreateControl("KoSPlayerRowZone" .. i, row, CT_LABEL)
        zoneLabel:SetFont("ZoFontGameSmall")
        zoneLabel:SetDimensions(220, 20)
        zoneLabel:SetAnchor(LEFT, row, LEFT, 6, 0)
        zoneLabel:SetColor(0.3, 0.95, 0.75, 1)

        local nameLabel = wm:CreateControl("KoSPlayerRowName" .. i, row, CT_LABEL)
        nameLabel:SetFont("ZoFontGameSmall")
        nameLabel:SetDimensions(234, 20)
        nameLabel:SetAnchor(LEFT, zoneLabel, RIGHT, 6, 0)

        local favBtn = wm:CreateControlFromVirtual("KoSPlayerFavBtn" .. i, listContainer, "ZO_DefaultButton")
        favBtn:SetDimensions(58, 20)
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

    local countLabel = wm:CreateControl("KoSCountLabel", zoneCard, CT_LABEL)
    countLabel:SetFont("ZoFontGameSmall")
    countLabel:SetDimensions(540, 20)
    countLabel:SetAnchor(BOTTOMLEFT, zoneCard, BOTTOMLEFT, 12, -8)
    countLabel:SetColor(0.76, 0.76, 0.80, 1)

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

    local cmdCard = CreateSectionCard(frame, "KoSGroupCmdCard", 564, 152, TOPLEFT, frame, TOPLEFT, 0, 0, 0.76)

    local header = wm:CreateControl("KoSGroupHeader", cmdCard, CT_LABEL)
    header:SetFont("ZoFontWinH4")
    header:SetAnchor(TOPLEFT, cmdCard, TOPLEFT, 12, 8)
    header:SetText("|cFFD700GROUP COMMANDS & ROLE SELECTION|r")

    local statusLabel = wm:CreateControl("KoSGroupStatusLabel", cmdCard, CT_LABEL)
    statusLabel:SetFont("ZoFontGame")
    statusLabel:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 5)
    statusLabel:SetText("You must be in a group for this function to work.")

    local readyBtn = wm:CreateControlFromVirtual("KoSReadyCheckBtn", cmdCard, "ZO_DefaultButton")
    readyBtn:SetDimensions(128, 28)
    readyBtn:SetAnchor(TOPLEFT, statusLabel, BOTTOMLEFT, 0, 7)
    readyBtn:SetText("Ready Check")
    StyleActionButton(readyBtn, true)
    readyBtn:SetHandler("OnClicked", function() self:StartReadyCheck() end)

    local regroupBtn = wm:CreateControlFromVirtual("KoSRegroupBtn", cmdCard, "ZO_DefaultButton")
    regroupBtn:SetDimensions(128, 28)
    regroupBtn:SetAnchor(LEFT, readyBtn, RIGHT, 6, 0)
    regroupBtn:SetText("Port to Crown")
    regroupBtn:SetHandler("OnClicked", function() self:RegroupAtLeader() end)

    local refreshGrpBtn = wm:CreateControlFromVirtual("KoSRefreshGrpBtn", cmdCard, "ZO_DefaultButton")
    refreshGrpBtn:SetDimensions(124, 28)
    refreshGrpBtn:SetAnchor(LEFT, regroupBtn, RIGHT, 6, 0)
    refreshGrpBtn:SetText("Refresh")
    refreshGrpBtn:SetHandler("OnClicked", function() self:RefreshGroupTools() end)

    local leaveBtn = wm:CreateControlFromVirtual("KoSLeaveGrpBtn", cmdCard, "ZO_DefaultButton")
    leaveBtn:SetDimensions(142, 28)
    leaveBtn:SetAnchor(LEFT, refreshGrpBtn, RIGHT, 6, 0)
    leaveBtn:SetText("Leave Group")
    leaveBtn:SetHandler("OnClicked", function() self:DisbandOrLeaveGroup() end)

    local roleHeader = wm:CreateControl("KoSRoleHeader", cmdCard, CT_LABEL)
    roleHeader:SetFont("ZoFontGameSmall")
    roleHeader:SetAnchor(TOPLEFT, readyBtn, BOTTOMLEFT, 0, 11)
    roleHeader:SetColor(0.85, 0.85, 0.88, 1)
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
        bg:SetCenterColor(0.11, 0.11, 0.14, 0.7)
        bg:SetEdgeColor(0.35, 0.35, 0.42, 0.5)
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

    local tankBtn = CreateRolePill("tank", "Tank", roleHeader, 0.30, 0.65, 1.00, 0.12, 0.38, 0.72)
    local healBtn = CreateRolePill("healer", "Healer", tankBtn, 0.40, 1.00, 0.60, 0.12, 0.55, 0.28)
    CreateRolePill("dps", "DPS", healBtn, 1.00, 0.42, 0.42, 0.65, 0.14, 0.14)

    local rosterCard = CreateSectionCard(frame, "KoSGroupRosterCard", 564, 343, TOPLEFT, cmdCard, BOTTOMLEFT, 0, 10, 0.76)

    local rosterHeader = wm:CreateControl("KoSRosterHeader", rosterCard, CT_LABEL)
    rosterHeader:SetFont("ZoFontWinH4")
    rosterHeader:SetAnchor(TOPLEFT, rosterCard, TOPLEFT, 12, 8)
    rosterHeader:SetText("|cFFD700GROUP ROSTER (CLICK MEMBER TO PORT)|r")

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
    listContainer:SetDimensions(540, 296)
    listContainer:SetAnchor(TOPLEFT, rosterHeader, BOTTOMLEFT, 0, 6)

    local emptyRosterLabel = wm:CreateControl("KoSEmptyRosterLabel", listContainer, CT_LABEL)
    emptyRosterLabel:SetFont("ZoFontGameSmall")
    emptyRosterLabel:SetDimensions(528, 36)
    emptyRosterLabel:SetAnchor(TOPLEFT, listContainer, TOPLEFT, 6, 8)
    emptyRosterLabel:SetColor(0.76, 0.76, 0.80, 1)
    emptyRosterLabel:SetText("You must be in a group for this function to work. Once grouped, members appear here for quick travel, leadership, and kicks.")

    for i = 1, 12 do
        local row = wm:CreateControl("KoSGroupRow" .. i, listContainer, CT_BUTTON)
        row:SetDimensions(366, 22)
        row:SetAnchor(TOPLEFT, listContainer, TOPLEFT, 0, (i - 1) * 24)

        local highlight = wm:CreateControl("KoSGroupRowHL" .. i, row, CT_TEXTURE)
        highlight:SetAnchorFill(row)
        highlight:SetColor(1, 0.84, 0, 0.15)
        highlight:SetHidden(true)

        local nameLabel = wm:CreateControl("KoSGroupRowName" .. i, row, CT_LABEL)
        nameLabel:SetFont("ZoFontGameSmall")
        nameLabel:SetDimensions(222, 20)
        nameLabel:SetAnchor(LEFT, row, LEFT, 4, 0)

        local zoneLabel = wm:CreateControl("KoSGroupRowZone" .. i, row, CT_LABEL)
        zoneLabel:SetFont("ZoFontGameSmall")
        zoneLabel:SetDimensions(138, 20)
        zoneLabel:SetAnchor(LEFT, nameLabel, RIGHT, 4, 0)
        zoneLabel:SetColor(0.3, 0.95, 0.75, 1)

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

    local trackerCard = CreateSectionCard(frame, "KoSPledgeTrackerCard", 564, 305, TOPLEFT, frame, TOPLEFT, 0, 0, 0.76)

    local header = wm:CreateControl("KoSPledgeHeader", trackerCard, CT_LABEL)
    header:SetFont("ZoFontWinH4")
    header:SetAnchor(TOPLEFT, trackerCard, TOPLEFT, 12, 8)
    header:SetText("|cFFD700DAILY UNDAUNTED PLEDGES & TRACKER|r")

    local rankLabel = wm:CreateControl("KoSPledgeRankLabel", trackerCard, CT_LABEL)
    rankLabel:SetFont("ZoFontGame")
    rankLabel:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 5)
    rankLabel:SetText("Undaunted Rank: Checking...")

    local openFinderBtn = wm:CreateControlFromVirtual("KoSOpenFinderBtn", trackerCard, "ZO_DefaultButton")
    openFinderBtn:SetDimensions(184, 28)
    openFinderBtn:SetAnchor(TOPLEFT, rankLabel, BOTTOMLEFT, 0, 7)
    openFinderBtn:SetText("Open Activity Finder")
    StyleActionButton(openFinderBtn, true)
    openFinderBtn:SetHandler("OnClicked", function() self:OpenActivityFinderPledges() end)

    local refreshPledgeBtn = wm:CreateControlFromVirtual("KoSRefreshPledgeBtn", trackerCard, "ZO_DefaultButton")
    refreshPledgeBtn:SetDimensions(132, 28)
    refreshPledgeBtn:SetAnchor(LEFT, openFinderBtn, RIGHT, 8, 0)
    refreshPledgeBtn:SetText("Refresh")
    refreshPledgeBtn:SetHandler("OnClicked", function() self:RefreshPledges() end)

    local portEnclaveBtn = wm:CreateControlFromVirtual("KoSPortEnclaveBtn", trackerCard, "ZO_DefaultButton")
    portEnclaveBtn:SetDimensions(164, 28)
    portEnclaveBtn:SetAnchor(LEFT, refreshPledgeBtn, RIGHT, 8, 0)
    portEnclaveBtn:SetText("Port to Enclave")
    portEnclaveBtn:SetHandler("OnClicked", function(btnCtrl)
        self:ShowClickFeedback(btnCtrl, "Porting to Undaunted Enclave...")
        self:PortToUndauntedEnclave()
    end)

    local activeHeader = wm:CreateControl("KoSActivePledgesHeader", trackerCard, CT_LABEL)
    activeHeader:SetFont("ZoFontWinH4")
    activeHeader:SetAnchor(TOPLEFT, openFinderBtn, BOTTOMLEFT, 0, 12)
    activeHeader:SetText("|cFFD700ACTIVE PLEDGE QUESTS|r")

    local pledgeList = wm:CreateControl("KoSPledgeListContainer", trackerCard, CT_CONTROL)
    pledgeList:SetDimensions(540, 180)
    pledgeList:SetAnchor(TOPLEFT, activeHeader, BOTTOMLEFT, 0, 6)

    for i = 1, 6 do
        local row = wm:CreateControl("KoSPledgeRow" .. i, pledgeList, CT_CONTROL)
        row:SetDimensions(540, 29)
        row:SetAnchor(TOPLEFT, pledgeList, TOPLEFT, 0, (i - 1) * 30)

        local titleLabel = wm:CreateControl("KoSPledgeRowTitle" .. i, row, CT_LABEL)
        titleLabel:SetFont("ZoFontGameSmall")
        titleLabel:SetDimensions(540, 14)
        titleLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 2, 0)
        titleLabel:SetColor(1, 0.85, 0.25, 1)

        local detailLabel = wm:CreateControl("KoSPledgeRowDetail" .. i, row, CT_LABEL)
        detailLabel:SetFont("ZoFontGameSmall")
        detailLabel:SetDimensions(540, 14)
        detailLabel:SetAnchor(TOPLEFT, titleLabel, BOTTOMLEFT, 0, 1)
        detailLabel:SetColor(0.84, 0.84, 0.87, 1)

        row.titleLabel = titleLabel
        row.detailLabel = detailLabel
        row:SetHidden(true)
        self.pledgeRows[i] = row
    end

    local emptyLabel = wm:CreateControl("KoSPledgeEmptyLabel", pledgeList, CT_LABEL)
    emptyLabel:SetFont("ZoFontGameSmall")
    emptyLabel:SetDimensions(528, 44)
    emptyLabel:SetAnchor(TOPLEFT, pledgeList, TOPLEFT, 4, 6)
    emptyLabel:SetColor(0.76, 0.76, 0.80, 1)
    emptyLabel:SetText("No active Undaunted pledges in your journal. Visit an Enclave giver below or open Activity Finder.")

    local giversCard = CreateSectionCard(frame, "KoSPledgeGiversCard", 564, 190, TOPLEFT, trackerCard, BOTTOMLEFT, 0, 10, 0.76)

    local giversHeader = wm:CreateControl("KoSPledgeGiversHeader", giversCard, CT_LABEL)
    giversHeader:SetFont("ZoFontWinH4")
    giversHeader:SetAnchor(TOPLEFT, giversCard, TOPLEFT, 12, 8)
    giversHeader:SetText("|cFFD700UNDAUNTED ENCLAVE QUEST GIVERS|r")

    local prevGiver = giversHeader
    for idx, gInfo in ipairs(PLEDGE_QUEST_GIVERS) do
        local gLabel = wm:CreateControl("KoSPledgeGiver" .. idx, giversCard, CT_LABEL)
        gLabel:SetFont("ZoFontGameSmall")
        gLabel:SetDimensions(540, 46)
        gLabel:SetAnchor(TOPLEFT, prevGiver, BOTTOMLEFT, 0, (idx == 1) and 6 or 4)
        gLabel:SetText(string.format("|cFFD700%s|r — |cE8E8EC%s|r\n|c9A9AA4%s|r", gInfo.giver, gInfo.focus, gInfo.location))
        prevGiver = gLabel
    end

    self.panels.pledges = {
        frame = frame,
        rankLabel = rankLabel,
        emptyLabel = emptyLabel,
    }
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
    header:SetText("|cFFD700SPECIALTY VENDORS|r")

    local summaryLabel = wm:CreateControl("KoSVendorsSummary", card, CT_LABEL)
    summaryLabel:SetFont("ZoFontGameSmall")
    summaryLabel:SetAnchor(LEFT, header, RIGHT, 10, 0)
    summaryLabel:SetText("")

    local refreshBtn = wm:CreateControlFromVirtual("KoSRefreshVendorsBtn", card, "ZO_DefaultButton")
    refreshBtn:SetDimensions(104, 24)
    refreshBtn:SetAnchor(TOPRIGHT, card, TOPRIGHT, -12, 6)
    refreshBtn:SetText("Refresh")
    StyleActionButton(refreshBtn, true)
    refreshBtn:SetHandler("OnClicked", function(btnCtrl)
        self:ShowClickFeedback(btnCtrl, "Refreshing vendor destinations...")
        self:RefreshVendors(true)
    end)

    local listContainer = wm:CreateControl("KoSVendorsList", card, CT_CONTROL)
    listContainer:SetDimensions(540, 456)
    listContainer:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 10)

    for idx, vendor in ipairs(SPECIALTY_VENDORS) do
        local row = wm:CreateControl("KoSVendorRow" .. idx, listContainer, CT_CONTROL)
        row:SetDimensions(540, 35)
        row:SetAnchor(TOPLEFT, listContainer, TOPLEFT, 0, (idx - 1) * 37)

        local rowBG = wm:CreateControl("KoSVendorRowBG" .. idx, row, CT_BACKDROP)
        rowBG:SetAnchorFill(row)
        rowBG:SetCenterColor(0.08, 0.08, 0.11, 0.80)
        rowBG:SetEdgeColor(0.28, 0.28, 0.34, 0.40)
        rowBG:SetEdgeTexture("", 1, 1, 1)

        local titleLabel = wm:CreateControl("KoSVendorTitle" .. idx, row, CT_LABEL)
        titleLabel:SetFont("ZoFontGameSmall")
        titleLabel:SetDimensions(482, 15)
        titleLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 10, 3)
        titleLabel:SetText(string.format("%s |cFFD700%s|r — |cA8C8E8%s|r", vendor.badge, vendor.name, vendor.zoneName))

        local statusLabel = wm:CreateControl("KoSVendorStatus" .. idx, row, CT_LABEL)
        statusLabel:SetFont("ZoFontGameSmall")
        statusLabel:SetDimensions(482, 14)
        statusLabel:SetAnchor(TOPLEFT, titleLabel, BOTTOMLEFT, 0, 1)
        statusLabel:SetText("")

        -- Streamlined wayshrine / action icon button on the right instead of verbose "Port to ..." text
        local actionBtn = wm:CreateControl("KoSVendorActionBtn" .. idx, row, CT_BUTTON)
        actionBtn:SetDimensions(34, 28)
        actionBtn:SetAnchor(RIGHT, row, RIGHT, -8, 0)
        actionBtn:SetMouseEnabled(true)

        local btnBG = wm:CreateControl("KoSVendorActionBG" .. idx, actionBtn, CT_BACKDROP)
        btnBG:SetAnchorFill(actionBtn)
        btnBG:SetCenterColor(0.14, 0.14, 0.18, 0.90)
        btnBG:SetEdgeColor(0.88, 0.70, 0.16, 0.75)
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
        row.baseEdge = { 0.88, 0.70, 0.16, 0.75 }

        actionBtn:SetHandler("OnMouseEnter", function()
            if btnBG then
                btnBG:SetCenterColor(0.32, 0.12, 0.12, 0.98)
                btnBG:SetEdgeColor(1.0, 0.85, 0.25, 1.0)
            end
            if rowBG then
                rowBG:SetCenterColor(0.13, 0.13, 0.18, 0.92)
                rowBG:SetEdgeColor(0.75, 0.60, 0.18, 0.70)
            end
            if shrineIcon and not shrineIcon:IsHidden() then
                shrineIcon:SetDimensions(25, 25)
            end
        end)

        actionBtn:SetHandler("OnMouseExit", function()
            local c = row.hoverCenter or row.baseCenter
            local e = row.hoverEdge or row.baseEdge
            if btnBG and c and e then
                btnBG:SetCenterColor(c[1], c[2], c[3], c[4])
                btnBG:SetEdgeColor(e[1], e[2], e[3], e[4])
            end
            if rowBG then
                rowBG:SetCenterColor(0.08, 0.08, 0.11, 0.80)
                rowBG:SetEdgeColor(0.28, 0.28, 0.34, 0.40)
            end
            if shrineIcon and not shrineIcon:IsHidden() then
                shrineIcon:SetDimensions(22, 22)
            end
        end)

        actionBtn:SetHandler("OnClicked", function(btnCtrl)
            local zLower = (vendor.zoneName or ""):lower()
            local label = (zLower == "imperial city" or zLower == "cyrodiil")
                and ("Queued: " .. vendor.zoneName)
                or ("Porting: " .. vendor.name)
            self:ShowClickFeedback(btnCtrl, label)
            self:PortToVendor(vendor)
        end)

        row.statusLabel = statusLabel
        row.actionBtn = actionBtn
        row.btnBG = btnBG
        row.shrineIcon = shrineIcon
        row.fallbackGlyph = fallbackGlyph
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
    ChatMsg(string.format("KoS Gaming Hub size set to |cFFD700%d%%|r (base 100%% is fixed minimum).", pct))
end

function KoS:CreateUI()
    local wm = WINDOW_MANAGER

    local win = wm:CreateTopLevelWindow("KoSGamingHubWindow")
    win:SetDimensions(600, 624)
    if win.SetDrawLayer then win:SetDrawLayer(DL_OVERLAY) end
    if win.SetDrawTier then win:SetDrawTier(DT_HIGH) end
    win:SetAnchor(self.sv.point, GuiRoot, self.sv.relPoint, self.sv.offsetX, self.sv.offsetY)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)

    win:SetHandler("OnMoveStop", function(control)
        if self.isDockedUnderBMU then return end
        local _, point, _, relPoint, offsetX, offsetY = control:GetAnchor(0)
        self.sv.point = point
        self.sv.relPoint = relPoint
        self.sv.offsetX = offsetX
        self.sv.offsetY = offsetY
    end)

    local bg = wm:CreateControl("KoSGamingHubWindowBG", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0.05, 0.05, 0.07, 0.95)
    bg:SetEdgeColor(0.88, 0.70, 0.16, 0.90)
    bg:SetEdgeTexture("", 2, 2, 1)

    local topAccent = wm:CreateControl("KoSGamingHubTopAccent", win, CT_TEXTURE)
    topAccent:SetDimensions(596, 3)
    topAccent:SetAnchor(TOPLEFT, win, TOPLEFT, 2, 2)
    topAccent:SetColor(0.85, 0.08, 0.08, 0.95)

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
    title:SetText("|cFF0000KoS|r |cFFD700Gaming Hub|r |c888888v" .. ADDON_VERSION .. "|r")

    local subtitle = wm:CreateControl("KoSGamingHubSubtitle", win, CT_LABEL)
    subtitle:SetFont("ZoFontGameSmall")
    subtitle:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 2)
    subtitle:SetText("|cC8C8D0Precision. Teamwork. Growth. — Kill On Sight Gaming|r")

    local closeBtn = wm:CreateControlFromVirtual("KoSGamingHubCloseBtn", win, "ZO_CloseButton")
    closeBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)
    closeBtn:SetHandler("OnClicked", function()
        self.openedWithMap = false
        win:SetHidden(true)
    end)

    local scaleBtn = wm:CreateControlFromVirtual("KoSHubSizeBtn", win, "ZO_DefaultButton")
    scaleBtn:SetDimensions(92, 24)
    scaleBtn:SetAnchor(RIGHT, closeBtn, LEFT, -10, 0)
    scaleBtn:SetText("Size: 100%")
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
        tabBG:SetCenterColor(0.08, 0.08, 0.1, 0.75)
        tabBG:SetEdgeColor(0.35, 0.35, 0.4, 0.45)
        tabBG:SetEdgeTexture("", 1, 1, 1)

        local bar = wm:CreateControl("KoSTabBar_" .. key, btn, CT_TEXTURE)
        bar:SetDimensions(100, 2)
        bar:SetAnchor(BOTTOM, btn, BOTTOM, 0, -1)
        bar:SetColor(1.0, 0.80, 0.15, 0.95)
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
end

local function FindBeamMeUpWindow()
    local candidates = {
        "BMU_MainWindow",
        "BeamMeUp_MainWindow",
        "BMU_Window",
        "BeamMeUpWindow",
        "BMU_Main_Window",
        "BMU_TopLevel",
    }
    for _, name in ipairs(candidates) do
        local ctrl = _G[name] or (WINDOW_MANAGER and WINDOW_MANAGER:GetControlByName(name))
        if ctrl and ctrl.GetBottom and ctrl.GetLeft and not ctrl:IsHidden() then
            return ctrl
        end
    end
    return nil
end

function KoS:PositionUnderBeamMeUpOrDefault()
    local win = self.ui.window
    if not win then return end

    local bmu = FindBeamMeUpWindow()
    if bmu then
        local left = bmu:GetLeft()
        local bottom = bmu:GetBottom()
        local screenW = GuiRoot:GetWidth()
        local screenH = GuiRoot:GetHeight()
        local scale = win:GetScale()
        local winW = win:GetWidth() * scale
        local winH = win:GetHeight() * scale

        local targetX = math.max(8, math.min(left, screenW - winW - 8))
        local targetY = bottom + 8
        if (targetY + winH) > (screenH - 8) then
            targetY = math.max(8, screenH - winH - 8)
        end

        self.isDockedUnderBMU = true
        win:ClearAnchors()
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, targetX, targetY)
        return true
    end

    self.isDockedUnderBMU = false
    if self.sv then
        win:ClearAnchors()
        win:SetAnchor(self.sv.point or CENTER, GuiRoot, self.sv.relPoint or CENTER, self.sv.offsetX or 0, self.sv.offsetY or 0)
    end
    return false
end

function KoS:RegisterMapIntegration()
    if not self.ui or not self.ui.window then return end

    -- Use a native ZO_SimpleSceneFragment so ESO's scene manager shows/hides the window
    -- automatically with the world map scenes and cleanly releases it when leaving the map.
    if not self.mapFragment then
        local fragment = ZO_SimpleSceneFragment:New(self.ui.window)
        fragment:SetConditional(function()
            return self.sv and self.sv.autoOpenWithMap ~= false
        end)
        self.mapFragment = fragment

        fragment:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_FRAGMENT_SHOWING then
                if not (self.sv and self.sv.autoOpenWithMap == false) then
                    self.openedWithMap = true
                    self:SelectTab(self.activeTab or (self.sv and self.sv.activeTab) or "guildhalls")
                    zo_callLater(function()
                        if self.openedWithMap and self.ui and self.ui.window then
                            self:PositionUnderBeamMeUpOrDefault()
                        end
                    end, 80)
                    zo_callLater(function()
                        if self.openedWithMap and self.ui and self.ui.window then
                            self:PositionUnderBeamMeUpOrDefault()
                        end
                    end, 260)
                end
            elseif newState == SCENE_FRAGMENT_HIDING then
                self.openedWithMap = false
                self.isDockedUnderBMU = false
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
        self:SelectTab(self.activeTab or self.sv.activeTab or "guildhalls")
        self.ui.window:SetHidden(false)
        if fromKeybind then
            ChatMsg("Opened |cFFD700KoS Gaming Hub|r.")
        end
    else
        self.openedWithMap = false
        self.ui.window:SetHidden(true)
    end
end

function KoSGamingHub.ToggleHubFromKeybind()
    KoS:ToggleWindow(true)
end

local function OnAddonLoaded(event, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    KoS.sv = ZO_SavedVars:NewAccountWide("KoSGamingHub_SV", 1, nil, DEFAULTS, GetWorldName())
    if KoS.sv.autoOpenWithMap == nil then
        KoS.sv.autoOpenWithMap = true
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
        if KoS.ui.window and not KoS.ui.window:IsHidden() and KoS.activeTab == "group" then
            KoS:SyncRoleButtons()
        end
    end

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_RoleUpdate", EVENT_GROUP_MEMBER_ROLE_CHANGED, function()
        if KoS.ui.window and not KoS.ui.window:IsHidden() and KoS.activeTab == "group" then
            KoS:RefreshGroupTools()
        end
    end)

    ZO_PostHook("UpdateSelectedLFGRole", OnRoleStateChanged)
    ZO_PostHook(PREFERRED_ROLES, "RefreshRoles", OnRoleStateChanged)

    ZO_PreHook("ZO_SceneManager_ToggleGameMenuBinding", function()
        local win = KoS.ui.window
        if not win or win:IsHidden() then
            return false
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
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QuestRemoved", EVENT_QUEST_REMOVED, OnQuestChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QuestComplete", EVENT_QUEST_COMPLETE, OnQuestChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QuestCondition", EVENT_QUEST_CONDITION_COUNTER_CHANGED, OnQuestChanged)

    SLASH_COMMANDS["/kos"] = function() KoS:ToggleWindow(false) end
    SLASH_COMMANDS["/kosgaming"] = function() KoS:ToggleWindow(false) end
    SLASH_COMMANDS["/kosmap"] = function() KoS:ToggleAutoOpenWithMap() end
    SLASH_COMMANDS["/kosresetbtn"] = function()
        if KoS.sv then
            KoS.sv.chatBtnOffsetX = 0
            KoS.sv.chatBtnOffsetY = 0
            KoS.sv.chatBtnUnlocked = false
        end
        KoS:SyncChatButtonWithWindow()
        ChatMsg("Reset chat button position above the chat window.")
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
            ChatMsg(string.format("KoS Gaming Hub size set to |cFFD700%d%%|r (base 100%% is fixed minimum).", pct))
        else
            KoS:CycleHubScale()
        end
    end

    SLASH_COMMANDS["/koshelp"] = function()
        ChatMsg("|cFFD700Kill On Sight Gaming (KoS) Hub Commands:|r")
        ChatMsg("|cFFD700/kos|r or |cFFD700/kosgaming|r — Toggle the KoS Gaming Hub window.")
        ChatMsg("|cFFD700/kosmap|r — Toggle auto-opening KoS Gaming Hub with the World Map (M).")
        ChatMsg("|cFFD700/kosresetbtn|r — Reset the KoS chat launcher button above chat.")
        ChatMsg("|cFFD700/kossize [100|115|130]|r — Cycle or set larger hub size (100% base is fixed minimum).")
    end

    ChatMsg("Loaded v" .. ADDON_VERSION .. " — Click KoS button, press your bound key, or type |cFFD700/kos|r (|cFFD700/koshelp|r for commands).")
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
