-- Tracking/ItemMatching.lua
-- Which items belong to which group, and how many there are.
local this = InventoryCompanion

------------------------------------------------------------------
-- Pattern Matching
------------------------------------------------------------------
function this.ItemMatchesCompiledRule(lowerName, rule, bagId, slotIndex, markerAnswers, filterFacts)
    if lowerName == nil or rule.isInactive then return false end
    local conditions = rule.markerConditions
    local itemFilters = rule.itemFilters
    if itemFilters then
        assert(filterFacts ~= nil, "Item filter matching requires the item's fact context")
    end
    if conditions then
        assert(type(bagId) == "number" and type(slotIndex) == "number",
            "FCO group matching requires the item's bag and slot")
    end
    local supportsMarkers = bagId == BAG_BACKPACK or bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK
    if conditions and markerAnswers == nil and supportsMarkers then
        local ids, seen = {}, {}
        for _, list in ipairs({ conditions.include, conditions.exclude }) do
            for _, markerId in ipairs(list) do
                if not seen[markerId] then
                    seen[markerId] = true
                    ids[#ids + 1] = markerId
                end
            end
        end
        local _, answers = this.FCOItemSaver.ReadMarkers(ids, bagId, slotIndex)
        markerAnswers = answers
    end
    -- Many groups have no patterns, and this runs for every item and group, so skip the call for those.
    local included = next(rule.compiledPatterns) ~= nil
        and LibTimsUtilities.Text.MatchesWildcards(lowerName, rule.compiledPatterns)
    if not included and conditions and supportsMarkers then
        for _, markerId in ipairs(conditions.include) do
            if markerAnswers[markerId] then included = true; break end
        end
    end
    if not included and rule.slotMatcher and (rule.markerId == nil or supportsMarkers) then
        if markerAnswers ~= nil and rule.markerId ~= nil and markerAnswers[rule.markerId] ~= nil then
            included = markerAnswers[rule.markerId]
        else
            assert(type(bagId) == "number" and type(slotIndex) == "number",
                "FCO group matching requires the item's bag and slot")
            included = rule.slotMatcher(bagId, slotIndex)
        end
        assert(type(included) == "boolean", "FCO slot matcher must return a boolean")
    end
    if not included and itemFilters then
        for _, condition in ipairs(itemFilters.include) do
            if this.ItemFilters.Evaluate(condition, filterFacts) == true then included = true; break end
        end
    end
    if not included then return false end

    if next(rule.compiledExcludedPatterns) ~= nil
        and LibTimsUtilities.Text.MatchesWildcards(lowerName, rule.compiledExcludedPatterns) then return false end
    if conditions and supportsMarkers then
        for _, markerId in ipairs(conditions.exclude) do
            if markerAnswers[markerId] then return false end
        end
    end
    if itemFilters then
        for _, condition in ipairs(itemFilters.exclude) do
            if this.ItemFilters.Evaluate(condition, filterFacts) ~= false then return false end
        end
    end
    return true
end

function this.ItemMatchesRuntimeRule(itemLink, rule, bagId, slotIndex)
    if rule.isInactive then return false end
    local name = GetItemLinkName(itemLink)
    if not name then return false end
    local facts = rule.itemFilters and this.ItemFilters.NewFacts(itemLink, bagId, slotIndex) or nil
    return this.ItemMatchesCompiledRule(name:lower(), rule, bagId, slotIndex, nil, facts)
end

------------------------------------------------------------------
-- Update Display List
------------------------------------------------------------------
function this.GetTrackedItemCount(itemId)
    if not itemId then return 0 end

    local bagList = { BAG_BACKPACK }
    if IsESOPlusSubscriber() then
        table.insert(bagList, BAG_VIRTUAL)
    end

    local contents = this.InventoryScanner.GetBagContents(bagList, function(item)
        return item.itemId == itemId
    end)

    local total = 0
    for _, item in ipairs(contents) do
        total = total + item.count
    end

    return total
end

------------------------------------------------------------------
-- Internal Helpers & Scan Engine
------------------------------------------------------------------
local function addToRuleIndex(ruleIndex, ruleIndexSets, ruleName, itemId)
    if ruleIndexSets then
        if ruleIndexSets[ruleName][itemId] then return end
        ruleIndexSets[ruleName][itemId] = true
        ruleIndex[ruleName] = ruleIndex[ruleName] or {}
        table.insert(ruleIndex[ruleName], itemId)
        return
    end

    local list = ruleIndex[ruleName]
    if list then
        for _, id in ipairs(list) do
            if id == itemId then return end
        end
    else
        list = {}
        ruleIndex[ruleName] = list
    end
    table.insert(list, itemId)
end

local function findMatchingRulesCompiled(lowerName, compiledRules, itemData)
    local matchedRules = {}
    if lowerName == nil then return matchedRules end
    local markerIds, seen = {}, {}
    for _, rule in pairs(compiledRules) do
        if not rule.isInactive and rule.markerConditions then
            for _, list in ipairs({ rule.markerConditions.include, rule.markerConditions.exclude }) do
                for _, markerId in ipairs(list) do
                    if not seen[markerId] then
                        seen[markerId] = true
                        markerIds[#markerIds + 1] = markerId
                    end
                end
            end
        end
    end
    local markerAnswers
    if #markerIds > 0 and (itemData.bagId == BAG_BACKPACK or itemData.bagId == BAG_BANK
        or itemData.bagId == BAG_SUBSCRIBER_BANK) then
        local _
        _, markerAnswers = this.FCOItemSaver.ReadMarkers(markerIds, itemData.bagId, itemData.slotIndex)
    end
    local filterFacts
    for ruleName, rule in pairs(compiledRules) do
        if rule.itemFilters and not rule.isInactive and filterFacts == nil then
            filterFacts = this.ItemFilters.NewFacts(itemData.link, itemData.bagId, itemData.slotIndex)
        end
        if this.ItemMatchesCompiledRule(lowerName, rule, itemData.bagId, itemData.slotIndex, markerAnswers, filterFacts) then
            matchedRules[ruleName] = true
        end
    end
    return matchedRules
end

local function hasAnyMatch(matchedRules)
    for _ in pairs(matchedRules) do return true end
    return false
end

local function updateItemCounts(itemRecord, count, isBank)
    if not isBank then
        itemRecord.bagCount = itemRecord.bagCount + count
    end
    itemRecord.bankCount = itemRecord.bankCount + count
end

local function registerItemRules(itemRecord, groups, ruleIndex, ruleIndexSets, matchedRules, itemData, isBank)
    for ruleName in pairs(matchedRules) do
        itemRecord.matchedRules[ruleName] = true
        addToRuleIndex(ruleIndex, ruleIndexSets, ruleName, itemData.itemId)

        if groups then
            local group = groups[ruleName]
            local groupItem = group.items[itemData.itemId]
            if not groupItem then
                groupItem = {
                    itemId = itemData.itemId,
                    link = itemData.link,
                    icon = itemData.icon or GetItemLinkIcon(itemData.link),
                    bagCount = 0,
                    bankCount = 0,
                }
                group.items[itemData.itemId] = groupItem
            end
            updateItemCounts(groupItem, itemData.count, isBank)
            updateItemCounts(group, itemData.count, isBank)
        end
    end
end

local function recordMatchedItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
    matchedRules, itemData, isBank)
    local itemId = itemData.itemId
    local link = itemData.link
    local isTracked = trackedItems and trackedItems[itemId] ~= nil

    if not isTracked and not hasAnyMatch(matchedRules) then return end

    if not masterItems[itemId] then
        masterItems[itemId] = {
            itemId = itemId,
            link = link,
            icon = itemData.icon or GetItemLinkIcon(link),
            bagCount = 0,
            bankCount = 0,
            matchedRules = {},
        }
    end

    local itemRecord = masterItems[itemId]
    updateItemCounts(itemRecord, itemData.count, isBank)
    registerItemRules(itemRecord, groups, ruleIndex, ruleIndexSets, matchedRules, itemData, isBank)
