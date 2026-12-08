BetaScry = BetaScry or {}
DeltaScry = DeltaScry or {}

local ADDON_NAME = "DeltaScry"

-- Read ## AddOnVersion (e.g., 10000) and split into "1.0.0"
local function GetFormattedAddOnVersion()
    local addOnManager = GetAddOnManager()
    for i = 1, addOnManager:GetNumAddOns() do
        local name = addOnManager:GetAddOnInfo(i)
        if name == ADDON_NAME then
            local rawVersion = addOnManager:GetAddOnVersion(i) or 0
            local major = math.floor(rawVersion / 10000)
            local minor = math.floor((rawVersion % 10000) / 100)
            local patch = rawVersion % 100
            return string.format("%d.%d.%d", major, minor, patch)
        end
    end
    return "0.0.0"
end

-- Addon related values
DeltaScry.name = ADDON_NAME
DeltaScry.displayname = 'DeltaScry'
DeltaScry.version = GetFormattedAddOnVersion()
DeltaScry.author = 'Latetide & |c2046e5sshogrin|r'
DeltaScry.init = false
DeltaScry.variableVersion = 1
DeltaScry.isDebug = false  -- switch this on for debugging to the console, or use /gsydbg

DeltaScry.Default = {
    OffsetX = 1000,
    OffsetY = 80,
    Group = 2,
    Sort = 4,
    Treasure = false,
    Complete = false,
    Locked = false,
}

DeltaScry.partName = "Part" -- TODO: localise

DeltaScry.hideComplete = false
DeltaScry.hideTreasure = false

-- Define the names for the difficulties, used in Diff grouping
DeltaScry.difficultyNames = { -- localise this?
    "Green", 
    "Blue", 
    "Purple", 
    "Gold", 
    "Orange", 
}

DeltaScry.hiddenIDs = {}

-- Grouping definitions and translation
DeltaScry.groupingEnum = {
    Original = 1, 
    HasLead = 2, 
    Type = 3, 
    DifficultyUp = 4, 
    DifficultyDown = 5,
    Zone = 6,
}

DeltaScry.grouping = DeltaScry.groupingEnum.HasLead -- from the enum above, used to pick the default selection in the combo

-- localise this
-- Used to populate the groups dropdown
DeltaScry.groupNames = {}

DeltaScry.groupNames[DeltaScry.groupingEnum.Original] = "Original"
DeltaScry.groupNames[DeltaScry.groupingEnum.HasLead] = "Has Lead"
DeltaScry.groupNames[DeltaScry.groupingEnum.Type] = "Type"
DeltaScry.groupNames[DeltaScry.groupingEnum.DifficultyUp] = "Difficulty Up"
DeltaScry.groupNames[DeltaScry.groupingEnum.DifficultyDown] = "Difficulty Down"
DeltaScry.groupNames[DeltaScry.groupingEnum.Zone] = "Zone"

-- This one controls the order of groups in the dropdown. Simply iterating over them provides a random order, and dropdown sorting is alphabetical. 
-- DON'T FORGET TO ADD NEW GROUP TYPES HERE
-- alternative solution could be to rename the groups, e.g. "1. Original", "2. Has Lead" and enable dropdown sorting. I'm not particularly fond of that.
DeltaScry.groupOrder = {DeltaScry.groupingEnum.Original, DeltaScry.groupingEnum.HasLead, DeltaScry.groupingEnum.Type, DeltaScry.groupingEnum.DifficultyUp, DeltaScry.groupingEnum.DifficultyDown, DeltaScry.groupingEnum.Zone}


-- Sorting definitions and translations
DeltaScry.sortingEnum = { 
    Original = 1, 
    AlphaAZ = 2, 
    AlphaZA = 3, 
    Expiry = 4,  
    DiffUp = 5, 
    DiffDown = 6, 
}

DeltaScry.sorting = DeltaScry.sortingEnum.Expiry -- should pick from the enum above, used to pick default from the combo, only used after loading

-- localise this
-- Used to populate the sorting dropdown
DeltaScry.sortNames = {}

DeltaScry.sortNames[DeltaScry.sortingEnum.Original] = "Original"
DeltaScry.sortNames[DeltaScry.sortingEnum.AlphaAZ] = "Alphabetical"
DeltaScry.sortNames[DeltaScry.sortingEnum.AlphaZA] = "Reverse Alpha"
DeltaScry.sortNames[DeltaScry.sortingEnum.Expiry] = "Expiry time"
DeltaScry.sortNames[DeltaScry.sortingEnum.DiffUp] = "Difficulty Up"
DeltaScry.sortNames[DeltaScry.sortingEnum.DiffDown] = "Difficulty Down"

