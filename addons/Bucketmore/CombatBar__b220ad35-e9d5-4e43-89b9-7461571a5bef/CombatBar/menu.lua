--- @class (partial) CombatBar
local CombatBar = CombatBar
local LAM = LibAddonMenu2
local LMP = LibMediaProvider
local EM = GetEventManager()
local WM = GetWindowManager()
local GetAbilityDuration = CombatBar.GetAbilityDuration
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
local framesHidden = false
local CB_FRAME = "/CombatBar/texture/abilityFrame64_up.dds"
local CB_NO_FRAME_DOWN = "/CombatBar/texture/abilitynoframe64_down.dds"
local CB_BLANK = "/CombatBar/texture/blank.dds"
local CB_MARKER = "/CombatBar/texture/redarrow.dds"
local CB_BG = "/CombatBar/texture/button_bg.dds"
local CB_BD_EDGE = "/CombatBar/texture/CustomEdge.dds"
local CB_BD_CENTER = "/CombatBar/texture/CustomCenter.dds"
local CB_Fonts =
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
-- ドロップダウンの表示名(日本語)と保存値(内部値)を分離。保存値は元のFancy Action Bar+と同一。
local FONT_STYLE_VALUES = { "normal", "outline", "shadow", "soft-shadow-thick", "soft-shadow-thin", "thick-outline" }
local FONT_STYLE_NAMES = { "標準", "縁取り", "影", "やわらかい影(太)", "やわらかい影(細)", "太い縁取り" }
local DECIMAL_VALUES = { "Always", "Expire", "Never" }
local DECIMAL_NAMES = { "常に", "終了時", "表示しない" }
local ultModeOptions =
{
    ["現在値"] = 1,
    ["現在値 / コスト(動的)"] = 2,
    ["現在値 / コスト(固定)"] = 3,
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
    [0] = "無効にする",
    [1] = "リセット",
    [2] = "新しいID",
}
local skillEditValues =
{
    [""] = -1,
    ["無効にする"] = 0,
    ["リセット"] = 1,
    ["新しいID"] = 2,
}
local changedSkillIds = {}
local changedSkillStrings = {}
local selectedChangedSkill = 0
local effectWidgetAbilityId = 0
local effectWidgetAbilityName = ""
local effectWidgetScale = 1
local effectWidgetActiveAlphaDefault = CombatBar.defaultSettings.effectWidgetActiveAlphaDefault
local effectWidgetInactiveAlphaDefault = CombatBar.defaultSettings.effectWidgetInactiveAlphaDefault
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
local effectWidgetNames = { "== ウィジェットを選択 ==" }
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

local selectedPresetName = "なし"
local selectedUserUIPresetId = nil
local newUIPresetName = ""
local renameUIPresetName = ""
local saveUIPresetIncludeAbilityConfig = false
local saveUIPresetIncludeExternalBlacklist = false
local saveUIPresetIncludeMultiTargetBlacklist = false
local saveUIPresetIncludeParentTimeBlacklist = false
local saveUIPresetIncludeEffectWidgets = false
local applyUIPresetIncludeAbilityData = false

local builtInUIPresets = CombatBar.GetBuiltInUIPresets()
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

function CombatBar.CopyPresetValue(value)
    if type(value) == "table" then
        return ZO_DeepTableCopy(value)
    end

    return value
end

function CombatBar.InferPresetIncludes(settings)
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

function CombatBar.PresetHasStoredAbilityData(settings, includes)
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

function CombatBar.InMenu()
    return inMenu
end

function CombatBar.GetFonts()
    local fonts = {}

    -- Add built-in fonts
    for k in pairs(CB_Fonts) do
        table.insert(fonts, k)
    end

    -- Add fonts from LibMediaProvider if available
    if LMP then
        for _, fontName in pairs(LMP:List(LMP.MediaType.FONT)) do
            -- Only add if we don't already have this font
            if not CB_Fonts[fontName] then
                CB_Fonts[fontName] = LMP:Fetch(LMP.MediaType.FONT, fontName)
                table.insert(fonts, fontName)
            end
        end
    end

    return fonts
end

local function FormatOverlayFont(fontName, size, outline)
    local path = CB_Fonts[fontName]
    if not path and LMP and fontName and fontName ~= "" then
        path = LMP:Fetch(LMP.MediaType.FONT, fontName)
        if path then
            CB_Fonts[fontName] = path
        end
    end
    return (path or CB_Fonts["Univers 67"]) .. "|" .. size .. "|" .. outline
end

function CombatBar.EnsureUserUIPresets()
    CombatBar.EnsureUserUIPresetsStored(SV)

    for presetId, preset in pairs(SV.userUIPresets) do
        if type(preset) ~= "table" then
            SV.userUIPresets[presetId] = nil
        else
            if type(preset.name) ~= "string" or preset.name:match("^%s*$") then
                preset.name = "プリセット " .. tostring(presetId)
            end

            if type(preset.settings) ~= "table" then
                preset.settings = {}
            end

            if type(preset.includes) ~= "table" then
                preset.includes = CombatBar.InferPresetIncludes(preset.settings)
            end
        end
    end
end

function CombatBar.GetPresets()
    local presets = {}

    for _, preset in ipairs(builtInUIPresets) do
        table.insert(presets, preset[1])
    end

    for _, name in ipairs(CombatBar.GetExternalUIPresetNames()) do
        table.insert(presets, name)
    end

    CombatBar.EnsureUserUIPresets()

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
        if not CombatBar.IsReservedUIPresetName(preset.name) then
            table.insert(presets, preset.name)
        end
    end

    return presets
end

function CombatBar.GetCharacterScopedSavedVarsForPreset()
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

function CombatBar.GetPresetSavedVarsForGroup(groupName)
    if characterScopedPresetGroups[groupName] then
        return CombatBar.GetCharacterScopedSavedVarsForPreset()
    end

    return SV
end

function CombatBar.GetPresetDefaultValue(key, groupName)
    if characterScopedPresetGroups[groupName] and CombatBar.defaultCharacter[key] ~= nil then
        return CombatBar.defaultCharacter[key]
    end

    return CombatBar.defaultSettings[key]
end

function CombatBar.PresetValuesEqual(left, right)
    if left == right then
        return true
    end

    if type(left) ~= "table" or type(right) ~= "table" then
        return false
    end

    for key, leftValue in pairs(left) do
        if not CombatBar.PresetValuesEqual(leftValue, right[key]) then
            return false
        end
    end

    for key, rightValue in pairs(right) do
        if left[key] == nil and not CombatBar.PresetValuesEqual(nil, rightValue) then
            return false
        end
    end

    return true
end

function CombatBar.StorePresetValueIfDifferent(settings, key, value, groupName)
    if not CombatBar.PresetValuesEqual(value, CombatBar.GetPresetDefaultValue(key, groupName)) then
        settings[key] = CombatBar.CopyPresetValue(value)
    end
end

function CombatBar.GetUniqueUIPresetName(presetName, ignoredPresetId)
    local trimmedName = type(presetName) == "string" and presetName:match("^%s*(.-)%s*$") or ""
    local candidateName
    local suffix = 2

    if trimmedName == "" then
        return nil
    end

    if CombatBar.IsReservedUIPresetName(trimmedName) then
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

function CombatBar.GetUserUIPresetChoices()
    local choices = {}
    local sortedPresets = {}

    CombatBar.EnsureUserUIPresets()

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

function CombatBar.GetSelectedUserUIPresetName()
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

function CombatBar.SetSelectedUserUIPreset(presetName)
    selectedUserUIPresetId = nil

    for presetId, preset in pairs(SV.userUIPresets) do
        if preset.name == presetName then
            selectedUserUIPresetId = presetId
            break
        end
    end

    renameUIPresetName = presetName or ""
end

function CombatBar.UpdateUIPresetControls()
    if IsConsoleUI() then
        return
    end

    local presetDropdown = WM:GetControlByName("UI_Preset_Dropdown")
    if presetDropdown then
        local choices = CombatBar.GetPresets()
        presetDropdown:UpdateChoices(choices, nil, CombatBar.GetPresetTooltips(choices))
        presetDropdown.dropdown:SetSelectedItem(selectedPresetName)
    end

    local manageDropdown = WM:GetControlByName("UI_Preset_Manage_Dropdown")
    if manageDropdown then
        manageDropdown:UpdateChoices(CombatBar.GetUserUIPresetChoices())
        manageDropdown.dropdown:SetSelectedItem(CombatBar.GetSelectedUserUIPresetName())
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

function CombatBar.CaptureCurrentUIPresetSettings()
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

    for key in pairs(CombatBar.defaultSettings) do
        if not presetAlwaysIgnoreKeys[key] and not presetOptionalKeys[key] then
            CombatBar.StorePresetValueIfDifferent(settings, key, SV[key])
        end
    end

    for groupName, groupKeys in pairs(presetOptionalIncludeGroups) do
        includes[groupName] = includeOptions[groupName] or false

        if includeOptions[groupName] then
            local sourceVars = CombatBar.GetPresetSavedVarsForGroup(groupName)

            for key in pairs(groupKeys) do
                CombatBar.StorePresetValueIfDifferent(settings, key, sourceVars[key], groupName)
            end
        end
    end

    return {
        settings = settings,
        includes = includes,
    }
end

function CombatBar.ApplyUserUIPresetSettings(settings, includes, applyAbilityData)
    for key, defaultValue in pairs(CombatBar.defaultSettings) do
        if not presetAlwaysIgnoreKeys[key] and not presetOptionalKeys[key] then
            local value = settings[key]
            if value == nil then
                value = defaultValue
            end
            SV[key] = CombatBar.CopyPresetValue(value)
        end
    end

    for groupName, groupKeys in pairs(presetOptionalIncludeGroups) do
        if includes[groupName] and applyAbilityData then
            local targetVars = CombatBar.GetPresetSavedVarsForGroup(groupName)

            for key in pairs(groupKeys) do
                if settings[key] ~= nil then
                    targetVars[key] = CombatBar.CopyPresetValue(settings[key])
                end
            end
        end
    end
end

function CombatBar.GetUserUIPresetByName(presetName)
    CombatBar.EnsureUserUIPresets()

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

function CombatBar.SelectedPresetIncludesAbilityData()
    local presetInfo = CombatBar.GetUserUIPresetByName(selectedPresetName)
    if presetInfo == nil then
        return false
    end

    return CombatBar.PresetHasStoredAbilityData(presetInfo.settings, presetInfo.includes)
end

function CombatBar.IsSaveUIPresetDisabled()
    return (newUIPresetName:match("^%s*(.-)%s*$") or "") == ""
end

function CombatBar.SaveCurrentUIPreset()
    CombatBar.EnsureUserUIPresets()

    local trimmedName = newUIPresetName:match("^%s*(.-)%s*$") or ""
    if trimmedName == "" then
        return
    end

    if CombatBar.IsReservedUIPresetName(trimmedName) then
        CHAT_ROUTER:AddSystemMessage("そのプリセット名は内蔵または外部提供のプリセット用に予約されています。")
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
        presetName = CombatBar.GetUniqueUIPresetName(trimmedName)
        if presetName == nil then
            return
        end

        presetId = SV.nextUIPresetId
        while SV.userUIPresets[presetId] do
            presetId = presetId + 1
        end
        SV.nextUIPresetId = presetId + 1
    end

    local capturedPreset = CombatBar.CaptureCurrentUIPresetSettings()
    local userUIPresets = CombatBar.EnsureUserUIPresetsStored(SV)

    userUIPresets[presetId] =
    {
        name = presetName,
        settings = capturedPreset.settings,
        includes = capturedPreset.includes,
    }

    newUIPresetName = ""
    selectedUserUIPresetId = presetId
    renameUIPresetName = presetName
    CHAT_ROUTER:AddSystemMessage("UIプリセットを保存しました: " .. presetName)
    CombatBar.UpdateUIPresetControls()
end

function CombatBar.RenameSelectedUIPreset()
    CombatBar.EnsureUserUIPresets()

    if selectedUserUIPresetId == nil then
        return
    end

    local preset = SV.userUIPresets[selectedUserUIPresetId]
    if preset == nil then
        return
    end

    local presetName, failureReason = CombatBar.GetUniqueUIPresetName(renameUIPresetName, selectedUserUIPresetId)
    if presetName == nil then
        if failureReason == "reserved" then
            CHAT_ROUTER:AddSystemMessage("そのプリセット名は内蔵または外部提供のプリセット用に予約されています。")
        end
        return
    end

    preset.name = presetName
    renameUIPresetName = presetName
    CHAT_ROUTER:AddSystemMessage("UIプリセット名を変更しました: " .. presetName)
    CombatBar.UpdateUIPresetControls()
end

function CombatBar.DeleteSelectedUIPreset()
    CombatBar.EnsureUserUIPresets()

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
        selectedPresetName = "なし"
    end

    CHAT_ROUTER:AddSystemMessage("UIプリセットを削除しました: " .. deletedName)
    CombatBar.UpdateUIPresetControls()
end

function CombatBar.IsManageUIPresetDisabled()
    return selectedUserUIPresetId == nil
end

function CombatBar.GetDecimalOptions()
    local options = {}
    for k in pairs(decimalOptions) do
        table.insert(options, k)
    end
    return options
end

function CombatBar.IsUnlocked()
    return unlocked
end

-------------------------------------------------------------------------------
-----------------------------[   Font Functions   ]---------------------------
-------------------------------------------------------------------------------

---
--- @return string font
--- @return integer size
--- @return string outline
function CombatBar.GetCurrentFont()
    local c = CombatBar.constants.duration
    return c.font, c.size, c.outline
end

---
--- @return string font
--- @return integer size
--- @return string outline
function CombatBar.GetCurrentStackFont()
    local c = CombatBar.constants.stacks
    return c.font, c.size, c.outline
end

---
--- @return string font
--- @return integer size
--- @return string outline
function CombatBar.GetCurrentTargetFont()
    local c = CombatBar.constants.targets
    return c.font, c.size, c.outline
end

---
--- @return string font
--- @return integer size
--- @return string outline
--- @return string stackFont
--- @return integer stackSize
--- @return string stackOutline
function CombatBar.GetCurrentQuickSlotTimerFont()
    local c = CombatBar.constants.qs
    return c.font, c.size, c.outline, c.stackFont, c.stackSize, c.stackOutline
end

---
--- @return string font
--- @return integer size
--- @return string outline
function CombatBar.GetCurrentUltFont()
    local c = CombatBar.constants.ult.duration
    return c.font, c.size, c.outline
end

---
--- @return string font
--- @return integer size
--- @return string outline
function CombatBar.GetCurrentUltValueFont()
    local c = CombatBar.constants.ult.value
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
    value:ClearAnchors()
    value:SetAnchor(BOTTOMRIGHT, overlay, BOTTOMRIGHT, x, sliderOffsetToAnchorY(offsetY))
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
            or CombatBar.useGamepadActionBar and Azurah.db.uiData.keyboard["ZO_ActionBar1"]
            or (CombatBar.style == 1 and Azurah.db.uiData.keyboard["ZO_ActionBar1"]))
    then
        Azurah:RecordUserData("ZO_ActionBar1", TOPLEFT, CombatBar.constants.move.x, CombatBar.constants.move.y,
            CombatBar.GetScale())
    end
end

local function RefreshBarLayout(locked)
    locked = SV.hideLockedBar and locked
    CombatBar.ApplyActiveHotbarGeometry(nil, locked)
    CombatBar.RefreshAdjacentSlots(locked)
end

local function overlayVisualSetting(assign)
    return function (...)
        assign(...)
        CombatBar.PaintAbilityOverlays()
    end
end

local function geometrySetting(assign)
    return function (...)
        assign(...)
        local _, locked = GetActiveWeaponPairInfo()
        RefreshBarLayout(locked)
        CombatBar.RefreshHotbarPresentation(nil, false)
    end
end

local function OnBarScaleChanged()
    local c = CombatBar.constants
    if c and SV.abScaling then
        local ab = SV.abScaling[c.mode == 2 and "gp" or "kb"]
        if ab then
            c.abScale.enable = ab.enable
            c.abScale.scale = ab.scale
        end
    end
    CombatBar.SetScale()
    local _, locked = GetActiveWeaponPairInfo()
    RefreshBarLayout(locked)
    if Azurah then UpdateAzurahDb() end
    CombatBar.ApplyPosition()
    CombatBar.ReanchorMover()
    CombatBar.RefreshMoverSize()
end

----------------------------------------------
----------[ Blacklist ID Parsing ]------------
----------------------------------------------
local function ParseBlacklist(blacklist, blacklistConfigData)
    for id, _ in pairs(blacklist) do
        local name = GetAbilityName(id) or "不明なスキル"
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
        CHAT_ROUTER:AddSystemMessage("|cffffff" .. id .. " は有効なIDではありません。")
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
        CHAT_ROUTER:AddSystemMessage("ブラックリストに登録するスキルを更新しました: " .. blacklistConfigData.skillToBlacklistName)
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
    if string == "== スキルを選択 ==" or string == "" or string == nil then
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
    local default = "== スキルを選択 =="
    table.insert(list, default)

    for id, _ in pairs(blacklist) do
        local name = GetAbilityName(id) or "不明なスキル"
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
        CHAT_ROUTER:AddSystemMessage("ブラックリストへの登録に失敗しました: " .. blacklistConfigData.skillToBlacklistName)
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
    CHAT_ROUTER:AddSystemMessage('|cffffff' .. id .. ' は有効なIDではありません。')
    skillToBlacklistID   = 0
    skillToBlacklistName = ''
    WM:GetControlByName('SkillToBlacklistTitle').desc:SetText('')
    return
  end

  if tonumber(id) then
    skillToBlacklistID   = tonumber(id)
    skillToBlacklistName = GetAbilityName(skillToBlacklistID)
    CHAT_ROUTER:AddSystemMessage('ブラックリストに登録するスキルを更新しました: ' .. skillToBlacklistName .. ' (' .. skillToBlacklistID .. ')' )
    WM:GetControlByName('SkillToBlacklistTitle').desc:SetText(skillToBlacklistName)
  end
end

local function GetSelectedBlacklist()
  if blacklistedSkillIds[selectedBlacklist] then
    return blacklistedSkillIds[selectedBlacklist]
  end
end

local function SetSelectedBlacklist(string)

  if string == '== スキルを選択 ==' or string == '' or string == nil then return end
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
  local default = '== スキルを選択 =='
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
    local cfg = CombatBar.GetAbilityConfig()
    local cstcgf = CombatBar.GetAbilityConfigChanges()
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
                    name = "無効"
                else
                    name = "追跡なし"
                end
            else
                local a = effect[1] ~= nil and effect[1] or id
                if a == false then
                    name = "無効"
                else
                    name = GetAbilityName(a) .. " (" .. a .. ")"
                end
            end
        elseif effect == true then
            name = GetAbilityName(id) .. " (" .. id .. ")"
        elseif effect == false then
            name = "無効"
        else
            name = "追跡なし"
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
    local default = "== スキルを選択 =="
    local changes = CombatBar.GetAbilityConfigChanges()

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
                        str = str .. " (無効)"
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
                            scribedStr = scribedStr .. " (無効)"
                        else
                            scribedStr = scribedStr .. " (追跡なし)"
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
                str = str .. " (無効)"
            else
                str = str .. " (追跡なし)"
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
    local skill = "== スキルを選択 =="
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
            CHAT_ROUTER:AddSystemMessage("|cffffff" .. id .. " は有効なIDではありません。")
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
        CHAT_ROUTER:AddSystemMessage("編集するスキルを更新しました: " .. skillToEditName .. scriptsStr .. " (" .. skillToEditID .. ")")
        if not IsConsoleUI() then
            WM:GetControlByName("SkillToEditTitle").desc:SetText(skillToEditName)
        end
    else
        skillToEditID = extractedAbilityId
        skillToEditName = GetAbilityName(tonumber(skillToEditID))
        CHAT_ROUTER:AddSystemMessage("編集するスキルを更新しました: " .. skillToEditName .. " (" .. skillToEditID .. ")")
        if not IsConsoleUI() then
            WM:GetControlByName("SkillToEditTitle").desc:SetText(skillToEditID)
        end
    end
end

local function SetEffectToTrackID(id)
    local isValid = IsValidId(id)
    if id == "" or not isValid then
        if id ~= "" then
            CHAT_ROUTER:AddSystemMessage("|cffffff" .. id .. " は有効なIDではありません。")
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

        CHAT_ROUTER:AddSystemMessage("追跡する効果を更新しました: " .. effectToTrackName .. " (" .. effectToTrackID .. ")")
        if not IsConsoleUI() then
            WM:GetControlByName("EffectToTrackTitle").desc:SetText(effectToTrackName)
        end
    end
end

local function SetChangedSkillToEdit(string)
    if string == "== スキルを選択 ==" then
        return
    end
    if changedSkillIds[string] then
        selectedChangedSkill = changedSkillIds[string]
        SetSkillToEditID(tostring(selectedChangedSkill))
    end
end

function CombatBar.RefreshEffectWidgetChoices()
    local widgets = CombatBar.GetCharacterScopedSavedVarsForPreset().effectWidgets
    effectWidgetNames = { "== ウィジェットを選択 ==" }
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
        if left == "== ウィジェットを選択 ==" then
            return true
        end
        if right == "== ウィジェットを選択 ==" then
            return false
        end
        return string.lower(left) < string.lower(right)
    end)

    if selectedEffectWidget ~= 0 and not effectWidgetNameById[selectedEffectWidget] then
        selectedEffectWidget = 0
    end
end

function CombatBar.GetEffectWidgetAbilityId()
    return effectWidgetAbilityId > 0 and tostring(effectWidgetAbilityId) or ""
end

function CombatBar.GetEffectWidgetAbilityName()
    return effectWidgetAbilityName ~= "" and "|cffa31a" .. effectWidgetAbilityName .. "|r" or ""
end

function CombatBar.RefreshEffectWidgetSettingControls()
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

function CombatBar.RefreshEffectWidgetDropdownSelection(updateChoices)
    if not IsConsoleUI() then
        local widgetDropdown = WM:GetControlByName("Configured_Widgets_Dropdown")
        if updateChoices then
            widgetDropdown:UpdateChoices(effectWidgetNames)
        end
        widgetDropdown.dropdown:SetSelectedItem(effectWidgetNameById[selectedEffectWidget] or "== ウィジェットを選択 ==")
    end
end

function CombatBar.ApplyEffectWidgetState(widget)
    if not widget then
        return
    end
    effectWidgetScale = tonumber(widget.scale) or 1
    effectWidgetActiveAlpha = zo_clamp(tonumber(widget.activeAlpha) or effectWidgetActiveAlphaDefault, 0, 1)
    effectWidgetInactiveAlpha = zo_clamp(tonumber(widget.inactiveAlpha) or effectWidgetInactiveAlphaDefault, 0, 1)
    effectWidgetAllowExternal = widget.allowExternal == true
    effectWidgetExternalOnly = widget.externalOnly == true
end

function CombatBar.SetEffectWidgetAbilityId(value)
    if value == "" or not IsValidId(value) then
        if value ~= "" then
            CHAT_ROUTER:AddSystemMessage("|cffffff" .. tostring(value) .. " は有効なIDではありません。")
        end
        selectedEffectWidget = 0
        effectWidgetAbilityId = 0
        effectWidgetAbilityName = ""
        effectWidgetAllowExternal = false
        effectWidgetExternalOnly = false
        CombatBar.RefreshEffectWidgetDropdownSelection(false)
        CombatBar.RefreshEffectWidgetSettingControls()
        return
    end

    local id = tonumber(value)

    effectWidgetAbilityId = id
    effectWidgetAbilityName = GetAbilityName(id)
    local widget = CombatBar.GetCharacterScopedSavedVarsForPreset().effectWidgets[id]
    if widget then
        selectedEffectWidget = id
        CombatBar.ApplyEffectWidgetState(widget)
    else
        selectedEffectWidget = 0
        effectWidgetAllowExternal = false
        effectWidgetExternalOnly = false
    end

    CombatBar.RefreshEffectWidgetDropdownSelection(false)
    CombatBar.RefreshEffectWidgetSettingControls()
end

function CombatBar.GetSelectedEffectWidgetName()
    return effectWidgetNameById[selectedEffectWidget] or "== ウィジェットを選択 =="
end

function CombatBar.SetSelectedEffectWidget(value)
    if not value or value == "" or value == "== ウィジェットを選択 ==" then
        selectedEffectWidget = 0
    else
        local abilityId = effectWidgetIdByName[value]
        if abilityId then
            selectedEffectWidget = abilityId
            effectWidgetAbilityId = abilityId
            effectWidgetAbilityName = GetAbilityName(abilityId)
            CombatBar.ApplyEffectWidgetState(CombatBar.GetCharacterScopedSavedVarsForPreset().effectWidgets[abilityId])
        end
    end
    CombatBar.RefreshEffectWidgetSettingControls()
end

function CombatBar.GetCurrentEffectWidgetId()
    if selectedEffectWidget ~= 0 then
        return selectedEffectWidget
    end
    if effectWidgetAbilityId > 0 then
        return effectWidgetAbilityId
    end
    return 0
end

function CombatBar.GetCurrentEffectWidget()
    local abilityId = CombatBar.GetCurrentEffectWidgetId()
    if abilityId == 0 then
        return 0, nil
    end
    return abilityId, CombatBar.GetCharacterScopedSavedVarsForPreset().effectWidgets[abilityId]
end

function CombatBar.IsEffectWidgetActionDisabled()
    return CombatBar.GetCurrentEffectWidgetId() == 0
end

function CombatBar.GetCurrentEffectWidgetScale()
    local _, widget = CombatBar.GetCurrentEffectWidget()
    if widget then
        return tonumber(widget.scale) or 1
    end
    return tonumber(effectWidgetScale) or 1
end

function CombatBar.GetCurrentEffectWidgetActiveAlpha()
    local _, widget = CombatBar.GetCurrentEffectWidget()
    if widget then
        local value = tonumber(widget.activeAlpha)
        if value then
            return zo_clamp(value, 0, 1)
        end
    end
    return zo_clamp(tonumber(effectWidgetActiveAlpha) or effectWidgetActiveAlphaDefault, 0, 1)
end

function CombatBar.GetCurrentEffectWidgetInactiveAlpha()
    local _, widget = CombatBar.GetCurrentEffectWidget()
    if widget then
        local value = tonumber(widget.inactiveAlpha)
        if value then
            return zo_clamp(value, 0, 1)
        end
    end
    return zo_clamp(tonumber(effectWidgetInactiveAlpha) or effectWidgetInactiveAlphaDefault, 0, 1)
end

function CombatBar.SetEffectWidgetScaleValue(value)
    local scale
    if value == "" then
        scale = 1
    else
        scale = tonumber(value)
        if scale == nil then
            CHAT_ROUTER:AddSystemMessage("|cffffff" .. tostring(value) .. " はウィジェットの拡大率として無効です。")
            return
        end
    end

    effectWidgetScale = scale

    local abilityId, widget = CombatBar.GetCurrentEffectWidget()
    if abilityId ~= 0 and widget then
        widget.scale = scale
        local control = CombatBar.effectWidgetControls[abilityId]
        if control then
            control:SetScale(scale)
        end
    end
end

function CombatBar.SetEffectWidgetActiveAlphaValue(value)
    local alpha
    if value == "" then
        alpha = effectWidgetActiveAlphaDefault
    else
        alpha = tonumber(value)
        if alpha == nil then
            CHAT_ROUTER:AddSystemMessage("|cffffff" .. tostring(value) .. " はウィジェットの有効時の透明度として無効です。")
            return
        end
    end

    alpha = zo_clamp(alpha, 0, 1)
    effectWidgetActiveAlpha = alpha

    local abilityId, widget = CombatBar.GetCurrentEffectWidget()
    if abilityId ~= 0 and widget then
        widget.activeAlpha = alpha
        local control = CombatBar.effectWidgetControls[abilityId]
        if control then
            CombatBar.UpdateSingleEffectWidget(abilityId, widget, control)
        end
    end
end

function CombatBar.SetEffectWidgetInactiveAlphaValue(value)
    local alpha
    if value == "" then
        alpha = effectWidgetInactiveAlphaDefault
    else
        alpha = tonumber(value)
        if alpha == nil then
            CHAT_ROUTER:AddSystemMessage("|cffffff" .. tostring(value) .. " はウィジェットの無効時の透明度として無効です。")
            return
        end
    end

    alpha = zo_clamp(alpha, 0, 1)
    effectWidgetInactiveAlpha = alpha

    local abilityId, widget = CombatBar.GetCurrentEffectWidget()
    if abilityId ~= 0 and widget then
        widget.inactiveAlpha = alpha
        local control = CombatBar.effectWidgetControls[abilityId]
        if control then
            CombatBar.UpdateSingleEffectWidget(abilityId, widget, control)
        end
    end
end

function CombatBar.GetCurrentEffectWidgetX()
    local _, widget = CombatBar.GetCurrentEffectWidget()
    if widget and widget.x then
        return tonumber(widget.x)
    end
    return 0
end

function CombatBar.GetCurrentEffectWidgetY()
    local _, widget = CombatBar.GetCurrentEffectWidget()
    if widget and widget.y then
        return tonumber(widget.y)
    end
    return 0
end

function CombatBar.SetEffectWidgetXValue(value)
    local x = tonumber(value)
    if x == nil then
        CHAT_ROUTER:AddSystemMessage("|cffffff" .. tostring(value) .. " はウィジェットの横位置(X)として無効です。")
        return
    end
    local abilityId, widget = CombatBar.GetCurrentEffectWidget()
    if abilityId == 0 or not widget then return end
    widget.x = x
    local control = CombatBar.effectWidgetControls[abilityId]
    if control then
        local y = tonumber(widget.y) or 0
        control:ClearAnchors()
        control:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y, control:GetResizeToFitConstrains())
        CombatBar.SaveEffectWidgetPosition(abilityId)
        CombatBar.UpdateSingleEffectWidget(abilityId, widget, control)
    end
end

function CombatBar.SetEffectWidgetYValue(value)
    local y = tonumber(value)
    if y == nil then
        CHAT_ROUTER:AddSystemMessage("|cffffff" .. tostring(value) .. " はウィジェットの縦位置(Y)として無効です。")
        return
    end
    local abilityId, widget = CombatBar.GetCurrentEffectWidget()
    if abilityId == 0 or not widget then return end
    widget.y = y
    local control = CombatBar.effectWidgetControls[abilityId]
    if control then
        local x = tonumber(widget.x) or 0
        control:ClearAnchors()
        control:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y, control:GetResizeToFitConstrains())
        CombatBar.SaveEffectWidgetPosition(abilityId)
        CombatBar.UpdateSingleEffectWidget(abilityId, widget, control)
    end
