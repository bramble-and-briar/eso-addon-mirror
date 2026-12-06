-- DataCollection
-- Temporary ESO trial combat/effect data collector.
-- No UI controls, no external libraries, and no chat output while recording.

local DataCollection = {}
DataCollection.name = "DataCollection"
local appName = "DataCollection"
DataCollection.active = false
DataCollection.segments = {}
DataCollection.currentSegment = nil
DataCollection.nextSectionNumber = 1
local MAX_SECTIONS = 20
local MAX_UNIQUE_IDS_PER_PART = 80

local function GetAbilityName(abilityId, eventName)
    if eventName and eventName ~= "" then
        return eventName
    end
    if abilityId and abilityId ~= 0 then
        local name = GetAbilityNameFromId and GetAbilityNameFromId(abilityId)
        if name and name ~= "" then
            return name
        end
    end
    return "Unknown"
end

local function GetOrCreateEntry(store, abilityId, abilityName)
    local entry = store[abilityId]
    if not entry then
        entry = {
            id = abilityId,
            name = GetAbilityName(abilityId, abilityName),
            count = 0,
            results = {},
            sources = {},
            targets = {},
            changes = {},
            unitTags = {},
            units = {},
        }
        store[abilityId] = entry
    elseif (not entry.name or entry.name == "Unknown") and abilityName and abilityName ~= "" then
        entry.name = abilityName
    end
    return entry
end

local function AddCount(tableData, value)
    if value == nil or value == "" then
        value = "?"
    end
    tableData[value] = (tableData[value] or 0) + 1
end

-- Snapshot the player and current group roster when recording begins.
-- Keep character names in a lookup table so source filtering is cheap per event.
local function BuildGroupSourceLookup()
    DataCollection.groupSourceNames = {}
    DataCollection.groupSourceCount = 0

    local function AddUnit(unitTag)
        if not unitTag then return end

        local unitName = GetUnitName(unitTag)

        if unitName and unitName ~= "" then
            DataCollection.groupSourceNames[unitName] = true
        end
        if unitName and unitName ~= "" then
            DataCollection.groupSourceCount = DataCollection.groupSourceCount + 1
        end
    end

    AddUnit("player")

    local groupSize = GetGroupSize and GetGroupSize() or 0
    for i = 1, groupSize do
        local unitTag
        if GetGroupUnitTagByIndex then
            unitTag = GetGroupUnitTagByIndex(i)
        elseif GetGroupUnitTag then
            unitTag = GetGroupUnitTag(i)
        end
        AddUnit(unitTag)
    end
end

local function IsGroupOrPlayerSource(sourceType, sourceName, sourceUnitId)
    -- ESO combat/effect source type directly identifies the local player and group.
    if sourceType == COMBAT_UNIT_TYPE_PLAYER
        or sourceType == COMBAT_UNIT_TYPE_GROUP then
        return true
    end

    -- Also check the roster snapshot for cases where sourceType is not populated
    -- consistently but the source name is available.
    if sourceName and DataCollection.groupSourceNames[sourceName] then
        return true
    end
    return false
end

local function CountEntries(store)
    local count = 0
    for _ in pairs(store) do count = count + 1 end
    return count
end

local function CreatePart()
    return { combat = {}, effects = {}, totalCombatEvents = 0, totalEffectEvents = 0 }
end

