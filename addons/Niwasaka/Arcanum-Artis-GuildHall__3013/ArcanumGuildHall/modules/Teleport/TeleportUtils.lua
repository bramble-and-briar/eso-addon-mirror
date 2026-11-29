local ArcanumGuildHall = _G["ArcanumGuildHall"]
local res = ArcanumGuildHallMediaRes

local Teleport = {}
ArcanumGuildHall.Teleport = Teleport

local UI = {
    activeTab = "network",
    initialized = false,
    searchText = "",
    pendingSearchText = "",
    filters = {
        category = "all",
        house = "all",
        favoriteOnly = false,
    },
    cache = {
        dirtyNodes = true,
        dirtyPlayers = true,
        zoneCategoryLookup = {},
    },
    TeleportWindow = {},
    TeleportDetails = {},
    TeleportList = {},
}
Teleport.UI = UI

Teleport.EVENT_NAMESPACE = "ArcanumGuildHallTeleportWindow"
Teleport.pendingNodeRefreshAfterTravel = false
Teleport.eventsRegistered = false

Teleport.CATEGORY = {
    ZONE = 1,
    DUNGEON = 2,
    TRIAL = 3,
    ARENA = 4,
    HOUSE = 5,
}

Teleport.CATEGORY_KEY_BY_ID = {
    [Teleport.CATEGORY.ZONE] = "zone",
    [Teleport.CATEGORY.DUNGEON] = "dungeon",
    [Teleport.CATEGORY.TRIAL] = "trial",
    [Teleport.CATEGORY.ARENA] = "arena",
    [Teleport.CATEGORY.HOUSE] = "house",
}

Teleport.CATEGORY_ID_BY_KEY = {
    zone = Teleport.CATEGORY.ZONE,
    dungeon = Teleport.CATEGORY.DUNGEON,
    trial = Teleport.CATEGORY.TRIAL,
    arena = Teleport.CATEGORY.ARENA,
    house = Teleport.CATEGORY.HOUSE,
}

function Teleport.UppercaseFirst(text)
    return (text:gsub("^%l", string.upper))
end

function Teleport.CleanText(text)
    if not text or text == "" then
        return ""
    end

    text = zo_strformat("<<1>>", text)
    text = text:gsub("%^%a", "")
    text = zo_strtrim(text)
    text = Teleport.UppercaseFirst(text)
    return text
end

function Teleport.NormalizeKey(text)
    return zo_strlower(Teleport.CleanText(text))
end

function Teleport.NormalizeZoneMatchKey(text)
    text = Teleport.NormalizeKey(text)
    text = text:gsub("[%[%]%(%)%,%.%!%?%-%_]", " ")
    text = text:gsub("%s+", " ")
    text = text:gsub("^the%s+", "")
    text = text:gsub("%s+wayshrine$", "")
    text = zo_strtrim(text)
    return text
end

local WAYSHRINE_ARTICLE_RULES = {
    { pattern = "^Der%s+(Wegschrein.*)$", replacement = "%1" },
    { pattern = "^The%s+(Wayshrine.*)$", replacement = "%1" },
}

local ARTICLE_PATTERNS = {
    "^Der%s+",
    "^Die%s+",
    "^Das%s+",
    "^The%s+",
}

local function stripWayshrineArticle(text)
    for i = 1, #WAYSHRINE_ARTICLE_RULES do
        local rule = WAYSHRINE_ARTICLE_RULES[i]
        local stripped, count = text:gsub(rule.pattern, rule.replacement, 1)

        if count > 0 then
            stripped = zo_strtrim(stripped)
            if stripped ~= "" then
                return stripped
            end
        end
    end

    return text
end

local function stripArticle(text)
    for i = 1, #ARTICLE_PATTERNS do
        local stripped, count = text:gsub(ARTICLE_PATTERNS[i], "", 1)

        if count > 0 then
            stripped = zo_strtrim(stripped)
            if stripped ~= "" then
                return stripped
            end
        end
    end

    return text
end