end

function CombatBar.AddOrUpdateEffectWidget()
    local abilityId = CombatBar.GetCurrentEffectWidgetId()
    if abilityId == 0 then
        return
    end

    local widgets = CombatBar.GetCharacterScopedSavedVarsForPreset().effectWidgets
    local existing = widgets[abilityId]
    local allowExternal = existing and existing.allowExternal == true or effectWidgetAllowExternal == true
    local externalOnly = existing and existing.externalOnly == true or effectWidgetExternalOnly == true
    if externalOnly then
        allowExternal = true
    end
    local scale = existing and (tonumber(existing.scale) or 1) or (tonumber(effectWidgetScale) or 1)
    local activeAlpha = zo_clamp(existing and (tonumber(existing.activeAlpha) or effectWidgetActiveAlphaDefault) or (tonumber(effectWidgetActiveAlpha) or effectWidgetActiveAlphaDefault), 0, 1)
    local inactiveAlpha = zo_clamp(existing and (tonumber(existing.inactiveAlpha) or effectWidgetInactiveAlphaDefault) or (tonumber(effectWidgetInactiveAlpha) or effectWidgetInactiveAlphaDefault), 0, 1)
    CombatBar.AddEffectWidget(abilityId, allowExternal, scale, activeAlpha, inactiveAlpha)
    local widget = widgets[abilityId]
    if widget then
        widget.externalOnly = externalOnly == true
        if widget.externalOnly then
            widget.allowExternal = true
        end
        CombatBar.SetExternalBuffTracking()
    end
    selectedEffectWidget = abilityId
    effectWidgetAbilityId = abilityId
    effectWidgetAbilityName = GetAbilityName(abilityId)
    effectWidgetScale = scale
    effectWidgetActiveAlpha = activeAlpha
    effectWidgetInactiveAlpha = inactiveAlpha
    effectWidgetAllowExternal = allowExternal
    effectWidgetExternalOnly = externalOnly
    CombatBar.RefreshEffectWidgetChoices()
    CombatBar.RefreshEffectWidgetDropdownSelection(true)
    CombatBar.RefreshEffectWidgetSettingControls()
end

function CombatBar.RemoveSelectedEffectWidget()
    local abilityId = CombatBar.GetCurrentEffectWidgetId()
    if abilityId == 0 then
        return
    end

    CombatBar.RemoveEffectWidget(abilityId)
    if selectedEffectWidget == abilityId then
        selectedEffectWidget = 0
    end
    effectWidgetScale = 1
    effectWidgetActiveAlpha = effectWidgetActiveAlphaDefault
    effectWidgetInactiveAlpha = effectWidgetInactiveAlphaDefault
    effectWidgetAllowExternal = false
    effectWidgetExternalOnly = false
    CombatBar.RefreshEffectWidgetChoices()
    CombatBar.RefreshEffectWidgetDropdownSelection(true)
    CombatBar.RefreshEffectWidgetSettingControls()
end

function CombatBar.GetSelectedEffectWidgetAllowExternal()
    local _, widget = CombatBar.GetCurrentEffectWidget()
    if not widget then
        return effectWidgetAllowExternal == true
    end
    return widget.allowExternal == true
end

function CombatBar.SetSelectedEffectWidgetAllowExternal(value)
    effectWidgetAllowExternal = value == true
    if not effectWidgetAllowExternal then
        effectWidgetExternalOnly = false
    end

    local abilityId = CombatBar.GetCurrentEffectWidgetId()
    if abilityId ~= 0 then
        local widget = CombatBar.GetCharacterScopedSavedVarsForPreset().effectWidgets[abilityId]
        if widget then
            widget.allowExternal = value == true
            if not widget.allowExternal then
                widget.externalOnly = false
            end
            CombatBar.SetExternalBuffTracking()
        end
    end
    CombatBar.RefreshEffectWidgetSettingControls()
end

function CombatBar.GetSelectedEffectWidgetExternalOnly()
    local _, widget = CombatBar.GetCurrentEffectWidget()
    if not widget then
        return effectWidgetExternalOnly == true
    end
    return widget.externalOnly == true
end

function CombatBar.SetSelectedEffectWidgetExternalOnly(value)
    effectWidgetExternalOnly = value == true
    if effectWidgetExternalOnly then
        effectWidgetAllowExternal = true
    end

    local abilityId = CombatBar.GetCurrentEffectWidgetId()
    if abilityId ~= 0 then
        local widget = CombatBar.GetCharacterScopedSavedVarsForPreset().effectWidgets[abilityId]
        if widget then
            widget.externalOnly = value == true
            if widget.externalOnly then
                widget.allowExternal = true
            end
            CombatBar.SetExternalBuffTracking()
        end
    end
    CombatBar.RefreshEffectWidgetSettingControls()
end

function CombatBar.GetEffectWidgetsLocked()
    return CombatBar.GetCharacterScopedSavedVarsForPreset().effectWidgetsLocked ~= false
end

function CombatBar.SetEffectWidgetsLocked(value)
    CombatBar.GetCharacterScopedSavedVarsForPreset().effectWidgetsLocked = not value
    for _, control in pairs(CombatBar.effectWidgetControls) do
        control:SetMovable(value)
        control:SetMouseEnabled(value)
        control:SetClampedToScreen(true)
    end
    CombatBar.RefreshEffectWidgets()
    CombatBar.UpdateEffectWidgets()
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
    local profiles = CombatBar.GetAbilityConfigProfiles()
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
    local profile, profileId = CombatBar.GetSelectedAbilityConfigProfile()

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

function CombatBar.RefreshSelectedAbilityConfigProfile()
    CombatBar.BuildAbilityConfig()
    CombatBar.SetExternalBuffTracking()
    CombatBar.RefreshEffectWidgets()
    CombatBar.RefreshSlottedAbilityConfigurations()
    ResetUpdateSettings()
end

local function SelectAbilityConfigProfileByName(profileName)
    local profileId = configProfileIds[profileName]

    if profileId == nil then
        return
    end

    if CombatBar.SetSelectedAbilityConfigProfile(profileId) then
        CombatBar.RefreshSelectedAbilityConfigProfile()
    end
end

function CombatBar.SetSelectedAbilityConfigProfileName(profileName)
    local _, profileId = CombatBar.GetSelectedAbilityConfigProfile()
    local renamed, actualName = CombatBar.SetAbilityConfigProfileName(profileId, profileName)

    if renamed then
        CHAT_ROUTER:AddSystemMessage("スキル設定プロファイル名を変更しました: " .. actualName)
        UpdateAbilityConfigProfileControls()
    end
end

function CombatBar.GetNewAbilityConfigProfileName()
    return newConfigProfileName
end

function CombatBar.SetNewAbilityConfigProfileName(profileName)
    newConfigProfileName = profileName or ""
end

function CombatBar.IsCreateAbilityConfigProfileDisabled()
    return (newConfigProfileName:match("^%s*(.-)%s*$") or "") == ""
end

local function CreateAbilityConfigProfileFromMenu()
    local profileId, profileName = CombatBar.CreateAbilityConfigProfile(newConfigProfileName)

    if profileId then
        newConfigProfileName = ""
        CHAT_ROUTER:AddSystemMessage("スキル設定プロファイルを作成しました: " .. profileName)
        CombatBar.RefreshSelectedAbilityConfigProfile()
    end
end

function CombatBar.DuplicateSelectedAbilityConfigProfile()
    local profile, profileId = CombatBar.GetSelectedAbilityConfigProfile()
    local duplicatedProfileId, duplicatedProfileName

    if profile == nil or profileId == nil then
        return
    end

    duplicatedProfileId, duplicatedProfileName = CombatBar.DuplicateAbilityConfigProfile(profileId)
    if duplicatedProfileId then
        CHAT_ROUTER:AddSystemMessage("スキル設定プロファイルを複製しました: " .. duplicatedProfileName)
        CombatBar.RefreshSelectedAbilityConfigProfile()
    end
end

function CombatBar.DeleteSelectedAbilityConfigProfile()
    local profile, profileId = CombatBar.GetSelectedAbilityConfigProfile()

    if profile == nil or profileId == nil then
        return
    end

    if CombatBar.DeleteAbilityConfigProfile(profileId) then
        CHAT_ROUTER:AddSystemMessage("スキル設定プロファイルを削除しました: " .. profile.name)
        CombatBar.RefreshSelectedAbilityConfigProfile()
    end
end

---
--- @param track integer
--- @param ability integer | string
--- @param effect integer
local function UpdateEffectForAbility(track, ability, effect)
    local config, craftedId, scriptKey
    local customConfig = CombatBar.GetAbilityConfigChanges()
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

    CombatBar.BuildAbilityConfig()
    CombatBar.SlotCurrentAbilityConfiguration(extractedAbilityId)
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
            local old = CombatBar.abilityConfig[extractedAbilityId]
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
        message = zo_strformat("|cffa31a<<1>>|r (|cffffff<<2>>|r) の効果を |cffa31a<<3>>|r (|cffffff<<4>>|r) に更新します。", skillToEditName, skillToEditID, newEffectName, newEffect)
    else
        message = zo_strformat("|cffa31a<<1>>|r の追跡を無効にしました。", skillToEditName)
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
        CHAT_ROUTER:AddSystemMessage("効果の更新に失敗しました")
    end
end

local function GetHideOnNoTargetForId(id)
    local hide = false

    local list = CombatBar.GetHideOnNoTargetList()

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

    CombatBar.constants.hideOnNoTargetList[skillToEditID] = hide

    local e = CombatBar.effects[skillToEditID]
    if e and e.isDebuff then
        e.hideOnNoTarget = hide
    end

    -- if hide
    -- then CombatBar.constants.hideOnNoTargetList[skillToEditID] = nil
    -- else CombatBar.constants.hideOnNoTargetList[skillToEditID] = true end

    CombatBar.UpdateHideOnNoTargetForSkill(skillToEditID, hide)
end

local function DisableChangeHideOnNoTargetForId(id)
    if CombatBar.abilityConfig[id] then
        return false
    else
        return true
    end
    -- if IsValidId(skillToEditID) then return false else return true end
end

function CombatBar.SetHideOnNoTargetGlobalSetting(option)
    if CV.useAccountWide
    then
        SV.hideOnNoTargetGlobal = option
    else
        CV.hideOnNoTargetGlobal = option
    end

    CombatBar.constants.hideOnNoTargetGlobal = option

    for id, effect in pairs(CombatBar.effects) do
        if effect and effect.isDebuff and CombatBar.constants.hideOnNoTargetList[id] == nil then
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

function CombatBar.GetCurrentBarInfo(barIndex)
    local list = ""
    local weaponType = barIndex == 0 and CombatBar.weaponFront or CombatBar.weaponBack

    for i = 3, 8 do
        local id = CombatBar.GetSlotBoundAbilityId(i, barIndex)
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
            if CombatBar.barHighlightDestroFix[id] then
                name = GetAbilityName(CombatBar.GetCorrectedAbilityId(id, weaponType))
                line = "|cffa31a" .. name .. "|r (" .. CombatBar.GetCorrectedAbilityId(id, weaponType) .. ")"
            else
                name = GetAbilityName(id)
                line = "|cffa31a" .. name .. "|r (" .. id .. ")"
            end
        end

        list = list .. "\n" .. line
    end
    return list
end

function CombatBar.UpdateSlottedSkillsDecriptions()
    if settingsPageCreated then
        Front_Bar_List.desc:SetText(CombatBar.GetCurrentBarInfo(0))
        Back_Bar_List.desc:SetText(CombatBar.GetCurrentBarInfo(1))
    end
end

----------------------------------------------
-----------[   Label Functions   ]------------
----------------------------------------------

function CombatBar.GetUltValueOptions()
    local options = {}
    for mode in pairs(ultModeOptions) do
        table.insert(options, mode)
    end
    return options
end

function CombatBar.GetUltValueMode(ui)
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

function CombatBar.DisplayUltimateSlotTimer(durationControl, duration, timerColor)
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

    for i, overlay in pairs(CombatBar.ultOverlays) do
        if overlay then -- Check if overlay is not nil
            local d = overlay:GetNamedChild("Duration")
            if not d then
                local ultOverlay = CombatBar.CreateUltOverlay(i)
                d = ultOverlay and ultOverlay:GetNamedChild("Duration")
            end

            if d then -- Check if d is not nil
                if t <= 0 then
                    d:SetText("")
                    EM:UnregisterForUpdate(CombatBar.GetName() .. "UltTimer")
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

function CombatBar.DisplayUltimateLabelChanges()
    EM:UnregisterForUpdate(CombatBar.GetName() .. "UltTimer")
    ultDisplayTime = GetFrameTimeSeconds() + 30.00
    CombatBar.DisplayUltimateSlotTimer()
    EM:RegisterForUpdate(CombatBar.GetName() .. "UltTimer", 100, CombatBar.DisplayUltimateSlotTimer)
end

function CombatBar.DisplayQuickSlotTimer()
    local d = CombatBar.qsOverlay:GetNamedChild("Duration")
    local t = qsDisplayTime - GetFrameTimeSeconds()

    if t <= 0 then
        d:SetText("")
        EM:UnregisterForUpdate(CombatBar.GetName() .. "QSTimer")
    else
        d:SetText(string.format("%0.0f", t))
    end
end

function CombatBar.DisplayQuickSlotLabelChanges()
    EM:UnregisterForUpdate(CombatBar.GetName() .. "QSTimer")
    qsDisplayTime = GetFrameTimeSeconds() + 5
    CombatBar.DisplayQuickSlotTimer()
    EM:RegisterForUpdate(CombatBar.GetName() .. "QSTimer", 100, CombatBar.DisplayQuickSlotTimer)
end

----------------------------------------------
---------[   Actionbar Position   ]-----------
----------------------------------------------
function CombatBar.SaveCurrentLocation()
    if not CombatBar.wasMoved then
        return
    end
    local x = CB_Mover:GetLeft()
    local y = CB_Mover:GetTop()
    if SV.abMove == nil then
        SV.abMove = {}
    end
    -- if IsInGamepadPreferredMode() then
    if CombatBar.style == 2 then
        SV.abMove.gp.prevX = x
        SV.abMove.gp.prevY = y
        SV.abMove.gp.enable = true
    else
        SV.abMove.kb.prevX = x
        SV.abMove.kb.prevY = y
        SV.abMove.kb.enable = true
    end
end

function CombatBar.ReanchorMover()
    local x = ACTION_BAR:GetLeft()
    local y = ACTION_BAR:GetTop()
    CB_Mover:ClearAnchors()
    CB_Mover:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y, CB_Mover:GetResizeToFitConstrains())
end

function CombatBar.RefreshMoverSize()
    local w, h = ACTION_BAR:GetDimensions()
    CB_Mover:SetDimensions(w, h)
end

----------------------------------------------
----------------[   Other   ]-----------------
----------------------------------------------

function CombatBar.ToggleFrameType()
    if SV.useThinFrames then
        RedirectTexture("esoui/art/miscellaneous/gamepad/gp_tooltip_edge_semitrans_16.dds", CB_BD_EDGE)
        RedirectTexture("esoui/art/miscellaneous/gamepad/gp_tooltip_center_semitrans_16.dds", CB_BD_CENTER)
    elseif SV.hideDefaultFrames then
        RedirectTexture("esoui/art/miscellaneous/gamepad/gp_tooltip_edge_semitrans_16.dds", CB_BLANK)
        RedirectTexture("esoui/art/miscellaneous/gamepad/gp_tooltip_center_semitrans_16.dds", CB_BD_CENTER)
    else
        RedirectTexture("esoui/art/miscellaneous/gamepad/gp_tooltip_edge_semitrans_16.dds",
            "esoui/art/miscellaneous/gamepad/gp_tooltip_edge_semitrans_16.dds")
        RedirectTexture("esoui/art/miscellaneous/gamepad/gp_tooltip_center_semitrans_16.dds",
            "esoui/art/miscellaneous/gamepad/gp_tooltip_center_semitrans_16.dds")
    end
end

function CombatBar.RefreshMenuAfterUIPresetApply(abilityDataApplied)
    if not CombatBar.InMenu() then
        return
    end

    CombatBar.ToggleFrameType()
    CombatBar.UpdateTextures()

    if abilityDataApplied then
        ParseBlacklist(SV.externalBlackList, externalBlacklistConfigData)
        ParseBlacklist(SV.multiTargetBlacklist, multiTargetBlacklistConfigData)
        ParseBlacklist(SV.parentTimeBlacklist, parentTimeBlacklistConfigData)
        CombatBar.RefreshEffectWidgetChoices()
    end
end

local function ApplyOverlayUIPresetSettings(settings)
    for key, value in pairs(settings) do
        if not presetIgnoreKeys[key] and not presetAlwaysIgnoreKeys[key] then
            SV[key] = CombatBar.CopyPresetValue(value)
        end
    end
end

function CombatBar.OnExternalUIPresetsChanged()
    if SV == nil then
        return
    end

    if selectedPresetName ~= "なし"
        and not CombatBar.IsReservedUIPresetName(selectedPresetName)
        and CombatBar.GetUserUIPresetByName(selectedPresetName) == nil
    then
        selectedPresetName = "なし"
        applyUIPresetIncludeAbilityData = false
    end

    CombatBar.UpdateUIPresetControls()
end

function CombatBar.SetUIPreset(presetName)
    if presetName == nil or presetName == "" or presetName == "なし" then
        return
    end

    local abilityDataApplied = false
    local builtInData = CombatBar.GetBuiltInPresetData(presetName)

    if builtInData then
        ApplyOverlayUIPresetSettings(builtInData)
    else
        local external = CombatBar.GetExternalUIPresetByName(presetName)
        if external then
            ApplyOverlayUIPresetSettings(external.settings)
        else
            local presetInfo = CombatBar.GetUserUIPresetByName(presetName)
            if presetInfo == nil or presetInfo.settings == nil then
                return
            end

            CombatBar.ApplyUserUIPresetSettings(presetInfo.settings, presetInfo.includes or {}, applyUIPresetIncludeAbilityData)
            abilityDataApplied = applyUIPresetIncludeAbilityData
                and CombatBar.PresetHasStoredAbilityData(presetInfo.settings, presetInfo.includes)
        end
    end

    CombatBar.RefreshAfterPresetApply(abilityDataApplied)
    CombatBar.RefreshMenuAfterUIPresetApply(abilityDataApplied)
end

function CombatBar.SetDarkUI()
    local eso_root = "esoui/art/"
    local ui_root = "darkui/"
    local theme
    local theme_textures_up = { "actionbar/abilityframe64_up.dds", "abilityframe64_up.dds" }
    local theme_textures_dn = { "actionbar/abilityframe64_down.dds", "abilityframe64_down.dds" }
    local theme_gp_edge = { "miscellaneous/gamepad/gp_tooltip_edge_semitrans_16.dds", "gamepad/gp_tooltip_edge_semitrans_16.dds" }
    local theme_gp_center = { "miscellaneous/gamepad/gp_tooltip_center_semitrans_16.dds", "gamepad/gp_tooltip_center_semitrans_16.dds" }

    local backdrop = { "skillsadvisor/square_abilityframe64_doubleframe.dds", "abilityframe64_up.dds" }
    if darkui.SV.Icon == GetString(DARKUI_LIGHT) then
        theme = "light"
    elseif darkui.SV.Icon == GetString(DARKUI_MIXED) then
        theme = "mixed"
    else
        theme = "dark"
    end
    if framesHidden then
        RedirectTexture(eso_root .. backdrop[1], eso_root .. backdrop[1])
        RedirectTexture(ui_root .. "theme_" .. theme .. "/" .. theme_textures_up[2], CB_BLANK)
        RedirectTexture(ui_root .. "theme_" .. theme .. "/" .. theme_textures_dn[2], CB_NO_FRAME_DOWN)
    else
        RedirectTexture(eso_root .. backdrop[1], ui_root .. "theme_" .. theme .. "/" .. backdrop[2])
        RedirectTexture(ui_root .. "theme_" .. theme .. "/" .. theme_textures_up[2],
            ui_root .. "theme_" .. theme .. "/" .. theme_textures_up[2])
        RedirectTexture(ui_root .. "theme_" .. theme .. "/" .. theme_textures_dn[2],
            ui_root .. "theme_" .. theme .. "/" .. theme_textures_dn[2])
    end
    if SV.useThinFrames then
        RedirectTexture(CB_BD_EDGE, CB_BD_EDGE)
        RedirectTexture(eso_root .. theme_gp_edge[1], eso_root .. theme_gp_edge[1])
        RedirectTexture(ui_root .. "theme_" .. theme .. "/" .. theme_gp_edge[2],
            ui_root .. "theme_" .. theme .. "/" .. theme_gp_edge[2])
        RedirectTexture(eso_root .. theme_gp_edge[1], CB_BD_EDGE)
        RedirectTexture(ui_root .. "theme_" .. theme .. "/" .. theme_gp_edge[2], CB_BD_EDGE)

        RedirectTexture(CB_BD_CENTER, CB_BD_CENTER)
        RedirectTexture(eso_root .. theme_gp_center[1], eso_root .. theme_gp_center[1])
        RedirectTexture(eso_root .. theme_gp_center[1], CB_BD_CENTER)
    else
        RedirectTexture(CB_BD_EDGE, CB_BD_EDGE)
        RedirectTexture(ui_root .. "theme_" .. theme .. "/" .. theme_gp_edge[2],
            ui_root .. "theme_" .. theme .. "/" .. theme_gp_edge[2])
        RedirectTexture(eso_root .. theme_gp_edge[1], eso_root .. theme_gp_edge[1])
        RedirectTexture(eso_root .. theme_gp_edge[1], ui_root .. "theme_" .. theme .. "/" .. theme_gp_edge[2])

        RedirectTexture(CB_BD_CENTER, CB_BD_CENTER)
        RedirectTexture(eso_root .. theme_gp_center[1], eso_root .. theme_gp_center[1])
    end
end

function CombatBar.SetDefaultAbilityFrame()
    local f = { "/esoui/art/actionbar/abilityframe64_up.dds", "/esoui/art/actionbar/abilityframe64_down.dds", CB_BLANK, CB_NO_FRAME_DOWN }
    if SV.hideDefaultFrames or SV.forceGamepadStyle then
        RedirectTexture(f[1], f[3])
        RedirectTexture(f[2], f[4])
        framesHidden = true
    else
        if framesHidden then
            RedirectTexture(f[1], f[1])
            RedirectTexture(f[2], f[2])
            framesHidden = false
        end
    end
end

-- /script local a=ACTION_BAR for i=1,a:GetNumChildren() do local c=a:GetChild(i) local s='' if c.slot ~= nil then s=c.slot.slotNum end  CHAT_ROUTER:AddSystemMessage('['..i..']: '..c:GetName()..' / '..s) end
function CombatBar.CheckDeathState()
    if (IsUnitDead("player") and SV.showDeath) then
        ACTION_BAR:SetHidden(false)
    end
end

if CB_GCD == nil then
    CB_GCD = GetControl("CB_GCD")
