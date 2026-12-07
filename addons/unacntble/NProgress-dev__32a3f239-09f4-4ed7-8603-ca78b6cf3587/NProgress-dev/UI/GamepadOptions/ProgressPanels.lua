local GamepadOptions = NProgress.GamepadOptions
local PanelIds = GamepadOptions.PanelIds

local function HudPanel(id, title, tooltip, feature, savedSection, methodPrefix, groupPrefix)
    local valuePrefix = (groupPrefix or "") .. methodPrefix
    local function Get(suffix)
        return feature["Get" .. methodPrefix .. suffix]()
    end
    local function Getter(suffix)
        return feature["Get" .. valuePrefix .. suffix]
    end
    local function Setter(suffix)
        return feature["Set" .. valuePrefix .. suffix]
    end
    local function Position(settingId, suffix)
        local getTooltip = feature["Get" .. valuePrefix .. suffix .. "Tooltip"]
        return GamepadOptions.SliderOption(id, settingId, Get(suffix .. "Label"), getTooltip(),
            Getter(suffix), Setter(suffix), 0, 100, "%.2f")
    end

    local options = {
        GamepadOptions.ListOption(id, 1, Get("DetailLevelLabel"), Get("DetailLevelTooltip"),
            Getter("DetailLevel"), Setter("DetailLevel"), Get("DetailLevelChoices"), Get("DetailLevelChoiceNames")),
        GamepadOptions.WithHeader(GamepadOptions.CheckboxOption(id, 2,
            Get("ShowWatermarkLabel"), Get("ShowWatermarkTooltip"),
            Getter("ShowWatermark"), Setter("ShowWatermark")), NProgress.L("ui.headers.watermark")),
        GamepadOptions.SliderOption(id, 9, NProgress.L("ui.progress.watermark_opacity"),
            NProgress.L("ui.progress.watermark_opacity_tooltip"),
            Getter("WatermarkOpacity"), Setter("WatermarkOpacity"), 0, 100, "%.0f%%"),
        GamepadOptions.WithHeader(Position(3, "HorizontalPosition"), NProgress.L("ui.headers.position_cf1c85a")),
        Position(4, "VerticalPosition"),
        GamepadOptions.WithHeader(GamepadOptions.ListOption(id, 5, Get("FontLabel"), Get("FontTooltip"),
            Getter("Font"), Setter("Font"), Get("FontChoices"), Get("FontChoiceNames")),
            NProgress.L("ui.headers.appearance_41def7a")),
        GamepadOptions.SliderOption(id, 6, Get("FontSizeLabel"), Get("FontSizeTooltip"),
            Getter("FontSize"), Setter("FontSize"), Get("FontSizeMin"), Get("FontSizeMax"), "%.0f"),
        GamepadOptions.SliderOption(id, 7, Get("BackgroundOpacityLabel"), Get("BackgroundOpacityTooltip"),
            Getter("BackgroundOpacity"), Setter("BackgroundOpacity"), Get("BackgroundOpacityMin"),
            Get("BackgroundOpacityMax"), "%.0f"),
    }

    local function Reset()
        if groupPrefix then
            local prefix = string.lower(groupPrefix)
            for _, field in ipairs({
                "DetailLevel", "ShowWatermark", "WatermarkOpacity", "HorizontalPosition", "VerticalPosition",
                "Font", "FontSize", "BackgroundOpacity",
            }) do
                NProgress.Settings.ResetPath({ "progress", savedSection, prefix .. field })
            end
            NProgress.Settings.ResetPath({ "progress", savedSection, "fullScrollPositions", prefix })
        else
            NProgress.Settings.ResetPath({ "progress", savedSection })
        end
        Setter("Font")(Getter("Font")())
    end

    options[1].customResetToDefaultsFunction = function()
        Reset()
        GamepadOptions.RefreshCurrentOptionsList()
    end
    return { id = id, title = title, tooltip = tooltip, options = options, reset = Reset }
end

local function ArchiveTrackingPanel()
    local archive = NProgress.Features.CombatInfiniteArchive
    local id = PanelIds.ARCHIVE_TRACKING
    local options = {
        GamepadOptions.CheckboxOption(id, 1, archive.GetTrackProgressLabel(), archive.GetTrackProgressTooltip(),
            archive.GetTrackProgress, function(value)
                archive.SetTrackProgress(value)
                GamepadOptions.RefreshCurrentOptionsList()
            end),
        GamepadOptions.CheckboxOption(id, 2, archive.GetLogStartLabel(), archive.GetLogStartTooltip(),
            archive.GetLogStart, archive.SetLogStart, archive.GetTrackProgress),
        GamepadOptions.CheckboxOption(id, 3, archive.GetLogBestLabel(), archive.GetLogBestTooltip(),
            archive.GetLogBest, archive.SetLogBest, archive.GetTrackProgress),
        GamepadOptions.CheckboxOption(id, 4, archive.GetLogStopLabel(), archive.GetLogStopTooltip(),
            archive.GetLogStop, archive.SetLogStop, archive.GetTrackProgress),
    }

    local function Reset()
        archive.SetTrackProgress(archive.GetTrackProgressDefault())
        archive.SetLogStart(archive.GetLogStartDefault())
        archive.SetLogBest(archive.GetLogBestDefault())
        archive.SetLogStop(archive.GetLogStopDefault())
    end

    options[1].customResetToDefaultsFunction = function()
        Reset()
        GamepadOptions.RefreshCurrentOptionsList()
    end
    return {
        id = id,
        title = NProgress.L("ui.progress.archive_tracking"),
        tooltip = NProgress.L("ui.navigation.track_infinite_archive_solo_and_duo_personal_bests_a_db5419b"),
        options = options,
        reset = Reset,
    }
