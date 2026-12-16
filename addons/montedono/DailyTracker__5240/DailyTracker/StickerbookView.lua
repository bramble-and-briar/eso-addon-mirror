-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- StickerbookView.lua: Dedicated Stickerbook tab matrix builder
-- (LibMultiAccountSets / Native API), account currency rows, and Undaunted
-- Coffer shoulder tracking.

local DT = DailyTracker

DT.RowBuilder = DT.RowBuilder or {}
local RowBuilder = DT.RowBuilder
local Internal = RowBuilder._internal

local TEXT_NORMAL = Internal.TEXT_NORMAL
local TEXT_DIM = Internal.TEXT_DIM
local EMPTY_TABLE = Internal.EMPTY_TABLE
local MakeNoticeRow = Internal.MakeNoticeRow

local MAX_INCOMPLETE_TOOLTIP_SETS = 12
local stickerbookCatalogCache = nil
local stickerbookAccountCache = {}

-- 256-entry popcount lookup table for fast pure-Lua 36-bit bitmask counting
local POPCOUNT_8 = {}
do
    POPCOUNT_8[0] = 0
    for i = 1, 255 do
        POPCOUNT_8[i] = POPCOUNT_8[math.floor(i / 2)] + (i % 2)
    end
end

-- Exact pure-arithmetic popcount for up to 36-bit unsigned LMAS slot bitmasks
-- (avoids 32-bit BitRShift/BitAnd truncation on bits 32..35).
local function Popcount36(mask)
    if type(mask) ~= "number" or mask <= 0 then
        return 0
    end
    local count = 0
    while mask > 0 do
        local byte = mask % 256
        count = count + (POPCOUNT_8[byte] or 0)
        mask = math.floor(mask / 256)
    end
    return count
end

function RowBuilder.InvalidateStickerbookCache(onlyCurrentAccount)
    if stickerbookCatalogCache and next(stickerbookCatalogCache.monsterShouldersBySetId or EMPTY_TABLE) == nil then
        stickerbookCatalogCache = nil
    end
    if onlyCurrentAccount then
        if DT.server and DT.account and DT.DataStore and DT.DataStore.NormalizeAccountName then
            local curKey = DT.DataStore.NormalizeAccountName(DT.account)
            if curKey ~= "" then
                stickerbookAccountCache[string.format("%s:%s", DT.server, curKey)] = nil
            end
        end
    else
        stickerbookAccountCache = {}
    end
end

local function CleanStickerbookName(raw, fallback)
    if type(raw) ~= "string" or raw == "" then
        return fallback
    end
    local cleaned = raw:gsub("%^.*$", "")
    if cleaned == "" then
        return fallback
    end
    return cleaned
end

local function FormatStickerbookCategoryName(catId)
    local raw = (GetItemSetCollectionCategoryName and GetItemSetCollectionCategoryName(catId)) or ""
    return CleanStickerbookName(raw, "Category #" .. tostring(catId))
end

local function GetStickerbookCategorySortOrder(catId)
    local ord = nil
    if GetItemSetCollectionCategoryOrder then
        ord = GetItemSetCollectionCategoryOrder(catId)
    elseif ITEM_SET_COLLECTIONS_DATA_MANAGER and ITEM_SET_COLLECTIONS_DATA_MANAGER.GetItemSetCollectionCategoryData then
        local catData = ITEM_SET_COLLECTIONS_DATA_MANAGER:GetItemSetCollectionCategoryData(catId)
        if catData and catData.GetOrder then
            ord = catData:GetOrder()
        end
    end
    if type(ord) == "number" then
        return (ord > 0) and ord or 999999
    end
    return catId or 999999
end

local function GetArmorWeightOrderAndLabel(armorType)
    if armorType == ARMORTYPE_LIGHT then
        return 1, "Light"
    elseif armorType == ARMORTYPE_MEDIUM then
        return 2, "Medium"
    elseif armorType == ARMORTYPE_HEAVY then
        return 3, "Heavy"
    end
    return 4, "Shoulder"
end

