--- @class (partial) FancyActionBar
local FancyActionBar = FancyActionBar
local LAM = LibAddonMenu2
local LMP = LibMediaProvider
local EM = GetEventManager()
local WM = GetWindowManager()
local GetAbilityDuration = FancyActionBar.GetAbilityDuration
local SV = ...
local CV = ...
local ACTION_BAR = GetControl("ZO_ActionBar1")
local MIN_INDEX = 3          -- first ability index
local MAX_INDEX = 7          -- last ability index
local ULT_INDEX = 8          -- MAX_INDEX + 1
local QS_INDEX = 9           -- ULT_INDEX + 1
local SLOT_INDEX_OFFSET = 20 -- offset for backbar abilities indices
local COMPANION_INDEX_OFFSET = 30
local inMenu = false
local settingsPageCreated = false
local unlocked = false
local ultDisplayTime = 0
local qsDisplayTime = 0
local FAB_FRAME = "/JHUI/FAB/texture/abilityframe64_up.dds"
local FAB_MARKER = "/JHUI/FAB/texture/redarrow.dds"
local FAB_BG = "/JHUI/FAB/texture/button_bg.dds"
local FAB_Fonts =
{
    ["ProseAntique"] = "$(ANTIQUE_FONT)",
    ["Consolas"] = "/EsoUI/Common/Fonts/consola.slug",
    ["Futura Condensed"] = "$(GAMEPAD_MEDIUM_FONT)",
    ["Futura Condensed Bold"] = "$(GAMEPAD_BOLD_FONT)",
    ["Futura Condensed Light"] = "$(GAMEPAD_LIGHT_FONT)",
    ["Skyrim Handwritten"] = "$(HANDWRITTEN_FONT)",
    ["Trajan Pro"] = "$(STONE_TABLET_FONT)",
    ["Univers 55"] = "$(CHAT_FONT)",
    ["Univers 57"] = "$(MEDIUM_FONT)",
    ["Univers 67"] = "$(BOLD_FONT)",
}
local decimalOptions =
{
    ["Always"] = true,
    ["Expire"] = true,
    ["Never"] = false,
}
local ultModeOptions =
{
    ["Current"] = 1,
    ["Current / Cost (dynamic)"] = 2,
    ["Current / Cost (static)"] = 3,
}
local skillToEditID = "0"
local skillToEditName = ""
local effectToTrackID = 0
local effectToTrackName = ""
local skillEditType = -1
local skillEditChoice = ""
local skillEditTypes =
{
    [-1] = "",
    [0] = "Disable",
    [1] = "Reset",
    [2] = "New ID",
}
local skillEditValues =
{
    [""] = -1,
    ["Disable"] = 0,
    ["Reset"] = 1,
    ["New ID"] = 2,
}
local changedSkillIds = {}
local changedSkillStrings = {}
local selectedChangedSkill = 0
local effectWidgetAbilityId = 0
local effectWidgetAbilityName = ""
local effectWidgetScale = 1
local effectWidgetActiveAlphaDefault = FancyActionBar.defaultSettings.effectWidgetActiveAlphaDefault
local effectWidgetInactiveAlphaDefault = FancyActionBar.defaultSettings.effectWidgetInactiveAlphaDefault
local effectWidgetActiveAlpha = effectWidgetActiveAlphaDefault
local effectWidgetInactiveAlpha = effectWidgetInactiveAlphaDefault
local effectWidgetAllowExternal = false
local effectWidgetExternalOnly = false
local WIDGET_SETTING_CONTROL_NAMES =
{
    "EffectWidget_AllowExternal_Checkbox",
    "EffectWidget_ExternalOnly_Checkbox",
    "EffectWidget_ActiveAlpha_Editbox",
    "EffectWidget_InactiveAlpha_Editbox",
    "EffectWidget_X_Slider",
    "EffectWidget_Y_Slider",
}
local selectedEffectWidget = 0
local effectWidgetNames = { "== Select a Widget ==" }
local effectWidgetNameById = {}
local effectWidgetIdByName = {}
local configProfileIds = {}
local configProfileNames = {}
local newConfigProfileName = ""
local GetAbilityConfigProfileChoices
local GetSelectedAbilityConfigProfileName
local UpdateAbilityConfigProfileControls

local externalBlacklistConfigData =
{
    skillToBlacklistID = 0,
    skillToBlacklistName = "",
    blacklistedSkillNames = {},
    blacklistedSkillIds = {},
    selectedBlacklist = 0,
    controls =
    {
        skillToBlacklistTitle = "SkillToBlacklistTitle",
        skillToBlacklistID_Editbox = "SkillToBlacklistID_Editbox",
        blacklistDropdown = "Blacklist_Dropdown",
        blacklistButton = "SkillToBlacklist_Button",
        clearBlacklistButton = "BlacklistToClear_Button",
    },
}

local multiTargetBlacklistConfigData =
{
    skillToBlacklistID = 0,
    skillToBlacklistName = "",
    blacklistedSkillNames = {},
    blacklistedSkillIds = {},
    selectedBlacklist = 0,
    controls =
    {
        skillToBlacklistTitle = "MultiTargetSkillToBlacklistTitle",
        skillToBlacklistID_Editbox = "MultiTargetSkillToBlacklistID_Editbox",
        blacklistDropdown = "MultiTargetBlacklist_Dropdown",
        blacklistButton = "MultiTargetSkillToBlacklist_Button",
        clearBlacklistButton = "MultiTargetBlacklistToClear_Button",
    },
}

local parentTimeBlacklistConfigData =
{
    skillToBlacklistID = 0,
    skillToBlacklistName = "",
    blacklistedSkillNames = {},
    blacklistedSkillIds = {},
    selectedBlacklist = 0,
    controls =
    {
        skillToBlacklistTitle = "ParentTimeSkillToBlacklistTitle",
        skillToBlacklistID_Editbox = "ParentTimeSkillToBlacklistID_Editbox",
        blacklistDropdown = "ParentTimeBlacklist_Dropdown",
        blacklistButton = "ParentTimeSkillToBlacklist_Button",
        clearBlacklistButton = "ParentTimeBlacklistToClear_Button",
    },
}

local debuffToEditID = 0
local debuffToEditName = ""
local debuffNames = {}
local selectedDebuff = 0

local selectedPresetName = "None"
local selectedUserUIPresetId = nil
local newUIPresetName = ""
local renameUIPresetName = ""
local saveUIPresetIncludeAbilityConfig = false
local saveUIPresetIncludeExternalBlacklist = false
local saveUIPresetIncludeMultiTargetBlacklist = false
local saveUIPresetIncludeParentTimeBlacklist = false
local saveUIPresetIncludeEffectWidgets = false
local applyUIPresetIncludeAbilityData = false

local builtInUIPresets = FancyActionBar.GetBuiltInUIPresets()
local presetIgnoreKeys =
{
    ["configChanges"] = true,
    ["configProfiles"] = true,
    ["selectedConfigProfile"] = true,
    ["nextConfigProfileId"] = true,
    ["externalBlackList"] = true,
    ["externalBlackListRun"] = true,
    ["effectWidgets"] = true,
    ["multiTargetBlacklist"] = true,
    ["multiTargetBlackListRun"] = true,
    ["parentTimeBlacklist"] = true,
    ["parentTimeBlackListRun"] = true,
}

local presetAlwaysIgnoreKeys =
{
    ["userUIPresets"] = true,
    ["nextUIPresetId"] = true,
    ["variablesValidated"] = true,
    ["addonVersion"] = true,
    ["version"] = true,
}

local presetOptionalIncludeGroups =
{
    abilityConfig =
    {
        configChanges = true,
        configProfiles = true,
        selectedConfigProfile = true,
        nextConfigProfileId = true,
        dynamicAbilityConfig = true,
    },
    externalBlackList =
    {
        externalBlackList = true,
        externalBlackListRun = true,
    },
    multiTargetBlacklist =
    {
        multiTargetBlacklist = true,
        multiTargetBlackListRun = true,
    },
    parentTimeBlacklist =
    {
        parentTimeBlacklist = true,
        parentTimeBlackListRun = true,
    },
    effectWidgets =
    {
        effectWidgets = true,
        effectWidgetActiveAlphaDefault = true,
        effectWidgetInactiveAlphaDefault = true,
        effectWidgetsLocked = true,
    },
}

local presetOptionalKeys = {}
for _, groupKeys in pairs(presetOptionalIncludeGroups) do
    for key in pairs(groupKeys) do
        presetOptionalKeys[key] = true
    end
end

function FancyActionBar.CopyPresetValue(value)
    if type(value) == "table" then
        return ZO_DeepTableCopy(value)
    end

    return value
end

function FancyActionBar.InferPresetIncludes(settings)
    local includes = {}

    if type(settings) ~= "table" then
        return includes
    end

    for groupName, groupKeys in pairs(presetOptionalIncludeGroups) do
        for key in pairs(groupKeys) do
            if settings[key] ~= nil then
                includes[groupName] = true
                break
            end
        end
    end

    return includes
end

function FancyActionBar.PresetHasStoredAbilityData(settings, includes)
    if type(settings) ~= "table" or type(includes) ~= "table" then
        return false
    end

    for groupName, groupKeys in pairs(presetOptionalIncludeGroups) do
        if includes[groupName] then
            for key in pairs(groupKeys) do
                if settings[key] ~= nil then
                    return true
                end
            end
        end
    end

    return false
end

function FancyActionBar.InMenu()
    return inMenu
end

function FancyActionBar.GetFonts()
    local fonts = {}

    -- Add built-in fonts
    for k in pairs(FAB_Fonts) do
        table.insert(fonts, k)
    end

    -- Add fonts from LibMediaProvider if available
    if LMP then
        for _, fontName in pairs(LMP:List(LMP.MediaType.FONT)) do
            -- Only add if we don't already have this font
            if not FAB_Fonts[fontName] then
                FAB_Fonts[fontName] = LMP:Fetch(LMP.MediaType.FONT, fontName)
                table.insert(fonts, fontName)
            end
        end
    end

    return fonts
end

local function FormatOverlayFont(fontName, size, outline)
    local path = FAB_Fonts[fontName]
    if not path and LMP and fontName and fontName ~= "" then
        path = LMP:Fetch(LMP.MediaType.FONT, fontName)
        if path then
            FAB_Fonts[fontName] = path
        end
    end
    return (path or FAB_Fonts["Univers 67"]) .. "|" .. size .. "|" .. outline
end

function FancyActionBar.EnsureUserUIPresets()
    FancyActionBar.EnsureUserUIPresetsStored(SV)

    for presetId, preset in pairs(SV.userUIPresets) do
        if type(preset) ~= "table" then
            SV.userUIPresets[presetId] = nil
        else
            if type(preset.name) ~= "string" or preset.name:match("^%s*$") then
                preset.name = "Preset " .. tostring(presetId)
            end

            if type(preset.settings) ~= "table" then
                preset.settings = {}
            end

            if type(preset.includes) ~= "table" then
                preset.includes = FancyActionBar.InferPresetIncludes(preset.settings)
            end
        end
    end
end

function FancyActionBar.GetPresets()
    local presets = {}

    for _, preset in ipairs(builtInUIPresets) do
        table.insert(presets, preset[1])
    end

    for _, name in ipairs(FancyActionBar.GetExternalUIPresetNames()) do
        table.insert(presets, name)
    end

    FancyActionBar.EnsureUserUIPresets()

    local userPresets = {}
    for presetId, preset in pairs(SV.userUIPresets) do
        table.insert(userPresets, { id = presetId, name = preset.name })
    end

    table.sort(userPresets, function (left, right)
        local leftName = string.lower(left.name)
        local rightName = string.lower(right.name)

        if leftName == rightName then
            return left.id < right.id
        end

        return leftName < rightName
    end)

    for _, preset in ipairs(userPresets) do
        if not FancyActionBar.IsReservedUIPresetName(preset.name) then
            table.insert(presets, preset.name)
        end
    end

    return presets
end

function FancyActionBar.GetCharacterScopedSavedVarsForPreset()
    if CV.useAccountWide then
        return SV
    end
    return CV
end

local characterScopedPresetGroups =
{
    abilityConfig = true,
    effectWidgets = true,
}

function FancyActionBar.GetPresetSavedVarsForGroup(groupName)
    if characterScopedPresetGroups[groupName] then
        return FancyActionBar.GetCharacterScopedSavedVarsForPreset()
    end

    return SV
end

function FancyActionBar.GetPresetDefaultValue(key, groupName)
    if characterScopedPresetGroups[groupName] and FancyActionBar.defaultCharacter[key] ~= nil then
        return FancyActionBar.defaultCharacter[key]
    end

    return FancyActionBar.defaultSettings[key]
end

function FancyActionBar.PresetValuesEqual(left, right)
    if left == right then
        return true
    end

    if type(left) ~= "table" or type(right) ~= "table" then
        return false
    end

    for key, leftValue in pairs(left) do
        if not FancyActionBar.PresetValuesEqual(leftValue, right[key]) then
            return false
        end
    end

    for key, rightValue in pairs(right) do
        if left[key] == nil and not FancyActionBar.PresetValuesEqual(nil, rightValue) then
            return false
        end
    end

    return true
end

function FancyActionBar.StorePresetValueIfDifferent(settings, key, value, groupName)
    if not FancyActionBar.PresetValuesEqual(value, FancyActionBar.GetPresetDefaultValue(key, groupName)) then
        settings[key] = FancyActionBar.CopyPresetValue(value)
    end
end

function FancyActionBar.GetUniqueUIPresetName(presetName, ignoredPresetId)
    local trimmedName = type(presetName) == "string" and presetName:match("^%s*(.-)%s*$") or ""
    local candidateName
    local suffix = 2

    if trimmedName == "" then
        return nil
    end

    if FancyActionBar.IsReservedUIPresetName(trimmedName) then
        return nil, "reserved"
    end

    candidateName = trimmedName

    while true do
        local duplicateFound = false

        for presetId, preset in pairs(SV.userUIPresets) do
            if presetId ~= ignoredPresetId and string.lower(preset.name) == string.lower(candidateName) then
                duplicateFound = true
                candidateName = string.format("%s (%d)", trimmedName, suffix)
                suffix = suffix + 1
                break
            end
        end

        if not duplicateFound then
            break
        end
    end

    return candidateName
end

function FancyActionBar.GetUserUIPresetChoices()
    local choices = {}
    local sortedPresets = {}

    FancyActionBar.EnsureUserUIPresets()

    for presetId, preset in pairs(SV.userUIPresets) do
        table.insert(sortedPresets, { id = presetId, name = preset.name })
    end

    table.sort(sortedPresets, function (left, right)
        local leftName = string.lower(left.name)
        local rightName = string.lower(right.name)

        if leftName == rightName then
            return left.id < right.id
        end

        return leftName < rightName
    end)

    for _, preset in ipairs(sortedPresets) do
        table.insert(choices, preset.name)
    end

    return choices
end

function FancyActionBar.GetSelectedUserUIPresetName()
    if selectedUserUIPresetId == nil then
        return ""
    end

    local preset = SV.userUIPresets[selectedUserUIPresetId]
    if preset == nil then
        selectedUserUIPresetId = nil
        return ""
    end

    return preset.name
end

function FancyActionBar.SetSelectedUserUIPreset(presetName)
    selectedUserUIPresetId = nil

    for presetId, preset in pairs(SV.userUIPresets) do
        if preset.name == presetName then
            selectedUserUIPresetId = presetId
            break
        end
    end

    renameUIPresetName = presetName or ""
end

