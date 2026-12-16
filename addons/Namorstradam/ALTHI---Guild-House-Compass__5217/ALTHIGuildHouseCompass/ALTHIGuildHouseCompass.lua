ALTHIGuildHouseCompass = ALTHIGuildHouseCompass or {}

local GuildCompass = ALTHIGuildHouseCompass
local ADDON_NAME = "ALTHIGuildHouseCompass"
local ADDON_FOLDER_NAME = "ALTHIGuildHouseCompass"
local SAVED_VARIABLES_NAME = "ESOAddonWorkshopGuildHelperSavedVariables"
local KOFI_DONATION_URL = "https://ko-fi.com/namorstradam"
local SEARCH_LABEL_NAME = ADDON_NAME .. "NameSearchLabel"
local SEARCH_BACKDROP_NAME = ADDON_NAME .. "NameSearchBackdrop"
local SEARCH_EDIT_NAME = ADDON_NAME .. "NameSearchEdit"
local FAVORITES_BUTTON_NAME = ADDON_NAME .. "FavoritesButton"
local ROW_FAVORITE_NAME = ADDON_NAME .. "RowFavorite"
local ROW_TRAVEL_NAME = ADDON_NAME .. "RowTravel"
local OWN_WINDOW_NAME = ADDON_NAME .. "OwnGuildWindow"
local OWN_WINDOW_ROWS_NAME = OWN_WINDOW_NAME .. "Rows"
local OWN_HOUSE_ROWS_NAME = OWN_WINDOW_NAME .. "HouseRows"
local SEARCH_AREA_HEIGHT = 82
local NATIVE_SEARCH_WIDTH = 240
local WAYSHRINE_ICON = "EsoUI/Art/Icons/poi/poi_wayshrine_complete.dds"
local OPACITY_OFF_ICON = "ALTHIGuildHouseCompass/art/visibility_off.dds"
local OPACITY_ON_ICON = "ALTHIGuildHouseCompass/art/visibility_on.dds"
local wayshrineMatchCache = {}
local wayshrineCatalog
local traderCityIconCache = {}
local OWN_WINDOW_VISIBLE_ROWS = 12
local OWN_WINDOW_ROW_HEIGHT = 66
local OWN_WINDOW_MIN_WIDTH = 860
local OWN_WINDOW_MIN_HEIGHT = 50
local ADDON_VERSION = "1.0.0"
local NormalizeText
local CleanHouseName
local RefreshOwnGuildWindow
local OpenOwnGuildWindow
local RefreshOwnHouseWindow

local function GetHouseFavorites()
    if not GuildCompass.savedVariables then
        return {}
    end
    if type(GuildCompass.savedVariables.houseFavorites) ~= "table" then
        GuildCompass.savedVariables.houseFavorites = {}
    end
    return GuildCompass.savedVariables.houseFavorites
end

local function HouseFavoriteKey(owner, houseId)
    return NormalizeText(owner) .. ":" .. tostring(houseId)
end