local function addSuffix(text, suffix)
    if not suffix or suffix == "" then
        return text
    end

    if text == "" then
        return ""
    end

    if string.find(text, "%[" .. suffix .. "%]$", 1, false) then
        return text
    end

    return string.format("%s [%s]", text, suffix)
end

function Teleport.PrintTravelMessage(targetName, goldCost)
    targetName = Teleport.CleanText(targetName)
    if targetName == "" then
        return
    end

    local primary = res.Ccolor1
    local accent = res.Ccolor8
    local coloredTarget = accent .. targetName .. primary
    local message

    if goldCost and goldCost > 0 then
        local coloredCost = accent .. tostring(goldCost) .. primary
        message = zo_strformat(
                ArcanumGuildHall.GetDefaultLocaleString("TELEPORT_CHAT_TRAVEL_COST"),
                coloredTarget,
                coloredCost
        )
    else
        message = zo_strformat(
                ArcanumGuildHall.GetDefaultLocaleString("TELEPORT_CHAT_TRAVEL"),
                coloredTarget
        )
    end

    CHAT_ROUTER:AddSystemMessage(res.IconAA .. " " .. primary .. message .. "|r")
end

local function printWarning(key)
    CHAT_ROUTER:AddSystemMessage(res.IconAA .. " " .. res.Ccolor3 .. ArcanumGuildHall.GetDefaultLocaleString(key) .. "|r")
end

function Teleport.PrintInvalidTargetMessage()
    printWarning("TELEPORT_CHAT_INVALID_TARGET")
end

function Teleport.PrintWayshrineUnknownMessage()
    printWarning("TELEPORT_CHAT_WAYSHRINE_UNKNOWN")
end

function Teleport.PrintCantRecallAvAMessage()
    printWarning("TELEPORT_CHAT_CANT_RECALL_AVA")
end

function Teleport.IsBlockedByAvA()
    return IsInAvAZone()
end

function Teleport.CheckAvARestriction()
    if Teleport.IsBlockedByAvA() then
        Teleport.PrintCantRecallAvAMessage()
        return true
    end

    return false
end

function Teleport.GetCategoryDisplayName(categoryId)
    if categoryId == Teleport.CATEGORY.ZONE then
        return ArcanumGuildHall.GetDefaultLocaleString("TELEPORT_CATEGORY_ZONE")
    end

    if categoryId == Teleport.CATEGORY.DUNGEON then
        return ArcanumGuildHall.GetDefaultLocaleString("TELEPORT_CATEGORY_DUNGEON")
    end

    if categoryId == Teleport.CATEGORY.TRIAL then
        return ArcanumGuildHall.GetDefaultLocaleString("TELEPORT_CATEGORY_TRIAL")
    end

    if categoryId == Teleport.CATEGORY.ARENA then
        return ArcanumGuildHall.GetDefaultLocaleString("TELEPORT_CATEGORY_ARENA")
    end

    if categoryId == Teleport.CATEGORY.HOUSE then
        return ArcanumGuildHall.GetDefaultLocaleString("TELEPORT_CATEGORY_HOUSE")
    end

    return ArcanumGuildHall.GetDefaultLocaleString("TELEPORT_VALUE_EMPTY")
end

function Teleport.CleanTrialDisplayName(text)
    text = Teleport.CleanText(text)
    if text == "" then
        return ""
    end

    text = text:gsub("%s*%(%s*[Pp]rüfung%s*%)%s*$", "")
    text = text:gsub("%s*%(%s*[Tt]rial%s*%)%s*$", "")
    text = zo_strtrim(text)

    if text == "" then
        return ""
    end

    return Teleport.UppercaseFirst(text)
end

function Teleport.CleanDisplayNameByCategory(text, categoryId)
    text = Teleport.CleanText(text)
    if text == "" then
        return ""
    end

    if categoryId == Teleport.CATEGORY.TRIAL then
        text = Teleport.CleanTrialDisplayName(text)
    elseif categoryId == Teleport.CATEGORY.DUNGEON then
        text = text:gsub("%s*%(%s*[Vv]erlies%s*%)%s*$", "")
        text = text:gsub("%s*%(%s*[Dd]ungeon%s*%)%s*$", "")
        text = zo_strtrim(text)
    end

    if categoryId == Teleport.CATEGORY.TRIAL
            or categoryId == Teleport.CATEGORY.ARENA
            or categoryId == Teleport.CATEGORY.DUNGEON
            or categoryId == Teleport.CATEGORY.HOUSE then
        text = stripArticle(text)
    end

    text = zo_strtrim(text)

    if text == "" then
        return ""
    end

    return Teleport.UppercaseFirst(text)
