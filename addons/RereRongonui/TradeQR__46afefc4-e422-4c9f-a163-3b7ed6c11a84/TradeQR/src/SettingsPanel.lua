-- "TradeQR" entry in the official gamepad Settings menu, with the on/off switches of the add-on.
--
-- Uses the official options panel, no settings library: a custom category (GAMEPAD_OPTIONS:RegisterCustomCategory,
-- the call the game makes for its own Add-Ons entry) opens the native panel on our own panel id.
-- Gamepad UI only (the one used on console): with the keyboard UI the chat commands do the same.
local SettingsPanel = ZO_InitializingObject:Subclass()

-- Far from the official panel ids, and unlikely to be picked by another add-on.
local PANEL_ID = 73190
local SETTING_ID_PRICES = 1
local SETTING_ID_QR_CODES = 2
local SETTING_ID_AUTO_SHOW = 3
local CATEGORY_ICON = "EsoUI/Art/Options/Gamepad/gp_options_addons.dds"
-- After the official entries (Add-Ons is the last one, account + 1).
local SORT_OFFSET_FROM_ACCOUNT = 2

function SettingsPanel:Initialize(savedVars, qrSwitch)
    self.savedVars = savedVars
    self.qrSwitch = qrSwitch
    self.isHeaderHooked = false
end

function SettingsPanel:Start()
    if not GAMEPAD_OPTIONS or not GAMEPAD_OPTIONS.RegisterCustomCategory then
        return
    end
    self:RegisterSettings()
    self:RegisterCategory()
end

function SettingsPanel:RegisterSettings()
    self.settings = {
        self:BuildSwitch({
            settingId = SETTING_ID_PRICES,
            text = GetString(TRADEQR_SETTINGS_PRICES),
            tooltipText = GetString(TRADEQR_SETTINGS_PRICES_TOOLTIP),
            isOnByDefault = true,
            isOn = function() return self.savedVars.isPricePanelEnabled end,
            setOn = function(isOn) self.savedVars.isPricePanelEnabled = isOn end,
        }),
        self:BuildSwitch({
            settingId = SETTING_ID_QR_CODES,
            text = GetString(TRADEQR_SETTINGS_QR_CODES),
            tooltipText = GetString(TRADEQR_SETTINGS_QR_CODES_TOOLTIP),
            isOnByDefault = false,
            isOn = function() return self.qrSwitch:IsOn() end,
            setOn = function(isOn) self.qrSwitch:SetOn(isOn) end,
            hasDependencies = true,
        }),
        self:BuildSwitch({
            settingId = SETTING_ID_AUTO_SHOW,
            text = GetString(TRADEQR_SETTINGS_AUTO_SHOW),
            tooltipText = GetString(TRADEQR_SETTINGS_AUTO_SHOW_TOOLTIP),
            isOnByDefault = true,
            isOn = function() return self.savedVars.isAutoShowEnabled end,
            setOn = function(isOn) self.savedVars.isAutoShowEnabled = isOn end,
            isEnabled = function() return self.qrSwitch:IsOn() end,
        }),
    }

    local dataBySettingId = {}
    for _, setting in ipairs(self.settings) do
        dataBySettingId[setting.settingId] = setting
    end
    ZO_SharedOptions.AddTableToPanel(PANEL_ID, { [SETTING_TYPE_CUSTOM] = dataBySettingId })
    -- The same tables describe the list order (only panel, system and settingId are read from here).
    GAMEPAD_SETTINGS_DATA[PANEL_ID] = self.settings
end

-- Data of an official checkbox row that reads and writes our saved variables.
function SettingsPanel:BuildSwitch(switch)
    return {
        controlType = OPTIONS_CHECKBOX,
        panel = PANEL_ID,
        system = SETTING_TYPE_CUSTOM,
        settingId = switch.settingId,
        text = switch.text,
        tooltipText = switch.tooltipText,
        gamepadHasEnabledDependencies = switch.hasDependencies,
        gamepadIsEnabledCallback = switch.isEnabled,
        GetSettingOverride = switch.isOn,
        -- The default toggle function also calls SetSetting with our made-up ids (even with a SetSettingOverride):
        -- it is replaced every time a row is set up.
        onInitializeFunction = function(control)
            ZO_CheckButton_SetToggleFunction(control:GetNamedChild("Checkbox"), function(_, isChecked)
                switch.setOn(isChecked)
                -- The row is repainted by the game only when one of its own settings changes.
                ZO_Options_UpdateOption(control)
            end)
        end,
        -- "Defaults" pressed on the main Settings list resets every panel of the game: ours is left alone.
        customResetToDefaultsFunction = function()
            if GAMEPAD_OPTIONS.currentCategory == PANEL_ID then
                switch.setOn(switch.isOnByDefault)
            end
        end,
    }
end

function SettingsPanel:RegisterCategory()
    local entryData = ZO_GamepadEntryData:New(GetString(TRADEQR_SETTINGS_TITLE), CATEGORY_ICON)
    entryData.sortOrder = ZO_GAMEPAD_OPTIONS_CATEGORY_SORT_ORDER[SETTING_PANEL_ACCOUNT] + SORT_OFFSET_FROM_ACCOUNT
    entryData:SetIconTintOnSelection(true)
    entryData.callback = function()
        self:Open()
    end
    GAMEPAD_OPTIONS:RegisterCustomCategory(entryData)
end

function SettingsPanel:Open()
    self:HookHeader()
    GAMEPAD_OPTIONS:SetCategory(PANEL_ID)
    SCENE_MANAGER:Push("gamepad_options_panel")
end

-- The official panel looks its title up by panel id and finds none for ours: it is set right after.
-- Hooked on the first opening, when the official scene surely exists and has its own callback already.
function SettingsPanel:HookHeader()
    if self.isHeaderHooked then
        return
    end
    self.isHeaderHooked = true
    GAMEPAD_OPTIONS_PANEL_SCENE:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING and GAMEPAD_OPTIONS.currentCategory == PANEL_ID then
            ZO_GamepadGenericHeader_RefreshData(GAMEPAD_OPTIONS.header, { titleText = GetString(TRADEQR_SETTINGS_TITLE) })
        end
    end)
end

TradeQR.SettingsPanel = SettingsPanel