end

function GamepadOptions.BuildPanels()
    local features = NProgress.Features
    local archive = HudPanel(PanelIds.INFINITE_ARCHIVE, NProgress.L("ui.navigation.infinite_archive_52c9059"),
        NProgress.L("ui.navigation.list_infinite_archive_achievement_progress_and_the_h_fe80591"),
        features.ProgressInfiniteArchive, "infiniteArchive", "")
    local tracking = ArchiveTrackingPanel()
    archive.options[#archive.options + 1] = GamepadOptions.NavigationOption(
        archive.id, 8, tracking.title, tracking.tooltip, tracking.id)

    local activityPanels = {
        HudPanel(PanelIds.ARENAS, NProgress.L("ui.navigation.arenas_05bb528"),
            NProgress.L("ui.navigation.list_arena_progress_in_a_dedicated_progress_display_7d19d8c"),
            features.ProgressArenas, "arenas", "Arenas"),
        HudPanel(PanelIds.DUNGEONS, NProgress.L("ui.navigation.base_dungeons_98c539e"),
            NProgress.L("ui.navigation.list_base_game_dungeon_progress_in_a_dedicated_progr_0061935"),
            features.ProgressDungeons, "dungeons", "Dungeons", "Base"),
        HudPanel(PanelIds.DLC_DUNGEONS, NProgress.L("ui.navigation.dlc_dungeons_d2c30fd"),
            NProgress.L("ui.navigation.list_dlc_dungeon_progress_in_a_dedicated_progress_di_19c2102"),
            features.ProgressDungeons, "dungeons", "Dungeons", "Dlc"),
        HudPanel(PanelIds.SOLO_DUNGEONS, NProgress.L("ui.navigation.solo_dungeons"),
            NProgress.L("ui.navigation.solo_dungeons_tooltip"),
            features.ProgressSoloDungeons, "soloDungeons", "SoloDungeons"),
        archive,
        HudPanel(PanelIds.TRIALS, NProgress.L("ui.navigation.trials_3dcdcaf"),
            NProgress.L("ui.navigation.list_trial_progress_in_a_dedicated_progress_display_f9f979a"),
            features.ProgressTrials, "trials", "Trials"),
    }

    local rootOptions = {}
    local panels = { { id = PanelIds.ROOT, title = NProgress.name, options = rootOptions } }
    for index, panel in ipairs(activityPanels) do
        rootOptions[index] = GamepadOptions.NavigationOption(
            PanelIds.ROOT, index, panel.title, panel.tooltip, panel.id)
        panels[#panels + 1] = panel
    end
    panels[#panels + 1] = tracking
    rootOptions[7] = GamepadOptions.ListOption(PanelIds.ROOT, 7,
        NProgress.L("settings.language.label"), NProgress.L("settings.language.tooltip"),
        GamepadOptions.GetPendingLanguagePreference, GamepadOptions.SetPendingLanguagePreference,
        NProgress.Lexicon.GetLanguageChoices(), NProgress.Lexicon.GetLanguageChoiceNames())
    if NProgress.IsDevMode() then
        local firstDebugOption = #rootOptions + 1
        if features.AchievementExport then
            rootOptions[#rootOptions + 1] = GamepadOptions.ActionOption(PanelIds.ROOT, 8, "Export dungeon/trial/arena achievements",
                "Stores achievement catalogue data in NProgress saved variables.",
                features.AchievementExport.ExportAchievementSections)
        end
        rootOptions[#rootOptions + 1] = GamepadOptions.ActionOption(PanelIds.ROOT, 9, "Trigger What's New Msg",
            "Closes NProgress settings and previews the current release notes.", NProgress.WhatsNew.Preview)
        GamepadOptions.WithHeader(rootOptions[firstDebugOption], "Debug")
    end
    rootOptions[1].customResetToDefaultsFunction = function()
        for _, panel in ipairs(activityPanels) do panel.reset() end
        tracking.reset()
        GamepadOptions.RefreshCurrentOptionsList()
    end
    return panels
end