local function SortedHouseFavorites()
    local entries = {}
    for _, favorite in pairs(GetHouseFavorites()) do
        if type(favorite) == "table" and type(favorite.owner) == "string"
            and type(favorite.houseId) == "number" and type(favorite.name) == "string" then
            entries[#entries + 1] = favorite
        end
    end
    table.sort(entries, function(left, right)
        local leftOrder = tonumber(left.sortOrder)
        local rightOrder = tonumber(right.sortOrder)
        if leftOrder and rightOrder then
            if leftOrder ~= rightOrder then
                return leftOrder < rightOrder
            end
        elseif leftOrder then
            return true
        elseif rightOrder then
            return false
        end
        local leftName = NormalizeText(CleanHouseName(left.customName and left.customName ~= ""
            and left.customName or left.name))
        local rightName = NormalizeText(CleanHouseName(right.customName and right.customName ~= ""
            and right.customName or right.name))
        if leftName == rightName then
            return NormalizeText(left.owner) < NormalizeText(right.owner)
        end
        return leftName < rightName
    end)

    -- Older saved favorites have no order yet. Their current alphabetic order
    -- becomes the initial order; subsequent changes stay in SavedVariables.
    for index, favorite in ipairs(entries) do
        favorite.sortOrder = index
    end

    local result = {}
    for index, favorite in ipairs(entries) do
        result[#result + 1] = {
            key = HouseFavoriteKey(favorite.owner, favorite.houseId),
            owner = favorite.owner,
            houseId = favorite.houseId,
            name = CleanHouseName(favorite.customName and favorite.customName ~= ""
                and favorite.customName or favorite.name),
            originalName = CleanHouseName(favorite.name),
            guildId = favorite.guildId,
            guildName = favorite.guildName,
            position = index,
        }
    end
    return result
end

CleanHouseName = function(name)
    name = type(name) == "string" and name or ""
    if zo_strformat then
        name = zo_strformat("<<1>>", name)
    end
    return (name:gsub("%^%a+$", ""))
end

local function AddCurrentHouseFavorite()
    if not GetCurrentZoneHouseId or not GetCurrentHouseOwner then
        return
    end
    local houseId = GetCurrentZoneHouseId()
    local owner = GetCurrentHouseOwner()
    if type(houseId) ~= "number" or houseId <= 0 or type(owner) ~= "string" or owner == "" then
        return
    end

    local name = ""
    if GetCollectibleIdForHouse and GetCollectibleName then
        local collectibleId = GetCollectibleIdForHouse(houseId)
        if collectibleId and collectibleId > 0 then
            name = CleanHouseName(GetCollectibleName(collectibleId))
        end
    end
    if name == "" then
        name = GetString(SI_ALTHIGUILDHOUSECOMPASS_HOUSE_GENERIC_NAME)
    end

    local orderedFavorites = SortedHouseFavorites()
    local key = HouseFavoriteKey(owner, houseId)
    local houseFavorites = GetHouseFavorites()
    local existing = houseFavorites[key]
    houseFavorites[key] = {
        owner = owner,
        houseId = houseId,
        name = name,
        customName = existing and existing.customName or nil,
        sortOrder = existing and existing.sortOrder or (#orderedFavorites + 1),
        guildId = existing and existing.guildId or nil,
        guildName = existing and existing.guildName or nil,
    }
    if RefreshOwnHouseWindow then
        RefreshOwnHouseWindow()
    end
end

local function MoveHouseFavorite(button, direction)
    local favorite = button and button.favorite
    if not favorite then
        return
    end
    local orderedFavorites = SortedHouseFavorites()
    local current = orderedFavorites[favorite.position]
    local neighbor = orderedFavorites[favorite.position + direction]
    if not current or not neighbor then
        return
    end
    local storedCurrent = GetHouseFavorites()[current.key]
    local storedNeighbor = GetHouseFavorites()[neighbor.key]
    if storedCurrent and storedNeighbor then
        storedCurrent.sortOrder, storedNeighbor.sortOrder = storedNeighbor.sortOrder, storedCurrent.sortOrder
        RefreshOwnHouseWindow()
    end
end

local function RequestHouseTravel(favorite, travelButton)
    if not favorite or type(favorite.owner) ~= "string" or type(favorite.houseId) ~= "number" then
        return
    end
    if NormalizeText(favorite.owner) == NormalizeText(GetDisplayName()) then
        if not travelButton or not ClearMenu or not AddMenuItem or not ShowMenu or not RequestJumpToHouse then
            return
        end
        local houseId = favorite.houseId
        ClearMenu()
        AddMenuItem(GetString(SI_HOUSING_BOOK_ACTION_TRAVEL_TO_HOUSE_INSIDE), function()
            RequestJumpToHouse(houseId, false)
            SCENE_MANAGER:ShowBaseScene()
        end)
        AddMenuItem(GetString(SI_HOUSING_BOOK_ACTION_TRAVEL_TO_HOUSE_OUTSIDE), function()
            RequestJumpToHouse(houseId, true)
            SCENE_MANAGER:ShowBaseScene()
        end)
        ShowMenu(travelButton)
        return
    end

    local housingSocialManager = HOUSING_SOCIAL_MANAGER
    if housingSocialManager and housingSocialManager.ShowVisitHouseLinkConfirmationDialog then
        housingSocialManager:ShowVisitHouseLinkConfirmationDialog(favorite.houseId, favorite.owner)
    end
end

local function AssignHouseToGuild(favorite, guildId, guildName)
    local stored = favorite and GetHouseFavorites()[favorite.key]
    if not stored then
        return
    end
    stored.guildId = guildId
    stored.guildName = guildId and guildName or nil
    RefreshOwnHouseWindow()
end

local function ShowHouseGuildMenu(button)
    if not button or not button.favorite or not ClearMenu or not AddMenuItem or not ShowMenu then
        return
    end
    ClearMenu()
    AddMenuItem(GetString(SI_ALTHIGUILDHOUSECOMPASS_HOUSE_NO_GUILD), function()
        AssignHouseToGuild(button.favorite, nil, nil)
    end)
    if GetNumGuilds and GetGuildId and GetGuildName then
        for index = 1, GetNumGuilds() do
            local guildId = GetGuildId(index)
            local guildName = GetGuildName(guildId)
            if guildId and guildName and guildName ~= "" then
                local selectedGuildId = guildId
                local selectedGuildName = guildName
                AddMenuItem(guildName, function()
                    AssignHouseToGuild(button.favorite, selectedGuildId, selectedGuildName)
                end)
            end
        end
    end
    ShowMenu(button)
end

local function SetHouseRenameMode(row, enabled)
    row.editing = enabled
    row.editingKey = enabled and row.favorite and row.favorite.key or nil
    row.nameLabel:SetHidden(enabled)
    row.renameButton:SetHidden(enabled)
    row.guildButton:SetHidden(enabled)
    row.editBackdrop:SetHidden(not enabled)
    row.editBox:SetHidden(not enabled)
    row.saveNameButton:SetHidden(not enabled)
    row.cancelNameButton:SetHidden(not enabled)
    if enabled then
        row.editBox:SetText(row.favorite.name)
        row.editBox:TakeFocus()
    end
end

local function BeginHouseRename(button)
    local row = button and button:GetParent()
    if row and row.favorite then
        SetHouseRenameMode(row, true)
    end
end

local function SaveHouseRename(button)
    local row = button and button:GetParent()
    local favorite = row and row.favorite
    local stored = favorite and GetHouseFavorites()[favorite.key]
    if not stored then
        return
    end
    local customName = zo_strtrim(row.editBox:GetText() or "")
    if customName == "" or NormalizeText(customName) == NormalizeText(CleanHouseName(stored.name)) then
        stored.customName = nil
    else
        stored.customName = customName
    end
    SetHouseRenameMode(row, false)
    RefreshOwnHouseWindow()
end

local function CancelHouseRename(button)
    local row = button and button:GetParent()
    if row then
        SetHouseRenameMode(row, false)
    end
end

local function SaveHouseRenameFromEditBox(editBox)
    local backdrop = editBox and editBox:GetParent()
    local row = backdrop and backdrop:GetParent()
    if row and row.saveNameButton then
        SaveHouseRename(row.saveNameButton)
    end
end

local function CancelHouseRenameFromEditBox(editBox)
    local backdrop = editBox and editBox:GetParent()
    local row = backdrop and backdrop:GetParent()
    if row and row.cancelNameButton then
        CancelHouseRename(row.cancelNameButton)
    end
end

local function AltiGoldText(text)
    local quality = ITEM_DISPLAY_QUALITY_LEGENDARY or ITEM_QUALITY_LEGENDARY or 5
    return GetItemQualityColor(quality):Colorize(text)
end

local function GoldIcon(size)
    size = size or 16
    local icon = GetCurrencyKeyboardIcon and CURT_MONEY and GetCurrencyKeyboardIcon(CURT_MONEY)
    return string.format("|t%d:%d:%s|t", size, size,
        icon or "EsoUI/Art/currency/currency_gold.dds")
end

NormalizeText = function(text)
    return zo_strlower(zo_strtrim(text or ""))
end

local function GetFavorites()
    if not GuildCompass.savedVariables then
        return {}
    end
    if type(GuildCompass.savedVariables.favorites) ~= "table" then
        GuildCompass.savedVariables.favorites = {}
    end
    return GuildCompass.savedVariables.favorites
end

local function IsFavorite(guildId)
    local favorites = GetFavorites()
    return guildId ~= nil and favorites[tostring(guildId)] ~= nil
end

local function SortedFavorites()
    local result = {}
    for guildId, favorite in pairs(GetFavorites()) do
        if type(favorite) == "table" and type(favorite.name) == "string" and favorite.name ~= "" then
            result[#result + 1] = { guildId = guildId, name = favorite.name, traderText = favorite.traderText }
        end
    end
    table.sort(result, function(left, right)
        return NormalizeText(left.name) < NormalizeText(right.name)
    end)
    return result
end

local function UpdateFavoritesButton()
    if not GuildCompass.favoritesButton then
        return
    end
    GuildCompass.favoritesButton:SetText(string.format(
        "%s (%d)", GetString(SI_ALTHIGUILDHOUSECOMPASS_FAVORITES), #SortedFavorites()))
end

local function SetFavorite(guildData, value)
    if not guildData or guildData.guildId == nil then
        return
    end
    local favorites = GetFavorites()
    local key = tostring(guildData.guildId)
    if value then
        favorites[key] = {
            name = guildData.guildName or "",
            traderText = guildData.guildTraderText or "",
        }
    else
        favorites[key] = nil
    end
    UpdateFavoritesButton()
    GuildCompass.ownGuildsCache = nil
    if RefreshOwnGuildWindow then
        RefreshOwnGuildWindow()
    end
end

local function LocalGuildNameMatches(guildData, searchText)
    local name = NormalizeText(guildData and guildData.guildName)
    return searchText == "" or string.find(name, searchText, 1, true) ~= nil
end

local function HasGuildTrader(traderText)
    if type(traderText) ~= "string" or zo_strtrim(traderText) == "" then
        return false
    end
    local defaultText = GetString(SI_GUILD_FINDER_GUILD_INFO_DEFAULT_ATTRIBUTE_VALUE)
    return NormalizeText(traderText) ~= NormalizeText(defaultText)
end

local function ApplyNameFilter(listObject, sourceEntries)
    if not GuildCompass.searchEdit or not listObject or not listObject.list then
        return
    end

    local searchText = NormalizeText(GuildCompass.searchEdit:GetText())
    local scrollData = ZO_ScrollList_GetDataList(listObject.list)
    local originalEntryCount = #sourceEntries
    for index = #scrollData, 1, -1 do
        scrollData[index] = nil
    end

    for _, entry in ipairs(sourceEntries) do
        if LocalGuildNameMatches(entry.data, searchText) then
            scrollData[#scrollData + 1] = entry
        end
    end

    ZO_ScrollList_Commit(listObject.list)

    if searchText ~= "" and originalEntryCount > 0 and #scrollData == 0 then
        listObject.resultsLabel:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_NAME_SEARCH_NO_MATCH))
        listObject.resultsLabel:SetHidden(false)
    else
        listObject:UpdateResultsLabel()
    end
end

local function CaptureAndApplyNameFilter(listObject)
    local data = ZO_ScrollList_GetDataList(listObject.list)
    local snapshot = {}
    for index, entry in ipairs(data) do
        snapshot[index] = entry
    end
    GuildCompass.fullGuildEntries = snapshot
    ApplyNameFilter(listObject, snapshot)
end

local function RefreshNameFilter()
    local listObject = GUILD_BROWSER_GUILD_LIST_KEYBOARD
    if not listObject or not GUILD_BROWSER_MANAGER then
        return
    end

    if GuildCompass.fullGuildEntries then
        ApplyNameFilter(listObject, GuildCompass.fullGuildEntries)
        return
    end

    local searchState = GUILD_BROWSER_MANAGER:GetSearchState()
    if searchState == GUILD_FINDER_SEARCH_STATE_NONE or searchState == GUILD_FINDER_SEARCH_STATE_COMPLETE then
        listObject:RefreshList()
    end
end

local function WordTokens(text)
    local tokens = {}
    for token in (text or ""):gmatch("[^%s%p]+") do
        if #token >= 4 then
            tokens[#tokens + 1] = token
        end
    end
    return tokens
end

local function BuildWayshrineCatalog()
    if wayshrineCatalog then
        return wayshrineCatalog
    end

    wayshrineCatalog = {}
    if not GetNumFastTravelNodes or not GetFastTravelNodeInfo or not GetFastTravelNodePOIIndicies
        or not GetPOIInfo or not GetPOIType or not GetZoneId or not POI_TYPE_WAYSHRINE
        or not GetFastTravelNodeHouseId or not GetFastTravelNodeOutboundOnlyInfo then
        return wayshrineCatalog
    end

    for nodeIndex = 1, GetNumFastTravelNodes() do
        local _, nodeName, _, _, nodeIcon, _, poiType, _, linkedCollectibleLocked = GetFastTravelNodeInfo(nodeIndex)
        if not linkedCollectibleLocked and poiType == POI_TYPE_WAYSHRINE
            and GetFastTravelNodeHouseId(nodeIndex) == 0
            and not GetFastTravelNodeOutboundOnlyInfo(nodeIndex) then
            local zoneIndex, poiIndex = GetFastTravelNodePOIIndicies(nodeIndex)
            if zoneIndex and zoneIndex > 0 and poiIndex and poiIndex > 0
                and GetPOIType(zoneIndex, poiIndex) == POI_TYPE_WAYSHRINE then
                local tokens = WordTokens(nodeName)
                for _, token in ipairs(WordTokens(GetPOIInfo(zoneIndex, poiIndex))) do
                    tokens[#tokens + 1] = token
                end
                wayshrineCatalog[#wayshrineCatalog + 1] = {
                    index = nodeIndex,
                    name = nodeName,
                    icon = nodeIcon,
                    zoneId = GetZoneId(zoneIndex),
                    zoneIndex = zoneIndex,
                    poiKey = tostring(zoneIndex) .. ":" .. tostring(poiIndex),
                    poiIndex = poiIndex,
                    tokens = tokens,
                }
            end
        end
    end
    return wayshrineCatalog
end

local function TraderCityIcon(traderText, wayshrine)
    local cacheKey = NormalizeText(traderText)
    if traderCityIconCache[cacheKey] ~= nil then
        return traderCityIconCache[cacheKey] or wayshrine.icon or WAYSHRINE_ICON
    end

    local bestIcon
    local bestScore = 0
    local ambiguous = false
    if wayshrine and wayshrine.zoneIndex and GetNumPOIs and GetPOIInfo and GetPOIMapInfo then
        for poiIndex = 1, GetNumPOIs(wayshrine.zoneIndex) do
            if GetPOIType(wayshrine.zoneIndex, poiIndex) == POI_TYPE_STANDARD then
                local poiName = GetPOIInfo(wayshrine.zoneIndex, poiIndex)
                local score = 0
                for _, token in ipairs(WordTokens(poiName)) do
                    if #token > score and string.find(cacheKey, NormalizeText(token), 1, true) then
                        score = #token
                    end
                end
                if score > bestScore then
                    local _, _, _, icon = GetPOIMapInfo(wayshrine.zoneIndex, poiIndex)
                    bestIcon = icon
                    bestScore = score
                    ambiguous = false
                elseif score > 0 and score == bestScore then
                    ambiguous = true
                end
            end
        end
    end

    if ambiguous then
        bestIcon = nil
    end
    traderCityIconCache[cacheKey] = bestIcon or false
    return bestIcon or wayshrine.icon or WAYSHRINE_ICON
end

local function CurrentWayshrineData(node)
    local known, nodeName = GetFastTravelNodeInfo(node.index)
    node.name = nodeName or node.name
    node.known = known == true
    node.cost = node.known and GetRecallCost and GetRecallCost(node.index) or nil
    node.currency = node.known and GetRecallCurrency and GetRecallCurrency(node.index) or nil
    return node
end

local function CanOfferWayshrineTravel(wayshrine)
    return wayshrine ~= nil and wayshrine.known and wayshrine.cost ~= nil
        and wayshrine.currency == CURT_MONEY
end

local function FindTraderWayshrine(traderText)
    if type(traderText) ~= "string" or traderText == "" or not GetNumFastTravelNodes
        or not GetFastTravelNodeInfo or not GetFastTravelNodePOIIndicies or not GetPOIInfo
        or not GetPOIType or not GetZoneId or not GetRecallCost or not GetRecallCurrency
        or not POI_TYPE_WAYSHRINE or not GetFastTravelNodeHouseId
        or not GetFastTravelNodeOutboundOnlyInfo then
        return nil
    end

    local normalizedTraderText = NormalizeText(traderText)
    if wayshrineMatchCache[normalizedTraderText] ~= nil then
        local cachedMatches = wayshrineMatchCache[normalizedTraderText]
        if not cachedMatches then
            return nil
        end
        local catalog = BuildWayshrineCatalog()
        local bestIndex = cachedMatches[1]
        local bestNameLength = math.huge
        for _, candidateIndex in ipairs(cachedMatches) do
            local candidate = catalog[candidateIndex]
            local nameLength = #WordTokens(candidate.name)
            if nameLength < bestNameLength then
                bestIndex = candidateIndex
                bestNameLength = nameLength
            end
        end
        return CurrentWayshrineData(catalog[bestIndex])
    end

    local candidates = {}
    local bestTokenLength = 0
    local catalog = BuildWayshrineCatalog()
    for catalogIndex, node in ipairs(catalog) do
        local matchLength = 0
        for _, token in ipairs(node.tokens) do
            if #token > matchLength and string.find(normalizedTraderText, NormalizeText(token), 1, true) then
                matchLength = #token
            end
        end

        if matchLength > 0 then
            local candidate = { index = catalogIndex, node = node }
            if matchLength > bestTokenLength then
                candidates = { candidate }
                bestTokenLength = matchLength
            elseif matchLength == bestTokenLength then
                candidates[#candidates + 1] = candidate
            end
        end
    end

    if #candidates == 0 then
        wayshrineMatchCache[normalizedTraderText] = false
        return nil
    end

    -- Trader text identifies a city/zone, not necessarily one unique wayshrine.
    -- Keep same-zone candidates, then prefer the shortest matching wayshrine
    -- name (the city shrine) rather than an outlying shrine such as a nearby
    -- temple. Matches spanning zones remain ambiguous.
    local best = candidates[1].node
    if best.zoneId == nil or best.zoneId <= 0 then
        wayshrineMatchCache[normalizedTraderText] = false
        return nil
    end
    for index = 2, #candidates do
        local candidate = candidates[index]
        if candidate.node.zoneId == nil or candidate.node.zoneId <= 0
            or candidate.node.zoneId ~= best.zoneId then
            wayshrineMatchCache[normalizedTraderText] = false
            return nil
        end
    end
    local candidateIndices = {}
    for _, candidate in ipairs(candidates) do
        candidateIndices[#candidateIndices + 1] = candidate.index
    end
    wayshrineMatchCache[normalizedTraderText] = candidateIndices
    return FindTraderWayshrine(traderText)
end

local function BuildSocialTravelTargets()
    local targets = {}
    local myName = NormalizeText(GetDisplayName())
    local function add(name, online, hasCharacter, zoneId, kind)
        if type(name) ~= "string" or name == "" or NormalizeText(name) == myName or not online
            or not hasCharacter or type(zoneId) ~= "number" or zoneId <= 0
            or not CanJumpToPlayerInZone or not CanJumpToPlayerInZone(zoneId) then
            return
        end
        local key = tostring(zoneId)
        local old = targets[key]
        if not old or (old.kind == "guild" and kind == "friend") then
            targets[key] = { name = name, zoneId = zoneId, kind = kind }
        end
    end

    if GetNumFriends and GetFriendInfo and GetFriendCharacterInfo then
        for index = 1, GetNumFriends() do
            local name, _, status = GetFriendInfo(index)
            if status ~= PLAYER_STATUS_OFFLINE then
                local hasCharacter, _, _, _, _, _, _, zoneId = GetFriendCharacterInfo(index)
                add(name, status ~= nil and status ~= PLAYER_STATUS_OFFLINE, hasCharacter, zoneId, "friend")
            end
        end
    end

    if GetNumGuilds and GetGuildId and GetNumGuildMembers and GetGuildMemberInfo and GetGuildMemberCharacterInfo then
        for guildIndex = 1, GetNumGuilds() do
            local guildId = GetGuildId(guildIndex)
            for memberIndex = 1, GetNumGuildMembers(guildId) do
                local name, _, _, status = GetGuildMemberInfo(guildId, memberIndex)
                if status ~= PLAYER_STATUS_OFFLINE then
                    local hasCharacter, _, _, _, _, _, _, zoneId = GetGuildMemberCharacterInfo(guildId, memberIndex)
                    add(name, status ~= nil and status ~= PLAYER_STATUS_OFFLINE, hasCharacter, zoneId, "guild")
                end
            end
        end
    end
    return targets
end

local function GetSocialTravelTargets(refresh)
    local now = GetFrameTimeSeconds and GetFrameTimeSeconds() or 0
    if not refresh and GuildCompass.socialTravelTargets
        and now - (GuildCompass.socialTravelTargetsAt or 0) < 10 then
        return GuildCompass.socialTravelTargets
    end
    GuildCompass.socialTravelTargets = BuildSocialTravelTargets()
    GuildCompass.socialTravelTargetsAt = now
    return GuildCompass.socialTravelTargets
end

local function CanTravelNow()
    return not (IsUnitInCombat and IsUnitInCombat("player"))
        and not (IsUnitDead and IsUnitDead("player"))
        and not (IsInCampaign and IsInCampaign())
        and CanLeaveCurrentLocationViaTeleport and CanLeaveCurrentLocationViaTeleport()
        and not (ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog())
end

local function CleanLocalizedText(text)
    text = type(text) == "string" and text or ""
    if zo_strformat then
        text = zo_strformat("<<1>>", text)
    end
    text = text:gsub("%^%a+$", "")
    text = text:gsub("^[Dd]er%s+", ""):gsub("^[Dd]ie%s+", ""):gsub("^[Dd]as%s+", "")
    return text
end

local function AddTravelTooltip(control)
    local guildData = control.guildData
    local wayshrine = FindTraderWayshrine(guildData and guildData.guildTraderText)

    if wayshrine then
        InformationTooltip:AddLine(AltiGoldText(CleanLocalizedText(wayshrine.name)), "ZoFontWinH4")
        if wayshrine.known and wayshrine.cost ~= nil then
            InformationTooltip:AddLine(string.format(
                GetString(SI_ALTHIGUILDHOUSECOMPASS_TRAVEL_COST),
                wayshrine.cost, GoldIcon(18)), "ZoFontWinH4")
        else
            InformationTooltip:AddLine(GetString(SI_ALTHIGUILDHOUSECOMPASS_TRAVEL_SHRINE_UNKNOWN),
                "ZoFontWinH4")
        end
    else
        InformationTooltip:AddLine(GetString(SI_ALTHIGUILDHOUSECOMPASS_TRAVEL_UNAVAILABLE),
            "ZoFontWinH4")
    end
end

local function RequestPlayerTravel(guildData)
    local wayshrine = guildData and FindTraderWayshrine(guildData.guildTraderText)
    if not wayshrine or not CanTravelNow() then
        return
    end

    local socialTarget = GetSocialTravelTargets(true)[tostring(wayshrine.zoneId)]
    if not socialTarget then
        return
    end
    if socialTarget.kind == "friend" and JumpToFriend then
        JumpToFriend(socialTarget.name)
    elseif socialTarget.kind == "guild" and JumpToGuildMember then
        JumpToGuildMember(socialTarget.name)
    end
end

local function RequestWayshrineTravel(guildData)
    local wayshrine = guildData and FindTraderWayshrine(guildData.guildTraderText)
    if not wayshrine or not wayshrine.known or not CanTravelNow()
        or not GetCurrencyAmount or not FastTravelToNode
        or not ZO_Dialogs_ShowPlatformDialog then
        return
    end

    local cash = GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER)
    if wayshrine.currency ~= CURT_MONEY or type(cash) ~= "number" or wayshrine.cost > cash then
        return
    end

    -- Let the native ESO dialog show the final charge and require confirmation.
    ZO_Dialogs_ShowPlatformDialog("RECALL_CONFIRM", { nodeIndex = wayshrine.index },
        { mainTextParams = { wayshrine.name } })
end

local function RequestNativeWayshrineTravel(control)
    RequestWayshrineTravel(control.guildData)
end

local function CollectOwnWindowGuilds()
    if GuildCompass.ownGuildsCache then
        return GuildCompass.ownGuildsCache
    end
    local manager = GUILD_BROWSER_MANAGER
    local guilds = {}
    for _, favorite in ipairs(SortedFavorites()) do
        local guildId = tonumber(favorite.guildId)
        if guildId then
            local guildData = manager and manager.GetGuildData and manager:GetGuildData(guildId)
            if guildData then
                guilds[#guilds + 1] = guildData
            else
                if manager and manager.RequestGuildData then
                    manager:RequestGuildData(guildId)
                end
                guilds[#guilds + 1] = {
                    guildId = guildId,
                    guildName = favorite.name,
                    guildTraderText = favorite.traderText or "",
                }
            end
        end
    end

    table.sort(guilds, function(left, right)
        return NormalizeText(left.guildName) < NormalizeText(right.guildName)
    end)
    GuildCompass.ownGuildsCache = guilds
    return guilds
end

local function VisibleOwnWindowRows()
    local list = GuildCompass.ownList
    if not list then
        return OWN_WINDOW_VISIBLE_ROWS
    end
    local contentHeight = list:GetHeight()
    return math.max(1, math.min(OWN_WINDOW_VISIBLE_ROWS,
        math.floor(math.max(0, contentHeight) / OWN_WINDOW_ROW_HEIGHT)))
end

local function HideOwnWindowRows()
    for _, row in ipairs(GuildCompass.ownRows or {}) do
        row:SetHidden(true)
    end
    for _, row in ipairs(GuildCompass.ownHouseRows or {}) do
        row:SetHidden(true)
    end
    if GuildCompass.ownEmptyLabel then
        GuildCompass.ownEmptyLabel:SetHidden(true)
    end
    if GuildCompass.ownHouseEmptyLabel then
        GuildCompass.ownHouseEmptyLabel:SetHidden(true)
    end
end

local function ApplyWindowOpacity(backdrop, alpha)
    alpha = math.max(0, math.min(1, tonumber(alpha) or 0.97))
    backdrop:SetCenterColor(0.015, 0.02, 0.018, alpha)
    backdrop:SetEdgeColor(0.86, 0.86, 0.82, alpha)
    for _, row in ipairs(GuildCompass.ownRows or {}) do
        row:SetCenterColor(0.06, 0.07, 0.06, alpha * 0.8)
        row:SetEdgeColor(0.86, 0.86, 0.82, alpha * 0.85)
    end
    for _, row in ipairs(GuildCompass.ownHouseRows or {}) do
        row:SetCenterColor(0.06, 0.07, 0.06, alpha * 0.8)
        row:SetEdgeColor(0.86, 0.86, 0.82, alpha * 0.85)
    end
    if GuildCompass.saveHouseFrame then
        GuildCompass.saveHouseFrame:SetCenterColor(0.06, 0.07, 0.06, alpha * 0.8)
        GuildCompass.saveHouseFrame:SetEdgeColor(0.86, 0.86, 0.82, alpha)
    end
end

local function SaveWindowPosition(window)
    local left, top = window:GetLeft(), window:GetTop()
    if left and top then
        GuildCompass.savedVariables.favoriteWindowX = left
        GuildCompass.savedVariables.favoriteWindowY = top
    end
end

local function PlaceWindow(window, left, top)
    local screenWidth = GuiRoot:GetWidth() or 1920
    local screenHeight = GuiRoot:GetHeight() or 1080
    left = math.max(0, math.min(tonumber(left) or 0, math.max(0, screenWidth - window:GetWidth())))
    top = math.max(0, math.min(tonumber(top) or 0, math.max(0, screenHeight - window:GetHeight())))
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, top)
    GuildCompass.savedVariables.favoriteWindowX = left
    GuildCompass.savedVariables.favoriteWindowY = top
end

local function UpdateOwnWindowWidthLayout(window, title)
    local width = window:GetWidth()
    if title then
        title:SetWidth(math.max(190, width - 390))
    end
    local textWidth = math.max(200, width - 552)
    for _, row in ipairs(GuildCompass.ownRows or {}) do
        row.nameLabel:SetWidth(textWidth)
        row.traderLabel:SetWidth(textWidth)
    end
    local houseTextWidth = math.max(180, width - 564)
    for _, row in ipairs(GuildCompass.ownHouseRows or {}) do
        row.nameLabel:SetWidth(houseTextWidth)
        row.ownerLabel:SetWidth(houseTextWidth)
        row.editBackdrop:SetWidth(houseTextWidth)
    end
end

local function SetOwnWindowMinimized(minimized)
    local window = GuildCompass.ownWindow
    if not window then
        return
    end
    local saved = GuildCompass.savedVariables
    local wasMinimized = saved.favoriteWindowMinimized == true
    if wasMinimized == minimized then
        return
    end

    local top, left = window:GetTop(), window:GetLeft()
    local currentHeight = window:GetHeight()
    local screenHeight = GuiRoot:GetHeight() or 1080
    left = left or saved.favoriteWindowX or 20
    top = top or saved.favoriteWindowY or 20
    local edge = saved.favoriteWindowFoldEdge

    if minimized then
        saved.favoriteWindowHeight = currentHeight
        edge = (top + currentHeight / 2 >= screenHeight / 2) and "bottom" or "top"
        saved.favoriteWindowFoldEdge = edge
    else
        edge = edge or ((top + currentHeight / 2 >= screenHeight / 2) and "bottom" or "top")
    end

    local edgeY = edge == "bottom" and (top + currentHeight) or top
    local targetHeight = minimized and OWN_WINDOW_MIN_HEIGHT
        or math.max(500, tonumber(saved.favoriteWindowHeight) or 650)
    window:SetDimensionConstraints(OWN_WINDOW_MIN_WIDTH, targetHeight, 1800, targetHeight)
    window:SetHeight(targetHeight)
    PlaceWindow(window, left, edge == "bottom" and edgeY - targetHeight or edgeY)

    saved.favoriteWindowMinimized = minimized
    for _, control in ipairs(GuildCompass.ownBodyControls or {}) do
        control:SetHidden(minimized)
    end
    if minimized then
        HideOwnWindowRows()
    end
    if GuildCompass.minimizeButton then
        GuildCompass.minimizeButton:SetText(minimized and "v" or "^")
    end
    if not minimized then
        window:SetDimensionConstraints(OWN_WINDOW_MIN_WIDTH, 500, 1800, 1200)
        RefreshOwnGuildWindow()
    end
end

local function RestoreGameModeAfterOwnedWindow()
    if not GuildCompass.ownsUIMode then
        return
    end
    GuildCompass.ownsUIMode = false
    if SCENE_MANAGER and SCENE_MANAGER.IsInUIMode and SCENE_MANAGER:IsInUIMode() then
        SCENE_MANAGER:SetInUIMode(false)
    end
end

local function CreateWindowOpacityControl(window, backdrop)
    local group = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "Opacity", window, CT_CONTROL)
    group:SetDimensions(134, 24)

    local track = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "OpacityTrack", group, CT_TEXTURE)
    track:SetAnchor(LEFT, group, LEFT, 25, 0)
    track:SetDimensions(84, 2)
    track:SetColor(0.65, 0.65, 0.6, 0.7)

    local function AddEye(name, texture, point, offset)
        local eye = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. name, group, CT_TEXTURE)
        eye:SetAnchor(point, group, point, offset, 0)
        eye:SetDimensions(20, 20)
        eye:SetTexture(texture)
        eye:SetMouseEnabled(false)
    end
    AddEye("OpacityOff", OPACITY_OFF_ICON, LEFT, 0)
    AddEye("OpacityOn", OPACITY_ON_ICON, RIGHT, 0)

    local slider = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "OpacitySlider", group, CT_SLIDER)
    slider:SetAnchor(LEFT, group, LEFT, 25, 0)
    slider:SetDimensions(84, 24)
    slider:SetOrientation(ORIENTATION_HORIZONTAL)
    slider:SetMouseEnabled(true)
    slider:SetMinMax(0, 100)
    slider:SetValueStep(1)
    slider:SetThumbTexture(
        "EsoUI/Art/Miscellaneous/scrollbox_elevator.dds",
        "EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds",
        "EsoUI/Art/Miscellaneous/scrollbox_elevator.dds", 10, 18, 0, 0, 1, 1)
    slider:SetHandler("OnValueChanged", function(_, value)
        if group.syncing then
            return
        end
        local alpha = math.max(0, math.min(1, (tonumber(value) or 97) / 100))
        GuildCompass.savedVariables.favoriteWindowAlpha = alpha
        ApplyWindowOpacity(backdrop, alpha)
    end)
    slider:SetHandler("OnMouseEnter", function(control)
        group.hovered = true
        InitializeTooltip(InformationTooltip, control, TOP, 0, -4)
        InformationTooltip:AddLine(string.format(
            GetString(SI_ALTHIGUILDHOUSECOMPASS_WINDOW_OPACITY_TOOLTIP),
            math.floor((GuildCompass.savedVariables.favoriteWindowAlpha or 0.97) * 100 + 0.5)),
            "ZoFontGameSmall")
    end)
    slider:SetHandler("OnMouseExit", function()
        group.hovered = nil
        ClearTooltip(InformationTooltip)
    end)

    group.slider = slider
    function group:Sync(alpha)
        self.syncing = true
        self.slider:SetValue(math.max(0, math.min(1, tonumber(alpha) or 0.97)) * 100)
        self.syncing = nil
    end
    group:Sync(GuildCompass.savedVariables.favoriteWindowAlpha)
    return group
end

local function ShowTravelButtonTooltip(button, guildData, isPlayerRoute)
    InitializeTooltip(InformationTooltip, button, TOP, 0, -4)
    local wayshrine = FindTraderWayshrine(guildData and guildData.guildTraderText)
    if isPlayerRoute then
        local target = wayshrine and GetSocialTravelTargets()[tostring(wayshrine.zoneId)]
        if target then
            InformationTooltip:AddLine(string.format(
                GetString(SI_ALTHIGUILDHOUSECOMPASS_TRAVEL_PLAYER_AVAILABLE),
                target.name), "ZoFontWinH4")
        end
    elseif wayshrine then
        InformationTooltip:AddLine(AltiGoldText(CleanLocalizedText(wayshrine.name)), "ZoFontWinH4")
        if wayshrine.known and wayshrine.cost ~= nil then
            InformationTooltip:AddLine(string.format(
                GetString(SI_ALTHIGUILDHOUSECOMPASS_TRAVEL_COST),
                wayshrine.cost, GoldIcon(18)), "ZoFontWinH4")
        end
    end
end

RefreshOwnGuildWindow = function()
    local window = GuildCompass.ownWindow
    if not window or window:IsHidden() then
        return
    end
    if GuildCompass.savedVariables.favoriteWindowMinimized then
        return
    end
    if GuildCompass.ownWindowTab == "houses" then
        RefreshOwnHouseWindow()
        return
    end
    UpdateOwnWindowWidthLayout(window, window.titleLabel)

    local searchText = NormalizeText(GuildCompass.ownSearch and GuildCompass.ownSearch:GetText() or "")
    local guilds = CollectOwnWindowGuilds()
    local visible = {}
    for _, guildData in ipairs(guilds) do
        local nameMatches = LocalGuildNameMatches(guildData, searchText)
        if nameMatches then
            visible[#visible + 1] = guildData
        end
    end

    local visibleRows = VisibleOwnWindowRows()
    GuildCompass.ownWindowVisibleRows = visibleRows
    local maxOffset = math.max(0, #visible - visibleRows)
    GuildCompass.ownWindowOffset = math.max(0, math.min(GuildCompass.ownWindowOffset or 0, maxOffset))
    for rowIndex = 1, OWN_WINDOW_VISIBLE_ROWS do
        local row = GuildCompass.ownRows[rowIndex]
        local guildData = visible[rowIndex + GuildCompass.ownWindowOffset]
        row:SetHidden(rowIndex > visibleRows or guildData == nil)
        if guildData then
            row.guildData = guildData
            row.nameLabel:SetText(guildData.guildName or "")
            local hasTrader = HasGuildTrader(guildData.guildTraderText)
            row.traderLabel:SetText(hasTrader
                and string.format("%s: %s", GetString(SI_ALTHIGUILDHOUSECOMPASS_TRADER_LABEL),
                    guildData.guildTraderText)
                or GetString(SI_ALTHIGUILDHOUSECOMPASS_NO_TRADER))
            row.favoriteButton.guildData = guildData
            row.favoriteButton:SetText("*")
            local heraldry = guildData.heraldry
            if heraldry and heraldry.hasHeraldry then
                row.heraldryBanner:SetTexture(heraldry.bgCategoryIconPath)
                row.heraldryBanner:SetColor(unpack(heraldry.primaryBackgroundColor))
                row.heraldryPattern:SetTexture(heraldry.bgStyleIconPath)
                row.heraldryPattern:SetColor(unpack(heraldry.secondaryBackgroundColor))
                row.heraldryPattern:SetHidden(false)
                row.heraldryCrest:SetTexture(heraldry.crestIconPath)
                row.heraldryCrest:SetColor(unpack(heraldry.crestColor))
                row.heraldryCrest:SetHidden(false)
            else
                row.heraldryBanner:SetTexture("EsoUI/Art/GuildFinder/tabard_no_heraldry.dds")
                row.heraldryBanner:SetColor(1, 1, 1, 1)
                row.heraldryPattern:SetHidden(true)
                row.heraldryCrest:SetHidden(true)
            end

            local wayshrine = hasTrader and FindTraderWayshrine(guildData.guildTraderText) or nil
            local socialTarget = wayshrine and GetSocialTravelTargets()[tostring(wayshrine.zoneId)]
            row.playerButton.guildData = guildData
            row.playerButton:SetHidden(not socialTarget)
            if socialTarget then
                row.playerButton:SetText("|t18:18:" .. WAYSHRINE_ICON .. "|t "
                    .. GetString(SI_ALTHIGUILDHOUSECOMPASS_TRAVEL_PLAYER_OPTION))
                row.playerButton:SetEnabled(CanTravelNow())
            end

            local hasCityRoute = CanOfferWayshrineTravel(wayshrine)
            row.cityButton.guildData = guildData
            row.cityButton:SetHidden(not hasCityRoute)
            if hasCityRoute then
                local icon = TraderCityIcon(guildData.guildTraderText, wayshrine)
                row.cityIcon:SetTexture(icon)
                row.cityIcon:SetColor(0.9, 0.75, 0.3, 1)
                row.cityCostLabel:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_TRAVEL_CITY_OPTION))
                local cash = GetCurrencyAmount and GetCurrencyAmount(CURT_MONEY, CURRENCY_LOCATION_CHARACTER) or 0
                row.cityButton:SetEnabled(CanTravelNow()
                    and wayshrine.cost <= cash)
            end
        end
    end

    GuildCompass.ownResultCount:SetText(string.format(
        GetString(SI_ALTHIGUILDHOUSECOMPASS_OWN_RESULTS), #visible))
    GuildCompass.ownEmptyLabel:SetHidden(#visible > 0)
end

RefreshOwnHouseWindow = function()
    local window = GuildCompass.ownWindow
    if not window or window:IsHidden() or GuildCompass.savedVariables.favoriteWindowMinimized
        or GuildCompass.ownWindowTab ~= "houses" then
        return
    end
    UpdateOwnWindowWidthLayout(window, window.titleLabel)

    local searchText = NormalizeText(GuildCompass.ownSearch and GuildCompass.ownSearch:GetText() or "")
    local visible = {}
    local allFavorites = SortedHouseFavorites()
    for _, favorite in ipairs(allFavorites) do
        local guildName = favorite.guildId and GetGuildName and GetGuildName(favorite.guildId)
            or favorite.guildName or ""
        if searchText == "" or string.find(NormalizeText(favorite.name), searchText, 1, true)
            or string.find(NormalizeText(favorite.owner), searchText, 1, true)
            or (guildName ~= "" and string.find(NormalizeText(guildName), searchText, 1, true)) then
            visible[#visible + 1] = favorite
        end
    end

    local visibleRows = VisibleOwnWindowRows()
    GuildCompass.ownWindowVisibleRows = visibleRows
    local maxOffset = math.max(0, #visible - visibleRows)
    GuildCompass.ownWindowOffset = math.max(0, math.min(GuildCompass.ownWindowOffset or 0, maxOffset))
    for rowIndex = 1, OWN_WINDOW_VISIBLE_ROWS do
        local row = GuildCompass.ownHouseRows[rowIndex]
        local favorite = visible[rowIndex + GuildCompass.ownWindowOffset]
        row:SetHidden(rowIndex > visibleRows or favorite == nil)
        if favorite then
            if row.editing and row.editingKey ~= favorite.key then
                SetHouseRenameMode(row, false)
            end
            row.favorite = favorite
            row.nameLabel:SetText(favorite.name)
            local guildName = favorite.guildId and GetGuildName and GetGuildName(favorite.guildId)
                or favorite.guildName
            local ownerText = string.format("%s: %s", GetString(SI_ALTHIGUILDHOUSECOMPASS_HOUSE_OWNER), favorite.owner)
            if guildName and guildName ~= "" then
                ownerText = ownerText .. "  ·  " .. GetString(SI_ALTHIGUILDHOUSECOMPASS_HOUSE_GUILD) .. ": " .. guildName
            end
            row.ownerLabel:SetText(ownerText)
            -- Let ESO validate house travel when the native action runs. The
            -- shared wayshrine eligibility check can incorrectly disable this
            -- button for locations where the native house flow still works.
            row.travelButton:SetEnabled(true)
            row.travelButton.favorite = favorite
            row.guildButton.favorite = favorite
            row.removeButton.favorite = favorite
            row.renameButton.favorite = favorite
            row.saveNameButton.favorite = favorite
            row.cancelNameButton.favorite = favorite
            row.moveUpButton.favorite = favorite
            row.moveDownButton.favorite = favorite
            row.moveUpButton:SetEnabled(favorite.position > 1)
            row.moveDownButton:SetEnabled(favorite.position < #allFavorites)
            row.moveUpIcon:SetColor(favorite.position > 1 and 0.9 or 0.48,
                favorite.position > 1 and 0.9 or 0.48, favorite.position > 1 and 0.86 or 0.46, 1)
            row.moveDownIcon:SetColor(favorite.position < #allFavorites and 0.9 or 0.48,
                favorite.position < #allFavorites and 0.9 or 0.48,
                favorite.position < #allFavorites and 0.86 or 0.46, 1)
        end
    end
    GuildCompass.ownHouseList:SetHidden(false)
    GuildCompass.ownResultCount:SetText(string.format(
        GetString(SI_ALTHIGUILDHOUSECOMPASS_HOUSE_RESULTS), #visible))
    GuildCompass.ownHouseEmptyLabel:SetHidden(#visible > 0)
    local currentHouseId = GetCurrentZoneHouseId and GetCurrentZoneHouseId()
    local currentHouseOwner = GetCurrentHouseOwner and GetCurrentHouseOwner()
    GuildCompass.saveHouseButton:SetEnabled(type(currentHouseId) == "number" and currentHouseId > 0
        and type(currentHouseOwner) == "string" and currentHouseOwner ~= "")
end

local function SetOwnWindowTab(tab)
    if tab ~= "houses" then
        tab = "guilds"
    end
    GuildCompass.ownWindowTab = tab
    GuildCompass.savedVariables.favoriteWindowTab = tab
    GuildCompass.ownWindowOffset = 0
    GuildCompass.ownSearchLabel:SetText(GetString(tab == "houses"
        and SI_ALTHIGUILDHOUSECOMPASS_HOUSE_SEARCH_LABEL
        or SI_ALTHIGUILDHOUSECOMPASS_NAME_SEARCH_LABEL))
    GuildCompass.ownGuildList:SetHidden(tab ~= "guilds")
    GuildCompass.ownHouseList:SetHidden(tab ~= "houses")
    GuildCompass.saveHouseButton:SetHidden(tab ~= "houses")
    GuildCompass.saveHouseFrame:SetHidden(tab ~= "houses")
    local guildSelected = tab == "guilds"
    local houseSelected = tab == "houses"
    GuildCompass.guildTabButton:SetNormalFontColor(guildSelected and 0.38 or 0.88,
        guildSelected and 1 or 0.81, guildSelected and 0.48 or 0.55, 1)
    GuildCompass.houseTabButton:SetNormalFontColor(houseSelected and 0.38 or 0.88,
        houseSelected and 1 or 0.81, houseSelected and 0.48 or 0.55, 1)
    GuildCompass.guildTabTopLine:SetCenterColor(0.86, 0.86, 0.82, 0.8)
    GuildCompass.guildTabBottomLine:SetCenterColor(0.86, 0.86, 0.82, guildSelected and 1 or 0.65)
    GuildCompass.houseTabTopLine:SetCenterColor(0.86, 0.86, 0.82, 0.8)
    GuildCompass.houseTabBottomLine:SetCenterColor(0.86, 0.86, 0.82, houseSelected and 1 or 0.65)
    RefreshOwnGuildWindow()
end

local function ScrollOwnGuildWindow(_, delta)
    local count = GuildCompass.ownWindowTab == "houses"
        and #SortedHouseFavorites() or #CollectOwnWindowGuilds()
    local maxOffset = math.max(0, count - VisibleOwnWindowRows())
    GuildCompass.ownWindowOffset = math.max(0, math.min(maxOffset,
        (GuildCompass.ownWindowOffset or 0) - delta))
    RefreshOwnGuildWindow()
end

local function CreateOwnGuildWindow(parent)
    local window = WINDOW_MANAGER:CreateTopLevelWindow(OWN_WINDOW_NAME)
    local saved = GuildCompass.savedVariables
    local width = math.max(OWN_WINDOW_MIN_WIDTH, math.min(1800, tonumber(saved.favoriteWindowWidth) or 960))
    local height = math.max(500, math.min(1200, tonumber(saved.favoriteWindowHeight) or 650))
    window:SetDimensions(width, height)
    window:SetDimensionConstraints(OWN_WINDOW_MIN_WIDTH, OWN_WINDOW_MIN_HEIGHT, 1800, 1200)
    window:SetResizeHandleSize(12)
    if saved.favoriteWindowX ~= nil and saved.favoriteWindowY ~= nil then
        window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, saved.favoriteWindowX, saved.favoriteWindowY)
    else
        window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    window:SetMovable(true)
    window:SetMouseEnabled(true)
    window:SetClampedToScreen(true)
    window:SetDrawLayer(DL_OVERLAY)
    window:SetHidden(true)

    local backdrop = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "Backdrop", window, CT_BACKDROP)
    backdrop:SetAnchorFill(window)
    ApplyWindowOpacity(backdrop, saved.favoriteWindowAlpha)
    window.guildBackdrop = backdrop

    local header = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "Header", window, CT_CONTROL)
    header:SetAnchor(TOPLEFT, window, TOPLEFT, 4, 4)
    header:SetAnchor(TOPRIGHT, window, TOPRIGHT, -4, 4)
    header:SetHeight(38)
    header:SetMouseEnabled(true)
    header:SetHandler("OnMouseDown", function(control, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            window:StartMoving()
        end
    end)
    header:SetHandler("OnMouseUp", function()
        window:StopMovingOrResizing()
        SaveWindowPosition(window)
    end)

    local title = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "Title", header, CT_LABEL)
    title:SetAnchor(TOPLEFT, header, TOPLEFT, 12, 4)
    title:SetDimensions(math.max(190, width - 390), 30)
    title:SetFont("ZoFontWinH2")
    title:SetText(AltiGoldText(GetString(SI_ALTHIGUILDHOUSECOMPASS_OWN_TITLE)))
    window.titleLabel = title

    local authorLabel = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "Author", header, CT_LABEL)
    authorLabel:SetAnchor(TOPLEFT, header, TOPLEFT, 14, 28)
    authorLabel:SetDimensions(280, 14)
    authorLabel:SetFont("ZoFontGameSmall")
    authorLabel:SetColor(0.9, 0.9, 0.86, 1)
    authorLabel:SetText("By Althi & @Namorstradam")

    local versionLabel = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "Version", header, CT_LABEL)
    versionLabel:SetAnchor(LEFT, title, RIGHT, 8, 2)
    versionLabel:SetDimensions(58, 20)
    versionLabel:SetFont("ZoFontGameSmall")
    versionLabel:SetColor(0.8, 0.78, 0.67, 1)
    versionLabel:SetText("v" .. ADDON_VERSION)

    local close = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "Close", header, CT_BUTTON)
    close:SetAnchor(TOPRIGHT, header, TOPRIGHT, -4, 1)
    close:SetDimensions(32, 30)
    close:SetFont("ZoFontGameBold")
    close:SetText("x")
    close:SetHandler("OnClicked", function()
        GuildCompass.sceneRestoreWindow = false
        HideOwnWindowRows()
        window:SetHidden(true)
        RestoreGameModeAfterOwnedWindow()
    end)

    local minimizeButton = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "Minimize", header, CT_BUTTON)
    minimizeButton:SetAnchor(TOPRIGHT, window, TOPRIGHT, -188, 5)
    minimizeButton:SetDimensions(30, 30)
    minimizeButton:SetFont("ZoFontWinH3")
    minimizeButton:SetText("^")
    minimizeButton:SetHandler("OnClicked", function()
        SetOwnWindowMinimized(not GuildCompass.savedVariables.favoriteWindowMinimized)
    end)
    GuildCompass.minimizeButton = minimizeButton

    local opacity = CreateWindowOpacityControl(window, backdrop)
    opacity:SetAnchor(TOPRIGHT, window, TOPRIGHT, -46, 8)
    window.opacityControl = opacity

    local guildTabButton = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "GuildTab", window, CT_BUTTON)
    guildTabButton:SetAnchor(TOPLEFT, window, TOPLEFT, 322, 44)
    guildTabButton:SetDimensions(118, 30)
    guildTabButton:SetFont("ZoFontGameBold")
    guildTabButton:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    guildTabButton:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    guildTabButton:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_TAB_GUILDS))
    guildTabButton:SetHandler("OnClicked", function() SetOwnWindowTab("guilds") end)
    GuildCompass.guildTabButton = guildTabButton

    local houseTabButton = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "HouseTab", window, CT_BUTTON)
    houseTabButton:SetAnchor(LEFT, guildTabButton, RIGHT, 8, 0)
    houseTabButton:SetDimensions(118, 30)
    houseTabButton:SetFont("ZoFontGameBold")
    houseTabButton:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    houseTabButton:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    houseTabButton:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_TAB_HOUSES))
    houseTabButton:SetHandler("OnClicked", function() SetOwnWindowTab("houses") end)
    GuildCompass.houseTabButton = houseTabButton

    local function CreateTabLine(name, anchor, relativeTo, relativePoint, x, y, width)
        local line = WINDOW_MANAGER:CreateControl(name, window, CT_BACKDROP)
        line:SetAnchor(anchor, relativeTo, relativePoint, x, y)
        line:SetDimensions(width, 1)
        line:SetCenterColor(0.86, 0.86, 0.82, 0.8)
        line:SetEdgeColor(0.86, 0.86, 0.82, 0)
        line:SetMouseEnabled(false)
        return line
    end

    GuildCompass.guildTabTopLine = CreateTabLine(OWN_WINDOW_NAME .. "GuildTabTopLine",
        TOPLEFT, guildTabButton, TOPLEFT, 0, 0, 118)
    GuildCompass.guildTabBottomLine = CreateTabLine(OWN_WINDOW_NAME .. "GuildTabBottomLine",
        BOTTOMLEFT, guildTabButton, BOTTOMLEFT, 0, 0, 118)
    GuildCompass.houseTabTopLine = CreateTabLine(OWN_WINDOW_NAME .. "HouseTabTopLine",
        TOPLEFT, houseTabButton, TOPLEFT, 0, 0, 118)
    GuildCompass.houseTabBottomLine = CreateTabLine(OWN_WINDOW_NAME .. "HouseTabBottomLine",
        BOTTOMLEFT, houseTabButton, BOTTOMLEFT, 0, 0, 118)

    local saveHouseFrame = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "SaveHouseFrame", window, CT_BACKDROP)
    saveHouseFrame:SetAnchor(TOPLEFT, window, TOPLEFT, 322, 78)
    saveHouseFrame:SetDimensions(250, 32)
    saveHouseFrame:SetCenterColor(0.06, 0.07, 0.06, 0.75)
    saveHouseFrame:SetEdgeColor(0.86, 0.86, 0.82, 0.9)
    saveHouseFrame:SetMouseEnabled(false)
    GuildCompass.saveHouseFrame = saveHouseFrame

    local saveHouseButton = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "SaveHouse", window, CT_BUTTON)
    saveHouseButton:SetAnchorFill(saveHouseFrame)
    saveHouseButton:SetFont("ZoFontGameBold")
    saveHouseButton:SetNormalFontColor(0.95, 0.78, 0.28, 1)
    saveHouseButton:SetMouseOverFontColor(1, 0.91, 0.52, 1)
    saveHouseButton:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    saveHouseButton:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    saveHouseButton:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_HOUSE_SAVE_CURRENT))
    saveHouseButton:SetHandler("OnClicked", AddCurrentHouseFavorite)
    GuildCompass.saveHouseButton = saveHouseButton
    saveHouseButton:SetHidden(true)

    local label = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "SearchLabel", window, CT_LABEL)
    label:SetAnchor(TOPLEFT, window, TOPLEFT, 18, 45)
    label:SetDimensions(270, 22)
    label:SetFont("ZoFontGameBold")
    label:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_NAME_SEARCH_LABEL))

    local backdrop = WINDOW_MANAGER:CreateControlFromVirtual(
        OWN_WINDOW_NAME .. "SearchBackdrop", window, "ZO_SingleLineEditBackdrop_Keyboard")
    backdrop:SetDimensions(280, 34)
    backdrop:SetAnchor(TOPLEFT, label, BOTTOMLEFT, 0, 2)

    local search = WINDOW_MANAGER:CreateControlFromVirtual(
        OWN_WINDOW_NAME .. "SearchEdit", backdrop, "ZO_DefaultEditForBackdrop")
    search:ClearAnchors()
    search:SetAnchor(TOPLEFT, backdrop, TOPLEFT, 10, 0)
    search:SetAnchor(BOTTOMRIGHT, backdrop, BOTTOMRIGHT, -10, 0)
    search:SetHandler("OnTextChanged", function()
        GuildCompass.ownWindowOffset = 0
        RefreshOwnGuildWindow()
    end)

    local resultCount = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "Count", window, CT_LABEL)
    resultCount:SetAnchor(TOPRIGHT, window, TOPRIGHT, -22, 78)
    resultCount:SetDimensions(220, 22)
    resultCount:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    resultCount:SetFont("ZoFontGameSmall")

    local list = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "List", window, CT_CONTROL)
    list:SetAnchor(TOPLEFT, window, TOPLEFT, 16, 112)
    list:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -16, -36)
    list:SetMouseEnabled(true)
    list:SetHandler("OnMouseWheel", ScrollOwnGuildWindow)

    local houseList = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "HouseList", window, CT_CONTROL)
    houseList:SetAnchor(TOPLEFT, window, TOPLEFT, 16, 112)
    houseList:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -16, -36)
    houseList:SetMouseEnabled(true)
    houseList:SetHandler("OnMouseWheel", ScrollOwnGuildWindow)
    houseList:SetHidden(true)

    local footerCredit = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "FooterCredit", window, CT_LABEL)
    footerCredit:SetAnchor(BOTTOMLEFT, window, BOTTOMLEFT, 18, -8)
    footerCredit:SetDimensions(440, 18)
    footerCredit:SetFont("ZoFontGameSmall")
    footerCredit:SetColor(1, 1, 1, 0.92)
    footerCredit:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    footerCredit:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_FOOTER_CREDIT))

    local supportButton = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "Support", window, CT_BUTTON)
    supportButton:SetAnchor(LEFT, footerCredit, RIGHT, 8, 0)
    supportButton:SetDimensions(180, 18)
    supportButton:SetFont("ZoFontGameSmall")
    supportButton:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    supportButton:SetNormalFontColor(0.9, 0.78, 0.34, 1)
    supportButton:SetMouseOverFontColor(1, 0.91, 0.55, 1)
    supportButton:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_SUPPORT_COFFEE))
    supportButton:SetHandler("OnClicked", function()
        if RequestOpenUnsafeURL then
            RequestOpenUnsafeURL(KOFI_DONATION_URL)
        end
    end)
    supportButton:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control, TOP, 0, -4)
        InformationTooltip:AddLine(
            GetString(SI_ALTHIGUILDHOUSECOMPASS_SUPPORT_COFFEE_TOOLTIP), "ZoFontGameSmall")
    end)
    supportButton:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)

    local emptyLabel = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "Empty", list, CT_LABEL)
    emptyLabel:SetAnchor(TOPLEFT, list, TOPLEFT, 12, 12)
    emptyLabel:SetDimensions(420, 26)
    emptyLabel:SetFont("ZoFontGame")
    emptyLabel:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_FAVORITES_EMPTY))
    emptyLabel:SetHidden(true)

    local houseEmptyLabel = WINDOW_MANAGER:CreateControl(OWN_WINDOW_NAME .. "HouseEmpty", houseList, CT_LABEL)
    houseEmptyLabel:SetAnchor(TOPLEFT, houseList, TOPLEFT, 12, 12)
    houseEmptyLabel:SetDimensions(620, 26)
    houseEmptyLabel:SetFont("ZoFontGame")
    houseEmptyLabel:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_HOUSES_EMPTY))
    houseEmptyLabel:SetHidden(true)

    GuildCompass.ownRows = {}
    for index = 1, OWN_WINDOW_VISIBLE_ROWS do
        local row = WINDOW_MANAGER:CreateControl(OWN_WINDOW_ROWS_NAME .. index, list, CT_BACKDROP)
        row:SetAnchor(TOPLEFT, list, TOPLEFT, 0, (index - 1) * OWN_WINDOW_ROW_HEIGHT)
        row:SetAnchor(TOPRIGHT, list, TOPRIGHT, 0, (index - 1) * OWN_WINDOW_ROW_HEIGHT)
        row:SetHeight(OWN_WINDOW_ROW_HEIGHT - 4)
        local alpha = tonumber(saved.favoriteWindowAlpha) or 0.97
        row:SetCenterColor(0.06, 0.07, 0.06, alpha * 0.8)
        row:SetEdgeColor(0.86, 0.86, 0.82, alpha * 0.85)
        row:SetMouseEnabled(true)
        row:SetHandler("OnMouseWheel", ScrollOwnGuildWindow)

        local heraldryBanner = WINDOW_MANAGER:CreateControl(OWN_WINDOW_ROWS_NAME .. index .. "Banner", row, CT_TEXTURE)
        heraldryBanner:SetAnchor(TOPLEFT, row, TOPLEFT, 8, 6)
        heraldryBanner:SetDimensions(36, 50)

        local heraldryPattern = WINDOW_MANAGER:CreateControl(OWN_WINDOW_ROWS_NAME .. index .. "Pattern", row, CT_TEXTURE)
        heraldryPattern:SetAnchorFill(heraldryBanner)
        heraldryPattern:SetHidden(true)

        local heraldryCrest = WINDOW_MANAGER:CreateControl(OWN_WINDOW_ROWS_NAME .. index .. "Crest", row, CT_TEXTURE)
        heraldryCrest:SetAnchorFill(heraldryBanner)
        heraldryCrest:SetHidden(true)

        local nameLabel = WINDOW_MANAGER:CreateControl(OWN_WINDOW_ROWS_NAME .. index .. "Name", row, CT_LABEL)
        nameLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 60, 8)
        nameLabel:SetDimensions(390, 22)
        nameLabel:SetFont("ZoFontGame")

        local traderLabel = WINDOW_MANAGER:CreateControl(OWN_WINDOW_ROWS_NAME .. index .. "Trader", row, CT_LABEL)
        traderLabel:SetAnchor(TOPLEFT, nameLabel, BOTTOMLEFT, 0, 1)
        traderLabel:SetDimensions(390, 22)
        traderLabel:SetFont("ZoFontGameSmall")

        local favoriteButton = WINDOW_MANAGER:CreateControl(OWN_WINDOW_ROWS_NAME .. index .. "Favorite", row, CT_BUTTON)
        favoriteButton:SetAnchor(TOPRIGHT, row, TOPRIGHT, -390, 23)
        favoriteButton:SetDimensions(34, 30)
        favoriteButton:SetFont("ZoFontWinH3")
        favoriteButton:SetNormalFontColor(0.85, 0.73, 0.36, 1)
        favoriteButton:SetHandler("OnClicked", function(button)
            SetFavorite(button.guildData, false)
        end)
        favoriteButton:SetHandler("OnMouseEnter", function(button)
            InitializeTooltip(InformationTooltip, button, TOP, 0, -4)
            InformationTooltip:AddLine(GetString(SI_ALTHIGUILDHOUSECOMPASS_FAVORITE_REMOVE),
                "ZoFontGameSmall")
        end)
        favoriteButton:SetHandler("OnMouseExit", function()
            ClearTooltip(InformationTooltip)
        end)
        favoriteButton:SetHandler("OnMouseWheel", ScrollOwnGuildWindow)

        local playerButton = WINDOW_MANAGER:CreateControl(OWN_WINDOW_ROWS_NAME .. index .. "Player", row, CT_BUTTON)
        playerButton:SetAnchor(TOPRIGHT, row, TOPRIGHT, -190, 23)
        playerButton:SetDimensions(180, 32)
        playerButton:SetFont("ZoFontGameSmall")
        playerButton:SetNormalFontColor(0.35, 1, 0.35, 1)
        playerButton:SetMouseOverFontColor(0.7, 1, 0.65, 1)
        playerButton:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        playerButton:SetHandler("OnClicked", function(button) RequestPlayerTravel(button.guildData) end)
        playerButton:SetHandler("OnMouseWheel", ScrollOwnGuildWindow)
        playerButton:SetHandler("OnMouseEnter", function(button)
            ShowTravelButtonTooltip(button, button.guildData, true)
        end)
        playerButton:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)

        local cityButton = WINDOW_MANAGER:CreateControl(OWN_WINDOW_ROWS_NAME .. index .. "City", row, CT_BUTTON)
        cityButton:SetAnchor(TOPRIGHT, row, TOPRIGHT, -8, 23)
        cityButton:SetDimensions(174, 32)
        cityButton:SetFont("ZoFontGameSmall")
        cityButton:SetNormalFontColor(0.9, 0.75, 0.3, 1)
        cityButton:SetMouseOverFontColor(1, 0.9, 0.55, 1)
        cityButton:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        cityButton:SetHandler("OnClicked", function(button) RequestWayshrineTravel(button.guildData) end)
        cityButton:SetHandler("OnMouseWheel", ScrollOwnGuildWindow)
        cityButton:SetHandler("OnMouseEnter", function(button)
            ShowTravelButtonTooltip(button, button.guildData, false)
        end)
        cityButton:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)

        local cityIcon = WINDOW_MANAGER:CreateControl(OWN_WINDOW_ROWS_NAME .. index .. "CityIcon", cityButton, CT_TEXTURE)
        cityIcon:SetAnchor(TOPLEFT, cityButton, TOPLEFT, 3, -1)
        cityIcon:SetDimensions(22, 22)
        local cityCostLabel = WINDOW_MANAGER:CreateControl(
            OWN_WINDOW_ROWS_NAME .. index .. "CityCost", cityButton, CT_LABEL)
        cityCostLabel:SetAnchor(LEFT, cityButton, LEFT, 29, -6)
        cityCostLabel:SetDimensions(138, 26)
        cityCostLabel:SetFont("ZoFontGameSmall")
        cityCostLabel:SetColor(0.95, 0.82, 0.48, 1)
        cityCostLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        cityButton.cityIcon = cityIcon
        cityButton.cityCostLabel = cityCostLabel

        row.nameLabel = nameLabel
        row.traderLabel = traderLabel
        row.heraldryBanner = heraldryBanner
        row.heraldryPattern = heraldryPattern
        row.heraldryCrest = heraldryCrest
        row.favoriteButton = favoriteButton
        row.playerButton = playerButton
        row.cityButton = cityButton
        row.cityIcon = cityIcon
        row.cityCostLabel = cityCostLabel
        row:SetHidden(true)
        GuildCompass.ownRows[index] = row
    end

    GuildCompass.ownHouseRows = {}
    for index = 1, OWN_WINDOW_VISIBLE_ROWS do
        local row = WINDOW_MANAGER:CreateControl(OWN_HOUSE_ROWS_NAME .. index, houseList, CT_BACKDROP)
        row:SetAnchor(TOPLEFT, houseList, TOPLEFT, 0, (index - 1) * OWN_WINDOW_ROW_HEIGHT)
        row:SetAnchor(TOPRIGHT, houseList, TOPRIGHT, 0, (index - 1) * OWN_WINDOW_ROW_HEIGHT)
        row:SetHeight(OWN_WINDOW_ROW_HEIGHT - 4)
        local alpha = tonumber(saved.favoriteWindowAlpha) or 0.97
        row:SetCenterColor(0.06, 0.07, 0.06, alpha * 0.8)
        row:SetEdgeColor(0.86, 0.86, 0.82, alpha * 0.85)

        local nameLabel = WINDOW_MANAGER:CreateControl(OWN_HOUSE_ROWS_NAME .. index .. "Name", row, CT_LABEL)
        nameLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 38, 6)
        nameLabel:SetDimensions(300, 22)
        nameLabel:SetFont("ZoFontGame")

        local editBackdrop = WINDOW_MANAGER:CreateControlFromVirtual(
            OWN_HOUSE_ROWS_NAME .. index .. "EditBackdrop", row, "ZO_SingleLineEditBackdrop_Keyboard")
        editBackdrop:SetAnchor(TOPLEFT, row, TOPLEFT, 34, 3)
        editBackdrop:SetDimensions(300, 32)
        editBackdrop:SetHidden(true)

        local editBox = WINDOW_MANAGER:CreateControlFromVirtual(
            OWN_HOUSE_ROWS_NAME .. index .. "Edit", editBackdrop, "ZO_DefaultEditForBackdrop")
        editBox:ClearAnchors()
        editBox:SetAnchor(TOPLEFT, editBackdrop, TOPLEFT, 10, 0)
        editBox:SetAnchor(BOTTOMRIGHT, editBackdrop, BOTTOMRIGHT, -10, 0)
        editBox:SetHidden(true)
        editBox:SetHandler("OnEnter", SaveHouseRenameFromEditBox)
        editBox:SetHandler("OnEscape", CancelHouseRenameFromEditBox)

        local renameButton = WINDOW_MANAGER:CreateControl(OWN_HOUSE_ROWS_NAME .. index .. "Rename", row, CT_BUTTON)
        renameButton:SetAnchor(RIGHT, row, RIGHT, -370, 0)
        renameButton:SetDimensions(120, 32)
        renameButton:SetFont("ZoFontGameSmall")
        renameButton:SetNormalFontColor(0.9, 0.75, 0.3, 1)
        renameButton:SetMouseOverFontColor(1, 0.9, 0.55, 1)
        renameButton:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_HOUSE_RENAME))
        renameButton:SetHandler("OnClicked", BeginHouseRename)

        local saveNameButton = WINDOW_MANAGER:CreateControl(OWN_HOUSE_ROWS_NAME .. index .. "SaveName", row, CT_BUTTON)
        saveNameButton:SetAnchor(RIGHT, renameButton, RIGHT, 0, 0)
        saveNameButton:SetDimensions(60, 30)
        saveNameButton:SetFont("ZoFontGameSmall")
        saveNameButton:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_HOUSE_RENAME_SAVE))
        saveNameButton:SetHandler("OnClicked", SaveHouseRename)
        saveNameButton:SetHidden(true)

        local cancelNameButton = WINDOW_MANAGER:CreateControl(OWN_HOUSE_ROWS_NAME .. index .. "CancelName", row, CT_BUTTON)
        cancelNameButton:SetAnchor(RIGHT, saveNameButton, LEFT, -2, 0)
        cancelNameButton:SetDimensions(58, 30)
        cancelNameButton:SetFont("ZoFontGameSmall")
        cancelNameButton:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_HOUSE_RENAME_CANCEL))
        cancelNameButton:SetHandler("OnClicked", CancelHouseRename)
        cancelNameButton:SetHidden(true)

        local moveUpButton = WINDOW_MANAGER:CreateControl(OWN_HOUSE_ROWS_NAME .. index .. "MoveUp", row, CT_BUTTON)
        moveUpButton:SetAnchor(TOPLEFT, row, TOPLEFT, 4, 4)
        moveUpButton:SetDimensions(24, 23)
        moveUpButton:SetText("")
        local moveUpIcon = WINDOW_MANAGER:CreateControl(
            OWN_HOUSE_ROWS_NAME .. index .. "MoveUpIcon", moveUpButton, CT_TEXTURE)
        moveUpIcon:SetAnchor(CENTER, moveUpButton, CENTER, 0, 0)
        moveUpIcon:SetDimensions(16, 16)
        moveUpIcon:SetTexture(ZO_ICON_SORT_ARROW_UP)
        moveUpIcon:SetColor(0.9, 0.9, 0.86, 1)
        moveUpIcon:SetMouseEnabled(false)
        moveUpButton:SetHandler("OnClicked", function(button) MoveHouseFavorite(button, -1) end)

        local moveDownButton = WINDOW_MANAGER:CreateControl(OWN_HOUSE_ROWS_NAME .. index .. "MoveDown", row, CT_BUTTON)
        moveDownButton:SetAnchor(TOPLEFT, row, TOPLEFT, 4, 34)
        moveDownButton:SetDimensions(24, 23)
        moveDownButton:SetText("")
        local moveDownIcon = WINDOW_MANAGER:CreateControl(
            OWN_HOUSE_ROWS_NAME .. index .. "MoveDownIcon", moveDownButton, CT_TEXTURE)
        moveDownIcon:SetAnchor(CENTER, moveDownButton, CENTER, 0, 0)
        moveDownIcon:SetDimensions(16, 16)
        moveDownIcon:SetTexture(ZO_ICON_SORT_ARROW_DOWN)
        moveDownIcon:SetColor(0.9, 0.9, 0.86, 1)
        moveDownIcon:SetMouseEnabled(false)
        moveDownButton:SetHandler("OnClicked", function(button) MoveHouseFavorite(button, 1) end)

        local ownerLabel = WINDOW_MANAGER:CreateControl(OWN_HOUSE_ROWS_NAME .. index .. "Owner", row, CT_LABEL)
        ownerLabel:SetAnchor(TOPLEFT, nameLabel, BOTTOMLEFT, 0, 1)
        ownerLabel:SetDimensions(400, 26)
        ownerLabel:SetFont("ZoFontGameSmall")

        local guildButton = WINDOW_MANAGER:CreateControl(OWN_HOUSE_ROWS_NAME .. index .. "Guild", row, CT_BUTTON)
        guildButton:SetAnchor(RIGHT, row, RIGHT, -220, 0)
        guildButton:SetDimensions(150, 34)
        guildButton:SetFont("ZoFontGameSmall")
        guildButton:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_HOUSE_ASSIGN_GUILD))
        guildButton:SetHandler("OnClicked", ShowHouseGuildMenu)

        local travelButton = WINDOW_MANAGER:CreateControl(OWN_HOUSE_ROWS_NAME .. index .. "Travel", row, CT_BUTTON)
        travelButton:SetAnchor(RIGHT, row, RIGHT, -58, 0)
        travelButton:SetDimensions(150, 34)
        travelButton:SetFont("ZoFontGameSmall")
        travelButton:SetNormalFontColor(0.9, 0.75, 0.3, 1)
        travelButton:SetMouseOverFontColor(1, 0.9, 0.55, 1)
        travelButton:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_HOUSE_TRAVEL))
        travelButton:SetHandler("OnClicked", function(button) RequestHouseTravel(button.favorite, button) end)

        local removeButton = WINDOW_MANAGER:CreateControl(OWN_HOUSE_ROWS_NAME .. index .. "Remove", row, CT_BUTTON)
        removeButton:SetAnchor(RIGHT, row, RIGHT, -8, 0)
        removeButton:SetDimensions(38, 34)
        removeButton:SetFont("ZoFontWinH3")
        removeButton:SetText("x")
        removeButton:SetHandler("OnClicked", function(button)
            GetHouseFavorites()[button.favorite.key] = nil
            RefreshOwnHouseWindow()
        end)

        row.nameLabel = nameLabel
        row.ownerLabel = ownerLabel
        row.moveUpIcon = moveUpIcon
        row.moveDownIcon = moveDownIcon
        row.moveUpButton = moveUpButton
        row.moveDownButton = moveDownButton
        row.editBackdrop = editBackdrop
        row.editBox = editBox
        row.renameButton = renameButton
        row.saveNameButton = saveNameButton
        row.cancelNameButton = cancelNameButton
        row.guildButton = guildButton
        row.travelButton = travelButton
        row.removeButton = removeButton
        row:SetHidden(true)
        GuildCompass.ownHouseRows[index] = row
    end

    GuildCompass.ownWindow = window
    GuildCompass.ownSearch = search
    GuildCompass.ownList = list
    GuildCompass.ownResultCount = resultCount
    GuildCompass.ownEmptyLabel = emptyLabel
    GuildCompass.ownSearchLabel = label
    GuildCompass.ownGuildList = list
    GuildCompass.ownHouseList = houseList
    GuildCompass.ownHouseEmptyLabel = houseEmptyLabel
    GuildCompass.ownBodyControls = {
        label, backdrop, search, resultCount, guildTabButton, houseTabButton,
        GuildCompass.guildTabTopLine, GuildCompass.guildTabBottomLine,
        GuildCompass.houseTabTopLine, GuildCompass.houseTabBottomLine,
        saveHouseButton, saveHouseFrame, list, houseList, footerCredit, supportButton,
    }
    ApplyWindowOpacity(window.guildBackdrop, saved.favoriteWindowAlpha)

    local startMinimized = saved.favoriteWindowMinimized == true
    saved.favoriteWindowMinimized = false
    SetOwnWindowMinimized(startMinimized)
    SetOwnWindowTab(saved.favoriteWindowTab or "guilds")

    window:SetHandler("OnRectWidthChanged", function(control)
        UpdateOwnWindowWidthLayout(control, title)
    end)
    window:SetHandler("OnRectHeightChanged", function()
        if not window:IsHidden() and not GuildCompass.savedVariables.favoriteWindowMinimized
            and VisibleOwnWindowRows() ~= GuildCompass.ownWindowVisibleRows then
            RefreshOwnGuildWindow()
        end
    end)
    window:SetHandler("OnResizeStart", function(control)
        control:SetHandler("OnUpdate", function()
            if not control:IsHidden() and not GuildCompass.savedVariables.favoriteWindowMinimized
                and VisibleOwnWindowRows() ~= GuildCompass.ownWindowVisibleRows then
                RefreshOwnGuildWindow()
            end
        end)
    end)
    window:SetHandler("OnResizeStop", function(control)
        control:SetHandler("OnUpdate", nil)
        GuildCompass.savedVariables.favoriteWindowWidth = control:GetWidth()
        if not GuildCompass.savedVariables.favoriteWindowMinimized then
            GuildCompass.savedVariables.favoriteWindowHeight = control:GetHeight()
            UpdateOwnWindowWidthLayout(control, title)
            RefreshOwnGuildWindow()
        end
        SaveWindowPosition(control)
    end)
