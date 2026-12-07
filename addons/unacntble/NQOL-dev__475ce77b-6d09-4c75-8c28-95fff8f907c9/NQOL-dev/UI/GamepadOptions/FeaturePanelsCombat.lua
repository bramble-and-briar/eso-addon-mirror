NQOL = NQOL or {}
local GamepadOptions = NQOL.GamepadOptions

local PanelIds = GamepadOptions.PanelIds
local ULTIMATE_COUNTDOWN_FRONT_PANEL_ID = PanelIds.ULTIMATE_COUNTDOWN_FRONT
local ULTIMATE_COUNTDOWN_BACK_PANEL_ID = PanelIds.ULTIMATE_COUNTDOWN_BACK
local COMBAT_MISCELLANEOUS_PANEL_ID = PanelIds.COMBAT_MISCELLANEOUS
local TRIAL_TIMER_PANEL_ID = PanelIds.TRIAL_TIMER

local function BuildUltimateCountdownEnabledOption(panelId, settingId, countdownKey)
    local ultimateCountdown = NQOL.Features.UltimateCountdown
    return GamepadOptions.BuildCheckboxOption(panelId, settingId, ultimateCountdown.GetEnabledLabel(), ultimateCountdown.GetEnabledTooltip(countdownKey), function()
        return ultimateCountdown.GetEnabled(countdownKey)
    end, function(value)
        ultimateCountdown.SetEnabled(countdownKey, value)
    end, nil, function()
        return ultimateCountdown.GetEnabledDefault(countdownKey)
    end)
end

local function BuildUltimateCountdownSecondsOption(panelId, settingId, countdownKey)
    local ultimateCountdown = NQOL.Features.UltimateCountdown
    return GamepadOptions.BuildSliderOption(panelId, settingId, ultimateCountdown.GetSecondsLabel(), ultimateCountdown.GetSecondsTooltip(), ultimateCountdown.GetSecondsMin(), ultimateCountdown.GetSecondsMax(), NQOL.L("common.seconds_format"), function()
        return ultimateCountdown.GetSeconds(countdownKey)
    end, function(value)
        ultimateCountdown.SetSeconds(countdownKey, value)
    end, 1)
end


local function BuildUltimateCountdownHorizontalPositionOption(panelId, settingId, countdownKey)
    local ultimateCountdown = NQOL.Features.UltimateCountdown
    return GamepadOptions.BuildPositionSliderOption(panelId, settingId, ultimateCountdown.GetHorizontalPositionLabel(), ultimateCountdown.GetHorizontalPositionTooltip(countdownKey), 0, 100, "%.0f", function()
        return ultimateCountdown.GetHorizontalPosition(countdownKey)
    end, function(value)
        ultimateCountdown.SetHorizontalPosition(countdownKey, value)
    end)
end

local function BuildUltimateCountdownVerticalPositionOption(panelId, settingId, countdownKey)
    local ultimateCountdown = NQOL.Features.UltimateCountdown
    return GamepadOptions.BuildPositionSliderOption(panelId, settingId, ultimateCountdown.GetVerticalPositionLabel(), ultimateCountdown.GetVerticalPositionTooltip(countdownKey), 0, 100, "%.0f", function()
        return ultimateCountdown.GetVerticalPosition(countdownKey)
    end, function(value)
        ultimateCountdown.SetVerticalPosition(countdownKey, value)
    end)
end

local function BuildUltimateCountdownFontOption(panelId, settingId, countdownKey)
    local ultimateCountdown = NQOL.Features.UltimateCountdown
    return GamepadOptions.BuildFiniteListOption(panelId, settingId, ultimateCountdown.GetFontLabel(), ultimateCountdown.GetFontTooltip(), ultimateCountdown.GetFontChoices(), ultimateCountdown.GetFontChoiceNames(), function()
        return ultimateCountdown.GetFont(countdownKey)
    end, function(value)
        ultimateCountdown.SetFont(countdownKey, value)
    end)
end