local function GetStickerbookCatalog()
    if stickerbookCatalogCache and stickerbookCatalogCache.totalPieces > 0 then
        return stickerbookCatalogCache
    end

    local catalog = {
        totalPieces = 0,
        topCategories = {},
        monsterShouldersBySetId = {},
        monsterSetNamesById = {},
    }

    if not GetNextItemSetCollectionId or not GetNumItemSetCollectionPieces or not GetItemSetCollectionCategoryId then
        return catalog
    end

    local topById = {}
    local subByTop = {}

    local setId = GetNextItemSetCollectionId()
    while setId and setId > 0 do
        local numPieces = GetNumItemSetCollectionPieces(setId) or 0
        if numPieces > 0 then
            local catId = GetItemSetCollectionCategoryId(setId) or 0
            if catId > 0 then
                local parentId = (GetItemSetCollectionCategoryParentId and GetItemSetCollectionCategoryParentId(catId)) or 0
                local topId = (parentId and parentId > 0) and parentId or catId
                local subId = (parentId and parentId > 0) and catId or nil

                local topCat = topById[topId]
                if not topCat then
                    topCat = {
                        id = topId,
                        name = FormatStickerbookCategoryName(topId),
                        order = GetStickerbookCategorySortOrder(topId),
                        directSets = {},
                        subcategories = {},
                        totalPieces = 0,
                    }
                    topById[topId] = topCat
                    subByTop[topId] = {}
                    table.insert(catalog.topCategories, topCat)
                end

                local rawSetName = (GetItemSetName and GetItemSetName(setId))
                    or (GetItemSetInfo and select(2, GetItemSetInfo(setId)))
                    or ""
                local setName = CleanStickerbookName(rawSetName, "Set #" .. tostring(setId))
                local isPerfected = (GetItemSetUnperfectedSetId ~= nil)
                    and ((GetItemSetUnperfectedSetId(setId) or 0) ~= 0)
                local setInfo = {
                    id = setId,
                    name = setName,
                    numPieces = numPieces,
                    isPerfected = isPerfected,
                }

                catalog.totalPieces = catalog.totalPieces + numPieces
                topCat.totalPieces = topCat.totalPieces + numPieces

                if subId then
                    local subCat = subByTop[topId][subId]
                    if not subCat then
                        subCat = {
                            id = subId,
                            name = FormatStickerbookCategoryName(subId),
                            order = GetStickerbookCategorySortOrder(subId),
                            sets = {},
                            totalPieces = 0,
                        }
                        subByTop[topId][subId] = subCat
                        table.insert(topCat.subcategories, subCat)
                    end
                    subCat.totalPieces = subCat.totalPieces + numPieces
                    table.insert(subCat.sets, setInfo)
                else
                    table.insert(topCat.directSets, setInfo)
                end
            end
        end
        setId = GetNextItemSetCollectionId(setId)
    end

    local function CompareCategories(a, b)
        if a.order ~= b.order then return a.order < b.order end
        local la = (a.name or ""):lower()
        local lb = (b.name or ""):lower()
        if la ~= lb then return la < lb end
        return a.id < b.id
    end

    local function CompareSets(a, b)
        if a.isPerfected ~= b.isPerfected then return not a.isPerfected end
        local la = (a.name or ""):lower()
        local lb = (b.name or ""):lower()
        if la ~= lb then return la < lb end
        return a.id < b.id
    end

    table.sort(catalog.topCategories, CompareCategories)
    for _, topCat in ipairs(catalog.topCategories) do
        table.sort(topCat.directSets, CompareSets)
        table.sort(topCat.subcategories, CompareCategories)
        for _, subCat in ipairs(topCat.subcategories) do
            table.sort(subCat.sets, CompareSets)
        end
    end

    -- Build shoulder-only piece map once for all Undaunted Coffer monster sets
    local cofferNpcs = DT.QuestCatalog and DT.QuestCatalog.UNDAUNTED_COFFER_NPCS
    if type(cofferNpcs) == "table"
        and GetNumItemSetCollectionPieces
        and GetItemSetCollectionPieceInfo
        and GetItemSetCollectionPieceItemLink
        and GetItemLinkEquipType
        and EQUIP_TYPE_SHOULDERS ~= nil
    then
        local linkStyle = LINK_STYLE_DEFAULT or 0
        local traitNone = ITEM_TRAIT_TYPE_NONE or 0
        for _, npc in ipairs(cofferNpcs) do
            for _, coffer in ipairs(npc.coffers or EMPTY_TABLE) do
                for _, cSetId in ipairs(coffer.setIds or EMPTY_TABLE) do
                    if not catalog.monsterShouldersBySetId[cSetId] then
                        local rawName = (GetItemSetName and GetItemSetName(cSetId))
                            or (GetItemSetInfo and select(2, GetItemSetInfo(cSetId)))
                            or ""
                        catalog.monsterSetNamesById[cSetId] = CleanStickerbookName(rawName, "Set #" .. tostring(cSetId))

                        local shoulders = {}
                        local numPieces = GetNumItemSetCollectionPieces(cSetId) or 0
                        for pIdx = 1, numPieces do
                            local pieceId, slot = GetItemSetCollectionPieceInfo(cSetId, pIdx)
                            if pieceId and pieceId > 0 and slot ~= nil then
                                local link = GetItemSetCollectionPieceItemLink(pieceId, linkStyle, traitNone)
                                if link and link ~= "" and GetItemLinkEquipType(link) == EQUIP_TYPE_SHOULDERS then
                                    local armorType = GetItemLinkArmorType and GetItemLinkArmorType(link) or nil
                                    local weightOrder, weightLabel = GetArmorWeightOrderAndLabel(armorType)
                                    table.insert(shoulders, {
                                        pieceId = pieceId,
                                        slot = slot,
                                        weightOrder = weightOrder,
                                        weightLabel = weightLabel,
                                    })
                                end
                            end
                        end
                        table.sort(shoulders, function(a, b)
                            if a.weightOrder ~= b.weightOrder then return a.weightOrder < b.weightOrder end
                            return (a.pieceId or 0) < (b.pieceId or 0)
                        end)
                        catalog.monsterShouldersBySetId[cSetId] = shoulders
                    end
                end
            end
        end
    end

    if catalog.totalPieces > 0 then
        stickerbookCatalogCache = catalog
    end
    return catalog
end

local function FormatStickerbookPct(collected, total)
    if total <= 0 then return "0.0%" end
    if collected >= total then return "100%" end
    local pct = (collected / total) * 100
    if pct >= 99.95 then pct = 99.9 end
    return string.format("%.1f%%", pct)
end

local function NewStickerbookStat()
    return {
        collected = 0,
        total = 0,
        nonPerfCollected = 0,
        nonPerfTotal = 0,
        perfCollected = 0,
        perfTotal = 0,
        incompleteCount = 0,
        incompleteSets = {},
    }
end

