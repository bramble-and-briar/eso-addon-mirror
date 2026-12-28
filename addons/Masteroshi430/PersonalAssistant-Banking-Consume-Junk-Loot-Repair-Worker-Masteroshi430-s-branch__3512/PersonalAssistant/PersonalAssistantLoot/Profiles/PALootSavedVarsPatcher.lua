-- Local instances of Global tables --
local PA = PersonalAssistant
local PAC = PA.Constants
local PAHF = PA.HelperFunctions

-- ---------------------------------------------------------------------------------------------------------------------

local function _updateSavedVarsVersion(savedVarsVersion)
    local PALSavedVars = PA.SavedVars.Loot
    if tonumber(PALSavedVars.savedVarsVersion) < savedVarsVersion then
        PAHF.debuglnAuthor(table.concat({ PAC.COLORED_TEXTS.PA, " - Patched PALoot from [", tostring(PALSavedVars.savedVarsVersion), "] to [", tostring(savedVarsVersion), "]"}))
        PALSavedVars.savedVarsVersion = savedVarsVersion
    end
end

local function _getIsPatchNeededInfo(savedVarsVersion)
    local PALSavedVars = PA.SavedVars.Loot
    local currentVersion = tonumber(PALSavedVars.savedVarsVersion) or PAC.ADDON.VERSION_ADDON
    return savedVarsVersion, (currentVersion < savedVarsVersion)
end

local function _setLocalProfileCounter(PASavedVars)
    local profileCounter = PASavedVars.General.profileCounter
    if type(profileCounter) ~= 'number' then
        -- counter missing: keep the 10 default profiles if some already exist
        profileCounter = PASavedVars.Loot[1] and 10 or 0
    end
    PASavedVars.Loot.profileCounter = profileCounter
end


-- ---------------------------------------------------------------------------------------------------------------------

local function _applyPatch_2_5_11(savedVarsVersion, isPatchingNeeded)
    if isPatchingNeeded then
        local PASavedVars = PA.SavedVars
        -- copy the profileCounter value
        _setLocalProfileCounter(PASavedVars)
        -- then loop through all profiles
        for profileNo = 1, PASavedVars.Loot.profileCounter do
            if PA.HelperFunctions.istable(PASavedVars.Loot[profileNo]) then
                -- 1) copy the profileName
                if PA.HelperFunctions.istable(PASavedVars.General[profileNo]) then
                    PASavedVars.Loot[profileNo].name = PASavedVars.General[profileNo].name
                end
                local itemIcons = PASavedVars.Loot[profileNo].ItemIcons
                if itemIcons then
                    -- 2 ) delete the iconPositionGrid
                    itemIcons.iconPositionGrid = nil
                    -- 3) make sure iconXOffsetGrid and iconYOffsetGrid have valid values by resetting to default
                    itemIcons.iconXOffsetGrid = PA.MenuDefaults.PALoot.ItemIcons.iconXOffsetGrid
                    itemIcons.iconYOffsetGrid = PA.MenuDefaults.PALoot.ItemIcons.iconYOffsetGrid
                    -- 4) rename "iconSizeRow" to "iconSizeList", only if the old value exists
                    if itemIcons.iconSizeRow ~= nil then
                        itemIcons.iconSizeList = itemIcons.iconSizeRow
                        itemIcons.iconSizeRow = nil
                    end
                end
            end
        end
        _updateSavedVarsVersion(savedVarsVersion)
    end
end

-- local function _applyPatch_x_x_x(savedVarsVersion, isPatchingNeeded)

-- ---------------------------------------------------------------------------------------------------------------------

local function applyPatchIfNeeded()
    -- Patch 2.5.11     April 23, 2021
    _applyPatch_2_5_11(_getIsPatchNeededInfo(020511))
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Export
PA.SavedVarsPatcher.applyPALootPatchIfNeeded = applyPatchIfNeeded