local function BuildUltimateCountdownFontSizeOption(panelId, settingId, countdownKey)
    local ultimateCountdown = NQOL.Features.UltimateCountdown
    return GamepadOptions.BuildValueStepSliderOption(panelId, settingId, ultimateCountdown.GetFontSizeLabel(), ultimateCountdown.GetFontSizeTooltip(), ultimateCountdown.GetFontSizeMin(), ultimateCountdown.GetFontSizeMax(), "%.0f", function()
        return ultimateCountdown.GetFontSize(countdownKey)
    end, function(value)
        ultimateCountdown.SetFontSize(countdownKey, value)
    end, 1)
end

local function BuildUltimateCountdownColorOption(panelId, settingId, countdownKey)
    local ultimateCountdown = NQOL.Features.UltimateCountdown
    return GamepadOptions.BuildColorOption(panelId, settingId, ultimateCountdown.GetColorLabel(), ultimateCountdown.GetColorTooltip(), function()
        return ultimateCountdown.GetColor(countdownKey)
    end, function(red, green, blue, alpha)
        ultimateCountdown.SetColor(countdownKey, red, green, blue, alpha)
    end)
end

local function BuildUltimateCountdownBackgroundOpacityOption(panelId, settingId, countdownKey)
    local ultimateCountdown = NQOL.Features.UltimateCountdown
    return GamepadOptions.BuildSliderOption(panelId, settingId, ultimateCountdown.GetBackgroundOpacityLabel(), ultimateCountdown.GetBackgroundOpacityTooltip(), ultimateCountdown.GetBackgroundOpacityMin(), ultimateCountdown.GetBackgroundOpacityMax(), "%.0f", function()
        return ultimateCountdown.GetBackgroundOpacity(countdownKey)
    end, function(value)
        ultimateCountdown.SetBackgroundOpacity(countdownKey, value)
    end, 1)
end

local function BuildUltimateCountdownBackgroundColorOption(panelId, settingId, countdownKey)
    local ultimateCountdown = NQOL.Features.UltimateCountdown
    return GamepadOptions.BuildColorOption(panelId, settingId, ultimateCountdown.GetBackgroundColorLabel(), ultimateCountdown.GetBackgroundColorTooltip(), function()
        return ultimateCountdown.GetBackgroundColor(countdownKey)
    end, function(red, green, blue, alpha)
        ultimateCountdown.SetBackgroundColor(countdownKey, red, green, blue, alpha)
    end)
end

local function BuildUltimateCountdownShapeOption(panelId, settingId, countdownKey)
    local ultimateCountdown = NQOL.Features.UltimateCountdown
    return GamepadOptions.BuildFiniteListOption(panelId, settingId, ultimateCountdown.GetShapeLabel(), ultimateCountdown.GetShapeTooltip(), ultimateCountdown.GetShapeChoices(), ultimateCountdown.GetShapeChoiceNames(), function()
        return ultimateCountdown.GetShape(countdownKey)
    end, function(value)
        ultimateCountdown.SetShape(countdownKey, value)
    end, function()
        return ultimateCountdown.GetShapeDefault(countdownKey)
    end)
end

local function BuildUltimateCountdownOptionsData(panelId, countdownKey)
    return {
        BuildUltimateCountdownEnabledOption(panelId, 1, countdownKey),
        BuildUltimateCountdownSecondsOption(panelId, 2, countdownKey),
        GamepadOptions.WithHeader(BuildUltimateCountdownHorizontalPositionOption(panelId, 4, countdownKey), NQOL.L("ui.headers.position_and_appearance_346f660")),
        BuildUltimateCountdownVerticalPositionOption(panelId, 5, countdownKey),
        BuildUltimateCountdownFontOption(panelId, 6, countdownKey),
        BuildUltimateCountdownFontSizeOption(panelId, 7, countdownKey),
        BuildUltimateCountdownColorOption(panelId, 8, countdownKey),
        BuildUltimateCountdownBackgroundOpacityOption(panelId, 9, countdownKey),
        BuildUltimateCountdownBackgroundColorOption(panelId, 10, countdownKey),
        BuildUltimateCountdownShapeOption(panelId, 11, countdownKey),
    }
end

function GamepadOptions.BuildUltimateCountdownFrontOptionsData()
    return BuildUltimateCountdownOptionsData(ULTIMATE_COUNTDOWN_FRONT_PANEL_ID, NQOL.Features.UltimateCountdown.GetFrontBarKey())