local function GetCurrentPart(segment, abilityId, isCombat)
    local part = segment.parts[#segment.parts]
    if isCombat and not part.combat[abilityId]
        and CountEntries(part.combat) >= MAX_UNIQUE_IDS_PER_PART then
        part = CreatePart()
        table.insert(segment.parts, part)
    end
    return part
end

local function CountSectionCombatIds(segment)
    local count = 0
    for _, part in ipairs(segment.parts) do
        count = count + CountEntries(part.combat)
    end
    return count
end

local function CountSectionEffectIds(segment)
    local count = 0
    local seen = {}
    for _, part in ipairs(segment.parts) do
        for id in pairs(part.effects) do seen[id] = true end
    end
    for _ in pairs(seen) do count = count + 1 end
    return count
end

local function OnCombatEvent(
    eventCode, result, isError, abilityName, abilityGraphic,
    abilityActionSlotType, sourceName, sourceType, targetName,
    targetType, hitValue, powerType, damageType, log,
    sourceUnitId, targetUnitId, abilityId, overflow
)
    if not DataCollection.active then return end
    if not abilityId or abilityId == 0 then return end
    if IsGroupOrPlayerSource(sourceType, sourceName, sourceUnitId) then return end

    local segment = DataCollection.currentSegment
    if not segment then return end
    local part = GetCurrentPart(segment, abilityId, true)
    segment.totalCombatEvents = segment.totalCombatEvents + 1
    part.totalCombatEvents = part.totalCombatEvents + 1
    local entry = GetOrCreateEntry(part.combat, abilityId, abilityName)
    entry.count = entry.count + 1
    AddCount(entry.results, result)
    AddCount(entry.sources, sourceName)
    AddCount(entry.targets, targetName)

    entry.lastHitValue = hitValue
    entry.lastDamageType = damageType
    entry.lastPowerType = powerType
    entry.lastSourceType = sourceType
    entry.lastTargetType = targetType
    entry.lastIsError = isError
    entry.lastLog = log
    entry.lastSourceUnitId = sourceUnitId
    entry.lastTargetUnitId = targetUnitId
    entry.lastOverflow = overflow
end

local function OnEffectChanged(
    eventCode, changeType, effectSlot, effectName, unitTag,
    beginTime, endTime, stackCount, iconName, buffType,
    effectType, abilityType, statusEffectType, unitName,
    unitId, abilityId, sourceType
)
    if not DataCollection.active then return end
    if not abilityId or abilityId == 0 then return end
    -- EVENT_EFFECT_CHANGED provides sourceType (PLAYER/GROUP/etc.) but its
    -- unitName/unitId identify the affected unit, not the effect's caster.
    if sourceType == COMBAT_UNIT_TYPE_PLAYER
        or sourceType == COMBAT_UNIT_TYPE_GROUP then
        return
    end

    local segment = DataCollection.currentSegment
    if not segment then return end
    local part = segment.parts[#segment.parts]
    segment.totalEffectEvents = segment.totalEffectEvents + 1
    part.totalEffectEvents = part.totalEffectEvents + 1
    local entry = GetOrCreateEntry(part.effects, abilityId, effectName)
    entry.count = entry.count + 1
    AddCount(entry.changes, changeType)
    AddCount(entry.unitTags, unitTag)
    AddCount(entry.units, unitName)

    entry.lastBeginTime = beginTime
    entry.lastEndTime = endTime
    entry.lastDuration = (beginTime and endTime and endTime > beginTime) and (endTime - beginTime) or 0
    entry.lastStackCount = stackCount
    entry.lastIcon = iconName
    entry.lastBuffType = buffType
    entry.lastEffectType = effectType
    entry.lastAbilityType = abilityType
    entry.lastStatusEffectType = statusEffectType
    entry.lastUnitId = unitId
    entry.lastSourceType = sourceType
end

-- Print message to chat box
local function printMessage(msg)
    local chat = LibChatMessage(appName, "MA")
    chat:Print(msg)
end

local function PrintLine(message)
    printMessage(message)
end


local function PrintStore(title, store, includeSources)
    PrintLine(title .. " (" .. CountEntries(store) .. " unique IDs)")
    for abilityId, entry in pairs(store) do
        local sourceNames = "N/A"
        if includeSources then
            local names = {}
            for sourceName in pairs(entry.sources or {}) do
                if sourceName and sourceName ~= "" and sourceName ~= "?" then
                    table.insert(names, tostring(sourceName))
                end
            end
            table.sort(names)
            sourceNames = #names > 0 and table.concat(names, ", ") or "Unknown"
        end

        PrintLine(string.format(
            "ID %d | %s | %s | events %d",
            abilityId,
            entry.name or "Unknown",
            sourceNames,
            entry.count or 0
        ))
    end
end

local function StartCollection()
    if DataCollection.active then
        PrintLine("Recording is already active. Use /dc stop to save this section.")
        return
    end

    BuildGroupSourceLookup()

    local sectionNumber = DataCollection.nextSectionNumber
    DataCollection.currentSegment = {
        number = sectionNumber,
        parts = { CreatePart() },
        totalCombatEvents = 0,
        totalEffectEvents = 0,
        groupSourceCount = DataCollection.groupSourceCount,
    }

    DataCollection.active = true
    EVENT_MANAGER:RegisterForEvent(DataCollection.name .. "_Combat", EVENT_COMBAT_EVENT, OnCombatEvent)
    EVENT_MANAGER:RegisterForEvent(DataCollection.name .. "_Effects", EVENT_EFFECT_CHANGED, OnEffectChanged)
    PrintLine("Recording Section " .. sectionNumber .. ".1 started. Use /dc stop to save it.")

    -- Advance the circular slot for the next recording. After Section 20,
    -- the next recording returns to Section 1 and overwrites its old data.
    DataCollection.nextSectionNumber = (sectionNumber % MAX_SECTIONS) + 1
end

local function StopCollection()
    if not DataCollection.active then
        PrintLine("Recording is not active.")
        return
    end

    DataCollection.active = false
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name .. "_Combat", EVENT_COMBAT_EVENT)
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name .. "_Effects", EVENT_EFFECT_CHANGED)

    local segment = DataCollection.currentSegment
    if segment then
        DataCollection.segments[segment.number] = segment
        local partNames = {}
        for partIndex = 1, #segment.parts do
            table.insert(partNames, tostring(segment.number) .. "." .. tostring(partIndex))
        end
        PrintLine(string.format(
            "Saved recording %d (%s) | combat events: %d | effect events: %d | combat IDs: %d | effect IDs: %d",
            segment.number,
            table.concat(partNames, ", "),
            segment.totalCombatEvents,
            segment.totalEffectEvents,
            CountSectionCombatIds(segment),
            CountSectionEffectIds(segment)
        ))
    end

    DataCollection.currentSegment = nil
    PrintLine("Recording stopped. Use /dc sections to list saved sections.")