-- Association of the allowed sorting types for the each group types, modders need to extend this if adding new group or sort types above
DeltaScry.allowedSorting = {}

DeltaScry.allowedSorting[DeltaScry.groupingEnum.Original] = {
    DeltaScry.sortingEnum.Original,
    DeltaScry.sortingEnum.Expiry
}

DeltaScry.allowedSorting[DeltaScry.groupingEnum.HasLead] = {
    DeltaScry.sortingEnum.Expiry,
    DeltaScry.sortingEnum.AlphaAZ,
    DeltaScry.sortingEnum.AlphaZA,
    DeltaScry.sortingEnum.DiffUp,
    DeltaScry.sortingEnum.DiffDown
}

DeltaScry.allowedSorting[DeltaScry.groupingEnum.Type] = {
    DeltaScry.sortingEnum.AlphaAZ,
    DeltaScry.sortingEnum.AlphaZA,
    DeltaScry.sortingEnum.Expiry,
    DeltaScry.sortingEnum.DiffUp,
    DeltaScry.sortingEnum.DiffDown    
}

DeltaScry.allowedSorting[DeltaScry.groupingEnum.DifficultyUp] = {
    DeltaScry.sortingEnum.AlphaAZ,
    DeltaScry.sortingEnum.AlphaZA,
    DeltaScry.sortingEnum.Expiry    
}

DeltaScry.allowedSorting[DeltaScry.groupingEnum.DifficultyDown] = {
    DeltaScry.sortingEnum.AlphaAZ,
    DeltaScry.sortingEnum.AlphaZA,
    DeltaScry.sortingEnum.Expiry    
}

DeltaScry.allowedSorting[DeltaScry.groupingEnum.Zone] = {
    DeltaScry.sortingEnum.AlphaAZ,
    DeltaScry.sortingEnum.AlphaZA,
    DeltaScry.sortingEnum.Expiry,
    DeltaScry.sortingEnum.DiffUp,
    DeltaScry.sortingEnum.DiffDown        
}

-- Sort functions. Controls the order inside the groups. True favours left, false favours right
-- don't put trace in here, there is a sorting testing function below, use DeltaScry.sortingTest
DeltaScry.sortingFunctions = {}

DeltaScry.sortingFunctions[DeltaScry.sortingEnum.AlphaAZ] = function(leftAntiquityData, rightAntiquityData) 
    return ZO_Antiquity.CompareNameTo(leftAntiquityData, rightAntiquityData)
end

DeltaScry.sortingFunctions[DeltaScry.sortingEnum.AlphaZA] = function(leftAntiquityData, rightAntiquityData) 
    return ZO_Antiquity.CompareNameTo(rightAntiquityData, leftAntiquityData)
end

DeltaScry.sortingFunctions[DeltaScry.sortingEnum.Expiry] = function(leftAntiquityData, rightAntiquityData)
    local leftTime = leftAntiquityData:GetLeadTimeRemainingS() or leftAntiquityData.leadExpirationTimeS or 0
    local rightTime = rightAntiquityData:GetLeadTimeRemainingS() or rightAntiquityData.leadExpirationTimeS or 0

    local leftLeadFalse = (not leftAntiquityData.requiresLead or leftTime <= 0)
    local rightLeadFalse = (not rightAntiquityData.requiresLead or rightTime <= 0)

    if leftLeadFalse then
        if rightLeadFalse then
            return ZO_Antiquity.CompareNameTo(leftAntiquityData, rightAntiquityData)
        else
            return false
        end
    elseif rightLeadFalse then
        return true
    end

    return leftTime < rightTime
end

DeltaScry.sortingFunctions[DeltaScry.sortingEnum.DiffUp] = function(leftAntiquityData, rightAntiquityData) 
    if leftAntiquityData:GetQuality() < rightAntiquityData:GetQuality() then
        return true
    elseif leftAntiquityData:GetQuality() > rightAntiquityData:GetQuality() then
        return false
    end
    return ZO_Antiquity.CompareNameTo(leftAntiquityData, rightAntiquityData)
end

DeltaScry.sortingFunctions[DeltaScry.sortingEnum.DiffDown] = function(leftAntiquityData, rightAntiquityData)
    if leftAntiquityData:GetQuality() > rightAntiquityData:GetQuality() then
        return true
    elseif leftAntiquityData:GetQuality() < rightAntiquityData:GetQuality() then
        return false
    end
    return ZO_Antiquity.CompareNameTo(leftAntiquityData, rightAntiquityData)