end

function GamepadOptions.BuildTrialTimerOptionsData()
    local timer = NQOL.Features.TrialTimer
    return {
        GamepadOptions.BuildCheckboxOption(TRIAL_TIMER_PANEL_ID, 1, timer.GetEnabledLabel(), timer.GetEnabledTooltip(), timer.GetEnabled, timer.SetEnabled, nil, timer.GetEnabledDefault),
        GamepadOptions.WithHeader(GamepadOptions.BuildCheckboxOption(TRIAL_TIMER_PANEL_ID, 3, timer.GetShowElapsedTimeLabel(), timer.GetShowElapsedTimeTooltip(), timer.GetShowElapsedTime, timer.SetShowElapsedTime), NQOL.L("features.trial_timer.components_header")),
        GamepadOptions.BuildCheckboxOption(TRIAL_TIMER_PANEL_ID, 4, timer.GetShowVitalityLabel(), timer.GetShowVitalityTooltip(), timer.GetShowVitality, timer.SetShowVitality),
        GamepadOptions.BuildCheckboxOption(TRIAL_TIMER_PANEL_ID, 5, timer.GetShowLiveScoreLabel(), timer.GetShowLiveScoreTooltip(), timer.GetShowLiveScore, timer.SetShowLiveScore),
        GamepadOptions.BuildCheckboxOption(TRIAL_TIMER_PANEL_ID, 6, timer.GetShowBestScoreLabel(), timer.GetShowBestScoreTooltip(), timer.GetShowBestScore, timer.SetShowBestScore),
        GamepadOptions.WithHeader(GamepadOptions.BuildPositionSliderOption(TRIAL_TIMER_PANEL_ID, 7, timer.GetHorizontalPositionLabel(), timer.GetHorizontalPositionTooltip(), 0, 100, "%.0f", timer.GetHorizontalPosition, timer.SetHorizontalPosition), NQOL.L("ui.headers.position_and_appearance_346f660")),
        GamepadOptions.BuildPositionSliderOption(TRIAL_TIMER_PANEL_ID, 8, timer.GetVerticalPositionLabel(), timer.GetVerticalPositionTooltip(), 0, 100, "%.0f", timer.GetVerticalPosition, timer.SetVerticalPosition),
        GamepadOptions.BuildFiniteListOption(TRIAL_TIMER_PANEL_ID, 9, timer.GetFontLabel(), timer.GetFontTooltip(), timer.GetFontChoices(), timer.GetFontChoiceNames(), timer.GetFont, timer.SetFont),
        GamepadOptions.BuildValueStepSliderOption(TRIAL_TIMER_PANEL_ID, 10, timer.GetFontSizeLabel(), timer.GetFontSizeTooltip(), timer.GetFontSizeMin(), timer.GetFontSizeMax(), "%.0f", timer.GetFontSize, timer.SetFontSize, 1),
        GamepadOptions.BuildColorOption(TRIAL_TIMER_PANEL_ID, 11, timer.GetColorLabel(), timer.GetColorTooltip(), timer.GetColor, timer.SetColor),
        GamepadOptions.BuildColorOption(TRIAL_TIMER_PANEL_ID, 12, timer.GetBackgroundColorLabel(), timer.GetBackgroundColorTooltip(), timer.GetBackgroundColor, timer.SetBackgroundColor),
        GamepadOptions.BuildSliderOption(TRIAL_TIMER_PANEL_ID, 13, timer.GetBackgroundOpacityLabel(), timer.GetBackgroundOpacityTooltip(), timer.GetBackgroundOpacityMin(), timer.GetBackgroundOpacityMax(), "%.0f", timer.GetBackgroundOpacity, timer.SetBackgroundOpacity, 1),
    }
end

function GamepadOptions.BuildCombatMiscellaneousOptionsData()
    local miscellaneous = NQOL.Features.CombatMiscellaneous
    local option = GamepadOptions.BuildCheckboxOption(
        COMBAT_MISCELLANEOUS_PANEL_ID,
        1,
        miscellaneous.GetLCCrutchMirrorsRotateLabel(),
        miscellaneous.GetLCCrutchMirrorsRotateTooltip(),
        miscellaneous.GetLCCrutchMirrorsRotate,
        miscellaneous.SetLCCrutchMirrorsRotate,
        miscellaneous.IsCrutchAlertsAvailable,
        miscellaneous.GetLCCrutchMirrorsRotateDefault
    )
    option.gamepadIsEnabledCallback = miscellaneous.IsCrutchAlertsAvailable

    return {
        option,
    }
