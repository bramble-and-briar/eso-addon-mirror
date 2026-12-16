ZoneSets = ZoneSets or {}
local ZS = ZoneSets

ZS.name = "ZoneSets"
ZS.DEFAULT_WIDTH = 540
ZS.DEFAULT_HEIGHT = 560

ZS.CurrentTab = "zone"
ZS.ChatQueue = nil
ZS.PlayerRequests = {}

local EM = EVENT_MANAGER
local zo_strformat = zo_strformat
local string_lower = string.lower
local string_find = string.find
local string_gsub = string.gsub
local string_match = string.match
local string_format = string.format
local string_len = string.len
local string_gmatch = string.gmatch
local table_insert = table.insert
local table_concat = table.concat
local table_sort = table.sort
local table_remove = table.remove
local math_floor = math.floor

-- ================= СПИСОК СОЛО-ПОДЗЕМЕЛИЙ (НАСТРОЙКИ) =================
local SOLO_DUNGEONS = {
    [1592] = { extraSets = { "тарсир", "tarcyr" } },     -- Путь Жертвоприношений
    [1593] = { extraSets = { "миленн", "mylenne" } },    -- Крепость Лунного Охотника
}

-- Алиасы зон: перенаправление зон без собственного раздела стикербука в родительский регион
ZS.ZoneAliases = {
    [36] = 181, -- Джерольский перевал (36) -> Сиродил (181)
}

function ZS.IsSoloDungeon(zoneId)
    return SOLO_DUNGEONS[zoneId] ~= nil
end

-- Определение текущей локации
function ZS:GetCurrentZoneInfo()
    local zoneId = GetUnitWorldPosition("player") or 0
    local rawZoneName = (zoneId > 0 and GetZoneNameById(zoneId)) or GetUnitZone("player") or GetString(ZONESETS_UNKNOWN_ZONE)
    local cleanZoneName = zo_strformat("<<1>>", rawZoneName)
    return zoneId, cleanZoneName
end

-- Очистка названий от римских цифр (I, II)
local function CleanZoneString(str)
    if not str then return "" end
    local clean = zo_strformat("<<1>>", str)
    clean = string_lower(clean)
    clean = string_gsub(clean, "%s+[ivx]+$", "")
    clean = string_gsub(clean, "%s+%d+$", "")
    clean = string_match(clean, "^%s*(.-)%s*$") or clean
    return clean
end

-- Очистка названия для строки поиска стикербука (убираем цвета, [Класс] и (Второй язык RuESO))
local function CleanSetNameForSearch(str)
    if not str then return "" end
    local clean = zo_strformat("<<1>>", str)
    clean = string_gsub(clean, "|c%x%x%x%x%x%x", "")
    clean = string_gsub(clean, "|r", "")
    clean = string_gsub(clean, "%s*%b[]", "")
    clean = string_gsub(clean, "%s*%b()", "")
    clean = string_match(clean, "^%s*(.-)%s*$") or clean
    return clean
end

-- Переход в стикербук через авто-поиск по названию
function ZS:ShowItemSetInJournal(itemSetDataOrName)
    if not itemSetDataOrName then return end

    local rawName = ""
    if type(itemSetDataOrName) == "string" then
        rawName = itemSetDataOrName
    elseif type(itemSetDataOrName) == "table" and itemSetDataOrName.GetFormattedName then
        rawName = itemSetDataOrName:GetFormattedName()
    end

    local setName = CleanSetNameForSearch(rawName)
    if setName == "" then return end

    MAIN_MENU_KEYBOARD:ShowSceneGroup("collectionsSceneGroup", "itemSetsBook")

    zo_callLater(function()
        local book = ITEM_SET_COLLECTIONS_BOOK_KEYBOARD
        local searchEdit = (book.searchBox and book.searchBox.editBox)
            or book.searchEditBox
            or (book.control and book.control:GetNamedChild("SearchBox"))
            or ZO_ItemSetsBook_Keyboard_TopLevelSearchBox
            or ZO_ItemSetsBook_Keyboard_TopLevelSearchBoxEdit

        if searchEdit and searchEdit.SetText then
            searchEdit:SetText(setName)
        elseif book.SetSearchString then
            book:SetSearchString(setName)
        end
    end, 100)
end