end
-------------------------------------------------------------------------------
------------------------------[    Addon Menu    ]-----------------------------
-------------------------------------------------------------------------------
function CombatBar.BuildMenu(sv, cv, defaults)
    SV = sv
    CV = cv
    local name = CombatBar.GetName() .. "Menu"
    local panel =
    {
        type = "panel",
        name = "CombatBar",
        displayName = "CombatBar",
        author = "@nogetrandom, @andy.s\n|cFFFF00保守:|r @Incanus, @dack_janiels\n|cFFFF00ベース:|r Fancy Action Bar+ v2.19.9",
        version = string.format("|c00FF00%s|r", CombatBar.GetVersion()),
        registerForRefresh = true,
        -- registerForDefaults = true
    }
    local CB_Panel = LAM:RegisterAddonPanel(name, panel)

    local function ToggleActionBarInMenu(isHidden)
        local l
        if isHidden then
            ACTION_BAR:SetHidden(false)
            l = "アクションバーを非表示"
        else
            ACTION_BAR:SetHidden(true)
            l = "アクションバーを表示"
        end

        -- Get the toggle button control
        local toggleButton = WINDOW_MANAGER:GetControlByName("CB_AB_Toggle")

        -- If the button exists, update its text
        if toggleButton and toggleButton.button then
            toggleButton.button:SetText(l)
        end
    end

    local function BuildOptions()
        -- フォント一覧は一度だけ作成して全ドロップダウンで共有(元は14回生成)
        local fontChoices = CombatBar.GetFonts()
        local optionsTable = {}
        local tableIndex = 1

        table.insert(optionsTable,
            {
                type = "button",
                name = "アクションバーの表示切替",
                tooltip = "この設定画面を開いている間のみ有効です。",
                func = function ()
                    ToggleActionBarInMenu(ACTION_BAR:IsHidden())
                end,
                width = "full",
            })
        tableIndex = tableIndex + 1

        -- ===========[	UI Presets	]===================
        local uiPresetChoices = CombatBar.GetPresets()
        table.insert(optionsTable,
            {
                type = "submenu",
                name = "|cFFFACDUIプリセット|r",
                controls =
                {
                    {
                        type = "description",
                        title = "",
                        text = "内蔵・外部提供・保存済みのUIプリセットを適用します。保存済みプリセットには、スキル設定とブラックリストのデータを含めることもできます。",
                        width = "full",
                    },
                    {
                        type = "dropdown",
                        name = "UIプリセットを選択",
                        scrollable = true,
                        tooltip = "プリセットのUI設定を適用します。",
                        choices = uiPresetChoices,
                        choicesTooltips = CombatBar.GetPresetTooltips(uiPresetChoices),
                        getFunc = function ()
                            return selectedPresetName
                        end,
                        setFunc = function (value)
                            selectedPresetName = value
                            if not CombatBar.SelectedPresetIncludesAbilityData() then
                                applyUIPresetIncludeAbilityData = false
                            end
                        end,
                        default = "なし",
                        reference = "UI_Preset_Dropdown",
                    },
                    {
                        type = "checkbox",
                        name = "保存したスキルデータを適用",
                        tooltip = "オンにすると、選択したプリセットに保存されているスキル設定・ブラックリスト・効果ウィジェットも適用します。プリセット保存時に含めたデータのみが対象で、それ以外の現在のスキルデータは変更されません。",
                        getFunc = function ()
                            return applyUIPresetIncludeAbilityData
                        end,
                        setFunc = function (value)
                            applyUIPresetIncludeAbilityData = value or false
                        end,
                        disabled = function ()
                            return selectedPresetName == "なし" or not CombatBar.SelectedPresetIncludesAbilityData()
                        end,
                        width = "full",
                    },
                    {
                        type = "button",
                        name = "プリセットを適用",
                        width = "half",
                        func = function ()
                            CombatBar.SetUIPreset(selectedPresetName)
                        end,
                        reference = "ConfirmPresetButton",
                        disabled = function ()
                            return selectedPresetName == "なし"
                        end,
                    },
                    { type = "divider" },
                    {
                        type = "description",
                        title = "現在の設定を保存",
                        text = "現在のUI設定を再利用可能なプリセットとして保存します。初期値と異なる値のみが保存されます。任意項目はチェックを入れた場合のみ保存されます。",
                        width = "full",
                    },
                    {
                        type = "editbox",
                        name = "プリセット名",
                        tooltip = "保存または上書きするプリセットの名前を入力します。",
                        getFunc = function ()
                            return newUIPresetName
                        end,
                        setFunc = function (value)
                            newUIPresetName = value or ""
                        end,
                        reference = "New_UI_Preset_Editbox",
                        isMultiline = false,
                        isExtraWide = false,
                        width = "full",
                    },
                    {
                        type = "submenu",
                        name = "含めるスキルデータ",
                        controls =
                        {
                            {
                                type = "description",
                                title = "",
                                text = "プリセットに保存するスキル関連データを選びます。チェックしない項目は保存されず、適用時にも何も上書きしません。",
                                width = "full",
                            },
                            {
                                type = "checkbox",
                                name = "スキル設定を含める",
                                tooltip = "スキル設定プロファイル、選択中のプロファイル、動的スキル設定を保存します。",
                                getFunc = function ()
                                    return saveUIPresetIncludeAbilityConfig
                                end,
                                setFunc = function (value)
                                    saveUIPresetIncludeAbilityConfig = value or false
                                end,
                                width = "full",
                            },
                            {
                                type = "checkbox",
                                name = "効果ウィジェットを含める",
                                tooltip = "効果ウィジェットの配置と設定を保存します。",
                                getFunc = function ()
                                    return saveUIPresetIncludeEffectWidgets
                                end,
                                setFunc = function (value)
                                    saveUIPresetIncludeEffectWidgets = value or false
                                end,
                                width = "full",
                            },
                            {
                                type = "checkbox",
                                name = "外部バフのブラックリストを含める",
                                tooltip = "外部バフ/デバフのブラックリストを保存します。",
                                getFunc = function ()
                                    return saveUIPresetIncludeExternalBlacklist
                                end,
                                setFunc = function (value)
                                    saveUIPresetIncludeExternalBlacklist = value or false
                                end,
                                width = "full",
                            },
                            {
                                type = "checkbox",
                                name = "複数ターゲット追跡のブラックリストを含める",
                                tooltip = "複数ターゲット追跡のブラックリストを保存します。",
                                getFunc = function ()
                                    return saveUIPresetIncludeMultiTargetBlacklist
                                end,
                                setFunc = function (value)
                                    saveUIPresetIncludeMultiTargetBlacklist = value or false
                                end,
                                width = "full",
                            },
                            {
                                type = "checkbox",
                                name = "親タイマー代替のブラックリストを含める",
                                tooltip = "親スキル/代替タイマーのブラックリストを保存します。",
                                getFunc = function ()
                                    return saveUIPresetIncludeParentTimeBlacklist
                                end,
                                setFunc = function (value)
                                    saveUIPresetIncludeParentTimeBlacklist = value or false
                                end,
                                width = "full",
                            },
                        },
                    },
                    {
                        type = "button",
                        name = "新規プリセットとして保存",
                        width = "full",
                        func = function ()
                            CombatBar.SaveCurrentUIPreset()
                        end,
                        disabled = function ()
                            return CombatBar.IsSaveUIPresetDisabled()
                        end,
                    },
                    { type = "divider" },
                    {
                        type = "description",
                        title = "保存済みプリセットの管理",
                        text = "保存したプリセットの名前変更や削除ができます。内蔵・外部提供のプリセットはここでは変更できません。",
                        width = "full",
                    },
                    {
                        type = "dropdown",
                        name = "保存済みプリセット",
                        scrollable = true,
                        tooltip = "管理する保存済みUIプリセットを選択します。",
                        choices = CombatBar.GetUserUIPresetChoices(),
                        getFunc = function ()
                            return CombatBar.GetSelectedUserUIPresetName()
                        end,
                        setFunc = function (value)
                            CombatBar.SetSelectedUserUIPreset(value)
                        end,
                        reference = "UI_Preset_Manage_Dropdown",
                        width = "half",
                    },
                    {
                        type = "editbox",
                        name = "保存済みプリセットの名前を変更",
                        tooltip = "選択した保存済みプリセットの名前を変更します。",
                        getFunc = function ()
                            return renameUIPresetName
                        end,
                        setFunc = function (value)
                            renameUIPresetName = value or ""
                        end,
                        reference = "Rename_UI_Preset_Editbox",
                        isMultiline = false,
                        isExtraWide = false,
                        width = "half",
                        disabled = function ()
                            return CombatBar.IsManageUIPresetDisabled()
                        end,
                    },
                    {
                        type = "button",
                        name = "保存済みプリセットの名前を変更",
                        width = "half",
                        func = function ()
                            CombatBar.RenameSelectedUIPreset()
                        end,
                        disabled = function ()
                            return CombatBar.IsManageUIPresetDisabled()
                        end,
                    },
                    {
                        type = "button",
                        name = "保存済みプリセットを削除",
                        width = "half",
                        warning = "選択した保存済みプリセットを完全に削除します。",
                        func = function ()
                            CombatBar.DeleteSelectedUIPreset()
                        end,
                        disabled = function ()
                            return CombatBar.IsManageUIPresetDisabled()
                        end,
                    },
                },
            })
        tableIndex = tableIndex + 1

        table.insert(optionsTable, { type = "divider" })
        tableIndex = tableIndex + 1

        table.insert(optionsTable,
            {
                type = "submenu",
                name = "|cFFFACDアクションバーのサイズと位置|r",
                controls = {}
            })

        -- ===========[	Actionbar Scaling	]===================
        if not IsConsoleUI() then
            local azurahTable =
            {
                {
                    type = "checkbox",
                    name = "Azurahのアクションバー移動を使用",
                    default = defaults.forceAzurahMover,
                    getFunc = function ()
                        return SV.forceAzurahMover
                    end,
                    setFunc = function (value)
                        SV.forceAzurahMover = value or false
                        OnBarScaleChanged()
                    end,
                    width = "full",
                },
                { type = "divider" },
            }
            if Azurah or SV.forceAzurahMover then
                for k, v in pairs(azurahTable) do
                    table.insert(optionsTable[tableIndex].controls, v)
                end
            end



            local kbScalingTable =
            {
                {
                    type = "description",
                    title = "[ |cffdf80キーボードUI|r ]",
                    width = "full",
                },
                {
                    type = "checkbox",
                    name = "アクションバーのサイズ変更を有効化",
                    default = defaults.abScaling.kb.enable,
                    disabled = function ()
                        return SV.forceAzurahMover
                    end,
                    getFunc = function ()
                        return SV.abScaling.kb.enable
                    end,
                    setFunc = function (value)
                        SV.abScaling.kb.enable = value or false
                        if CombatBar.style == 1 then
                            OnBarScaleChanged()
                        end
                    end,
                    width = "half",
                },
                {
                    type = "slider",
                    name = "アクションバーのサイズ",
                    default = defaults.abScaling.kb.scale,
                    min = 30,
                    max = 250,
                    step = 1,
                    disabled = function ()
                        return SV.forceAzurahMover or not SV.abScaling.kb.enable
                    end,
                    getFunc = function ()
                        return SV.abScaling.kb.scale
                    end,
                    setFunc = function (value)
                        SV.abScaling.kb.scale = value
                        if CombatBar.style == 1 then
                            OnBarScaleChanged()
                        end
                    end,
                    width = "half",
                },
                {
                    type = "checkbox",
                    name = "アクションバーの位置をロック解除(キーボード)",
                    default = unlocked,
                    disabled = function ()
                        return CombatBar.style == 2 or SV.forceAzurahMover
                    end,
                    getFunc = function ()
                        return CombatBar.style == 1 and CombatBar.IsUnlocked()
                    end,
                    setFunc = function (value)
                        CombatBar.ToggleMover(value)
                    end,
                    width = "full",
                },
                { type = "divider" },
            }
            for k, v in pairs(kbScalingTable) do
                table.insert(optionsTable[tableIndex].controls, v)
            end

            local gpScalingTablePC =
            {
                {
                    type = "description",
                    title = "[ |cffdf80ゲームパッドUI|r ]",
                    width = "full",
                },
                {
                    type = "checkbox",
                    name = "アクションバーのサイズ変更を有効化",
                    default = defaults.abScaling.gp.enable,
                    disabled = function ()
                        return SV.forceAzurahMover
                    end,
                    getFunc = function ()
                        return SV.abScaling.gp.enable
                    end,
                    setFunc = function (value)
                        SV.abScaling.gp.enable = value or false
                        if CombatBar.style == 2 then
                            OnBarScaleChanged()
                        end
                    end,
                    width = "half",
                },
                {
                    type = "slider",
                    name = "アクションバーのサイズ",
                    default = defaults.abScaling.gp.scale,
                    min = 30,
                    max = 250,
                    step = 1,
                    disabled = function ()
                        return SV.forceAzurahMover or not SV.abScaling.gp.enable
                    end,
                    getFunc = function ()
                        return SV.abScaling.gp.scale
                    end,
                    setFunc = function (value)
                        SV.abScaling.gp.scale = value
                        if CombatBar.style == 2 then
                            OnBarScaleChanged()
                        end
                    end,
                    width = "half",
                },
                {
                    type = "checkbox",
                    name = "アクションバーの位置をロック解除(ゲームパッド)",
                    default = unlocked,
                    disabled = function ()
                        return CombatBar.style == 1 or SV.forceAzurahMover
                    end,
                    getFunc = function ()
                        return CombatBar.style == 2 and CombatBar.IsUnlocked()
                    end,
                    setFunc = function (value)
                        CombatBar.ToggleMover(value)
                    end,
                    width = "full",
                },
                { type = "divider" },
            }
            for k, v in pairs(gpScalingTablePC) do
                table.insert(optionsTable[tableIndex].controls, v)
            end
        else
            local gpScalingTableConsole =
            {
                {
                    type = "description",
                    title = "[ |cffdf80ゲームパッドUI|r ]",
                    width = "full",
                },
                {
                    type = "checkbox",
                    name = "アクションバーのサイズ変更を有効化",
                    default = defaults.abScaling.gp.enable,
                    getFunc = function ()
                        return SV.abScaling.gp.enable
                    end,
                    setFunc = function (value)
                        SV.abScaling.gp.enable = value or false
                        if CombatBar.style == 2 then
                            OnBarScaleChanged()
                        end
                    end,
                    width = "half",
                },
                {
                    type = "slider",
                    name = "アクションバーのサイズ",
                    default = defaults.abScaling.gp.scale,
                    min = 30,
                    max = 250,
                    step = 1,
                    disabled = function ()
                        return not SV.abScaling.gp.enable
                    end,
                    getFunc = function ()
                        return SV.abScaling.gp.scale
                    end,
                    setFunc = function (value)
                        SV.abScaling.gp.scale = value
                        if CombatBar.style == 2 then
                            OnBarScaleChanged()
                        end
                    end,
                    width = "half",
                },
                {
                    type = "description",
                    title = "[ |cffdf80アクションバーの位置調整|r ]",
                    width = "full",
                },
                {
                    type = "checkbox",
                    name = "アクションバーの位置をロック解除",
                    default = unlocked,
                    disabled = function ()
                        return CombatBar.style == 1
                    end,
                    getFunc = function ()
                        return CombatBar.style == 2 and CombatBar.IsUnlocked()
                    end,
                    setFunc = function (value)
                        ACTION_BAR:SetHidden(false)
                        CombatBar.ToggleMover(value)
                    end,
                    width = "full",
                },
                {
                    type = "slider",
                    name = "横位置(X)",
                    default = 0,
                    min = -GuiRoot:GetWidth(),
                    max = GuiRoot:GetWidth(),
                    step = 1,
                    getFunc = function ()
                        if not CombatBar.wasMoved then return 0 end
                        local x = SV.abMove.gp.x or 0
                        local screenWidth = GuiRoot:GetWidth()
                        local barWidth = ACTION_BAR:GetWidth()
                        local _, d = CombatBar:GetMovableVarsForUI()
                        local baseX = (screenWidth - barWidth) / 2 + d.x
                        return x - baseX
                    end,
                    setFunc = function (value)
                        CombatBar.ConsoleMoveActionBarViaMover(value, nil, true, false)
                    end,
                    width = "half",
                },
                {
                    type = "slider",
                    name = "縦位置(Y)",
                    default = 0,
                    min = -GuiRoot:GetHeight(),
                    max = GuiRoot:GetHeight(),
                    step = 1,
                    getFunc = function ()
                        if not CombatBar.wasMoved then return 0 end
                        local y = SV.abMove.gp.y or 0
                        local screenHeight = GuiRoot:GetHeight()
                        local barHeight = ACTION_BAR:GetHeight()
                        local _, d = CombatBar:GetMovableVarsForUI()
                        local baseY = screenHeight - barHeight + d.y
                        return y - baseY
                    end,
                    setFunc = function (value)
                        CombatBar.ConsoleMoveActionBarViaMover(nil, value, false, true)
                    end,
                    width = "half",
                },
                { type = "divider" },
            }
            for k, v in pairs(gpScalingTableConsole) do
                table.insert(optionsTable[tableIndex].controls, v)
            end
        end

        local miscScalingTable =
        {
            {
                type = "button",
                name = "左右中央に配置",
                width = "half",
                func = function ()
                    CombatBar.CenterActionBar(true, false)
                end,
                reference = "ABHorizCenter_Button",
            },
            {
                type = "button",
                name = "上下中央に配置",
                width = "half",
                func = function ()
                    CombatBar.CenterActionBar(false, true)
                end,
                reference = "ABVertCenter_Button",
            },
            { type = "divider" },
            {
                type = "button",
                name = "直前の移動を元に戻す",
                width = "half",
                func = function ()
                    CombatBar.UndoMove()
                end,
                reference = "ABUndo_Button",
            },
            {
                type = "button",
                name = "アクションバーの位置をリセット",
                width = "half",
                func = function ()
                    CombatBar.ResetMoveActionBar()
                    if IsConsoleUI then
                        -- I have no idea why this needs a second delayed call on console but it does.
                        zo_callLater(function ()
                            CombatBar.ResetMoveActionBar()
                        end, 10)
                    end
                end,
                reference = "ABReset_Button",
            },
            { type = "divider" },
            {
                type = "description",
                title = "[ |cffdf80クイックスロットの位置調整|r ]",
                width = "full",
            },
            {
                type = "slider",
                name = "横位置(X)",
                default = CombatBar.useGamepadActionBar and defaults.quickSlotCustomXOffsetGP or defaults.quickSlotCustomXOffsetKB,
                min = -1200,
                max = 1200,
                step = 1,
                getFunc = function ()
                    return CombatBar.useGamepadActionBar and SV.quickSlotCustomXOffsetGP or SV.quickSlotCustomXOffsetKB
                end,
                setFunc = function (value)
                    if CombatBar.useGamepadActionBar then
                        SV.quickSlotCustomXOffsetGP = value
                    else
                        SV.quickSlotCustomXOffsetKB = value
                    end
                    local _, locked = GetActiveWeaponPairInfo()
                    CombatBar.RefreshLayoutConstants()
                    RefreshBarLayout(locked)
                end,
                width = "half",
            },
            {
                type = "slider",
                name = "縦位置(Y)",
                default = CombatBar.useGamepadActionBar and defaults.quickSlotCustomYOffsetGP or defaults.quickSlotCustomYOffsetKB,
                min = -600,
                max = 600,
                step = 1,
                getFunc = function ()
                    return CombatBar.useGamepadActionBar and SV.quickSlotCustomYOffsetGP or SV.quickSlotCustomYOffsetKB
                end,
                setFunc = function (value)
                    if CombatBar.useGamepadActionBar then
                        SV.quickSlotCustomYOffsetGP = value
                    else
                        SV.quickSlotCustomYOffsetKB = value
                    end
                    local _, locked = GetActiveWeaponPairInfo()
                    CombatBar.RefreshLayoutConstants()
                    RefreshBarLayout(locked)
                end,
                width = "half",
            },
            { type = "divider" },
            {
                type = "description",
                title = "[ |cffdf80ULTスロットの位置調整|r ]",
                width = "full",
            },
            {
                type = "slider",
                name = "横位置(X)",
                default = CombatBar.useGamepadActionBar and defaults.ultimateSlotCustomXOffsetGP or defaults.ultimateSlotCustomXOffsetKB,
                min = -1200,
                max = 1200,
                step = 1,
                getFunc = function ()
                    return CombatBar.useGamepadActionBar and SV.ultimateSlotCustomXOffsetGP or SV.ultimateSlotCustomXOffsetKB
                end,
                setFunc = function (value)
                    if CombatBar.useGamepadActionBar then
                        SV.ultimateSlotCustomXOffsetGP = value
                    else
                        SV.ultimateSlotCustomXOffsetKB = value
                    end
                    local _, locked = GetActiveWeaponPairInfo()
                    CombatBar.RefreshLayoutConstants()
                    RefreshBarLayout(locked)
                end,
                width = "half",
            },
            {
                type = "slider",
                name = "縦位置(Y)",
                default = CombatBar.useGamepadActionBar and defaults.ultimateSlotCustomYOffsetGP or defaults.ultimateSlotCustomYOffsetKB,
                min = -600,
                max = 600,
                step = 1,
                getFunc = function ()
                    return CombatBar.useGamepadActionBar and SV.ultimateSlotCustomYOffsetGP or SV.ultimateSlotCustomYOffsetKB
                end,
                setFunc = function (value)
                    if CombatBar.useGamepadActionBar then
                        SV.ultimateSlotCustomYOffsetGP = value
                    else
                        SV.ultimateSlotCustomYOffsetKB = value
                    end
                    local _, locked = GetActiveWeaponPairInfo()
                    CombatBar.RefreshLayoutConstants()
                    RefreshBarLayout(locked)
                end,
                width = "half",
            },
            { type = "divider" },
            {
                type = "description",
                title = "[ |cffdf80クイックスロットのサイズ調整|r ]",
                width = "full",
            },
            {
                type = "description",
                title = "[ |cffdf80キーボードUI|r ]",
                width = "full",
            },
            {
                type = "checkbox",
                name = "クイックスロットのサイズ変更を有効化(キーボード)",
                default = defaults.qsScaling.kb.enable,
                getFunc = function ()
                    return SV.qsScaling.kb.enable
                end,
                setFunc = function (value)
                    SV.qsScaling.kb.enable = value or false
                    if CombatBar.style == 1 then
                        CombatBar.ApplyQsScalingSettings()
                    end
                end,
                width = "half",
            },
            {
                type = "slider",
                name = "クイックスロットのサイズ(キーボード)",
                default = defaults.qsScaling.kb.scale,
                min = 1,
                max = 500,
                step = 1,
                disabled = function ()
                    return not SV.qsScaling.kb.enable
                end,
                getFunc = function ()
                    return SV.qsScaling.kb.scale
                end,
                setFunc = function (value)
                    SV.qsScaling.kb.scale = value
                    if CombatBar.style == 1 then
                        CombatBar.ApplyQsScalingSettings()
                    end
                end,
                width = "half",
            },
            {
                type = "description",
                title = "[ |cffdf80ゲームパッドUI|r ]",
                width = "full",
            },
            {
                type = "checkbox",
                name = "クイックスロットのサイズ変更を有効化(ゲームパッド)",
                default = defaults.qsScaling.gp.enable,
                getFunc = function ()
                    return SV.qsScaling.gp.enable
                end,
                setFunc = function (value)
                    SV.qsScaling.gp.enable = value or false
                    if CombatBar.style == 2 then
                        CombatBar.ApplyQsScalingSettings()
                    end
                end,
                width = "half",
            },
            {
                type = "slider",
                name = "クイックスロットのサイズ(ゲームパッド)",
                default = defaults.qsScaling.gp.scale,
                min = 1,
                max = 500,
                step = 1,
                disabled = function ()
                    return not SV.qsScaling.gp.enable
                end,
                getFunc = function ()
                    return SV.qsScaling.gp.scale
                end,
                setFunc = function (value)
                    SV.qsScaling.gp.scale = value
                    if CombatBar.style == 2 then
                        CombatBar.ApplyQsScalingSettings()
                    end
                end,
                width = "half",
            },
            { type = "divider" },
            {
                type = "description",
                title = "[ |cffdf80ULTスロットのサイズ調整|r ]",
                width = "full",
            },
            {
                type = "description",
                title = "[ |cffdf80キーボードUI|r ]",
                width = "full",
            },
            {
                type = "checkbox",
                name = "ULTのサイズ変更を有効化(キーボード)",
                default = defaults.ultScaling.kb.enable,
                getFunc = function ()
                    return SV.ultScaling.kb.enable
                end,
                setFunc = function (value)
                    SV.ultScaling.kb.enable = value or false
                    if CombatBar.style == 1 then
                        CombatBar.ApplyUltScalingSettings()
                    end
                end,
                width = "half",
            },
            {
                type = "slider",
                name = "ULTのサイズ(キーボード)",
                default = defaults.ultScaling.kb.scale,
                min = 1,
                max = 500,
                step = 1,
                disabled = function ()
                    return not SV.ultScaling.kb.enable
                end,
                getFunc = function ()
                    return SV.ultScaling.kb.scale
                end,
                setFunc = function (value)
                    SV.ultScaling.kb.scale = value
                    if CombatBar.style == 1 then
                        CombatBar.ApplyUltScalingSettings()
                    end
                end,
                width = "half",
            },
            {
                type = "description",
                title = "[ |cffdf80ゲームパッドUI|r ]",
                width = "full",
            },
            {
                type = "checkbox",
                name = "ULTのサイズ変更を有効化(ゲームパッド)",
                default = defaults.ultScaling.gp.enable,
                getFunc = function ()
                    return SV.ultScaling.gp.enable
                end,
                setFunc = function (value)
                    SV.ultScaling.gp.enable = value or false
                    if CombatBar.style == 2 then
                        CombatBar.ApplyUltScalingSettings()
                    end
                end,
                width = "half",
            },
            {
                type = "slider",
                name = "ULTのサイズ(ゲームパッド)",
                default = defaults.ultScaling.gp.scale,
                min = 1,
                max = 500,
                step = 1,
                disabled = function ()
                    return not SV.ultScaling.gp.enable
                end,
                getFunc = function ()
                    return SV.ultScaling.gp.scale
                end,
                setFunc = function (value)
                    SV.ultScaling.gp.scale = value
                    if CombatBar.style == 2 then
                        CombatBar.ApplyUltScalingSettings()
                    end
                end,
                width = "half",
            },
            { type = "divider" },
            {
                type = "description",
                title = "[ |cffdf80バーの間隔とオフセット調整|r ]",
                width = "full",
            },
            {
                type = "slider",
                name = "横位置(X)",
                default = CombatBar.useGamepadActionBar and defaults.barXOffsetGP or defaults.barXOffsetKB,
                min = -1200,
                max = 1200,
                step = 1,
                getFunc = function ()
                    return CombatBar.useGamepadActionBar and SV.barXOffsetGP or SV.barXOffsetKB
                end,
                setFunc = function (value)
                    if CombatBar.useGamepadActionBar then
                        SV.barXOffsetGP = value
                    else
                        SV.barXOffsetKB = value
                    end
                    CombatBar.RefreshLayoutConstants()
                    local _, locked = GetActiveWeaponPairInfo()
                    RefreshBarLayout(locked)
                end,
                width = "half",
            },
            {
                type = "slider",
                name = "縦位置(Y)",
                default = CombatBar.useGamepadActionBar and defaults.barYOffsetGP or defaults.barYOffsetKB,
                min = -600,
                max = 600,
                step = 1,
                getFunc = function ()
                    return CombatBar.useGamepadActionBar and SV.barYOffsetGP or SV.barYOffsetKB
                end,
                setFunc = function (value)
                    if CombatBar.useGamepadActionBar then
                        SV.barYOffsetGP = value
                    else
                        SV.barYOffsetKB = value
                    end
                    CombatBar.RefreshLayoutConstants()
                    local _, locked = GetActiveWeaponPairInfo()
                    RefreshBarLayout(locked)
                    CombatBar.ApplyPosition()
                end,
                width = "half",
            },
            {
                type = "slider",
                name = "ボタンの間隔(X)",
                default = CombatBar.useGamepadActionBar and defaults.abilitySlotOffsetXGP or defaults.abilitySlotOffsetXKB,
                min = -600,
                max = 600,
                step = 1,
                getFunc = function ()
                    return CombatBar.useGamepadActionBar and SV.abilitySlotOffsetXGP or SV.abilitySlotOffsetXKB
                end,
                setFunc = function (value)
                    if CombatBar.useGamepadActionBar then
                        SV.abilitySlotOffsetXGP = value
                    else
                        SV.abilitySlotOffsetXKB = value
                    end
                    CombatBar.RefreshLayoutConstants()
                    CombatBar.SetupButtons(CombatBar.constants.style)
                    local _, locked = GetActiveWeaponPairInfo()
                    RefreshBarLayout(locked)
                end,
                width = "half",
            },
        }
        for k, v in pairs(miscScalingTable) do
            table.insert(optionsTable[tableIndex].controls, v)
        end
        tableIndex = tableIndex + 1

        table.insert(optionsTable,
            {
                type = "submenu",
                name = "|cFFFACD一般|r",
                controls =
                {

                    -- ============[	Font/Back Bar Settings	]===============
                    {
                        type = "description",
                        title = "[ |cffdf80フロントバーとバックバーの位置|r ]",
                        text = "変更は武器を切り替えた後に反映されます。",
                        width = "full",
                    },
                    {
                        type = "checkbox",
                        name = "バー位置を固定",
                        tooltip = "武器を切り替えてもフロントバーとバックバーの位置を入れ替えません。",
                        default = defaults.staticBars,
                        getFunc = function ()
                            return SV.staticBars
                        end,
                        setFunc = function (value)
                            SV.staticBars = value or false
                            local _, locked = GetActiveWeaponPairInfo()
                            RefreshBarLayout(locked)
                        end,
                        width = "half",
                    },
                    {
                        type = "checkbox",
                        name = "フロントバーを上に表示(位置固定時のみ)",
                        tooltip = "オン = フロントバーが上、バックバーが下。\nオフ = フロントバーが下、バックバーが上。",
                        default = defaults.frontBarTop,
                        disabled = function ()
                            return not SV.staticBars
                        end,
                        getFunc = function ()
                            return SV.frontBarTop
                        end,
                        setFunc = function (value)
                            SV.frontBarTop = value or false
                            local _, locked = GetActiveWeaponPairInfo()
                            RefreshBarLayout(locked)
                        end,
                        width = "half",
                    },
                    {
                        type = "checkbox",
                        name = "アクティブバーを上に表示(位置固定でない時のみ)",
                        tooltip = "オン = アクティブバーが上。\nオフ = アクティブバーが下。",
                        default = defaults.activeBarTop,
                        disabled = function ()
                            return SV.staticBars
                        end,
                        getFunc = function ()
                            return SV.activeBarTop
                        end,
                        setFunc = function (value)
                            SV.activeBarTop = value or false
                            local _, locked = GetActiveWeaponPairInfo()
                            RefreshBarLayout(locked)
                        end,
                        width = "half",
                    },

                    -- ============[	Active Bar Visuals	]====================
                    {
                        type = "description",
                        title = CombatBar.strings.catFBVisual,
                        text = "",
                        width = "full",
                    },
                    {
                        type = "checkbox",
                        name = CombatBar.strings.applyActiveBarAlphaName,
                        tooltip = CombatBar.strings.applyActiveBarAlphaTT,
                        default = defaults.applyActiveBarAlpha,
                        getFunc = function ()
                            return SV.applyActiveBarAlpha
                        end,
                        setFunc = function (value)
                            SV.applyActiveBarAlpha = value or false
                            CombatBar.RefreshActiveBarIconVisuals()
                        end,
                        width = "full",
                    },
                    {
                        type = "slider",
                        name = CombatBar.strings.alphaUsableName,
                        tooltip = CombatBar.strings.alphaUsableTT,
                        default = defaults.alphaUsable,
                        disabled = function ()
                            return not SV.applyActiveBarAlpha
                        end,
                        min = 0,
                        max = 100,
                        step = 1,
                        getFunc = function ()
                            return SV.alphaUsable
                        end,
                        setFunc = function (value)
                            SV.alphaUsable = value
                            CombatBar.RefreshActiveBarIconVisuals()
                        end,
                        width = "half",
                    },
                    {
                        type = "slider",
                        name = CombatBar.strings.alphaUnusableName,
                        tooltip = CombatBar.strings.alphaUnusableTT,
                        default = defaults.alphaUnusable,
                        disabled = function ()
                            return not SV.applyActiveBarAlpha
                        end,
                        min = 0,
                        max = 100,
                        step = 1,
                        getFunc = function ()
                            return SV.alphaUnusable
                        end,
                        setFunc = function (value)
                            SV.alphaUnusable = value
                            CombatBar.RefreshActiveBarIconVisuals()
                        end,
                        width = "half",
                    },
                    {
                        type = "checkbox",
                        name = CombatBar.strings.applyActiveBarDesaturationName,
                        tooltip = CombatBar.strings.applyActiveBarDesaturationTT,
                        default = defaults.applyActiveBarDesaturation,
                        getFunc = function ()
                            return SV.applyActiveBarDesaturation
                        end,
                        setFunc = function (value)
                            SV.applyActiveBarDesaturation = value or false
                            CombatBar.RefreshActiveBarIconVisuals()
                        end,
                        width = "full",
                    },
                    {
                        type = "slider",
                        name = CombatBar.strings.desatUsableName,
                        tooltip = CombatBar.strings.desatUsableTT,
                        default = defaults.desatUsable,
                        disabled = function ()
                            return not SV.applyActiveBarDesaturation
                        end,
                        min = 0,
                        max = 100,
                        step = 1,
                        getFunc = function ()
                            return SV.desatUsable
                        end,
                        setFunc = function (value)
                            SV.desatUsable = value
                            CombatBar.RefreshActiveBarIconVisuals()
                        end,
                        width = "half",
                    },
                    {
                        type = "slider",
                        name = CombatBar.strings.desatUnusableName,
                        tooltip = CombatBar.strings.desatUnusableTT,
                        default = defaults.desatUnusable,
                        disabled = function ()
                            return not SV.applyActiveBarDesaturation
                        end,
                        min = 0,
                        max = 100,
                        step = 1,
                        getFunc = function ()
                            return SV.desatUnusable
                        end,
                        setFunc = function (value)
                            SV.desatUnusable = value
                            CombatBar.RefreshActiveBarIconVisuals()
                        end,
                        width = "half",
                    },
                    {
                        type = "checkbox",
                        name = CombatBar.strings.applyActiveBarTintName,
                        tooltip = CombatBar.strings.applyActiveBarTintTT,
                        default = defaults.applyActiveBarTint,
                        getFunc = function ()
                            return SV.applyActiveBarTint
                        end,
                        setFunc = function (value)
                            SV.applyActiveBarTint = value or false
                            CombatBar.RefreshActiveBarIconVisuals()
                        end,
                        width = "full",
                    },
                    {
                        type = "colorpicker",
                        name = CombatBar.strings.tintUsableName,
                        tooltip = CombatBar.strings.tintUsableTT,
                        default = ZO_ColorDef:New(unpack(defaults.tintUsable)),
                        disabled = function ()
                            return not SV.applyActiveBarTint
                        end,
                        getFunc = function ()
                            return unpack(SV.tintUsable)
                        end,
                        setFunc = function (r, g, b, a)
                            SV.tintUsable = { r, g, b, a }
                            CombatBar.RefreshActiveBarIconVisuals()
                        end,
                        width = "half",
                    },
                    {
                        type = "colorpicker",
                        name = CombatBar.strings.tintUnusableName,
                        tooltip = CombatBar.strings.tintUnusableTT,
                        default = ZO_ColorDef:New(unpack(defaults.tintUnusable)),
                        disabled = function ()
                            return not SV.applyActiveBarTint
                        end,
                        getFunc = function ()
                            return unpack(SV.tintUnusable)
                        end,
                        setFunc = function (r, g, b, a)
                            SV.tintUnusable = { r, g, b, a }
                            CombatBar.RefreshActiveBarIconVisuals()
                        end,
                        width = "half",
                    },
                    {
                        type = "slider",
                        name = CombatBar.strings.overlayBgActiveName,
                        tooltip = CombatBar.strings.buttonBackdropAlphaTT,
                        default = defaults.overlayBgAlphaActive,
                        min = 0,
                        max = 100,
                        step = 1,
                        getFunc = function ()
                            return SV.overlayBgAlphaActive
                        end,
                        setFunc = overlayVisualSetting(function (value)
                            SV.overlayBgAlphaActive = value
                        end),
                        width = "half",
                    },
                    { type = "description", text = "", width = "full" },

                    -- ============[	Inactive Bar Visuals	]=====================
                    {
                        type = "description",
                        title = CombatBar.strings.catBBVisual,
                        text = "",
                        width = "full",
                    },
                    {
                        type = "slider",
                        name = CombatBar.strings.alphaName,
                        tooltip = CombatBar.strings.alphaTT,
                        default = defaults.alphaInactive,
                        min = 0,
                        max = 100,
                        step = 1,
                        getFunc = function ()
                            return SV.alphaInactive
                        end,
                        setFunc = overlayVisualSetting(function (value)
                            SV.alphaInactive = value
                        end),
                        width = "half",
                    },
                    {
                        type = "slider",
                        name = CombatBar.strings.desatName,
                        tooltip = CombatBar.strings.desatTT,
                        default = defaults.desaturationInactive,
                        min = 0,
                        max = 100,
                        step = 1,
                        getFunc = function ()
                            return SV.desaturationInactive
                        end,
                        setFunc = overlayVisualSetting(function (value)
                            SV.desaturationInactive = value
                        end),
                        width = "half",
                    },
                    {
                        type = "colorpicker",
                        name = CombatBar.strings.tintInactiveName,
                        tooltip = CombatBar.strings.tintInactiveTT,
                        default = ZO_ColorDef:New(unpack(defaults.tintInactive)),
                        getFunc = function ()
                            return unpack(SV.tintInactive)
                        end,
                        setFunc = overlayVisualSetting(function (r, g, b, a)
                            SV.tintInactive = { r, g, b, a }
                        end),
                        width = "half",
                    },
                    {
                        type = "slider",
                        name = CombatBar.strings.overlayBgInactiveName,
                        tooltip = CombatBar.strings.buttonBackdropAlphaTT,
                        default = defaults.overlayBgAlphaInactive,
                        min = 0,
                        max = 100,
                        step = 1,
                        getFunc = function ()
                            return SV.overlayBgAlphaInactive
                        end,
                        setFunc = overlayVisualSetting(function (value)
                            SV.overlayBgAlphaInactive = value
                        end),
                        width = "half",
                    },
                    { type = "description", text = "", width = "full" },
                    {
                        type = "description",
                        title = "[ |cffdf80ホットキーテキスト|r ]",
                        text = "",
                        width = "full",
                    },
                    {
                        type = "checkbox",
                        name = "ホットキーを表示",
                        tooltip = "アクションバーの下にホットキーを表示します。",
                        default = defaults.showHotkeys,
                        getFunc = function ()
                            return SV.showHotkeys
                        end,
                        setFunc = function (value)
                            SV.showHotkeys = value or false
                            CombatBar.HideHotkeys(not SV.showHotkeys)
                        end,
                        width = "half",
                    },
                    { type = "description", text = "", width = "half" },
                },
            })
        tableIndex = tableIndex + 1

        table.insert(optionsTable,
            {
                -- ============[	UI Customization	]===================
                type = "submenu",
                name = "|cFFFACDUIカスタマイズ|r",
                controls = {}
            })

        table.insert(optionsTable[tableIndex].controls,
            {
                -- ============[	Button Frames	]=======================
                type = "description",
                title = "[ |cffdf80ボタンフレーム|r ]",
                width = "full",
            })

        if not IsConsoleUI() then
            local kbCustomizationTable =
            {
                {
                    type = "checkbox",
                    name = "カスタムフレーム(キーボード)",
                    tooltip = "アクションバーのボタンの周りにフレームを表示します。",
                    default = defaults.showFrames,
                    disabled = function ()
                        return (CombatBar.style == 2 or SV.forceGamepadStyle)
                    end, -- IsInGamepadPreferredMode() end,
                    getFunc = function ()
                        return SV.showFrames
                    end,
                    setFunc = function (value)
                        SV.showFrames = value or false
                        CombatBar.ConfigureFrames()
                    end,
                    width = "half",
                },
                {
                    type = "colorpicker",
                    name = "フレームの色",
                    default = ZO_ColorDef:New(unpack(defaults.frameColor)),
                    disabled = function ()
                        return (CombatBar.style == 2 --[[IsInGamepadPreferredMode()]] or (not SV.showFrames))
                    end,
                    getFunc = function ()
                        return unpack(SV.frameColor)
                    end,
                    setFunc = function (r, g, b, a)
                        SV.frameColor = { r, g, b, a }
                        CombatBar.SetFrameColor()
                    end,
                    width = "half",
                },
                {
                    type = "slider",
                    name = CombatBar.strings.overlayFrameActiveName,
                    tooltip = CombatBar.strings.frameBorderAlphaTT,
                    default = defaults.overlayFrameAlphaActive,
                    disabled = function ()
                        return (CombatBar.style == 2 or SV.forceGamepadStyle or not SV.showFrames)
                    end,
                    min = 0,
                    max = 100,
                    step = 1,
                    getFunc = function ()
                        return SV.overlayFrameAlphaActive
                    end,
                    setFunc = overlayVisualSetting(function (value)
                        SV.overlayFrameAlphaActive = value
                    end),
                    width = "half",
                },
                {
                    type = "slider",
                    name = CombatBar.strings.overlayFrameInactiveName,
                    tooltip = CombatBar.strings.frameBorderAlphaTT,
                    default = defaults.overlayFrameAlphaInactive,
                    disabled = function ()
                        return (CombatBar.style == 2 or SV.forceGamepadStyle or not SV.showFrames)
                    end,
                    min = 0,
                    max = 100,
                    step = 1,
                    getFunc = function ()
                        return SV.overlayFrameAlphaInactive
                    end,
                    setFunc = overlayVisualSetting(function (value)
                        SV.overlayFrameAlphaInactive = value
                    end),
                    width = "half",
                },
            }
            for k, v in pairs(kbCustomizationTable) do
                table.insert(optionsTable[tableIndex].controls, v)
            end
        end

        local customizationTable =
        {
            {
                type = "checkbox",
                name = "標準フレームを非表示",
                tooltip = "標準のアクションボタンのフレームを非表示にします。\nこの設定をオンにしていた場合、オフに戻す際はUIを再読み込みしないと非アクティブバーに正しく表示されません。",
                default = defaults.hideDefaultFrames,
                getFunc = function ()
                    return SV.hideDefaultFrames
                end,
                setFunc = function (value)
                    SV.hideDefaultFrames = value or false
                    CombatBar.ConfigureFrames()
                end,
                width = "half",
            },
            {
                type = "checkbox",
                name = "細いフレームを使用(ゲームパッド)",
                tooltip = "",
                default = defaults.useThinFrames,
                disabled = function ()
                    return not (CombatBar.style == 2)
                end, -- IsInGamepadPreferredMode() end,
                getFunc = function ()
                    return SV.useThinFrames
                end,
                setFunc = function (value)
                    SV.useThinFrames = value or false
                    CombatBar.ConfigureFrames()
                end,
                width = "half",
            },
            { type = "divider" },
            -- ============[	Active Highlight	]===================
            {
                type = "description",
                title = "[ |cffdf80アクティブスキルのハイライト|r ]",
                text = "",
                width = "full",
            },
            {
                type = "checkbox",
                name = "ハイライトを表示",
                tooltip = "アクティブなスキルがハイライト表示されます。",
                default = defaults.showHighlight,
                getFunc = function ()
                    return SV.showHighlight
                end,
                setFunc = function (value)
                    SV.showHighlight = value or false
                    CombatBar.RefreshHighlightConfiguration()
                end,
                width = "half",
            },
            {
                type = "colorpicker",
                name = "ハイライトの色",
                default = ZO_ColorDef:New(unpack(defaults.highlightColor)),
                disabled = function ()
                    return not SV.showHighlight
                end,
                getFunc = function ()
                    return unpack(SV.highlightColor)
                end,
                setFunc = function (r, g, b, a)
                    SV.highlightColor = { r, g, b, a }
                    CombatBar.RefreshHighlightConfiguration()
                end,
                width = "half",
            },
            {
                type = "checkbox",
                name = "ULTのハイライトを表示",
                tooltip = "ULTの効果時間中にハイライト表示されます。",
                default = defaults.showHighlight,
                getFunc = function ()
                    return SV.showUltHighlight
                end,
                setFunc = function (value)
                    SV.showUltHighlight = value or false
                    CombatBar.RefreshHighlightConfiguration()
                end,
                width = "half",
            },
            {
                type = "colorpicker",
                name = "ULTハイライトの色",
                default = ZO_ColorDef:New(unpack(defaults.highlightColor)),
                disabled = function ()
                    return not SV.showUltHighlight
                end,
                getFunc = function ()
                    return unpack(SV.ultHighlightColor)
                end,
                setFunc = function (r, g, b, a)
                    SV.ultHighlightColor = { r, g, b, a }
                    CombatBar.RefreshHighlightConfiguration()
                end,
                width = "half",
            },
            { type = "divider" },

            -- ============[   Toggled Highlight  ]===================
            {
                type = "description",
                title = "[ |cffdf80トグルスキルのハイライト|r ]",
                text = "トグルスキルが有効な間、ハイライトを別の色にするには、次の項目を<オン>にします。対応するトグルハイライト項目が有効な場合、<ハイライトを表示>や<ULTのハイライトを表示>の設定に関係なく、トグルスキルもハイライトされます。無効の場合は上の設定が使われます。",
                width = "full",
            },
            {
                type = "checkbox",
                name = "トグルのハイライト",
                default = defaults.toggledHighlight,
                getFunc = function ()
                    return SV.toggledHighlight
                end,
                setFunc = function (value)
                    SV.toggledHighlight = value or false
                    CombatBar.RefreshHighlightConfiguration()
                end,
                width = "half",
            },
            {
                type = "colorpicker",
                name = "トグルのハイライト色",
                default = ZO_ColorDef:New(unpack(defaults.toggledColor)),
                disabled = function ()
                    return not SV.toggledHighlight
                end,
                getFunc = function ()
                    return unpack(SV.toggledColor)
                end,
                setFunc = function (r, g, b, a)
                    SV.toggledColor = { r, g, b, a }
                    CombatBar.RefreshHighlightConfiguration()
                end,
                width = "half",
            },
            {
                type = "checkbox",
                name = "ULTトグルのハイライト",
                tooltip = "有効にすると、<ULTのハイライトを表示>の設定に関係なく、トグル式のULTもハイライトされます。",
                default = defaults.toggledHighlight,
                getFunc = function ()
                    return SV.ultToggledHighlight
                end,
                setFunc = function (value)
                    SV.ultToggledHighlight = value or false
                    CombatBar.RefreshHighlightConfiguration()
                end,
                width = "half",
            },
            {
                type = "colorpicker",
                name = "ULTトグルのハイライト色",
                default = ZO_ColorDef:New(unpack(defaults.toggledColor)),
                disabled = function ()
                    return not SV.ultToggledHighlight
                end,
                getFunc = function ()
                    return unpack(SV.ultToggledColor)
                end,
                setFunc = function (r, g, b, a)
                    SV.ultToggledColor = { r, g, b, a }
                    CombatBar.RefreshHighlightConfiguration()
                end,
                width = "half",
            },
            { type = "divider" },

            -- ============[  Active Bar Arrow  ]=====================
            {
                type = "description",
                title = "[ |cffdf80アクティブバーの矢印|r ]",
                text = "矢印表示を切り替えた後、武器を一度切り替えると反映されます。",
                width = "full",
            },
            {
                type = "checkbox",
                name = "矢印を表示",
                tooltip = "現在アクティブなバーの近くに矢印を表示します。",
                default = defaults.showArrow,
                getFunc = function ()
                    return SV.showArrow
                end,
                setFunc = function (value)
                    SV.showArrow = value or false
                    CombatBar.RefreshAdjacentSlots()
                end,
                width = "half",
            },
            {
                type = "checkbox",
                name = "標準の武器切替表示を使用",
                tooltip = "独自の矢印の代わりに、ゲーム標準の武器切替表示を使用します。",
                default = defaults.useDefaultWeaponSwap,
                getFunc = function ()
                    return SV.useDefaultWeaponSwap
                end,
                setFunc = function (value)
                    SV.useDefaultWeaponSwap = value or false
                    CombatBar.RefreshAdjacentSlots()
                end,
                width = "half",
            },
            {
                type = "colorpicker",
                name = "矢印の色",
                default = ZO_ColorDef:New(unpack(defaults.arrowColor)),
                disabled = function ()
                    return SV.useDefaultWeaponSwap or not SV.showArrow
                end,
                getFunc = function ()
                    return unpack(SV.arrowColor)
                end,
                setFunc = function (r, g, b, a)
                    SV.arrowColor = { r, g, b, a }
                    if (not SV.useDefaultWeaponSwap) and CB_ActionBarArrow then
                        CB_ActionBarArrow:SetColor(unpack(SV.arrowColor))
                    end
                end,
                width = "half",
            },
            {
                type = "checkbox",
                name = "標準の武器切替表示を中央に配置",
                tooltip = "オン: 標準の武器切替表示を2つのバーの中央に配置します。オフ: アクティブバーに合わせて配置します。",
                default = defaults.centerDefaultWeaponSwap,
                disabled = function ()
                    return not SV.useDefaultWeaponSwap
                end,
                getFunc = function ()
                    return SV.centerDefaultWeaponSwap
                end,
                setFunc = function (value)
                    SV.centerDefaultWeaponSwap = value or false
                    CombatBar.RefreshAdjacentSlots()
                end,
                width = "half",
            },
            { type = "divider" },

            -- =============[  Quickslot Position  ]==================
            {
                type = "checkbox",
                name = "クイックスロットの位置を調整",
                tooltip = "矢印が非表示の場合、クイックスロットをアクションバーに近づけます。\nゲームパッドUIでは、通常スキルボタンとULTボタンの間、およびULTボタンとコンパニオンULTボタンの間隔も調整します(ゲームパッドのULTホットキーが非表示の場合|cff6600のみ|r)。",
                default = defaults.moveQS,
                getFunc = function ()
                    return SV.moveQS
                end,
                setFunc = function (value)
                    SV.moveQS = value or false
                    CombatBar.RefreshAdjacentSlots()
                end,
                width = "half",
            },
            -- =============[  Miscellaneous  ]=================
            { type = "divider" },
            {
                type = "description",
                title = "[ |cffdf80その他|r ]",
                text = "その他の追加オプションです。",
                width = "full",
            },
            {
                type = "checkbox",
                name = "ゲームパッド式アクションバーを強制的に有効化",
                tooltip =
                "ゲームパッドUIでは、追加のアクションバーアニメーションとスタイルが有効になります。初期状態ではコントローラー使用時、またはアクセシビリティモードの有効化後のみ利用できます。この設定はそれらの追加UI要素を強制的に有効にします。Animated Action Bar(@Geldis1306、@undcdd)から許可を得て流用しています。",
                default = defaults.forceGamepadStyle,
                getFunc = function ()
                    return SV.forceGamepadStyle
                end,
                setFunc = function (value)
                    SV.forceGamepadStyle = value or false
                    CombatBar.OnUIModeChanged()
                end,
                width = "full",
            },
            {
                type = "checkbox",
                name = "スキルのキー押下アニメーションを使用(キーボード)",
                tooltip =
                "アクションバーのボタンに、押下と解放のバウンスアニメーションを再生します。押している間ボタンが縮み、離すと元に戻ります。ゲームパッドのバウンスのタイミングをキーボード用に合わせたものです。",
                default = defaults.keyboardBounceAnimation,
                disabled = function ()
                    return CombatBar.style == 2 or SV.forceGamepadStyle
                end,
                getFunc = function ()
                    return SV.keyboardBounceAnimation
                end,
                setFunc = function (value)
                    SV.keyboardBounceAnimation = value or false
                    CombatBar.UpdateStyle()
                    CombatBar.RefreshBounceAnimations()
                end,
                width = "full",
            },
            {
                type = "checkbox",
                name = "ゲームパッドのULTホットキーを表示",
                tooltip = "ゲームパッドUIでLB RBの表示を出します。",
                default = defaults.showHotkeysUltGP,
                getFunc = function ()
                    return SV.showHotkeysUltGP
                end,
                setFunc = function (value)
                    SV.showHotkeysUltGP = value or false
                    CombatBar.HideHotkeys(not SV.showHotkeys)
                    CombatBar.RefreshAdjacentSlots()
                end,
                disabled = function ()
                    return CombatBar.style ~= 2
                end,
                width = "full",
            },
            {
                type = "checkbox",
                name = "コンパニオンのULTスロットを非表示",
                tooltip = "コンパニオンがULTをセットしているかに関係なく、コンパニオンのULTスロットを非表示にします。",
                default = defaults.hideCompanionUlt,
                getFunc = function ()
                    return SV.hideCompanionUlt
                end,
                setFunc = function (value)
                    SV.hideCompanionUlt = value or false
                    CombatBar.HandleCompanionUltimate()
                end,
                width = "full",
            },
            -- =============[  OneBar Mode  ]==================
            {
                type = "checkbox",
                name = "ロックされたアクションバーを非表示",
                tooltip = "有効にすると、オークンソウル装備時や人狼変身時などにロックされた非アクティブのアクションバーを非表示にします。",
                default = defaults.hideLockedBar,
                getFunc = function ()
                    return SV.hideLockedBar
                end,
                setFunc = function (value)
                    SV.hideLockedBar = value or false
                    local _, locked = GetActiveWeaponPairInfo()
                    CombatBar.OnWeaponSwapLocked(locked, nil, true, SV.hideLockedBar)
                end,
                width = "full"
            },
            {
                type = "checkbox",
                name = "ロック時にアクティブバーを再配置",
                tooltip = "ロックされたアクションバーが非表示の間、アクティブバーの位置を再調整します。",
                default = defaults.repositionActiveBar,
                getFunc = function ()
                    return SV.repositionActiveBar
                end,
                setFunc = function (value)
                    SV.repositionActiveBar = value or false
                    local _, locked = GetActiveWeaponPairInfo()
                    CombatBar.OnWeaponSwapLocked(locked, nil, true, SV.hideLockedBar)
                end,
                width = "full"
            },
            {
                type = "checkbox",
                name = "非アクティブバーの未使用スロットを非表示",
                tooltip = "非アクティブバーで、タイマーが動いていないスロットを非表示にします。",
                default = defaults.hideInactiveSlots,
                getFunc = function ()
                    return SV.hideInactiveSlots
                end,
                setFunc = geometrySetting(function (value)
                    SV.hideInactiveSlots = value or false
                end),
                width = "full"
            },
            -- =============[  Skill Styles  ]==================
            {
                type = "checkbox",
                name = "スキルスタイルをアクションバーに適用",
                tooltip = "スキルスタイルが解放・有効化されていて、該当スキルがバーにセットされている場合、通常のアイコンの代わりにスキルスタイルのアイコンを使用します。",
                default = defaults.applyActionBarSkillStyles,
                getFunc = function ()
                    return SV.applyActionBarSkillStyles
                end,
                setFunc = function (value)
                    SV.applyActionBarSkillStyles = value or false
                    CombatBar.ResetActiveBarSkillStyles()
                end,
                width = "full",
            },
        }
        for k, v in pairs(customizationTable) do
            table.insert(optionsTable[tableIndex].controls, v)
        end
        tableIndex = tableIndex + 1

        table.insert(optionsTable,
            {
                type = "submenu",
                name = "|cFFFACDタイマー表示|r",
                controls = {}
            })

        table.insert(optionsTable[tableIndex].controls,
            {
                type = "submenu",
                name = "|cFFFACD情報|r",
                controls =
                {
                    {
                        type = "description",
                        text = CombatBar.strings.subTimerDesc,
                        width = "full",
                    },
                },
            })

        -- ============[ Keyboard UI ]=========================
        if not IsConsoleUI() then
            table.insert(optionsTable[tableIndex].controls,
                {
                    type = "submenu",
                    name = "|cFFFACDキーボードUI|r",
                    controls =
                    {

                        -- ============[ Keyboard Duration ]====================
                        {
                            type = "submenu",
                            name = "|cFFFACDタイマー表示設定|r",
                            controls =
                            {
                                {
                                    type = "dropdown",
                                    name = "タイマーフォント",
                                    scrollable = true,
                                    tooltip = "タイマーに使用するフォントを選択します。",
                                    choices = fontChoices,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.fontNameKB
                                    end,
                                    setFunc = function (value)
                                        SV.fontNameKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.duration.font = value
                                            CombatBar.ApplyTimerFont()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.fontNameKB,
                                },
                                {
                                    type = "slider",
                                    name = "タイマーフォントサイズ",
                                    min = 10,
                                    max = 50,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.fontSizeKB
                                    end,
                                    setFunc = function (value)
                                        SV.fontSizeKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.duration.size = value
                                            CombatBar.ApplyTimerFont()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.fontSizeKB,
                                },
                                {
                                    type = "dropdown",
                                    name = "タイマーフォントスタイル",
                                    tooltip = "タイマーフォントの縁取り効果を選択します。",
                                    choices = FONT_STYLE_NAMES,
                                    choicesValues = FONT_STYLE_VALUES,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.fontTypeKB
                                    end,
                                    setFunc = function (value)
                                        SV.fontTypeKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.duration.outline = value
                                            CombatBar.ApplyTimerFont()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.fontTypeKB,
                                },
                                {
                                    type = "slider",
                                    name = "タイマーの高さを調整",
                                    tooltip = "タイマーを [<- 下] または [上 ->] に移動",
                                    default = defaults.timeYKB,
                                    min = -15,
                                    max = 15,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.timeYKB
                                    end,
                                    setFunc = function (value)
                                        SV.timeYKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.duration.y = value
                                            CombatBar.AdjustTimerY()
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "フロントバーのタイマー位置オフセット",
                                    tooltip = "フロントバーのタイマーを上下に移動します。",
                                    default = defaults.timeFrontOffsetKB,
                                    min = -30,
                                    max = 30,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.timeFrontOffsetKB
                                    end,
                                    setFunc = function (value)
                                        SV.timeFrontOffsetKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.duration.frontOffset = value
                                            CombatBar.AdjustTimerY()
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "バックバーのタイマー位置オフセット",
                                    tooltip = "バックバーのタイマーを上下に移動します。",
                                    default = defaults.timeBackOffsetKB,
                                    min = -30,
                                    max = 30,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.timeBackOffsetKB
                                    end,
                                    setFunc = function (value)
                                        SV.timeBackOffsetKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.duration.backOffset = value
                                            CombatBar.AdjustTimerY()
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "colorpicker",
                                    name = "タイマーの色",
                                    default = ZO_ColorDef:New(unpack(defaults.timeColorKB)),
                                    getFunc = function ()
                                        return unpack(SV.timeColorKB)
                                    end,
                                    setFunc = function (r, g, b)
                                        SV.timeColorKB = { r, g, b }
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.duration.color = SV.timeColorKB
                                        end
                                    end,
                                    width = "half",
                                },
                            },
                        },

                        -- ============[ Keyboard Stacks ]======================
                        {
                            type = "submenu",
                            name = "|cFFFACDスタック表示設定|r",
                            controls =
                            {
                                {
                                    type = "dropdown",
                                    name = "スタックフォント",
                                    scrollable = true,
                                    tooltip = "キーボードUIのスタック数に使用するフォントを選択します。",
                                    choices = fontChoices,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.fontNameStackKB
                                    end,
                                    setFunc = function (value)
                                        SV.fontNameStackKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.stacks.font = value
                                            CombatBar.ApplyStackFont()
                                        end
                                    end,
                                    default = defaults.fontNameStackKB,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "スタックフォントサイズ",
                                    min = 10,
                                    max = 25,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.fontSizeStackKB
                                    end,
                                    setFunc = function (value)
                                        SV.fontSizeStackKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.stacks.size = value
                                            CombatBar.ApplyStackFont()
                                        end
                                    end,
                                    default = defaults.fontSizeStackKB,
                                    width = "half",
                                },
                                {
                                    type = "dropdown",
                                    name = "スタックフォントスタイル",
                                    tooltip = "スタックフォントの縁取り効果を選択します。",
                                    choices = FONT_STYLE_NAMES,
                                    choicesValues = FONT_STYLE_VALUES,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.fontTypeStackKB
                                    end,
                                    setFunc = function (value)
                                        SV.fontTypeStackKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.stacks.outline = value
                                            CombatBar.ApplyStackFont()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.fontTypeStackKB,
                                },
                                {
                                    type = "colorpicker",
                                    name = "スタックの色",
                                    default = ZO_ColorDef:New(unpack(defaults.stackColorKB)),
                                    getFunc = function ()
                                        return unpack(SV.stackColorKB)
                                    end,
                                    setFunc = function (r, g, b)
                                        SV.stackColorKB = { r, g, b }
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.stacks.color = SV.stackColorKB
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "横位置",
                                    tooltip = "スタックを [<- 左] または [右 ->] に移動",
                                    default = defaults.stackXKB,
                                    min = 0,
                                    max = 40,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.stackXKB
                                    end,
                                    setFunc = function (value)
                                        SV.stackXKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.stacks.x = value
                                            CombatBar.ApplyStackPosition()
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "縦位置",
                                    tooltip = "スタックを [<- 上] または [下 ->] に移動",
                                    default = defaults.stackYKB,
                                    min = 0,
                                    max = 40,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.stackYKB
                                    end,
                                    setFunc = function (value)
                                        SV.stackYKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.stacks.y = value
                                            CombatBar.ApplyStackPosition()
                                        end
                                    end,
                                    width = "half",
                                },
                            },
                        },

                        -- ============[ Keyboard Targets ]======================
                        {
                            type = "submenu",
                            name = "|cFFFACDターゲット表示設定|r",
                            controls =
                            {
                                {
                                    type = "dropdown",
                                    name = "ターゲットフォント",
                                    scrollable = true,
                                    tooltip = "キーボードUIのターゲット数に使用するフォントを選択します。",
                                    choices = fontChoices,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.fontNameTargetKB
                                    end,
                                    setFunc = function (value)
                                        SV.fontNameTargetKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.targets.font = value
                                            CombatBar.ApplyTargetFont()
                                        end
                                    end,
                                    default = defaults.fontNameTargetKB,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "ターゲットフォントサイズ",
                                    min = 10,
                                    max = 25,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.fontSizeTargetKB
                                    end,
                                    setFunc = function (value)
                                        SV.fontSizeTargetKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.targets.size = value
                                            CombatBar.ApplyTargetFont()
                                        end
                                    end,
                                    default = defaults.fontSizeTargetKB,
                                    width = "half",
                                },
                                {
                                    type = "dropdown",
                                    name = "ターゲットフォントスタイル",
                                    tooltip = "ターゲットフォントの縁取り効果を選択します。",
                                    choices = FONT_STYLE_NAMES,
                                    choicesValues = FONT_STYLE_VALUES,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.fontTypeTargetKB
                                    end,
                                    setFunc = function (value)
                                        SV.fontTypeTargetKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.targets.outline = value
                                            CombatBar.ApplyTargetFont()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.fontTypeTargetKB,
                                },
                                {
                                    type = "colorpicker",
                                    name = "ターゲットの色",
                                    default = ZO_ColorDef:New(unpack(defaults.targetColorKB)),
                                    getFunc = function ()
                                        return unpack(SV.targetColorKB)
                                    end,
                                    setFunc = function (r, g, b)
                                        SV.targetColorKB = { r, g, b }
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.targets.color = SV.targetColorKB
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "横位置",
                                    tooltip = "ターゲットを [<- 左] または [右 ->] に移動",
                                    default = defaults.targetXKB,
                                    min = 0,
                                    max = 40,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.targetXKB
                                    end,
                                    setFunc = function (value)
                                        SV.targetXKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.targets.x = value
                                            CombatBar.ApplyTargetPosition()
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "縦位置",
                                    tooltip = "ターゲットを [<- 上] または [下 ->] に移動",
                                    default = defaults.targetYKB,
                                    min = 0,
                                    max = 40,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.targetYKB
                                    end,
                                    setFunc = function (value)
                                        SV.targetYKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.targets.y = value
                                            CombatBar.ApplyTargetPosition()
                                        end
                                    end,
                                    width = "half",
                                },
                            },
                        },

                        -- ==========[ Keyboard Ultimate Duration ]=============
                        {
                            type = "submenu",
                            name = "|cFFFACDULTタイマー設定|r",
                            controls =
                            {
                                {
                                    type = "checkbox",
                                    name = "ULTタイマーを表示",
                                    default = defaults.ultShowKB,
                                    getFunc = function ()
                                        return SV.ultShowKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultShowKB = value or false
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.duration.show = value
                                            -- CombatBar.ToggleUltimateValue()
                                        end
                                    end,
                                    width = "half",
                                },
                                { type = "description", text = "", width = "full" },
                                {
                                    type = "dropdown",
                                    name = "ULTタイマーのフォント",
                                    scrollable = true,
                                    tooltip = "タイマーに使用するフォントを選択します。",
                                    choices = fontChoices,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.ultNameKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultNameKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.duration.font = value
                                            CombatBar.ApplyUltFont(true)
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.ultNameKB,
                                },
                                {
                                    type = "slider",
                                    name = "ULTタイマーのフォントサイズ",
                                    min = 10,
                                    max = 30,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.ultSizeKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultSizeKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.duration.size = value
                                            CombatBar.ApplyUltFont(true)
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.ultSizeKB,
                                },
                                {
                                    type = "dropdown",
                                    name = "ULTタイマーのフォントスタイル",
                                    tooltip = "タイマーフォントの縁取り効果を選択します。",
                                    choices = FONT_STYLE_NAMES,
                                    choicesValues = FONT_STYLE_VALUES,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.ultTypeKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultTypeKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.duration.outline = value
                                            CombatBar.ApplyUltFont(true)
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.ultTypeKB,
                                },
                                {
                                    type = "colorpicker",
                                    name = "ULTタイマーの色",
                                    default = ZO_ColorDef:New(unpack(defaults.ultColorKB)),
                                    getFunc = function ()
                                        return unpack(SV.ultColorKB)
                                    end,
                                    setFunc = function (r, g, b)
                                        SV.ultColorKB = { r, g, b }
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.duration.color = SV.ultColorKB
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "縦",
                                    tooltip = "[<- 下] または [上 ->]",
                                    default = defaults.ultYKB,
                                    min = -50,
                                    max = 50,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.ultYKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultYKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.duration.y = value
                                            CombatBar.AdjustUltTimer(true)
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "横",
                                    tooltip = "[<- 左] または [右 ->]",
                                    default = defaults.ultXKB,
                                    min = -50,
                                    max = 50,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.ultXKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultXKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.duration.x = value
                                            CombatBar.AdjustUltTimer(true)
                                        end
                                    end,
                                    width = "half",
                                },
                            },
                        },

                        -- ===========[ Keyboard Ultimate Value ]===============
                        {
                            type = "submenu",
                            name = "|cFFFACDULT数値設定|r",
                            controls =
                            {
                                {
                                    type = "checkbox",
                                    name = "ULTの数値を表示",
                                    default = defaults.ultValueEnableKB,
                                    getFunc = function ()
                                        return SV.ultValueEnableKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultValueEnableKB = value or false
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.value.show = value
                                            CombatBar.ToggleUltimateValue()
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "dropdown",
                                    name = "表示モード",
                                    tooltip = "動的: 現在値がコスト未満なら「現在値 / コスト」、発動可能なら現在値のみ表示します。\n固定: 常に「現在値 / コスト」を表示します。",
                                    choices = CombatBar.GetUltValueOptions(),
                                    getFunc = function ()
                                        return CombatBar.GetUltValueMode(1)
                                    end,
                                    setFunc = function (mode)
                                        SV.ultValueModeKB = ultModeOptions[mode]
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.value.mode = SV.ultValueModeKB
                                            CombatBar.UpdateUltValueMode()
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "dropdown",
                                    name = "ULT数値のフォント",
                                    scrollable = true,
                                    tooltip = "数値に使用するフォントを選択します。",
                                    choices = fontChoices,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.ultValueNameKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultValueNameKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.value.font = value
                                            CombatBar.ApplyUltValueFont()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.ultValueNameKB,
                                },
                                {
                                    type = "slider",
                                    name = "ULT数値のフォントサイズ",
                                    min = 10,
                                    max = 60,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.ultValueSizeKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultValueSizeKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.value.size = value
                                            CombatBar.ApplyUltValueFont()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.ultValueSizeKB,
                                },
                                {
                                    type = "dropdown",
                                    name = "ULT数値のフォントスタイル",
                                    tooltip = "数値フォントの縁取り効果を選択します。",
                                    choices = FONT_STYLE_NAMES,
                                    choicesValues = FONT_STYLE_VALUES,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.ultValueTypeKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultValueTypeKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.value.outline = value
                                            CombatBar.ApplyUltValueFont()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.ultValueTypeKB,
                                },
                                {
                                    type = "slider",
                                    name = "縦",
                                    tooltip = "[<- 下] または [上 ->]",
                                    default = defaults.ultValueYKB,
                                    min = -500,
                                    max = 500,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.ultValueYKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultValueYKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.value.y = value
                                            CombatBar.AdjustUltValue()
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "横",
                                    tooltip = "[<- 左] または [右 ->]",
                                    default = defaults.ultValueXKB,
                                    min = -500,
                                    max = 500,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.ultValueXKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultValueXKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.value.x = value
                                            CombatBar.AdjustUltValue()
                                        end
                                    end,
                                    width = "half",
                                },
                                { type = "divider",
                                },
                                {
                                    type = "colorpicker",
                                    name = "ULT数値の基本色",
                                    default = ZO_ColorDef:New(unpack(defaults.ultValueColorKB)),
                                    getFunc = function ()
                                        return unpack(SV.ultValueColorKB)
                                    end,
                                    setFunc = function (r, g, b)
                                        SV.ultValueColorKB = { r, g, b }
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.value.color = SV.ultValueColorKB
                                            CombatBar.ApplyUltValueColor()
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "colorpicker",
                                    name = "ULT発動可能時の数値の色",
                                    default = ZO_ColorDef:New(unpack(defaults.ultUsableValueColorKB)),
                                    getFunc = function ()
                                        return unpack(SV.ultUsableValueColorKB)
                                    end,
                                    setFunc = function (r, g, b)
                                        SV.ultUsableValueColorKB = { r, g, b }
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.usableColor = SV.ultUsableValueColorKB
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "colorpicker",
                                    name = "ULT最大時の数値の色",
                                    default = ZO_ColorDef:New(unpack(defaults.ultMaxValueColorKB)),
                                    getFunc = function ()
                                        return unpack(SV.ultMaxValueColorKB)
                                    end,
                                    setFunc = function (r, g, b)
                                        SV.ultMaxValueColorKB = { r, g, b }
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.value.maxColor = SV.ultMaxValueColorKB
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "colorpicker",
                                    name = "ULT「まもなく発動可能」時の数値の色",
                                    default = ZO_ColorDef:New(unpack(defaults.ultUsableThresholdColorKB)),
                                    getFunc = function ()
                                        return unpack(SV.ultUsableThresholdColorKB)
                                    end,
                                    setFunc = function (r, g, b)
                                        SV.ultUsableThresholdColorKB = { r, g, b }
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.value.usableThresholdColor = SV.ultUsableThresholdColorKB
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "ULT「まもなく発動可能」のしきい値(%)",
                                    min = 50,
                                    max = 99,
                                    step = 1,
                                    getFunc = function ()
                                        return (SV.ultValueThresholdKB * 100)
                                    end,
                                    setFunc = function (value)
                                        SV.ultValueThresholdKB = (value / 100)
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.value.threshold = (value / 100)
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.ultValueThresholdKB,
                                },
                                { type = "divider",
                                },
                                {
                                    type = "description",
                                    title = "コンパニオンのULT",
                                    text = "コンパニオンのULT数値は、プレイヤーのULT数値のフォントとサイズを引き継ぎます。\n位置は下で調整します。",
                                    width = "full",
                                },
                                {
                                    type = "checkbox",
                                    name = "コンパニオンのULT数値を表示",
                                    default = defaults.ultValueEnableCompanionKB,
                                    getFunc = function ()
                                        return SV.ultValueEnableCompanionKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultValueEnableCompanionKB = value or false
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.companion.show = value
                                            CombatBar.ToggleUltimateValue()
                                        end
                                    end,
                                    width = "full",
                                },
                                {
                                    type = "slider",
                                    name = "縦",
                                    tooltip = "[<- 下] または [上 ->]",
                                    default = defaults.ultValueCompanionYKB,
                                    min = -50,
                                    max = 50,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.ultValueCompanionYKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultValueCompanionYKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.companion.y = value
                                            CombatBar.AdjustCompanionUltValue()
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "横",
                                    tooltip = "[<- 左] または [右 ->]",
                                    default = defaults.ultValueCompanionXKB,
                                    min = -50,
                                    max = 50,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.ultValueCompanionXKB
                                    end,
                                    setFunc = function (value)
                                        SV.ultValueCompanionXKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.ult.companion.x = value
                                            CombatBar.AdjustCompanionUltValue()
                                        end
                                    end,
                                    width = "half",
                                },
                            },
                        },

                        -- ============[ Keyboard Quickslot ]==================
                        {
                            type = "submenu",
                            name = "|cFFFACDクイックスロット表示設定|r",
                            controls =
                            {
                                {
                                    type = "checkbox",
                                    name = "クイックスロットのクールダウン時間",
                                    default = defaults.qsTimerEnableKB,
                                    getFunc = function ()
                                        return SV.qsTimerEnableKB
                                    end,
                                    setFunc = function (value)
                                        SV.qsTimerEnableKB = value or false
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.qs.show = value
                                            CombatBar.ToggleQuickSlotDuration()
                                        end
                                    end,
                                    width = "full",
                                },
                                { type = "description", text = "", width = "full",
                                },
                                {
                                    type = "dropdown",
                                    name = "クイックスロットのタイマーフォント",
                                    scrollable = true,
                                    tooltip = "タイマーに使用するフォントを選択します。",
                                    choices = fontChoices,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.qsNameKB
                                    end,
                                    setFunc = function (value)
                                        SV.qsNameKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.qs.font = value
                                            CombatBar.ApplyQuickSlotFont()
                                            CombatBar.DisplayQuickSlotLabelChanges()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.qsNameKB,
                                },
                                {
                                    type = "slider",
                                    name = "クイックスロットのタイマーフォントサイズ",
                                    min = 10,
                                    max = 30,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.qsSizeKB
                                    end,
                                    setFunc = function (value)
                                        SV.qsSizeKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.qs.size = value
                                            CombatBar.ApplyQuickSlotFont()
                                            CombatBar.DisplayQuickSlotLabelChanges()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.qsSizeKB,
                                },
                                {
                                    type = "dropdown",
                                    name = "クイックスロットのタイマーフォントスタイル",
                                    tooltip = "タイマーフォントの縁取り効果を選択します。",
                                    choices = FONT_STYLE_NAMES,
                                    choicesValues = FONT_STYLE_VALUES,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.qsTypeKB
                                    end,
                                    setFunc = function (value)
                                        SV.qsTypeKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.qs.outline = value
                                            CombatBar.ApplyQuickSlotFont()
                                            CombatBar.DisplayQuickSlotLabelChanges()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.qsTypeKB,
                                },
                                {
                                    type = "colorpicker",
                                    name = "クイックスロットのタイマーの色",
                                    default = ZO_ColorDef:New(unpack(defaults.qsColorKB)),
                                    getFunc = function ()
                                        return unpack(SV.qsColorKB)
                                    end,
                                    setFunc = function (r, g, b)
                                        SV.qsColorKB = { r, g, b }
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.qs.color = { r, g, b }
                                            CombatBar.qsOverlay:GetNamedChild("Duration"):SetColor(unpack(SV.qsColorKB))
                                            CombatBar.DisplayQuickSlotLabelChanges()
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "縦",
                                    tooltip = "[<- 下] または [上 ->]",
                                    default = defaults.qsYKB,
                                    min = -50,
                                    max = 50,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.qsYKB
                                    end,
                                    setFunc = function (value)
                                        SV.qsYKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.qs.y = value
                                            CombatBar:AdjustQuickSlotTimer()
                                            CombatBar.DisplayQuickSlotLabelChanges()
                                        end
                                    end,
                                    width = "half",
                                },
                                {
                                    type = "slider",
                                    name = "横",
                                    tooltip = "[<- 左] または [右 ->]",
                                    default = defaults.qsXKB,
                                    min = -50,
                                    max = 50,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.qsXKB
                                    end,
                                    setFunc = function (value)
                                        SV.qsXKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.qs.x = value
                                            CombatBar:AdjustQuickSlotTimer()
                                            CombatBar.DisplayQuickSlotLabelChanges()
                                        end
                                    end,
                                    width = "half",
                                },
                                { type = "divider" },
                                {
                                    type = "dropdown",
                                    name = "クイックスロットのスタックフォント",
                                    scrollable = true,
                                    tooltip = "スタック数に使用するフォントを選択します。",
                                    choices = fontChoices,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.qsStackNameKB
                                    end,
                                    setFunc = function (value)
                                        SV.qsStackNameKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.qs.stackFont = value
                                            CombatBar.ApplyQuickSlotFont()
                                            CombatBar.DisplayQuickSlotLabelChanges()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.qsStackNameKB,
                                },
                                {
                                    type = "slider",
                                    name = "クイックスロットのスタックフォントサイズ",
                                    min = 10,
                                    max = 30,
                                    step = 1,
                                    getFunc = function ()
                                        return SV.qsStackSizeKB
                                    end,
                                    setFunc = function (value)
                                        SV.qsStackSizeKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.qs.stackSize = value
                                            CombatBar.ApplyQuickSlotFont()
                                            CombatBar.DisplayQuickSlotLabelChanges()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.qsStackSizeKB,
                                },
                                {
                                    type = "dropdown",
                                    name = "クイックスロットのスタックフォントスタイル",
                                    tooltip = "スタック数フォントの縁取り効果を選択します。",
                                    choices = FONT_STYLE_NAMES,
                                    choicesValues = FONT_STYLE_VALUES,
                                    sort = "name-up",
                                    getFunc = function ()
                                        return SV.qsStackTypeKB
                                    end,
                                    setFunc = function (value)
                                        SV.qsStackTypeKB = value
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.qs.stackOutline = value
                                            CombatBar.ApplyQuickSlotFont()
                                            CombatBar.DisplayQuickSlotLabelChanges()
                                        end
                                    end,
                                    width = "half",
                                    default = defaults.qsStackTypeKB,
                                },
                                {
                                    type = "colorpicker",
                                    name = "クイックスロットのスタックの色",
                                    default = ZO_ColorDef:New(unpack(defaults.qsStackColorKB)),
                                    getFunc = function ()
                                        return unpack(SV.qsStackColorKB)
                                    end,
                                    setFunc = function (r, g, b)
                                        SV.qsStackColorKB = { r, g, b }
                                        if CombatBar.style == 1 then
                                            CombatBar.constants.qs.stackColor = { r, g, b }
                                            CombatBar.ApplyQuickSlotFont()
                                            CombatBar.DisplayQuickSlotLabelChanges()
                                        end
                                    end,
                                    width = "half",
                                },
                            },
                        },
                    },
                })
            table.insert(optionsTable[tableIndex].controls, { type = "divider" })
        end

        -- ============[	Gamepad UI	]=========================
        table.insert(optionsTable[tableIndex].controls,
            {
                type = "submenu",
                name = "|cFFFACDゲームパッドUI|r",
                controls =
                {

                    -- ============[	Gamepad Duration	]===================
                    {
                        type = "submenu",
                        name = "|cFFFACDタイマー設定|r",
                        controls =
                        {
                            {
                                type = "dropdown",
                                name = "タイマーフォント",
                                scrollable = true,
                                tooltip = "タイマーに使用するフォントを選択します。",
                                choices = fontChoices,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.fontNameGP
                                end,
                                setFunc = function (value)
                                    SV.fontNameGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.duration.font = value
                                        CombatBar.ApplyTimerFont()
                                    end
                                end,
                                width = "half",
                                default = defaults.fontNameGP,
                            },
                            {
                                type = "slider",
                                name = "タイマーフォントサイズ",
                                min = 20,
                                max = 40,
                                step = 1,
                                getFunc = function ()
                                    return SV.fontSizeGP
                                end,
                                setFunc = function (value)
                                    SV.fontSizeGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.duration.size = value
                                        CombatBar.ApplyTimerFont()
                                    end
                                end,
                                width = "half",
                                default = defaults.fontSizeGP,
                            },
                            {
                                type = "dropdown",
                                name = "フォントスタイル",
                                tooltip = "タイマーフォントの縁取り効果を選択します。",
                                choices = FONT_STYLE_NAMES,
                                choicesValues = FONT_STYLE_VALUES,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.fontTypeGP
                                end,
                                setFunc = function (value)
                                    SV.fontTypeGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.duration.outline = value
                                        CombatBar.ApplyTimerFont()
                                    end
                                end,
                                width = "half",
                                default = defaults.fontTypeGP,
                            },
                            {
                                type = "slider",
                                name = "タイマーの高さを調整",
                                tooltip = "タイマーを [<- 下] または [上 ->] に移動",
                                default = defaults.timeYGP,
                                min = -15,
                                max = 15,
                                step = 1,
                                getFunc = function ()
                                    return SV.timeYGP
                                end,
                                setFunc = function (value)
                                    SV.timeYGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.duration.y = value
                                        CombatBar.AdjustTimerY()
                                    end
                                end,
                                width = "half",
                            },
                                                        {
                                type = "slider",
                                name = "フロントバーのタイマー位置オフセット",
                                tooltip = "フロントバーのタイマーを上下に移動します。",
                                default = defaults.timeFrontOffsetGP,
                                min = -30,
                                max = 30,
                                step = 1,
                                getFunc = function ()
                                    return SV.timeFrontOffsetGP
                                end,
                                setFunc = function (value)
                                    SV.timeFrontOffsetGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.duration.frontOffset = value
                                        CombatBar.AdjustTimerY()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "バックバーのタイマー位置オフセット",
                                tooltip = "バックバーのタイマーを上下に移動します。",
                                default = defaults.timeBackOffsetGP,
                                min = -30,
                                max = 30,
                                step = 1,
                                getFunc = function ()
                                    return SV.timeBackOffsetGP
                                end,
                                setFunc = function (value)
                                    SV.timeBackOffsetGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.duration.backOffset = value
                                        CombatBar.AdjustTimerY()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "colorpicker",
                                name = "タイマーの色",
                                default = ZO_ColorDef:New(unpack(defaults.timeColorGP)),
                                getFunc = function ()
                                    return unpack(SV.timeColorGP)
                                end,
                                setFunc = function (r, g, b)
                                    SV.timeColorGP = { r, g, b }
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.duration.color = { r, g, b }
                                    end
                                end,
                                width = "half",
                            },
                        },
                    },

                    -- ============[	Gamepad Stacks	]======================
                    {
                        type = "submenu",
                        name = "|cFFFACDスタック表示設定|r",
                        controls =
                        {
                            {
                                type = "dropdown",
                                name = "スタックフォント",
                                scrollable = true,
                                tooltip = "スキルのスタック数に使用するフォントを選択します。",
                                choices = fontChoices,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.fontNameStackGP
                                end,
                                setFunc = function (value)
                                    SV.fontNameStackGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.stacks.font = value
                                        CombatBar.ApplyStackFont()
                                    end
                                end,
                                default = defaults.fontNameStackGP,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "スタックフォントサイズ",
                                min = 10,
                                max = 40,
                                step = 1,
                                getFunc = function ()
                                    return SV.fontSizeStackGP
                                end,
                                setFunc = function (value)
                                    SV.fontSizeStackGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.stacks.size = value
                                    end
                                    CombatBar.ApplyStackFont()
                                end,
                                default = defaults.fontSizeStackGP,
                                width = "half",
                            },
                            {
                                type = "dropdown",
                                name = "スタックフォントスタイル",
                                tooltip = "スタックフォントの縁取り効果を選択します。",
                                choices = FONT_STYLE_NAMES,
                                choicesValues = FONT_STYLE_VALUES,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.fontTypeStackGP
                                end,
                                setFunc = function (value)
                                    SV.fontTypeStackGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.stacks.outline = value
                                        CombatBar.ApplyStackFont()
                                    end
                                end,
                                width = "half",
                                default = defaults.fontTypeStackGP,
                            },
                            {
                                type = "slider",
                                name = "スタックの横位置を調整",
                                tooltip = "スタックを [<- 左] または [右 ->] に移動",
                                default = defaults.stackXGP,
                                min = 0,
                                max = 40,
                                step = 1,
                                getFunc = function ()
                                    return SV.stackXGP
                                end,
                                setFunc = function (value)
                                    SV.stackXGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.stacks.x = value
                                        CombatBar.ApplyStackPosition()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "スタックの縦位置を調整",
                                tooltip = "スタックを [<- 上] または [下 ->] に移動",
                                default = defaults.stackYGP,
                                min = 0,
                                max = 40,
                                step = 1,
                                getFunc = function ()
                                    return SV.stackYGP
                                end,
                                setFunc = function (value)
                                    SV.stackYGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.stacks.y = value
                                        CombatBar.ApplyStackPosition()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "colorpicker",
                                name = "スタックの色",
                                default = ZO_ColorDef:New(unpack(defaults.stackColorGP)),
                                getFunc = function ()
                                    return unpack(SV.stackColorGP)
                                end,
                                setFunc = function (r, g, b)
                                    SV.stackColorGP = { r, g, b }
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.stacks.color = { r, g, b }
                                    end
                                end,
                                width = "half",
                            },
                        },
                    },

                    -- ============[	Gamepad Targets	]======================
                    {
                        type = "submenu",
                        name = "|cFFFACDターゲット表示設定|r",
                        controls =
                        {
                            {
                                type = "dropdown",
                                name = "ターゲットフォント",
                                scrollable = true,
                                tooltip = "スキルのターゲット数に使用するフォントを選択します。",
                                choices = fontChoices,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.fontNameTargetGP
                                end,
                                setFunc = function (value)
                                    SV.fontNameTargetGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.targets.font = value
                                        CombatBar.ApplyTargetFont()
                                    end
                                end,
                                default = defaults.fontNameTargetGP,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "ターゲットフォントサイズ",
                                min = 10,
                                max = 40,
                                step = 1,
                                getFunc = function ()
                                    return SV.fontSizeTargetGP
                                end,
                                setFunc = function (value)
                                    SV.fontSizeTargetGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.targets.size = value
                                        CombatBar.ApplyTargetFont()
                                    end
                                end,
                                default = defaults.fontSizeTargetGP,
                                width = "half",
                            },
                            {
                                type = "dropdown",
                                name = "ターゲットフォントスタイル",
                                tooltip = "ターゲットフォントの縁取り効果を選択します。",
                                choices = FONT_STYLE_NAMES,
                                choicesValues = FONT_STYLE_VALUES,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.fontTypeTargetGP
                                end,
                                setFunc = function (value)
                                    SV.fontTypeTargetGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.targets.outline = value
                                        CombatBar.ApplyTimerFont()
                                    end
                                end,
                                width = "half",
                                default = defaults.fontTypeTargetGP,
                            },
                            {
                                type = "slider",
                                name = "横位置",
                                tooltip = "ターゲットを [<- 左] または [右 ->] に移動",
                                default = defaults.targetXGP,
                                min = 0,
                                max = 40,
                                step = 1,
                                getFunc = function ()
                                    return SV.targetXGP
                                end,
                                setFunc = function (value)
                                    SV.targetXGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.targets.x = value
                                        CombatBar.ApplyTargetPosition()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "縦位置",
                                tooltip = "ターゲットを [<- 上] または [下 ->] に移動",
                                default = defaults.targetYGP,
                                min = 0,
                                max = 40,
                                step = 1,
                                getFunc = function ()
                                    return SV.targetYGP
                                end,
                                setFunc = function (value)
                                    SV.targetYGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.targets.y = value
                                        CombatBar.ApplyTargetPosition()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "colorpicker",
                                name = "ターゲットの色",
                                default = ZO_ColorDef:New(unpack(defaults.targetColorGP)),
                                getFunc = function ()
                                    return unpack(SV.targetColorGP)
                                end,
                                setFunc = function (r, g, b)
                                    SV.targetColorGP = { r, g, b }
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.targets.color = { r, g, b }
                                    end
                                end,
                                width = "half",
                            },
                        },
                    },

                    -- ============[ Gamepad Ultimate  ]====================
                    {
                        type = "submenu",
                        name = "|cFFFACDULTタイマー設定|r",
                        controls =
                        {
                            {
                                type = "checkbox",
                                name = "ULTタイマーを表示",
                                default = defaults.ultShowGP,
                                getFunc = function ()
                                    return SV.ultShowGP
                                end,
                                setFunc = function (value)
                                    SV.ultShowGP = value or false
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.duration.show = value
                                        -- CombatBar.ToggleUltimateValue()
                                    end
                                end,
                                width = "half",
                            },
                            { type = "description", text = "", width = "full" },
                            {
                                type = "dropdown",
                                name = "ULTタイマーのフォント",
                                scrollable = true,
                                tooltip = "タイマーに使用するフォントを選択します。",
                                choices = fontChoices,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.ultNameGP
                                end,
                                setFunc = function (value)
                                    SV.ultNameGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.duration.font = value
                                        CombatBar.ApplyUltFont(true)
                                    end
                                end,
                                width = "half",
                                default = defaults.ultNameGP,
                            },
                            {
                                type = "slider",
                                name = "ULTタイマーのフォントサイズ",
                                min = 10,
                                max = 45,
                                step = 1,
                                getFunc = function ()
                                    return SV.ultSizeGP
                                end,
                                setFunc = function (value)
                                    SV.ultSizeGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.duration.size = value
                                        CombatBar.ApplyUltFont(true)
                                    end
                                end,
                                width = "half",
                                default = defaults.ultSizeGP,
                            },
                            {
                                type = "dropdown",
                                name = "ULTタイマーのフォントスタイル",
                                tooltip = "タイマーフォントの縁取り効果を選択します。",
                                choices = FONT_STYLE_NAMES,
                                choicesValues = FONT_STYLE_VALUES,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.ultTypeGP
                                end,
                                setFunc = function (value)
                                    SV.ultTypeGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.duration.outline = value
                                        CombatBar.ApplyUltFont(true)
                                    end
                                end,
                                width = "half",
                                default = defaults.ultTypeGP,
                            },
                            {
                                type = "colorpicker",
                                name = "ULTタイマーの色",
                                default = ZO_ColorDef:New(unpack(defaults.ultColorGP)),
                                getFunc = function ()
                                    return unpack(SV.ultColorGP)
                                end,
                                setFunc = function (r, g, b)
                                    SV.ultColorGP = { r, g, b }
                                end,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "縦",
                                tooltip = "[<- 下] または [上 ->]",
                                default = defaults.ultYGP,
                                min = -70,
                                max = 70,
                                step = 1,
                                getFunc = function ()
                                    return SV.ultYGP
                                end,
                                setFunc = function (value)
                                    SV.ultYGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.duration.y = value
                                        CombatBar.AdjustUltTimer(true)
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "横",
                                tooltip = "[<- 左] または [右 ->]",
                                default = defaults.ultXGP,
                                min = -80,
                                max = 80,
                                step = 1,
                                getFunc = function ()
                                    return SV.ultXGP
                                end,
                                setFunc = function (value)
                                    SV.ultXGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.duration.x = value
                                        CombatBar.AdjustUltTimer(true)
                                    end
                                end,
                                width = "half",
                            },
                        },
                    },

                    -- ===========[ Gamepad Ultimate Value ]===============
                    {
                        type = "submenu",
                        name = "|cFFFACDULT数値設定|r",
                        controls =
                        {
                            {
                                type = "checkbox",
                                name = "ULTの数値を表示",
                                default = defaults.ultValueEnableGP,
                                getFunc = function ()
                                    return SV.ultValueEnableGP
                                end,
                                setFunc = function (value)
                                    SV.ultValueEnableGP = value or false
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.value.show = value
                                        CombatBar.ToggleUltimateValue()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "dropdown",
                                name = "表示モード",
                                tooltip = "動的: 現在値がコスト未満なら「現在値 / コスト」、発動可能なら現在値のみ表示します。\n固定: 常に「現在値 / コスト」を表示します。",
                                choices = CombatBar.GetUltValueOptions(),
                                getFunc = function ()
                                    return CombatBar.GetUltValueMode(2)
                                end,
                                setFunc = function (mode)
                                    SV.ultValueModeGP = ultModeOptions[mode]
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.value.mode = SV.ultValueModeGP
                                        CombatBar.UpdateUltValueMode()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "dropdown",
                                name = "ULT数値のフォント",
                                scrollable = true,
                                tooltip = "数値に使用するフォントを選択します。",
                                choices = fontChoices,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.ultValueNameGP
                                end,
                                setFunc = function (value)
                                    SV.ultValueNameGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.value.font = value
                                    end
                                    CombatBar.ApplyUltValueFont()
                                end,
                                width = "half",
                                default = defaults.ultValueNameGP,
                            },
                            {
                                type = "slider",
                                name = "ULT数値のフォントサイズ",
                                min = 10,
                                max = 60,
                                step = 1,
                                getFunc = function ()
                                    return SV.ultValueSizeGP
                                end,
                                setFunc = function (value)
                                    SV.ultValueSizeGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.value.size = value
                                        CombatBar.ApplyUltValueFont()
                                    end
                                end,
                                width = "half",
                                default = defaults.ultValueSizeGP,
                            },
                            {
                                type = "dropdown",
                                name = "ULT数値のフォントスタイル",
                                tooltip = "数値フォントの縁取り効果を選択します。",
                                choices = FONT_STYLE_NAMES,
                                choicesValues = FONT_STYLE_VALUES,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.ultValueTypeGP
                                end,
                                setFunc = function (value)
                                    SV.ultValueTypeGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.value.outline = value
                                        CombatBar.ApplyUltValueFont()
                                    end
                                end,
                                width = "half",
                                default = defaults.ultValueTypeGP,
                            },
                            {
                                type = "slider",
                                name = "縦",
                                tooltip = "[<- 下] または [上 ->]",
                                default = defaults.ultValueYGP,
                                min = -500,
                                max = 500,
                                step = 1,
                                getFunc = function ()
                                    return SV.ultValueYGP
                                end,
                                setFunc = function (value)
                                    SV.ultValueYGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.value.y = value
                                        CombatBar.AdjustUltValue()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "横",
                                tooltip = "[<- 左] または [右 ->]",
                                default = defaults.ultValueXGP,
                                min = -500,
                                max = 500,
                                step = 1,
                                getFunc = function ()
                                    return SV.ultValueXGP
                                end,
                                setFunc = function (value)
                                    SV.ultValueXGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.value.x = value
                                        CombatBar.AdjustUltValue()
                                    end
                                end,
                                width = "half",
                            },
                            { type = "divider",
                            },
                            {
                                type = "colorpicker",
                                name = "ULT数値の基本色",
                                default = ZO_ColorDef:New(unpack(defaults.ultValueColorGP)),
                                getFunc = function ()
                                    return unpack(SV.ultValueColorGP)
                                end,
                                setFunc = function (r, g, b)
                                    SV.ultValueColorGP = { r, g, b }
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.value.color = SV.ultValueColorGP
                                        CombatBar.ApplyUltValueColor()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "colorpicker",
                                name = "ULT発動可能時の数値の色",
                                default = ZO_ColorDef:New(unpack(defaults.ultUsableValueColorGP)),
                                getFunc = function ()
                                    return unpack(SV.ultUsableValueColorGP)
                                end,
                                setFunc = function (r, g, b)
                                    SV.ultUsableValueColorGP = { r, g, b }
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.value.usableColor = SV.ultUsableValueColorGP
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "colorpicker",
                                name = "ULT最大時の数値の色",
                                default = ZO_ColorDef:New(unpack(defaults.ultMaxValueColorGP)),
                                getFunc = function ()
                                    return unpack(SV.ultMaxValueColorGP)
                                end,
                                setFunc = function (r, g, b)
                                    SV.ultMaxValueColorGP = { r, g, b }
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.value.maxColor = SV.ultMaxValueColorGP
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "colorpicker",
                                name = "ULT「まもなく発動可能」時の数値の色",
                                default = ZO_ColorDef:New(unpack(defaults.ultUsableThresholdColorGP)),
                                getFunc = function ()
                                    return unpack(SV.ultUsableThresholdColorGP)
                                end,
                                setFunc = function (r, g, b)
                                    SV.ultUsableThresholdColorGP = { r, g, b }
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.value.usableThresholdColor = SV.ultUsableThresholdColorGP
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "ULT「まもなく発動可能」のしきい値(%)",
                                min = 50,
                                max = 99,
                                step = 1,
                                getFunc = function ()
                                    return (SV.ultValueThresholdGP * 100)
                                end,
                                setFunc = function (value)
                                    SV.ultValueThresholdGP = (value / 100)
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.value.threshold = (value / 100)
                                    end
                                end,
                                width = "half",
                                default = defaults.ultValueThresholdGP,
                            },
                            { type = "divider",
                            },
                            {
                                type = "description",
                                title = "ULTゲージ枠の透明度",
                                text = "ゲージ枠とゲージ本体の透明度(アルファ)設定です。",
                                width = "full",
                            },
                            {
                                type = "slider",
                                name = "ULTゲージ枠の透明度",
                                min = 0,
                                max = 100,
                                step = 1,
                                default = defaults.ultFillFrameAlpha,
                                getFunc = function ()
                                    return SV.ultFillFrameAlpha * 100
                                end,
                                setFunc = function (value)
                                    SV.ultFillFrameAlpha = value / 100
                                    if CombatBar.style == 2 then
                                        CombatBar.SetUltFrameAlpha()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "ULTゲージ本体の透明度",
                                min = 0,
                                max = 100,
                                step = 1,
                                default = defaults.ultFillBarAlpha,
                                getFunc = function ()
                                    return SV.ultFillBarAlpha * 100
                                end,
                                setFunc = function (value)
                                    SV.ultFillBarAlpha = value / 100
                                    if CombatBar.style == 2 then
                                        CombatBar.SetUltFrameAlpha()
                                    end
                                end,
                                width = "half",
                            },
                            { type = "divider",
                            },
                            {
                                type = "description",
                                title = "コンパニオンのULT",
                                text = "コンパニオンのULT数値は、プレイヤーのULT数値のフォントとサイズを引き継ぎます。\n位置は下で調整します。",
                                width = "full",
                            },
                            {
                                type = "checkbox",
                                name = "コンパニオンのULT数値を表示",
                                default = defaults.ultValueEnableCompanionGP,
                                getFunc = function ()
                                    return SV.ultValueEnableCompanionGP
                                end,
                                setFunc = function (value)
                                    SV.ultValueEnableCompanionGP = value or false
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.companion.show = value
                                        CombatBar.ToggleUltimateValue()
                                    end
                                end,
                                width = "full",
                            },
                            {
                                type = "slider",
                                name = "縦",
                                tooltip = "[<- 下] または [上 ->]",
                                default = defaults.ultValueCompanionYGP,
                                min = -50,
                                max = 50,
                                step = 1,
                                getFunc = function ()
                                    return SV.ultValueCompanionYGP
                                end,
                                setFunc = function (value)
                                    SV.ultValueCompanionYGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.companion.y = value
                                        CombatBar.AdjustCompanionUltValue()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "横",
                                tooltip = "[<- 左] または [右 ->]",
                                default = defaults.ultValueCompanionXGP,
                                min = -50,
                                max = 50,
                                step = 1,
                                getFunc = function ()
                                    return SV.ultValueCompanionXGP
                                end,
                                setFunc = function (value)
                                    SV.ultValueCompanionXGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.ult.companion.x = value
                                        CombatBar.AdjustCompanionUltValue()
                                    end
                                end,
                                width = "half",
                            },
                        },
                    },

                    -- ============[	Gamepad Quickslot	]==================
                    {
                        type = "submenu",
                        name = "|cFFFACDクイックスロット表示設定|r",
                        controls =
                        {
                            {
                                type = "checkbox",
                                name = "クイックスロットのクールダウン時間",
                                default = defaults.qsTimerEnableGP,
                                getFunc = function ()
                                    return SV.qsTimerEnableGP
                                end,
                                setFunc = function (value)
                                    SV.qsTimerEnableGP = value or false
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.qs.show = value
                                        CombatBar.ToggleQuickSlotDuration()
                                    end
                                end,
                                width = "full",
                            },
                            { type = "description", text = "", width = "full",
                            },
                            {
                                type = "dropdown",
                                name = "クイックスロットのタイマーフォント",
                                scrollable = true,
                                tooltip = "タイマーに使用するフォントを選択します。",
                                choices = fontChoices,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.qsNameGP
                                end,
                                setFunc = function (value)
                                    SV.qsNameGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.qs.font = value
                                        CombatBar.ApplyQuickSlotFont()
                                        CombatBar.DisplayQuickSlotLabelChanges()
                                    end
                                end,
                                width = "half",
                                default = defaults.qsNameGP,
                            },
                            {
                                type = "slider",
                                name = "クイックスロットのタイマーフォントサイズ",
                                min = 10,
                                max = 30,
                                step = 1,
                                getFunc = function ()
                                    return SV.qsSizeGP
                                end,
                                setFunc = function (value)
                                    SV.qsSizeGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.qs.size = value
                                        CombatBar.ApplyQuickSlotFont()
                                        CombatBar.DisplayQuickSlotLabelChanges()
                                    end
                                end,
                                width = "half",
                                default = defaults.qsSizeGP,
                            },
                            {
                                type = "dropdown",
                                name = "クイックスロットのタイマーフォントスタイル",
                                tooltip = "タイマーフォントの縁取り効果を選択します。",
                                choices = FONT_STYLE_NAMES,
                                choicesValues = FONT_STYLE_VALUES,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.qsTypeGP
                                end,
                                setFunc = function (value)
                                    SV.qsTypeGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.qs.outline = value
                                        CombatBar.ApplyQuickSlotFont()
                                        CombatBar.DisplayQuickSlotLabelChanges()
                                    end
                                end,
                                width = "half",
                                default = defaults.qsTypeGP,
                            },
                            {
                                type = "colorpicker",
                                name = "クイックスロットのタイマーの色",
                                default = ZO_ColorDef:New(unpack(defaults.qsColorGP)),
                                getFunc = function ()
                                    return unpack(SV.qsColorGP)
                                end,
                                setFunc = function (r, g, b)
                                    SV.qsColorGP = { r, g, b }
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.qs.color = { r, g, b }
                                        CombatBar.qsOverlay:GetNamedChild("Duration"):SetColor(unpack(SV.qsColorGP))
                                        CombatBar.DisplayQuickSlotLabelChanges()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "description",
                                text = "位置を調整",
                                width = "full",
                            },
                            {
                                type = "slider",
                                name = "縦",
                                tooltip = "[<- 下] または [上 ->]",
                                default = defaults.qsYGP,
                                min = -50,
                                max = 50,
                                step = 1,
                                getFunc = function ()
                                    return SV.qsYGP
                                end,
                                setFunc = function (value)
                                    SV.qsYGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.qs.y = value
                                        CombatBar:AdjustQuickSlotTimer()
                                        CombatBar.DisplayQuickSlotLabelChanges()
                                    end
                                end,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "横",
                                tooltip = "[<- 左] または [右 ->]",
                                default = defaults.qsXGP,
                                min = -50,
                                max = 50,
                                step = 1,
                                getFunc = function ()
                                    return SV.qsXGP
                                end,
                                setFunc = function (value)
                                    SV.qsXGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.qs.x = value
                                        CombatBar:AdjustQuickSlotTimer()
                                        CombatBar.DisplayQuickSlotLabelChanges()
                                    end
                                end,
                                width = "half",
                            },
                            { type = "divider" },
                            {
                                type = "dropdown",
                                name = "クイックスロットのスタックフォント",
                                scrollable = true,
                                tooltip = "スタック数に使用するフォントを選択します。",
                                choices = fontChoices,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.qsStackNameGP
                                end,
                                setFunc = function (value)
                                    SV.qsStackNameGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.qs.stackFont = value
                                        CombatBar.ApplyQuickSlotFont()
                                    end
                                end,
                                width = "half",
                                default = defaults.qsStackNameGP,
                            },
                            {
                                type = "slider",
                                name = "クイックスロットのスタックフォントサイズ",
                                min = 10,
                                max = 30,
                                step = 1,
                                getFunc = function ()
                                    return SV.qsStackSizeGP
                                end,
                                setFunc = function (value)
                                    SV.qsStackSizeGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.qs.stackSize = value
                                        CombatBar.ApplyQuickSlotFont()
                                        CombatBar.DisplayQuickSlotLabelChanges()
                                    end
                                end,
                                width = "half",
                                default = defaults.qsStackSizeGP,
                            },
                            {
                                type = "dropdown",
                                name = "クイックスロットのスタックフォントスタイル",
                                tooltip = "スタック数フォントの縁取り効果を選択します。",
                                choices = FONT_STYLE_NAMES,
                                choicesValues = FONT_STYLE_VALUES,
                                sort = "name-up",
                                getFunc = function ()
                                    return SV.qsStackTypeGP
                                end,
                                setFunc = function (value)
                                    SV.qsStackTypeGP = value
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.qs.stackOutline = value
                                        CombatBar.ApplyQuickSlotFont()
                                        CombatBar.DisplayQuickSlotLabelChanges()
                                    end
                                end,
                                width = "half",
                                default = defaults.qsStackTypeGP,
                            },
                            {
                                type = "colorpicker",
                                name = "クイックスロットのスタックの色",
                                default = ZO_ColorDef:New(unpack(defaults.qsStackColorGP)),
                                getFunc = function ()
                                    return unpack(SV.qsStackColorGP)
                                end,
                                setFunc = function (r, g, b)
                                    SV.qsStackColorGP = { r, g, b }
                                    if CombatBar.style == 2 then
                                        CombatBar.constants.qs.stackColor = { r, g, b }
                                        CombatBar.ApplyQuickSlotFont()
                                        CombatBar.DisplayQuickSlotLabelChanges()
                                    end
                                end,
                                width = "half",
                            },
                        },
                    },
                },
            })
        table.insert(optionsTable[tableIndex].controls, { type = "divider" })

        -- ============[	Expiration Settings	]=================
        table.insert(optionsTable[tableIndex].controls,
            {
                type = "submenu",
                name = "|cFFFACD終了間近の設定(共通)|r",
                controls =
                {

                    -- ============[  Timer Fade Delay  ]==================
                    {
                        type = "description",
                        title = "[ |cffdf80タイマーのフェード|r ]",
                        width = "full",
                    },
                    {
                        type = "checkbox",
                        name = "タイマーのフェードを遅らせる",
                        tooltip = "スキルの効果が切れたことを知らせるため、一定時間タイマーに0を表示し続けます。",
                        default = defaults.delayFade,
                        getFunc = function ()
                            return SV.delayFade
                        end,
                        setFunc = function (value)
                            SV.delayFade = value or false
                        end,
                        width = "half",
                    },
                    {
                        type = "slider",
                        name = "フェードの遅延",
                        tooltip = "効果が切れた後、タイマーに0を表示し続ける時間です。",
                        default = defaults.fadeDelay,
                        disabled = function ()
                            return not SV.delayFade
                        end,
                        min = 0.5,
                        max = 5,
                        step = 0.1,
                        decimals = 1,
                        clampInput = true,
                        getFunc = function ()
                            return SV.fadeDelay
                        end,
                        setFunc = function (value)
                            SV.fadeDelay = value
                        end,
                        width = "half",
                    },
                    { type = "description", text = "", width = "full" },

                    -- ============[  Timer Decimals  ]====================
                    {
                        type = "description",
                        title = "[ |cffdf80効果時間の小数点表示|r ]",
                        width = "full",
                    },
                    {
                        type = "dropdown",
                        name = "タイマーの小数点を有効化",
                        tooltip = "常に = タイマー作動中は常に小数点を表示します。\n終了時 = さらに詳細な設定が有効になります。\n表示しない = 表示しません。",
                        choices = DECIMAL_NAMES,
                        choicesValues = DECIMAL_VALUES,
                        default = defaults.showDecimal,
                        getFunc = function ()
                            return SV.showDecimal
                        end,
                        setFunc = function (value)
                            SV.showDecimal = value
                            CombatBar.constants.update = CombatBar.RefreshUpdateConfiguration()
                        end,
                        width = "half",
                    },
                    {
                        type = "slider",
                        name = "小数点表示のしきい値",
                        tooltip = "タイマーの残り時間が選択した秒数を下回ると小数点が表示されます。",
                        default = defaults.showDecimalStart,
                        disabled = function ()
                            if SV.showDecimal == "Expire" then
                                return false
                            else
                                return true
                            end
                        end,
                        min = 0,
                        max = 10,
                        step = 0.1,
                        decimals = 1,
                        clampInput = true,
                        getFunc = function ()
                            return SV.showDecimalStart
                        end,
                        setFunc = function (value)
                            SV.showDecimalStart = value
                            CombatBar.constants.update = CombatBar.RefreshUpdateConfiguration()
                        end,
                        width = "half",
                    },
                    { type = "description", text = "", width = "full" },

                    -- ============[  Expiring Effect Start  ]=============
                    {
                        type = "description",
                        title = "[ |cffdf80終了間近の効果の表示変更|r ]",
                        width = "full",
                    },
                    {
                        type = "slider",
                        name = "終了間近のしきい値",
                        tooltip = "タイマーの残り時間が選択した秒数を下回ると、各項目が有効な場合に効果時間とハイライトの色が変わります。",
                        default = defaults.showExpireStart,
                        min = 0,
                        max = 10,
                        step = 0.1,
                        decimals = 1,
                        clampInput = true,
                        getFunc = function ()
                            return SV.showExpireStart
                        end,
                        setFunc = function (value)
                            SV.showExpireStart = value
                        end,
                        width = "half",
                    },

                    -- ============[	Expiring Timer Color	]=============
                    { type = "description", title = "[ |cffdf80タイマーテキスト|r ]", width = "full",
                    },
                    {
                        type = "checkbox",
                        name = "終了間近のタイマー文字色を変更",
                        tooltip = "効果時間が残りわずかになるとタイマーの文字色を変更します。",
                        default = defaults.showExpire,
                        getFunc = function ()
                            return SV.showExpire
                        end,
                        setFunc = function (value)
                            SV.showExpire = value or false
                        end,
                        width = "full",
                    },
                    {
                        type = "colorpicker",
                        name = "終了間近の効果のタイマー文字色",
                        default = ZO_ColorDef:New(unpack(defaults.expireColor)),
                        disabled = function ()
                            return (not SV.showExpire)
                        end,
                        getFunc = function ()
                            return unpack(SV.expireColor)
                        end,
                        setFunc = function (r, g, b)
                            SV.expireColor = { r, g, b }
                        end,
                        width = "full",
                    },
                    { type = "description", text = "",                                  width = "full" },

                    -- ============[	Expiring Highlight Color	]=========
                    { type = "description", title = "[ |cffdf80ハイライト|r ]", width = "full",
                    },
                    {
                        type = "checkbox",
                        name = "終了間近のハイライト色を変更",
                        tooltip = "効果時間が残りわずかになるとハイライトの色を変更します。",
                        default = defaults.highlightExpire,
                        getFunc = function ()
                            return SV.highlightExpire
                        end,
                        setFunc = function (value)
                            SV.highlightExpire = value or false
                            CombatBar.RefreshHighlightConfiguration()
                        end,
                        width = "full",
                    },
                    {
                        type = "colorpicker",
                        name = "終了間近の効果のハイライト色",
                        default = ZO_ColorDef:New(unpack(defaults.highlightExpireColor)),
                        disabled = function ()
                            return (not SV.highlightExpireColor)
                        end,
                        getFunc = function ()
                            return unpack(SV.highlightExpireColor)
                        end,
                        setFunc = function (r, g, b, a)
                            SV.highlightExpireColor = { r, g, b, a }
                            CombatBar.RefreshHighlightConfiguration()
                        end,
                        width = "full",
                    },
                    { type = "description", title = "[ |cffdf80ULTハイライト|r ]", width = "full" },
                    {
                        type = "checkbox",
                        name = "終了間近のULTハイライト色を変更",
                        tooltip = "ULTの効果時間が残りわずかになるとハイライトの色を変更します。",
                        default = defaults.highlightExpire,
                        getFunc = function ()
                            return SV.ultHighlightExpire
                        end,
                        setFunc = function (value)
                            SV.ultHighlightExpire = value or false
                            CombatBar.RefreshHighlightConfiguration()
                        end,
                        width = "full",
                    },
                    {
                        type = "colorpicker",
                        name = "終了間近のULTのハイライト色",
                        default = ZO_ColorDef:New(unpack(defaults.highlightExpireColor)),
                        disabled = function ()
                            return not SV.ultHighlightExpire
                        end,
                        getFunc = function ()
                            return unpack(SV.ultHighlightExpireColor)
                        end,
                        setFunc = function (r, g, b, a)
                            SV.ultHighlightExpireColor = { r, g, b, a }
                            CombatBar.RefreshHighlightConfiguration()
                        end,
                        width = "full",
                    },
                    {
                        type = "description",
                        title = "[ |cffdf80トグル効果の表示変更|r ]",
                        width = "full",
                    },
                    {
                        type = "checkbox",
                        name = "トグルのティック間隔を表示",
                        tooltip = "瞑想のリソース回復など、トグル中に定期的に発生(ティック)する効果を持つスキルがあります。有効にすると、次のティックまでのタイマーを表示しようとします。ロード画面を挟むと、スキルを再度トグルするまでゲーム内部のタイマーとずれる場合があります。",
                        default = defaults.showToggleTicks,
                        getFunc = function ()
                            return SV.showToggleTicks
                        end,
                        setFunc = function (value)
                            SV.showToggleTicks = value or false
                        end,
                    },
                    {
                        type = "slider",
                        name = "ティック警告のしきい値",
                        tooltip = "タイマーの残り時間が選択した秒数を下回ると、各項目が有効な場合に効果時間とハイライトの色が変わります。",
                        default = defaults.showTickStart,
                        min = 0,
                        max = 10,
                        step = 0.1,
                        decimals = 1,
                        clampInput = true,
                        getFunc = function ()
                            return SV.showTickStart
                        end,
                        setFunc = function (value)
                            SV.showTickStart = value
                        end,
                        width = "half",
                    },

                    -- ============[	Tick Alert Color	]=============
                    { type = "description", title = "[ |cffdf80トグルのタイマーテキスト|r ]", width = "full",
                    },
                    {
                        type = "checkbox",
                        name = "ティック警告の文字色を変更",
                        tooltip = "ティック警告のしきい値に達したとき、またはトグル効果が解除されたときにタイマーの文字色を変更します。",
                        default = defaults.showTickExpire,
                        getFunc = function ()
                            return SV.showTickExpire
                        end,
                        setFunc = function (value)
                            SV.showTickExpire = value or false
                        end,
                        width = "full",
                    },
                    {
                        type = "colorpicker",
                        name = "ティック警告時のタイマー文字色",
                        default = ZO_ColorDef:New(unpack(defaults.tickColor)),
                        disabled = function ()
                            return (not SV.showTickExpire)
                        end,
                        getFunc = function ()
                            return unpack(SV.tickColor)
                        end,
                        setFunc = function (r, g, b)
                            SV.tickColor = { r, g, b }
                        end,
                        width = "full",
                    },
                    { type = "description", text = "", width = "full" },
                },
            })
        tableIndex = tableIndex + 1

        table.insert(optionsTable, { type = "divider" })
        tableIndex = tableIndex + 1

        table.insert(optionsTable,
            {
                -- ==============[  Ability Config  ]=====================
                type = "submenu",
                name = "|cFFFACDスキル設定|r",
                controls =
                {
                    {
                        type = "checkbox",
                        name = "アカウント共通のスキル設定",
                        tooltip = "アカウント共通設定をオンにすると、スキル設定と効果ウィジェットの変更がすべてのキャラクターに適用されます。",
                        default = true,
                        getFunc = function ()
                            return CV.useAccountWide
                        end,
                        setFunc = function (value)
                            CV.useAccountWide = value or false
                        end,
                        requiresReload = true,
                        width = "full",
                    },

                    {
                        type = "submenu",
                        name = "|cFFFACD現在セット中のスキルID|r",
                        controls =
                        {

                            {
                                type = "description",
                                title = "フロントバー",
                                text = function ()
                                    return CombatBar.GetCurrentBarInfo(0)
                                end,
                                width = "half",
                                reference = "Front_Bar_List",
                            },
                            {
                                type = "description",
                                title = "バックバー",
                                text = function ()
                                    return CombatBar.GetCurrentBarInfo(1)
                                end,
                                width = "half",
                                reference = "Back_Bar_List",
                            },
                            {
                                type = "button",
                                name = "スキル情報をチャットに出力",
                                tooltip = "現在セット中のフロントバーとバックバーのスキル情報をチャットに出力します。",
                                func = function ()
                                    local barInfo =
                                    {
                                        { "フロントバー", CombatBar.GetCurrentBarInfo(0) },
                                        { "バックバー", CombatBar.GetCurrentBarInfo(1) },
                                    }

                                    for _, info in ipairs(barInfo) do
                                        CHAT_ROUTER:AddSystemMessage(info[1] .. ":")
                                        for line in string.gmatch(info[2], "[^\r\n]+") do
                                            CHAT_ROUTER:AddSystemMessage(line)
                                        end
                                    end
                                end,
                                width = "full",
                            },
                        },
                    },

                    {
                        type = "submenu",
                        name = "|cFFFACD追跡する効果|r",
                        controls =
                        {

                            {
                                type = "submenu",
                                name = "情報",
                                controls =
                                {

                                    {
                                        type = "description",
                                        title = "",
                                        text = "特定のスキルのタイマーが追跡する効果を変更できます。\n別の効果を追跡するには、スキルIDと新しい効果IDを入力して、確定を押してください。",
                                        width = "full",
                                    },
                                },
                            },

                            { type = "divider" },

                            {
                                type = "dropdown",
                                scrollable = 20,
                                name = "保存済みの変更",
                                tooltip = "変更したスキルを簡単に探せます。",
                                choices = GetChangedSkills(),
                                getFunc = function ()
                                    return GetSelectedChangedSkill()
                                end,
                                setFunc = function (value)
                                    SetChangedSkillToEdit(value)
                                end,
                                default = 1,
                                reference = "Saved_Changes_Dropdown",
                                width = "half",
                            },

                            { type = "description", text = "", width = "half" },

                            {
                                type = "editbox",
                                name = "スキルID",
                                tooltip = "編集したいスキルのIDを入力します。",
                                -- default = '',
                                getFunc = function ()
                                    return GetSkillToEditID()
                                end,
                                setFunc = function (value)
                                    SetSkillToEditID(value)
                                end,
                                reference = "SkillToEditID_Editbox",
                                isMultiline = false,
                                isExtraWide = false,
                                width = "half",
                            },
                            {
                                type = "description",
                                title = "選択中のスキル:",
                                text = function ()
                                    return GetSkillToEditName()
                                end,
                                width = "half",
                                reference = "SkillToEditTitle",
                            },
                            {
                                type = "dropdown",
                                name = "変更の種類",
                                tooltip = "スキルに適用する変更の種類を選択します。",
                                choices = GetSkillChangeOptions(),
                                getFunc = function ()
                                    return GetSkillChangeType()
                                end,
                                setFunc = function (value)
                                    SetSkillChangeType(value)
                                end,
                                width = "half",
                                reference = "Change_Type_Dropdown",
                                default = 0,
                            },

                            { type = "description", text = "", width = "half" },

                            {
                                type = "editbox",
                                name = "新しい効果ID",
                                tooltip = "選択したスキルから追跡したい効果のIDを入力します。",
                                -- default = '',
                                getFunc = function ()
                                    return GetEffectToTrackID()
                                end,
                                setFunc = function (value)
                                    SetEffectToTrackID(value)
                                end,
                                reference = "EffectToTrackID_Editbox",
                                isMultiline = false,
                                isExtraWide = false,
                                width = "half",
                            },
                            {
                                type = "description",
                                title = "選択中の効果:",
                                text = function ()
                                    return GetEffectToTrackName()
                                end,
                                width = "half",
                                reference = "EffectToTrackTitle",
                            },

                            {
                                type = "button",
                                name = "変更を確定",
                                width = "full",
                                func = function ()
                                    ValidateSkillChange()
                                end,
                                disabled = function ()
                                    return IsChangePossible()
                                end,
                            },
                            -- {	type = 'checkbox', 			name = 'Only Update Used Skill',
                            --   tooltip = 'Only update the timer for the button used to cast the effect.',
                            --   getFunc = function() return GetUpdateUsedButtonOnly() end,
                            --   setFunc = function(value) GetUpdateUsedButtonOnly(skillToEditID, value) end,
                            --   disabled = function() return skillToEditID == 0 or not IsValidId(skillToEditID) end,
                            --   width = 'half'
                            -- }

                            { type = "divider" },

                            {
                                type = "submenu",
                                name = "スキル設定プロファイル",
                                controls =
                                {

                                    {
                                        type = "description",
                                        title = "",
                                        text = "スキル追跡の変更をまとめて適用できる、複数のプロファイルを設定できます。",
                                        width = "full",
                                    },
                                    {
                                        type = "dropdown",
                                        scrollable = 20,
                                        name = "現在のプロファイル",
                                        tooltip = "現在有効にするスキル設定の組み合わせを選択します。",
                                        choices = GetAbilityConfigProfileChoices(),
                                        getFunc = function ()
                                            return GetSelectedAbilityConfigProfileName()
                                        end,
                                        setFunc = function (value)
                                            SelectAbilityConfigProfileByName(value)
                                        end,
                                        default = 1,
                                        reference = "Ability_Config_Profile_Dropdown",
                                        width = "half",
                                    },

                                    {
                                        type = "editbox",
                                        name = "選択中のプロファイル名",
                                        tooltip = "現在選択中のスキル設定プロファイルの名前を変更します。",
                                        getFunc = function ()
                                            return GetSelectedAbilityConfigProfileName()
                                        end,
                                        setFunc = function (value)
                                            CombatBar.SetSelectedAbilityConfigProfileName(value)
                                        end,
                                        reference = "Selected_Ability_Config_Profile_Editbox",
                                        isMultiline = false,
                                        isExtraWide = false,
                                        width = "half",
                                    },

                                    {
                                        type = "editbox",
                                        name = "新しいプロファイル名",
                                        tooltip = "スキル設定の変更用に新しいプロファイルを作成します。",
                                        getFunc = function ()
                                            return CombatBar.GetNewAbilityConfigProfileName()
                                        end,
                                        setFunc = function (value)
                                            CombatBar.SetNewAbilityConfigProfileName(value)
                                        end,
                                        reference = "New_Ability_Config_Profile_Editbox",
                                        isMultiline = false,
                                        isExtraWide = false,
                                        width = "half",
                                    },

                                    {
                                        type = "button",
                                        name = "新しいプロファイルを作成",
                                        width = "half",
                                        func = function ()
                                            CreateAbilityConfigProfileFromMenu()
                                        end,
                                        disabled = function ()
                                            return CombatBar.IsCreateAbilityConfigProfileDisabled()
                                        end,
                                    },

                                    {
                                        type = "button",
                                        name = "選択中のプロファイルを複製",
                                        width = "half",
                                        func = function ()
                                            CombatBar.DuplicateSelectedAbilityConfigProfile()
                                        end,
                                    },

                                    {
                                        type = "button",
                                        name = "選択中のプロファイルを削除",
                                        width = "half",
                                        warning = "選択中のスキル設定プロファイルを削除します。最後の1つの場合は、空の初期プロファイルが再作成されます。",
                                        func = function ()
                                            CombatBar.DeleteSelectedAbilityConfigProfile()
                                        end,
                                    },
                                },
                            },
                        },
                    },
                    -- { type = 'divider' },

                    -- ==============[  Effect Widgets  ]==============
                    {
                        type = "submenu",
                        name = "|cFFFACD効果ウィジェット|r",
                        controls =
                        {
                            {
                                type = "description",
                                title = "情報",
                                text = "効果ウィジェットは、追跡中のバフ/デバフを表示する浮遊ミニアイコンです。スキルIDを入力して追加し、外部バフを使うか、外部データのみにするかを選び、ロック解除や拡大率を設定できます。",
                                width = "full",
                            },
                            {
                                type = "dropdown",
                                scrollable = 20,
                                name = "ウィジェット",
                                choices = effectWidgetNames,
                                getFunc = function ()
                                    return CombatBar.GetSelectedEffectWidgetName()
                                end,
                                setFunc = function (value)
                                    CombatBar.SetSelectedEffectWidget(value)
                                end,
                                default = 1,
                                reference = "Configured_Widgets_Dropdown",
                                width = "half",
                            },
                            {
                                type = "editbox",
                                name = "ウィジェットのスキルID",
                                tooltip = "浮遊効果ウィジェットを作成・更新するスキルIDを入力します。",
                                getFunc = function ()
                                    return CombatBar.GetEffectWidgetAbilityId()
                                end,
                                setFunc = function (value)
                                    CombatBar.SetEffectWidgetAbilityId(value)
                                end,
                                isMultiline = false,
                                isExtraWide = false,
                                width = "half",
                            },
                            {
                                type = "description",
                                title = "選択中のスキル:",
                                text = function ()
                                    return CombatBar.GetEffectWidgetAbilityName()
                                end,
                                width = "half",
                            },
                            {
                                type = "checkbox",
                                name = "外部バフのデータを許可",
                                tooltip = "有効にすると、外部バフ追跡と同様に、味方から受けた効果もこのウィジェットに表示できます。",
                                getFunc = function ()
                                    return CombatBar.GetSelectedEffectWidgetAllowExternal()
                                end,
                                setFunc = function (value)
                                    CombatBar.SetSelectedEffectWidgetAllowExternal(value)
                                end,
                                disabled = function ()
                                    return CombatBar.IsEffectWidgetActionDisabled()
                                end,
                                reference = "EffectWidget_AllowExternal_Checkbox",
                                width = "half",
                            },
                            {
                                type = "checkbox",
                                name = "外部バフのデータのみ使用",
                                tooltip = "有効にすると、自分が発生源の効果を無視し、味方から受けた外部データのみを使用します。",
                                getFunc = function ()
                                    return CombatBar.GetSelectedEffectWidgetExternalOnly()
                                end,
                                setFunc = function (value)
                                    CombatBar.SetSelectedEffectWidgetExternalOnly(value)
                                end,
                                disabled = function ()
                                    return CombatBar.IsEffectWidgetActionDisabled() or not CombatBar.GetSelectedEffectWidgetAllowExternal()
                                end,
                                reference = "EffectWidget_ExternalOnly_Checkbox",
                                width = "half",
                            },
                            {
                                type = "editbox",
                                name = "ウィジェットの拡大率",
                                tooltip = "ウィジェットごとの拡大率を設定します。0で標準サイズ、0.25で25%拡大、-0.2で20%縮小です。",
                                getFunc = function ()
                                    return tostring(CombatBar.GetCurrentEffectWidgetScale())
                                end,
                                setFunc = function (value)
                                    CombatBar.SetEffectWidgetScaleValue(value)
                                end,
                                isMultiline = false,
                                isExtraWide = false,
                                width = "half",
                            },
                            {
                                type = "editbox",
                                name = "ウィジェットの有効時の透明度",
                                tooltip = "有効状態のウィジェットの透明度を設定します。範囲は0.0〜1.0(初期値1.0)です。",
                                getFunc = function ()
                                    return tostring(CombatBar.GetCurrentEffectWidgetActiveAlpha())
                                end,
                                setFunc = function (value)
                                    CombatBar.SetEffectWidgetActiveAlphaValue(value)
                                end,
                                isMultiline = false,
                                isExtraWide = false,
                                reference = "EffectWidget_ActiveAlpha_Editbox",
                                width = "half",
                            },
                            {
                                type = "editbox",
                                name = "ウィジェットの無効時の透明度",
                                tooltip = "無効状態のウィジェットの透明度を設定します。範囲は0.0〜1.0(初期値0)です。",
                                getFunc = function ()
                                    return tostring(CombatBar.GetCurrentEffectWidgetInactiveAlpha())
                                end,
                                setFunc = function (value)
                                    CombatBar.SetEffectWidgetInactiveAlphaValue(value)
                                end,
                                isMultiline = false,
                                isExtraWide = false,
                                reference = "EffectWidget_InactiveAlpha_Editbox",
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "横位置(X)",
                                tooltip = "画面左上を基準にしたウィジェットの横位置(X)をピクセルで設定します。",
                                min = 0,
                                max = zo_floor(GuiRoot:GetWidth()),
                                step = 1,
                                default = 0,
                                getFunc = function ()
                                    return CombatBar.GetCurrentEffectWidgetX()
                                end,
                                setFunc = function (value)
                                    CombatBar.SetEffectWidgetXValue(value)
                                end,
                                disabled = function ()
                                    return CombatBar.IsEffectWidgetActionDisabled() or CombatBar.GetEffectWidgetsLocked()
                                end,
                                reference = "EffectWidget_X_Slider",
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "縦位置(Y)",
                                tooltip = "画面左上を基準にしたウィジェットの縦位置(Y)をピクセルで設定します。",
                                min = 0,
                                max = zo_floor(GuiRoot:GetHeight()),
                                step = 1,
                                default = 0,
                                getFunc = function ()
                                    return CombatBar.GetCurrentEffectWidgetY()
                                end,
                                setFunc = function (value)
                                    CombatBar.SetEffectWidgetYValue(value)
                                end,
                                disabled = function ()
                                    return CombatBar.IsEffectWidgetActionDisabled() or CombatBar.GetEffectWidgetsLocked()
                                end,
                                reference = "EffectWidget_Y_Slider",
                                width = "half",
                            },
                            {
                                type = "button",
                                name = "ウィジェットを作成/更新",
                                width = "half",
                                func = function ()
                                    CombatBar.AddOrUpdateEffectWidget()
                                end,
                                disabled = function ()
                                    return CombatBar.IsEffectWidgetActionDisabled()
                                end,
                            },
                            {
                                type = "button",
                                name = "ウィジェットを削除",
                                width = "half",
                                func = function ()
                                    CombatBar.RemoveSelectedEffectWidget()
                                end,
                                disabled = function ()
                                    return CombatBar.IsEffectWidgetActionDisabled()
                                end,
                            },
                            {
                                type = "checkbox",
                                name = "ウィジェットの位置をロック解除",
                                tooltip = "すべてのウィジェットのロックを解除し、画面上でドラッグできるようにします。位置は保存データに保存されます。",
                                getFunc = function ()
                                    return not CombatBar.GetEffectWidgetsLocked()
                                end,
                                setFunc = function (value)
                                    CombatBar.SetEffectWidgetsLocked(value)
                                end,
                            },
                        },
                    },

                    -- ==============[  External Buff Tracking  ]==============
                    {
                        type = "submenu",
                        name = "|cFFFACD他者から受けたバフ|r",
                        controls =
                        {

                            {
                                type = "submenu",
                                name = "情報",
                                controls =
                                {

                                    { type = "description", text = "追跡対象の効果を味方から受けた場合にも、スキルタイマーで効果時間を追跡できます。\n自分が発生源でない場合に追跡したくない効果も選べます。",
                                    },
                                },
                            },

                            {
                                type = "checkbox",
                                name = "他者から受けたバフを追跡",
                                default = defaults.externalBuffs,
                                getFunc = function ()
                                    return SV.externalBuffs
                                end,
                                setFunc = function (value)
                                    SV.externalBuffs = value or false
                                    CombatBar.SetExternalBuffTracking()
                                end,
                                width = "half",
                            },
                            { type = "description", width = "half" },

                            {
                                type = "editbox",
                                name = "ブラックリストに追加",
                                tooltip = "他者から効果を受けたときに更新させたくないスキルのIDを入力します。",
                                -- default = '',
                                getFunc = function ()
                                    return GetSkillToBlacklistID(externalBlacklistConfigData)
                                end,
                                setFunc = function (value)
                                    SetSkillToBlacklistID(value, externalBlacklistConfigData)
                                end,
                                reference = externalBlacklistConfigData.controls.skillToBlacklistID_Editbox,
                                isMultiline = false,
                                isExtraWide = false,
                                width = "half",
                            },
                            {
                                type = "description",
                                title = "選択中のバフ:",
                                text = function ()
                                    return GetSkillToBlacklistName(externalBlacklistConfigData)
                                end,
                                width = "half",
                                reference = externalBlacklistConfigData.controls.skillToBlacklistTitle,
                            },

                            { type = "description", width = "half" },

                            {
                                type = "button",
                                name = "ブラックリストを確定",
                                width = "half",
                                func = function ()
                                    BlacklistId(SV.externalBlackList, externalBlacklistConfigData)
                                end,
                                disabled = function ()
                                    return not CanBlacklistId(SV.externalBlackList, externalBlacklistConfigData)
                                end,
                                reference = externalBlacklistConfigData.controls.blacklistButton,
                            },

                            { type = "description", width = "full" },

                            {
                                type = "dropdown",
                                scrollable = 20,
                                name = "ブラックリスト登録済みID",
                                choices = GetBlacklistedSkills(SV.externalBlackList),
                                getFunc = function ()
                                    GetSelectedBlacklist(externalBlacklistConfigData)
                                end,
                                setFunc = function (value)
                                    SetSelectedBlacklist(value, SV.externalBlackList, externalBlacklistConfigData)
                                end,
                                default = 1,
                                reference = externalBlacklistConfigData.controls.blacklistDropdown,
                                width = "half",
                            },

                            {
                                type = "button",
                                name = "ブラックリストから削除",
                                width = "half",
                                func = function ()
                                    ClearBlacklistId(SV.externalBlackList, externalBlacklistConfigData)
                                end,
                                disabled = function ()
                                    return not CanClearBlacklistId(SV.externalBlackList, externalBlacklistConfigData)
                                end,
                                reference = externalBlacklistConfigData.controls.clearBlacklistButton,
                            },
                        },
                    },
                    -- {	type = 'divider'  },

                    -- ==================[  Target Debuffs  ]==================
                    {
                        type = "submenu",
                        name = "|cFFFACDターゲットのデバフ|r",
                        controls =
                        {

                            {
                                type = "checkbox",
                                name = "現在のターゲットのデバフタイマー",
                                tooltip = "ターゲットを変更したとき、そのターゲット固有の残り時間を表示するようデバフのタイマーを更新します。\n生存中の敵ターゲットのみが対象です。",
                                default = defaults.advancedDebuff,
                                getFunc = function ()
                                    return SV.advancedDebuff
                                end,
                                setFunc = function (value)
                                    SV.advancedDebuff = value or false
                                    CombatBar.UpdateDebuffTracking()
                                end,
                            },

                            {
                                type = "checkbox",
                                name = "最後のターゲットのタイマーを保持",
                                tooltip = "ターゲットから視線を外しても、新しい敵ターゲットを捉えるまでタイマーを保持します。",
                                default = defaults.keepLastTarget,
                                getFunc = function ()
                                    return SV.keepLastTarget
                                end,
                                setFunc = function (value)
                                    SV.keepLastTarget = value or false
                                end,
                                disabled = function ()
                                    return not SV.advancedDebuff
                                end,
                            },

                            {
                                type = "checkbox",
                                name = "過剰挑発デバフのスタック数を表示",
                                tooltip = "複数の挑発が重なると敵が挑発耐性を得ることがあります。このスタックカウンターはそのデバフの状態を追跡します。",
                                default = defaults.showOvertauntStacks,
                                getFunc = function ()
                                    return SV.showOvertauntStacks
                                end,
                                setFunc = function (value)
                                    SV.showOvertauntStacks = value or false
                                end,
                                disabled = function ()
                                    return not SV.advancedDebuff
                                end,
                            },

                            {
                                type = "description",
                                text = "今後さらにオプションを追加予定です。",
                                width = "full",
                            },

                            -- { type = 'checkbox',      name = 'Hide timers if not on target',
                            --   tooltip = 'This will determine if the timers for active debuffs should be hidden if they are not active on your current target.\nThis setting will apply to all debuffs that has not been added to individual settings below, and will be ignored for the ones that has.',
                            --   disabled = function() return not SV.advancedDebuff end,
                            --   getFunc = function() return CombatBar.GetHideOnNoTargetGlobalSetting() end,
                            --   setFunc = function(value) CombatBar.SetHideOnNoTargetGlobalSetting(value) end,
                            -- },
                            --
                            -- { type = 'checkbox',      name = 'Lower timer visibility if not on target',
                            --   tooltip = 'If timers are not hidden when the debuff is not on your current target, you can choose to lower its visibility instead.',
                            --   disabled = function() return not SV.advancedDebuff or not CombatBar.GetHideOnNoTargetGlobalSetting() end,
                            --   default = defaults.noTargetFade,
                            --   getFunc = function() return CombatBar.GetNoTargetFade() end,
                            --   setFunc = function(value) CombatBar.SetNoTargetFade(value) end,
                            --   width = 'half',
                            -- },
                            --
                            -- {	type = 'slider',        name = 'Timer visibility if not on target',
                            --   default  = defaults.noTargetAlpha,
                            --   disabled = function() return not SV.advancedDebuff or not SV.noTargetFade or not CombatBar.GetHideOnNoTargetGlobalSetting() end,
                            --   min      = 10, max = 100, step = 1,
                            --   getFunc  = function() return CombatBar.GetNoTargetAlpha() * 100 end,
                            --   setFunc  = function(value) CombatBar.SetNoTargetAlpha(value) end,
                            --   width    = 'half'
                            -- },
                            --
                            -- {	type = 'description',   title = 'Specify for debuff',
                            --   text = 'If you have added the ID for a debuff to this section it will ignore the above settings for visibility, and instead use the options specified below.',
                            --   width = 'full',
                            -- },

                            -- { type = 'editbox',       name = 'Add Debuff',
                            --   tooltip = 'Enter the ID of the debuff you want to enable specific options for.',
                            --     -- default = '',
                            --     getFunc = function() return GetDebuffToAddID() end,
                            --     setFunc = function(value) SetDebuffToAddID(value) end,
                            --     reference = 'DebuffToAdd_Editbox',
                            --     isMultiline = false,
                            --     isExtraWide = false,
                            --     width = 'half'
                            -- },
                            -- { type = 'description',   title = 'Selected Debuff:',
                            --   text = function() return GetDebuffToAddName() end,
                            --   width = 'half',
                            --   reference = 'DebuffToAdd_Title'
                            -- },
                            --
                            -- {	type = 'description',   width = 'half' },
                            --
                            -- { type = "button",        name = "Confirm Debuff Changes",
                            --   width = "half",
                            --   func = function() AddDebuff() end,
                            --   disabled = function() return not CanAddDebuff() end,
                            --   reference = 'DebuffToAdd_Button'
                            -- },
                            --
                            -- {	type = 'description',   width = 'full' },
                            --
                            -- { type = 'dropdown',      name = 'Debuffs',
                            --   choices = GetDebuffNames(),
                            --   getFunc = function() GetSelectedDebuff() end,
                            --   setFunc = function(value) SetSelectedDebuff(value) end,
                            --   reference = 'Debuff_Dropdown',
                            --   -- default = '== スキルを選択 ==',
                            --   width = 'half'
                            -- },
                            --
                            -- { type = "button",        name = "Remove Debuff",
                            --   width = "half",
                            --   func = function() ClearDebuff() end,
                            --   disabled = function() return not CanClearDebuff() end,
                            --   reference = 'DebuffToClear_Button'
                            -- }
                        },
                    },
                    -- {	type = 'divider'  },

                    -- ============[  Additional Tracking Options  ]===========
                    {
                        type = "submenu",
                        name = "|cFFFACD追加の追跡オプション|r",
                        controls =
                        {


                            -- { type = 'divider'	},

                            {
                                type = "description",
                                title = "[ |cffdf80効果時間のしきい値|r ]",
                                text = "効果時間の長さに応じて、効果を無視する範囲を設定します。",
                                width = "full",
                            },
                            {
                                type = "slider",
                                name = "最小",
                                min = 1,
                                max = 4,
                                step = 0.5,
                                getFunc = function ()
                                    return SV.durationMin
                                end,
                                setFunc = function (value)
                                    SV.durationMin = value
                                    CombatBar.UpdateDurationLimits()
                                end,
                                width = "half",
                                default = defaults.durationMin,
                            },
                            {
                                type = "slider",
                                name = "最大",
                                min = 30,
                                max = 130,
                                step = 1,
                                getFunc = function ()
                                    return SV.durationMax
                                end,
                                setFunc = function (value)
                                    SV.durationMax = value
                                    CombatBar.UpdateDurationLimits()
                                end,
                                width = "half",
                                default = defaults.durationMax,
                            },

                            { type = "divider" },
                            {
                                type = "description",
                                title = "[ |cffdf80複数ターゲット効果の追跡オプション|r ]",
                                text = "ターゲット数カウンターの動作と追跡対象スキルを設定します。",
                                width = "full",
                            },
                            {
                                type = "checkbox",
                                name = "ターゲット数カウンターを表示",
                                tooltip = "複数のターゲットに同時に付与できる効果を追跡するスキルでは、アイコンの左上に数を表示します。",
                                default = defaults.showTargetCount,
                                getFunc = function ()
                                    return SV.showTargetCount
                                end,
                                setFunc = function (value)
                                    SV.showTargetCount = value or false
                                end,
                            },
                            {
                                type = "checkbox",
                                name = "効果が1つだけの時も数を表示",
                                tooltip = "効果が1つだけ有効な場合も、ターゲット数カウンターを表示します。「ターゲットのデバフ」モードが有効な場合、デバフには適用されません。",
                                default = defaults.showSingleTargetInstance,
                                disabled = function ()
                                    return not SV.showTargetCount
                                end,
                                getFunc = function ()
                                    return SV.showSingleTargetInstance
                                end,
                                setFunc = function (value)
                                    SV.showSingleTargetInstance = value or false
                                end,
                            },
                            { type = "divider" },
                            {
                                type = "editbox",
                                name = "ブラックリストに追加",
                                tooltip =
                                "複数ターゲットの数を追跡したくないスキルのIDを入力します。",
                                -- default = '',
                                getFunc = function ()
                                    return GetSkillToBlacklistID(multiTargetBlacklistConfigData)
                                end,
                                setFunc = function (value)
                                    SetSkillToBlacklistID(value, multiTargetBlacklistConfigData)
                                end,
                                reference = multiTargetBlacklistConfigData.controls.skillToBlacklistID_Editbox,
                                isMultiline = false,
                                isExtraWide = false,
                                width = "half",
                            },
                            {
                                type = "description",
                                title = "選択中のスキル:",
                                text = function ()
                                    return GetSkillToBlacklistName(multiTargetBlacklistConfigData)
                                end,
                                width = "half",
                                reference = multiTargetBlacklistConfigData.controls.skillToBlacklistTitle,
                            },

                            { type = "description", width = "half" },

                            {
                                type = "button",
                                name = "ブラックリストを確定",
                                width = "half",
                                func = function ()
                                    BlacklistId(SV.multiTargetBlacklist, multiTargetBlacklistConfigData)
                                end,
                                disabled = function ()
                                    return not CanBlacklistId(SV.multiTargetBlacklist, multiTargetBlacklistConfigData)
                                end,
                                reference = multiTargetBlacklistConfigData.controls.blacklistButton,
                            },

                            { type = "description", width = "full" },

                            {
                                type = "dropdown",
                                scrollable = 20,
                                name = "ブラックリスト登録済みID",
                                choices = GetBlacklistedSkills(SV.multiTargetBlacklist),
                                getFunc = function ()
                                    GetSelectedBlacklist(multiTargetBlacklistConfigData)
                                end,
                                setFunc = function (value)
                                    SetSelectedBlacklist(value, SV.multiTargetBlacklist, multiTargetBlacklistConfigData)
                                end,
                                default = 1,
                                reference = multiTargetBlacklistConfigData.controls.blacklistDropdown,
                                width = "half",
                            },

                            {
                                type = "button",
                                name = "ブラックリストから削除",
                                width = "half",
                                func = function ()
                                    ClearBlacklistId(SV.multiTargetBlacklist, multiTargetBlacklistConfigData)
                                end,
                                disabled = function ()
                                    return not CanClearBlacklistId(SV.multiTargetBlacklist, multiTargetBlacklistConfigData)
                                end,
                                reference = multiTargetBlacklistConfigData.controls.clearBlacklistButton,
                            },
                            { type = "divider" },
                            {
                                type = "description",
                                title = "[ |cffdf80代替タイマーのオプション|r ]",
                                text = "代替タイマーは、ゲームのAPIが示す親スキルIDに関連する追加の効果タイマーをスロットに表示します。これは、標準のアクションスロットに本来表示されるタイマーに相当します。ここでは表示の有効/無効を切り替えたり、全体設定が有効でも表示したくないスキルをブラックリストに登録できます。なお、多くの刻印スキルは初期状態では設定されておらず、手動で設定しない限りこの設定が必要です。",
                                width = "full",
                            },
                            {
                                type = "checkbox",
                                name = "代替タイマーを許可",
                                tooltip = "初期状態では、設定済みスキルは指定した効果の持続時間のみを追跡します。「親」(セット中)のスキルより短い効果IDを追跡している場合、残り時間は親スキルのタイマーに切り替えて表示できます。切り替わった際、スロットは終了間近のハイライト色(タイマーの色ではない)に変わります。例として、ブンドレス・ストームでメジャー・エクスペディションの効果を追跡する設定にしている場合、最初はメジャー・エクスペディションの時間が表示され、その効果が切れると、ブンドレス・ストーム(メジャー・レゾルブ)の時間に切り替わります。",
                                default = defaults.allowParentTime,
                                getFunc = function ()
                                    return SV.allowParentTime
                                end,
                                setFunc = function (value)
                                    SV.allowParentTime = value or false
                                end,
                            },
                            {
                                type = "description",
                                title = "[ |cffdf80代替タイマーのブラックリスト|r ]",
                                text = "「代替タイマーを許可」が有効でも、指定した追跡効果のタイマーのみを表示させたいスキルです。",
                                tooltip = "このブラックリストに登録したスキルでは、代替タイマーが作動しなくなります。例えば、ブンドレス・ストームを登録すると、メジャー・エクスペディションを追跡している場合に、その効果が切れてもメジャー・レゾルブの時間には切り替わりません(スキル自体は有効なままで、他のスキルは代替タイマーを表示します)。設定した追跡効果以外の予期しないタイマーが表示されるスキルを除外する用途にも使えます。",
                                width = "full",
                            },
                            {
                                type = "editbox",
                                name = "ブラックリストに追加",
                                tooltip =
                                "複数ターゲットの数を追跡したくないスキルのIDを入力します。",
                                -- default = '',
                                getFunc = function ()
                                    return GetSkillToBlacklistID(parentTimeBlacklistConfigData)
                                end,
                                setFunc = function (value)
                                    SetSkillToBlacklistID(value, parentTimeBlacklistConfigData)
                                end,
                                reference = parentTimeBlacklistConfigData.controls.skillToBlacklistID_Editbox,
                                isMultiline = false,
                                isExtraWide = false,
                                width = "half",
                            },
                            {
                                type = "description",
                                title = "選択中のスキル:",
                                text = function ()
                                    return GetSkillToBlacklistName(parentTimeBlacklistConfigData)
                                end,
                                width = "half",
                                reference = parentTimeBlacklistConfigData.controls.skillToBlacklistTitle,
                            },

                            { type = "description", width = "half" },

                            {
                                type = "button",
                                name = "ブラックリストを確定",
                                width = "half",
                                func = function ()
                                    BlacklistId(SV.parentTimeBlacklist, parentTimeBlacklistConfigData)
                                end,
                                disabled = function ()
                                    return not CanBlacklistId(SV.parentTimeBlacklist, parentTimeBlacklistConfigData)
                                end,
                                reference = parentTimeBlacklistConfigData.controls.blacklistButton,
                            },

                            { type = "description", width = "full" },

                            {
                                type = "dropdown",
                                scrollable = 20,
                                name = "ブラックリスト登録済みID",
                                choices = GetBlacklistedSkills(SV.parentTimeBlacklist),
                                getFunc = function ()
                                    GetSelectedBlacklist(parentTimeBlacklistConfigData)
                                end,
                                setFunc = function (value)
                                    SetSelectedBlacklist(value, SV.parentTimeBlacklist, parentTimeBlacklistConfigData)
                                end,
                                default = 1,
                                reference = parentTimeBlacklistConfigData.controls.blacklistDropdown,
                                width = "half",
                            },

                            {
                                type = "button",
                                name = "ブラックリストから削除",
                                width = "half",
                                func = function ()
                                    ClearBlacklistId(SV.parentTimeBlacklist, parentTimeBlacklistConfigData)
                                end,
                                disabled = function ()
                                    return not CanClearBlacklistId(SV.parentTimeBlacklist, parentTimeBlacklistConfigData)
                                end,
                                reference = parentTimeBlacklistConfigData.controls.clearBlacklistButton,
                            },
                            { type = "divider" },
                            {
                                type = "description",
                                title = "[ |cffdf80その他のオプション|r ]",
                                text = "スキル追跡の追加設定です。",
                                width = "full",
                            },
                            {
                                type = "checkbox",
                                name = "スタックカウンターを表示",
                                tooltip = "複数のスタックを持つスキルやスタックが重なるスキルのスタック数を表示します。",
                                default = defaults.showStackCount,
                                getFunc = function ()
                                    return SV.showStackCount
                                end,
                                setFunc = function (value)
                                    SV.showStackCount = value or false
                                end,
                            },
                            {
                                type = "checkbox",
                                name = "スロットにキャスト/詠唱時間を表示",
                                tooltip = "キャスト時間や詠唱時間のあるスキルでは、その間スロットに残り時間を表示します。",
                                default = defaults.showCastDuration,
                                getFunc = function ()
                                    return SV.showCastDuration
                                end,
                                setFunc = function (value)
                                    SV.showCastDuration = value or false
                                end,
                            },
                            {
                                type = "checkbox",
                                name = "最初の罠設置を無視",
                                tooltip = "初期状態では、トラップ・ビーストやスカルディング・ルーンなどの罠の効果は、設置時に最初のタイマーとスタックを表示し、発動時にDOTの追跡に切り替わります。オンにするとDOTのみを追跡します。",
                                default = defaults.ignoreTrapPlacement,
                                getFunc = function ()
                                    return SV.ignoreTrapPlacement
                                end,
                                setFunc = function (value)
                                    SV.ignoreTrapPlacement = value or false
                                end,
                            },
                            {
                                type = "checkbox",
                                name = "シャルクのタイマーを分割して使用",
                                tooltip = "シャルクの各ヒットごとにプロックのタイマーを個別に追跡します。",
                                default = true,
                                getFunc = function ()
                                    return SV.useSplitShalksTimers
                                end,
                                setFunc = function (value)
                                    SV.useSplitShalksTimers = value or false
                                end,
                            },
                            {
                                type = "checkbox",
                                name = "最も早く終了するターゲットのタイマーを表示",
                                tooltip = "初期状態では、スキルタイマーは最後に使用した時点の効果時間を表示します。有効にすると、最も早く終了するターゲットの時間を表示します。",
                                default = defaults.showSoonestExpire,
                                getFunc = function ()
                                    return SV.showSoonestExpire
                                end,
                                setFunc = function (value)
                                    SV.showSoonestExpire = value or false
                                end,
                            },
                            {
                                type = "checkbox",
                                name = "グループ外の味方を無視",
                                tooltip = "初期状態では、味方に付与されたバフはすべて追跡されます。有効にすると、グループ参加中はグループメンバーに付与されたバフのみを追跡します。",
                                default = defaults.ignoreUngroupedAliies,
                                getFunc = function ()
                                    return SV.ignoreUngroupedAliies
                                end,
                                setFunc = function (value)
                                    SV.ignoreUngroupedAliies = value or false
                                end,
                            },

                        },
                    },
                },
            })
        tableIndex = tableIndex + 1

        table.insert(optionsTable, { type = "divider" })
        tableIndex = tableIndex + 1

        table.insert(optionsTable,
            {
                -- ============[	Miscellaneous	]=======================
                type = "submenu",
                name = "|cFFFACDその他|r",
                controls =
                {

                    {
                        type = "checkbox",
                        name = "死亡中もバーを表示",
                        tooltip = "有効にすると、死亡中もアクションバーを表示します。",
                        default = defaults.showDeath,
                        getFunc = function ()
                            return SV.showDeath
                        end,
                        setFunc = function (value)
                            SV.showDeath = value or false
                            CombatBar.CheckDeathState()
                            CombatBar.ApplyDeathStateOption()
                        end,
                        width = "half",
                    },
                    {
                        type = "checkbox",
                        name = "取引中のスキル使用を禁止",
                        tooltip = "取引中のスキル使用をブロックしますが、設定画面やマップを開いている間は使用できます。\nこの設定はPerfect Weaveが想定どおり動作する妨げになります。",
                        default = defaults.lockInTrade,
                        getFunc = function ()
                            return SV.lockInTrade
                        end,
                        setFunc = function (value)
                            SV.lockInTrade = value or false
                        end,
                        width = "half",
                    },
                    {
                        type = "checkbox",
                        name = "Perfect Weaveを有効化",
                        tooltip = "Perfect Weaveを動作させるには、設定画面やマップを開いている間にスキルを使用できるようにする変更を無効にする必要があります。\n以前のゲームではこれらが十分に考慮されていなかったため、いくつか調整を加えました。改良されているので、Perfect Weaveとこのアドオンを併用する場合は信頼して使えます。",
                        default = defaults.perfectWeave,
                        getFunc = function ()
                            return SV.perfectWeave
                        end,
                        setFunc = function (value)
                            SV.perfectWeave = value or false
                        end,
                        requiresReload = true,
                        width = "half",
                    },
                    {
                        type = "checkbox",
                        name = "体力バーの位置を調整",
                        tooltip = "CombatBarのサイズによっては、初期位置で体力バーと重なることがあります。有効にすると、CombatBarが初期位置にある場合に、標準の体力バーをアクションバーの上に再配置します。CombatBarを移動した場合は体力バーを調整しません。無効に戻すにはUIの再読み込みが必要です。Azurahが導入されている場合、この設定は無視されます。",
                        default = defaults.moveHealthBar,
                        getFunc = function ()
                            return SV.moveHealthBar
                        end,
                        setFunc = function (value)
                            SV.moveHealthBar = value or false
                            if SV.forceReposition or not CombatBar.wasMoved then
                                CombatBar.RepositionElements()
                            end
                        end,
                        requiresReload = true,
                        width = "half",
                    },
                    {
                        type = "checkbox",
                        name = "マジカ/スタミナバーの位置を調整",
                        tooltip = "マジカバーとスタミナバーの位置も、体力バーに合わせて調整します。",
                        default = defaults.moveResourceBars,
                        getFunc = function ()
                            return SV.moveResourceBars
                        end,
                        setFunc = function (value)
                            SV.moveResourceBars = value or false
                            if SV.forceReposition or not CombatBar.wasMoved then
                                CombatBar.RepositionElements()
                            end
                        end,
                        disabled = function ()
                            return not SV.moveHealthBar
                        end,
                        requiresReload = true,
                        width = "half",
                    },
                    {
                        type = "checkbox",
                        name = "プレイヤーのバフバーの位置を調整",
                        tooltip = "コンソールUIで、調整後のアトリビュートバーと重ならないよう、プレイヤーのバフバーの位置も調整します。",
                        default = defaults.moveBuffs,
                        getFunc = function ()
                            return SV.moveBuffs
                        end,
                        setFunc = function (value)
                            SV.moveBuffs = value or false
                            if SV.forceReposition or not CombatBar.wasMoved then
                                CombatBar.RepositionElements()
                            end
                        end,
                        disabled = function ()
                            return not SV.moveHealthBar
                        end,
                        requiresReload = true,
                        width = "half",
                    },
                    {
                        type = "checkbox",
                        name = "シナジー表示の位置を調整",
                        tooltip = "コンソールUIで、バフバーと重ならないよう、シナジー表示の位置も調整します。",
                        default = defaults.moveSynergy,
                        getFunc = function ()
                            return SV.moveSynergy
                        end,
                        setFunc = function (value)
                            SV.moveSynergy = value or false
                            if SV.forceReposition or not CombatBar.wasMoved then
                                CombatBar.RepositionElements()
                            end
                        end,
                        disabled = function ()
                            return not SV.moveHealthBar
                        end,
                        requiresReload = true,
                        width = "half",
                    },
                    {
                        type = "checkbox",
                        name = "UI調整を強制",
                        tooltip = "初期状態では、リソースバー・シナジー表示・バフバーの再配置は、アクションバーが初期位置にある場合のみ行われます。有効にすると、常にこれらの調整を行います。",
                        default = defaults.forceReposition,
                        getFunc = function ()
                            return SV.forceReposition
                        end,
                        setFunc = function (value)
                            SV.forceReposition = value or false
                            CombatBar.RepositionElements()
                        end,
                        disabled = function ()
                            return not SV.moveHealthBar
                        end,
                        requiresReload = true,
                        width = "half",
                    },
                    { type = "description", text = "", width = "half" },

                    -- ============[	Enemy Markers	]=======================
                    {
                        type = "description",
                        title = "[ |cffdf80敵マーカー|r ]",
                        text = "Untauntedアドオンにある同様の機能を再現したものです。",
                        width = "full",
                    },
                    {
                        type = "checkbox",
                        name = "敵マーカーを表示",
                        tooltip = "現在戦闘中の敵の頭上に赤い矢印を表示します。",
                        default = defaults.showMarker,
                        getFunc = function ()
                            return SV.showMarker
                        end,
                        setFunc = function (value)
                            SV.showMarker = value or false
                        end,
                        width = "half",
                    },
                    {
                        type = "slider",
                        name = "敵マーカーのサイズ",
                        default = defaults.markerSize,
                        min = 10,
                        max = 90,
                        step = 1,
                        getFunc = function ()
                            return SV.markerSize
                        end,
                        setFunc = function (value)
                            SV.markerSize = value
                            CombatBar.SetMarker(value)
                        end,
                        width = "half",
                    },
                    { type = "divider" },

                    -- ===============[  GCD Tracker  ]======================
                    {
                        type = "submenu",
                        name = "|cFFFACDグローバルクールダウン表示|r",
                        controls =
                        {
                            {
                                type = "description",
                                title = "[ |cffdf80GCDのサイズ調整|r ]",
                                width = "full",
                            },
                            {
                                type = "checkbox",
                                name = "GCD表示を有効化",
                                default = defaults.gcd.enable,
                                getFunc = function ()
                                    return SV.gcd.enable
                                end,
                                setFunc = function (value)
                                    SV.gcd.enable = value or false
                                    CombatBar.ToggleGCD()
                                end,
                                width = "half",
                            },
                            {
                                type = "checkbox",
                                name = "戦闘中のみ",
                                default = defaults.gcd.combatOnly,
                                getFunc = function ()
                                    return SV.gcd.combatOnly
                                end,
                                setFunc = function (value)
                                    SV.gcd.combatOnly = value or false
                                    CombatBar.ToggleGCD()
                                end,
                                width = "half",
                            },

                            { type = "divider" },

                            {
                                type = "slider",
                                name = "高さ",
                                default = SV.gcd.sizeX,
                                min = 30,
                                max = 100,
                                step = 1,
                                getFunc = function ()
                                    return SV.gcd.sizeY
                                end,
                                setFunc = function (value)
                                    SV.gcd.sizeY = value
                                    CombatBar.UpdateGCDSize()
                                end,
                                width = "half",
                            },
                            {
                                type = "slider",
                                name = "幅",
                                default = defaults.gcd.sizeY,
                                min = 30,
                                max = 250,
                                step = 1,
                                getFunc = function ()
                                    return SV.gcd.sizeX
                                end,
                                setFunc = function (value)
                                    SV.gcd.sizeX = value
                                    CombatBar.UpdateGCDSize()
                                end,
                                width = "half",
                            },
                            {
                                type = "colorpicker",
                                name = "塗りつぶしの色",
                                default = ZO_ColorDef:New(unpack(defaults.gcd.fillColor)),
                                getFunc = function ()
                                    return unpack(SV.gcd.fillColor)
                                end,
                                setFunc = function (r, g, b, a)
                                    SV.gcd.fillColor = { r, g, b, a }
                                    CB_GCD.fill:SetCenterColor(unpack(SV.gcd.fillColor))
                                    CB_GCD.fill:SetEdgeColor(unpack(SV.gcd.fillColor))
                                end,
                                width = "half",
                            },
                            {
                                type = "colorpicker",
                                name = "枠線の色",
                                default = ZO_ColorDef:New(unpack(defaults.gcd.frameColor)),
                                getFunc = function ()
                                    return unpack(SV.gcd.frameColor)
                                end,
                                setFunc = function (r, g, b, a)
                                    SV.gcd.frameColor = { r, g, b, a }
                                    CB_GCD.frame:SetColor(unpack(SV.gcd.frameColor))
                                end,
                                width = "half",
                            },
                        },
                    },
                },
            })
        if IsConsoleUI() then
            local moveGCD =
            {
                {
                    type = "description",
                    title = "[ |cffdf80GCDの位置調整|r ]",
                    width = "full",
                },
                {
                    type = "slider",
                    name = "横位置(X)",
                    default = defaults.gcd.x,
                    min = 0,
                    max = GuiRoot:GetWidth(),
                    step = 1,
                    getFunc = function ()
                        return SV.gcd.x or defaults.gcd.x
                    end,
                    setFunc = function (value)
                        SV.gcd.x = value
                        CB_GCD:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, SV.gcd.x, SV.gcd.y, CB_GCD:GetResizeToFitConstrains())
                    end,
                    width = "half",
                },
                {
                    type = "slider",
                    name = "縦位置(Y)",
                    default = defaults.gcd.y,
                    min = 0,
                    max = GuiRoot:GetHeight(),
                    step = 1,
                    getFunc = function ()
                        return SV.gcd.y or defaults.gcd.y
                    end,
                    setFunc = function (value)
                        SV.gcd.y = value
                        CB_GCD:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, SV.gcd.x, SV.gcd.y, CB_GCD:GetResizeToFitConstrains())
                    end,
                    width = "half",
                }
            }
            for k, v in pairs(moveGCD) do
                table.insert(optionsTable[tableIndex].controls, v)
            end
        end
        tableIndex = tableIndex + 1

        table.insert(optionsTable, { type = "divider" })
        tableIndex = tableIndex + 1

        -- table.insert(optionsTable,
        --     {
        --         -- ===============[  Debugging  ]========================
        --         type = "description",
        --         title = "[ |cffdf80Debugging|r ]",
        --         text = "",
        --         width = "full",
        --     })
        -- tableIndex = tableIndex + 1

        -- table.insert(optionsTable,
        --     {
        --         type = "checkbox",
        --         name = "Debug mode",
        --         tooltip = "Display internal events in the chat",
        --         default = defaults.debug,
        --         getFunc = function ()
        --             return SV.debug
        --         end, -- CombatBar.IsDebugMode() end,
        --         setFunc = function (value)
        --             -- CombatBar.SetDebugMode(value or false)
        --             CombatBar.SetDebugMode(value or false)
        --             SV.debug = value or false
        --         end,
        --     })
        -- tableIndex = tableIndex + 1

        table.insert(optionsTable, { type = "divider" })
        tableIndex = tableIndex + 1

        table.insert(optionsTable,
            {
                type = "description",
                text = CombatBar.strings.disclaimer,
                width = "full",
            })
        tableIndex = tableIndex + 1

        table.insert(optionsTable, { type = "divider" })

        return optionsTable
    end

    local options = BuildOptions()
    LAM:RegisterOptionControls(name, options)

    --- @diagnostic disable-next-line: redefined-local
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function (panel)
        if panel == CB_Panel then
            ACTION_BAR:SetHidden(false)
            CB_GCD:SetHidden(not SV.gcd.enable)
            inMenu = true
            CombatBar.UpdateSlottedSkillsDecriptions()
            CombatBar.RefreshEffectWidgetChoices()
            CombatBar.UpdateUIPresetControls()
            if not IsConsoleUI() then
                local widgetDropdown = WM:GetControlByName("Configured_Widgets_Dropdown")
                if widgetDropdown then
                    widgetDropdown:UpdateChoices(effectWidgetNames)
                    widgetDropdown.dropdown:SetSelectedItem(CombatBar.GetSelectedEffectWidgetName())
                end
            end
        else
            ACTION_BAR:SetHidden(true)
            CB_GCD:SetHidden(true)
            inMenu = false
            qsDisplayTime = 0
        end
    end)
    --- @diagnostic disable-next-line: redefined-local
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function (panel)
        if panel ~= CB_Panel then
            return
        end
        ACTION_BAR:SetHidden(true)
        CB_GCD:SetHidden(true)
        inMenu = false
        qsDisplayTime = 0
    end)

    --- @diagnostic disable-next-line: redefined-local
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function (panel)
        if panel == CB_Panel then
            if not settingsPageCreated then
                settingsPageCreated = true
                CombatBar.EnsureUserUIPresets()
                CombatBar.UpdateUIPresetControls()
            end
        end
    end)

    ParseBlacklist(SV.externalBlackList, externalBlacklistConfigData)
    ParseBlacklist(SV.multiTargetBlacklist, multiTargetBlacklistConfigData)
    ParseBlacklist(SV.parentTimeBlacklist, parentTimeBlacklistConfigData)
    CombatBar.RefreshEffectWidgetChoices()