end

local function evaluateAndRecordItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
    compiledRules, itemData, isBank, diagnostic)
    if diagnostic and diagnostic.Checkpoint then diagnostic.Checkpoint() end
    local itemName = diagnostic and diagnostic.GetName(itemData.link) or GetItemLinkName(itemData.link)
    local lowerName = itemName and (diagnostic and diagnostic.NormalizeName(itemName) or itemName:lower())
    local matchedRules = findMatchingRulesCompiled(lowerName, compiledRules, itemData)
    recordMatchedItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
        matchedRules, itemData, isBank)
end

local function addRescuePassForTrackedItems(masterItems, trackedItems)
    if not trackedItems then return end
    
    for itemId, data in pairs(trackedItems) do
        if not masterItems[itemId] then
            masterItems[itemId] = {
                itemId = itemId,
                link = data.link,
                icon = data.icon or GetItemLinkIcon(data.link),
                bagCount = 0,
                bankCount = 0,
                matchedRules = {},
            }
        end
    end
end

local function BuildMasterItemList(trackedItems, activeRules, bagIdList, collectGroupBookkeeping,
    diagnostic, groupSlotLists, prepareIndexedGroups)
    assert(type(collectGroupBookkeeping) == "boolean", "collectGroupBookkeeping must be a boolean")
    local masterItems = {}
    local groups = collectGroupBookkeeping and {} or nil
    local ruleIndex = {}
    local ruleIndexSets = collectGroupBookkeeping and {} or nil

    local compiledRules = {}
    for ruleName, ruleData in pairs(activeRules) do
        if diagnostic and diagnostic.Checkpoint then diagnostic.Checkpoint() end
        assert(type(ruleData.compiledPatterns) == "table", "Rule " .. ruleName .. " is missing compiledPatterns")
        assert(type(ruleData.compiledExcludedPatterns) == "table",
            "Rule " .. ruleName .. " is missing compiledExcludedPatterns")
        compiledRules[ruleName] = {
            compiledPatterns = ruleData.compiledPatterns,
            compiledExcludedPatterns = ruleData.compiledExcludedPatterns,
            slotMatcher = ruleData.slotMatcher,
            markerKey = ruleData.markerKey,
            markerId = ruleData.markerId,
            markerConditions = ruleData.markerConditions,
            itemFilters = ruleData.itemFilters,
            isInactive = ruleData.isInactive,
        }
        if collectGroupBookkeeping then
            groups[ruleName] = {
                displayName = ruleData.displayName,
                items = {},
                bagCount = 0,
                bankCount = 0,
            }
            ruleIndexSets[ruleName] = {}
        end
    end

    local indexed = groupSlotLists ~= nil or prepareIndexedGroups == true
    local capturedBags = indexed and {}
    for _, bagId in ipairs(bagIdList) do
        local isBank = (bagId ~= BAG_BACKPACK)
        local contents = this.InventoryScanner.GetBagContents({ bagId }, nil, diagnostic and diagnostic.Checkpoint)
        if diagnostic then diagnostic.OnBagRead(bagId, contents) end
        if indexed then
            capturedBags[bagId] = contents
        else
            for _, itemData in ipairs(contents) do
                evaluateAndRecordItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
                    compiledRules, itemData, isBank, diagnostic)
            end
        end
    end

    if indexed then
        if prepareIndexedGroups then groupSlotLists = diagnostic.PrepareGroupSlotLists(compiledRules) end
        local matches = diagnostic.MatchIndexedGroups(compiledRules, groupSlotLists)
        for _, bagId in ipairs(bagIdList) do
            for _, itemData in ipairs(capturedBags[bagId]) do
                if diagnostic.Checkpoint then diagnostic.Checkpoint() end
                if diagnostic.CaptureSlot then diagnostic.CaptureSlot(itemData, matches[itemData]) end
                recordMatchedItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
                    matches[itemData], itemData, bagId ~= BAG_BACKPACK)
            end
        end
    end

    addRescuePassForTrackedItems(masterItems, trackedItems, diagnostic and diagnostic.Checkpoint)

    return {
        items = masterItems,
        groups = groups,
        ruleIndex = ruleIndex,
    }