function FancyActionBar.UpdateUIPresetControls()
    if IsConsoleUI() then
        return
    end

    local presetDropdown = WM:GetControlByName("UI_Preset_Dropdown")
    if presetDropdown then
        local choices = FancyActionBar.GetPresets()
        presetDropdown:UpdateChoices(choices, nil, FancyActionBar.GetPresetTooltips(choices))
        presetDropdown.dropdown:SetSelectedItem(selectedPresetName)
    end

    local manageDropdown = WM:GetControlByName("UI_Preset_Manage_Dropdown")
    if manageDropdown then
        manageDropdown:UpdateChoices(FancyActionBar.GetUserUIPresetChoices())
        manageDropdown.dropdown:SetSelectedItem(FancyActionBar.GetSelectedUserUIPresetName())
    end

    local newPresetEditbox = WM:GetControlByName("New_UI_Preset_Editbox")
    if newPresetEditbox then
        newPresetEditbox.editbox:SetText(newUIPresetName)
    end

    local renamePresetEditbox = WM:GetControlByName("Rename_UI_Preset_Editbox")
    if renamePresetEditbox then
        renamePresetEditbox.editbox:SetText(renameUIPresetName)
    end
end

function FancyActionBar.CaptureCurrentUIPresetSettings()
    local settings = {}
    local includes = {}
    local includeOptions =
    {
        abilityConfig = saveUIPresetIncludeAbilityConfig,
        externalBlackList = saveUIPresetIncludeExternalBlacklist,
        multiTargetBlacklist = saveUIPresetIncludeMultiTargetBlacklist,
        parentTimeBlacklist = saveUIPresetIncludeParentTimeBlacklist,
        effectWidgets = saveUIPresetIncludeEffectWidgets,
    }

    for key in pairs(FancyActionBar.defaultSettings) do
        if not presetAlwaysIgnoreKeys[key] and not presetOptionalKeys[key] then
            FancyActionBar.StorePresetValueIfDifferent(settings, key, SV[key])
        end
    end

    for groupName, groupKeys in pairs(presetOptionalIncludeGroups) do
        includes[groupName] = includeOptions[groupName] or false

        if includeOptions[groupName] then
            local sourceVars = FancyActionBar.GetPresetSavedVarsForGroup(groupName)

            for key in pairs(groupKeys) do
                FancyActionBar.StorePresetValueIfDifferent(settings, key, sourceVars[key], groupName)
            end
        end
    end

    return {
        settings = settings,
        includes = includes,
    }
end

function FancyActionBar.ApplyUserUIPresetSettings(settings, includes, applyAbilityData)
    for key, defaultValue in pairs(FancyActionBar.defaultSettings) do
        if not presetAlwaysIgnoreKeys[key] and not presetOptionalKeys[key] then
            local value = settings[key]
            if value == nil then
                value = defaultValue
            end
            SV[key] = FancyActionBar.CopyPresetValue(value)
        end
    end

    for groupName, groupKeys in pairs(presetOptionalIncludeGroups) do
        if includes[groupName] and applyAbilityData then
            local targetVars = FancyActionBar.GetPresetSavedVarsForGroup(groupName)

            for key in pairs(groupKeys) do
                if settings[key] ~= nil then
                    targetVars[key] = FancyActionBar.CopyPresetValue(settings[key])
                end
            end
        end
    end
end

function FancyActionBar.GetUserUIPresetByName(presetName)
    FancyActionBar.EnsureUserUIPresets()

    for presetId, preset in pairs(SV.userUIPresets) do
        if preset.name == presetName then
            return {
                presetId = presetId,
                settings = preset.settings,
                includes = preset.includes,
            }
        end
    end
end

function FancyActionBar.SelectedPresetIncludesAbilityData()
    local presetInfo = FancyActionBar.GetUserUIPresetByName(selectedPresetName)
    if presetInfo == nil then
        return false
    end

    return FancyActionBar.PresetHasStoredAbilityData(presetInfo.settings, presetInfo.includes)
end

function FancyActionBar.IsSaveUIPresetDisabled()
    return (newUIPresetName:match("^%s*(.-)%s*$") or "") == ""
end

function FancyActionBar.SaveCurrentUIPreset()
    FancyActionBar.EnsureUserUIPresets()

    local trimmedName = newUIPresetName:match("^%s*(.-)%s*$") or ""
    if trimmedName == "" then
        return
    end

    if FancyActionBar.IsReservedUIPresetName(trimmedName) then
        CHAT_ROUTER:AddSystemMessage("That preset name is reserved for a built-in or third-party preset.")
        return
    end

    local presetId = nil
    for existingId, preset in pairs(SV.userUIPresets) do
        if string.lower(preset.name) == string.lower(trimmedName) then
            presetId = existingId
            break
        end
    end

    local presetName = trimmedName
    if presetId == nil then
        presetName = FancyActionBar.GetUniqueUIPresetName(trimmedName)
        if presetName == nil then
            return
        end

        presetId = SV.nextUIPresetId
        while SV.userUIPresets[presetId] do
            presetId = presetId + 1
        end
        SV.nextUIPresetId = presetId + 1
    end

    local capturedPreset = FancyActionBar.CaptureCurrentUIPresetSettings()
    local userUIPresets = FancyActionBar.EnsureUserUIPresetsStored(SV)

    userUIPresets[presetId] =
    {
        name = presetName,
        settings = capturedPreset.settings,
        includes = capturedPreset.includes,
    }

    newUIPresetName = ""
    selectedUserUIPresetId = presetId
    renameUIPresetName = presetName
    CHAT_ROUTER:AddSystemMessage("Saved UI preset: " .. presetName)
    FancyActionBar.UpdateUIPresetControls()
end

function FancyActionBar.RenameSelectedUIPreset()
    FancyActionBar.EnsureUserUIPresets()

    if selectedUserUIPresetId == nil then
        return
    end

    local preset = SV.userUIPresets[selectedUserUIPresetId]
    if preset == nil then
        return
    end

    local presetName, failureReason = FancyActionBar.GetUniqueUIPresetName(renameUIPresetName, selectedUserUIPresetId)
    if presetName == nil then
        if failureReason == "reserved" then
            CHAT_ROUTER:AddSystemMessage("That preset name is reserved for a built-in or third-party preset.")
        end
        return
    end

    preset.name = presetName
    renameUIPresetName = presetName
    CHAT_ROUTER:AddSystemMessage("Renamed UI preset to: " .. presetName)
    FancyActionBar.UpdateUIPresetControls()
end

function FancyActionBar.DeleteSelectedUIPreset()
    FancyActionBar.EnsureUserUIPresets()

    if selectedUserUIPresetId == nil then
        return
    end

    local preset = SV.userUIPresets[selectedUserUIPresetId]
    if preset == nil then
        return
    end

    local deletedName = preset.name
    SV.userUIPresets[selectedUserUIPresetId] = nil
    selectedUserUIPresetId = nil
    renameUIPresetName = ""

    if selectedPresetName == deletedName then
        selectedPresetName = "None"
    end

    CHAT_ROUTER:AddSystemMessage("Deleted UI preset: " .. deletedName)
    FancyActionBar.UpdateUIPresetControls()
end

function FancyActionBar.IsManageUIPresetDisabled()
    return selectedUserUIPresetId == nil
end

function FancyActionBar.GetDecimalOptions()
    local options = {}
    for k in pairs(decimalOptions) do
        table.insert(options, k)
    end
    return options
end

function FancyActionBar.IsUnlocked()
    return unlocked
end

-------------------------------------------------------------------------------
-----------------------------[   Font Functions   ]---------------------------
-------------------------------------------------------------------------------

---
--- @return string font
--- @return integer size
--- @return string outline
function FancyActionBar.GetCurrentFont()
    local c = FancyActionBar.constants.duration
    return c.font, c.size, c.outline
end

---
--- @return string font
--- @return integer size
--- @return string outline
function FancyActionBar.GetCurrentStackFont()
    local c = FancyActionBar.constants.stacks
    return c.font, c.size, c.outline
end

---
--- @return string font
--- @return integer size
--- @return string outline
function FancyActionBar.GetCurrentTargetFont()
    local c = FancyActionBar.constants.targets
    return c.font, c.size, c.outline
end

---
--- @return string font
--- @return integer size
--- @return string outline
--- @return string stackFont
--- @return integer stackSize
--- @return string stackOutline
function FancyActionBar.GetCurrentQuickSlotTimerFont()
    local c = FancyActionBar.constants.qs
    return c.font, c.size, c.outline, c.stackFont, c.stackSize, c.stackOutline
end

---
--- @return string font
--- @return integer size
--- @return string outline
function FancyActionBar.GetCurrentUltFont()
    local c = FancyActionBar.constants.ult.duration
    return c.font, c.size, c.outline
end

---
--- @return string font
--- @return integer size
--- @return string outline
function FancyActionBar.GetCurrentUltValueFont()
    local c = FancyActionBar.constants.ult.value
    return c.font, c.size, c.outline
end

local function sliderOffsetToAnchorY(offset)
    return offset == 0 and 0 or -offset
end

local function anchorUltValueControl(overlay, x, offsetY)
    if not overlay then
        return
    end
    local value = overlay:GetNamedChild("Value")
    if not value then
        return
    end
    local y = sliderOffsetToAnchorY(offsetY)
    -- Console: mirror the native Quickslot count's actual lower-right inset.
    -- Do not reposition Quickslot or use its control as a cross-slot anchor.
    if FancyActionBar.useGamepadActionBar then
        local qs = GetControl("QuickslotButton")
        local count = qs and qs:GetNamedChild("CountText")
        if count and count.GetAnchor then
            local valid, point, relative, relativePoint, qx, qy = count:GetAnchor(0)
            if valid and point == BOTTOMRIGHT and relativePoint == BOTTOMRIGHT
                and (relative == nil or relative == qs) then
                x, y = qx or 0, qy or 0
            end
        end
    end
    value:ClearAnchors()
    value:SetAnchor(BOTTOMRIGHT, overlay, BOTTOMRIGHT, x, y)
end

-------------------------------------------------------------------------------
-----------------------------[   Local Functions   ]---------------------------
-------------------------------------------------------------------------------

---
--- @param id string|number
--- @return boolean isValidAbility
--- @return boolean isCraftedAbility
local function IsValidId(id)
    local abilityId                                       --- @type string|number?
    local isValidAbility, isCraftedAbility = false, false --- @type boolean, boolean
    if type(id) == "string" then
        local extractedAbilityId, extractedScriptKey = id:match("^(%d+)%-(.+)$")
        if not extractedAbilityId then
            extractedAbilityId = id:match("^(%d+)$")
        end
        abilityId = tonumber(extractedAbilityId)
    elseif type(id) == "number" then
        abilityId = id
    end

    if abilityId == 0 or type(abilityId) ~= "number" then
        return false, false
    end
    isValidAbility = DoesAbilityExist(abilityId)
    if not isValidAbility then
        return isValidAbility, false
    end

    isCraftedAbility = GetAbilityCraftedAbilityId(abilityId) ~= 0

    return isValidAbility, isCraftedAbility
end

local function UpdateAzurahDb()
    if not Azurah then
        return
    end
    if ((IsInGamepadPreferredMode() and Azurah.db.uiData.gamepad["ZO_ActionBar1"])
            or FancyActionBar.useGamepadActionBar and Azurah.db.uiData.keyboard["ZO_ActionBar1"]
            or (FancyActionBar.style == 1 and Azurah.db.uiData.keyboard["ZO_ActionBar1"]))
    then
        Azurah:RecordUserData("ZO_ActionBar1", TOPLEFT, FancyActionBar.constants.move.x, FancyActionBar.constants.move.y,
            FancyActionBar.GetScale())
    end
end

local function RefreshBarLayout(locked)
    locked = SV.hideLockedBar and locked
    FancyActionBar.ApplyActiveHotbarGeometry(nil, locked)
    FancyActionBar.RefreshAdjacentSlots(locked)
end

local function overlayVisualSetting(assign)
    return function (...)
        assign(...)
        FancyActionBar.PaintAbilityOverlays()
    end
end

local function geometrySetting(assign)
    return function (...)
        assign(...)
        local _, locked = GetActiveWeaponPairInfo()
        RefreshBarLayout(locked)
        FancyActionBar.RefreshHotbarPresentation(nil, false)
    end
end

local function OnBarScaleChanged()
    local c = FancyActionBar.constants
    if c and SV.abScaling then
        local ab = SV.abScaling[c.mode == 2 and "gp" or "kb"]
        if ab then
            c.abScale.enable = ab.enable
            c.abScale.scale = ab.scale
        end
    end
    FancyActionBar.SetScale()
    local _, locked = GetActiveWeaponPairInfo()
    RefreshBarLayout(locked)
    if Azurah then UpdateAzurahDb() end
    FancyActionBar.ApplyPosition()
    FancyActionBar.ReanchorMover()
    FancyActionBar.RefreshMoverSize()
end

----------------------------------------------
----------[ Blacklist ID Parsing ]------------
----------------------------------------------
local function ParseBlacklist(blacklist, blacklistConfigData)
    for id, _ in pairs(blacklist) do
        local name = GetAbilityName(id) or "Unknown Ability"
        local nameString = name .. " (" .. id .. ")"
        blacklistConfigData.blacklistedSkillIds[id] = nameString
        blacklistConfigData.blacklistedSkillNames[nameString] = id
    end
end

local function CanBlacklistId(blacklist, blacklistConfigData)
    local possible = true
    if blacklistConfigData.skillToBlacklistID == 0 or blacklist[blacklistConfigData.skillToBlacklistID] ~= nil then
        possible = false
    end
    return possible
end

local function CanClearBlacklistId(blacklist, blacklistConfigData)
    local possible = true
    if blacklistConfigData.selectedBlacklist == 0 or blacklist[blacklistConfigData.selectedBlacklist] == nil then
        possible = false
    end
    return possible
end

local function GetSkillToBlacklistID(blacklistConfigData)
    local id = ""
    if blacklistConfigData.skillToBlacklistID > 0 then
        id = tostring(blacklistConfigData.skillToBlacklistID)
    end
    return id
end

local function GetSkillToBlacklistName(blacklistConfigData)
    local name = ""
    if blacklistConfigData.skillToBlacklistID > 0 then
        name = "|cffa31a" .. GetAbilityName(blacklistConfigData.skillToBlacklistID) .. "|r"
    end
    return name
end

local function SetSkillToBlacklistID(id, blacklistConfigData)
    local isValid = IsValidId(id)
    if not isValid then
        CHAT_ROUTER:AddSystemMessage("|cffffff" .. id .. " is not a valid ID.")
        blacklistConfigData.skillToBlacklistID = 0
        blacklistConfigData.skillToBlacklistName = ""
        if not IsConsoleUI() then
            WM:GetControlByName(blacklistConfigData.controls.skillToBlacklistTitle).desc:SetText("")
        end
        return
    end

    if tonumber(id) then
        blacklistConfigData.skillToBlacklistID = tonumber(id)
        blacklistConfigData.skillToBlacklistName = GetAbilityName(blacklistConfigData.skillToBlacklistID)
        CHAT_ROUTER:AddSystemMessage("Skill to blacklist updated to: " .. blacklistConfigData.skillToBlacklistName)
        if not IsConsoleUI() then
            WM:GetControlByName(blacklistConfigData.controls.skillToBlacklistTitle).desc:SetText(blacklistConfigData.skillToBlacklistName)
        end
    end
end

local function GetSelectedBlacklist(blacklistConfigData)
    if blacklistConfigData.blacklistedSkillIds[blacklistConfigData.selectedBlacklist] then
        return blacklistConfigData.blacklistedSkillIds[blacklistConfigData.selectedBlacklist]
    end
end

local function SetSelectedBlacklist(string, blacklist, blacklistConfigData)
    if string == "== Select a Skill ==" or string == "" or string == nil then
        return
    end
    if blacklistConfigData.blacklistedSkillNames[string] then
        local id = blacklistConfigData.blacklistedSkillNames[string]
        if type(id) == "string" then
            id = tonumber(id)
        end
        if blacklist[id] then
            blacklistConfigData.selectedBlacklist = id
            CHAT_ROUTER:AddSystemMessage("selected: " .. string)
        end
    end