end

OpenOwnGuildWindow = function()
    local window = GuildCompass.ownWindow
    if not window then
        return
    end
    if not window:IsHidden() then
        GuildCompass.sceneRestoreWindow = false
        HideOwnWindowRows()
        window:SetHidden(true)
        RestoreGameModeAfterOwnedWindow()
        return
    end
    GuildCompass.windowContextScene = SCENE_MANAGER and SCENE_MANAGER.GetCurrentSceneName
        and SCENE_MANAGER:GetCurrentSceneName() or "hud"
    GuildCompass.sceneRestoreWindow = false
    window:SetHidden(false)
    GuildCompass.ownWindowOffset = 0
    GuildCompass.ownGuildsCache = nil
    RefreshOwnGuildWindow()
end

local function OnSceneStateChanged(scene, _, newState)
    local window = GuildCompass.ownWindow
    if not window or not scene or not scene.GetName or newState ~= SCENE_SHOWING then
        return
    end
    local sceneName = scene:GetName()
    local contextScene = GuildCompass.windowContextScene
    local sameHudContext = (contextScene == "hud" or contextScene == "hudui")
        and (sceneName == "hud" or sceneName == "hudui")
    if sceneName == contextScene or sameHudContext then
        if GuildCompass.sceneRestoreWindow then
            GuildCompass.sceneRestoreWindow = false
            window:SetHidden(false)
            RefreshOwnGuildWindow()
        end
    elseif not window:IsHidden() then
        GuildCompass.sceneRestoreWindow = true
        HideOwnWindowRows()
        window:SetHidden(true)
    end