end

function this.GetMasterItemList(trackedItems, activeRules, bagIdList)
    return this.TrackingSnapshot.GetPreparedMasterItemList(trackedItems, activeRules, bagIdList)
end

function this.GetMasterItemListForPreparedMatchingDiagnostics(trackedItems, activeRules, bagIdList, diagnostic)
    assert(type(diagnostic) == "table" and type(diagnostic.PrepareGroupSlotLists) == "function"
        and type(diagnostic.MatchIndexedGroups) == "function" and type(diagnostic.OnBagRead) == "function",
        "Prepared matching requires its complete scan context")
    local slotIndex = { bagIds = {}, bags = {}, ruleNames = {}, markerIds = diagnostic.markerIds }
    for index, bagId in ipairs(bagIdList) do
        slotIndex.bagIds[index] = bagId
        slotIndex.bags[bagId] = { order = {}, ordered = {}, slots = {} }
    end
    for ruleKey in pairs(activeRules) do slotIndex.ruleNames[ruleKey] = true end
    local capture = diagnostic.CaptureSlot
    diagnostic.CaptureSlot = function(item, matchedRules)
        capture(item, matchedRules, slotIndex)
    end
    local snapshot = BuildMasterItemList(trackedItems, activeRules, bagIdList, true,
        diagnostic, nil, true)
    return snapshot, slotIndex