end

local function GetBlacklistedSkills(blacklist)
    local list = {}
    local default = "== Select a Skill =="
    table.insert(list, default)

    for id, _ in pairs(blacklist) do
        local name = GetAbilityName(id) or "Unknown Ability"
        local nameString = name .. " (" .. id .. ")"
        table.insert(list, nameString)
    end
    return list
end

local function BlacklistId(blacklist, blacklistConfigData)
    if CanBlacklistId(blacklist, blacklistConfigData) then
        blacklist[blacklistConfigData.skillToBlacklistID] = true

        blacklistConfigData.skillToBlacklistID = 0
        blacklistConfigData.skillToBlacklistName = ""

        ParseBlacklist(blacklist, blacklistConfigData)
        if not IsConsoleUI() then
            WM:GetControlByName(blacklistConfigData.controls.skillToBlacklistTitle).desc:SetText("")
            WM:GetControlByName(blacklistConfigData.controls.skillToBlacklistID_Editbox).editbox:SetText("")
            WM:GetControlByName(blacklistConfigData.controls.blacklistDropdown):UpdateChoices(GetBlacklistedSkills(blacklist))
            WM:GetControlByName(blacklistConfigData.controls.blacklistDropdown).dropdown:SetSelectedItem(GetSelectedBlacklist(blacklistConfigData))
        end
    else
        CHAT_ROUTER:AddSystemMessage("Failed to blacklist: " .. blacklistConfigData.skillToBlacklistName)
    end
end

local function ClearBlacklistId(blacklist, blacklistConfigData)
    if blacklist[blacklistConfigData.selectedBlacklist] then
        -- if CanClearBlacklistId() then
        blacklist[blacklistConfigData.selectedBlacklist] = nil

        blacklistConfigData.blacklistedSkillNames[blacklistConfigData.blacklistedSkillIds[blacklistConfigData.selectedBlacklist]] = nil
        blacklistConfigData.blacklistedSkillIds[blacklistConfigData.selectedBlacklist] = nil

        -- CHAT_ROUTER:AddSystemMessage(selectedBlacklist .. ' clear')
        blacklistConfigData.selectedBlacklist = 0

        ParseBlacklist(blacklist, blacklistConfigData)
        if not IsConsoleUI() then
            WM:GetControlByName(blacklistConfigData.controls.blacklistDropdown):UpdateChoices(GetBlacklistedSkills(blacklist))
            WM:GetControlByName(blacklistConfigData.controls.blacklistDropdown).dropdown:SetSelectedItem(nil)
        end
    end
end

----------------------------------------------
-----------[   Debuff Config   ]--------------
----------------------------------------------

--[[
local function ParseExternalBlacklist()
  for id, name in pairs(SV.externalBlackList) do
    blacklistedSkillIds[id]     = name
    blacklistedSkillNames[name] = id
  end
end

local function CanBlacklistId()
  local possible = true
  if skillToBlacklistID == 0 or SV.externalBlackList[skillToBlacklistID] ~= nil then
    possible = false
  end
  return possible
end

local function CanClearBlacklistId()
  local possible = true
  if selectedBlacklist == 0 or SV.externalBlackList[selectedBlacklist] == nil then
    possible = false
  end
  return possible
end

local function GetSkillToBlacklistID()
  local id = ''
  if skillToBlacklistID > 0 then
    id = tostring(skillToBlacklistID)
  end
  return id
end

local function GetSkillToBlacklistName()
  local name = ''
  if skillToBlacklistID > 0 then
    name = '|cffa31a' .. GetAbilityName(skillToBlacklistID) .. '|r'
  end
  return name
end

local function SetSkillToBlacklistID(id)
  if not IsValidId(id) then
    CHAT_ROUTER:AddSystemMessage('|cffffff' .. id .. ' is not a valid ID.')
    skillToBlacklistID   = 0
    skillToBlacklistName = ''
    WM:GetControlByName('SkillToBlacklistTitle').desc:SetText('')
    return
  end

  if tonumber(id) then
    skillToBlacklistID   = tonumber(id)
    skillToBlacklistName = GetAbilityName(skillToBlacklistID)
    CHAT_ROUTER:AddSystemMessage('Skill to blacklist updated to: ' .. skillToBlacklistName .. ' (' .. skillToBlacklistID .. ')' )
    WM:GetControlByName('SkillToBlacklistTitle').desc:SetText(skillToBlacklistName)
  end
end

local function GetSelectedBlacklist()
  if blacklistedSkillIds[selectedBlacklist] then
    return blacklistedSkillIds[selectedBlacklist]
  end
end

local function SetSelectedBlacklist(string)

  if string == '== Select a Skill ==' or string == '' or string == nil then return end
  if blacklistedSkillNames[string] then
    local id = blacklistedSkillNames[string]
    if type(id) == 'string' then
      id = tonumber(id)
    end
    if SV.externalBlackList[id] then
      selectedBlacklist = id
      CHAT_ROUTER:AddSystemMessage('selected ' .. string .. ' (' .. selectedBlacklist .. ')')
    end
  end
end

local function GetBlacklistedSkills()
  local list    = {}
  local default = '== Select a Skill =='
  table.insert(list, default)

  for id, name in pairs(SV.externalBlackList) do
    -- blacklistedSkillIds[id]     = name
    -- blacklistedSkillNames[name] = id
    table.insert(list, name)
  end
  return list
end

local function BlacklistId()
  if CanBlacklistId() then
    SV.externalBlackList[skillToBlacklistID] = skillToBlacklistName

    skillToBlacklistID   = 0
    skillToBlacklistName = ''

    ParseExternalBlacklist()

    WM:GetControlByName('SkillToBlacklistTitle').desc:SetText('')
    WM:GetControlByName('SkillToBlacklistID_Editbox').editbox:SetText('')
    WM:GetControlByName('Blacklist_Dropdown'):UpdateChoices(GetBlacklistedSkills())
    WM:GetControlByName('Blacklist_Dropdown').dropdown:SetSelectedItem(GetSelectedBlacklist())

  else
    CHAT_ROUTER:AddSystemMessage('failed to blacklist: ' .. skillToBlacklistName .. ' (' .. skillToBlacklistID .. ')' )
  end
end

local function ClearDebuff()
  if SV.externalBlackList[selectedBlacklist] then
    SV.externalBlackList[selectedBlacklist] = nil

    local skill = blacklistedSkillIds[selectedBlacklist]
    blacklistedSkillNames[skill] = nil
    blacklistedSkillIds[selectedBlacklist]  = nil

    selectedBlacklist   = 0

    ParseExternalBlacklist()

    WM:GetControlByName('Blacklist_Dropdown'):UpdateChoices(GetBlacklistedSkills())
    WM:GetControlByName('Blacklist_Dropdown').dropdown:SetSelectedItem(nil)
  end
end
]]

----------------------------------------------
-----------[   Ability Config   ]-------------
----------------------------------------------
local function GetTrackedEffectForAbility(id, scriptKey)
    local effect = nil
    local scribedEffect = nil
    local cfg = FancyActionBar.GetAbilityConfig()
    local cstcgf = FancyActionBar.GetAbilityConfigChanges()
    local name = ""

    if cstcgf[id] or cfg[id] then
        if cstcgf[id] ~= nil then
            effect = cstcgf[id]
        elseif cfg[id] ~= nil then
            effect = cfg[id]
        else
            effect = id
        end
        if type(effect) == "table" then
            if scriptKey and (cstcgf[id] and cstcgf[id][2] and cstcgf[id][2][scriptKey]) or (cfg[id] and cfg[id][2] and cfg[id][2][scriptKey]) then
                scribedEffect = cstcgf[id][2][scriptKey] or cfg[id][2][scriptKey]
                if type(scribedEffect) == "table" then
                    local a = scribedEffect[1] or id
                    name = GetAbilityName(a) .. " (" .. a .. ")"
                elseif scribedEffect == true then
                    name = GetAbilityName(id) .. " (" .. id .. ")"
                elseif scribedEffect == false then
                    name = "Disabled"
                else
                    name = "Not Tracked"
                end
            else
                local a = effect[1] ~= nil and effect[1] or id
                if a == false then
                    name = "Disabled"
                else
                    name = GetAbilityName(a) .. " (" .. a .. ")"
                end
            end
        elseif effect == true then
            name = GetAbilityName(id) .. " (" .. id .. ")"
        elseif effect == false then
            name = "Disabled"
        else
            name = "Not Tracked"
        end
    end

    return name
end

local function GetSkillChangeType()
    return skillEditTypes[skillEditType]
    -- local type = skillEditTypes[skillEditType]
    -- if type then return type end
end

local function SetSkillChangeType(type)
    skillEditType = skillEditValues[type]
    skillEditChoice = skillEditTypes[skillEditType]
    -- WM:GetControlByName('Change_Type_Dropdown').dropdown:SetSelectedItem(GetSkillEditChoice)
end

local function GetSkillChangeOptions()
    local options = {}
    for _, v in pairs(skillEditTypes) do
        table.insert(options, v)
    end
    return options
end

local function GetChangedSkills()
    local skills = {}
    local default = "== Select a Skill =="
    local changes = FancyActionBar.GetAbilityConfigChanges()

    changedSkillIds = {}
    changedSkillStrings = {}

    table.insert(skills, default)

    for id, cfg in pairs(changes) do
        local craftedId = GetAbilityCraftedAbilityId(id)
        local str = GetAbilityName(id)
        if type(cfg) == "table" then
            if craftedId ~= 0 then
                local craftedAbilityDisplayName = GetCraftedAbilityDisplayName(craftedId)
                if cfg[1] ~= nil then -- Parsing for Fallback IDs
                    if cfg[1] == true then
                        str = str .. " (" .. tostring(id) .. ")"
                    elseif cfg[1] == false then
                        str = str .. " (Disabled)"
                    else
                        str = craftedAbilityDisplayName .. " (" .. tostring(id) .. "=>" .. tostring(cfg[1]) .. ")" .. " " .. GetAbilityName(cfg[1])
                    end
                    changedSkillStrings[id] = str
                    changedSkillIds[str] = id
                    table.insert(skills, str)
                end
                if cfg[2] then
                    for scriptKey, effect in pairs(cfg[2]) do
                        local scribedId = tostring(id) .. "-" .. tostring(scriptKey)
                        local scripts = { scriptKey:match("^(%d+)_(%d*)_(%d*)$") } or { GetCraftedAbilityActiveScriptIds(craftedId) }
                        local scriptsStr = tostring(" [" ..
                            (GetCraftedAbilityScriptDisplayName(scripts[1]) or "?") ..
                            "/" ..
                            (GetCraftedAbilityScriptDisplayName(scripts[2]) or "?") ..
                            "/" .. (GetCraftedAbilityScriptDisplayName(scripts[3]) or "?") .. "]")
                        local scribedStr = craftedAbilityDisplayName .. scriptsStr
                        if type(effect) == "table" then
                            local a = effect[1]
                            SetCraftedAbilityScriptSelectionOverride(tonumber(craftedId), scripts[1], scripts[2], scripts[3])
                            local suffixStr = " (" .. tostring(id) .. "=>" .. tostring(a) .. ")" .. " " .. GetAbilityName(a)
                            scribedStr = scribedStr .. suffixStr
                            ResetCraftedAbilityScriptSelectionOverride()
                        elseif effect == true then
                            scribedStr = scribedStr .. " (" .. tostring(id) .. ")"
                        elseif effect == false then
                            scribedStr = scribedStr .. " (Disabled)"
                        else
                            scribedStr = scribedStr .. " (Not Tracked)"
                        end
                        changedSkillStrings[scribedId] = scribedStr
                        changedSkillIds[scribedStr] = scribedId
                        table.insert(skills, scribedStr)
                    end
                end
            else
                local a = cfg[1] or id
                str = str .. " (" .. tostring(id) .. "=>" .. tostring(a) .. ")" .. " " .. GetAbilityName(a)
                changedSkillStrings[id] = str
                changedSkillIds[str] = id
                table.insert(skills, str)
            end
        else
            if cfg == true then
                str = str .. " (" .. tostring(id) .. ")"
            elseif cfg == false then
                str = str .. " (Disabled)"
            else
                str = str .. " (Not Tracked)"
            end
            changedSkillStrings[id] = str
            changedSkillIds[str] = id
            table.insert(skills, str)
        end
    end
    return skills
end

local function GetSkillToEditID()
    local id = ""
    local isValid, isCrafted = IsValidId(skillToEditID)
    if isValid then
        if isCrafted then
            local extractedAbilityId, extractedScriptKey = skillToEditID:match("^(%d+)%-(.+)$")
            if not extractedAbilityId then
                extractedAbilityId = skillToEditID:match("^(%d+)$")
            end
            extractedAbilityId = tonumber(extractedAbilityId)
            if extractedScriptKey then
                id = tostring(skillToEditID)
            else
                local craftedId = GetAbilityCraftedAbilityId(extractedAbilityId)
                local scripts = { GetCraftedAbilityActiveScriptIds(craftedId) }
                local scriptKey = (scripts[1] or 0) .. "_" .. (scripts[2] or 0) .. "_" .. (scripts[3] or 0)
                if scriptKey ~= "0_0_0" then
                    SetCraftedAbilityScriptSelectionOverride(tonumber(craftedId), tonumber(scripts[1]), tonumber(scripts[2]), tonumber(scripts[3]))
                    id = tostring(extractedAbilityId) .. "-" .. tostring(scriptKey)
                    ResetCraftedAbilityScriptSelectionOverride()
                    skillToEditID = id
                else
                    id = tostring(extractedAbilityId)
                end
            end
        else
            id = tostring(skillToEditID)
        end
    end
    return id
end

local function GetSkillToEditName() -- Not Working Properly?
    local name = ""
    local scripts = {}
    local isValid = IsValidId(skillToEditID)
    if isValid then
        local extractedAbilityId, extractedScriptKey = skillToEditID:match("^(%d+)%-(.+)$")
        if not extractedAbilityId then
            extractedAbilityId = skillToEditID:match("^(%d+)$")
        end
        extractedAbilityId = tonumber(extractedAbilityId)
        local craftedId = GetAbilityCraftedAbilityId(extractedAbilityId)
        if extractedAbilityId and (craftedId ~= 0) and extractedScriptKey then
            scripts = { extractedScriptKey:match("^(%d+)_(%d*)_(%d*)$") } or { GetCraftedAbilityActiveScriptIds(craftedId) }
            SetCraftedAbilityScriptSelectionOverride(tonumber(craftedId), tonumber(scripts[1]), tonumber(scripts[2]), tonumber(scripts[3]))
            name = "|cffa31a" .. GetAbilityName(extractedAbilityId) .. "|r: " .. GetTrackedEffectForAbility(extractedAbilityId, extractedScriptKey)
            ResetCraftedAbilityScriptSelectionOverride()
        else
            name = "|cffa31a" .. GetAbilityName(extractedAbilityId) .. "|r: " .. GetTrackedEffectForAbility(extractedAbilityId)
        end
    end
    return name
end

