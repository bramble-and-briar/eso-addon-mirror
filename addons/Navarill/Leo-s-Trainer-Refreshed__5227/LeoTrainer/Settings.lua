LeoTrainer.craftNames = { "Blacksmith", "Clothing", "Woodworking", "Jewelry" }

LeoTrainer.SettingsMenu = ZO_Object:Subclass()
local LAM = LibAddonMenu2

function LeoTrainer.SettingsMenu:New(...)
    local object = ZO_Object.New(self)
    object:Initialize(...)
    return object
end

function LeoTrainer.SettingsMenu:Initialize()
end

function LeoTrainer.SettingsMenu:RefreshCharacters()
    local container = self.container or (LeoTrainerOptionsCharactersSection and LeoTrainerOptionsCharactersSection:GetNamedChild("Container"))
    if not container then return end

    for i, char in ipairs(LeoAltholic.GetCharacters()) do
        local control = container:GetNamedChild(i)
        if control then
            local charId = LeoTrainer.GetCharacterId(char)
            for _, craftId in pairs(LeoAltholic.craftResearch) do
                local stCheckbox = control:GetNamedChild("ST_" .. craftId)
                if stCheckbox then
                    ZO_CheckButton_SetCheckState(stCheckbox, LeoTrainer.isTrackingSkill(charId, craftId))
                end

                local fsCheckbox = control:GetNamedChild("FS_" .. craftId)
                if fsCheckbox then
                    ZO_CheckButton_SetCheckState(fsCheckbox, LeoTrainer.canFillSlotWithSkill(charId, craftId))
                end
            end
        end
    end
end

function LeoTrainer.SettingsMenu:SelectAll(craftSkill)
    for _, char in ipairs(LeoAltholic.GetCharacters()) do
        local charId = LeoTrainer.GetCharacterId(char)
        if charId then
            if craftSkill ~= nil then
                LeoTrainer.setTrackingSkill(charId, craftSkill, true)
                LeoTrainer.setFillSlotWithSkill(charId, craftSkill, true)
            else
                for _, skill in ipairs({ CRAFTING_TYPE_BLACKSMITHING, CRAFTING_TYPE_CLOTHIER, CRAFTING_TYPE_WOODWORKING, CRAFTING_TYPE_JEWELRYCRAFTING }) do
                    LeoTrainer.setTrackingSkill(charId, skill, true)
                    LeoTrainer.setFillSlotWithSkill(charId, skill, true)
                end
            end
        end
    end
    self:RefreshCharacters()
end

function LeoTrainer.SettingsMenu:DeselectAll(craftSkill)
    for _, char in ipairs(LeoAltholic.GetCharacters()) do
        local charId = LeoTrainer.GetCharacterId(char)
        if charId then
            if craftSkill ~= nil then
                LeoTrainer.setTrackingSkill(charId, craftSkill, false)
                LeoTrainer.setFillSlotWithSkill(charId, craftSkill, false)
            else
                for _, skill in ipairs({ CRAFTING_TYPE_BLACKSMITHING, CRAFTING_TYPE_CLOTHIER, CRAFTING_TYPE_WOODWORKING, CRAFTING_TYPE_JEWELRYCRAFTING }) do
                    LeoTrainer.setTrackingSkill(charId, skill, false)
                    LeoTrainer.setFillSlotWithSkill(charId, skill, false)
                end
            end
        end
    end
    self:RefreshCharacters()
end

local qualityChoices = {}
local qualityChoicesValues = {}
for quality = ITEM_FUNCTIONAL_QUALITY_MIN_VALUE, ITEM_FUNCTIONAL_QUALITY_MAX_VALUE do
    local qualityColor = GetItemQualityColor(quality)
    local qualityString = qualityColor:Colorize(GetString("SI_ITEMQUALITY", quality))
    table.insert(qualityChoicesValues, quality)
    table.insert(qualityChoices, qualityString)
end