-- Формирование умного интернационального запроса сета в чат группы
function ZS:RequestSetInChat(setInfo)
    if not setInfo or not setInfo.itemSetData then return end

    local missingWeaponsJewelry = {}
    local missingArmor = {}

    if setInfo.itemSetData.PieceIterator then
        for _, pieceData in setInfo.itemSetData:PieceIterator() do
            if type(pieceData) == "table" and not pieceData:IsUnlocked() then
                local itemLink = pieceData:GetItemLink() or GetItemSetCollectionPieceItemLink(pieceData:GetId(), LINK_STYLE_BRACKETS)
                if itemLink and itemLink ~= "" then
                    local equipType = GetItemLinkEquipType(itemLink)
                    local isWepOrJewel = (equipType == EQUIP_TYPE_RING or equipType == EQUIP_TYPE_NECK
                        or equipType == EQUIP_TYPE_MAIN_HAND or equipType == EQUIP_TYPE_ONE_HAND
                        or equipType == EQUIP_TYPE_TWO_HAND or equipType == EQUIP_TYPE_OFF_HAND)

                    if isWepOrJewel then
                        table_insert(missingWeaponsJewelry, itemLink)
                    else
                        table_insert(missingArmor, itemLink)
                    end
                end
            end
        end
    end

    local totalMissingWepJewel = #missingWeaponsJewelry
    local totalMissingArmor = #missingArmor

    if totalMissingWepJewel == 0 and totalMissingArmor == 0 then
        d("|cE6B84C[ZoneSets]|r |c00FF00" .. tostring(setInfo.name) .. "|r: " .. GetString(ZONESETS_SET_COMPLETED_MSG))
        PlaySound(SOUNDS.GENERAL_ALERT_ERROR)
        return
    end

    local message = ""

    if totalMissingWepJewel >= 5 then
        local sampleLink = missingWeaponsJewelry[1] or ""
        if sampleLink ~= "" then
            message = string_format("LF any weapons / jewelry of %s set, please! :)", sampleLink)
        else
            message = string_format("LF any weapons / jewelry of %s set, please! :)", setInfo.name)
        end
    elseif totalMissingWepJewel > 0 then
        local linksStr = table_concat(missingWeaponsJewelry, " ")
        message = string_format("LF: %s if you don't need, please! :)", linksStr)
    elseif totalMissingArmor > 0 and totalMissingArmor <= 4 then
        local linksStr = table_concat(missingArmor, " ")
        message = string_format("LF: %s if you don't need, please! :)", linksStr)
    elseif totalMissingArmor >= 5 then
        local sampleArmorLink = missingArmor[1] or ""
        if sampleArmorLink ~= "" then
            message = string_format("LF any body pieces of %s set, please! :)", sampleArmorLink)
        else
            message = string_format("LF any body pieces of %s set, please! :)", setInfo.name)
        end
    end

    if message ~= "" then
        CHAT_SYSTEM.textEntry:Open()
        CHAT_SYSTEM.textEntry.editControl:SetText(message)
        CHAT_SYSTEM.textEntry.editControl:SetCursorPosition(string_len(message))
    end
end

-- ================= УМНЫЙ КОНВЕЙЕР ШЕПОТОВ И РАЗДАЧИ ЛУТА =================

function ZS:GetTradableDuplicatesInBag()
    local itemsMap = {}
    local itemsOrder = {}
    local bagSize = GetBagSize(BAG_BACKPACK)

    for slotIndex = 0, bagSize - 1 do
        local itemLink = GetItemLink(BAG_BACKPACK, slotIndex)
        if itemLink and itemLink ~= "" then
            local isTradable = (not IsItemBound(BAG_BACKPACK, slotIndex)) or IsItemBoPAndTradeable(BAG_BACKPACK, slotIndex)
            if isTradable then
                local hasSet = GetItemLinkSetInfo(itemLink)
                local pieceId = GetItemLinkItemId(itemLink)

                if hasSet and pieceId and pieceId > 0 and IsItemSetCollectionPieceUnlocked(pieceId) then
                    if not itemsMap[pieceId] then
                        itemsMap[pieceId] = { link = itemLink, count = 1 }
                        table_insert(itemsOrder, pieceId)
                    else
                        itemsMap[pieceId].count = itemsMap[pieceId].count + 1
                    end
                end
            end
        end
    end

    local formattedList = {}
    for _, pieceId in ipairs(itemsOrder) do
        local itemData = itemsMap[pieceId]
        if itemData.count > 1 then
            table_insert(formattedList, string_format("%s×%d", itemData.link, itemData.count))
        else
            table_insert(formattedList, itemData.link)
        end
    end

    return formattedList
end