end

function Teleport.CleanWayshrineDisplayName(text, categoryId)
    text = Teleport.CleanText(text)
    if text == "" then
        return ""
    end

    text = stripWayshrineArticle(text)
    text = zo_strtrim(text)

    if text == "" then
        return ""
    end

    text = Teleport.CleanDisplayNameByCategory(text, categoryId)

    if text == "" then
        return ""
    end

    return Teleport.UppercaseFirst(text)
end

function Teleport.GetTrialAbbreviation(text, zoneId, nodeIndex)
    local entry = zoneId and Teleport.GetZoneEntry(zoneId)
    if entry and entry.category == Teleport.CATEGORY.TRIAL and entry.abbreviation then
        return entry.abbreviation
    end

    local cleanName = Teleport.CleanTrialDisplayName(text)

    return nodeIndex and Teleport.GetTrialAbbreviationByNodeIndex(nodeIndex)
            or Teleport.GetTrialAbbreviationByNameKey(Teleport.NormalizeKey(cleanName))
            or Teleport.GetTrialAbbreviationByZoneKey(Teleport.NormalizeZoneMatchKey(cleanName))
end

function Teleport.FormatTargetDisplayName(text, categoryId, zoneId, nodeIndex)
    local displayName = Teleport.CleanWayshrineDisplayName(text, categoryId)

    if categoryId == Teleport.CATEGORY.TRIAL then
        displayName = addSuffix(displayName, Teleport.GetTrialAbbreviation(displayName, zoneId, nodeIndex))
    end

    return displayName
end

function Teleport.ContainsSearch(haystack, needle)
    return string.find(haystack, needle, 1, true) ~= nil
end

function Teleport.SameDisplayName(a, b)
    return zo_strlower(a) == zo_strlower(b)
end

function Teleport.GetCostText(nodeId)
    return GetRecallCost(nodeId) .. "g"
end

function Teleport.GetCategoryIdByKey(key)
    return Teleport.CATEGORY_ID_BY_KEY[key] or Teleport.CATEGORY.ZONE
end

function Teleport.GetCategoryKeyById(categoryId)
    return Teleport.CATEGORY_KEY_BY_ID[categoryId] or "zone"
end

function Teleport.CreateDividerEntry(text)
    return {
        entryType = "divider",
        text = text or "----------------",
    }
end

function Teleport.CreateActionEntry(text, tooltipText, callback, details)
    return {
        entryType = "action",
        text = text or "",
        tooltip = tooltipText or text or "",
        callback = callback,
        details = details or {},
    }
end

function Teleport.GetSortKey(text)
    return (Teleport.NormalizeKey(text):gsub("ä", "a"):gsub("ö", "o"):gsub("ü", "u"):gsub("ß", "ss"))
end

function Teleport.CompareEntries(a, b)
    return a.details.sortKey < b.details.sortKey
end

function Teleport.FillSearchData(details)
    details = details or {}
    details.searchTarget = Teleport.NormalizeKey(details.target or "")
    details.sortKey = Teleport.GetSortKey(details.target or "")
    details.searchDisplayName = Teleport.NormalizeKey(details.displayName or "")
    details.searchSource = Teleport.NormalizeKey(details.source or "")
    details.searchZone = Teleport.NormalizeKey(details.zone or "")
    return details
end

function Teleport.CreateSearchEntry(text, tooltipText, callback, details)
    return Teleport.CreateActionEntry(text, tooltipText, callback, Teleport.FillSearchData(details))
end

function Teleport.CanFavoriteEntry(entry)
    if not entry or entry.entryType ~= "action" then
        return false
    end

    local details = entry.details or {}

    if details.isUnknown then
        return false
    end

    if details.isGuildHouse then
        return false
    end

    if entry.callback == nil then
        return false
    end

    return true