end

function GamepadOptions.BuildUltimateCountdownBackOptionsData()
    return BuildUltimateCountdownOptionsData(ULTIMATE_COUNTDOWN_BACK_PANEL_ID, NQOL.Features.UltimateCountdown.GetBackBarKey())
end

local function BuildReadyAlertOptionsData(panelId, key)
    local alerts = NQOL.Features.ReadyAlerts

    local function Get(field)
        return function() return alerts.GetAppearance(key)[field] end
    end

    local function Set(field)
        return function(value) alerts.SetAppearance(key, field, value) end
    end

    local function BuildSlider(id, field, label, tooltip, format, isPosition)
        local range = alerts.AppearanceLimits[field]
        local default = alerts.GetAppearanceDefault(key, field)
        if isPosition then
            return GamepadOptions.BuildPositionSliderOption(panelId, id, label, tooltip, range[1], range[2],
                format, Get(field), Set(field), nil, default)
        end
        return GamepadOptions.BuildValueStepSliderOption(panelId, id, label, tooltip, range[1], range[2],
            format, Get(field), Set(field), range.step, nil, default)
    end

    local function BuildColor(id, field, label, tooltip)
        return GamepadOptions.BuildColorOption(panelId, id, label, tooltip, function()
            local color = alerts.GetAppearance(key)[field]
            return color.r, color.g, color.b, color.a
        end, function(red, green, blue, alpha)
            alerts.SetAppearanceColor(key, field, red, green, blue, alpha)
        end)
    end

    local options = {
        GamepadOptions.BuildCheckboxOption(panelId, 1, NQOL.L("features.ready_alerts.enable"), alerts.GetTooltip(key),
            function() return alerts.GetEnabled(key) end,
            function(value) alerts.SetEnabled(key, value) end, nil, false),
        GamepadOptions.BuildFiniteListOption(panelId, 2, NQOL.L("features.ready_alerts.alert_type"), NQOL.L("features.ready_alerts.alert_type_tooltip"),
            { "screen", "sound", "screenSound" }, {
                NQOL.L("features.ready_alerts.type_screen"),
                NQOL.L("features.ready_alerts.type_sound"),
                NQOL.L("features.ready_alerts.type_screen_sound"),
            }, function() return alerts.GetAlertType(key) end,
            function(value) alerts.SetAlertType(key, value) end, alerts.GetAlertTypeDefault(key)),
        GamepadOptions.BuildFiniteListOption(panelId, 3, NQOL.L("features.ready_alerts.sound"), NQOL.L("features.ready_alerts.sound_tooltip"),
            NQOL.Util.GetAlertSoundChoices(), NQOL.Util.GetAlertSoundChoiceNames(),
            function() return alerts.GetSound(key) end, function(value)
                if alerts.SetSound(key, value) then NQOL.Util.PlayAlertSound(value) end
            end, alerts.GetSoundDefault(key)),
        GamepadOptions.BuildCheckboxOption(panelId, 19, NQOL.L("features.ready_alerts.repeat_sound_alert"), NQOL.L("features.ready_alerts.repeat_sound_alert_tooltip"),
            function() return alerts.GetRepeatSoundAlert(key) end,
            function(value) alerts.SetRepeatSoundAlert(key, value) end, nil, false),
        GamepadOptions.BuildCheckboxOption(panelId, 4, NQOL.L("features.ready_alerts.combat_only"), NQOL.L("features.ready_alerts.combat_only_tooltip"),
            function() return alerts.GetCombatOnly(key) end,
            function(value) alerts.SetCombatOnly(key, value) end, nil, alerts.GetCombatOnlyDefault(key)),
        GamepadOptions.WithHeader(BuildSlider(7, "horizontalPosition", NQOL.L("features.trial_timer.horizontal_position_label"),
            NQOL.L("features.ready_alerts.horizontal_position_tooltip"), "%.0f", true),
            NQOL.L("ui.headers.position_and_appearance_346f660")),
        BuildSlider(8, "verticalPosition", NQOL.L("features.trial_timer.vertical_position_label"),
            NQOL.L("features.ready_alerts.vertical_position_tooltip"), "%.0f", true),
        GamepadOptions.BuildFiniteListOption(panelId, 9, NQOL.L("features.trial_timer.font_label"), NQOL.L("features.ready_alerts.font_tooltip"),
            NQOL.Util.GetFontChoices(), NQOL.Util.GetFontChoiceNames(), Get("font"), Set("font"), NQOL.Util.GetDefaultFont()),
        BuildSlider(10, "fontSize", NQOL.L("features.trial_timer.font_size_label"), NQOL.L("features.ready_alerts.font_size_tooltip"), "%.0f"),
        BuildColor(11, "color", NQOL.L("features.trial_timer.color_label"), NQOL.L("features.ready_alerts.color_tooltip")),
        BuildColor(12, "backgroundColor", NQOL.L("features.trial_timer.background_color_label"), NQOL.L("features.ready_alerts.background_color_tooltip")),
        GamepadOptions.BuildValueStepSliderOption(panelId, 13, NQOL.L("features.trial_timer.background_opacity_label"),
            NQOL.L("features.ready_alerts.background_opacity_tooltip"), 0, 100, "%.0f", function()
                return NQOL.Util.Round(alerts.GetAppearance(key).backgroundColor.a * 100)
            end, function(value)
                local color = alerts.GetAppearance(key).backgroundColor
                alerts.SetAppearanceColor(key, "backgroundColor", color.r, color.g, color.b, NQOL.Util.Round(value) / 100)
            end, 1, nil, alerts.GetAppearanceDefault(key, "backgroundColor").a * 100),
        BuildSlider(17, "borderSize", NQOL.L("features.minimap.border_size_label"), NQOL.L("features.ready_alerts.border_size_tooltip"), "%.0f"),
        BuildColor(18, "borderColor", NQOL.L("features.minimap.border_color_label"), NQOL.L("features.ready_alerts.border_color_tooltip")),
        BuildSlider(15, "duration", NQOL.L("features.ready_alerts.duration"), NQOL.L("features.ready_alerts.duration_tooltip"),
            NQOL.L("features.ready_alerts.duration_format")),
        GamepadOptions.BuildCheckboxOption(panelId, 16, NQOL.L("features.ready_alerts.pulsate"), NQOL.L("features.ready_alerts.pulsate_tooltip"),
            Get("pulsate"), Set("pulsate"), nil, alerts.GetAppearanceDefault(key, "pulsate")),
    }
    if key ~= "potion" then
        options[#options + 1] = GamepadOptions.BuildCheckboxOption(panelId, 20, NQOL.L("features.ready_alerts.show_ultimate_name"),
            NQOL.L("features.ready_alerts.show_ultimate_name_tooltip"), Get("showUltimateName"), Set("showUltimateName"),
            nil, alerts.GetAppearanceDefault(key, "showUltimateName"))
    end
    return options
end

function GamepadOptions.BuildPotionReadyOptionsData()
    return BuildReadyAlertOptionsData(PanelIds.POTION_READY, "potion")
end

function GamepadOptions.BuildUltimateReadyOptionsData()
    return {
        GamepadOptions.BuildReadyAlertEntry(PanelIds.ULTIMATE_READY, PanelIds.ULTIMATE_READY_FRONT, 1, "ultimateFront"),
        GamepadOptions.BuildReadyAlertEntry(PanelIds.ULTIMATE_READY, PanelIds.ULTIMATE_READY_BACK, 2, "ultimateBack"),
    }
end

function GamepadOptions.BuildUltimateReadyFrontOptionsData()
    return BuildReadyAlertOptionsData(PanelIds.ULTIMATE_READY_FRONT, "ultimateFront")
end

function GamepadOptions.BuildUltimateReadyBackOptionsData()
    return BuildReadyAlertOptionsData(PanelIds.ULTIMATE_READY_BACK, "ultimateBack")
end