end

-------------------------------------------------------------------------------
-----------------------------[   Player Settings   ]---------------------------
-------------------------------------------------------------------------------
function CombatBar.UpdateTextures()
    RedirectTexture("EsoUI/Art/ActionBar/ability_ultimate_frameDecoBG.dds", CB_BLANK)
    RedirectTexture("esoui/art/actionbar/abilityInset.dds", CB_BG)
    if BUI then
        if BUI.abilityframe then
            BUI.abilityframe = CB_BLANK
        end
        -- local BUI_FRAME = '/BanditsUserInterface/textures/theme/abilityframe64_up.dds'
        -- RedirectTexture(BUI_FRAME, f[2])
    end
end

function CombatBar.HideHotkeys(hide)
    local alpha = hide and 0 or 1
    local isKbStyle = CombatBar.style == 1
    local isFakeGamepadMode = SV.forceGamepadStyle and not IsInGamepadPreferredMode()

    for i = MIN_INDEX, MAX_INDEX do
        local b = ZO_ActionBar_GetButton(i)
        b.buttonText:SetHidden(hide)
        if isKbStyle then
            b.buttonText:SetAlpha(alpha)
        end
        if hide then
            ZO_Keybindings_UnregisterLabelForBindingUpdate(b.buttonText)
        end
    end

    local ULT_BUTTON = ZO_ActionBar_GetButton(ULT_INDEX)
    local ULT_COMPANION_BUTTON = ZO_ActionBar_GetButton(ULT_INDEX, HOTBAR_CATEGORY_COMPANION)

    if isKbStyle or isFakeGamepadMode then
        ULT_BUTTON.buttonText:SetHidden(hide)
        ULT_BUTTON.buttonText:SetAlpha(alpha)
        ULT_COMPANION_BUTTON.buttonText:SetHidden(hide)
        ULT_COMPANION_BUTTON.buttonText:SetAlpha(alpha)
        if hide then
            ZO_Keybindings_UnregisterLabelForBindingUpdate(ULT_BUTTON.buttonText)
            ZO_Keybindings_UnregisterLabelForBindingUpdate(ULT_COMPANION_BUTTON.buttonText)
        end
    else
        ULT_BUTTON.buttonText:SetHidden(true)
        ULT_COMPANION_BUTTON.buttonText:SetHidden(true)
        if hide and not SV.showHotkeysUltGP then
            ZO_Keybindings_UnregisterLabelForBindingUpdate(ULT_BUTTON.buttonText)
            ZO_Keybindings_UnregisterLabelForBindingUpdate(ULT_COMPANION_BUTTON.buttonText)
        end
        local uAlpha = SV.showHotkeysUltGP == true and 1 or 0
        if ActionButton8 then
            if ActionButton8LeftKeybind then
                ActionButton8LeftKeybind:SetAlpha(uAlpha)
            end
            if ActionButton8RightKeybind then
                ActionButton8RightKeybind:SetAlpha(uAlpha)
            end
        end
        local c = CompanionUltimateButton
        if c then
            local l = CompanionUltimateButtonLeftKeybind
            local r = CompanionUltimateButtonRightKeybind
            if l then
                l:SetAlpha(uAlpha)
            end
            if r then
                r:SetAlpha(uAlpha)
            end
        end
    end

    local QSB = ZO_ActionBar_GetButton(QS_INDEX, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    QSB.buttonText:SetHidden(hide)
    if isKbStyle then
        QSB.buttonText:SetAlpha(alpha)
    end
    if hide then
        ZO_Keybindings_UnregisterLabelForBindingUpdate(QSB.buttonText)
    end
end

function CombatBar.SetMarker(value)
    if SV.showMarker ~= true then
        return
    end
    SetFloatingMarkerInfo(MAP_PIN_TYPE_AGGRO, SV.markerSize, CB_MARKER, CB_MARKER, true, true)
    SetFloatingMarkerGlobalAlpha(1)
end

function CombatBar.ConfigureFrames()
    if not CombatBar.style then
        CombatBar.UpdateStyle()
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
        for i, overlay in pairs(CombatBar.overlays) do
            local frame = overlay:GetNamedChild("Frame")
            if frame then
                frame:SetHidden(hide)
            end
        end
        for i, overlay in pairs(CombatBar.ultOverlays) do
            local frame = overlay:GetNamedChild("Frame")
            if frame then
                frame:SetHidden(hide)
            end
        end
    end

    if CombatBar.style == 2 then
        HideFrames(true)
        if CombatBar.qsOverlay and CombatBar.qsOverlay.frame then
            CombatBar.qsOverlay.frame:SetHidden(true)
        end
    else
        if not SV.showFrames then
            HideFrames(true)
            if CombatBar.qsOverlay and CombatBar.qsOverlay.frame then
                CombatBar.qsOverlay.frame:SetHidden(true)
            end
        else
            HideFrames(false)
            if CombatBar.qsOverlay and CombatBar.qsOverlay.frame then
                CombatBar.qsOverlay.frame:SetHidden(false)
            end
            CombatBar.SetFrameColor()
        end
    end
    CombatBar.SetDefaultAbilityFrame()
    if _G["darkui"] then
        CombatBar.SetDarkUI()
    else
        CombatBar.ToggleFrameType()
    end
    CombatBar.SetUltFrameAlpha()
    CombatBar.RefreshHotbarPresentation(nil, false)
end

function CombatBar.SetFrameColor()
    if CombatBar.style == 2 then
        return
    end

    if CombatBar.style == 1 then
        for i, overlay in pairs(CombatBar.overlays) do
            local frame = overlay:GetNamedChild("Frame")
            frame:SetColor(unpack(SV.frameColor))
        end
        for i, overlay in pairs(CombatBar.ultOverlays) do
            local frame = overlay:GetNamedChild("Frame")
            frame:SetColor(unpack(SV.frameColor))
        end
        CombatBar.qsOverlay.frame:SetColor(unpack(SV.frameColor))
        --[[     if GetDisplayName() == "@dack_janiels" then
      local s = GetControl("ZO_SynergyTopLevel");
      local c = s:GetNamedChild("Container");
      local i = c:GetNamedChild("Icon");
      local e = i:GetNamedChild("Edge");
      e:SetColor(unpack(SV.frameColor));
    end; ]]
    end
end

function CombatBar.ApplyTimerFont()
    local name, size, outline = CombatBar.GetCurrentFont()
    local font = FormatOverlayFont(name, size, outline)

    for i = MIN_INDEX, MAX_INDEX do
        local overlay = CombatBar.overlays[i]
        local timer = overlay:GetNamedChild("Duration")

        timer:SetFont(font)
        timer:SetHidden(false)

        overlay = CombatBar.overlays[i + SLOT_INDEX_OFFSET]
        timer = overlay:GetNamedChild("Duration")

        timer:SetFont(font)
        timer:SetHidden(false)
    end
end

function CombatBar.AdjustTimerY()
    local y = sliderOffsetToAnchorY(CombatBar.constants.duration.y)
    local frontBarOffset = CombatBar.constants.duration.frontOffset or 0
    local backBarOffset = CombatBar.constants.duration.backOffset or 0

    for i = MIN_INDEX, MAX_INDEX do
        local overlay = CombatBar.overlays[i]
        local timer = overlay:GetNamedChild("Duration")

        timer:ClearAnchors()
        timer:SetAnchor(BOTTOM, overlay, BOTTOM, 0, y - frontBarOffset)

        overlay = CombatBar.overlays[i + SLOT_INDEX_OFFSET]
        timer = overlay:GetNamedChild("Duration")

        timer:ClearAnchors()
        timer:SetAnchor(BOTTOM, overlay, BOTTOM, 0, y - backBarOffset)
    end
end

function CombatBar.ApplyStackFont()
    local name, size, outline = CombatBar.GetCurrentStackFont()
    local font = FormatOverlayFont(name, size, outline)

    for i = MIN_INDEX, ULT_INDEX do
        local overlay = CombatBar.GetOverlay(i)
        local stack = overlay:GetNamedChild("Stacks")

        stack:SetFont(font)
        stack:SetHidden(false)

        overlay = CombatBar.GetOverlay(i + SLOT_INDEX_OFFSET)
        stack = overlay:GetNamedChild("Stacks")

        stack:SetFont(font)
        stack:SetHidden(false)
    end
end

function CombatBar.ApplyStackPosition()
    local stackX = CombatBar.constants.stacks.x
    local stackY = CombatBar.constants.stacks.y
    -- so moving slider in setting will move stack the same direction
    local x = stackX - 40

    for i = MIN_INDEX, ULT_INDEX do
        local overlay = CombatBar.GetOverlay(i)
        local stack = overlay:GetNamedChild("Stacks")

        stack:ClearAnchors()
        stack:SetAnchor(TOPRIGHT, overlay, TOPRIGHT, x, stackY)

        overlay = CombatBar.GetOverlay(i + SLOT_INDEX_OFFSET)
        stack = overlay:GetNamedChild("Stacks")

        stack:ClearAnchors()
        stack:SetAnchor(TOPRIGHT, overlay, TOPRIGHT, x, stackY)
    end
end

function CombatBar.ApplyTargetFont()
    local name, size, outline = CombatBar.GetCurrentTargetFont()
    local font = FormatOverlayFont(name, size, outline)

    for i = MIN_INDEX, ULT_INDEX do
        local overlay = CombatBar.GetOverlay(i)
        local target = overlay:GetNamedChild("Targets")

        target:SetFont(font)
        target:SetHidden(false)

        overlay = CombatBar.GetOverlay(i + SLOT_INDEX_OFFSET)
        target = overlay:GetNamedChild("Targets")

        target:SetFont(font)
        target:SetHidden(false)
    end
end

function CombatBar.ApplyTargetPosition()
    local targetX = CombatBar.constants.targets.x
    local targetY = CombatBar.constants.targets.y
    -- so moving slider in setting will move target the same direction

    for i = MIN_INDEX, ULT_INDEX do
        local overlay = CombatBar.GetOverlay(i)
        local target = overlay:GetNamedChild("Targets")

        target:ClearAnchors()
        target:SetAnchor(TOPLEFT, overlay, TOPLEFT, targetX, targetY)

        overlay = CombatBar.GetOverlay(i + SLOT_INDEX_OFFSET)
        target = overlay:GetNamedChild("Targets")

        target:ClearAnchors()
        target:SetAnchor(TOPLEFT, overlay, TOPLEFT, targetX, targetY)
    end
end

function CombatBar:AdjustQuickSlotTimer()
    local qs = self.constants.qs
    local qsOverlay = self.qsOverlay
    local d = qsOverlay:GetNamedChild("Duration")
    d:ClearAnchors()
    d:SetAnchor(CENTER, qsOverlay, CENTER, qs.x, sliderOffsetToAnchorY(qs.y))
end

function CombatBar.ApplyQuickSlotFont()
    local name, size, type, stackName, stackSize, stackType = CombatBar.GetCurrentQuickSlotTimerFont()

    if CombatBar.qsOverlay then
        CombatBar.qsOverlay:GetNamedChild("Duration"):SetFont(FormatOverlayFont(name, size, type))
    end

    local QSB = GetControl("QuickslotButton")
    QSB:GetNamedChild("CountText"):SetFont(FormatOverlayFont(stackName, stackSize, stackType))
    QSB:GetNamedChild("CountText"):SetColor(unpack(CombatBar.useGamepadActionBar and SV.qsStackColorGP or SV.qsStackColorKB))
end

function CombatBar.AdjustUltTimer(sample)
    local duration = CombatBar.constants.ult.duration
    local x = duration.x
    local y = sliderOffsetToAnchorY(duration.y)

    for i, overlay in pairs(CombatBar.ultOverlays) do
        if overlay then
            local durationControl = overlay:GetNamedChild("Duration")
            durationControl:ClearAnchors()
            durationControl:SetAnchor(CENTER, overlay, CENTER, x, y)
            if inMenu and sample then
                CombatBar.DisplayUltimateLabelChanges()
            end
        end
    end
end

function CombatBar.ApplyUltFont(sample)
    local name, size, outline = CombatBar.GetCurrentUltFont()
    local font = FormatOverlayFont(name, size, outline)

    for i, overlay in pairs(CombatBar.ultOverlays) do
        if overlay then
            overlay:GetNamedChild("Duration"):SetFont(font)
        end
    end

    if sample then
        CombatBar.DisplayUltimateLabelChanges()
    end
end

function CombatBar.AdjustUltValue()
    local valueCfg = CombatBar.constants.ult.value
    for i, overlay in pairs(CombatBar.ultOverlays) do
        if overlay and i < 30 then
            anchorUltValueControl(overlay, valueCfg.x, valueCfg.y)
        end
    end
end

function CombatBar.AdjustCompanionUltValue()
    local companionCfg = CombatBar.constants.ult.companion
    anchorUltValueControl(CombatBar.ultOverlays[ULT_INDEX + COMPANION_INDEX_OFFSET], companionCfg.x, companionCfg.y)
end

function CombatBar.ApplyUltValueFont()
    local name, size, outline = CombatBar.GetCurrentUltValueFont()
    local font = FormatOverlayFont(name, size, outline)

    for i, overlay in pairs(CombatBar.ultOverlays) do
        if overlay then
            local l = overlay:GetNamedChild("Value")
            if l then
                l:SetFont(font)
            end
        end
    end
end

function CombatBar.ApplyUltValueColor()
    local color = CombatBar.constants.ult.value.color

    for i, overlay in pairs(CombatBar.ultOverlays) do
        if overlay then
            overlay:GetNamedChild("Value"):SetColor(unpack(color))
        end
    end
end

function CombatBar.UpdateUltValueMode()
    local e = CombatBar.constants.ult.value.show
    local c = CombatBar.constants.ult.companion.show
    local current, max, effectiveMax

    if e then
        current, max, effectiveMax = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
        CombatBar.UpdateUltimateValueLabels(true, current)
    end

    if c then
        current, max, effectiveMax = GetUnitPower("companion", COMBAT_MECHANIC_FLAGS_ULTIMATE)
        CombatBar.UpdateUltimateValueLabels(false, current)
    end
end

local function OnCombatEnter()
    if (IsUnitInCombat("player") and not CombatBar.inCombat) then
        CombatBar.inCombat = true
        CB_GCD:SetHidden(false)
        EM:RegisterForUpdate(CombatBar.GetName() .. "GCD", 20, CombatBar.UpdateGCD)
    else
        if CombatBar.inCombat then
            CombatBar.inCombat = false
            CB_GCD:SetHidden(true)
            EM:UnregisterForUpdate(CombatBar.GetName() .. "GCD")
        end
    end
end

-- シーン状態コールバック。関数を1つに固定し、登録・解除を同じ関数で対応させる(重複登録を防ぐ)。
local function OnGCDSceneStateChanged(oldState, newState)
    if (newState == SCENE_SHOWN and SV.gcd.enable) then
        if (not CombatBar.inCombat and SV.gcd.combatOnly) then
            return
        end
        CB_GCD:SetHidden(false)
    else
        CB_GCD:SetHidden(true)
    end
end

function CombatBar.ToggleGCD()
    local name = CombatBar.GetName()
    local hudScene = SCENE_MANAGER:GetScene("hud")
    local hudUIScene = SCENE_MANAGER:GetScene("hudui")

    EM:UnregisterForUpdate(name .. "GCD")
    --- @diagnostic disable-next-line: redundant-parameter
    EM:UnregisterForEvent(name .. "GCDCombatState", EVENT_PLAYER_COMBAT_STATE, OnCombatEnter)

    if SV.gcd.enable then
        if SV.gcd.combatOnly then
            EM:RegisterForEvent(name .. "GCDCombatState", EVENT_PLAYER_COMBAT_STATE, OnCombatEnter)
        else
            CB_GCD:SetHidden(false)
            EM:RegisterForUpdate(name .. "GCD", 20, CombatBar.UpdateGCD)
        end
        hudScene:UnregisterCallback("StateChange", OnGCDSceneStateChanged)
        hudUIScene:UnregisterCallback("StateChange", OnGCDSceneStateChanged)
        hudScene:RegisterCallback("StateChange", OnGCDSceneStateChanged)
        hudUIScene:RegisterCallback("StateChange", OnGCDSceneStateChanged)
    else
        hudScene:UnregisterCallback("StateChange", OnGCDSceneStateChanged)
        hudUIScene:UnregisterCallback("StateChange", OnGCDSceneStateChanged)
        CB_GCD:SetHidden(true)
    end
end

function CombatBar.UpdateGCDSize()
    CB_GCD:SetDimensions(SV.gcd.sizeX, SV.gcd.sizeY)
    CB_GCD.frame:SetDimensions(SV.gcd.sizeX + 5, SV.gcd.sizeY + 5)
end

function CombatBar.SetupGCD()
    if CB_GCD.frame then
        CombatBar.UpdateGCDSize()
        CB_GCD:ClearAnchors()
        CB_GCD:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, SV.gcd.x, SV.gcd.y, CB_GCD:GetResizeToFitConstrains())
        return
    end

    CB_GCD:SetClampedToScreen(true)
    CB_GCD:SetHidden(true)
    CB_GCD:SetDimensions(SV.gcd.sizeX, SV.gcd.sizeY)
    CB_GCD:SetMouseEnabled(true)
    CB_GCD:SetMovable(true)
    CB_GCD:SetAlpha(1)
    CB_GCD:ClearAnchors()

    local f = CreateControl("$(parent)Frame", CB_GCD, CT_TEXTURE)
    f:SetTexture(CB_FRAME)
    f:SetDimensions(SV.gcd.sizeX + 5, SV.gcd.sizeY + 5)
    f:SetAnchor(CENTER, CB_GCD, CENTER, 0, 0)
    f:SetColor(unpack(SV.gcd.frameColor))
    f:SetDrawLevel(4)

    local b = CreateControlFromVirtual("$(parent)BG", CB_GCD, "CB_BG")
    b:SetCenterColor(0, 0, 0, 0.4)
    b:SetEdgeColor(0, 0, 0, 1)
    b:SetDrawLevel(1)

    local l = CreateControlFromVirtual("$(parent)Fill", CB_GCD, "CB_Fill")
    l:SetCenterColor(unpack(SV.gcd.fillColor))
    l:SetEdgeColor(unpack(SV.gcd.fillColor))
    l:SetDrawLevel(2)

    CB_GCD.frame = f
    CB_GCD.bg = b
    CB_GCD.fill = l

    CB_GCD:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, SV.gcd.x, SV.gcd.y, CB_GCD:GetResizeToFitConstrains())