end

-- Shortcuts for ESO globals
local EM, WM, SM = EVENT_MANAGER, WINDOW_MANAGER, SCENE_MANAGER
local AM = ANTIQUITY_MANAGER
local ADM = ANTIQUITY_DATA_MANAGER 
local AJK = ANTIQUITY_JOURNAL_KEYBOARD
local RM = REWARDS_MANAGER -- to get the type of the lead


-- To enable verbose messaging with /gsydbg
function DeltaScry.ToggleDebug() 
    DeltaScry.isDebug = not DeltaScry.isDebug
    if DeltaScry.isDebug then
        d("DeltaScry: debug messages ON")
    else
        d("DeltaScry: debug messages OFF")
    end

end

--- Writes trace messages to the console
local function trace(fmt, ...)
	if DeltaScry.isDebug then
		d("DeltaScry: " .. string.format(fmt or "", ...))
    end
end

-- walks through the provided table and creates a formatted string to represent it, only used for debugging (returns the string so it can be saved)
local function printTableKeys(tbl) 
    local output = ""

    if type(tbl) ~= "table" then
        output = "Printing non table: " .. type(tbl)
    else
        output = "Keys: \n"
        for k, v in pairs(tbl) do
            local add = "?"
            if type(v) == "table" then
                add = "table"
            else
                add = tostring(v)
            end
            output = output .. k .. " -> " .. add .. "\n"
        end
    end
    trace(output)
    return output
end

-- used to add new antiquity types to a list and count the occurances, we use this for type grouping
function DeltaScry.addOrIncrease(type_array, ant_type) 
    if type_array[ant_type] == nil then
        type_array[ant_type] = 0
    end

    type_array[ant_type] = type_array[ant_type] + 1

    return type_array
end

-- You can use this when adding a new sorting method. 
-- Use /gsyins <name> first, it inspects the antiquities where their respective name starts with your string, e.g. "Stone"
-- From the displayed information you can get the id. 
-- Take two items, add your sort, and this will show you what it did. Check above to see how short functions work.
function DeltaScry.sortingTest(id1, id2, sortFunction) 
    local item1 = ADM.antiquities[id1]
    local fail = false

    if not item1 then
        trace("ID incorrect: " .. id1)
        fail = true
    end
    
    local item2 = ADM.antiquities[id2]
    if not item2 then
        trace("ID incorrect: " .. id2)
        fail = true
    end
    
    if not sortFunction then
        trace("Sort function is invalid")
        fail = true
    end

    if fail then
        return
    end

    trace("Sort " .. item1.name .. " vs " .. item2.name .. ": " .. tostring(sortFunction(item1, item2)))
end

-- debug function to show details about one or more antiquities matching the name, e.g. /dsyins Stone
function DeltaScry.InspectAntiquity(name)
    if not name then
        d("Please provide a name. Only works if Debug is on.")
        return
    end
    for _, antiquityData in pairs (ADM.antiquities) do
        if string.sub(antiquityData.name, 1, string.len(name)) == string.sub(name, 1, string.len(name)) then
            trace("************")
            trace("Inspecting: " .. antiquityData.name)
            printTableKeys(antiquityData)
            trace("************")
        end
    end
end

-- gets the type of the lead from the Reward manager - uses DeltaScry.partName if empty. 
local function getAType(antiquityData)
    return RM:GetRewardContextualTypeString(antiquityData.rewardId) or DeltaScry.partName
end

-- Filter functions

-- should match *everything* that can be displayed
-- Extra filters can be added here
function DeltaScry.minimumFilter(antiquityData)
    return (antiquityData:HasDiscovered() or (antiquityData:MeetsLeadRequirements() and not antiquityData:HasAchievedAllGoals())) and DeltaScry.NotHidden(antiquityData)
end

-- Fallback section for each grouping so that we don't accidentally filter out something important
DeltaScry.everythingElse = {
    sectionHeading = "Everything else", -- TODO: Localise
    filterFunctions = { DeltaScry.minimumFilter }, 
    sortFunction = nil,
    sectionType = ZO_ANTIQUITY_SECTION_TYPE.AVAILABLE, -- something
    list = {}
}

-- returns the fallback block with the sorting function updated to the current selected one
function DeltaScry.getOthersBlock(sortingFunction) 
    local others = DeltaScry.everythingElse
    others.sortFunction = sortingFunction
    return others