function ZS.BuildChatMessages(mode, linksList)
    local messages = {}
    if not linksList or #linksList == 0 then return messages end

    local firstPrefix, nextPrefix, finalSuffix
    if mode == "whisper" then
        firstPrefix = "Hi! If you don't need "
        nextPrefix = "... "
        finalSuffix = ", please share! :)"
    else
        firstPrefix = ""
        nextPrefix = "... "
        finalSuffix = ""
    end

    local MAX_LEN = 345
    local currentMsg = firstPrefix

    for _, link in ipairs(linksList) do
        local testMsg = currentMsg .. ((currentMsg == "" or currentMsg == nextPrefix) and "" or " ") .. link

        if string_len(testMsg) <= MAX_LEN then
            currentMsg = testMsg
        else
            table_insert(messages, currentMsg)
            currentMsg = nextPrefix .. link
        end
    end

    if currentMsg ~= "" and currentMsg ~= nextPrefix then
        if finalSuffix ~= "" and string_len(currentMsg .. finalSuffix) <= MAX_LEN then
            currentMsg = currentMsg .. finalSuffix
        end
        table_insert(messages, currentMsg)
    end

    return messages
end

function ZS:LoadNextChatChunk()
    if not self.ChatQueue or not self.ChatQueue.messages then return end
    local message = self.ChatQueue.messages[self.ChatQueue.currentIdx]
    if not message then
        self.ChatQueue = nil
        return
    end

    local mode = self.ChatQueue.mode or "whisper"
    local target = self.ChatQueue.target

    if mode == "whisper" and target and target ~= "" then
        CHAT_SYSTEM:StartTextEntry(message, CHAT_CHANNEL_WHISPER, target)
    else
        CHAT_SYSTEM.textEntry:Open()
        CHAT_SYSTEM.textEntry.editControl:SetText(message)
        CHAT_SYSTEM.textEntry.editControl:SetCursorPosition(string_len(message))
    end
end

function ZS:QueueChatMessages(targetPlayer, itemsList)
    if not targetPlayer or not itemsList or #itemsList == 0 then return end

    local links = {}
    for _, item in ipairs(itemsList) do
        if item.itemLink and item.itemLink ~= "" then
            table_insert(links, item.itemLink)
        end
    end

    if #links == 0 then return end

    local messages = ZS.BuildChatMessages("whisper", links)

    self.ChatQueue = {
        mode = "whisper",
        target = targetPlayer,
        messages = messages,
        currentIdx = 1,
    }

    self:LoadNextChatChunk()
end

function ZS:ShareExtraLootInChat()
    local dupes = self:GetTradableDuplicatesInBag()
    if #dupes == 0 then
        d(GetString(ZONESETS_NO_TRADABLE_DUPES))
        PlaySound(SOUNDS.GENERAL_ALERT_ERROR)
        return
    end

    local messages = ZS.BuildChatMessages("offer", dupes)

    self.ChatQueue = {
        mode = "offer",
        messages = messages,
        currentIdx = 1,
    }

    self:LoadNextChatChunk()
end

-- ================= ПОИСК СЕТОВ ЗОНЫ И КУСОЧКОВ =================