end

function CombatBar.SetMoved(moved)
    CombatBar.wasMoved = moved
end

function CombatBar.UndoMove()
    local prevX, prevY
    if CombatBar.style == 2 then
        prevX = SV.abMove.gp.prevX
        prevY = SV.abMove.gp.prevY
    else
        prevX = SV.abMove.kb.prevX
        prevY = SV.abMove.kb.prevY
    end
    CombatBar.SaveCurrentLocation()
    ACTION_BAR:ClearAnchors()
    ACTION_BAR:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, prevX, prevY)
    CombatBar.ReanchorMover()
    CombatBar.SaveMoverPosition()
    CB_Mover:SetHidden(not CombatBar.IsUnlocked())
end

local function SyncMoveConstants(x, y, enable)
    local move = CombatBar.constants and CombatBar.constants.move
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
    local moveSV = CombatBar.style == 2 and SV.abMove.gp or SV.abMove.kb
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

function CombatBar.ResetMoveActionBar()
    local _, d = CombatBar:GetMovableVarsForUI()
    CombatBar.SaveCurrentLocation()
    ACTION_BAR:ClearAnchors()
    ApplyDefaultActionBarAnchor(d)

    PersistMoveSettings(d.x, d.y, false)
    CombatBar.SetMoved(false)
    CombatBar.ReanchorMover()
    CombatBar.RefreshMoverSize()
    CB_Mover:SetHidden(not CombatBar.IsUnlocked())