local function GetEffectToTrackName()
    local name = ""
    local nameString = ""
    local isValidEffect = IsValidId(effectToTrackID)
    local isValidSkill = IsValidId(skillToEditID)
    if isValidEffect then
        if isValidSkill then
            local extractedAbilityId, extractedScriptKey = skillToEditID:match("^(%d+)%-(.+)$")
            if not extractedAbilityId then
                extractedAbilityId = skillToEditID:match("^(%d+)$")
            end
            extractedAbilityId = tonumber(extractedAbilityId)
            local craftedId = GetAbilityCraftedAbilityId(extractedAbilityId)
            if extractedAbilityId and (craftedId ~= 0) and extractedScriptKey then
                local scripts = { extractedScriptKey:match("^(%d+)_(%d*)_(%d*)$") } or { GetCraftedAbilityActiveScriptIds(craftedId) }
                SetCraftedAbilityScriptSelectionOverride(tonumber(craftedId), tonumber(scripts[1]), tonumber(scripts[2]), tonumber(scripts[3]))
                name = GetAbilityName(effectToTrackID)
                ResetCraftedAbilityScriptSelectionOverride()
            else
                name = GetAbilityName(effectToTrackID)
            end
        else
            name = GetAbilityName(effectToTrackID)
        end
        nameString = "|cffa31a" .. name .. "|r"
    end
    return nameString
end

local function GetEffectToTrackID()
    local id = ""
    local isValid = IsValidId(effectToTrackID)
    if isValid then
        id = tostring(effectToTrackID)
    end
    return id
end

local function GetSelectedChangedSkill()
    local skill = "== Select a Skill =="
    local isValid = IsValidId(selectedChangedSkill)
    if isValid then
        if changedSkillStrings[selectedChangedSkill] then
            skill = changedSkillStrings[selectedChangedSkill]
        end
    end
    return skill
end

local function SetSkillToEditID(id)
    local isValid, isCrafted = IsValidId(id)
    if id == "" or not isValid then
        if id ~= "" then
            CHAT_ROUTER:AddSystemMessage("|cffffff" .. id .. " is not a valid ID.")
        end
        skillToEditID = 0
        skillToEditName = ""
        if not IsConsoleUI() then
            WM:GetControlByName("SkillToEditTitle").desc:SetText("")
        end
        return
    end

    local extractedAbilityId, extractedScriptKey = id:match("^(%d+)%-(.+)$")
    if not extractedAbilityId then
        extractedAbilityId = id:match("^(%d+)$")
    end

    if isCrafted then
        local craftedId, scripts, scriptKey
        local scriptsStr = ""

        craftedId = GetAbilityCraftedAbilityId(tonumber(extractedAbilityId))
        scripts = extractedScriptKey and { extractedScriptKey:match("^(%d+)_(%d*)_(%d*)$") } or { GetCraftedAbilityActiveScriptIds(craftedId) }
        scriptKey = (scripts[1] or 0) .. "_" .. (scripts[2] or 0) .. "_" .. (scripts[3] or 0)
        if scriptKey ~= "0_0_0" then
            SetCraftedAbilityScriptSelectionOverride(tonumber(craftedId), tonumber(scripts[1]), tonumber(scripts[2]), tonumber(scripts[3]))
            id = tostring(extractedAbilityId) .. "-" .. tostring(scriptKey)
            skillToEditName = GetCraftedAbilityDisplayName(craftedId)
            ResetCraftedAbilityScriptSelectionOverride()

            scriptsStr = tostring(" [" ..
                (GetCraftedAbilityScriptDisplayName(tonumber(scripts[1]))) ..
                "/" ..
                (GetCraftedAbilityScriptDisplayName(tonumber(scripts[2]))) ..
                "/" .. (GetCraftedAbilityScriptDisplayName(tonumber(scripts[3]))) .. "]")

            skillToEditID = id
            if not IsConsoleUI() then
                WM:GetControlByName("SkillToEditTitle").desc:SetText(skillToEditID)
            end
        else
            skillToEditID = extractedAbilityId
            skillToEditName = GetCraftedAbilityDisplayName(craftedId)
        end
        CHAT_ROUTER:AddSystemMessage("Skill to edit updated to: " .. skillToEditName .. scriptsStr .. " (" .. skillToEditID .. ")")
        if not IsConsoleUI() then
            WM:GetControlByName("SkillToEditTitle").desc:SetText(skillToEditName)
        end
    else
        skillToEditID = extractedAbilityId
        skillToEditName = GetAbilityName(tonumber(skillToEditID))
        CHAT_ROUTER:AddSystemMessage("Skill to edit updated to: " .. skillToEditName .. " (" .. skillToEditID .. ")")
        if not IsConsoleUI() then
            WM:GetControlByName("SkillToEditTitle").desc:SetText(skillToEditID)
        end
    end
end

local function SetEffectToTrackID(id)
    local isValid = IsValidId(id)
    if id == "" or not isValid then
        if id ~= "" then
            CHAT_ROUTER:AddSystemMessage("|cffffff" .. id .. " is not a valid ID.")
        end
        effectToTrackID = 0
        effectToTrackName = ""
        if not IsConsoleUI() then
            WM:GetControlByName("EffectToTrackTitle").desc:SetText("")
        end
        return
    end

    local i = nil
    if tonumber(id) then
        i = tonumber(id)
        effectToTrackID = i
        local isValidEdit = IsValidId(skillToEditID)
        if isValidEdit then
            local extractedAbilityId, extractedScriptKey = skillToEditID:match("^(%d+)%-(.+)$")
            if not extractedAbilityId then
                extractedAbilityId = skillToEditID:match("^(%d+)$")
            end
            extractedAbilityId = tonumber(extractedAbilityId)
            local craftedId = GetAbilityCraftedAbilityId(extractedAbilityId)
            if extractedAbilityId and (craftedId ~= 0) and extractedScriptKey then
                local scripts = { extractedScriptKey:match("^(%d+)_(%d*)_(%d*)$") } or { GetCraftedAbilityActiveScriptIds(craftedId) }
                SetCraftedAbilityScriptSelectionOverride(tonumber(craftedId), tonumber(scripts[1]), tonumber(scripts[2]), tonumber(scripts[3]))
                effectToTrackName = GetAbilityName(effectToTrackID)
                ResetCraftedAbilityScriptSelectionOverride()
            else
                effectToTrackName = GetAbilityName(effectToTrackID)
            end
        else
            effectToTrackName = GetAbilityName(effectToTrackID)
        end

        CHAT_ROUTER:AddSystemMessage("Effect to track updated to: " .. effectToTrackName .. " (" .. effectToTrackID .. ")")
        if not IsConsoleUI() then
            WM:GetControlByName("EffectToTrackTitle").desc:SetText(effectToTrackName)
        end
    end
end

local function SetChangedSkillToEdit(string)
    if string == "== Select a Skill ==" then
        return
    end
    if changedSkillIds[string] then
        selectedChangedSkill = changedSkillIds[string]
        SetSkillToEditID(tostring(selectedChangedSkill))
    end
end

function FancyActionBar.RefreshEffectWidgetChoices()
    local widgets = FancyActionBar.GetCharacterScopedSavedVarsForPreset().effectWidgets
    effectWidgetNames = { "== Select a Widget ==" }
    effectWidgetNameById = {}
    effectWidgetIdByName = {}

    for abilityId, widget in pairs(widgets) do
        if widget.enabled ~= false then
            local label = GetAbilityName(abilityId) .. " (" .. abilityId .. ")"
            table.insert(effectWidgetNames, label)
            effectWidgetNameById[abilityId] = label
            effectWidgetIdByName[label] = abilityId
        end
    end

    table.sort(effectWidgetNames, function (left, right)
        if left == "== Select a Widget ==" then
            return true
        end
        if right == "== Select a Widget ==" then
            return false
        end
        return string.lower(left) < string.lower(right)
    end)

    if selectedEffectWidget ~= 0 and not effectWidgetNameById[selectedEffectWidget] then
        selectedEffectWidget = 0
    end
end

function FancyActionBar.GetEffectWidgetAbilityId()
    return effectWidgetAbilityId > 0 and tostring(effectWidgetAbilityId) or ""
end

function FancyActionBar.GetEffectWidgetAbilityName()
    return effectWidgetAbilityName ~= "" and "|cffa31a" .. effectWidgetAbilityName .. "|r" or ""
end

function FancyActionBar.RefreshEffectWidgetSettingControls()
    if IsConsoleUI() then
        return
    end
    for _, controlName in ipairs(WIDGET_SETTING_CONTROL_NAMES) do
        local control = WM:GetControlByName(controlName)
        if control and control.UpdateValue then
            control:UpdateValue()
        end
    end
end

function FancyActionBar.RefreshEffectWidgetDropdownSelection(updateChoices)
    if not IsConsoleUI() then
        local widgetDropdown = WM:GetControlByName("Configured_Widgets_Dropdown")
        if updateChoices then
            widgetDropdown:UpdateChoices(effectWidgetNames)
        end
        widgetDropdown.dropdown:SetSelectedItem(effectWidgetNameById[selectedEffectWidget] or "== Select a Widget ==")
    end
end

function FancyActionBar.ApplyEffectWidgetState(widget)
    if not widget then
        return
    end
    effectWidgetScale = tonumber(widget.scale) or 1
    effectWidgetActiveAlpha = zo_clamp(tonumber(widget.activeAlpha) or effectWidgetActiveAlphaDefault, 0, 1)
    effectWidgetInactiveAlpha = zo_clamp(tonumber(widget.inactiveAlpha) or effectWidgetInactiveAlphaDefault, 0, 1)
    effectWidgetAllowExternal = widget.allowExternal == true
    effectWidgetExternalOnly = widget.externalOnly == true
end

function FancyActionBar.SetEffectWidgetAbilityId(value)
    if value == "" or not IsValidId(value) then
        if value ~= "" then
            CHAT_ROUTER:AddSystemMessage("|cffffff" .. tostring(value) .. " is not a valid ID.")
        end
        selectedEffectWidget = 0
        effectWidgetAbilityId = 0
        effectWidgetAbilityName = ""
        effectWidgetAllowExternal = false
        effectWidgetExternalOnly = false
        FancyActionBar.RefreshEffectWidgetDropdownSelection(false)
        FancyActionBar.RefreshEffectWidgetSettingControls()
        return
    end

    local id = tonumber(value)

    effectWidgetAbilityId = id
    effectWidgetAbilityName = GetAbilityName(id)
    local widget = FancyActionBar.GetCharacterScopedSavedVarsForPreset().effectWidgets[id]
    if widget then
        selectedEffectWidget = id
        FancyActionBar.ApplyEffectWidgetState(widget)
    else
        selectedEffectWidget = 0
        effectWidgetAllowExternal = false
        effectWidgetExternalOnly = false
    end

    FancyActionBar.RefreshEffectWidgetDropdownSelection(false)
    FancyActionBar.RefreshEffectWidgetSettingControls()
end

function FancyActionBar.GetSelectedEffectWidgetName()
    return effectWidgetNameById[selectedEffectWidget] or "== Select a Widget =="
end

function FancyActionBar.SetSelectedEffectWidget(value)
    if not value or value == "" or value == "== Select a Widget ==" then
        selectedEffectWidget = 0
    else
        local abilityId = effectWidgetIdByName[value]
        if abilityId then
            selectedEffectWidget = abilityId
            effectWidgetAbilityId = abilityId
            effectWidgetAbilityName = GetAbilityName(abilityId)
            FancyActionBar.ApplyEffectWidgetState(FancyActionBar.GetCharacterScopedSavedVarsForPreset().effectWidgets[abilityId])
        end
    end
    FancyActionBar.RefreshEffectWidgetSettingControls()
end

function FancyActionBar.GetCurrentEffectWidgetId()
    if selectedEffectWidget ~= 0 then
        return selectedEffectWidget
    end
    if effectWidgetAbilityId > 0 then
        return effectWidgetAbilityId
    end
    return 0
end

function FancyActionBar.GetCurrentEffectWidget()
    local abilityId = FancyActionBar.GetCurrentEffectWidgetId()
    if abilityId == 0 then
        return 0, nil
    end
    return abilityId, FancyActionBar.GetCharacterScopedSavedVarsForPreset().effectWidgets[abilityId]
end

function FancyActionBar.IsEffectWidgetActionDisabled()
    return FancyActionBar.GetCurrentEffectWidgetId() == 0
end

function FancyActionBar.GetCurrentEffectWidgetScale()
    local _, widget = FancyActionBar.GetCurrentEffectWidget()
    if widget then
        return tonumber(widget.scale) or 1
    end
    return tonumber(effectWidgetScale) or 1
end

function FancyActionBar.GetCurrentEffectWidgetActiveAlpha()
    local _, widget = FancyActionBar.GetCurrentEffectWidget()
    if widget then
        local value = tonumber(widget.activeAlpha)
        if value then
            return zo_clamp(value, 0, 1)
        end
    end
    return zo_clamp(tonumber(effectWidgetActiveAlpha) or effectWidgetActiveAlphaDefault, 0, 1)
end

function FancyActionBar.GetCurrentEffectWidgetInactiveAlpha()
    local _, widget = FancyActionBar.GetCurrentEffectWidget()
    if widget then
        local value = tonumber(widget.inactiveAlpha)
        if value then
            return zo_clamp(value, 0, 1)
        end
    end
    return zo_clamp(tonumber(effectWidgetInactiveAlpha) or effectWidgetInactiveAlphaDefault, 0, 1)
end

function FancyActionBar.SetEffectWidgetScaleValue(value)
    local scale
    if value == "" then
        scale = 1
    else
        scale = tonumber(value)
        if scale == nil then
            CHAT_ROUTER:AddSystemMessage("|cffffff" .. tostring(value) .. " is not a valid widget scale.")
            return
        end
    end

    effectWidgetScale = scale

    local abilityId, widget = FancyActionBar.GetCurrentEffectWidget()
    if abilityId ~= 0 and widget then
        widget.scale = scale
        local control = FancyActionBar.effectWidgetControls[abilityId]
        if control then
            control:SetScale(scale)
        end
    end
end

function FancyActionBar.SetEffectWidgetActiveAlphaValue(value)
    local alpha
    if value == "" then
        alpha = effectWidgetActiveAlphaDefault
    else
        alpha = tonumber(value)
        if alpha == nil then
            CHAT_ROUTER:AddSystemMessage("|cffffff" .. tostring(value) .. " is not a valid widget active transparency.")
            return
        end
    end

    alpha = zo_clamp(alpha, 0, 1)
    effectWidgetActiveAlpha = alpha

    local abilityId, widget = FancyActionBar.GetCurrentEffectWidget()
    if abilityId ~= 0 and widget then
        widget.activeAlpha = alpha
        local control = FancyActionBar.effectWidgetControls[abilityId]
        if control then
            FancyActionBar.UpdateSingleEffectWidget(abilityId, widget, control)
        end
    end
end

function FancyActionBar.SetEffectWidgetInactiveAlphaValue(value)
    local alpha
    if value == "" then
        alpha = effectWidgetInactiveAlphaDefault
    else
        alpha = tonumber(value)
        if alpha == nil then
            CHAT_ROUTER:AddSystemMessage("|cffffff" .. tostring(value) .. " is not a valid widget inactive transparency.")
            return
        end
    end

    alpha = zo_clamp(alpha, 0, 1)
    effectWidgetInactiveAlpha = alpha

    local abilityId, widget = FancyActionBar.GetCurrentEffectWidget()
    if abilityId ~= 0 and widget then
        widget.inactiveAlpha = alpha
        local control = FancyActionBar.effectWidgetControls[abilityId]
        if control then
            FancyActionBar.UpdateSingleEffectWidget(abilityId, widget, control)
        end
    end
end

function FancyActionBar.GetCurrentEffectWidgetX()
    local _, widget = FancyActionBar.GetCurrentEffectWidget()
    if widget and widget.x then
        return tonumber(widget.x)
    end
    return 0
end

function FancyActionBar.GetCurrentEffectWidgetY()
    local _, widget = FancyActionBar.GetCurrentEffectWidget()
    if widget and widget.y then
        return tonumber(widget.y)
    end
    return 0
end