function ZS:GetZoneSets(zoneId, zoneName)
    local results = {}

    local searchName = zoneName
    local targetZoneId = (ZS.ZoneAliases and ZS.ZoneAliases[zoneId]) or zoneId
    if targetZoneId ~= zoneId then
        local parentName = GetZoneNameById(targetZoneId)
        if parentName and parentName ~= "" then
            searchName = zo_strformat("<<1>>", parentName)
        end
    end

    local cleanPlayerZone = CleanZoneString(searchName)
    if cleanPlayerZone == "" then return results end

    local myClassName = zo_strformat("<<1>>", GetUnitClass("player"))
    local cleanMyClass = CleanZoneString(myClassName)

    local soloConfig = SOLO_DUNGEONS[zoneId]
    local isBG = IsActiveWorldBattleground()

    local isImperialOrSewers = string_find(cleanPlayerZone, "имперск", 1, true)
        or string_find(cleanPlayerZone, "imperial", 1, true)
        or string_find(cleanPlayerZone, "канализац", 1, true)
        or string_find(cleanPlayerZone, "sewer", 1, true)
        or string_find(cleanPlayerZone, "égout", 1, true)
        or string_find(cleanPlayerZone, "kanalisation", 1, true)

    local isArchiveMode = false
    local soloTag = GetString(ZONESETS_SOLO_TAG)

    for itemSetId in ITEM_SET_COLLECTIONS_DATA_MANAGER:ItemSetCollectionIterator() do
        local itemSetData = ITEM_SET_COLLECTIONS_DATA_MANAGER:GetItemSetCollectionData(itemSetId)

        if itemSetData and itemSetData.GetCategoryData then
            local categoryData = itemSetData:GetCategoryData()
            if categoryData and categoryData.GetFormattedName then
                local subCatName = categoryData:GetFormattedName()
                local cleanSubCat = CleanZoneString(subCatName)

                local parentCatData = categoryData.GetParentCategoryData and categoryData:GetParentCategoryData()
                local parentCatName = parentCatData and parentCatData.GetFormattedName and parentCatData:GetFormattedName() or ""
                local cleanParentCat = CleanZoneString(parentCatName)

                local isMatch = false
                local isClassSet = false
                local isSoloSet = false

                if isBG then
                    local isBGCategory = (cleanSubCat == "поля сражений")
                        or (cleanSubCat == "battlegrounds")
                        or (cleanSubCat == "champs de bataille")
                        or (cleanSubCat == "schlachtfelder")
                        or (string_find(cleanParentCat, "pvp", 1, true) and (string_find(cleanSubCat, "battle", 1, true) or string_find(cleanSubCat, "поля", 1, true)))
                    if isBGCategory then
                        isMatch = true
                    end

                elseif isImperialOrSewers then
                    local isImpCat = string_find(cleanSubCat, "имперск", 1, true)
                        or string_find(cleanSubCat, "imperial", 1, true)
                        or string_find(cleanSubCat, "cité impériale", 1, true)
                        or string_find(cleanSubCat, "kaiserstadt", 1, true)
                    local isImpDungeon = string_find(cleanSubCat, "тюрьм", 1, true)
                        or string_find(cleanSubCat, "prison", 1, true)
                        or string_find(cleanSubCat, "башн", 1, true)
                        or string_find(cleanSubCat, "tower", 1, true)
                    if isImpCat and not isImpDungeon then
                        isMatch = true
                    end

                elseif cleanPlayerZone == cleanSubCat or (cleanSubCat ~= "" and (string_find(cleanPlayerZone, cleanSubCat, 1, true) or string_find(cleanSubCat, cleanPlayerZone, 1, true))) then
                    isMatch = true

                elseif cleanParentCat ~= "" and (cleanPlayerZone == cleanParentCat or string_find(cleanPlayerZone, cleanParentCat, 1, true) or string_find(cleanParentCat, cleanPlayerZone, 1, true)) then
                    isMatch = true
                    isClassSet = true
                    isArchiveMode = true
                end

                if soloConfig and not isMatch then
                    local rawSetNameLower = string_lower(zo_strformat("<<1>>", itemSetData:GetFormattedName()))
                    for _, pattern in ipairs(soloConfig.extraSets) do
                        if string_find(rawSetNameLower, pattern, 1, true) then
                            isMatch = true
                            isSoloSet = true
                            break
                        end
                    end
                end

                if isMatch then
                    local rawName = zo_strformat("<<1>>", itemSetData:GetFormattedName())
                    local displayName = rawName
                    local isMyClassSet = false

                    if isClassSet and subCatName ~= "" then
                        displayName = string_format("%s |c00FFFF[%s]|r", rawName, subCatName)
                        if cleanSubCat == cleanMyClass or (cleanMyClass ~= "" and (string_find(cleanMyClass, cleanSubCat, 1, true) or string_find(cleanSubCat, cleanMyClass, 1, true))) then
                            isMyClassSet = true
                        end
                    elseif isSoloSet then
                        displayName = string_format("%s |c00FFFF[%s]|r", rawName, soloTag)
                    end

                    table_insert(results, {
                        id = itemSetData:GetId(),
                        name = displayName,
                        rawName = rawName,
                        className = subCatName,
                        numPieces = itemSetData:GetNumPieces(),
                        numUnlocked = itemSetData:GetNumUnlockedPieces(),
                        itemSetData = itemSetData,
                        isMyClass = isMyClassSet,
                        isSolo = isSoloSet,
                    })
                end
            end
        end
    end

    if (soloConfig or isArchiveMode) and #results > 1 then
        table_sort(results, function(a, b)
            if soloConfig then
                if a.isSolo ~= b.isSolo then
                    return a.isSolo == true
                end
            elseif isArchiveMode then
                if a.isMyClass ~= b.isMyClass then
                    return a.isMyClass == true
                end
                if a.className ~= b.className then
                    return a.className < b.className
                end
            end
            return a.rawName < b.rawName
        end)
    end

    return results