local function AccumulateStickerbookStat(stat, setInfo, unlocked, incEntry)
    stat.collected = stat.collected + unlocked
    stat.total = stat.total + setInfo.numPieces
    if setInfo.isPerfected then
        stat.perfCollected = stat.perfCollected + unlocked
        stat.perfTotal = stat.perfTotal + setInfo.numPieces
    else
        stat.nonPerfCollected = stat.nonPerfCollected + unlocked
        stat.nonPerfTotal = stat.nonPerfTotal + setInfo.numPieces
    end
    if incEntry then
        stat.incompleteCount = stat.incompleteCount + 1
        if type(incEntry) == "table" and #stat.incompleteSets < MAX_INCOMPLETE_TOOLTIP_SETS then
            table.insert(stat.incompleteSets, incEntry)
        end
    end
end

local function GetUnscannedLMASReason(hasLMAS)
    if hasLMAS then
        return "No LibMultiAccountSets scan data yet.\nLog into this account once with LibMultiAccountSets enabled to scan."
    end
    if DT.IsConsoleUI and DT.IsConsoleUI() then
        return "Not scanned (native Stickerbook API tracks the currently logged-in account)."
    end
    return "Not scanned (install LibMultiAccountSets for cross-account Stickerbook tracking)."
end

local function AppendLMASInstallHint(tipLines, hasLMAS)
    if not hasLMAS and not (DT.IsConsoleUI and DT.IsConsoleUI()) then
        table.insert(tipLines, "|cAAAAAAInstall LibMultiAccountSets for cross-account Stickerbook tracking.|r")
    end
end

local function BuildFractionCell(collected, total, isScanned, tipFn)
    if not isScanned or not total or total <= 0 then
        return {
            text = "-",
            bg = RowBuilder.COLORS.NA,
            fg = TEXT_DIM,
            tooltipFunc = tipFn,
        }
    end

    collected = collected or 0
    local isComplete = (collected >= total)
    local pctInt = isComplete and 100 or math.min(99, math.floor((collected * 100 / total) + 0.5))
    local fracNum = tostring(collected)
    local fracDen = tostring(total)
    local pctText = string.format("%d%%", pctInt)
    return {
        text = string.format("%s/%s %s", fracNum, fracDen, pctText),
        fracNum = fracNum,
        fracDen = fracDen,
        pctText = pctText,
        bg = isComplete and RowBuilder.COLORS.MAX or RowBuilder.COLORS.NEUTRAL,
        fg = TEXT_NORMAL,
        isMaxed = isComplete or nil,
        tooltipFunc = tipFn,
    }
end

local function BuildStickerbookTooltipText(rowLabel, colName, meta, stat, hasLMAS)
    if not meta or not meta.isScanned then
        return string.format("%s - %s\n%s", rowLabel, colName, GetUnscannedLMASReason(hasLMAS))
    end

    if not stat or stat.total <= 0 then
        return string.format("%s - %s\nNo collectible set pieces in this category.", rowLabel, colName)
    end

    local tipLines = { string.format("%s - %s", rowLabel, colName) }

    if stat.collected >= stat.total then
        table.insert(tipLines, string.format("|c66EEFFComplete: %d / %d (100%%)|r", stat.collected, stat.total))
        if stat.perfTotal > 0 then
            table.insert(tipLines, string.format("  Non-Perfected: %d / %d (100%%)", stat.nonPerfCollected, stat.nonPerfTotal))
            table.insert(tipLines, string.format("  Perfected: %d / %d (100%%)", stat.perfCollected, stat.perfTotal))
        end
    else
        local pctStr = FormatStickerbookPct(stat.collected, stat.total)
        local missing = stat.total - stat.collected
        table.insert(tipLines, string.format("Collected: %d / %d (%s) - %d missing", stat.collected, stat.total, pctStr, missing))
        if stat.perfTotal > 0 then
            table.insert(tipLines, string.format("  Non-Perfected: %d / %d (%s)",
                stat.nonPerfCollected, stat.nonPerfTotal, FormatStickerbookPct(stat.nonPerfCollected, stat.nonPerfTotal)))
            table.insert(tipLines, string.format("  Perfected: %d / %d (%s)",
                stat.perfCollected, stat.perfTotal, FormatStickerbookPct(stat.perfCollected, stat.perfTotal)))
        end
        local incCount = stat.incompleteCount or 0
        local inc = stat.incompleteSets
        if incCount > 0 then
            table.insert(tipLines, string.format("Incomplete Sets (%d):", incCount))
            if inc then
                for i = 1, #inc do
                    local s = inc[i]
                    table.insert(tipLines, string.format("  %s: %d/%d (-%d)", s.name, s.unlocked, s.total, s.missing))
                end
            end
            local shown = inc and #inc or 0
            if incCount > shown then
                table.insert(tipLines, string.format("  |cAAAAAA... and %d more incomplete set(s)|r", incCount - shown))
            end
        end
    end

    AppendLMASInstallHint(tipLines, hasLMAS)
    return table.concat(tipLines, "\n")
end

local function BuildStickerbookCell(rowLabel, col, meta, stat, hasLMAS)
    local colName = col.name or ""
    local tipFn = function()
        return BuildStickerbookTooltipText(rowLabel, colName, meta, stat, hasLMAS)
    end
    return BuildFractionCell(stat and stat.collected, stat and stat.total, meta and meta.isScanned, tipFn)
end