function FancyActionBar.SetEffectWidgetXValue(value)
    local x = tonumber(value)
    if x == nil then
        CHAT_ROUTER:AddSystemMessage("|cffffff" .. tostring(value) .. " is not a valid widget X position.")
        return
    end
    local abilityId, widget = FancyActionBar.GetCurrentEffectWidget()
    if abilityId == 0 or not widget then return end
    widget.x = x
    local control = FancyActionBar.effectWidgetControls[abilityId]
    if control then
        local y = tonumber(widget.y) or 0
        control:ClearAnchors()
        control:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y, control:GetResizeToFitConstrains())
        FancyActionBar.SaveEffectWidgetPosition(abilityId)
        FancyActionBar.UpdateSingleEffectWidget(abilityId, widget, control)
    end
end

function FancyActionBar.SetEffectWidgetYValue(value)
    local y = tonumber(value)
    if y == nil then
        CHAT_ROUTER:AddSystemMessage("|cffffff" .. tostring(value) .. " is not a valid widget Y position.")
        return
    end
    local abilityId, widget = FancyActionBar.GetCurrentEffectWidget()
    if abilityId == 0 or not widget then return end
    widget.y = y
    local control = FancyActionBar.effectWidgetControls[abilityId]
    if control then
        local x = tonumber(widget.x) or 0
        control:ClearAnchors()
        control:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y, control:GetResizeToFitConstrains())
        FancyActionBar.SaveEffectWidgetPosition(abilityId)
        FancyActionBar.UpdateSingleEffectWidget(abilityId, widget, control)
    end
end

function FancyActionBar.AddOrUpdateEffectWidget()
    local abilityId = FancyActionBar.GetCurrentEffectWidgetId()
    if abilityId == 0 then
        return
    end

    local widgets = FancyActionBar.GetCharacterScopedSavedVarsForPreset().effectWidgets
    local existing = widgets[abilityId]
    local allowExternal = existing and existing.allowExternal == true or effectWidgetAllowExternal == true
    local externalOnly = existing and existing.externalOnly == true or effectWidgetExternalOnly == true
    if externalOnly then
        allowExternal = true
    end
    local scale = existing and (tonumber(existing.scale) or 1) or (tonumber(effectWidgetScale) or 1)
    local activeAlpha = zo_clamp(existing and (tonumber(existing.activeAlpha) or effectWidgetActiveAlphaDefault) or (tonumber(effectWidgetActiveAlpha) or effectWidgetActiveAlphaDefault), 0, 1)
    local inactiveAlpha = zo_clamp(existing and (tonumber(existing.inactiveAlpha) or effectWidgetInactiveAlphaDefault) or (tonumber(effectWidgetInactiveAlpha) or effectWidgetInactiveAlphaDefault), 0, 1)
    FancyActionBar.AddEffectWidget(abilityId, allowExternal, scale, activeAlpha, inactiveAlpha)
    local widget = widgets[abilityId]
    if widget then
        widget.externalOnly = externalOnly == true
        if widget.externalOnly then
            widget.allowExternal = true
        end
        FancyActionBar.SetExternalBuffTracking()
    end
    selectedEffectWidget = abilityId
    effectWidgetAbilityId = abilityId
    effectWidgetAbilityName = GetAbilityName(abilityId)
    effectWidgetScale = scale
    effectWidgetActiveAlpha = activeAlpha
    effectWidgetInactiveAlpha = inactiveAlpha
    effectWidgetAllowExternal = allowExternal
    effectWidgetExternalOnly = externalOnly
    FancyActionBar.RefreshEffectWidgetChoices()
    FancyActionBar.RefreshEffectWidgetDropdownSelection(true)
    FancyActionBar.RefreshEffectWidgetSettingControls()
end

function FancyActionBar.RemoveSelectedEffectWidget()
    local abilityId = FancyActionBar.GetCurrentEffectWidgetId()
    if abilityId == 0 then
        return
    end

    FancyActionBar.RemoveEffectWidget(abilityId)
    if selectedEffectWidget == abilityId then
        selectedEffectWidget = 0
    end
    effectWidgetScale = 1
    effectWidgetActiveAlpha = effectWidgetActiveAlphaDefault
    effectWidgetInactiveAlpha = effectWidgetInactiveAlphaDefault
    effectWidgetAllowExternal = false
    effectWidgetExternalOnly = false
    FancyActionBar.RefreshEffectWidgetChoices()
    FancyActionBar.RefreshEffectWidgetDropdownSelection(true)
    FancyActionBar.RefreshEffectWidgetSettingControls()
end

function FancyActionBar.GetSelectedEffectWidgetAllowExternal()
    local _, widget = FancyActionBar.GetCurrentEffectWidget()
    if not widget then
        return effectWidgetAllowExternal == true
    end
    return widget.allowExternal == true
end

function FancyActionBar.SetSelectedEffectWidgetAllowExternal(value)
    effectWidgetAllowExternal = value == true
    if not effectWidgetAllowExternal then
        effectWidgetExternalOnly = false
    end

    local abilityId = FancyActionBar.GetCurrentEffectWidgetId()
    if abilityId ~= 0 then
        local widget = FancyActionBar.GetCharacterScopedSavedVarsForPreset().effectWidgets[abilityId]
        if widget then
            widget.allowExternal = value == true
            if not widget.allowExternal then
                widget.externalOnly = false
            end
            FancyActionBar.SetExternalBuffTracking()
        end
    end
    FancyActionBar.RefreshEffectWidgetSettingControls()
end

function FancyActionBar.GetSelectedEffectWidgetExternalOnly()
    local _, widget = FancyActionBar.GetCurrentEffectWidget()
    if not widget then
        return effectWidgetExternalOnly == true
    end
    return widget.externalOnly == true
end

function FancyActionBar.SetSelectedEffectWidgetExternalOnly(value)
    effectWidgetExternalOnly = value == true
    if effectWidgetExternalOnly then
        effectWidgetAllowExternal = true
    end

    local abilityId = FancyActionBar.GetCurrentEffectWidgetId()
    if abilityId ~= 0 then
        local widget = FancyActionBar.GetCharacterScopedSavedVarsForPreset().effectWidgets[abilityId]
        if widget then
            widget.externalOnly = value == true
            if widget.externalOnly then
                widget.allowExternal = true
            end
            FancyActionBar.SetExternalBuffTracking()
        end
    end
    FancyActionBar.RefreshEffectWidgetSettingControls()
end

function FancyActionBar.GetEffectWidgetsLocked()
    return FancyActionBar.GetCharacterScopedSavedVarsForPreset().effectWidgetsLocked ~= false
end

function FancyActionBar.SetEffectWidgetsLocked(value)
    FancyActionBar.GetCharacterScopedSavedVarsForPreset().effectWidgetsLocked = not value
    for _, control in pairs(FancyActionBar.effectWidgetControls) do
        control:SetMovable(value)
        control:SetMouseEnabled(value)
        control:SetClampedToScreen(true)
    end
    FancyActionBar.RefreshEffectWidgets()
    FancyActionBar.UpdateEffectWidgets()
end

local function ResetUpdateSettings()
    skillToEditID = 0
    skillToEditName = ""
    effectToTrackID = 0
    effectToTrackName = ""
    skillEditType = -1
    skillEditChoice = skillEditTypes[skillEditType]
    selectedChangedSkill = 0

    if not IsConsoleUI() then
        WM:GetControlByName("SkillToEditTitle").desc:SetText("")
        WM:GetControlByName("EffectToTrackTitle").desc:SetText("")
        UpdateAbilityConfigProfileControls()
        WM:GetControlByName("Change_Type_Dropdown"):UpdateChoices(GetSkillChangeOptions())
        WM:GetControlByName("Change_Type_Dropdown").dropdown:SetSelectedItem(GetSkillChangeType())

        WM:GetControlByName("Saved_Changes_Dropdown"):UpdateChoices(GetChangedSkills())
        WM:GetControlByName("Saved_Changes_Dropdown").dropdown:SetSelectedItem(GetSelectedChangedSkill())

        WM:GetControlByName("SkillToEditID_Editbox").editbox:SetText(GetSkillToEditID())
        WM:GetControlByName("EffectToTrackID_Editbox").editbox:SetText("")
    end
end

GetAbilityConfigProfileChoices = function ()
    local choices = {}
    local profiles = FancyActionBar.GetAbilityConfigProfiles()
    local sortedProfiles = {}

    configProfileIds = {}
    configProfileNames = {}

    for profileId, profile in pairs(profiles) do
        table.insert(sortedProfiles, { id = profileId, name = profile.name })
    end

    table.sort(sortedProfiles, function (left, right)
        local leftName = string.lower(left.name)
        local rightName = string.lower(right.name)

        if leftName == rightName then
            return left.id < right.id
        end

        return leftName < rightName
    end)

    for _, profile in ipairs(sortedProfiles) do
        configProfileIds[profile.name] = profile.id
        configProfileNames[profile.id] = profile.name
        table.insert(choices, profile.name)
    end

    return choices
end

GetSelectedAbilityConfigProfileName = function ()
    local profile, profileId = FancyActionBar.GetSelectedAbilityConfigProfile()

    if profile == nil then
        return ""
    end

    configProfileNames[profileId] = profile.name

    return profile.name
end

UpdateAbilityConfigProfileControls = function ()
    if IsConsoleUI() then
        return
    end
    local selectedProfileName = GetSelectedAbilityConfigProfileName()
    local profileDropdown = WM:GetControlByName("Ability_Config_Profile_Dropdown")
    local selectedProfileEditbox = WM:GetControlByName("Selected_Ability_Config_Profile_Editbox")
    local newProfileEditbox = WM:GetControlByName("New_Ability_Config_Profile_Editbox")

    if profileDropdown then
        profileDropdown:UpdateChoices(GetAbilityConfigProfileChoices())
        profileDropdown.dropdown:SetSelectedItem(selectedProfileName)
    end

    if selectedProfileEditbox then
        selectedProfileEditbox.editbox:SetText(selectedProfileName)
    end

    if newProfileEditbox then
        newProfileEditbox.editbox:SetText(newConfigProfileName)
    end
end

function FancyActionBar.RefreshSelectedAbilityConfigProfile()
    FancyActionBar.BuildAbilityConfig()
    FancyActionBar.SetExternalBuffTracking()
    FancyActionBar.RefreshEffectWidgets()
    FancyActionBar.RefreshSlottedAbilityConfigurations()
    ResetUpdateSettings()
end

local function SelectAbilityConfigProfileByName(profileName)
    local profileId = configProfileIds[profileName]

    if profileId == nil then
        return
    end

    if FancyActionBar.SetSelectedAbilityConfigProfile(profileId) then
        FancyActionBar.RefreshSelectedAbilityConfigProfile()
    end
end

function FancyActionBar.SetSelectedAbilityConfigProfileName(profileName)
    local _, profileId = FancyActionBar.GetSelectedAbilityConfigProfile()
    local renamed, actualName = FancyActionBar.SetAbilityConfigProfileName(profileId, profileName)

    if renamed then
        CHAT_ROUTER:AddSystemMessage("Renamed ability config profile to: " .. actualName)
        UpdateAbilityConfigProfileControls()
    end
end

function FancyActionBar.GetNewAbilityConfigProfileName()
    return newConfigProfileName
end

function FancyActionBar.SetNewAbilityConfigProfileName(profileName)
    newConfigProfileName = profileName or ""
end

function FancyActionBar.IsCreateAbilityConfigProfileDisabled()
    return (newConfigProfileName:match("^%s*(.-)%s*$") or "") == ""
end

local function CreateAbilityConfigProfileFromMenu()
    local profileId, profileName = FancyActionBar.CreateAbilityConfigProfile(newConfigProfileName)

    if profileId then
        newConfigProfileName = ""
        CHAT_ROUTER:AddSystemMessage("Created ability config profile: " .. profileName)
        FancyActionBar.RefreshSelectedAbilityConfigProfile()
    end
end

function FancyActionBar.DuplicateSelectedAbilityConfigProfile()
    local profile, profileId = FancyActionBar.GetSelectedAbilityConfigProfile()
    local duplicatedProfileId, duplicatedProfileName

    if profile == nil or profileId == nil then
        return
    end

    duplicatedProfileId, duplicatedProfileName = FancyActionBar.DuplicateAbilityConfigProfile(profileId)
    if duplicatedProfileId then
        CHAT_ROUTER:AddSystemMessage("Duplicated ability config profile to: " .. duplicatedProfileName)
        FancyActionBar.RefreshSelectedAbilityConfigProfile()
    end
end

function FancyActionBar.DeleteSelectedAbilityConfigProfile()
    local profile, profileId = FancyActionBar.GetSelectedAbilityConfigProfile()

    if profile == nil or profileId == nil then
        return
    end

    if FancyActionBar.DeleteAbilityConfigProfile(profileId) then
        CHAT_ROUTER:AddSystemMessage("Deleted ability config profile: " .. profile.name)
        FancyActionBar.RefreshSelectedAbilityConfigProfile()
    end
end

---
--- @param track integer
--- @param ability integer | string
--- @param effect integer
local function UpdateEffectForAbility(track, ability, effect)
    local config, craftedId, scriptKey
    local customConfig = FancyActionBar.GetAbilityConfigChanges()
    local extractedAbilityId, extractedScriptKey = ability:match("^(%d+)%-(.+)$")
    --- @cast extractedAbilityId integer
    --- @cast extractedScriptKey string
    local hadScriptKey = extractedScriptKey ~= nil
    if not extractedAbilityId then
        extractedAbilityId = ability:match("^(%d+)$")
    end
    extractedAbilityId = assert(tonumber(extractedAbilityId))
    craftedId = GetAbilityCraftedAbilityId(extractedAbilityId)

    -- These "track" options need to be updated to check if the ability is a crafted ability and then apply the effect to the correct scriptKey
    if track == 0 then -- UNTESTED
        if craftedId ~= 0 then
            local scripts = extractedScriptKey and { extractedScriptKey:match("^(%d+)_(%d*)_(%d*)$") } or { GetCraftedAbilityActiveScriptIds(craftedId) }
            scriptKey = (scripts[1] or 0) .. "_" .. (scripts[2] or 0) .. "_" .. (scripts[3] or 0)
            if hadScriptKey and scriptKey ~= "0_0_0" then
                config = { [2] = { [scriptKey] = false } }
            else
                config = false
            end
        else
            config = false
        end
    elseif track == 1 then -- reset data for skill effect, not working properly?
        config = customConfig[extractedAbilityId]
        if craftedId ~= 0 then
            local scripts = extractedScriptKey and { extractedScriptKey:match("^(%d+)_(%d*)_(%d*)$") } or { GetCraftedAbilityActiveScriptIds(craftedId) }
            scriptKey = (scripts[1] or 0) .. "_" .. (scripts[2] or 0) .. "_" .. (scripts[3] or 0)
            if hadScriptKey and scriptKey ~= "0_0_0" then
                config[2][scriptKey] = nil
                if next(config[2]) == nil then
                    config[2] = nil
                end
                if next(config) == nil then
                    config = nil
                end
            else
                config[1] = nil
                if next(config) == nil then
                    config = nil
                end
            end
        else
            config = nil
            --   config = {}
        end
    elseif track == 2 then -- set new skill effect
        config = customConfig[extractedAbilityId] or {}
        if craftedId ~= 0 then
            local scripts = extractedScriptKey and { extractedScriptKey:match("^(%d+)_(%d*)_(%d*)$") } or { GetCraftedAbilityActiveScriptIds(craftedId) }
            scriptKey = (scripts[1] or 0) .. "_" .. (scripts[2] or 0) .. "_" .. (scripts[3] or 0)
            if scriptKey ~= "0_0_0" then
                if not config[2] then
                    config[2] = {}
                end

                config[2][scriptKey] = { effect }
            else
                config[1] = effect
            end
        else
            config[1] = effect
        end
    end

    customConfig[extractedAbilityId] = config

    FancyActionBar.BuildAbilityConfig()
    FancyActionBar.SlotCurrentAbilityConfiguration(extractedAbilityId)
    ResetUpdateSettings()