end

function this.GetMasterItemListWithoutGroupBookkeepingForPerformanceTest(trackedItems, activeRules, bagIdList)
    return BuildMasterItemList(trackedItems, activeRules, bagIdList, false)
end

function this.EvaluateTrackerSlot(bagId, slotIndex, activeRules)
    local itemData = this.InventoryScanner.ReadSlot(bagId, slotIndex)
    if not itemData then return nil end
    local itemName = GetItemLinkName(itemData.link)
    local lowerName = itemName and itemName:lower()
    return {
        itemData = itemData,
        matchedRules = findMatchingRulesCompiled(lowerName, activeRules, itemData),
    }
end

function this.BuildTrackerSnapshotFromSlotIndex(slotIndex, trackedItems, activeRules)
    local masterItems, groups, ruleIndex, ruleIndexSets = {}, {}, {}, {}
    for ruleName, ruleData in pairs(activeRules) do
        assert(slotIndex.ruleNames[ruleName], "Slot index was not evaluated for rule " .. ruleName)
        groups[ruleName] = {
            displayName = ruleData.displayName,
            items = {},
            bagCount = 0,
            bankCount = 0,
        }
        ruleIndexSets[ruleName] = {}
    end
    for _, bagId in ipairs(slotIndex.bagIds) do
        local bag = slotIndex.bags[bagId]
        for _, slot in ipairs(bag.order) do
            local record = bag.slots[slot]
            if record then
                local matched = {}
                for ruleName in pairs(record.matchedRules) do
                    if activeRules[ruleName] and not activeRules[ruleName].isInactive then
                        matched[ruleName] = true
                    end
                end
                recordMatchedItem(masterItems, groups, ruleIndex, ruleIndexSets, trackedItems,
                    matched, record.itemData, bagId ~= BAG_BACKPACK)
            end
        end
    end
    addRescuePassForTrackedItems(masterItems, trackedItems)
    return { items = masterItems, groups = groups, ruleIndex = ruleIndex }
end

function this.GetTrackerBagIdList()
    local bagIdList = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
    if IsESOPlusSubscriber() then
        table.insert(bagIdList, BAG_VIRTUAL)
    end
    return bagIdList
end