end

function GuildCompass:ToggleFavoriteWindow()
    local willOpen = self.ownWindow and self.ownWindow:IsHidden()
    OpenOwnGuildWindow()
    if willOpen and SCENE_MANAGER and SCENE_MANAGER.IsInUIMode
        and SCENE_MANAGER.SetInUIMode and not SCENE_MANAGER:IsInUIMode() then
        self.ownsUIMode = SCENE_MANAGER:SetInUIMode(true) == true
    end
end

function GuildCompass:ToggleFavoriteWindowMinimized()
    if not self.ownWindow or self.ownWindow:IsHidden() then
        return
    end
    SetOwnWindowMinimized(not self.savedVariables.favoriteWindowMinimized)
end

local function SetupGuildRow(listObject, control, entryData)
    -- Scroll-list setup callbacks receive the row data itself; PopulateList's
    -- backing array uses the wrapper shape { type = ..., data = ... }.
    local guildData = entryData and (entryData.guildId and entryData or entryData.data)
    if not control or not guildData or not guildData.guildId then
        return
    end

    if not control.guildHelperFavoriteButton then
        GuildCompass.rowControlCounter = (GuildCompass.rowControlCounter or 0) + 1
        local favoriteButton = WINDOW_MANAGER:CreateControl(ROW_FAVORITE_NAME .. GuildCompass.rowControlCounter, control, CT_BUTTON)
        favoriteButton:SetDimensions(34, 28)
        favoriteButton:SetAnchor(TOPRIGHT, control, TOPRIGHT, -12, 42)
        favoriteButton:SetFont("ZoFontGame")
        favoriteButton:SetHandler("OnClicked", function(button)
            local data = button.guildData
            SetFavorite(data, not IsFavorite(data and data.guildId))
            button:SetText(IsFavorite(data.guildId) and "*" or "+")
        end)
        favoriteButton:SetHandler("OnMouseEnter", function(button)
            InitializeTooltip(InformationTooltip, button, TOP, 0, -4)
            local stringId = IsFavorite(button.guildData.guildId)
                and SI_ALTHIGUILDHOUSECOMPASS_FAVORITE_REMOVE
                or SI_ALTHIGUILDHOUSECOMPASS_FAVORITE_ADD
            InformationTooltip:AddLine(GetString(stringId), "ZoFontGameSmall")
        end)
        favoriteButton:SetHandler("OnMouseExit", function()
            ClearTooltip(InformationTooltip)
        end)
        favoriteButton.guildHelperControl = true
        control.guildHelperFavoriteButton = favoriteButton
    end
    control.guildHelperFavoriteButton.guildData = guildData
    control.guildHelperFavoriteButton:SetText(IsFavorite(guildData.guildId) and "*" or "+")

    if not control.guildHelperTravelButton then
        GuildCompass.rowControlCounter = (GuildCompass.rowControlCounter or 0) + 1
        local travelButton = WINDOW_MANAGER:CreateControl(ROW_TRAVEL_NAME .. GuildCompass.rowControlCounter, control, CT_BUTTON)
        travelButton:SetDimensions(34, 28)
        travelButton:SetAnchor(TOPRIGHT, control.guildHelperFavoriteButton, TOPLEFT, -4, 0)
        travelButton:SetNormalFontColor(0.9, 0.75, 0.3, 1)
        travelButton:SetHandler("OnClicked", RequestNativeWayshrineTravel)
        travelButton:SetHandler("OnMouseEnter", function(button)
            InitializeTooltip(InformationTooltip, button, TOP, 0, -4)
            AddTravelTooltip(button)
        end)
        travelButton:SetHandler("OnMouseExit", function()
            ClearTooltip(InformationTooltip)
        end)
        local cityIcon = WINDOW_MANAGER:CreateControl(
            ROW_TRAVEL_NAME .. GuildCompass.rowControlCounter .. "CityIcon", travelButton, CT_TEXTURE)
        cityIcon:SetAnchor(CENTER, travelButton, CENTER, 0, 0)
        cityIcon:SetDimensions(24, 24)
        cityIcon:SetColor(0.9, 0.75, 0.3, 1)
        travelButton.cityIcon = cityIcon
        control.guildHelperTravelButton = travelButton
    end
    control.guildHelperTravelButton.guildData = guildData
    local destination = HasGuildTrader(guildData.guildTraderText)
        and FindTraderWayshrine(guildData.guildTraderText) or nil
    control.guildHelperTravelButton:SetHidden(not CanOfferWayshrineTravel(destination))
    if CanOfferWayshrineTravel(destination) then
        control.guildHelperTravelButton.cityIcon:SetTexture(
            TraderCityIcon(guildData.guildTraderText, destination))
    end