end

function ZS:GetSetPiecesList(itemSetData)
    local pieces = {}
    if not itemSetData or not itemSetData.PieceIterator then return pieces end

    for _, pieceData in itemSetData:PieceIterator() do
        if type(pieceData) == "table" then
            table_insert(pieces, {
                id = pieceData:GetId(),
                name = zo_strformat("<<1>>", pieceData:GetFormattedName()),
                icon = pieceData:GetIcon(),
                isUnlocked = pieceData:IsUnlocked(),
                itemLink = pieceData:GetItemLink()
            })
        end
    end
    return pieces
end

function ZS:FormatTimeElapsed(timestamp)
    local now = GetTimeStamp()
    local elapsed = now - (timestamp or now)
    if elapsed < 0 then elapsed = 0 end

    if elapsed < 60 then
        return GetString(ZONESETS_JUST_NOW)
    elseif elapsed < 3600 then
        return string_format(GetString(ZONESETS_MINUTES_AGO), math_floor(elapsed / 60))
    else
        return string_format(GetString(ZONESETS_HOURS_AGO), math_floor(elapsed / 3600))
    end
end

-- ================= ПЕРЕХОД ЗОН И ОЧИСТКА =================

function ZS:CheckZoneTransition()
    local zoneId = GetUnitWorldPosition("player") or 0
    if zoneId <= 0 then return end

    if self.LastZoneId and self.LastZoneId ~= zoneId then
        local oldId = self.LastZoneId
        if self.SavedVars.ZoneGroupLoot and self.SavedVars.ZoneGroupLoot[oldId] then
            self.SavedVars.ZoneGroupLoot[oldId] = nil
        end
    end

    self.LastZoneId = zoneId
    self.PlayerRequests = {}
end

function ZS.ResetAllPositions()
    ZS.SavedVars.left = nil
    ZS.SavedVars.top = nil
    ZS.SavedVars.toastLeft = nil
    ZS.SavedVars.toastTop = nil
    ZS.SavedVars.groupToastLeft = nil
    ZS.SavedVars.groupToastTop = nil
    ZS.SavedVars.tradeHelperLeft = nil
    ZS.SavedVars.tradeHelperTop = nil

    if ZS.ApplyMainWindowPosition then ZS.ApplyMainWindowPosition() end
    if ZS.ApplyToastPositions then ZS.ApplyToastPositions() end
    if ZS.ApplyTradeHelperPosition then ZS.ApplyTradeHelperPosition() end

    d(GetString(ZONESETS_POS_RESET_MSG))
end

-- ================= СОБЫТИЯ ИГРЫ =================

local function OnItemSetCollectionUpdated()
    if ZS.RefreshUI then
        ZS.RefreshUI()
    end
end

local function OnInventorySingleSlotUpdate(_, bagId, slotIndex)
    local itemLink = GetItemLink(bagId, slotIndex)
    if not itemLink or itemLink == "" then return end

    if not IsItemLinkSetCollectionPiece(itemLink) then return end

    local pieceId = GetItemLinkItemId(itemLink)
    if not pieceId or pieceId <= 0 then return end

    local hasSet, _, _, _, _, setId = GetItemLinkSetInfo(itemLink)
    if not hasSet or not setId or setId <= 0 then return end

    local isUnlocked = IsItemSetCollectionPieceUnlocked(pieceId)
    if not isUnlocked then
        local didBind = false

        if ZS.SavedVars.autoBind and not IsItemBound(bagId, slotIndex) then
            BindItem(bagId, slotIndex)
            didBind = true
        elseif IsItemBound(bagId, slotIndex) then
            didBind = true
        end

        if didBind then
            ZS:ShowToastNotificationForItem(itemLink, setId)
        end
    end

    local zoneId = ZS:GetCurrentZoneInfo()
    if zoneId > 0 and ZS.SavedVars.ZoneGroupLoot and ZS.SavedVars.ZoneGroupLoot[zoneId] then
        local gList = ZS.SavedVars.ZoneGroupLoot[zoneId]
        for i = #gList, 1, -1 do
            if gList[i].pieceId == pieceId then
                table_remove(gList, i)
            end
        end
    end

    if ZS.CurrentTab == "history" and ZS.RefreshUI then
        ZS.RefreshUI()
    end
end

