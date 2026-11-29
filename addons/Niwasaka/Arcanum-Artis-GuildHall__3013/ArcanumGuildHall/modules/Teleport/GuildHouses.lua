local ArcanumGuildHall = _G["ArcanumGuildHall"]

local res = ArcanumGuildHallMediaRes

local function cleanText(text)
    return ArcanumGuildHall.Teleport.CleanText(text)
end

local function stripTextureText(text)
    return cleanText((text:gsub("|t.-|t", "")))
end

local function getGuildHouseSearchText(title, linkText)
    local text = table.concat({
        stripTextureText(title),
        stripTextureText(linkText),
    }, " ")

    text = ArcanumGuildHall.Teleport.NormalizeKey(text)
    text = text:gsub("%s+", " ")
    return zo_strtrim(text)
end

local function getGuildHouseType(title, linkText)
    local text = getGuildHouseSearchText(title, linkText)

    if string.find(text, "handwerk", 1, true) then
        return "craft"
    end

    if string.find(text, "auktion", 1, true) or string.find(text, "gildenladen", 1, true) then
        return "auction"
    end

    if string.find(text, "gildenhaus", 1, true) then
        return "guild"
    end

    return "other"
end

local GUILD_HOUSE_ICONS = {
    craft = res.IconPortGuildHouseCraft,
    auction = res.IconPortGuildHouseAuction,
    guild = res.IconPortGuildHouseGuild,
    other = res.IconPortGuildHouseFallback,
}

local function buildGuildHouseCallback(houseId, ownerName, targetName)
    return function()
        local Teleport = ArcanumGuildHall.Teleport

        if Teleport.CheckAvARestriction() then
            return
        end

        Teleport.pendingNodeRefreshAfterTravel = true

        if ownerName == "" or Teleport.SameDisplayName(ownerName, GetDisplayName()) then
            RequestJumpToHouse(houseId, false)
        else
            JumpToSpecificHouse(ownerName, houseId, false)
        end

        Teleport.PrintTravelMessage(targetName)
    end
end

function ArcanumGuildHall:IsInArcanumGuild()
    return self:findGuildIndex() > 0
end

function ArcanumGuildHall:GetGuildHouseData()
    local guildDesc = GetGuildDescription(self.guildId)
    local cache = self.guildHouseDataCache

    if cache and cache.guildDesc == guildDesc then
        return cache.houses
    end

    local houses = {}
    local seen = {}
    local searchIndex = 1

    while true do
        local linkStart, linkEnd, houseIdText, ownerText, linkText = string.find(
                guildDesc,
                "|H%d+:housing:(%d+):([^|]+)|h(.-)|h",
                searchIndex
        )

        if not linkStart then
            break
        end

        local linePrefix = guildDesc:sub(1, linkStart - 1):match("([^\r\n]*)$")
        linePrefix = linePrefix:gsub("[%s:%-–—]+$", "")

        local houseId = tonumber(houseIdText)
        local ownerName = cleanText(ownerText)
        local title = cleanText(linePrefix)
        local visibleLinkText = cleanText(linkText)
        local dedupeKey = houseId .. "|" .. zo_strlower(ownerName) .. "|" .. zo_strlower(title)

        if houseId > 0 and not seen[dedupeKey] then
            seen[dedupeKey] = true

            houses[#houses + 1] = {
                title = title,
                houseId = houseId,
                name = ownerName,
                linkText = visibleLinkText,
            }
        end

        searchIndex = linkEnd + 1
    end

    self.guildHouseDataCache = {
        guildDesc = guildDesc,
        houses = houses,
    }

    return houses
end

function ArcanumGuildHall:GetGuildHouseEntries()
    local Teleport = self.Teleport
    local houses = self:GetGuildHouseData()

    if #houses == 0 then
        return {
            Teleport.CreateDividerEntry(self.GetDefaultLocaleString("TELEPORT_EMPTY_ENTRIES"))
        }
    end

    local entries = {}
    local sourceName = cleanText(self.GetDefaultLocaleString("TELEPORT_SOURCE_ADDON"))

    for _, house in ipairs(houses) do
        local targetName = stripTextureText(house.title)
        if targetName == "" then
            targetName = stripTextureText(house.linkText)
        end
        if targetName == "" then
            targetName = self.GetDefaultLocaleString("TELEPORT_TARGET_GUILD_HOUSE")
        end

        local ownerName = house.name
        local houseType = getGuildHouseType(house.title, house.linkText)

        entries[#entries + 1] = Teleport.CreateSearchEntry(
                targetName,
                "",
                buildGuildHouseCallback(house.houseId, ownerName, targetName),
                {
                    target = targetName,
                    displayName = "",
                    source = sourceName,
                    zone = ownerName,
                    cost = "",
                    category = Teleport.CATEGORY.HOUSE,
                    wayshrine = targetName,
                    customIcon = GUILD_HOUSE_ICONS[houseType],
                    guildHouseType = houseType,
                    houseId = house.houseId,
                    ownerDisplayName = ownerName,
                    isOwnedHouse = false,
                    isPreviewHouse = false,
                    isGuildHouse = true,
                }
        )
    end

    return entries
end