end

local function IsChangePossible()
    local possible = true

    if (skillToEditID == 0 or skillEditType == -1 or (skillEditType > 1 and effectToTrackID == 0)) then
        possible = false
    end

    return not possible
end

local function FormatSkillUpdateMessage()
    local newEffect = 0
    local newEffectName = ""
    local extractedAbilityId, extractedScriptKey = skillToEditID:match("^(%d+)%-(.+)$")
    if not extractedAbilityId then
        extractedAbilityId = skillToEditID:match("^(%d+)$")
    end
    extractedAbilityId = tonumber(extractedAbilityId)

    local craftedId = GetAbilityCraftedAbilityId(extractedAbilityId)

    if craftedId ~= 0 then
        local scripts = extractedScriptKey and { extractedScriptKey:match("^(%d+)_(%d*)_(%d*)$") } or { GetCraftedAbilityActiveScriptIds(craftedId) }
        SetCraftedAbilityScriptSelectionOverride(tonumber(craftedId), tonumber(scripts[1]), tonumber(scripts[2]), tonumber(scripts[3]))
        skillToEditID = extractedAbilityId .. "-" .. scripts[1] .. "_" .. scripts[2] .. "_" .. scripts[3]
        skillToEditName = GetCraftedAbilityDisplayName(craftedId) .. " [" .. GetCraftedAbilityScriptDisplayName(scripts[1]) .. "/" .. GetCraftedAbilityScriptDisplayName(scripts[2]) .. "/" .. GetCraftedAbilityScriptDisplayName(scripts[3]) .. "]"
    end

    if skillEditType > 0 then
        if skillEditType == 1 then
            local old = FancyActionBar.abilityConfig[extractedAbilityId]
            if old ~= nil then
                if old ~= false then
                    if type(old) == "table" then
                        if extractedScriptKey and old[2] and old[2][extractedScriptKey] then
                            newEffect = old[2][extractedScriptKey][1]
                            newEffectName = (tonumber(newEffect) and tonumber(newEffect) > 0) and GetAbilityName(newEffect) or ""
                            ResetCraftedAbilityScriptSelectionOverride()
                        else
                            newEffect = old[1] or extractedAbilityId
                            newEffectName = (tonumber(newEffect) and tonumber(newEffect) > 0) and GetAbilityName(newEffect) or ""
                        end
                    else
                        newEffect = extractedAbilityId
                        newEffectName = (tonumber(newEffect) and tonumber(newEffect) > 0) and GetAbilityName(newEffect) or ""
                    end
                end
            else
                if GetAbilityDuration(extractedAbilityId) > 0 then
                    newEffect = extractedAbilityId
                    newEffectName = (tonumber(newEffect) and tonumber(newEffect) > 0) and GetAbilityName(newEffect) or ""
                end
            end
        elseif skillEditType == 2 then
            newEffect = effectToTrackID
            newEffectName = (tonumber(newEffect) and tonumber(newEffect) > 0) and GetAbilityName(newEffect) or ""
        end
    end

    local message = ""

    if tonumber(newEffect) > 0 then
        message = zo_strformat("Updating |cffa31a<<1>>|r (|cffffff<<2>>|r) effect to: |cffa31a<<3>>|r (|cffffff<<4>>|r)", skillToEditName, skillToEditID, newEffectName, newEffect)
    else
        message = zo_strformat("Tracking of |cffa31a<<1>>|r is now disabled.", skillToEditName)
    end
    if craftedId then
        ResetCraftedAbilityScriptSelectionOverride()
    end

    return message
end

local function ValidateSkillChange()
    local valid = true

    if (skillToEditID == 0 or skillEditType == -1 or (skillEditType > 1 and effectToTrackID == 0)) then
        valid = false
    end

    if valid then
        CHAT_ROUTER:AddSystemMessage(FormatSkillUpdateMessage())

        UpdateEffectForAbility(skillEditType, skillToEditID, effectToTrackID)
    else
        CHAT_ROUTER:AddSystemMessage("Failed to update effect")
    end
end

local function GetHideOnNoTargetForId(id)
    local hide = false

    local list = FancyActionBar.GetHideOnNoTargetList()

    if list[id] then
        return list[id]
        -- if IsValidId(skillToEditID) then
        -- hide = true
        -- end
    end

    -- return hide
end

local function SetHideOnNoTargetForId(hide)
    if CV.useAccountWide then
        SV.hideOnNoTargetList[skillToEditID] = hide
        -- if not hide then
        --   if SV.hideOnNoTargetList[skillToEditID] then
        --     SV.hideOnNoTargetList[skillToEditID] = nil
        --   end
        -- else
        --   SV.hideOnNoTargetList[skillToEditID] = true
        -- end
    else
        CV.hideOnNoTargetList[skillToEditID] = hide
        -- if not hide then
        --   if CV.hideOnNoTargetList[skillToEditID] then
        --     CV.hideOnNoTargetList[skillToEditID] = nil
        --   end
        -- else
        --   CV.hideOnNoTargetList[skillToEditID] = true
        -- end
    end

    FancyActionBar.constants.hideOnNoTargetList[skillToEditID] = hide

    local e = FancyActionBar.effects[skillToEditID]
    if e and e.isDebuff then
        e.hideOnNoTarget = hide
    end

    -- if hide
    -- then FancyActionBar.constants.hideOnNoTargetList[skillToEditID] = nil
    -- else FancyActionBar.constants.hideOnNoTargetList[skillToEditID] = true end

    FancyActionBar.UpdateHideOnNoTargetForSkill(skillToEditID, hide)
end

local function DisableChangeHideOnNoTargetForId(id)
    if FancyActionBar.abilityConfig[id] then
        return false
    else
        return true
    end
    -- if IsValidId(skillToEditID) then return false else return true end
end

function FancyActionBar.SetHideOnNoTargetGlobalSetting(option)
    if CV.useAccountWide
    then
        SV.hideOnNoTargetGlobal = option
    else
        CV.hideOnNoTargetGlobal = option
    end

    FancyActionBar.constants.hideOnNoTargetGlobal = option

    for id, effect in pairs(FancyActionBar.effects) do
        if effect and effect.isDebuff and FancyActionBar.constants.hideOnNoTargetList[id] == nil then
            effect.hideOnNoTarget = option
        end
    end
end

-- local function GetUpdateUsedButtonOnly()
--   if skillToEditID == 0 or not IsValidId(skillToEditID) then return false end
--
--   if CV.useAccountWide then
--     if SV.timeSlotUsedOnly[skillToEditID] == nil then return false end
--     return SV.timeSlotUsedOnly[skillToEditID]
--   end
--
--   if CV.timeSlotUsedOnly[skillToEditID] == nil then return false end
--   return CV.timeSlotUsedOnly[skillToEditID]
-- end
--
-- local function SetUpdateUsedButtonOnly(id, value)
--   if CV.useAccountWide then
--     if SV.timeSlotUsedOnly[id] == nil then
--       SV.timeSlotUsedOnly[id] = true
--     end
--     SV.timeSlotUsedOnly[id] = value
--   else
--     if CV.timeSlotUsedOnly[id] == nil then
--       CV.timeSlotUsedOnly[id] = true
--     end
--     CV.timeSlotUsedOnly[id] = value
--   end
-- end

function FancyActionBar.GetCurrentBarInfo(barIndex)
    local list = ""
    local weaponType = barIndex == 0 and FancyActionBar.weaponFront or FancyActionBar.weaponBack

    for i = 3, 8 do
        local id = FancyActionBar.GetSlotBoundAbilityId(i, barIndex)
        local craftedId = GetAbilityCraftedAbilityId(id)
        local line = "empty"
        local name = ""

        if craftedId ~= 0 and (barIndex == 0 or id > 0) then
            name = GetCraftedAbilityDisplayName(craftedId)
            local scripts = { GetCraftedAbilityActiveScriptIds(craftedId) }
            local priScript = (scripts[1] and scripts[1] ~= 0) and GetCraftedAbilityScriptDisplayName(scripts[1]) or ""
            local secScript = (scripts[2] and scripts[2] ~= 0) and GetCraftedAbilityScriptDisplayName(scripts[2]) or ""
            local terScript = (scripts[3] and scripts[3] ~= 0) and GetCraftedAbilityScriptDisplayName(scripts[3]) or ""
            line = "|cffa31a" .. name .. "|r (" .. id .. ")" .. ":" .. "\n  " .. priScript .. " (" .. tostring(scripts[1]) .. ")" .. "\n  " .. secScript .. " (" .. tostring(scripts[2]) .. ")" .. "\n  " .. terScript .. " (" .. tostring(scripts[3]) .. ")"
        elseif id > 0 then
            if FancyActionBar.barHighlightDestroFix[id] then
                name = GetAbilityName(FancyActionBar.GetCorrectedAbilityId(id, weaponType))
                line = "|cffa31a" .. name .. "|r (" .. FancyActionBar.GetCorrectedAbilityId(id, weaponType) .. ")"
            else
                name = GetAbilityName(id)
                line = "|cffa31a" .. name .. "|r (" .. id .. ")"
            end
        end

        list = list .. "\n" .. line
    end
    return list
end

function FancyActionBar.UpdateSlottedSkillsDecriptions()
    if settingsPageCreated then
        Front_Bar_List.desc:SetText(FancyActionBar.GetCurrentBarInfo(0))
        Back_Bar_List.desc:SetText(FancyActionBar.GetCurrentBarInfo(1))
    end
end

----------------------------------------------
-----------[   Label Functions   ]------------
----------------------------------------------

function FancyActionBar.GetUltValueOptions()
    local options = {}
    for mode in pairs(ultModeOptions) do
        table.insert(options, mode)
    end
    return options
end

function FancyActionBar.GetUltValueMode(ui)
    local vMode
    local mode = ui == 1 and SV.ultValueModeKB or SV.ultValueModeGP
    for option, ultMode in pairs(ultModeOptions) do
        if ultMode == mode then
            vMode = option
            break
        end
    end
    if vMode ~= nil then
        return vMode
    end
end

function FancyActionBar.DisplayUltimateSlotTimer(durationControl, duration, timerColor)
    local t = ultDisplayTime - GetFrameTimeSeconds()

    -- Ensure duration is not nil and has a default value if not provided
    duration = duration or 0.01

    -- Ensure settings variables have default values if they are nil
    local showDecimalStart = SV.showDecimalStart or 0
    local showExpireStart = SV.showExpireStart or 0
    local expireColor = SV.expireColor or { 1, 1, 1, 1 } -- Default to white color if not set

    -- Retrieve durationControl using GetControl if it's not already a valid UI element
    if type(durationControl) ~= "userdata" or not durationControl.SetText then
        durationControl = GetControl("UltimateButtonOverlay8", "Duration")
    end

    for i, overlay in pairs(FancyActionBar.ultOverlays) do
        if overlay then -- Check if overlay is not nil
            local d = overlay:GetNamedChild("Duration")
            if not d then
                local ultOverlay = FancyActionBar.CreateUltOverlay(i)
                d = ultOverlay and ultOverlay:GetNamedChild("Duration")
            end

            if d then -- Check if d is not nil
                if t <= 0 then
                    d:SetText("")
                    EM:UnregisterForUpdate(FancyActionBar.GetName() .. "UltTimer")
                else
                    -- Check if durationControl is an object with a SetText method
                    if durationControl and durationControl.SetText then
                        if SV.showDecimal and SV.showDecimal ~= "Never" and duration <= showDecimalStart then
                            durationControl:SetText(string.format("%0.1f", zo_max(0, duration)))
                        else
                            durationControl:SetText(zo_max(0, zo_ceil(duration)))
                        end

                        if duration <= showExpireStart then
                            if SV.showExpire then
                                durationControl:SetColor(unpack(expireColor))
                            end
                        else
                            durationControl:SetColor(unpack(timerColor or { 1, 1, 1, 1 })) -- Default to white color if timerColor is nil
                        end
                    else
                        -- Handle the case where durationControl is not a valid UI element
                        error("Invalid durationControl: Expected a UI element, got " .. type(durationControl))
                    end

                    d:SetText(string.format("%0.0f", t))
                end
            end
        end
    end
end

function FancyActionBar.DisplayUltimateLabelChanges()
    EM:UnregisterForUpdate(FancyActionBar.GetName() .. "UltTimer")
    ultDisplayTime = GetFrameTimeSeconds() + 30.00
    FancyActionBar.DisplayUltimateSlotTimer()
    EM:RegisterForUpdate(FancyActionBar.GetName() .. "UltTimer", 100, FancyActionBar.DisplayUltimateSlotTimer)
end

function FancyActionBar.DisplayQuickSlotTimer()
    local d = FancyActionBar.qsOverlay:GetNamedChild("Duration")
    local t = qsDisplayTime - GetFrameTimeSeconds()

    if t <= 0 then
        d:SetText("")
        EM:UnregisterForUpdate(FancyActionBar.GetName() .. "QSTimer")
    else
        d:SetText(string.format("%0.0f", t))
    end
end

function FancyActionBar.DisplayQuickSlotLabelChanges()
    EM:UnregisterForUpdate(FancyActionBar.GetName() .. "QSTimer")
    qsDisplayTime = GetFrameTimeSeconds() + 5
    FancyActionBar.DisplayQuickSlotTimer()
    EM:RegisterForUpdate(FancyActionBar.GetName() .. "QSTimer", 100, FancyActionBar.DisplayQuickSlotTimer)
end

----------------------------------------------
---------[   Actionbar Position   ]-----------
----------------------------------------------
function FancyActionBar.SaveCurrentLocation()
    if not FancyActionBar.wasMoved then
        return
    end
    local x = FAB_Mover:GetLeft()
    local y = FAB_Mover:GetTop()
    if SV.abMove == nil then
        SV.abMove = {}
    end
    -- if IsInGamepadPreferredMode() then
    if FancyActionBar.style == 2 then
        SV.abMove.gp.prevX = x
        SV.abMove.gp.prevY = y
        SV.abMove.gp.enable = true
    else
        SV.abMove.kb.prevX = x
        SV.abMove.kb.prevY = y
        SV.abMove.kb.enable = true
    end
end

function FancyActionBar.ReanchorMover()
    local x = ACTION_BAR:GetLeft()
    local y = ACTION_BAR:GetTop()
    FAB_Mover:ClearAnchors()
    FAB_Mover:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y, FAB_Mover:GetResizeToFitConstrains())
end

function FancyActionBar.RefreshMoverSize()
    local w, h = ACTION_BAR:GetDimensions()
    FAB_Mover:SetDimensions(w, h)
end

----------------------------------------------
----------------[   Other   ]-----------------
----------------------------------------------

function FancyActionBar.ToggleFrameType() end -- never redirect shared gamepad tooltip textures

function FancyActionBar.RefreshMenuAfterUIPresetApply(abilityDataApplied)
    if not FancyActionBar.InMenu() then
        return
    end

    FancyActionBar.ToggleFrameType()
    FancyActionBar.UpdateTextures()

    if abilityDataApplied then
        ParseBlacklist(SV.externalBlackList, externalBlacklistConfigData)
        ParseBlacklist(SV.multiTargetBlacklist, multiTargetBlacklistConfigData)
        ParseBlacklist(SV.parentTimeBlacklist, parentTimeBlacklistConfigData)
        FancyActionBar.RefreshEffectWidgetChoices()
    end
end

local function ApplyOverlayUIPresetSettings(settings)
    for key, value in pairs(settings) do
        if not presetIgnoreKeys[key] and not presetAlwaysIgnoreKeys[key] then
            SV[key] = FancyActionBar.CopyPresetValue(value)
        end
    end