function LeoTrainer.SettingsMenu:CreatePanel()
    local OptionsName = "LeoTrainerOptions"
    local panelData = {
        type = "panel",
        name = LeoTrainer.name,
        displayName = "|c39B027" .. LeoTrainer.displayName .. "|r",
        author = "LeandroSilva (updated by Navarill)",
        version = LeoTrainer.version,
        registerForRefresh = true,
        registerForDefaults = false,
        slashCommand = "/lto",
        website = "https://www.esoui.com/downloads/info5227-LeosTrainerRefreshed.html",
    }
    LAM:RegisterAddonPanel(OptionsName, panelData)

    local charNames = {
        "Anyone"
    }
    local charValues = {
        "Anyone"
    }
    for _, char in pairs(LeoAltholic.GetCharacters()) do
        local charId = LeoTrainer.GetCharacterId(char)
        if charId and char.bio and char.bio.name then
            table.insert(charNames, char.bio.name)
            table.insert(charValues, charId)
        end
    end
    local researchMaxQualities = {
        {
            type = "description",
            text = "Maximum Quality"
        }
    }
    local deconstructMaxQualities = {
        {
            type = "description",
            text = "Maximum Quality"
        }
    }
    for _, craftSkill in ipairs({ CRAFTING_TYPE_BLACKSMITHING, CRAFTING_TYPE_CLOTHIER, CRAFTING_TYPE_WOODWORKING, CRAFTING_TYPE_JEWELRYCRAFTING, CRAFTING_TYPE_ENCHANTING }) do
        if craftSkill ~= CRAFTING_TYPE_ENCHANTING then
            table.insert(researchMaxQualities, {
                type = "dropdown",
                width = "half",
                choices = qualityChoices,
                choicesValues = qualityChoicesValues,
                name = zo_strformat(SI_ABILITY_NAME, ZO_GetCraftingSkillName(craftSkill)),
                getFunc = function() return LeoTrainer.settings.research.maxQuality[craftSkill] end,
                setFunc = function(value) LeoTrainer.settings.research.maxQuality[craftSkill] = value end,
                default = LeoTrainer.settingsDefaults.research.maxQuality[craftSkill],
                disabled = function() return not LeoTrainer.settings.research.auto end,
            })
        end
        table.insert(deconstructMaxQualities, {
            type = "dropdown",
            width = "half",
            choices = qualityChoices,
            choicesValues = qualityChoicesValues,
            name = zo_strformat(SI_ABILITY_NAME, ZO_GetCraftingSkillName(craftSkill)),
            getFunc = function() return LeoTrainer.settings.deconstruct.maxQuality[craftSkill] end,
            setFunc = function(value) LeoTrainer.settings.deconstruct.maxQuality[craftSkill] = value end,
            default = LeoTrainer.settingsDefaults.deconstruct.maxQuality[craftSkill],
            disabled = function() return not LeoTrainer.settings.deconstruct.auto end,
        })
    end

    local optionsData = {
        {
            type = "header",
            name = "|c3f7fff" .. GetString(SI_GAMEPAD_OPTIONS_MENU) .. "|r"
        },
        {
            type = "checkbox",
            name = zo_strformat(GetString(SI_GAMEPAD_ALCHEMY_USE_REAGENT), GetString(SI_ITEMTRAITTYPE25)),
            default = false,
            getFunc = function() return LeoTrainer.data.trainNirnhoned end,
            setFunc = function(value) LeoTrainer.data.trainNirnhoned = value end,
        },
        {
            type = "checkbox",
            name = "Silent mode. No message displayed on chat.",
            default = false,
            getFunc = function() return LeoTrainer.data.silent end,
            setFunc = function(value) LeoTrainer.data.silent = value end,
        },
        {
            type = "checkbox",
            name = "Auto-exit station when finished",
            tooltip = "Automatically close the crafting station after LeoTrainer finishes its queued research, deconstruction, or crafting.",
            default = false,
            getFunc = function() return LeoTrainer.settings.autoExit end,
            setFunc = function(value) LeoTrainer.settings.autoExit = value end,
        },
        {
            type = "checkbox",
            name = "Account-wide settings",
            tooltip = "Share settings across all characters on this server. Disable to use per-character settings.",
            default = true,
            requiresReload = true,
            getFunc = function() return LeoTrainer.settingsControl.accountWide end,
            setFunc = function(value)
                LeoTrainer.settingsControl.accountWide = value
                LeoTrainer.InitSavedVars()
            end,
        },
        {
            type = "submenu",
            name = GetString(SI_SMITHING_TAB_RESEARCH),
            controls = {
                    {
                    type = "description",
                    text = "Auto research works automatically with items crafted by LeoTrainer (no FCOItemSaver required). If FCOItemSaver is installed, items marked with its research icon are also included."
                }, {
                    type = "checkbox",
                    name = "Research automatically when in station",
                    default = false,
                    getFunc = function() return LeoTrainer.settings.research.auto end,
                    setFunc = function(value) LeoTrainer.settings.research.auto = value end,
                }, {
                    type = "checkbox",
                    name = "List items in the chat",
                    default = true,
                    getFunc = function() return LeoTrainer.settings.research.listInChat end,
                    setFunc = function(value) LeoTrainer.settings.research.listInChat = value end,
                }, {
                    type = "checkbox",
                    name = "Allow crafted items",
                    default = true,
                    getFunc = function() return LeoTrainer.settings.research.allowCrafted end,
                    setFunc = function(value) LeoTrainer.settings.research.allowCrafted = value end,
                    disabled = function() return not LeoTrainer.settings.research.auto end,
                }, {
                    type = "checkbox",
                    name = "Allow set items",
                    default = false,
                    getFunc = function() return LeoTrainer.settings.research.allowSets end,
                    setFunc = function(value) LeoTrainer.settings.research.allowSets = value end,
                    disabled = function() return not LeoTrainer.settings.research.auto end,
                },
                unpack(researchMaxQualities)
            }
        }, {
            type = "submenu",
            name = GetString(SI_CRAFTING_PERFORM_FREE_CRAFT),
            controls = {
                {
                    type = "checkbox",
                    name = "Craft automatically when in station",
                    default = false,
                    getFunc = function() return LeoTrainer.settings.craft.auto end,
                    setFunc = function(value) LeoTrainer.settings.craft.auto = value end,
                }
            }
        }, {
            type = "submenu",
            name = GetString(SI_SMITHING_TAB_DECONSTRUCTION),
            controls = {
                {
                    type = "description",
                    text = "Requires FCOItemSaver. Auto-deconstruct only processes items marked with FCOItemSaver's deconstruction or intricate icons, skips reserved research items, and stops automatically once a crafting skill reaches level 50."
                }, {
                    type = "checkbox",
                    name = "Deconstruct automatically when in station",
                    default = false,
                    getFunc = function() return LeoTrainer.settings.deconstruct.auto end,
                    setFunc = function(value) LeoTrainer.settings.deconstruct.auto = value end,
                    disabled = function() return not FCOIS end,
                }, {
                    type = "checkbox",
                    name = "List items in the chat",
                    default = true,
                    getFunc = function() return LeoTrainer.settings.deconstruct.listInChat end,
                    setFunc = function(value) LeoTrainer.settings.deconstruct.listInChat = value end,
                }, {
                    type = "checkbox",
                    name = "Allow items in Bank",
                    tooltip = "On: will scan backpack and bank. Off: Only backpack",
                    default = true,
                    getFunc = function() return LeoTrainer.settings.deconstruct.allowBank end,
                    setFunc = function(value) LeoTrainer.settings.deconstruct.allowBank = value end,
                }, {
                    type = "checkbox",
                    name = "Allow set items",
                    default = false,
                    getFunc = function() return LeoTrainer.settings.deconstruct.allowSets end,
                    setFunc = function(value) LeoTrainer.settings.deconstruct.allowSets = value end,
                },
                unpack(deconstructMaxQualities)
            }
        }, {
            type = "submenu",
            name = GetString(SI_INTERACT_OPTION_BANK),
            controls = {
                {
                    type = "checkbox",
                    name = "Deposit crafted items automatically",
                    default = false,
                    getFunc = function() return LeoTrainer.settings.bank.autoDeposit end,
                    setFunc = function(value) LeoTrainer.settings.bank.autoDeposit = value end,
                }
            }
        }, {
            type = "header",
            name = "|c3f7fffCharacters|r"
        }, {
            type = "dropdown",
            name = "Preferred Trainer",
            tooltip = "This character will be selected as the default trainer if they know the trait.",
            choices = charNames,
            choicesValues = charValues,
            default = LeoTrainer.settingsDefaults.defaultTrainer,
            getFunc = function() return LeoTrainer.settings.defaultTrainer end,
            setFunc = function(value) LeoTrainer.settings.defaultTrainer = value end
        }, {
            type = "description",
            text = "Check 'Allow training' for all participating characters (Trainer and Trainees). Check 'Fill empty slots' only on Trainee characters whose open research slots you want to fill."
        }, {
            type = "button",
            name = "Select all",
            func = function() self:SelectAll() end,
            width = "half",
        }, {
            type = "button",
            name = "Deselect all",
            func = function() self:DeselectAll() end,
            width = "half",
        }, {
            type = "custom",
            reference = OptionsName .. "Characters"
        }
    }
    LAM:RegisterOptionControls(OptionsName, optionsData)