end

-- This method collects all the types from the leads. For leads without type it uses DeltaScry.partName 
function DeltaScry.CollectTypes()
    local types = {}

    -- collect all possible types in the antiquity list
    for _, antiquityData in pairs (ADM.antiquities) do
        local rewardContextualTypeString = getAType(antiquityData)
        table.insert(types, rewardContextualTypeString)
    end

    -- sort the types alphabetically
    table.sort(types)

    return types 
end

-- This method collects all the types from the leads. For leads without type it uses DeltaScry.partName 
function DeltaScry.CollectZones()
    local zones = {}
    zones['Names'] = {} -- for alphabetically sorted names
    zones['IDs'] = {} -- for filtering

    -- collect all possible zones in the antiquity list
    for _, antiquityData in pairs (ADM.antiquities) do
        local zoneId = antiquityData:GetZoneId()
        local zoneName = GetZoneNameById(zoneId)
        table.insert(zones['Names'], zoneName)
        zones['IDs'][zoneName] = zoneId
    end

    -- sort the zones alphabetically
    table.sort(zones['Names'])

    return zones 
end

-- retrieves the specified sorting function or the default one
function DeltaScry.getSortingFunction(selectedSort)
    local selectedSortFunction = DeltaScry.sortingFunctions[selectedSort]

    if not selectedSortFunction then 
        selectedSortFunction = ZO_DefaultAntiquitySortComparison
        trace("Sorting function not found for sorting value of " .. selectedSort)
    end

    return selectedSortFunction
end

function DeltaScry.NotHidden(antData) 
    local treasure = DeltaScry.hideTreasure and getAType(antData) == "Treasure" -- TODO: Only if relevant checkbox is checked
    local idHidden = DeltaScry.hiddenIDs[antData:GetId()] ~= nil -- TODO: Think of a way to hide stuff
    local found3 = DeltaScry.hideComplete and antData:GetNumUnlockedLoreEntries() >= 3  -- TODO: Add "Found 3" checkbox and hiding

    return not (treasure or idHidden or found3)
end


function DeltaScry.IsInProgress(antData)
    return ZO_Antiquity.IsInProgress(antData) and DeltaScry.NotHidden(antData)
end


function DeltaScry.MeetsAllScryingRequirements(antData)
    return ZO_Antiquity.MeetsAllScryingRequirements(antData) and DeltaScry.NotHidden(antData)
end


function DeltaScry.RequiresLead(antiquityData)
    return DeltaScry.NotHidden(antiquityData) and antiquityData:IsInCurrentPlayerZone() and antiquityData:HasDiscovered() and not antiquityData:MeetsLeadRequirements() and (antiquityData:IsRepeatable() or not antiquityData:HasRecovered())
end

-- defines the groups for Has Lead, this is actually the original grouping with updated sorting
function DeltaScry.createHasLeadAntiquityDisplayData(selectedGroup, selectedSort)
    local selectedSortFunction = DeltaScry.getSortingFunction(selectedSort)

    local antiquitySectionData =
    {
        {
            sectionHeading = GetString(SI_ANTIQUITY_SUBHEADING_IN_PROGRESS),
            filterFunctions = { DeltaScry.IsInProgress },
            sortFunction = selectedSortFunction,
            sectionType = ZO_ANTIQUITY_SECTION_TYPE.IN_PROGRESS,
            list = {}
        },
        {
            sectionHeading = GetString(SI_ANTIQUITY_SUBHEADING_AVAILABLE),
            filterFunctions = { DeltaScry.MeetsAllScryingRequirements },
            sortFunction = selectedSortFunction,
            sectionType = ZO_ANTIQUITY_SECTION_TYPE.AVAILABLE,
            list = {}
        },
        {
            sectionHeading = GetString(SI_ANTIQUITY_SUBHEADING_REQUIRES_LEAD),
            filterFunctions =
            {
                DeltaScry.RequiresLead
            },
            sortFunction = selectedSortFunction,
            sectionType = ZO_ANTIQUITY_SECTION_TYPE.REQUIRES_LEAD,
            list = {}
        },
    }


    for antiquityDifficulty = 1, ANTIQUITY_DIFFICULTY_MAX_VALUE do
        local skillName, requiredRank, maximumRank = ZO_GetAntiquityScryingPassiveSkillInfo(antiquityDifficulty)
        local antiquitySection =
        {
            sectionHeading = zo_strformat(SI_ANTIQUITY_SUBHEADING_REQUIRES_SKILL, skillName, requiredRank, maximumRank),
            filterFunctions =
            {
                function(antiquityData)
                    local isMatch = antiquityData:IsInCurrentPlayerZone() and antiquityData:HasDiscovered() and not antiquityData:MeetsScryingSkillRequirements()
                    return DeltaScry.NotHidden(antiquityData) and isMatch and antiquityData:GetDifficulty() == antiquityDifficulty
                end,
            },
            sortFunction = selectedSortFunction,
            sectionType = ZO_ANTIQUITY_SECTION_TYPE.REQUIRES_SKILL,
            list = {}
        }
        table.insert(antiquitySectionData, antiquitySection)
    end

    local allElse = {
        sectionHeading = GetString(SI_ANTIQUITY_SUBHEADING_ACTIVE_LEADS),
        filterFunctions =
        {
            DeltaScry.minimumFilter
        },
        sortFunction = selectedSortFunction,
        sectionType = ZO_ANTIQUITY_SECTION_TYPE.ACTIVE_LEAD,
        list = {}
    }
    table.insert(antiquitySectionData, allElse)

    return antiquitySectionData