end

local function CountSavedSections()
    local count = 0
    for i = 1, MAX_SECTIONS do
        if DataCollection.segments[i] then count = count + 1 end
    end
    return count
end

local function ShowSections()
    PrintLine("Saved recordings: " .. CountSavedSections() .. "/" .. MAX_SECTIONS)
    for i = 1, MAX_SECTIONS do
        local section = DataCollection.segments[i]
        if section then
            local partNames = {}
            for partIndex = 1, #section.parts do
                table.insert(partNames, tostring(i) .. "." .. tostring(partIndex))
            end
            PrintLine(string.format(
                "Sections: %s | combat events %d | effect events %d | combat IDs %d | effect IDs %d",
                table.concat(partNames, ", "),
                section.totalCombatEvents,
                section.totalEffectEvents,
                CountSectionCombatIds(section),
                CountSectionEffectIds(section)
            ))
        end
    end
end

local function PrintPart(segmentNumber, partNumber)
    local segment = DataCollection.segments[segmentNumber]
    if not segment then
        PrintLine("No saved Section " .. tostring(segmentNumber) .. ". Use /dc sections to list saved sections.")
        return
    end

    local part = segment.parts[partNumber]
    if not part then
        PrintLine("No saved part " .. tostring(segmentNumber) .. "." .. tostring(partNumber) .. ". Use /dc sections to list saved parts.")
        return
    end

    local label = tostring(segment.number) .. "." .. tostring(partNumber)
    PrintLine(string.format(
        "===== SECTION %s | Combat events %d | Effect events %d =====",
        label, part.totalCombatEvents, part.totalEffectEvents
    ))
    PrintStore("COMBAT ABILITIES", part.combat, true)
    PrintStore("EFFECT / BUFF IDS", part.effects, false)
    PrintLine("===== END SECTION " .. label .. " =====")
end

local function DeleteAllData()
    if DataCollection.active then
        PrintLine("Stop recording before deleting saved data.")
        return
    end
    DataCollection.segments = {}
    DataCollection.nextSectionNumber = 1
    PrintLine("All recorded sections deleted. Next recording will use Section 1.1.")
end

local function ShowStatus()
    PrintLine(string.format(
        "%s | saved sections: %d/%d | next section: %d",
        DataCollection.active and ("RECORDING SECTION " .. DataCollection.currentSegment.number .. "." .. #DataCollection.currentSegment.parts) or "STOPPED",
        CountSavedSections(),
        MAX_SECTIONS,
        DataCollection.nextSectionNumber
    ))
end

SLASH_COMMANDS["/dc"] = function(argument)
    argument = (argument or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")

    if argument == "start" then
        StartCollection()
    elseif argument == "stop" then
        StopCollection()
    elseif argument == "sections" then
        ShowSections()
    elseif argument:match("^print%s+%d+%.%d+$") then
        local segmentNumber, partNumber = argument:match("^print%s+(%d+)%.(%d+)$")
        PrintPart(tonumber(segmentNumber), tonumber(partNumber))
    elseif argument == "print" or argument:match("^print%s+") then
        PrintLine("Print one part only. Example: /dc print 1.1 or /dc print 3.2")
    elseif argument == "delete" then
        DeleteAllData()
    elseif argument == "status" then
        ShowStatus()
    else
        PrintLine("Commands: /dc start | stop | sections | print <section.part> | delete | status")
    end
end

local function OnAddonLoaded(eventCode, addonName)
    if addonName ~= DataCollection.name then return end
    EVENT_MANAGER:UnregisterForEvent(DataCollection.name, EVENT_ADD_ON_LOADED)
    PrintLine("Loaded. Type /dc start to begin recording Section 1.1 (up to 20 recordings; 80 unique combat IDs per part).")
end

EVENT_MANAGER:RegisterForEvent(
    DataCollection.name,
    EVENT_ADD_ON_LOADED,
    OnAddonLoaded
)