local function GetOrComputeAccountStickerbookStats(catalog, col, isCurrent, lastScanTime, hasLMAS)
    local cached = stickerbookAccountCache[col.colId]
    if cached then
        if isCurrent or cached.scanTs == lastScanTime then
            return cached
        end
    end

    local grandStat = NewStickerbookStat()
    local byTop = {}
    local bySub = {}
    local useRawData = (not isCurrent) and hasLMAS and (LibMultiAccountSets.GetRawDataEx ~= nil)
    local lmasServer = col.lmasServer
    local lmasAccount = col.lmasAccount
    local getRawDataEx = useRawData and LibMultiAccountSets.GetRawDataEx or nil
    local getUnlockedEx = (not isCurrent and not useRawData and hasLMAS)
        and LibMultiAccountSets.GetNumItemSetCollectionSlotsUnlockedForAccountEx or nil

    local function ReadUnlocked(setId, maxPieces)
        local u
        if isCurrent then
            u = GetNumItemSetCollectionSlotsUnlocked(setId) or 0
        elseif useRawData then
            local ok, raw = pcall(getRawDataEx, lmasServer, lmasAccount, setId)
            u = ok and Popcount36(raw) or 0
        elseif getUnlockedEx then
            local ok, val = pcall(getUnlockedEx, lmasServer, lmasAccount, setId)
            u = (ok and type(val) == "number") and val or 0
        else
            u = 0
        end
        if u < 0 then u = 0 elseif u > maxPieces then u = maxPieces end
        return u
    end

    for _, topCat in ipairs(catalog.topCategories) do
        local topStat = NewStickerbookStat()
        byTop[topCat.id] = topStat

        for _, setInfo in ipairs(topCat.directSets) do
            local u = ReadUnlocked(setInfo.id, setInfo.numPieces)
            local incEntry = nil
            if u < setInfo.numPieces then
                if #topStat.incompleteSets < MAX_INCOMPLETE_TOOLTIP_SETS
                    or #grandStat.incompleteSets < MAX_INCOMPLETE_TOOLTIP_SETS
                then
                    incEntry = {
                        name = setInfo.name,
                        unlocked = u,
                        total = setInfo.numPieces,
                        missing = setInfo.numPieces - u,
                    }
                else
                    incEntry = true
                end
            end
            AccumulateStickerbookStat(topStat, setInfo, u, incEntry)
            AccumulateStickerbookStat(grandStat, setInfo, u, incEntry)
        end

        for _, subCat in ipairs(topCat.subcategories) do
            local subStat = NewStickerbookStat()
            bySub[subCat.id] = subStat

            for _, setInfo in ipairs(subCat.sets) do
                local u = ReadUnlocked(setInfo.id, setInfo.numPieces)
                local incEntry = nil
                if u < setInfo.numPieces then
                    if #subStat.incompleteSets < MAX_INCOMPLETE_TOOLTIP_SETS
                        or #topStat.incompleteSets < MAX_INCOMPLETE_TOOLTIP_SETS
                        or #grandStat.incompleteSets < MAX_INCOMPLETE_TOOLTIP_SETS
                    then
                        incEntry = {
                            name = setInfo.name,
                            unlocked = u,
                            total = setInfo.numPieces,
                            missing = setInfo.numPieces - u,
                        }
                    else
                        incEntry = true
                    end
                end
                AccumulateStickerbookStat(subStat, setInfo, u, incEntry)
                AccumulateStickerbookStat(topStat, setInfo, u, incEntry)
                AccumulateStickerbookStat(grandStat, setInfo, u, incEntry)
            end
        end
    end

    -- Compute shoulder-only progress per Undaunted Coffer (cached per account)
    local isSlotUnlockedEx = (not isCurrent and hasLMAS and LibMultiAccountSets)
        and LibMultiAccountSets.IsItemSetCollectionSlotUnlockedForAccountEx or nil
    local isPieceUnlockedEx = (not isCurrent and hasLMAS and LibMultiAccountSets)
        and LibMultiAccountSets.IsItemSetCollectionPieceUnlockedForAccountEx or nil

    local function IsShoulderUnlocked(setId, piece)
        if isCurrent then
            if IsItemSetCollectionSlotUnlocked then
                return IsItemSetCollectionSlotUnlocked(setId, piece.slot) == true
            elseif IsItemSetCollectionPieceUnlocked then
                return IsItemSetCollectionPieceUnlocked(piece.pieceId) == true
            end
            return false
        elseif isSlotUnlockedEx then
            local ok, val = pcall(isSlotUnlockedEx, lmasServer, lmasAccount, setId, piece.slot)
            return ok and val == true
        elseif isPieceUnlockedEx then
            local ok, val = pcall(isPieceUnlockedEx, lmasServer, lmasAccount, piece.pieceId)
            return ok and val == true
        end
        return false
    end

    local cofferStats = {}
    local cofferNpcs = DT.QuestCatalog and DT.QuestCatalog.UNDAUNTED_COFFER_NPCS
    if type(cofferNpcs) == "table" and catalog.monsterShouldersBySetId then
        for _, npc in ipairs(cofferNpcs) do
            for _, coffer in ipairs(npc.coffers or EMPTY_TABLE) do
                local collected = 0
                local total = 0
                local missingBySet = {}
                for _, cSetId in ipairs(coffer.setIds or EMPTY_TABLE) do
                    local shoulders = catalog.monsterShouldersBySetId[cSetId]
                    if shoulders and #shoulders > 0 then
                        local setMissingWeights = {}
                        for _, piece in ipairs(shoulders) do
                            total = total + 1
                            if IsShoulderUnlocked(cSetId, piece) then
                                collected = collected + 1
                            else
                                table.insert(setMissingWeights, piece.weightLabel or "Shoulder")
                            end
                        end
                        if #setMissingWeights > 0 then
                            table.insert(missingBySet, {
                                setId = cSetId,
                                name = (catalog.monsterSetNamesById and catalog.monsterSetNamesById[cSetId]) or ("Set #" .. tostring(cSetId)),
                                weights = setMissingWeights,
                            })
                        end
                    end
                end
                cofferStats[coffer.id] = {
                    collected = collected,
                    total = total,
                    missing = math.max(0, total - collected),
                    missingBySet = missingBySet,
                }
            end
        end
    end

    local entry = {
        scanTs = lastScanTime,
        grand = grandStat,
        byTop = byTop,
        bySub = bySub,
        cofferStats = cofferStats,
    }
    stickerbookAccountCache[col.colId] = entry
    return entry