end

-- Collects the types, set them as groups + add the sorting
function DeltaScry.createTypeAntiquityDisplayData(selectedGroup, selectedSort)
    local selectedSortFunction = DeltaScry.getSortingFunction(selectedSort)

    local types = DeltaScry.CollectTypes()
    local antiquitySectionData = {}

    for i, type in ipairs(types) do
        local heading = {
            sectionHeading = type,
            filterFunctions = { function(antiquityData) return DeltaScry.NotHidden(antiquityData) and getAType(antiquityData) == type end }, 
            sortFunction = selectedSortFunction,
            sectionType = ZO_ANTIQUITY_SECTION_TYPE.AVAILABLE, -- the type doesn't make sense here
            list = {}
        }
        table.insert(antiquitySectionData, heading)        
    end

    table.insert(antiquitySectionData, DeltaScry.getOthersBlock(selectedSortFunction) ) -- fallback for anything not added above, should be empty

    return antiquitySectionData
end

-- Difficulties from green to orange + custom sorting
function DeltaScry.createDiffUpAntiquityDisplayData(selectedGroup, selectedSort)
    local selectedSortFunction = DeltaScry.getSortingFunction(selectedSort)
    local antiquitySectionData = {}

    --for ndx, name in ipairs(DeltaScry.difficultyNames) do
    for antiquityDifficulty = 1, ANTIQUITY_DIFFICULTY_MAX_VALUE do    
        local heading = {
            sectionHeading = DeltaScry.difficultyNames[antiquityDifficulty],
            filterFunctions = { function(antiquityData) return DeltaScry.NotHidden(antiquityData) and antiquityData:GetQuality() == antiquityDifficulty end },
            sortFunction = selectedSortFunction,
            sectionType = ZO_ANTIQUITY_SECTION_TYPE.REQUIRES_SKILL, 
            list = {}
        }
        table.insert(antiquitySectionData, heading)               
    end

    table.insert(antiquitySectionData, DeltaScry.getOthersBlock(selectedSortFunction) ) -- fallback for anything not added above, should be empty

    return antiquitySectionData
end


-- Difficulties from orange to green + custom sorting
function DeltaScry.createDiffDownAntiquityDisplayData(selectedGroup, selectedSort)
    local selectedSortFunction = DeltaScry.getSortingFunction(selectedSort)
    local antiquitySectionData = {}

    for antiquityDifficulty = 1, ANTIQUITY_DIFFICULTY_MAX_VALUE do    
        local heading = {
            sectionHeading = DeltaScry.difficultyNames[antiquityDifficulty],
            filterFunctions = { function(antiquityData) return DeltaScry.NotHidden(antiquityData) and antiquityData:GetQuality() == antiquityDifficulty end },
            sortFunction = selectedSortFunction,
            sectionType = ZO_ANTIQUITY_SECTION_TYPE.REQUIRES_SKILL, 
            list = {}
        }
        table.insert(antiquitySectionData, 1, heading)               
    end

    table.insert(antiquitySectionData, DeltaScry.getOthersBlock(selectedSortFunction) ) -- fallback for anything not added above, should be empty

    return antiquitySectionData
end