end

function Teleport.GetFavoritesStore()
    return ArcanumGuildHall.db.teleportFavorites
end

function Teleport.MigrateFavoriteKeys()
    if ArcanumGuildHall.db.teleportFavoritesVersion >= 2 then
        return
    end

    local store = Teleport.GetFavoritesStore()

    local keysToRemove = {}

    for key, value in pairs(store) do
        if value then
            local categoryKey, targetKey = string.match(key, "^text:([^:]+):([^:]+):")

            if categoryKey and targetKey and targetKey ~= "" then
                local newKey = table.concat({
                    "target",
                    categoryKey,
                    targetKey,
                }, ":")

                store[newKey] = true
                keysToRemove[#keysToRemove + 1] = key
            end
        end
    end

    for i = 1, #keysToRemove do
        store[keysToRemove[i]] = nil
    end

    ArcanumGuildHall.db.teleportFavoritesVersion = 2
end

function Teleport.GetFavoriteKey(entry)
    if not Teleport.CanFavoriteEntry(entry) then
        return nil
    end

    local details = entry.details or {}

    if details.houseId and details.houseId > 0 then
        return "house:" .. tostring(details.houseId)
    end

    if details.nodeId and details.nodeId > 0 then
        return "node:" .. tostring(details.nodeId)
    end

    if details.zoneId and details.zoneId > 0 then
        return table.concat({
            "zone",
            tostring(details.category or 0),
            tostring(details.zoneId),
        }, ":")
    end

    local targetKey = Teleport.NormalizeKey(details.target or entry.text or "")
    if targetKey == "" then
        return nil
    end

    return table.concat({
        "target",
        tostring(details.category or 0),
        targetKey,
    }, ":")
end

function Teleport.IsFavorite(entry)
    if not Teleport.CanFavoriteEntry(entry) then
        return false
    end

    local key = Teleport.GetFavoriteKey(entry)

    return key ~= nil and Teleport.GetFavoritesStore()[key] == true
end

function Teleport.SetFavorite(entry, isFavorite)
    if not Teleport.CanFavoriteEntry(entry) then
        return false
    end

    local key = Teleport.GetFavoriteKey(entry)
    if not key then
        return false
    end

    Teleport.GetFavoritesStore()[key] = isFavorite or nil

    return true
end

function Teleport.ToggleFavorite(entry)
    if not Teleport.CanFavoriteEntry(entry) then
        return false
    end

    local newState = not Teleport.IsFavorite(entry)
    Teleport.SetFavorite(entry, newState)
    return newState
end

function Teleport.TravelToKnownHouse(houseId, travelOutside, houseName)
    if Teleport.CheckAvARestriction() then
        return false
    end

    if not houseId or houseId <= 0 then
        Teleport.PrintInvalidTargetMessage()
        return false
    end

    Teleport.pendingNodeRefreshAfterTravel = true
    RequestJumpToHouse(houseId, travelOutside == true)
    Teleport.PrintTravelMessage(houseName or "")
    return true
end

function Teleport.TravelToPrimaryHouse(travelOutside, houseName)
    if Teleport.CheckAvARestriction() then
        return false
    end

    local primaryHouseId = GetHousingPrimaryHouse()
    if primaryHouseId == 0 then
        Teleport.PrintInvalidTargetMessage()
        return false
    end

    Teleport.pendingNodeRefreshAfterTravel = true
    RequestJumpToHouse(primaryHouseId, travelOutside == true)
    Teleport.PrintTravelMessage(houseName or "")
    return true
end

function Teleport.PreviewUnownedHouse(houseId, houseName)
    if Teleport.CheckAvARestriction() then
        return false
    end

    if not houseId or houseId <= 0 then
        Teleport.PrintInvalidTargetMessage()
        return false
    end

    Teleport.pendingNodeRefreshAfterTravel = true
    RequestJumpToHouse(houseId, false)
    Teleport.PrintTravelMessage(houseName or "")
    return true
end