end

function FancyActionBar.OnExternalUIPresetsChanged()
    if SV == nil then
        return
    end

    if selectedPresetName ~= "None"
        and not FancyActionBar.IsReservedUIPresetName(selectedPresetName)
        and FancyActionBar.GetUserUIPresetByName(selectedPresetName) == nil
    then
        selectedPresetName = "None"
        applyUIPresetIncludeAbilityData = false
    end

    FancyActionBar.UpdateUIPresetControls()
end

function FancyActionBar.SetUIPreset(presetName)
    if presetName == nil or presetName == "" or presetName == "None" then
        return
    end

    local abilityDataApplied = false
    local builtInData = FancyActionBar.GetBuiltInPresetData(presetName)

    if builtInData then
        ApplyOverlayUIPresetSettings(builtInData)
    else
        local external = FancyActionBar.GetExternalUIPresetByName(presetName)
        if external then
            ApplyOverlayUIPresetSettings(external.settings)
        else
            local presetInfo = FancyActionBar.GetUserUIPresetByName(presetName)
            if presetInfo == nil or presetInfo.settings == nil then
                return
            end

            FancyActionBar.ApplyUserUIPresetSettings(presetInfo.settings, presetInfo.includes or {}, applyUIPresetIncludeAbilityData)
            abilityDataApplied = applyUIPresetIncludeAbilityData
                and FancyActionBar.PresetHasStoredAbilityData(presetInfo.settings, presetInfo.includes)
        end
    end

    FancyActionBar.RefreshAfterPresetApply(abilityDataApplied)
    FancyActionBar.RefreshMenuAfterUIPresetApply(abilityDataApplied)
end

function FancyActionBar.SetDarkUI() end -- never redirect shared game/UI assets

function FancyActionBar.SetDefaultAbilityFrame() end -- keep native frame resources

function FancyActionBar.CheckDeathState()
    if (IsUnitDead("player") and SV.showDeath) then
        ACTION_BAR:SetHidden(false)
    end
end

if FAB_GCD == nil then
    FAB_GCD = GetControl("FAB_GCD")
end
-------------------------------------------------------------------------------
------------------------------[    Addon Menu    ]-----------------------------
-------------------------------------------------------------------------------
function FancyActionBar.BuildMenu(sv, cv, defaults)
    SV = sv
    CV = cv
end

-------------------------------------------------------------------------------
-----------------------------[   Player Settings   ]---------------------------
-------------------------------------------------------------------------------
function FancyActionBar.UpdateTextures() end -- scoped templates only

function FancyActionBar.HideHotkeys(hide)
    -- Fixed JH mode: suppress binding text regardless of the native gamepad template.
    local function hideLabel(label)
        if not label then return end
        label:SetHidden(true)
        label:SetAlpha(0)
        if ZO_Keybindings_UnregisterLabelForBindingUpdate then
            ZO_Keybindings_UnregisterLabelForBindingUpdate(label)
        end
    end
    local function hideButtonKeys(button)
        if not button then return end
        hideLabel(button.buttonText)
        if button.leftKey then button.leftKey:SetHidden(true);button.leftKey:SetAlpha(0) end
        if button.rightKey then button.rightKey:SetHidden(true);button.rightKey:SetAlpha(0) end
    end
    for i = MIN_INDEX, ULT_INDEX do hideButtonKeys(ZO_ActionBar_GetButton(i)) end
    hideButtonKeys(ZO_ActionBar_GetButton(ULT_INDEX, HOTBAR_CATEGORY_COMPANION))
    hideButtonKeys(ZO_ActionBar_GetButton(QS_INDEX, HOTBAR_CATEGORY_QUICKSLOT_WHEEL))
    for _, name in ipairs({"ActionButton8LeftKeybind","ActionButton8RightKeybind",
        "CompanionUltimateButtonLeftKeybind","CompanionUltimateButtonRightKeybind"}) do
        local key = _G[name]
        if key then key:SetHidden(true);key:SetAlpha(0) end
    end
end

function FancyActionBar.SetMarker(value)
    if SV.showMarker ~= true then
        return
    end
    SetFloatingMarkerInfo(MAP_PIN_TYPE_AGGRO, SV.markerSize, FAB_MARKER, FAB_MARKER, true, true)
    SetFloatingMarkerGlobalAlpha(1)
end

function FancyActionBar.ConfigureFrames()
    if not FancyActionBar.style then
        FancyActionBar.UpdateStyle()
    end
    -- ZO_CenterScreenAnnouncementLine.smallCombinedIconFrame
    -- ZO_CenterScreenAnnouncementLine.iconControlFrame

    if BUI then -- revert all this nonsense with no options or global access to prevent it initially.
        for i = 3, 9 do
            local name = "ActionButton" .. i
            local frame = _G[name]
            if frame then
                local edge = _G[name .. "Edge"]
                if edge then
                    edge:SetHidden(true)
                    edge:SetAlpha(0)
                end

                local backdrop = frame:GetNamedChild("Backdrop")
                if backdrop then
                    backdrop:SetAlpha(1)
                end

                local bg = frame:GetNamedChild("BG")
                if bg then
                    bg:SetHidden(false)
                end

                if i == 8 then
                    backdrop = frame:GetNamedChild("Frame")
                    if backdrop then
                        backdrop:SetAlpha(1)
                    end
                end
            end
        end
    end

    local function HideFrames(hide)
        for i, overlay in pairs(FancyActionBar.overlays) do
            local frame = overlay:GetNamedChild("Frame")
            if frame then
                frame:SetHidden(hide)
            end
        end
        for i, overlay in pairs(FancyActionBar.ultOverlays) do
            local frame = overlay:GetNamedChild("Frame")
            if frame then
                frame:SetHidden(hide)
            end
        end
    end

    if FancyActionBar.style == 2 then
        HideFrames(true)
        if FancyActionBar.qsOverlay and FancyActionBar.qsOverlay.frame then
            FancyActionBar.qsOverlay.frame:SetHidden(true)
        end
    else
        if not SV.showFrames then
            HideFrames(true)
            if FancyActionBar.qsOverlay and FancyActionBar.qsOverlay.frame then
                FancyActionBar.qsOverlay.frame:SetHidden(true)
            end
        else
            HideFrames(false)
            if FancyActionBar.qsOverlay and FancyActionBar.qsOverlay.frame then
                FancyActionBar.qsOverlay.frame:SetHidden(false)
            end
            FancyActionBar.SetFrameColor()
        end
    end
    FancyActionBar.SetDefaultAbilityFrame()
    FancyActionBar.ToggleFrameType()
    FancyActionBar.SetUltFrameAlpha()
    FancyActionBar.RefreshHotbarPresentation(nil, false)
end

function FancyActionBar.SetFrameColor()
    if FancyActionBar.style == 2 then
        return
    end

    if FancyActionBar.style == 1 then
        for i, overlay in pairs(FancyActionBar.overlays) do
            local frame = overlay:GetNamedChild("Frame")
            frame:SetColor(unpack(SV.frameColor))
        end
        for i, overlay in pairs(FancyActionBar.ultOverlays) do
            local frame = overlay:GetNamedChild("Frame")
            frame:SetColor(unpack(SV.frameColor))
        end
        FancyActionBar.qsOverlay.frame:SetColor(unpack(SV.frameColor))
        --[[     if GetDisplayName() == "@dack_janiels" then
      local s = GetControl("ZO_SynergyTopLevel");
      local c = s:GetNamedChild("Container");
      local i = c:GetNamedChild("Icon");
      local e = i:GetNamedChild("Edge");
      e:SetColor(unpack(SV.frameColor));
    end; ]]
    end
end

function FancyActionBar.ApplyTimerFont()
    local name, size, outline = FancyActionBar.GetCurrentFont()
    local font = FormatOverlayFont(name, size, outline)

    for i = MIN_INDEX, MAX_INDEX do
        local overlay = FancyActionBar.overlays[i]
        local timer = overlay:GetNamedChild("Duration")

        timer:SetFont(font)
        timer:SetHidden(false)

        overlay = FancyActionBar.overlays[i + SLOT_INDEX_OFFSET]
        timer = overlay:GetNamedChild("Duration")

        timer:SetFont(font)
        timer:SetHidden(false)
    end
end

function FancyActionBar.AdjustTimerY()
    local y = sliderOffsetToAnchorY(FancyActionBar.constants.duration.y)
    local frontBarOffset = FancyActionBar.constants.duration.frontOffset or 0
    local backBarOffset = FancyActionBar.constants.duration.backOffset or 0

    for i = MIN_INDEX, MAX_INDEX do
        local overlay = FancyActionBar.overlays[i]
        local timer = overlay:GetNamedChild("Duration")

        timer:ClearAnchors()
        timer:SetAnchor(BOTTOM, overlay, BOTTOM, 0, y - frontBarOffset)

        overlay = FancyActionBar.overlays[i + SLOT_INDEX_OFFSET]
        timer = overlay:GetNamedChild("Duration")

        timer:ClearAnchors()
        timer:SetAnchor(BOTTOM, overlay, BOTTOM, 0, y - backBarOffset)
    end
end

function FancyActionBar.ApplyStackFont()
    local name, size, outline = FancyActionBar.GetCurrentStackFont()
    local font = FormatOverlayFont(name, size, outline)

    for i = MIN_INDEX, ULT_INDEX do
        local overlay = FancyActionBar.GetOverlay(i)
        local stack = overlay:GetNamedChild("Stacks")

        stack:SetFont(font)
        stack:SetHidden(false)

        overlay = FancyActionBar.GetOverlay(i + SLOT_INDEX_OFFSET)
        stack = overlay:GetNamedChild("Stacks")

        stack:SetFont(font)
        stack:SetHidden(false)
    end
end

function FancyActionBar.ApplyStackPosition()
    local stackX = FancyActionBar.constants.stacks.x
    local stackY = FancyActionBar.constants.stacks.y
    -- so moving slider in setting will move stack the same direction
    local x = stackX - 40

    for i = MIN_INDEX, ULT_INDEX do
        local overlay = FancyActionBar.GetOverlay(i)
        local stack = overlay:GetNamedChild("Stacks")

        stack:ClearAnchors()
        stack:SetAnchor(TOPRIGHT, overlay, TOPRIGHT, x, stackY)

        overlay = FancyActionBar.GetOverlay(i + SLOT_INDEX_OFFSET)
        stack = overlay:GetNamedChild("Stacks")

        stack:ClearAnchors()
        stack:SetAnchor(TOPRIGHT, overlay, TOPRIGHT, x, stackY)
    end
end

function FancyActionBar.ApplyTargetFont()
    local name, size, outline = FancyActionBar.GetCurrentTargetFont()
    local font = FormatOverlayFont(name, size, outline)

    for i = MIN_INDEX, ULT_INDEX do
        local overlay = FancyActionBar.GetOverlay(i)
        local target = overlay:GetNamedChild("Targets")

        target:SetFont(font)
        target:SetHidden(false)

        overlay = FancyActionBar.GetOverlay(i + SLOT_INDEX_OFFSET)
        target = overlay:GetNamedChild("Targets")

        target:SetFont(font)
        target:SetHidden(false)
    end
end

function FancyActionBar.ApplyTargetPosition()
    local targetX = FancyActionBar.constants.targets.x
    local targetY = FancyActionBar.constants.targets.y
    -- so moving slider in setting will move target the same direction

    for i = MIN_INDEX, ULT_INDEX do
        local overlay = FancyActionBar.GetOverlay(i)
        local target = overlay:GetNamedChild("Targets")

        target:ClearAnchors()
        target:SetAnchor(TOPLEFT, overlay, TOPLEFT, targetX, targetY)

        overlay = FancyActionBar.GetOverlay(i + SLOT_INDEX_OFFSET)
        target = overlay:GetNamedChild("Targets")

        target:ClearAnchors()
        target:SetAnchor(TOPLEFT, overlay, TOPLEFT, targetX, targetY)
    end
end

function FancyActionBar:AdjustQuickSlotTimer()
    local qs = self.constants.qs
    local qsOverlay = self.qsOverlay
    local d = qsOverlay:GetNamedChild("Duration")
    d:ClearAnchors()
    d:SetAnchor(CENTER, qsOverlay, CENTER, qs.x, sliderOffsetToAnchorY(qs.y))
end

function FancyActionBar.ApplyQuickSlotFont()
    local name, size, type, stackName, stackSize, stackType = FancyActionBar.GetCurrentQuickSlotTimerFont()

    if FancyActionBar.qsOverlay then
        FancyActionBar.qsOverlay:GetNamedChild("Duration"):SetFont(FormatOverlayFont(name, size, type))
    end

    local QSB = GetControl("QuickslotButton")
    QSB:GetNamedChild("CountText"):SetFont(FormatOverlayFont(stackName, stackSize, stackType))
    QSB:GetNamedChild("CountText"):SetColor(unpack(FancyActionBar.useGamepadActionBar and SV.qsStackColorGP or SV.qsStackColorKB))
end

function FancyActionBar.AdjustUltTimer(sample)
    local duration = FancyActionBar.constants.ult.duration
    local x = duration.x
    local y = sliderOffsetToAnchorY(duration.y)

    for i, overlay in pairs(FancyActionBar.ultOverlays) do
        if overlay then
            local durationControl = overlay:GetNamedChild("Duration")
            durationControl:ClearAnchors()
            durationControl:SetAnchor(CENTER, overlay, CENTER, x, y)
            if inMenu and sample then
                FancyActionBar.DisplayUltimateLabelChanges()
            end
        end
    end
end

function FancyActionBar.ApplyUltFont(sample)
    local name, size, outline = FancyActionBar.GetCurrentUltFont()
    local font = FormatOverlayFont(name, size, outline)

    for i, overlay in pairs(FancyActionBar.ultOverlays) do
        if overlay then
            overlay:GetNamedChild("Duration"):SetFont(font)
        end
    end

    if sample then
        FancyActionBar.DisplayUltimateLabelChanges()
    end
end

function FancyActionBar.AdjustUltValue()
    local valueCfg = FancyActionBar.constants.ult.value
    for i, overlay in pairs(FancyActionBar.ultOverlays) do
        if overlay and i < 30 then
            anchorUltValueControl(overlay, valueCfg.x, valueCfg.y)
        end
    end
end

function FancyActionBar.AdjustCompanionUltValue()
    local companionCfg = FancyActionBar.constants.ult.companion
    anchorUltValueControl(FancyActionBar.ultOverlays[ULT_INDEX + COMPANION_INDEX_OFFSET], companionCfg.x, companionCfg.y)
end

function FancyActionBar.ApplyUltValueFont()
    local name, size, outline = FancyActionBar.GetCurrentUltValueFont()
    local font = FormatOverlayFont(name, size, outline)

    for i, overlay in pairs(FancyActionBar.ultOverlays) do
        if overlay then
            local l = overlay:GetNamedChild("Value")
            if l then
                l:SetFont(font)
            end
        end
    end
end

function FancyActionBar.ApplyUltValueColor()
    local color = FancyActionBar.constants.ult.value.color

    for i, overlay in pairs(FancyActionBar.ultOverlays) do
        if overlay then
            overlay:GetNamedChild("Value"):SetColor(unpack(color))
        end
    end
end

function FancyActionBar.UpdateUltValueMode()
    local e = FancyActionBar.constants.ult.value.show
    local c = FancyActionBar.constants.ult.companion.show
    local current, max, effectiveMax

    if e then
        current, max, effectiveMax = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
        FancyActionBar.UpdateUltimateValueLabels(true, current)
    end

    if c then
        current, max, effectiveMax = GetUnitPower("companion", COMBAT_MECHANIC_FLAGS_ULTIMATE)
        FancyActionBar.UpdateUltimateValueLabels(false, current)
    end