-- Groups are zones
function DeltaScry.createZoneAntiquityDisplayData(selectedGroup, selectedSort)
    local selectedSortFunction = DeltaScry.getSortingFunction(selectedSort)
    local antiquitySectionData = {}
    
    local zones = DeltaScry.CollectZones()

    for _, name in ipairs(zones['Names']) do
        local zoneID = zones['IDs'][name]
        local heading = {
            sectionHeading = name,
            filterFunctions = { function(antiquityData) return DeltaScry.NotHidden(antiquityData) and antiquityData:GetZoneId() == zoneID end },
            sortFunction = selectedSortFunction,
            sectionType = ZO_ANTIQUITY_SECTION_TYPE.AVAILABLE, 
            list = {}
        }
        table.insert(antiquitySectionData, heading)             
    end

    table.insert(antiquitySectionData, DeltaScry.getOthersBlock(selectedSortFunction) ) -- fallback for anything not added above, should be empty

    return antiquitySectionData
end


-- Here we define which function should be used for which group selection. 
-- These could be local functions, but for testing purposes and clarity I added them as standalone
DeltaScry.antiquityDataFunctions = {}

DeltaScry.antiquityDataFunctions[DeltaScry.groupingEnum.Original] = function(a, b) d("You messed up") end -- this should never be called, if it is, you messed something up.
DeltaScry.antiquityDataFunctions[DeltaScry.groupingEnum.HasLead] = DeltaScry.createHasLeadAntiquityDisplayData
DeltaScry.antiquityDataFunctions[DeltaScry.groupingEnum.Type] = DeltaScry.createTypeAntiquityDisplayData
DeltaScry.antiquityDataFunctions[DeltaScry.groupingEnum.DifficultyUp] = DeltaScry.createDiffUpAntiquityDisplayData
DeltaScry.antiquityDataFunctions[DeltaScry.groupingEnum.DifficultyDown] = DeltaScry.createDiffDownAntiquityDisplayData
DeltaScry.antiquityDataFunctions[DeltaScry.groupingEnum.Zone] = DeltaScry.createZoneAntiquityDisplayData


-- locates the relevant function for creating AntiquityDisplayData, and returns the outcome is the function is valid
function DeltaScry.createAntiquityDisplayData(selectedGroup, selectedSort)
    local adf = DeltaScry.antiquityDataFunctions[selectedGroup]

    if not adf then
        trace("Function invalid for " .. DeltaScry.groupNames[selectedGroup])
        return nil
    end

    return adf(selectedGroup, selectedSort)
end


-- sets the AntiquityData display according to the current settings
function DeltaScry.setADDisplay(group, sort)
    if group == DeltaScry.groupingEnum.Original then
        AM.antiquitySectionData = nil
    else
        local antiquitySectionData = DeltaScry.createAntiquityDisplayData(group, sort)
        AM.antiquitySectionData = antiquitySectionData
    end
    
    if AJK.categoryTree then -- to handle the first selection that happens before the journal is visible
        AJK:RefreshVisibleCategoryFilter()
    end
end

function DeltaScry.sortComboSelection(_, entryText, entry)
    DeltaScry.sorting = entry.value
    if DeltaScry.savedVariables then
        DeltaScry.savedVariables.Sort = entry.value
    end
    DeltaScry.setADDisplay(entry.group, entry.value)
end

-- Populates the sort dropdown based on the selected group
function DeltaScry.SetupSortCombo(selectedGroup)
    local combo = DeltaScry.sortComboBox
    if not combo then return end

    combo:ClearItems()

    local allowedSorts = DeltaScry.allowedSorting[selectedGroup] or DeltaScry.allowedSorting[DeltaScry.Default.Group]
    local savedSort = (DeltaScry.savedVariables and DeltaScry.savedVariables.Sort) or DeltaScry.sorting or DeltaScry.Default.Sort
    local defaultEntry = nil

    for _, sortValue in ipairs(allowedSorts) do
        local name = DeltaScry.sortNames[sortValue]
        local sortEntry = combo:CreateItemEntry(name, DeltaScry.sortComboSelection)
        sortEntry.value = sortValue
        sortEntry.group = selectedGroup
        combo:AddItem(sortEntry, ZO_COMBOBOX_SUPRESS_UPDATE)

        if sortValue == savedSort or not defaultEntry then
            defaultEntry = sortEntry
        end
    end

    combo:UpdateItems()
    if defaultEntry then
        DeltaScry.sorting = defaultEntry.value
        combo:SelectItem(defaultEntry, false)
    end
end