end

local function ReadAccountCurrency(col, meta, curAcctKey, currencyType, svField, svUpdatedField, svMaxField)
    local isCurrent = (meta and meta.isCurrent == true)
        or (col.server == DT.server and DT.DataStore.NormalizeAccountName(col.account or col.accountKey) == curAcctKey)

    local acctRec = col.acctRec
    if not acctRec and DT.DataStore and DT.DataStore.GetAccountRecord then
        acctRec = DT.DataStore.GetAccountRecord(col.server, col.account or col.accountKey, false)
    end

    local current = nil
    local maxCap = 0
    local isLive = false
    local updatedTs = acctRec and acctRec[svUpdatedField] or nil

    if isCurrent and currencyType ~= nil and CURRENCY_LOCATION_ACCOUNT ~= nil
        and type(GetCurrencyAmount) == "function"
    then
        local liveCur = GetCurrencyAmount(currencyType, CURRENCY_LOCATION_ACCOUNT)
        if type(liveCur) == "number" then
            current = liveCur
            isLive = true
            if svMaxField and type(GetMaxPossibleCurrency) == "function" then
                local liveMax = GetMaxPossibleCurrency(currencyType, CURRENCY_LOCATION_ACCOUNT)
                if type(liveMax) == "number" and liveMax > 0 then
                    maxCap = liveMax
                end
            end
        end
    end

    if current == nil and acctRec and type(acctRec[svField]) == "number" then
        current = acctRec[svField]
    end
    if svMaxField and maxCap <= 0 and acctRec and type(acctRec[svMaxField]) == "number" and acctRec[svMaxField] > 0 then
        maxCap = acctRec[svMaxField]
    end

    return current, maxCap, isLive, updatedTs
end

local function BuildUnrecordedCurrencyCell(colName, currencyLabel)
    return {
        text = "-",
        bg = RowBuilder.COLORS.NEUTRAL,
        fg = TEXT_DIM,
        tooltipFunc = function()
            local hint = (DT.IsGamepadMode and DT.IsGamepadMode())
                and "|cAAAAAA(Use Cycle Filter or Actions for filter & column options)|r"
                or "|cAAAAAA(Right-click to change filter or restore hidden columns)|r"
            return table.concat({
                string.format("%s - %s", colName, currencyLabel),
                "|cAAAAAANot recorded yet - log in on this account with DailyTracker enabled.|r",
                hint,
            }, "\n")
        end,
    }
end

local function AppendCurrencyUpdatedFooter(lines, isLive, updatedTs)
    if isLive then
        table.insert(lines, "Updated: Live (current account)")
    elseif type(updatedTs) == "number" and updatedTs > 0 then
        table.insert(lines, "Updated: " .. DT.ResetTime.FormatDateTime(updatedTs))
    else
        table.insert(lines, "Updated: Saved snapshot")
    end
    table.insert(lines, (DT.IsGamepadMode and DT.IsGamepadMode())
        and "|cAAAAAA(Use Cycle Filter or Actions for filter & column options)|r"
        or "|cAAAAAA(Right-click to change filter or restore hidden columns)|r")
end

local function BuildTransmuteCrystalsCell(col, meta, curAcctKey)
    local current, maxCap, isLive, updatedTs = ReadAccountCurrency(
        col, meta, curAcctKey, CURT_CHAOTIC_CREATIA, "transmuteCrystals", "transmuteCrystalsUpdated", "transmuteCrystalsMax"
    )
    local colName = col.name or col.account or col.colId or ""
    if current == nil then
        return BuildUnrecordedCurrencyCell(colName, "Transmute Crystals")
    end

    local bg = RowBuilder.COLORS.NEUTRAL
    local isAtCap = (maxCap > 0 and current >= maxCap)
    local isNearCap = (not isAtCap and maxCap > 0 and (current * 10) >= (maxCap * 9))
    if isAtCap then
        bg = RowBuilder.COLORS.MAIL_CRIT
    elseif isNearCap then
        bg = RowBuilder.COLORS.STARTED_NOW
    end

    local text = (maxCap > 0) and string.format("%d/%d", current, maxCap) or tostring(current)
    return {
        text = text,
        bg = bg,
        fg = TEXT_NORMAL,
        tooltipFunc = function()
            local lines = { string.format("%s - Transmute Crystals", colName) }
            if maxCap > 0 then
                local pct = (current * 100) / maxCap
                if isAtCap then
                    table.insert(lines, string.format("Transmute Crystals: |cFF6666%d / %d (At Cap!)|r", current, maxCap))
                elseif isNearCap then
                    table.insert(lines, string.format("Transmute Crystals: |cFFDD55%d / %d (Near Cap - %.0f%%)|r", current, maxCap, pct))
                else
                    table.insert(lines, string.format("Transmute Crystals: %d / %d (%.0f%%)", current, maxCap, pct))
                end
            else
                table.insert(lines, string.format("Transmute Crystals: %d", current))
            end
            AppendCurrencyUpdatedFooter(lines, isLive, updatedTs)
            return table.concat(lines, "\n")
        end,
    }