end

local function OnCombatEnter()
    if (IsUnitInCombat("player") and not FancyActionBar.inCombat) then
        FancyActionBar.inCombat = true
        FAB_GCD:SetHidden(false)
        EM:RegisterForUpdate(FancyActionBar.GetName() .. "GCD", 20, FancyActionBar.UpdateGCD)
    else
        if FancyActionBar.inCombat then
            FancyActionBar.inCombat = false
            FAB_GCD:SetHidden(true)
            EM:UnregisterForUpdate(FancyActionBar.GetName() .. "GCD")
        end
    end
end

function FancyActionBar.ToggleGCD() end -- deliberately disabled

function FancyActionBar.UpdateGCDSize()
    FAB_GCD:SetDimensions(SV.gcd.sizeX, SV.gcd.sizeY)
    FAB_GCD.frame:SetDimensions(SV.gcd.sizeX + 5, SV.gcd.sizeY + 5)
end

function FancyActionBar.SetupGCD()
    if FAB_GCD.frame then
        FancyActionBar.UpdateGCDSize()
        FAB_GCD:ClearAnchors()
        FAB_GCD:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, SV.gcd.x, SV.gcd.y, FAB_GCD:GetResizeToFitConstrains())
        return
    end

    FAB_GCD:SetClampedToScreen(true)
    FAB_GCD:SetHidden(true)
    FAB_GCD:SetDimensions(SV.gcd.sizeX, SV.gcd.sizeY)
    FAB_GCD:SetMouseEnabled(true)
    FAB_GCD:SetMovable(true)
    FAB_GCD:SetAlpha(1)
    FAB_GCD:ClearAnchors()

    local f = CreateControl("$(parent)Frame", FAB_GCD, CT_TEXTURE)
    f:SetTexture(FAB_FRAME)
    f:SetDimensions(SV.gcd.sizeX + 5, SV.gcd.sizeY + 5)
    f:SetAnchor(CENTER, FAB_GCD, CENTER, 0, 0)
    f:SetColor(unpack(SV.gcd.frameColor))
    f:SetDrawLevel(4)

    local b = CreateControlFromVirtual("$(parent)BG", FAB_GCD, "FAB_BG")
    b:SetCenterColor(0, 0, 0, 0.4)
    b:SetEdgeColor(0, 0, 0, 1)
    b:SetDrawLevel(1)

    local l = CreateControlFromVirtual("$(parent)Fill", FAB_GCD, "FAB_Fill")
    l:SetCenterColor(unpack(SV.gcd.fillColor))
    l:SetEdgeColor(unpack(SV.gcd.fillColor))
    l:SetDrawLevel(2)

    FAB_GCD.frame = f
    FAB_GCD.bg = b
    FAB_GCD.fill = l

    FAB_GCD:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, SV.gcd.x, SV.gcd.y, FAB_GCD:GetResizeToFitConstrains())
end

function FancyActionBar.SetMoved(moved)
    FancyActionBar.wasMoved = moved
end

function FancyActionBar.UndoMove()
    local prevX, prevY
    if FancyActionBar.style == 2 then
        prevX = SV.abMove.gp.prevX
        prevY = SV.abMove.gp.prevY
    else
        prevX = SV.abMove.kb.prevX
        prevY = SV.abMove.kb.prevY
    end
    FancyActionBar.SaveCurrentLocation()
    ACTION_BAR:ClearAnchors()
    ACTION_BAR:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, prevX, prevY)
    FancyActionBar.ReanchorMover()
    FancyActionBar.SaveMoverPosition()
    FAB_Mover:SetHidden(not FancyActionBar.IsUnlocked())
end

local function SyncMoveConstants(x, y, enable)
    local move = FancyActionBar.constants and FancyActionBar.constants.move
    if not move then
        return
    end

    if x ~= nil then
        move.x = x
    end
    if y ~= nil then
        move.y = y
    end
    if enable ~= nil then
        move.enable = enable
    end
end

local function PersistMoveSettings(x, y, enable)
    local moveSV = FancyActionBar.style == 2 and SV.abMove.gp or SV.abMove.kb
    if not moveSV then
        return
    end

    if x ~= nil then
        moveSV.x = x
    end
    if y ~= nil then
        moveSV.y = y
    end
    if enable ~= nil then
        moveSV.enable = enable
    end

    SyncMoveConstants(x, y, enable)
end

local function ApplyDefaultActionBarAnchor(d)
    if IsConsoleUI() then
        local posX = (GuiRoot:GetWidth() - ACTION_BAR:GetWidth()) / 2 + (d.x or 0)
        local posY = GuiRoot:GetHeight() - ACTION_BAR:GetHeight() + (d.y or -75)
        ACTION_BAR:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, posX, posY)
    else
        ACTION_BAR:SetAnchor(BOTTOM, GuiRoot, BOTTOM, d.x or 0, d.y or 0)
    end
end

function FancyActionBar.ResetMoveActionBar()
    local _, d = FancyActionBar:GetMovableVarsForUI()
    FancyActionBar.SaveCurrentLocation()
    ACTION_BAR:ClearAnchors()
    ApplyDefaultActionBarAnchor(d)

    PersistMoveSettings(d.x, d.y, false)
    FancyActionBar.SetMoved(false)
    FancyActionBar.ReanchorMover()
    FancyActionBar.RefreshMoverSize()
    FAB_Mover:SetHidden(not FancyActionBar.IsUnlocked())
end

function FancyActionBar.CenterActionBar(horiz, vert)
    FancyActionBar.SaveCurrentLocation()
    local x = FAB_Mover:GetLeft()
    local y = FAB_Mover:GetTop()

    if vert then
        local height = ACTION_BAR:GetHeight()
        y = zo_floor((GuiRoot:GetHeight() - height) / 2) + 8
    end

    if horiz then
        local width = ACTION_BAR:GetWidth()
        x = zo_floor((GuiRoot:GetWidth() - width) / 2)
    end

    ACTION_BAR:ClearAnchors()
    ACTION_BAR:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
    FancyActionBar.ReanchorMover()
    FancyActionBar.SaveMoverPosition()
    FAB_Mover:SetHidden(not FancyActionBar.IsUnlocked())
end

function FancyActionBar.ToggleMover(enableMove)
    if enableMove == true then
        unlocked = enableMove
        -- FancyActionBar.RefreshMoverSize()
        FancyActionBar.ReanchorMover()
        FancyActionBar.SaveCurrentLocation()
        FAB_Mover:SetHidden(false)
        FAB_Mover:SetMovable(true)
        FAB_Mover:SetMouseEnabled(true)
    elseif enableMove == false then
        unlocked = enableMove
        FAB_Mover:SetHidden(true)
        FAB_Mover:SetMovable(false)
        FAB_Mover:SetMouseEnabled(false)
        FancyActionBar.ReanchorMover()
    end
end

function FancyActionBar.MoveActionBar()
    local v, d = FancyActionBar:GetMovableVarsForUI()
    FancyActionBar.SetMoved(v.enable or false)

    ACTION_BAR:ClearAnchors()

    if v.enable then
        local screenWidth = GuiRoot:GetWidth()
        local screenHeight = GuiRoot:GetHeight()
        local barWidth = ACTION_BAR:GetWidth()
        local barHeight = ACTION_BAR:GetHeight()

        local padding = 20
        local x = zo_clamp(v.x, -barWidth + padding, screenWidth - padding)
        local y = zo_clamp(v.y, -barHeight + padding, screenHeight - padding)

        ACTION_BAR:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
    else
        ApplyDefaultActionBarAnchor(d)
    end
end

function FancyActionBar.SaveGCDPosition()
    if SV.gcd == nil then
        SV.gcd = {}
    end
    SV.gcd.x = FAB_GCD:GetLeft()
    SV.gcd.y = FAB_GCD:GetTop()
end

function FancyActionBar.SaveMoverPosition()
    local x = FAB_Mover:GetLeft()
    local y = FAB_Mover:GetTop()

    PersistMoveSettings(x, y, true)

    if Azurah then UpdateAzurahDb() end

    if BUI and BUI.Vars["ZO_ActionBar1"] then
        BUI.Vars["ZO_ActionBar1"][1] = TOPLEFT
        BUI.Vars["ZO_ActionBar1"][2] = TOPLEFT
        BUI.Vars["ZO_ActionBar1"][3] = x
        BUI.Vars["ZO_ActionBar1"][4] = y
    end

    if LUIE and LUIE.SV["ZO_ActionBar1"] then
        LUIE.SV["ZO_ActionBar1"][1] = x
        LUIE.SV["ZO_ActionBar1"][2] = y
    end

    ACTION_BAR:ClearAnchors()
    ACTION_BAR:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
    FancyActionBar.SetMoved(true)
end

function FancyActionBar.ConsoleMoveActionBarViaMover(x, y, movedX, movedY)
    local oldX = FAB_Mover:GetLeft()
    local oldY = FAB_Mover:GetTop()
    local v, d = FancyActionBar:GetMovableVarsForUI()
    local screenWidth = GuiRoot:GetWidth()
    local screenHeight = GuiRoot:GetHeight()
    local barWidth = ACTION_BAR:GetWidth()
    local barHeight = ACTION_BAR:GetHeight()

    local newX, newY

    -- Convert slider offset from BOTTOM anchor base to TOPLEFT anchor position
    local baseX = (screenWidth - barWidth) / 2 + d.x
    local baseY = screenHeight - barHeight + d.y

    newX = movedX and (baseX + x) or oldX
    newY = movedY and (baseY + y) or oldY

    ACTION_BAR:ClearAnchors()
    ACTION_BAR:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, newX, newY)

    FancyActionBar.ReanchorMover()
    FancyActionBar.SaveMoverPosition()
end

local frameDimensionsCache = {}
function FancyActionBar.GetAnchorRelativeToScreen(frame, constants, scale, barYOffset)
    local left, top, right, bottom

    -- Check if the frame's dimensions are already in the cache
    if frameDimensionsCache[frame] then
        local cached = frameDimensionsCache[frame]
        left = cached.left
        top = cached.top
        right = cached.right
        bottom = cached.bottom
    else
        -- If not in cache, get the dimensions and store them
        left, top                   = frame:GetLeft(), frame:GetTop()
        right, bottom               = frame:GetRight(), frame:GetBottom()
        frameDimensionsCache[frame] =
        {
            left = left,
            top = top,
            right = right,
            bottom = bottom
        }
    end

    local rootW, rootH = GuiRoot:GetWidth(), GuiRoot:GetHeight()
    local abTop, abHeight = ACTION_BAR:GetTop(), ACTION_BAR:GetHeight()
    local offsetFactor = (bottom - top) + (constants.dimensions / 2) * (IsConsoleUI() and 0.1 or FancyActionBar.useGamepadActionBar and 1.5 or 1)
    local rootDiff = rootH - (abTop + (abHeight / scale) * 2) + (((barYOffset / scale) / 2) + (offsetFactor * scale)) * scale
    local point = 0
    local x, y
    -- Calculate the position based on the frame's position relative to GuiRoot
    -- special case for Magicka/Stamina frames to keep 'expansion' alignment (provided by Garkin, via Azurah)
    if (frame == ZO_PlayerAttributeMagicka) then
        x     = right - rootW
        y     = ((bottom + top - rootH) / 2) - rootDiff
        point = RIGHT
    elseif (frame == ZO_PlayerAttributeStamina) then
        x     = left
        y     = ((bottom + top - rootH) / 2) - rootDiff
        point = LEFT
    else
        x = (left + right) / 2 - rootW / 2
        y = ((bottom + top - rootH) / 2) - rootDiff
        point = CENTER
    end
    return ZO_Anchor:New(point, GuiRoot, point, x, y)
end

local healthOrig, synergyOrig
function FancyActionBar.RepositionElements()
    if FancyActionBar.wasMoved and not SV.forceReposition then return end
    if Azurah then return end

    local c = FancyActionBar.GetConstants()
    local scale = FancyActionBar.GetScale()
    local barYOffset = FancyActionBar.useGamepadActionBar and SV.barYOffsetGP or SV.barYOffsetKB
    if not healthOrig then
        healthOrig = ZO_PlayerAttributeHealth:GetTop()
    end

    if SV.moveHealthBar then
        local anchor = FancyActionBar.GetAnchorRelativeToScreen(ZO_PlayerAttributeHealth, c, scale, barYOffset)
        ZO_PlayerAttributeHealth:ClearAnchors()
        anchor:Set(ZO_PlayerAttributeHealth)

        if SV.moveResourceBars then
            local magAnchor = FancyActionBar.GetAnchorRelativeToScreen(ZO_PlayerAttributeMagicka, c, scale, barYOffset)
            ZO_PlayerAttributeMagicka:ClearAnchors()
            magAnchor:Set(ZO_PlayerAttributeMagicka)

            local stamAnchor = FancyActionBar.GetAnchorRelativeToScreen(ZO_PlayerAttributeStamina, c, scale, barYOffset)
            ZO_PlayerAttributeStamina:ClearAnchors()
            stamAnchor:Set(ZO_PlayerAttributeStamina)
        end
    end

    if SV.moveBuffs then
        ZO_BuffDebuffTopLevelSelfContainer:ClearAnchors()
        ZO_BuffDebuffTopLevelSelfContainer:SetAnchor(CENTER, ZO_PlayerAttributeHealth, CENTER, 0, -c.dimensions)
    end

    if SV.moveSynergy then
        local synergyControl = GetControl("ZO_SynergyTopLevel")
        if synergyControl then
            local _, _, _, _, offsetX, offsetY = synergyControl:GetAnchor(BOTTOM)
            if not synergyOrig then
                synergyOrig = offsetY
            end
            local healthTop = ZO_PlayerAttributeHealth:GetTop()
            local newY = synergyOrig + (healthTop - healthOrig - c.dimensions)
            synergyControl:ClearAnchors()
            synergyControl:SetAnchor(BOTTOM, GuiRoot, BOTTOM, offsetX, newY)
        end
    end
end

local function PlayerDeath(oldState, newState)
    if newState == SCENE_SHOWN then
        ACTION_BAR:SetHidden(false)
    else
        if not inMenu and IsUnitDead("player") then
            ACTION_BAR:SetHidden(true)
        end
    end
end

function FancyActionBar.ApplyDeathStateOption() end -- preserve other HUD listeners

function FancyActionBar.UpdateScale(s)
    local scale = s
    ACTION_BAR:SetScale(scale)
    FancyActionBar.RefreshMoverSize()
end

function FancyActionBar.InitializeScreenResizeHandler()
    local function OnScreenResize()
        local v, d = FancyActionBar:GetMovableVarsForUI()
        if v.enable then
            local screenWidth = GuiRoot:GetWidth()
            local screenHeight = GuiRoot:GetHeight()
            local barWidth = ACTION_BAR:GetWidth()
            local barHeight = ACTION_BAR:GetHeight()

            local relativeX = v.x / screenWidth
            local relativeY = v.y / screenHeight

            local padding = 20
            local newX = zo_clamp(relativeX * screenWidth, -barWidth + padding, screenWidth - padding)
            local newY = zo_clamp(relativeY * screenHeight, -barHeight + padding, screenHeight - padding)

            ACTION_BAR:ClearAnchors()
            ACTION_BAR:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, newX, newY)
            if newX ~= v.x or newY ~= v.y then
                PersistMoveSettings(newX, newY)
            end
        else
            ACTION_BAR:ClearAnchors()
            ApplyDefaultActionBarAnchor(d)
        end
        FancyActionBar.ReanchorMover()
    end

    EVENT_MANAGER:RegisterForEvent("FancyActionBar_ScreenResize", EVENT_SCREEN_RESIZED, OnScreenResize)
end