end

local function CreateNameSearchControls(listObject)
    local parent = listObject.list:GetParent()
    local sidebar = ZO_GuildBrowser_Keyboard_TopLevelList
    if not parent or not sidebar or not listObject.list then
        return false
    end

    listObject.list:ClearAnchors()
    listObject.list:SetAnchor(TOPLEFT, sidebar, TOPRIGHT, 40, SEARCH_AREA_HEIGHT)
    listObject.list:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -10, -10)

    local label = WINDOW_MANAGER:CreateControl(SEARCH_LABEL_NAME, parent, CT_LABEL)
    label:SetFont("ZoFontGameBold")
    label:SetColor(1, 1, 1, 1)
    label:SetText(GetString(SI_ALTHIGUILDHOUSECOMPASS_NAME_SEARCH_LABEL))
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetDimensions(NATIVE_SEARCH_WIDTH, 22)

    local backdrop = WINDOW_MANAGER:CreateControlFromVirtual(SEARCH_BACKDROP_NAME, parent, "ZO_SingleLineEditBackdrop_Keyboard")
    local paneWidth = listObject.list:GetWidth()
    local fixedWidth = 188 + 24
    local searchWidth = math.max(190, math.min(NATIVE_SEARCH_WIDTH, paneWidth - fixedWidth))
    backdrop:SetDimensions(searchWidth, 36)
    backdrop:SetAnchor(TOPLEFT, listObject.list, TOPLEFT, 0, -48)
    label:SetAnchor(TOPLEFT, backdrop, TOPLEFT, 0, -23)

    local edit = WINDOW_MANAGER:CreateControlFromVirtual(SEARCH_EDIT_NAME, backdrop, "ZO_DefaultEditForBackdrop")
    edit:ClearAnchors()
    edit:SetAnchor(TOPLEFT, backdrop, TOPLEFT, 10, 0)
    edit:SetAnchor(BOTTOMRIGHT, backdrop, BOTTOMRIGHT, -10, 0)
    edit:SetHandler("OnTextChanged", RefreshNameFilter)

    local favoritesButton = WINDOW_MANAGER:CreateControl(FAVORITES_BUTTON_NAME, parent, CT_BUTTON)
    favoritesButton:SetDimensions(188, 36)
    favoritesButton:SetAnchor(LEFT, backdrop, RIGHT, 12, 0)
    favoritesButton:SetFont("ZoFontGameBold")
    favoritesButton:SetHandler("OnClicked", OpenOwnGuildWindow)

    GuildCompass.searchLabel = label
    GuildCompass.searchBackdrop = backdrop
    GuildCompass.searchEdit = edit
    GuildCompass.favoritesButton = favoritesButton
    CreateOwnGuildWindow(parent)
    UpdateFavoritesButton()
    return true