end

local function ReadAccountUndauntedKeys(col, meta, curAcctKey)
    local keys, _, isLive, updatedTs = ReadAccountCurrency(
        col, meta, curAcctKey, CURT_UNDAUNTED_KEYS, "undauntedKeys", "undauntedKeysUpdated", nil
    )
    return keys, isLive, updatedTs
end

local function BuildUndauntedKeysCell(col, meta, curAcctKey)
    local cofferCost = (DT.QuestCatalog and DT.QuestCatalog.UNDAUNTED_COFFER_COST) or 8
    local keys, isLive, updatedTs = ReadAccountUndauntedKeys(col, meta, curAcctKey)
    local colName = col.name or col.account or col.colId or ""

    if keys == nil then
        return BuildUnrecordedCurrencyCell(colName, "Undaunted Keys")
    end

    local buyable = math.floor(keys / cofferCost)
    return {
        text = tostring(keys),
        bg = RowBuilder.COLORS.NEUTRAL,
        fg = TEXT_NORMAL,
        tooltipFunc = function()
            local lines = {
                string.format("%s - Undaunted Keys", colName),
                string.format("Undaunted Keys: %d", keys),
                string.format("Can buy %d curated coffer%s (%d keys each)", buyable, buyable == 1 and "" or "s", cofferCost),
            }
            AppendCurrencyUpdatedFooter(lines, isLive, updatedTs)
            return table.concat(lines, "\n")
        end,
    }
end

local function BuildUndauntedCofferTooltipText(cofferName, npcName, col, meta, st, curAcctKey, hasLMAS)
    local colName = col.name or col.account or col.colId or ""
    local cofferCost = (DT.QuestCatalog and DT.QuestCatalog.UNDAUNTED_COFFER_COST) or 8
    local header = string.format("%s (%s) - %s", cofferName, npcName, colName)

    if not meta or not meta.isScanned then
        return string.format("%s\n%s", header, GetUnscannedLMASReason(hasLMAS))
    end

    if not st or st.total <= 0 then
        return string.format("%s\nNo collectible monster shoulders found for this coffer.", header)
    end

    local collected = st.collected or 0
    local total = st.total
    local missing = st.missing or math.max(0, total - collected)
    local tipLines = { header }

    if collected >= total then
        table.insert(tipLines, string.format("|c66EEFFComplete: %d / %d (100%%) - 0 needed|r", collected, total))
    else
        local pctInt = math.min(99, math.floor((collected * 100 / total) + 0.5))
        local neededKeys = missing * cofferCost
        table.insert(tipLines, string.format("Shoulders Collected: %d / %d (%d%%) - %d needed (%d keys at %d keys/curated coffer)",
            collected, total, pctInt, missing, neededKeys, cofferCost))
        if st.missingBySet and #st.missingBySet > 0 then
            table.insert(tipLines, "Missing Shoulders:")
            for _, ms in ipairs(st.missingBySet) do
                table.insert(tipLines, string.format("  %s: %s", ms.name, table.concat(ms.weights, ", ")))
            end
        end
    end

    local keys = ReadAccountUndauntedKeys(col, meta, curAcctKey)
    if keys ~= nil then
        local buyable = math.floor(keys / cofferCost)
        table.insert(tipLines, string.format("Account Keys: %d (can buy %d coffer%s)", keys, buyable, buyable == 1 and "" or "s"))
    end

    AppendLMASInstallHint(tipLines, hasLMAS)
    return table.concat(tipLines, "\n")
end

local function BuildUndauntedCofferCell(cofferName, npcName, col, meta, st, curAcctKey, hasLMAS)
    local tipFn = function()
        return BuildUndauntedCofferTooltipText(cofferName, npcName, col, meta, st, curAcctKey, hasLMAS)
    end
    return BuildFractionCell(st and st.collected, st and st.total, meta and meta.isScanned, tipFn)
end

local function CompareUrgarlagCoffers(a, b)
    local la = (a.name or ""):lower()
    local lb = (b.name or ""):lower()
    if la ~= lb then return la < lb end
    return tostring(a.id or "") < tostring(b.id or "")
end

