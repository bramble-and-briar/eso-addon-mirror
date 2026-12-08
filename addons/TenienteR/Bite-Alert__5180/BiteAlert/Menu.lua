-- Panel de opciones con LibAddonMenu-2.0 (dependencia opcional).
local L = BiteAlert.L


function BiteAlert.InitializeMenu()
    local lam = LibAddonMenu2
    if not lam then return end

    local sv = BiteAlert.sv
    local defaults = BiteAlert.defaults
    local panelId = BiteAlert.addonName .. "Options"
    local limitX, limitY = BiteAlert.GetOffsetLimits()
    local soundButtonName = BiteAlert.addonName .. "SoundButton"

    local panelData = {
        type = "panel",
        name = BiteAlert.addonName == "BiteAlertDev" and "Bite Alert (Dev)" or "Bite Alert",
        author = "Teniente.R",
        registerForRefresh = true,
        registerForDefaults = true,
    }
    local panel = lam:RegisterAddonPanel(panelId, panelData)

    local options = {
        {
            type = "header",
            name = L("MENU_SECTION_GENERAL"),
        },
        {
            type = "checkbox",
            name = L("MENU_ENABLED"),
            tooltip = L("MENU_ENABLED_TIP"),
            getFunc = function() return sv.enabled end,
            setFunc = function(value)
                sv.enabled = value
                if not value then BiteAlert.HideAlert() end
            end,
            default = defaults.enabled,
        },
        {
            type = "description",
            text = L("MENU_PREVIEW_INFO"),
        },
        {
            type = "checkbox",
            name = L("MENU_PREVIEW_ALERT"),
            tooltip = L("MENU_PREVIEW_ALERT_TIP"),
            getFunc = function() return BiteAlert.IsPreviewShown() end,
            setFunc = function(value) BiteAlert.SetPreviewShown(value) end,
        },
        {
            type = "checkbox",
            name = L("MENU_PREVIEW_REFERENCE"),
            tooltip = L("MENU_PREVIEW_REFERENCE_TIP"),
            getFunc = function() return BiteAlert.IsReferenceShown() end,
            setFunc = function(value) BiteAlert.SetReferenceShown(value) end,
        },
        {
            type = "header",
            name = L("MENU_SECTION_SOUND"),
        },
        {
            type = "description",
            text = L("MENU_SOUND_INFO"),
        },
        {
            type = "checkbox",
            name = L("MENU_SOUND"),
            tooltip = L("MENU_SOUND_TIP"),
            getFunc = function() return sv.soundEnabled end,
            setFunc = function(value) sv.soundEnabled = value end,
            default = defaults.soundEnabled,
        },
        {
            type = "button",
            reference = soundButtonName,
            name = L("MENU_SOUND_PLAY"),
            tooltip = L("MENU_SOUND_PLAY_TIP"),
            func = function() BiteAlert.PlayBiteSound() end,
        },
        {
            type = "header",
            name = L("MENU_SECTION_POSITION"),
        },
        {
            type = "slider",
            name = L("MENU_OFFSET_X"),
            tooltip = L("MENU_OFFSET_X_TIP"),
            min = -limitX,
            max = limitX,
            step = BiteAlert.OFFSET_STEP,
            getFunc = function() return sv.offsetX end,
            setFunc = function(value)
                sv.offsetX = value
                BiteAlert.ApplyLayout()
            end,
            default = defaults.offsetX,
        },
        {
            type = "slider",
            name = L("MENU_OFFSET_Y"),
            tooltip = L("MENU_OFFSET_Y_TIP"),
            min = -limitY,
            max = limitY,
            step = BiteAlert.OFFSET_STEP,
            getFunc = function() return sv.offsetY end,
            setFunc = function(value)
                sv.offsetY = value
                BiteAlert.ApplyLayout()
            end,
            default = defaults.offsetY,
        },
    }
    lam:RegisterOptionControls(panelId, options)

    -- LibAddonMenu alinea los botones a la derecha; este se centra en su fila
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(createdPanel)
        if createdPanel ~= panel then return end
        local buttonControl = _G[soundButtonName]
        if not buttonControl then return end
        buttonControl.button:ClearAnchors()
        buttonControl.button:SetAnchor(CENTER, buttonControl, CENTER, 0, 0)
    end)

    -- Las vistas previas son solo de sesión: se apagan al cerrar el panel
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(closedPanel)
        if closedPanel ~= panel then return end
        BiteAlert.SetPreviewShown(false)
        BiteAlert.SetReferenceShown(false)
    end)
end