end

local function OnAddonLoaded(_, addonName)
    if addonName ~= ADDON_FOLDER_NAME then
        return
    end
    GuildCompass.savedVariables = ZO_SavedVars:NewAccountWide(
        SAVED_VARIABLES_NAME, 1, nil, {
            favorites = {},
            favoriteWindowWidth = 960,
            favoriteWindowHeight = 650,
            favoriteWindowAlpha = 0.97,
            favoriteWindowMinimized = false,
            favoriteWindowFoldEdge = nil,
            favoriteWindowX = nil,
            favoriteWindowY = nil,
            favoriteWindowTab = "guilds",
            houseFavorites = {},
        })
    if type(GuildCompass.savedVariables.favorites) ~= "table" then
        GuildCompass.savedVariables.favorites = {}
    end
    if type(GuildCompass.savedVariables.houseFavorites) ~= "table" then
        GuildCompass.savedVariables.houseFavorites = {}
    end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
end

local function OnPlayerActivated()
    if GuildCompass.initialized or not GUILD_BROWSER_GUILD_LIST_KEYBOARD then
        return
    end

    local listObject = GUILD_BROWSER_GUILD_LIST_KEYBOARD
    if not CreateNameSearchControls(listObject) then
        return
    end
    if SCENE_MANAGER and SCENE_MANAGER.RegisterCallback then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", OnSceneStateChanged)
    end

    SecurePostHook(listObject, "PopulateList", CaptureAndApplyNameFilter)
    SecurePostHook(listObject, "SetupRow", SetupGuildRow)
    if GUILD_BROWSER_MANAGER and GUILD_BROWSER_MANAGER.RegisterCallback then
        GUILD_BROWSER_MANAGER:RegisterCallback("OnGuildFinderSearchResultsReady", function()
            GuildCompass.ownGuildsCache = nil
            RefreshOwnGuildWindow()
        end)
        GUILD_BROWSER_MANAGER:RegisterCallback("OnGuildDataReady", function()
            GuildCompass.ownGuildsCache = nil
            RefreshOwnGuildWindow()
        end)
    end
    GuildCompass.initialized = true
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