local function OnLootReceived(_, receivedBy, itemName)
    if not itemName or itemName == "" then return end

    local myCharName = zo_strformat("<<1>>", GetUnitName("player"))
    local myDisplayName = GetDisplayName()
    local receiver = zo_strformat("<<1>>", receivedBy)

    if receiver == myCharName or receiver == myDisplayName or receiver == "" then
        return
    end

    local hasSet, setName = GetItemLinkSetInfo(itemName)
    if not hasSet or not setName or setName == "" then return end

    local pieceId = GetItemLinkItemId(itemName)
    if not pieceId or pieceId <= 0 then return end

    if ZS.PlayerRequests and ZS.PlayerRequests[receiver] then
        local pReq = ZS.PlayerRequests[receiver]
        if pReq.pieces and pReq.pieces[pieceId] then
            pReq.pieces[pieceId] = nil
        end
        if not pReq.pieces or next(pReq.pieces) == nil then
            ZS.PlayerRequests[receiver] = nil
        end
    end

    if IsItemSetCollectionPieceUnlocked(pieceId) then return end

    local zoneId = ZS:GetCurrentZoneInfo()
    if zoneId <= 0 then return end

    ZS.SavedVars.ZoneGroupLoot = ZS.SavedVars.ZoneGroupLoot or {}
    ZS.SavedVars.ZoneGroupLoot[zoneId] = ZS.SavedVars.ZoneGroupLoot[zoneId] or {}
    local gList = ZS.SavedVars.ZoneGroupLoot[zoneId]

    for _, entry in ipairs(gList) do
        if entry.player == receiver and entry.pieceId == pieceId then
            return
        end
    end

    local icon = GetItemLinkIcon(itemName) or "/esoui/art/icons/icon_missing.dds"
    local pName = zo_strformat("<<1>>", GetItemLinkName(itemName))
    local cleanSetName = zo_strformat("<<1>>", setName)

    table_insert(gList, 1, {
        player = receiver,
        pieceId = pieceId,
        name = pName,
        setName = cleanSetName,
        icon = icon,
        itemLink = itemName,
        timestamp = GetTimeStamp(),
    })

    ZS:QueueGroupLootToast(receiver, pName, cleanSetName, icon)

    if ZS.CurrentTab == "history" and ZS.RefreshUI then
        ZS.RefreshUI()
    end
end

local function OnChatMessage(_, channelType, fromName, text, _, fromDisplayName)
    local isMyMessage = (fromDisplayName == GetDisplayName())
        or (fromName and fromName ~= "" and zo_strformat("<<1>>", fromName) == zo_strformat("<<1>>", GetUnitName("player")))
        or (channelType == CHAT_CHANNEL_WHISPER_SENT)

    if isMyMessage then
        if ZS.ChatQueue and ZS.ChatQueue.messages then
            if ZS.ChatQueue.currentIdx < #ZS.ChatQueue.messages then
                ZS.ChatQueue.currentIdx = ZS.ChatQueue.currentIdx + 1
                zo_callLater(function()
                    ZS:LoadNextChatChunk()
                end, 150)
            else
                ZS.ChatQueue = nil
            end
        end
        return
    end

    if channelType ~= CHAT_CHANNEL_PARTY and channelType ~= CHAT_CHANNEL_WHISPER then
        return
    end

    if not text or text == "" then return end

    local sender = zo_strformat("<<1>>", fromDisplayName or fromName or "")
    if sender == "" or sender == GetDisplayName() then return end

    local now = GetTimeStamp()

    for itemLink in string_gmatch(text, "|H.-|h.-|h") do
        local hasSet = GetItemLinkSetInfo(itemLink)
        local pieceId = GetItemLinkItemId(itemLink)

        if hasSet and pieceId and pieceId > 0 then
            ZS.PlayerRequests = ZS.PlayerRequests or {}
            ZS.PlayerRequests[sender] = ZS.PlayerRequests[sender] or { pieces = {}, timestamp = now }
            ZS.PlayerRequests[sender].pieces = ZS.PlayerRequests[sender].pieces or {}
            ZS.PlayerRequests[sender].pieces[pieceId] = now
            ZS.PlayerRequests[sender].timestamp = now
        end
    end
end

local function OnPlayerActivated()
    ZS:CheckZoneTransition()
    if ZS.RefreshUI then
        ZS.RefreshUI()
    end
end

-- ================= НАСТРОЙКИ И КОМАНДЫ =================

