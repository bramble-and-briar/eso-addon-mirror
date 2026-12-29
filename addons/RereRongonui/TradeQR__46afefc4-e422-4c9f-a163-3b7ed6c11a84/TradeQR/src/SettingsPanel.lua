-- On/off switches of the add-on, in the "Add-Ons" entry of the main menu, next to the other add-ons.
--
-- That entry is not part of the game: LibHarvensAddonSettings (published for console as "LibVotans", same code and
-- same global name) creates it for the add-ons that use it. When the library is there, the switches are registered
-- with it; it is not required. Without it the same entry is created here and opens the official options panel
-- on our own panel id.
local SettingsPanel = ZO_InitializingObject:Subclass()

-- Far from the official panel ids, and unlikely to be picked by another add-on.
local PANEL_ID = 73190
local MENU_ENTRY_ID = "TradeQR"
local ADDONS_ICON = "EsoUI/Art/Options/Gamepad/gp_options_addons.dds"
local PANEL_ICON = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_collections.dds"

function SettingsPanel:Initialize(savedVars, qrSwitch)
    self.savedVars = savedVars
    self.qrSwitch = qrSwitch
    self.isHeaderHooked = false
end

function SettingsPanel:Start()
    local library = LibHarvensAddonSettings
    if library then
        self:RegisterWithLibrary(library)
    end
    -- On PC the library only covers the keyboard UI.
    local isMenuEntryMissing = not library or not IsConsoleUI()
    if isMenuEntryMissing and GAMEPAD_OPTIONS and MAIN_MENU_GAMEPAD then
        self:RegisterNativePanel()
        self:AddMainMenuEntry()
    end
end

function SettingsPanel:BuildSwitches()
    local function IsQROn()
        return self.qrSwitch:IsOn()
    end
    return {
        self:BuildSavedSwitch("isPricePanelEnabled", TRADEQR_SETTINGS_PRICES, TRADEQR_SETTINGS_PRICES_TOOLTIP),
        {
            text = GetString(TRADEQR_SETTINGS_QR_CODES),
            tooltipText = GetString(TRADEQR_SETTINGS_QR_CODES_TOOLTIP),
            isOnByDefault = false,
            isOn = IsQROn,
            setOn = function(isOn) self.qrSwitch:SetOn(isOn) end,
            hasDependencies = true,
        },
        self:BuildSavedSwitch("isAutoShowEnabled", TRADEQR_SETTINGS_AUTO_SHOW, TRADEQR_SETTINGS_AUTO_SHOW_TOOLTIP, IsQROn),
        self:BuildSavedSwitch("isMailCollectEnabled", TRADEQR_SETTINGS_MAIL, TRADEQR_SETTINGS_MAIL_TOOLTIP, IsQROn),
    }
end

-- A switch stored as it is in the saved variables; isEnabled (optional) tells when it can be changed.
function SettingsPanel:BuildSavedSwitch(savedKey, textId, tooltipId, isEnabled)
    return {
        text = GetString(textId),
        tooltipText = GetString(tooltipId),
        isOnByDefault = TradeQR.defaults[savedKey],
        isOn = function() return self.savedVars[savedKey] end,
        setOn = function(isOn) self.savedVars[savedKey] = isOn end,
        isEnabled = isEnabled,
    }
end

function SettingsPanel:RegisterWithLibrary(library)
    -- allowRefresh: a switch that depends on another one is updated at once.
    local panel = library:AddAddon(GetString(TRADEQR_SETTINGS_TITLE), { allowDefaults = true, allowRefresh = true })
    for _, switch in ipairs(self:BuildSwitches()) do
        panel:AddSetting({
            type = library.ST_CHECKBOX,
            label = switch.text,
            tooltip = switch.tooltipText,
            default = switch.isOnByDefault,
            getFunction = switch.isOn,
            setFunction = switch.setOn,
            disable = switch.isEnabled and function() return not switch.isEnabled() end,
        })
    end
end

function SettingsPanel:RegisterNativePanel()
    local rows = {}
    for settingId, switch in ipairs(self:BuildSwitches()) do
        rows[settingId] = self:BuildNativeRow(settingId, switch)
    end
    ZO_SharedOptions.AddTableToPanel(PANEL_ID, { [SETTING_TYPE_CUSTOM] = rows })
    -- The same tables describe the list order (only panel, system and settingId are read from here).
    GAMEPAD_SETTINGS_DATA[PANEL_ID] = rows
end

-- Data of an official checkbox row that reads and writes our saved variables.
function SettingsPanel:BuildNativeRow(settingId, switch)
    return {
        controlType = OPTIONS_CHECKBOX,
        panel = PANEL_ID,
        system = SETTING_TYPE_CUSTOM,
        settingId = settingId,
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

-- Same name, icon and place the library gives to its entry.
function SettingsPanel:AddMainMenuEntry()
    local entry = self:BuildMenuEntry({
        customTemplate = "ZO_GamepadMenuEntryTemplateWithArrow",
        name = GetString(SI_GAME_MENU_ADDONS),
        icon = ADDONS_ICON,
    })
    entry.subMenu = {
        self:BuildMenuEntry({
            name = GetString(TRADEQR_SETTINGS_TITLE),
            icon = PANEL_ICON,
            activatedCallback = function() self:Open() end,
        }),
    }
    entry.data.subMenu = { entry.subMenu[1].data }
    table.insert(ZO_MENU_ENTRIES, self:GetMenuPosition(), entry)
    MAIN_MENU_GAMEPAD:RefreshLists()
end

function SettingsPanel:BuildMenuEntry(data)
    local entry = ZO_GamepadEntryData:New(data.name, data.icon)
    entry:SetIconTintOnSelection(true)
    entry:SetIconDisabledTintOnSelection(true)
    entry.id = MENU_ENTRY_ID
    entry.data = data
    return entry
end

function SettingsPanel:GetMenuPosition()
    for position, entry in ipairs(ZO_MENU_ENTRIES) do
        if entry.id == ZO_MENU_MAIN_ENTRIES.ACTIVITY_FINDER then
            return position
        end
    end
    return #ZO_MENU_ENTRIES + 1
end

function SettingsPanel:Open()
    -- The official screen is normally set up by its category list, which is skipped here.
    GAMEPAD_OPTIONS:PerformDeferredInitialize()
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