-- Called when an item is selected in the group combo - this doesn't check if we are re-selecting it, may be needed
function DeltaScry.groupComboSelection(_, entryText, entry) 
    trace("Selection in Group: " .. entryText)
    DeltaScry.grouping = entry.value
    if DeltaScry.savedVariables then
        DeltaScry.savedVariables.Group = entry.value
    end
    DeltaScry.SetupSortCombo(entry.value)
end

-- Handles the checkbox event for "Hide Complete"
function DeltaScry.HideCompleteHandler(button, checked)
    trace("Complete Button Checked: " .. tostring(checked))
    DeltaScry.hideComplete = checked
    if DeltaScry.savedVariables then
        DeltaScry.savedVariables.Complete = checked
    end
    DeltaScry.setADDisplay(DeltaScry.grouping, DeltaScry.sorting)
end

-- Handles the checkbox event for Hide Treasure
function DeltaScry.HideTreasureHandler(button, checked)
    trace("Treasure Button Checked: " .. tostring(checked))
    DeltaScry.hideTreasure = checked
    if DeltaScry.savedVariables then
        DeltaScry.savedVariables.Treasure = checked
    end
    DeltaScry.setADDisplay(DeltaScry.grouping, DeltaScry.sorting)
end

-- creates the combo boxes and populates the group one - sorting is populated based on the group combo selection
function DeltaScry.SetupControls(control)
    trace("Setup group combo")
    DeltaScry.control = control
    DeltaScry.topLevelWindow = control -- Ensures DeltaScry.topLevelWindow is always set

    local comboBoxControl = control:GetNamedChild("GroupDropdown")
    DeltaScry.groupComboBox = ZO_ComboBox_ObjectFromContainer(comboBoxControl)
    DeltaScry.groupComboBox:SetSortsItems(false)
    DeltaScry.groupComboBox:SetSpacing(8)

    local sortComboControl = control:GetNamedChild("SortDropdown")
    DeltaScry.sortComboBox = ZO_ComboBox_ObjectFromContainer(sortComboControl)
    DeltaScry.sortComboBox:SetSortsItems(false)
    DeltaScry.sortComboBox:SetSpacing(8)

    local hideTreasureCB = control:GetNamedChild("HideTreasure")
    local hideCompleteCB = control:GetNamedChild("HideComplete")
    ZO_CheckButton_SetToggleFunction(hideTreasureCB, DeltaScry.HideTreasureHandler)
    ZO_CheckButton_SetToggleFunction(hideCompleteCB, DeltaScry.HideCompleteHandler)

    -- Restore saved group (fall back to DeltaScry.grouping / DeltaScry.Default.Group)
    local savedGroup = (DeltaScry.savedVariables and DeltaScry.savedVariables.Group) or DeltaScry.grouping or DeltaScry.Default.Group
    DeltaScry.grouping = savedGroup
    -- Restore saved checkbox states (both internal flags and visual checkmarks)
    local savedTreasure = (DeltaScry.savedVariables and DeltaScry.savedVariables.Treasure) or false
    local savedComplete = (DeltaScry.savedVariables and DeltaScry.savedVariables.Complete) or false
    DeltaScry.hideTreasure = savedTreasure
    DeltaScry.hideComplete = savedComplete
    ZO_CheckButton_SetCheckState(hideTreasureCB, savedTreasure)
    ZO_CheckButton_SetCheckState(hideCompleteCB, savedComplete)

    local combo = DeltaScry.groupComboBox
    local defaultEntry = nil

    for _, value in pairs(DeltaScry.groupOrder) do
        local name = DeltaScry.groupNames[value]
        local groupEntry = combo:CreateItemEntry(name, DeltaScry.groupComboSelection)  
        groupEntry.value = value
        combo:AddItem(groupEntry, ZO_COMBOBOX_SUPRESS_UPDATE)
        if value == savedGroup then
            trace("* Saved/Default group entry found: " .. (name or "nil"))
            defaultEntry = groupEntry
        end
    end

    combo:UpdateItems()
    if defaultEntry then
        DeltaScry.selectedGroup = defaultEntry.value
        combo:SelectItem(defaultEntry, true)
        DeltaScry.SetupSortCombo(savedGroup)
    end

    -- Apply saved lock state on startup
    DeltaScry.UpdateLockState()
end    

function DeltaScry.SaveLoc()
    DeltaScry.savedVariables.OffsetX = DeltaScry.topLevelWindow:GetLeft()
    DeltaScry.savedVariables.OffsetY = DeltaScry.topLevelWindow:GetTop()
end

function DeltaScry.ShowLockTooltip(control)
    InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -2)
    local text = (DeltaScry.savedVariables and DeltaScry.savedVariables.Locked) and "Unlock Window" or "Lock Window"
    SetTooltipText(InformationTooltip, text)