end

function LeoTrainer.SettingsMenu:AddCharacters()
    if LeoTrainerOptionsCharactersSection then return end
    local control = CreateControlFromVirtual("$(parent)", LeoTrainerOptionsCharacters, "LeoTrainer_SettingsCharacters", "Section")
    self.container = control:GetNamedChild("Container")
    local last
    for i, char in ipairs(LeoAltholic.GetCharacters()) do
        local charId = LeoTrainer.GetCharacterId(char)
        if charId and char.bio and char.bio.name then
            last = self:AddCharacter(i, char, last)
        end
    end
end

function LeoTrainer.SettingsMenu_OnMouseEnter(control, tooltip)
    InitializeTooltip(InformationTooltip, control, BOTTOMLEFT, 0, -2, TOPLEFT)
    SetTooltipText(InformationTooltip, tooltip)
end

local function Toggle(checkbox, checked)
    local control = checkbox:GetParent()
    LeoTrainer.setTrackingSkill(control.data.charId, checkbox.data.craftId, checked)
end

local function ToggleFill(checkbox, checked)
    local control = checkbox:GetParent()
    LeoTrainer.setFillSlotWithSkill(control.data.charId, checkbox.data.craftId, checked)
end

function LeoTrainer.SettingsMenu:AddCharacter(id, char, last)
    local charId = LeoTrainer.GetCharacterId(char)
    local control = CreateControlFromVirtual("$(parent)", self.container, "LeoTrainer_SettingsCharacter", id)
    if last then
        control:SetAnchor(TOPLEFT, last, BOTTOMLEFT, 0, 0)
        control:SetAnchor(BOTTOMRIGHT, last, BOTTOMRIGHT, 0, 30)
    else
        control:SetAnchor(TOPLEFT, self.container, TOPLEFT, 0, 30)
        control:SetAnchor(BOTTOMRIGHT, self.container, TOPRIGHT, 0, 60)
    end
    control.data = control.data or {}
    control.data.charId = charId
    control.label = control:GetNamedChild("Name")
    control.label:SetText(char.bio.name)
    control.label:SetColor(ZO_SELECTED_TEXT:UnpackRGBA())
    for _, craftId in pairs(LeoAltholic.craftResearch) do
        local checkbox = control:GetNamedChild("ST_" .. craftId)
        checkbox.data = checkbox.data or {}
        checkbox.data.craftId = craftId
        checkbox.data.tooltipText = nil
        ZO_CheckButton_SetCheckState(checkbox, LeoTrainer.isTrackingSkill(charId, craftId))
        ZO_CheckButton_SetToggleFunction(checkbox, Toggle)

        checkbox = control:GetNamedChild("FS_" .. craftId)
        checkbox.data = checkbox.data or {}
        checkbox.data.craftId = craftId
        checkbox.data.tooltipText = nil
        ZO_CheckButton_SetCheckState(checkbox, LeoTrainer.canFillSlotWithSkill(charId, craftId))
        ZO_CheckButton_SetToggleFunction(checkbox, ToggleFill)
    end
    return control
end

function LeoTrainer.SettingsMenu:ClearCharacter(id)
    if self.container then
        local control = self.container:GetNamedChild(id)
        if control then
            control:SetHidden(true)
        end
    end
end

function LeoTrainer.SettingsMenu:OnSettingsControlsCreated(panel)
    if panel:GetName() == "LeoTrainerOptions" then
        self:AddCharacters()
    end
end

function LeoTrainer.SettingsMenu:IsCreated()
    return self.container ~= nil
end