end

function CombatBar.CenterActionBar(horiz, vert)
    CombatBar.SaveCurrentLocation()
    local x = CB_Mover:GetLeft()
    local y = CB_Mover:GetTop()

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
    CombatBar.ReanchorMover()
    CombatBar.SaveMoverPosition()
    CB_Mover:SetHidden(not CombatBar.IsUnlocked())
end

function CombatBar.ToggleMover(enableMove)
    if enableMove == true then
        unlocked = enableMove
        -- CombatBar.RefreshMoverSize()
        CombatBar.ReanchorMover()
        CombatBar.SaveCurrentLocation()
        CB_Mover:SetHidden(false)
        CB_Mover:SetMovable(true)
        CB_Mover:SetMouseEnabled(true)
    elseif enableMove == false then
        unlocked = enableMove
        CB_Mover:SetHidden(true)
        CB_Mover:SetMovable(false)
        CB_Mover:SetMouseEnabled(false)
        CombatBar.ReanchorMover()
    end
end

function CombatBar.MoveActionBar()
    local v, d = CombatBar:GetMovableVarsForUI()
    CombatBar.SetMoved(v.enable or false)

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

function CombatBar.SaveGCDPosition()
    if SV.gcd == nil then
        SV.gcd = {}
    end
    SV.gcd.x = CB_GCD:GetLeft()
    SV.gcd.y = CB_GCD:GetTop()