function RowBuilder.BuildStickerbookRows(cols, expandedSections)
    local rows = {}
    local filterMode = DT.DataStore.GetStickerbookFilterMode and DT.DataStore.GetStickerbookFilterMode() or "incomplete"
    local modeLabel = (filterMode == "summary") and "SUMMARY ONLY"
        or ((filterMode == "all") and "ALL" or "INCOMPLETE ONLY")
    local isGamepad = DT.IsGamepadMode and DT.IsGamepadMode() or false
    local isConsole = DT.IsConsoleUI and DT.IsConsoleUI() or false
    local sectionTip = isGamepad
        and "Use Cycle Filter or Actions to change filter (Incomplete Only / Summary Only / Show All) or restore hidden columns."
        or "Right-click to change filter (Incomplete Only / Summary Only / Show All) or restore hidden columns."
    local collapsibleTip = isGamepad
        and "Press Primary to expand/collapse; use Actions for filter & column options."
        or "Left-click to expand/collapse; right-click for filter & column options."
    local curAcctKey = DT.DataStore.NormalizeAccountName(DT.account)
    local expandedMap = (type(expandedSections) == "table" and (expandedSections.expandedStickerbookSections or expandedSections))
        or (DT.UI and DT.UI.expandedStickerbookSections)
        or EMPTY_TABLE

    if not cols or #cols == 0 then
        table.insert(rows, {
            id = "_sb_sec_summary",
            label = string.format("STICKERBOOK SUMMARY (%s)", modeLabel),
            tooltip = sectionTip,
            isSection = true,
            isStickerbookRow = true,
        })
        table.insert(rows, MakeNoticeRow("_sb_no_cols",
            isGamepad and "All columns hidden (use Actions to restore)" or "All columns hidden (right-click to restore)",
            sectionTip, "-", RowBuilder.COLORS.NA, TEXT_DIM, sectionTip, "isStickerbookRow"))
        return rows
    end

    local hasLMAS = (LibMultiAccountSets ~= nil)
        and (LibMultiAccountSets.GetRawDataEx ~= nil or LibMultiAccountSets.GetNumItemSetCollectionSlotsUnlockedForAccountEx ~= nil)

    local colMeta = {}
    for _, col in ipairs(cols) do
        local isCurrent = (col.server == DT.server) and (col.accountKey == curAcctKey)
        local isScanned = false
        local lastScanTime = 0
        if hasLMAS and col.inLMAS and LibMultiAccountSets.GetLastScanTimeEx then
            local ok, ts = pcall(LibMultiAccountSets.GetLastScanTimeEx, col.lmasServer, col.lmasAccount)
            if ok and type(ts) == "number" then
                lastScanTime = ts
            end
        end
        if isCurrent then
            isScanned = (GetNumItemSetCollectionSlotsUnlocked ~= nil)
        elseif hasLMAS and col.inLMAS then
            isScanned = (lastScanTime > 0)
        end
        colMeta[col.colId] = {
            isScanned = isScanned,
            isCurrent = isCurrent,
            lastScanTime = lastScanTime,
        }
    end

    -- Top-level Transmute Crystals row (above STICKERBOOK SUMMARY)
    table.insert(rows, {
        id = "_sb_transmute_crystals",
        label = "Transmute Crystals",
        isStickerbookRow = true,
        eval = function(col)
            return BuildTransmuteCrystalsCell(col, colMeta[col.colId], curAcctKey)
        end,
    })

    table.insert(rows, {
        id = "_sb_sec_summary",
        label = string.format("STICKERBOOK SUMMARY (%s)", modeLabel),
        tooltip = sectionTip,
        isSection = true,
        isStickerbookRow = true,
    })

    if not hasLMAS and not isConsole then
        table.insert(rows, MakeNoticeRow("_sb_no_lmas_hint",
            "Showing current account only (install LibMultiAccountSets for cross-account tracking)",
            "LibMultiAccountSets is not installed. Native ESO API is used for the currently logged-in account.",
            "-", RowBuilder.COLORS.NA, TEXT_DIM, sectionTip, "isStickerbookRow"))
    end

    local catalog = GetStickerbookCatalog()
    if #catalog.topCategories == 0 then
        table.insert(rows, MakeNoticeRow("_sb_empty_catalog", "No Item Set Collection categories available yet", sectionTip,
            "-", RowBuilder.COLORS.NA, TEXT_DIM, sectionTip, "isStickerbookRow"))
        return rows
    end

    -- Per-column cached evaluation (0 LMAS calls on cache hit)
    local colStats = {}
    local scannedColCount = 0

    for _, col in ipairs(cols) do
        local meta = colMeta[col.colId]
        if meta and meta.isScanned then
            scannedColCount = scannedColCount + 1
            colStats[col.colId] = GetOrComputeAccountStickerbookStats(catalog, col, meta.isCurrent, meta.lastScanTime, hasLMAS)
        end
    end

    -- 1. Summary Section Rows: GRAND TOTAL + one row per top-level category
    table.insert(rows, {
        id = "_sb_grand_total",
        label = "GRAND TOTAL",
        isStickerbookRow = true,
        eval = function(col)
            local cs = colStats[col.colId]
            return BuildStickerbookCell("GRAND TOTAL", col, colMeta[col.colId], cs and cs.grand or nil, hasLMAS)
        end,
    })

    for _, topCat in ipairs(catalog.topCategories) do
        local catId = topCat.id
        local catName = topCat.name
        local includeTop = (filterMode ~= "incomplete")
        if not includeTop then
            for _, col in ipairs(cols) do
                local m = colMeta[col.colId]
                local cs = colStats[col.colId]
                local st = cs and cs.byTop[catId]
                if m and m.isScanned and st and st.total > 0 and st.collected < st.total then
                    includeTop = true
                    break
                end
            end
        end
        if includeTop then
            table.insert(rows, {
                id = "_sb_top_" .. tostring(catId),
                label = catName,
                isStickerbookRow = true,
                eval = function(col)
                    local cs = colStats[col.colId]
                    return BuildStickerbookCell(catName, col, colMeta[col.colId], cs and cs.byTop[catId] or nil, hasLMAS)
                end,
            })
        end
    end

    -- 2. Collapsible Detailed Subcategory Sections (omitted in "summary" mode)
    if filterMode ~= "summary" then
        local totalMatchedSubs = 0

        for _, topCat in ipairs(catalog.topCategories) do
            if #topCat.subcategories > 0 then
                local matchedSubs = {}
                for _, subCat in ipairs(topCat.subcategories) do
                    local includeSub = (filterMode == "all")
                    if not includeSub then
                        local subId = subCat.id
                        for _, col in ipairs(cols) do
                            local m = colMeta[col.colId]
                            local cs = colStats[col.colId]
                            local st = cs and cs.bySub[subId]
                            if m and m.isScanned and st and st.total > 0 and st.collected < st.total then
                                includeSub = true
                                break
                            end
                        end
                    end
                    if includeSub then
                        table.insert(matchedSubs, subCat)
                    end
                end

                if #matchedSubs > 0 then
                    totalMatchedSubs = totalMatchedSubs + #matchedSubs
                    local secId = "_sb_sec_cat_" .. tostring(topCat.id)
                    local isExpanded = (expandedMap[secId] == true)
                    table.insert(rows, {
                        id = secId,
                        label = string.format("%s %s (%d)", isExpanded and "[-]" or "[+]", (topCat.name or ""):upper(), #matchedSubs),
                        tooltip = collapsibleTip,
                        isSection = true,
                        isStickerbookRow = true,
                        isCollapsibleSection = true,
                        collapseKey = secId,
                    })

                    if isExpanded then
                        for _, subCat in ipairs(matchedSubs) do
                            local subId = subCat.id
                            local subName = subCat.name
                            table.insert(rows, {
                                id = "_sb_sub_" .. tostring(subId),
                                label = subName,
                                isStickerbookRow = true,
                                eval = function(col)
                                    local cs = colStats[col.colId]
                                    return BuildStickerbookCell(subName, col, colMeta[col.colId], cs and cs.bySub[subId] or nil, hasLMAS)
                                end,
                            })
                        end
                    end
                end
            end
        end

        if filterMode == "incomplete" and totalMatchedSubs == 0 then
            table.insert(rows, {
                id = "_sb_sec_detail_empty",
                label = "DETAILED CATEGORIES (INCOMPLETE ONLY)",
                tooltip = sectionTip,
                isSection = true,
                isStickerbookRow = true,
            })
            local noScanned = (scannedColCount == 0)
            local msg = noScanned
                and "No scanned accounts on visible columns"
                or "All subcategories are 100% complete on visible scanned accounts!"
            local badgeText = noScanned and "-" or "100%"
            local badgeBg = noScanned and RowBuilder.COLORS.NEUTRAL or RowBuilder.COLORS.MAX
            local badgeFg = noScanned and TEXT_DIM or TEXT_NORMAL
            table.insert(rows, MakeNoticeRow("_sb_none_incomplete", msg, sectionTip,
                badgeText, badgeBg, badgeFg, sectionTip, "isStickerbookRow"))
        end
    end

    -- 3. Undaunted Coffers Section (bottom of Stickerbook tab: Keys + 3 collapsible NPC sub-headers)
    table.insert(rows, {
        id = "_sb_sec_undaunted_coffers",
        label = "UNDAUNTED COFFERS",
        tooltip = sectionTip,
        isSection = true,
        isStickerbookRow = true,
    })

    table.insert(rows, {
        id = "_sb_undaunted_keys",
        label = "Undaunted Keys",
        isStickerbookRow = true,
        eval = function(col)
            return BuildUndauntedKeysCell(col, colMeta[col.colId], curAcctKey)
        end,
    })

    local cofferNpcs = DT.QuestCatalog and DT.QuestCatalog.UNDAUNTED_COFFER_NPCS
    if type(cofferNpcs) == "table" and #cofferNpcs > 0 then
        local settings = DT.DataStore.GetSettings and DT.DataStore.GetSettings() or nil
        local showCompletedCoffers = (filterMode == "all") or (settings and settings.showAllRows == true)
        local sortUrgarlagAlpha = (settings and settings.urgarlagCoffersAlphabetical == true)

        for _, npc in ipairs(cofferNpcs) do
            local visibleCoffers = {}
            for _, coffer in ipairs(npc.coffers or EMPTY_TABLE) do
                local includeCoffer = showCompletedCoffers
                if not includeCoffer then
                    for _, col in ipairs(cols) do
                        local m = colMeta[col.colId]
                        local cs = colStats[col.colId]
                        local st = cs and cs.cofferStats and cs.cofferStats[coffer.id]
                        if m and m.isScanned and st and st.total > 0 and st.collected < st.total then
                            includeCoffer = true
                            break
                        end
                    end
                end
                if includeCoffer then
                    table.insert(visibleCoffers, coffer)
                end
            end

            if #visibleCoffers > 0 then
                local secId = "_sb_sec_coffer_" .. tostring(npc.key)
                local isExpanded = (expandedMap[secId] == true)
                table.insert(rows, {
                    id = secId,
                    label = string.format("%s %s (%d)", isExpanded and "[-]" or "[+]", (npc.name or ""):upper(), #visibleCoffers),
                    tooltip = collapsibleTip,
                    isSection = true,
                    isStickerbookRow = true,
                    isCollapsibleSection = true,
                    collapseKey = secId,
                })

                if isExpanded then
                    if npc.key == "urgarlag" and sortUrgarlagAlpha then
                        table.sort(visibleCoffers, CompareUrgarlagCoffers)
                    end
                    local npcName = npc.name or ""
                    for _, coffer in ipairs(visibleCoffers) do
                        local cofferId = coffer.id
                        local cofferName = coffer.name or cofferId
                        table.insert(rows, {
                            id = "_sb_" .. tostring(cofferId),
                            label = cofferName,
                            isStickerbookRow = true,
                            eval = function(col)
                                local cs = colStats[col.colId]
                                local st = cs and cs.cofferStats and cs.cofferStats[cofferId] or nil
                                return BuildUndauntedCofferCell(cofferName, npcName, col, colMeta[col.colId], st, curAcctKey, hasLMAS)
                            end,
                        })
                    end
                end
            end
        end
    end

    return rows
end
