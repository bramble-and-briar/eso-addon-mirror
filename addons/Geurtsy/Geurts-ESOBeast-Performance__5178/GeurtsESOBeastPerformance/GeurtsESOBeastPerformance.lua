local ADDON_NAME = "GeurtsESOBeastPerformance"
local descriptions = GeurtsESOBeastPerformanceDescriptions
GeurtsESOBeastPerformanceDescriptions = nil

local function FormatValues(data, values, isGamepad)
    if type(values) == "string" then
        return values
    end

    local valid = data.valid
    if type(valid) == "function" then
        valid = valid()
    end

    local explanationsByValue = {}
    for constant, explanation in pairs(values) do
        local value = _G[constant]
        if value ~= nil then
            explanationsByValue[value] = explanation
        end
    end

    local lines = {}
    for index, value in ipairs(valid or {}) do
        local label = tostring(value)
        if isGamepad and data.gamepadValidStringOverrides then
            label = GetString(data.gamepadValidStringOverrides[index])
        elseif data.valueStringPrefix then
            label = GetString(data.valueStringPrefix, value)
        end

        local explanation = explanationsByValue[value]
        lines[#lines + 1] = explanation and (label .. " - " .. explanation) or label
    end

    if #lines == 0 then
        return "Available choices depend on your hardware and current video settings."
    end
    return table.concat(lines, "\n")
end

local function FormatTooltip(data, entry, isGamepad)
    return entry.description,
        "Performance Details\n" .. entry.performance,
        "Possible Values\n" .. FormatValues(data, entry.values, isGamepad)
end

local function InstallKeyboardTooltips(entriesBySystem)
    local function AddLine(tooltip, text, font, red, green, blue, width)
        tooltip:AddLine(text, font, red, green, blue, TOPLEFT, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_LEFT, true, width)
    end

    ZO_PreHook("ZO_Options_OnMouseEnter", function(control)
        local data = control.data
        if not data or data.panel ~= SETTING_PANEL_VIDEO then
            return
        end

        local entries = entriesBySystem[data.system]
        local entry = entries and entries[data.settingId]
        if not entry then
            return
        end

        local description, performance, values = FormatTooltip(data, entry, false)
        local tooltip = InformationTooltip
        local width = math.min(420, GuiRoot:GetWidth() * 0.48)
        InitializeTooltip(tooltip, control, BOTTOMLEFT, 0, -2, TOPLEFT)
        AddLine(tooltip, description, "ZoFontGame", 1, 1, 1, width)
        ZO_Tooltip_AddDivider(tooltip)
        AddLine(tooltip, performance, "ZoFontGameBold", 0.48, 1, 0.56, width)
        ZO_Tooltip_AddDivider(tooltip)
        AddLine(tooltip, values, "ZoFontGame", 1, 1, 1, width)
        return true
    end)
end

local function InstallGamepadTooltips(panelData, entriesBySystem)
    local bodyStyle = {
        fontFace = "$(GAMEPAD_MEDIUM_FONT)",
        fontSize = "$(GP_27)",
        fontColor = ZO_ColorDef:New(1, 1, 1),
    }
    local performanceStyle = {
        fontFace = "$(GAMEPAD_BOLD_FONT)",
        fontSize = "$(GP_27)",
        fontColor = ZO_ColorDef:New(0.48, 1, 0.56),
    }
    local dividerStyle = { width = 270, height = 4 }
    local dividerTexture = "EsoUI/Art/Miscellaneous/horizontalDivider.dds"

    function ZO_Tooltip:LayoutGeurtsESOBeastPerformance(data, entry)
        local description, performance, values = FormatTooltip(data, entry, true)
        local section = self:AcquireSection(self:GetStyle("bodySection"))
        section:AddLine(description, bodyStyle)
        section:AddTexture(dividerTexture, dividerStyle)
        section:AddLine(performance, performanceStyle)
        section:AddTexture(dividerTexture, dividerStyle)
        section:AddLine(values, bodyStyle)
        if data.mustRestartToApply then
            section:AddLine(GetString(SI_OPTIONS_RESTART_WARNING), bodyStyle)
        elseif data.mustPushApply then
            section:AddLine(GetString(SI_OPTIONS_APPLY_WARNING), bodyStyle)
        end
        self:AddSection(section)
    end

    for system, entries in pairs(entriesBySystem) do
        for settingId, entry in pairs(entries) do
            local data = panelData[system][settingId]
            if not data.gamepadCustomTooltipFunction then
                data.gamepadCustomTooltipFunction = function(tooltipType)
                    GAMEPAD_TOOLTIPS:LayoutGeurtsESOBeastPerformance(tooltipType, data, entry)
                end
            end
        end
    end
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    local panelData = ZO_SharedOptions_SettingsData and ZO_SharedOptions_SettingsData[SETTING_PANEL_VIDEO]
    if not panelData then
        return
    end

    -- IDs are only unique within their settings system.
    local systemByPrefix = {
        GRAPHICS_SETTING_ = SETTING_TYPE_GRAPHICS,
        UI_SETTING_ = SETTING_TYPE_UI,
        OPTIONS_CUSTOM_SETTING_ = SETTING_TYPE_CUSTOM,
    }
    local entriesBySystem = {}
    for prefix, system in pairs(systemByPrefix) do
        local entries = {}
        local settings = panelData[system]
        if settings then
            for constant, entry in pairs(descriptions) do
                if constant:sub(1, #prefix) == prefix then
                    local settingId = _G[constant]
                    if settings[settingId] then
                        entries[settingId] = entry
                    end
                end
            end
        end
        entriesBySystem[system] = entries
    end

    if ZO_Options_OnMouseEnter and InformationTooltip then
        InstallKeyboardTooltips(entriesBySystem)
    end
    if ZO_Tooltip and GAMEPAD_TOOLTIPS then
        InstallGamepadTooltips(panelData, entriesBySystem)
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