end

function CombatBar.SaveMoverPosition()
    local x = CB_Mover:GetLeft()
    local y = CB_Mover:GetTop()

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
    CombatBar.SetMoved(true)
end

function CombatBar.ConsoleMoveActionBarViaMover(x, y, movedX, movedY)
    local oldX = CB_Mover:GetLeft()
    local oldY = CB_Mover:GetTop()
    local v, d = CombatBar:GetMovableVarsForUI()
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

    CombatBar.ReanchorMover()
    CombatBar.SaveMoverPosition()
end

local frameDimensionsCache = {}
function CombatBar.GetAnchorRelativeToScreen(frame, constants, scale, barYOffset)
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
    local offsetFactor = (bottom - top) + (constants.dimensions / 2) * (IsConsoleUI() and 0.1 or CombatBar.useGamepadActionBar and 1.5 or 1)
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
function CombatBar.RepositionElements()
    if CombatBar.wasMoved and not SV.forceReposition then return end
    if Azurah then return end

    local c = CombatBar.GetConstants()
    local scale = CombatBar.GetScale()
    local barYOffset = CombatBar.useGamepadActionBar and SV.barYOffsetGP or SV.barYOffsetKB
    if not healthOrig then
        healthOrig = ZO_PlayerAttributeHealth:GetTop()
    end

    if SV.moveHealthBar then
        local anchor = CombatBar.GetAnchorRelativeToScreen(ZO_PlayerAttributeHealth, c, scale, barYOffset)
        ZO_PlayerAttributeHealth:ClearAnchors()
        anchor:Set(ZO_PlayerAttributeHealth)

        if SV.moveResourceBars then
            local magAnchor = CombatBar.GetAnchorRelativeToScreen(ZO_PlayerAttributeMagicka, c, scale, barYOffset)
            ZO_PlayerAttributeMagicka:ClearAnchors()
            magAnchor:Set(ZO_PlayerAttributeMagicka)

            local stamAnchor = CombatBar.GetAnchorRelativeToScreen(ZO_PlayerAttributeStamina, c, scale, barYOffset)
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

function CombatBar.ApplyDeathStateOption()
    -- ZO_PreHookHandler(ZO_Death, 'OnShow', PlayerDeath)

    -- 登録時と同じ関数を指定して解除する(繰り返し呼ばれても重複登録されない)。
    DEATH_FRAGMENT:UnregisterCallback("StateChange", PlayerDeath)

    if SV.showDeath then
        DEATH_FRAGMENT:RegisterCallback("StateChange", PlayerDeath)
    end
end

function CombatBar.UpdateScale(s)
    local scale = s
    ACTION_BAR:SetScale(scale)
    CombatBar.RefreshMoverSize()
end

function CombatBar.InitializeScreenResizeHandler()
    local function OnScreenResize()
        local v, d = CombatBar:GetMovableVarsForUI()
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
        CombatBar.ReanchorMover()
    end

    EVENT_MANAGER:RegisterForEvent("CombatBar_ScreenResize", EVENT_SCREEN_RESIZED, OnScreenResize)
end
