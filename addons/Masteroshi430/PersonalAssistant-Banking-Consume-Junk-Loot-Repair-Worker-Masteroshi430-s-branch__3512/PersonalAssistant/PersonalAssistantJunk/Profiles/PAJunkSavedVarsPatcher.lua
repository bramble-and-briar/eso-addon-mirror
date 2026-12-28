-- Local instances of Global tables --
local PA = PersonalAssistant
local PAC = PA.Constants
local PAHF = PA.HelperFunctions

-- ---------------------------------------------------------------------------------------------------------------------

local function _updateSavedVarsVersion(savedVarsVersion)
    local PAJSavedVars = PA.SavedVars.Junk
    if tonumber(PAJSavedVars.savedVarsVersion) < savedVarsVersion then
        PAHF.debuglnAuthor(table.concat({ PAC.COLORED_TEXTS.PA, " - Patched PAJunk from [", tostring(PAJSavedVars.savedVarsVersion), "] to [", tostring(savedVarsVersion), "]"}))
        PAJSavedVars.savedVarsVersion = savedVarsVersion
    end
end

local function _getIsPatchNeededInfo(savedVarsVersion)
    local PAJSavedVars = PA.SavedVars.Junk
    local currentVersion = tonumber(PAJSavedVars.savedVarsVersion) or PAC.ADDON.VERSION_ADDON
    return savedVarsVersion, (currentVersion < savedVarsVersion)
end

local function _setLocalProfileCounter(PASavedVars)
    local profileCounter = PASavedVars.General.profileCounter
    if type(profileCounter) ~= 'number' then
        -- counter missing: keep the 10 default profiles if some already exist
        profileCounter = PASavedVars.Junk[1] and 10 or 0
    end
    PASavedVars.Junk.profileCounter = profileCounter
end

-- ---------------------------------------------------------------------------------------------------------------------

-- old settings are only converted when they exist, so a missing one never turns an option on
local function _migrateStolenTable(stolen, oldKey, newKey)
    local oldTable = stolen[oldKey]
    if oldTable ~= nil and oldTable.action ~= nil then
        stolen[newKey] = (oldTable.action ~= PAC.ITEM_ACTION.NOTHING)
    end
    stolen[oldKey] = nil
end

local function _migrateStolenAction(stolen, oldKey, newKey)
    if stolen[oldKey] ~= nil then
        stolen[newKey] = (stolen[oldKey] ~= PAC.ITEM_ACTION.NOTHING)
        stolen[oldKey] = nil
    end
end

local function _applyPatch_2_5_11(savedVarsVersion, isPatchingNeeded)
    if isPatchingNeeded then
        local PASavedVars = PA.SavedVars
        -- copy the profileCounter value
        _setLocalProfileCounter(PASavedVars)
        -- then loop through all profiles and copy the profileName
        for profileNo = 1, PASavedVars.Junk.profileCounter do
            if PA.HelperFunctions.istable(PASavedVars.Junk[profileNo]) then
                local profile = PASavedVars.Junk[profileNo]
                -- 1) Copy profile name
                if PA.HelperFunctions.istable(PASavedVars.General[profileNo]) then
                    profile.name = PASavedVars.General[profileNo].name
                end
                -- 2) Migrate 'destroyWorthlessJunk' to 'destroyJunk'
                local autoDestroy = profile.AutoDestroy
                if autoDestroy and autoDestroy.destroyWorthlessJunk ~= nil then
                    autoDestroy.destroyJunk = autoDestroy.destroyWorthlessJunk
                    autoDestroy.destroyWorthlessJunk = nil
                end
                -- 3) Migrate Stolen section
                local stolen = profile.Stolen
                if stolen then
                    _migrateStolenTable(stolen, "Weapons", "weapons")
                    _migrateStolenTable(stolen, "Armor", "apparels")
                    _migrateStolenTable(stolen, "Jewelry", "jewelries")
                    _migrateStolenAction(stolen, "trashAction", "trash")
                    _migrateStolenAction(stolen, "styleMaterialAction", "styleMaterials")
                    _migrateStolenAction(stolen, "traitItemAction", "traitItems")
                    _migrateStolenAction(stolen, "lureAction", "lures")
                    _migrateStolenAction(stolen, "ingredientAction", "ingredients")
                    _migrateStolenAction(stolen, "foodAction", "food")
                    _migrateStolenAction(stolen, "drinkAction", "drinks")
                    _migrateStolenAction(stolen, "solventAction", "solvents")
                    _migrateStolenAction(stolen, "treasureAction", "treasures")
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
PA.SavedVarsPatcher.applyPAJunkPatchIfNeeded = applyPatchIfNeeded