local function InitializeSavedVars()
    ZS.SavedVars = ZO_SavedVars:NewAccountWide("ZoneSets_AccountSavedVariables", 1, nil, {
        left = nil,
        top = nil,
        width = ZS.DEFAULT_WIDTH,
        height = ZS.DEFAULT_HEIGHT,
        toastLeft = nil,
        toastTop = nil,
        groupToastLeft = nil,
        groupToastTop = nil,
        tradeHelperLeft = nil,
        tradeHelperTop = nil,
        toastDuration = 4000,
        showToast = true,
        autoBind = false,
        groupToast = false,
        setFilter = "all",
        ZoneGroupLoot = {},
    }, GetWorldName())

    ZS.SavedVars.ZoneHistory = nil
end

local function RegisterSlashCommands()
    local function SlashCommandParser(extra)
        local args = {}
        for word in string_gmatch(extra, "%S+") do
            table_insert(args, string_lower(word))
        end

        local cmd = args[1] or ""

        if cmd == "test" or cmd == "testgold" then
            if ZS:IsTestToastVisible() then
                ZS:HideTestToast()
                d(GetString(ZONESETS_GOLD_TEST_SAVED))
            else
                ZS:ShowTestToast()
                d(GetString(ZONESETS_GOLD_TEST_SHOWN))
            end
            if ZS.RefreshOptionsUI then ZS.RefreshOptionsUI() end

        elseif cmd == "testblue" or cmd == "testgroup" then
            if ZS:IsTestGroupToastVisible() then
                ZS:HideTestGroupToast()
                d(GetString(ZONESETS_BLUE_TEST_SAVED))
            else
                ZS:ShowTestGroupToast()
                d(GetString(ZONESETS_BLUE_TEST_SHOWN))
            end
            if ZS.RefreshOptionsUI then ZS.RefreshOptionsUI() end

        elseif cmd == "reset" then
            ZS.ResetAllPositions()

        elseif cmd == "testraid" or cmd == "testtrial" then
            ZS.SavedVars.groupToast = true
            if ZS.RefreshMainControls then ZS.RefreshMainControls() end
            if ZS.RefreshOptionsUI then ZS.RefreshOptionsUI() end
            ZS:QueueGroupLootToast("Vasya_Pupkin", "Посох огня", "Скорбь", "/esoui/art/icons/gear_breton_staff_fire_a.dds")
            ZS:QueueGroupLootToast("Vasya_Pupkin", "Шлем", "Скорбь", "/esoui/art/icons/gear_nord_heavy_head_a.dds")
            ZS:QueueGroupLootToast("Elena_Healer", "Кольцо", "Олорима", "/esoui/art/icons/gear_jewelry_ring_1.dds")
            ZS:QueueGroupLootToast("Elena_Healer", "Ожерелье", "Олорима", "/esoui/art/icons/gear_jewelry_necklace_1.dds")
            ZS:QueueGroupLootToast("Elena_Healer", "Сапоги", "Олорима", "/esoui/art/icons/gear_altmer_light_feet_a.dds")
            ZS:QueueGroupLootToast("Tank_Ivan", "Щит", "Йолнакрина", "/esoui/art/icons/gear_nord_shield_a.dds")
            ZS:QueueGroupLootToast("Tank_Ivan", "Меч", "Йолнакрина", "/esoui/art/icons/gear_nord_1hsword_a.dds")
            ZS:QueueGroupLootToast("Super_DD", "Кинжал", "Суль-Зан", "/esoui/art/icons/gear_argonian_dagger_a.dds")

        elseif cmd == "grouptoast" then
            local arg = args[2] or ""
            if arg == "off" or arg == "0" then
                ZS.SavedVars.groupToast = false
                d(GetString(ZONESETS_GROUP_TOAST_OFF_MSG))
            elseif arg == "on" or arg == "1" then
                ZS.SavedVars.groupToast = true
                d(GetString(ZONESETS_GROUP_TOAST_ON_MSG))
            else
                d(ZS.SavedVars.groupToast and GetString(ZONESETS_GROUP_TOAST_ON_MSG) or GetString(ZONESETS_GROUP_TOAST_OFF_MSG))
            end
            if ZS.RefreshMainControls then ZS.RefreshMainControls() end
            if ZS.RefreshOptionsUI then ZS.RefreshOptionsUI() end

        elseif cmd == "toast" then
            local arg = args[2] or ""
            if arg == "off" or arg == "disable" then
                ZS.SavedVars.showToast = false
                d(GetString(ZONESETS_TOAST_DISABLED))
            elseif arg == "on" or arg == "enable" then
                ZS.SavedVars.showToast = true
                d(GetString(ZONESETS_TOAST_ENABLED))
            else
                local secs = tonumber(arg)
                if secs and secs > 0 then
                    ZS.SavedVars.showToast = true
                    ZS.SavedVars.toastDuration = secs * 1000
                    d(string_format(GetString(ZONESETS_TOAST_DURATION_SET), secs))
                else
                    local status = (ZS.SavedVars.showToast ~= false) and "|c00FF00ON|r" or "|cFF5555OFF|r"
                    local curSecs = (ZS.SavedVars.toastDuration or 4000) / 1000
                    d(string_format(GetString(ZONESETS_TOAST_STATUS), status, curSecs))
                end
            end
            if ZS.RefreshOptionsUI then ZS.RefreshOptionsUI() end

        elseif cmd == "testshare" or cmd == "sharetest" then
            local zoneId, zoneName = ZS:GetCurrentZoneInfo()
            local zoneSets = ZS:GetZoneSets(zoneId, zoneName)
            if not zoneSets or #zoneSets == 0 then return end

            local realLinks = {}
            local countSimulator = { 2, 1, 3, 1, 2, 1, 1, 2, 1, 2, 1, 1 }
            local itemIndex = 1

            for _, setInfo in ipairs(zoneSets) do
                if setInfo.itemSetData and setInfo.itemSetData.PieceIterator then
                    local pieceCount = 0
                    for _, pieceData in setInfo.itemSetData:PieceIterator() do
                        if pieceData and pieceCount < 3 then
                            local realLink = GetItemSetCollectionPieceItemLink(pieceData:GetId(), LINK_STYLE_BRACKETS)
                            if realLink and realLink ~= "" then
                                local simulatedCount = countSimulator[itemIndex] or 1
                                if simulatedCount > 1 then
                                    table_insert(realLinks, string_format("%s×%d", realLink, simulatedCount))
                                else
                                    table_insert(realLinks, realLink)
                                end
                                pieceCount = pieceCount + 1
                                itemIndex = itemIndex + 1
                            end
                        end
                    end
                end
            end

            local messages = ZS.BuildChatMessages("offer", realLinks)
            ZS.ChatQueue = {
                mode = "offer",
                messages = messages,
                currentIdx = 1,
            }
            ZS:LoadNextChatChunk()

        elseif cmd == "fake" or cmd == "req" or cmd == "testreq" then
            local rawQuery = string_match(extra, "^%S+%s+(.*)$") or ""
            local itemLink = string_match(rawQuery, "|H.-|h.-|h")
            if not itemLink then return end

            local hasSet = GetItemLinkSetInfo(itemLink)
            local pieceId = GetItemLinkItemId(itemLink)
            if not hasSet or not pieceId or pieceId <= 0 then return end

            local now = GetTimeStamp()
            ZS.PlayerRequests = ZS.PlayerRequests or {}
            ZS.PlayerRequests["TestPlayer"] = {
                pieces = { [pieceId] = now },
                timestamp = now,
            }
            d(string_format("|c00FF00[ZoneSets Test]|r %s (ID: %d)", itemLink, pieceId))

        else
            ZS.ToggleUI()
        end
    end

    SLASH_COMMANDS["/zs"] = SlashCommandParser
    SLASH_COMMANDS["/zonesets"] = SlashCommandParser
end


local function OnAddOnLoaded(_, addonName)
    if addonName ~= ZS.name then return end
    EM:UnregisterForEvent(ZS.name, EVENT_ADD_ON_LOADED)

    InitializeSavedVars()
    ZS.InitToasts()
    ZS.InitTrade()
    ZS.InitUI()
    RegisterSlashCommands()

    EM:RegisterForEvent(ZS.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnInventorySingleSlotUpdate)
    EM:AddFilterForEvent(ZS.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK, REGISTER_FILTER_IS_NEW_ITEM, true)
    EM:RegisterForEvent(ZS.name, EVENT_ITEM_SET_COLLECTION_UPDATED, OnItemSetCollectionUpdated)
    EM:RegisterForEvent(ZS.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EM:RegisterForEvent(ZS.name, EVENT_LOOT_RECEIVED, OnLootReceived)
    EM:RegisterForEvent(ZS.name, EVENT_CHAT_MESSAGE_CHANNEL, OnChatMessage)
end

EM:RegisterForEvent(ZS.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)