end

function DeltaScry.UpdateLockState()
    local isLocked = DeltaScry.savedVariables and DeltaScry.savedVariables.Locked or false
    local window = DeltaScry.topLevelWindow
    if not window then return end

    local btn = window:GetNamedChild("LockButton")
    window:SetMovable(not isLocked)

    if btn then
        if isLocked then
            btn:SetNormalTexture("EsoUI/Art/Miscellaneous/locked_up.dds")
            btn:SetPressedTexture("EsoUI/Art/Miscellaneous/locked_down.dds")
            btn:SetMouseOverTexture("EsoUI/Art/Miscellaneous/locked_over.dds")
        else
            btn:SetNormalTexture("EsoUI/Art/Miscellaneous/unlocked_up.dds")
            btn:SetPressedTexture("EsoUI/Art/Miscellaneous/unlocked_down.dds")
            btn:SetMouseOverTexture("EsoUI/Art/Miscellaneous/unlocked_over.dds")
        end
    end
end

function DeltaScry.ToggleLock()
    if not DeltaScry.savedVariables then return end
    DeltaScry.savedVariables.Locked = not DeltaScry.savedVariables.Locked
    DeltaScry.UpdateLockState()

    local btn = DeltaScry.topLevelWindow and DeltaScry.topLevelWindow:GetNamedChild("LockButton")
    if btn then
        ClearTooltip(InformationTooltip)
        InitializeTooltip(InformationTooltip, btn, BOTTOM, 0, -2)
        SetTooltipText(InformationTooltip, DeltaScry.savedVariables.Locked and "Unlock Window" or "Lock Window")
    end
end

-- Create the window, populate the dropdowns and attach handlers 
function DeltaScry.InitUI()
    trace("UI Init")
    local cParent = WM:GetControlByName("ZO_AntiquityJournal_Keyboard_TopLevelContents")

    -- Add ChangeFilterDialogue
    DeltaScry.topLevelWindow = WINDOW_MANAGER:CreateControlFromVirtual("GammScry", cParent, "GSYHangingWindow") 
    DeltaScry.topLevelWindow:ClearAnchors()
    DeltaScry.topLevelWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, DeltaScry.savedVariables.OffsetX, DeltaScry.savedVariables.OffsetY)
    DeltaScry.topLevelWindow:SetHidden(false) 
    
    trace("* Added Hanging Window")

    DeltaScry.SetupControls(DeltaScry.topLevelWindow)
end

-- Attach a handler to new antiquities, create slash command, schedule UI creation
function DeltaScry.Initialize()
    DeltaScry.savedVariables = ZO_SavedVars:NewAccountWide("DeltaScryVars", DeltaScry.variableVersion, nil, DeltaScry.Default, GetWorldName())
   
    local function OnAntiquityLeadAcquired(event, antiquityId)
        local antiquityData = ADM:GetAntiquityData(antiquityId)

        local colorDef = GetAntiquityQualityColor(antiquityData:GetQuality())
        local name = colorDef:Colorize(antiquityData:GetName())

        d("|cFFAA33DeltaScry - new lead:|r ["..name.."]") -- TODO: make this clickable?
    end
    
    SLASH_COMMANDS["/bsydbg"] = BetaScry.ToggleDebug
    SLASH_COMMANDS["/gsydbg"] = DeltaScry.ToggleDebug
    SLASH_COMMANDS["/gsyins"] = DeltaScry.InspectAntiquity
    
    EM:RegisterForEvent("DeltaScry", EVENT_ANTIQUITY_LEAD_ACQUIRED, OnAntiquityLeadAcquired)

    BetaScry.ZO_SortFunction = ZO_DefaultAntiquitySortComparison

    -- TODO: Add save & restore for selected group & sort

    -- initialize toggle button
    zo_callLater(BetaScry.InitButton, 900)
    BetaScry.init = true

    zo_callLater(DeltaScry.InitUI, 900)
    DeltaScry.init = true
end

-- Standard addon launch function
function DeltaScry.OnAddOnLoaded(event, addonName)
    if addonName ~= DeltaScry.name then return end

    EM:UnregisterForEvent('DeltaScry_LOADED', EVENT_ADD_ON_LOADED)
  
    DeltaScry.Initialize()
end

EM:RegisterForEvent('DeltaScry_LOADED', EVENT_ADD_ON_LOADED, DeltaScry.OnAddOnLoaded)
