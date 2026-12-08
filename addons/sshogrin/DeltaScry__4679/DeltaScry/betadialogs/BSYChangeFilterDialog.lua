--[[

Dialog to change filter settings

--]]

-- These are needed for the type filter - there is no existing type enum
local ADM = ANTIQUITY_DATA_MANAGER 
local RM = REWARDS_MANAGER

BetaScry = BetaScry or {}
BetaScry.ChangeFilterDialog = BetaScry.ChangeFilterDialog or {}

BetaScry.ChangeFilterDialog.minimumQuality = 1
BetaScry.ChangeFilterDialog.maximumQuality = 4
BetaScry.ChangeFilterDialog.no_type = "--"
BetaScry.ChangeFilterDialog.atype = nil

function BetaScry.ChangeFilterDialog:Commit(control)

    local ctrlContent = GetControl(control, "Content")

    local function getCheckState(name)
        local check = GetControl(ctrlContent, name)
        return ZO_CheckButton_IsChecked(check)
    end

    local scryFilter = BetaScry.scryFilter

    scryFilter.showRequiresLead = getCheckState("ShowBasicLeadsCheck")
    scryFilter.showInProgress = getCheckState("ShowAllZonesCheck")
    scryFilter.minimumQuality = BetaScry.ChangeFilterDialog.minimumQuality
    scryFilter.maximumQuality = BetaScry.ChangeFilterDialog.maximumQuality
    scryFilter.atype = BetaScry.ChangeFilterDialog.atype
        
    BetaScry.ApplyFilter()
end

function BetaScry.ChangeFilterDialog:Setup(control)
    local ctrlContent = GetControl(control, "Content")

    local function setCheckState(name, checked)
        local check = GetControl(ctrlContent, name)
    
        if (checked) then
            ZO_CheckButton_SetChecked(check)
        else
            ZO_CheckButton_SetUnchecked(check)
        end    
    end

    local scryFilter = BetaScry.scryFilter

    setCheckState("ShowBasicLeadsCheck", scryFilter.showRequiresLead)
    setCheckState("ShowAllZonesCheck", scryFilter.showInProgress)

    local comboMinQuality = ZO_ComboBox_ObjectFromContainer(ctrlContent:GetNamedChild("MinQualityDropdown"))
    BetaScry.ChangeFilterDialog.SetupMinQualityCombo(comboMinQuality, scryFilter.minimumQuality, false)

    local comboMaxQuality = ZO_ComboBox_ObjectFromContainer(ctrlContent:GetNamedChild("MaxQualityDropdown"))
    BetaScry.ChangeFilterDialog.SetupMinQualityCombo(comboMaxQuality, scryFilter.maximumQuality, true)

    local comboType = ZO_ComboBox_ObjectFromContainer(ctrlContent:GetNamedChild("TypeDropdown"))
    BetaScry.ChangeFilterDialog.SetupTypeCombo(comboType, scryFilter.atype)
end

function BetaScry.ChangeFilterDialog.SetupMinQualityCombo(dropdown, value, switchMinMax)
    local QUALITY_NAMES = {
        [0]={"Trash/Grey"},
        [1]={"Normal/Green"},
        [2]={"Fine/Blue"},
        [3]={"Superior/Purple"},
        [4]={"Epic/Gold"},
        [5]={"Legendary/Orange"},
        [6]={"Mythic"}
    }

    dropdown:ClearItems()
    dropdown:SetSortsItems(false)

    if not switchMinMax then 
        BetaScry.ChangeFilterDialog.minimumQuality = value
    else 
        BetaScry.ChangeFilterDialog.maximumQuality = value
    end

    local function OnMinQualityEntrySelected(_, _, entry)
        BetaScry.ChangeFilterDialog.minimumQuality = entry.minQuality
    end

    local function OnMaxQualityEntrySelected(_, _, entry)
        BetaScry.ChangeFilterDialog.maximumQuality = entry.maxQuality
    end

    local defaultEntry

    -- Add quality items
    for qualityId = 0, 5 do

        local colorDef = GetAntiquityQualityColor(qualityId)
        local name = colorDef:Colorize(unpack(QUALITY_NAMES[qualityId]))

        local entry

        if not switchMinMax then
            entry = ZO_ComboBox:CreateItemEntry(name, OnMinQualityEntrySelected)
            entry.minQuality = qualityId
        else 
            entry = ZO_ComboBox:CreateItemEntry(name, OnMaxQualityEntrySelected)
            entry.maxQuality = qualityId
        end

        dropdown:AddItem(entry, ZO_COMBOBOX_SUPRESS_UPDATE)

        if value == qualityId then
            defaultEntry = entry
        end
    end

    dropdown:UpdateItems()
    dropdown:SelectItem(defaultEntry)
end

-- This method collects all the types from the leads, and loads it into the treasure type dropdown. For leads without type it uses 'Part' - this is problematic with localisation
-- "Part" *must* match with the one in the addon lua file.
-- added by Latetide
function BetaScry.ChangeFilterDialog.SetupTypeCombo(dropdown, typeValue)
    dropdown:ClearItems()
    dropdown:SetSortsItems(true)

    local types = {}

    local function OnTypeEntrySelected(_, _, entry)
        BetaScry.ChangeFilterDialog.atype = entry.atype
    end

    local function addOrIncrease(type_array, ant_type) 
        if type_array[ant_type] == nil then
            type_array[ant_type] = 0
        end
    
        type_array[ant_type] = type_array[ant_type] + 1
    
        return type_array
    end

    local entry = ZO_ComboBox:CreateItemEntry(BetaScry.ChangeFilterDialog.no_type, OnTypeEntrySelected)
    entry.atype = nil
    local defaultEntry = entry
    
    dropdown:AddItem(entry, ZO_COMBOBOX_SUPRESS_UPDATE)

    for _, antiquityData in pairs(ADM.antiquities) do
        local rewardContextualTypeString = RM:GetRewardContextualTypeString(antiquityData.rewardId) or "Part" -- unsure how to localise this
        types = addOrIncrease(types, rewardContextualTypeString)
    end

    for name, _ in pairs(types) do
        entry = ZO_ComboBox:CreateItemEntry(name, OnTypeEntrySelected)
        entry.atype = name
        
        if name == typeValue then
            defaultEntry = entry
        end
        dropdown:AddItem(entry, ZO_COMBOBOX_SUPRESS_UPDATE)
    end

    dropdown:UpdateItems()
    dropdown:SelectItem(defaultEntry)
end

function BetaScry.ChangeFilterDialog.Initialize()
    local control = BSYChangeFilterDialog

    ZO_Dialogs_RegisterCustomDialog("BSY_CHANGE_FILTER_DIALOG", {
        customControl = control,
        title = { text = "Scryables Filter Properties" },
        setup = function(self) BetaScry.ChangeFilterDialog:Setup(control) end,
        buttons =
        {
            {
                control = GetControl(control, "Accept"),
                text = SI_DIALOG_ACCEPT,
                keybind = "DIALOG_PRIMARY",
                callback = function(dialog)
                    BetaScry.ChangeFilterDialog:Commit(control)
                end,
            },  
            {
                control = GetControl(control, "Cancel"),
                text = SI_DIALOG_CANCEL,
                keybind = "DIALOG_NEGATIVE",
                callback = function(dialog)
                end,
            },
        },
    })
end

BetaScry.ChangeFilterDialog.Initialize()
