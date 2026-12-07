NProgress = NProgress or {}

local Lexicon = {}
local DEFAULT_LANGUAGE = "en"
local DEFAULT_LANGUAGE_PREFERENCE = "auto"
local LANGUAGE_SAVED_VARIABLES_NAME = NProgress.Build and NProgress.Build.languageSettings or "NProgressLanguageSettings"
local LANGUAGE_SAVED_VARIABLES_VERSION = 1
local INSTALLATION_WIDE = "$InstallationWide"
local Unpack = unpack or table.unpack
local SUPPORTED_LANGUAGES = { en = true, fr = true, de = true, jp = true, es = true, ru = true, zh = true }
local LANGUAGE_ALIASES = { ja = "jp", ["zh-cn"] = "zh", ["zh-hans"] = "zh", ["zh-sg"] = "zh" }
local LANGUAGE_CHOICES = { "auto", "en", "fr", "de", "jp", "es", "ru", "zh" }
local LANGUAGE_CHOICE_KEYS = {
    "settings.language.choice.auto",
    "settings.language.choice.en",
    "settings.language.choice.fr",
    "settings.language.choice.de",
    "settings.language.choice.jp",
    "settings.language.choice.es",
    "settings.language.choice.ru",
    "settings.language.choice.zh",
}

local languageSettings
local refreshCallbacks = {}
-- English remains directly available for pre-initialization fallback. Other locales
-- use length-prefixed payloads and only the confirmed active locale is decoded.
-- NPROGRESS_LOCALIZATION_DATA_START
local TRANSLATIONS = {
    en = {
        ["common.challenger"] = "Challenger",
        ["common.detail.basic"] = "Basic",
        ["common.detail.dates"] = "Dates",
        ["common.detail.full"] = "Full",
        ["common.extra"] = "Extra",
        ["common.font.antique"] = "Antique",
        ["common.font.gamepad_bold"] = "Gamepad bold",
        ["common.font.gamepad_light"] = "Gamepad light",
        ["common.font.gamepad_medium"] = "Gamepad medium",
        ["common.font.handwritten"] = "Handwritten",
        ["common.font.keyboard_bold"] = "Keyboard bold",
        ["common.font.keyboard_medium"] = "Keyboard medium",
        ["common.general"] = "General",
        ["common.hard_mode"] = "Hard Mode",
        ["common.hard_mode_number"] = "Hard Mode <<1>>",
        ["common.no_death"] = "No Death",
        ["common.normal"] = "Normal",
        ["common.speed"] = "Speed",
        ["common.trifecta"] = "Trifecta",
        ["common.unknown_value"] = "Unknown",
        ["common.version"] = "NProgress v<<1>>",
        ["common.veteran"] = "Veteran",
        ["dialogs.language_reload.message"] = "Changing NProgress's language requires a UI reload. Reload the UI now?",
        ["dialogs.language_reload.title"] = "Change language?",
        ["dialogs.whats_new.body"] = "• Progress panels adapt to your screen and text size.\
• Adjust the player and server watermark opacity separately for each panel.\
• Improved scrolling performance.",
        ["dialogs.whats_new.feedback"] = "You can send any feedback to:\
<<1>>",
        ["dialogs.whats_new.ngear"] = "<<1>>: Super memory-efficient item tracking and search across all characters.",
        ["dialogs.whats_new.nqol"] = "<<1>>: A variety of Quality of Life features all in one addon.",
        ["dialogs.whats_new.thanks"] = "Thank you for your support and for using <<1>>!",
        ["dialogs.whats_new.title"] = "What's New in <<1>>",
        ["features.combat_infinite_archive.best_progress"] = "Best progress: |c<<1>>Arc <<2>>  ·  Cycle <<3>>  ·  Stage <<4>>|r",
        ["features.combat_infinite_archive.best_progress_plain"] = "Best progress: Arc <<1>> · Cycle <<2>> · Stage <<3>>",
        ["features.combat_infinite_archive.best_score"] = "Best score: |c<<1>><<2>>|r",
        ["features.combat_infinite_archive.best_score_plain"] = "Best score: <<1>>",
        ["features.combat_infinite_archive.feature_name"] = "Infinite Archive",
        ["features.combat_infinite_archive.log_best_label"] = "Log best",
        ["features.combat_infinite_archive.log_best_tooltip"] = "Logs the currently saved Infinite Archive best score and progress when monitoring becomes active.",
        ["features.combat_infinite_archive.log_start_label"] = "Log start",
        ["features.combat_infinite_archive.log_start_tooltip"] = "Logs a chat message when Infinite Archive monitoring becomes active.",
        ["features.combat_infinite_archive.log_stop_label"] = "Log stop",
        ["features.combat_infinite_archive.log_stop_tooltip"] = "Logs a chat message when Infinite Archive score monitoring stops after completion, exit, or disabling progress tracking.",
        ["features.combat_infinite_archive.monitor_active"] = "Score monitoring is active: <<1>>.",
        ["features.combat_infinite_archive.new_best"] = "New Infinite Archive best: <<1>>",
        ["features.combat_infinite_archive.no_saved_best"] = "No saved <<1>> best score or progress yet.",
        ["features.combat_infinite_archive.run_changed_from_solo_to_duo_score_and_progress_trac_48adcc5"] = "Run changed from SOLO to DUO. Score and progress tracking has been reclassified.",
        ["features.combat_infinite_archive.saved_best"] = "Saved <<1>> best · <<2>>.",
        ["features.combat_infinite_archive.score_monitoring_has_stopped_d032dd4"] = "Score monitoring has stopped.",
        ["features.combat_infinite_archive.track_progress_label"] = "Track progress",
        ["features.combat_infinite_archive.track_progress_tooltip"] = "Enables Infinite Archive event monitoring for account-wide best scores and highest Arc, Cycle, and Stage.",
        ["features.progress_arenas.arenas_05bb528"] = "Arenas",
        ["features.progress_arenas.arenas_background_opacity_label"] = "Background opacity",
        ["features.progress_arenas.arenas_background_opacity_tooltip"] = "Adjusts how opaque the Arenas progress display background is.",
        ["features.progress_arenas.arenas_detail_level_label"] = "Detail level",
        ["features.progress_arenas.arenas_detail_level_tooltip"] = "Controls how much arena achievement information is shown.",
        ["features.progress_arenas.arenas_font_label"] = "Font",
        ["features.progress_arenas.arenas_font_size_label"] = "Font size",
        ["features.progress_arenas.arenas_font_size_tooltip"] = "Changes the size of the Arenas progress text.",
        ["features.progress_arenas.arenas_font_tooltip"] = "Chooses the font used by the Arenas progress display.",
        ["features.progress_arenas.arenas_horizontal_position_label"] = "Horizontal position",
        ["features.progress_arenas.arenas_horizontal_position_tooltip"] = "Moves the Arenas progress display left or right.",
        ["features.progress_arenas.arenas_show_watermark_label"] = "Show watermark",
        ["features.progress_arenas.arenas_show_watermark_tooltip"] = "Shows or hides the repeated player and server watermark behind the Arenas progress content.",
        ["features.progress_arenas.arenas_vertical_position_label"] = "Vertical position",
        ["features.progress_arenas.arenas_vertical_position_tooltip"] = "Moves the Arenas progress display up or down.",
        ["features.progress_arenas.c33f05a_d80ad69"] = "|c33f05a",
        ["features.progress_arenas.extra_2613fc9"] = "Extra",
        ["features.progress_arenas.fallback_name"] = "Arena <<1>>",
        ["features.progress_arenas.loading_arena_data_89d1bff"] = "Loading arena data...",
        ["features.progress_arenas.n_b51a607"] = "N",
        ["features.progress_arenas.nd_aef4184"] = "ND",
        ["features.progress_arenas.no_arena_data_is_available_5db8c0b"] = "No arena data is available.",
        ["features.progress_arenas.sr_cd7216b"] = "SR",
        ["features.progress_arenas.tri_2435669"] = "TRI",
        ["features.progress_arenas.v_c9ee568"] = "V",
        ["features.progress_dungeons.base"] = "Base Game Dungeons",
        ["features.progress_dungeons.base_dungeons_horizontal_position_tooltip"] = "Moves the Base Dungeons progress display left or right.",
        ["features.progress_dungeons.base_dungeons_vertical_position_tooltip"] = "Moves the Base Dungeons progress display up or down.",
        ["features.progress_dungeons.c33f05a_d80ad69"] = "|c33f05a",
        ["features.progress_dungeons.ch_b406102"] = "CH",
        ["features.progress_dungeons.dlc"] = "DLC Dungeons",
        ["features.progress_dungeons.dlc_dungeons_horizontal_position_tooltip"] = "Moves the DLC Dungeons progress display left or right.",
        ["features.progress_dungeons.dlc_dungeons_vertical_position_tooltip"] = "Moves the DLC Dungeons progress display up or down.",
        ["features.progress_dungeons.dungeons_background_opacity_label"] = "Background opacity",
        ["features.progress_dungeons.dungeons_background_opacity_tooltip"] = "Adjusts how opaque this dungeon progress display's background is.",
        ["features.progress_dungeons.dungeons_detail_level_label"] = "Detail level",
        ["features.progress_dungeons.dungeons_detail_level_tooltip"] = "Controls how much dungeon achievement information is shown.",
        ["features.progress_dungeons.dungeons_font_label"] = "Font",
        ["features.progress_dungeons.dungeons_font_size_label"] = "Font size",
        ["features.progress_dungeons.dungeons_font_size_tooltip"] = "Changes the text size of this dungeon progress display.",
        ["features.progress_dungeons.dungeons_font_tooltip"] = "Chooses the font used by this dungeon progress display.",
        ["features.progress_dungeons.dungeons_horizontal_position_label"] = "Horizontal position",
        ["features.progress_dungeons.dungeons_show_watermark_label"] = "Show watermark",
        ["features.progress_dungeons.dungeons_show_watermark_tooltip"] = "Shows or hides the repeated player and server watermark behind the dungeon progress content.",
        ["features.progress_dungeons.dungeons_vertical_position_label"] = "Vertical position",
        ["features.progress_dungeons.extra_2613fc9"] = "Extra",
        ["features.progress_dungeons.fallback_name"] = "Dungeon <<1>>",
        ["features.progress_dungeons.hm1_b2c1378"] = "HM1",
        ["features.progress_dungeons.hm2_ce5b4ae"] = "HM2",
        ["features.progress_dungeons.hm_0bdcc8f"] = "HM",
        ["features.progress_dungeons.loading_dungeon_data_d46aed6"] = "Loading dungeon data...",
        ["features.progress_dungeons.n_b51a607"] = "N",
        ["features.progress_dungeons.nd_aef4184"] = "ND",
        ["features.progress_dungeons.no_dungeon_data_is_available_b1e357f"] = "No dungeon data is available.",
        ["features.progress_dungeons.sr_cd7216b"] = "SR",
        ["features.progress_dungeons.tri_2435669"] = "TRI",
        ["features.progress_dungeons.v_c9ee568"] = "V",
        ["features.progress_infinite_archive.achievement_summary"] = "Achievements <<1>>/<<2>>",
        ["features.progress_infinite_archive.background_opacity_label"] = "Background opacity",
        ["features.progress_infinite_archive.background_opacity_tooltip"] = "Adjusts how opaque the Infinite Archive progress display background is.",
        ["features.progress_infinite_archive.best_progress"] = "Best progress: |c<<1>>Arc <<2>>  ·  Cycle <<3>>  ·  Stage <<4>>|r",
        ["features.progress_infinite_archive.best_score"] = "Best score: |c72BEEB<<1>>|r",
        ["features.progress_infinite_archive.detail_level_label"] = "Detail level",
        ["features.progress_infinite_archive.detail_level_tooltip"] = "Controls how much Infinite Archive achievement information is shown.",
        ["features.progress_infinite_archive.duo"] = "Duo",
        ["features.progress_infinite_archive.font_label"] = "Font",
        ["features.progress_infinite_archive.font_size_label"] = "Font size",
        ["features.progress_infinite_archive.font_size_tooltip"] = "Changes the size of the Infinite Archive progress text.",
        ["features.progress_infinite_archive.font_tooltip"] = "Chooses the font used by the Infinite Archive progress display.",
        ["features.progress_infinite_archive.footer"] = "<<1>> · <<2>>",
        ["features.progress_infinite_archive.horizontal_position_label"] = "Horizontal position",
        ["features.progress_infinite_archive.horizontal_position_tooltip"] = "Moves the Infinite Archive progress display left or right.",
        ["features.progress_infinite_archive.infinite_archive"] = "Infinite Archive",
        ["features.progress_infinite_archive.infinite_archive_52c9059"] = "Infinite Archive",
        ["features.progress_infinite_archive.no_infinite_archive_achievement_data_is_available_6fa483f"] = "No Infinite Archive achievement data is available.",
        ["features.progress_infinite_archive.show_watermark_label"] = "Show watermark",
        ["features.progress_infinite_archive.show_watermark_tooltip"] = "Shows or hides the repeated player and server watermark behind the Infinite Archive progress content.",
        ["features.progress_infinite_archive.solo"] = "Solo",
        ["features.progress_infinite_archive.vertical_position_label"] = "Vertical position",
        ["features.progress_infinite_archive.vertical_position_tooltip"] = "Moves the Infinite Archive progress display up or down.",
        ["features.progress_solo_dungeons.c33f05a_d80ad69"] = "|c33f05a",
        ["features.progress_solo_dungeons.completion"] = "Completion",
        ["features.progress_solo_dungeons.completion_short"] = "C",
        ["features.progress_solo_dungeons.extra_short"] = "E",
        ["features.progress_solo_dungeons.fallback_name"] = "Solo Dungeon <<1>>",
        ["features.progress_solo_dungeons.loading_solo_dungeon_data"] = "Loading Solo Dungeon data...",
        ["features.progress_solo_dungeons.madness"] = "Madness",
        ["features.progress_solo_dungeons.madness_short"] = "MAD",
        ["features.progress_solo_dungeons.masochist"] = "Masochist",
        ["features.progress_solo_dungeons.masochist_short"] = "MAS",
        ["features.progress_solo_dungeons.no_solo_dungeon_data"] = "No Solo Dungeon data is available.",
        ["features.progress_solo_dungeons.savage"] = "Savage",
        ["features.progress_solo_dungeons.savage_short"] = "SAV",
        ["features.progress_solo_dungeons.solo_dungeons_05bb528"] = "Solo Dungeons",
        ["features.progress_solo_dungeons.solo_dungeons_background_opacity_label"] = "Background opacity",
        ["features.progress_solo_dungeons.solo_dungeons_background_opacity_tooltip"] = "Adjusts how opaque the Solo Dungeons progress display background is.",
        ["features.progress_solo_dungeons.solo_dungeons_detail_level_label"] = "Detail level",
        ["features.progress_solo_dungeons.solo_dungeons_detail_level_tooltip"] = "Controls how much Solo Dungeon achievement information is shown.",
        ["features.progress_solo_dungeons.solo_dungeons_font_label"] = "Font",
        ["features.progress_solo_dungeons.solo_dungeons_font_size_label"] = "Font size",
        ["features.progress_solo_dungeons.solo_dungeons_font_size_tooltip"] = "Changes the size of the Solo Dungeons progress text.",
        ["features.progress_solo_dungeons.solo_dungeons_font_tooltip"] = "Chooses the font used by the Solo Dungeons progress display.",
        ["features.progress_solo_dungeons.solo_dungeons_horizontal_position_label"] = "Horizontal position",
        ["features.progress_solo_dungeons.solo_dungeons_horizontal_position_tooltip"] = "Moves the Solo Dungeons progress display left or right.",
        ["features.progress_solo_dungeons.solo_dungeons_show_watermark_label"] = "Show watermark",
        ["features.progress_solo_dungeons.solo_dungeons_show_watermark_tooltip"] = "Shows or hides the repeated player and server watermark behind the Solo Dungeons progress content.",
        ["features.progress_solo_dungeons.solo_dungeons_vertical_position_label"] = "Vertical position",
        ["features.progress_solo_dungeons.solo_dungeons_vertical_position_tooltip"] = "Moves the Solo Dungeons progress display up or down.",
        ["features.progress_trials.c33f05a_d80ad69"] = "|c33f05a",
        ["features.progress_trials.extra_2613fc9"] = "Extra",
        ["features.progress_trials.fallback_name"] = "Trial <<1>>",
        ["features.progress_trials.hm1_b2c1378"] = "HM1",
        ["features.progress_trials.hm2_ce5b4ae"] = "HM2",
        ["features.progress_trials.hm3_90a5469"] = "HM3",
        ["features.progress_trials.hm_0bdcc8f"] = "HM",
        ["features.progress_trials.loading_trial_data_02a694a"] = "Loading trial data...",
        ["features.progress_trials.n_b51a607"] = "N",
        ["features.progress_trials.nd_aef4184"] = "ND",
        ["features.progress_trials.no_trial_data_is_available_e27b844"] = "No trial data is available.",
        ["features.progress_trials.sr_cd7216b"] = "SR",
        ["features.progress_trials.tri_2435669"] = "TRI",
        ["features.progress_trials.trials_3dcdcaf"] = "Trials",
        ["features.progress_trials.trials_background_opacity_label"] = "Background opacity",
        ["features.progress_trials.trials_background_opacity_tooltip"] = "Adjusts how opaque the Trials progress display backgrounds are.",
        ["features.progress_trials.trials_detail_level_label"] = "Detail level",
        ["features.progress_trials.trials_detail_level_tooltip"] = "Controls how much trial achievement information is shown.",
        ["features.progress_trials.trials_font_label"] = "Font",
        ["features.progress_trials.trials_font_size_label"] = "Font size",
        ["features.progress_trials.trials_font_size_tooltip"] = "Changes the size of the Trials progress text.",
        ["features.progress_trials.trials_font_tooltip"] = "Chooses the font used by the Trials progress displays.",
        ["features.progress_trials.trials_horizontal_position_label"] = "Horizontal position",
        ["features.progress_trials.trials_horizontal_position_tooltip"] = "Moves the Trials progress display left or right.",
        ["features.progress_trials.trials_show_watermark_label"] = "Show watermark",
        ["features.progress_trials.trials_show_watermark_tooltip"] = "Shows or hides the repeated player and server watermark behind the Trials progress content.",
        ["features.progress_trials.trials_vertical_position_label"] = "Vertical position",
        ["features.progress_trials.trials_vertical_position_tooltip"] = "Moves the Trials progress display up or down.",
        ["features.progress_trials.v_c9ee568"] = "V",
        ["settings.language.choice.auto"] = "Auto",
        ["settings.language.choice.de"] = "Deutsch",
        ["settings.language.choice.en"] = "English",
        ["settings.language.choice.es"] = "Español",
        ["settings.language.choice.fr"] = "Français",
        ["settings.language.choice.jp"] = "日本語",
        ["settings.language.choice.ru"] = "Русский",
        ["settings.language.choice.zh"] = "简体中文",
        ["settings.language.label"] = "Language",
        ["settings.language.tooltip"] = "Chooses the language used by NProgress. Auto follows the game's language. A new selection is applied after you exit NProgress settings.",
        ["ui.headers.appearance_41def7a"] = "Appearance",
        ["ui.headers.position_cf1c85a"] = "Position",
        ["ui.headers.watermark"] = "Watermark",
        ["ui.navigation.arenas_05bb528"] = "Arenas",
        ["ui.navigation.base_dungeons_98c539e"] = "Base Dungeons",
        ["ui.navigation.dlc_dungeons_d2c30fd"] = "DLC Dungeons",
        ["ui.navigation.infinite_archive_52c9059"] = "Infinite Archive",
        ["ui.navigation.list_arena_progress_in_a_dedicated_progress_display_7d19d8c"] = "List arena progress in a dedicated progress display.",
        ["ui.navigation.list_base_game_dungeon_progress_in_a_dedicated_progr_0061935"] = "List Base Game dungeon progress in a dedicated progress display.",
        ["ui.navigation.list_dlc_dungeon_progress_in_a_dedicated_progress_di_19c2102"] = "List DLC dungeon progress in a dedicated progress display.",
        ["ui.navigation.list_infinite_archive_achievement_progress_and_the_h_fe80591"] = "List Infinite Archive achievement progress and the highest recorded solo and duo runs.",
        ["ui.navigation.list_trial_progress_in_a_dedicated_progress_display_f9f979a"] = "List trial progress in a dedicated progress display.",
        ["ui.navigation.solo_dungeons"] = "Solo Dungeons",
        ["ui.navigation.solo_dungeons_tooltip"] = "Review Solo Dungeon achievement progress in a dedicated display.",
        ["ui.navigation.track_infinite_archive_solo_and_duo_personal_bests_a_db5419b"] = "Track Infinite Archive solo and duo personal bests and configure monitoring logs.",
        ["ui.navigation.trials_3dcdcaf"] = "Trials",
        ["ui.progress.archive_tracking"] = "Run Tracking",
        ["ui.progress.watermark_opacity"] = "Watermark opacity",
        ["ui.progress.watermark_opacity_tooltip"] = "Sets the opacity of the watermark behind the progress display.",
    },
}

local TRANSLATION_KEYS = {
    "common.challenger",
    "common.detail.basic",
    "common.detail.dates",
    "common.detail.full",
    "common.extra",
    "common.font.antique",
    "common.font.gamepad_bold",
    "common.font.gamepad_light",
    "common.font.gamepad_medium",
    "common.font.handwritten",
    "common.font.keyboard_bold",
    "common.font.keyboard_medium",
    "common.general",
    "common.hard_mode",
    "common.hard_mode_number",
    "common.no_death",
    "common.normal",
    "common.speed",
    "common.trifecta",
    "common.unknown_value",
    "common.version",
    "common.veteran",
    "dialogs.language_reload.message",
    "dialogs.language_reload.title",
    "dialogs.whats_new.body",
    "dialogs.whats_new.feedback",
    "dialogs.whats_new.ngear",
    "dialogs.whats_new.nqol",
    "dialogs.whats_new.thanks",
    "dialogs.whats_new.title",
    "features.combat_infinite_archive.best_progress",
    "features.combat_infinite_archive.best_progress_plain",
    "features.combat_infinite_archive.best_score",
    "features.combat_infinite_archive.best_score_plain",
    "features.combat_infinite_archive.feature_name",
    "features.combat_infinite_archive.log_best_label",
    "features.combat_infinite_archive.log_best_tooltip",
    "features.combat_infinite_archive.log_start_label",
    "features.combat_infinite_archive.log_start_tooltip",
    "features.combat_infinite_archive.log_stop_label",
    "features.combat_infinite_archive.log_stop_tooltip",
    "features.combat_infinite_archive.monitor_active",
    "features.combat_infinite_archive.new_best",
    "features.combat_infinite_archive.no_saved_best",
    "features.combat_infinite_archive.run_changed_from_solo_to_duo_score_and_progress_trac_48adcc5",
    "features.combat_infinite_archive.saved_best",
    "features.combat_infinite_archive.score_monitoring_has_stopped_d032dd4",
    "features.combat_infinite_archive.track_progress_label",
    "features.combat_infinite_archive.track_progress_tooltip",
    "features.progress_arenas.arenas_05bb528",
    "features.progress_arenas.arenas_background_opacity_label",
    "features.progress_arenas.arenas_background_opacity_tooltip",
    "features.progress_arenas.arenas_detail_level_label",
    "features.progress_arenas.arenas_detail_level_tooltip",
    "features.progress_arenas.arenas_font_label",
    "features.progress_arenas.arenas_font_size_label",
    "features.progress_arenas.arenas_font_size_tooltip",
    "features.progress_arenas.arenas_font_tooltip",
    "features.progress_arenas.arenas_horizontal_position_label",
    "features.progress_arenas.arenas_horizontal_position_tooltip",
    "features.progress_arenas.arenas_show_watermark_label",
    "features.progress_arenas.arenas_show_watermark_tooltip",
    "features.progress_arenas.arenas_vertical_position_label",
    "features.progress_arenas.arenas_vertical_position_tooltip",
    "features.progress_arenas.c33f05a_d80ad69",
    "features.progress_arenas.extra_2613fc9",
    "features.progress_arenas.fallback_name",
    "features.progress_arenas.loading_arena_data_89d1bff",
    "features.progress_arenas.n_b51a607",
    "features.progress_arenas.nd_aef4184",
    "features.progress_arenas.no_arena_data_is_available_5db8c0b",
    "features.progress_arenas.sr_cd7216b",
    "features.progress_arenas.tri_2435669",
    "features.progress_arenas.v_c9ee568",
    "features.progress_dungeons.base",
    "features.progress_dungeons.base_dungeons_horizontal_position_tooltip",
    "features.progress_dungeons.base_dungeons_vertical_position_tooltip",
    "features.progress_dungeons.c33f05a_d80ad69",
    "features.progress_dungeons.ch_b406102",
    "features.progress_dungeons.dlc",
    "features.progress_dungeons.dlc_dungeons_horizontal_position_tooltip",
    "features.progress_dungeons.dlc_dungeons_vertical_position_tooltip",
    "features.progress_dungeons.dungeons_background_opacity_label",
    "features.progress_dungeons.dungeons_background_opacity_tooltip",
    "features.progress_dungeons.dungeons_detail_level_label",
    "features.progress_dungeons.dungeons_detail_level_tooltip",
    "features.progress_dungeons.dungeons_font_label",
    "features.progress_dungeons.dungeons_font_size_label",
    "features.progress_dungeons.dungeons_font_size_tooltip",
    "features.progress_dungeons.dungeons_font_tooltip",
    "features.progress_dungeons.dungeons_horizontal_position_label",
    "features.progress_dungeons.dungeons_show_watermark_label",
    "features.progress_dungeons.dungeons_show_watermark_tooltip",
    "features.progress_dungeons.dungeons_vertical_position_label",
    "features.progress_dungeons.extra_2613fc9",
    "features.progress_dungeons.fallback_name",
    "features.progress_dungeons.hm1_b2c1378",
    "features.progress_dungeons.hm2_ce5b4ae",
    "features.progress_dungeons.hm_0bdcc8f",
    "features.progress_dungeons.loading_dungeon_data_d46aed6",
    "features.progress_dungeons.n_b51a607",
    "features.progress_dungeons.nd_aef4184",
    "features.progress_dungeons.no_dungeon_data_is_available_b1e357f",
    "features.progress_dungeons.sr_cd7216b",
    "features.progress_dungeons.tri_2435669",
    "features.progress_dungeons.v_c9ee568",
    "features.progress_infinite_archive.achievement_summary",
    "features.progress_infinite_archive.background_opacity_label",
    "features.progress_infinite_archive.background_opacity_tooltip",
    "features.progress_infinite_archive.best_progress",
    "features.progress_infinite_archive.best_score",
    "features.progress_infinite_archive.detail_level_label",
    "features.progress_infinite_archive.detail_level_tooltip",
    "features.progress_infinite_archive.duo",
    "features.progress_infinite_archive.font_label",
    "features.progress_infinite_archive.font_size_label",
    "features.progress_infinite_archive.font_size_tooltip",
    "features.progress_infinite_archive.font_tooltip",
    "features.progress_infinite_archive.footer",
    "features.progress_infinite_archive.horizontal_position_label",
    "features.progress_infinite_archive.horizontal_position_tooltip",
    "features.progress_infinite_archive.infinite_archive",
    "features.progress_infinite_archive.infinite_archive_52c9059",
    "features.progress_infinite_archive.no_infinite_archive_achievement_data_is_available_6fa483f",
    "features.progress_infinite_archive.show_watermark_label",
    "features.progress_infinite_archive.show_watermark_tooltip",
    "features.progress_infinite_archive.solo",
    "features.progress_infinite_archive.vertical_position_label",
    "features.progress_infinite_archive.vertical_position_tooltip",
    "features.progress_solo_dungeons.c33f05a_d80ad69",
    "features.progress_solo_dungeons.completion",
    "features.progress_solo_dungeons.completion_short",
    "features.progress_solo_dungeons.extra_short",
    "features.progress_solo_dungeons.fallback_name",
    "features.progress_solo_dungeons.loading_solo_dungeon_data",
    "features.progress_solo_dungeons.madness",
    "features.progress_solo_dungeons.madness_short",
    "features.progress_solo_dungeons.masochist",
    "features.progress_solo_dungeons.masochist_short",
    "features.progress_solo_dungeons.no_solo_dungeon_data",
    "features.progress_solo_dungeons.savage",
    "features.progress_solo_dungeons.savage_short",
    "features.progress_solo_dungeons.solo_dungeons_05bb528",
    "features.progress_solo_dungeons.solo_dungeons_background_opacity_label",
    "features.progress_solo_dungeons.solo_dungeons_background_opacity_tooltip",
    "features.progress_solo_dungeons.solo_dungeons_detail_level_label",
    "features.progress_solo_dungeons.solo_dungeons_detail_level_tooltip",
    "features.progress_solo_dungeons.solo_dungeons_font_label",
    "features.progress_solo_dungeons.solo_dungeons_font_size_label",
    "features.progress_solo_dungeons.solo_dungeons_font_size_tooltip",
    "features.progress_solo_dungeons.solo_dungeons_font_tooltip",
    "features.progress_solo_dungeons.solo_dungeons_horizontal_position_label",
    "features.progress_solo_dungeons.solo_dungeons_horizontal_position_tooltip",
    "features.progress_solo_dungeons.solo_dungeons_show_watermark_label",
    "features.progress_solo_dungeons.solo_dungeons_show_watermark_tooltip",
    "features.progress_solo_dungeons.solo_dungeons_vertical_position_label",
    "features.progress_solo_dungeons.solo_dungeons_vertical_position_tooltip",
    "features.progress_trials.c33f05a_d80ad69",
    "features.progress_trials.extra_2613fc9",
    "features.progress_trials.fallback_name",
    "features.progress_trials.hm1_b2c1378",
    "features.progress_trials.hm2_ce5b4ae",
    "features.progress_trials.hm3_90a5469",
    "features.progress_trials.hm_0bdcc8f",
    "features.progress_trials.loading_trial_data_02a694a",
    "features.progress_trials.n_b51a607",
    "features.progress_trials.nd_aef4184",
    "features.progress_trials.no_trial_data_is_available_e27b844",
    "features.progress_trials.sr_cd7216b",
    "features.progress_trials.tri_2435669",
    "features.progress_trials.trials_3dcdcaf",
    "features.progress_trials.trials_background_opacity_label",
    "features.progress_trials.trials_background_opacity_tooltip",
    "features.progress_trials.trials_detail_level_label",
    "features.progress_trials.trials_detail_level_tooltip",
    "features.progress_trials.trials_font_label",
    "features.progress_trials.trials_font_size_label",
    "features.progress_trials.trials_font_size_tooltip",
    "features.progress_trials.trials_font_tooltip",
    "features.progress_trials.trials_horizontal_position_label",
    "features.progress_trials.trials_horizontal_position_tooltip",
    "features.progress_trials.trials_show_watermark_label",
    "features.progress_trials.trials_show_watermark_tooltip",
    "features.progress_trials.trials_vertical_position_label",
    "features.progress_trials.trials_vertical_position_tooltip",
    "features.progress_trials.v_c9ee568",
    "settings.language.choice.auto",
    "settings.language.choice.de",
    "settings.language.choice.en",
    "settings.language.choice.es",
    "settings.language.choice.fr",
    "settings.language.choice.jp",
    "settings.language.choice.ru",
    "settings.language.choice.zh",
    "settings.language.label",
    "settings.language.tooltip",
    "ui.headers.appearance_41def7a",
    "ui.headers.position_cf1c85a",
    "ui.headers.watermark",
    "ui.navigation.arenas_05bb528",
    "ui.navigation.base_dungeons_98c539e",
    "ui.navigation.dlc_dungeons_d2c30fd",
    "ui.navigation.infinite_archive_52c9059",
    "ui.navigation.list_arena_progress_in_a_dedicated_progress_display_7d19d8c",
    "ui.navigation.list_base_game_dungeon_progress_in_a_dedicated_progr_0061935",
    "ui.navigation.list_dlc_dungeon_progress_in_a_dedicated_progress_di_19c2102",
    "ui.navigation.list_infinite_archive_achievement_progress_and_the_h_fe80591",
    "ui.navigation.list_trial_progress_in_a_dedicated_progress_display_f9f979a",
    "ui.navigation.solo_dungeons",
    "ui.navigation.solo_dungeons_tooltip",
    "ui.navigation.track_infinite_archive_solo_and_duo_personal_bests_a_db5419b",
    "ui.navigation.trials_3dcdcaf",
    "ui.progress.archive_tracking",
    "ui.progress.watermark_opacity",
    "ui.progress.watermark_opacity_tooltip",
}

local PACKED_TRANSLATIONS = {
    fr = "10:Challenger7:De base5:Dates5:Plein15:Supplémentaire10:Antiquité25:Manette de jeu audacieuse29:Lumière de la manette de jeu25:Support de manette de jeu9:Manuscrit12:Clavier gras15:Clavier médium9:Général14:Mode difficile20:Mode difficile <<1>>11:Pas de mort7:Normale7:Vitesse8:Trifecta7:Inconnu16:NProgress v<<1>>9:Vétéran106:Changer la langue de NProgress nécessite de recharger l’interface. Recharger l’interface maintenant ?19:Changer de langue ?196:• Les panneaux de progression s’adaptent à votre écran et à la taille du texte.\
• Réglez l’opacité du filigrane du joueur et du serveur pour chaque panneau.\
• Défilement optimisé.48:Vous pouvez envoyer vos commentaires à :\
<<1>>110:<<1>> : Suivez et recherchez les objets de tous vos personnages avec une utilisation minimale de la mémoire.90:<<1>> : De nombreuses améliorations du confort de jeu réunies dans une seule extension.56:Merci pour votre soutien et pour avoir utilisé <<1>> !23:Quoi de neuf dans <<1>>74:Meilleure progression : |c<<1>>Arc <<2>> · Cycle <<3>> · Étape <<4>>|r64:Meilleure progression : Arc <<1>> · Cycle <<2>> · Étape <<3>>32:Meilleur score : |c<<1>><<2>>|r23:Meilleure note : <<1>>17:Archives infinies20:Connectez-vous mieux130:Enregistre le meilleur score et la progression d'Archive infinie actuellement enregistrés lorsque la surveillance devient active.17:Début du journal91:Enregistre un message de discussion lorsque la surveillance Archive infinie devient active.17:Arrêt du journal174:Enregistre un message de discussion lorsque la surveillance des scores d'Archive infinie s'arrête après l'achèvement, la sortie ou la désactivation du suivi des progrès.38:Le suivi des scores est actif : <<1>>.44:Meilleure nouvelle archive Infinite : <<1>>69:Aucun meilleur score ou progression <<1>> enregistré pour le moment.92:La course est passée de SOLO à DUO. Le suivi des scores et des progrès a été reclassé.36:<<1>> meilleur enregistré · <<2>>.37:Le suivi des scores a été arrêté.19:Suivre les progrès155:Permet la surveillance des événements Archive infinie pour les meilleurs scores à l'échelle du compte et les arcs, cycles et étapes les plus élevés.7:Arènes27:Opacité de l'arrière-plan89:Ajuste le degré d'opacité de l'arrière-plan de l'affichage de la progression d'Arenas.17:Niveau de détail74:Contrôle la quantité d'informations sur les succès d'arène affichées.6:Police19:Taille de la police54:Modifie la taille du texte de progression des arènes.68:Choisit la police utilisée par l'affichage de progression d'Arenas.20:Position horizontale78:Déplace l’affichage de progression des arènes vers la gauche ou la droite.21:Afficher le filigrane110:Affiche ou masque le filigrane répété du joueur et du serveur derrière le contenu de progression d'Arenas.18:Position verticale79:Déplace l'affichage de la progression des arènes vers le haut ou vers le bas.8:|c33f05a15:Supplémentaire12:Arène <<1>>38:Chargement des données de l'arène...1:N2:ND45:Aucune donnée sur l'arène n'est disponible.2:RS3:TRI1:V22:Donjons du jeu de base86:Déplace l’affichage de progression des donjons de base vers la gauche ou la droite.86:Déplace l’affichage de progression des donjons de base vers le haut ou vers le bas.8:|c33f05a2:CH11:Donjons DLC82:Déplace l’affichage de progression du DLC Dungeons vers la gauche ou la droite.83:Déplace l'affichage de la progression des donjons DLC vers le haut ou vers le bas.27:Opacité de l'arrière-plan80:Ajuste l'opacité de l'arrière-plan de l'affichage de la progression du donjon.17:Niveau de détail75:Contrôle la quantité d'informations sur les succès de donjon affichées.6:Police19:Taille de la police69:Modifie la taille du texte de cet affichage de progression du donjon.71:Choisit la police utilisée par cet affichage de progression du donjon.20:Position horizontale21:Afficher le filigrane114:Affiche ou masque le filigrane répété du joueur et du serveur derrière le contenu de la progression du donjon.18:Position verticale15:Supplémentaire12:Donjon <<1>>3:HM13:HM22:HM36:Chargement des données du donjon...1:N2:ND42:Aucune donnée de donjon n'est disponible.2:RS3:TRI1:V25:Réalisations <<1>>/<<2>>27:Opacité de l'arrière-plan98:Ajuste le degré d'opacité de l'arrière-plan de l'affichage de la progression d'Archive infinie.74:Meilleure progression : |c<<1>>Arc <<2>> · Cycle <<3>> · Étape <<4>>|r33:Meilleur score : |c72BEEB<<1>>|r17:Niveau de détail102:Contrôle la quantité d’informations sur les réalisations d’Archive infinie qui sont affichées.3:Duo6:Police19:Taille de la police60:Modifie la taille du texte de progression d'Archive infinie.81:Choisit la police utilisée par l’affichage de progression d’Archive infinie.14:<<1>> · <<2>>20:Position horizontale86:Déplace l’affichage de progression d’Archive infinie vers la gauche ou la droite.17:Archives infinies17:Archives infinies68:Aucune donnée de réussite d’Infinite Archive n’est disponible.21:Afficher le filigrane119:Affiche ou masque le filigrane répété du joueur et du serveur derrière le contenu de progression d'Archive infinie.4:Solo18:Position verticale89:Déplace l’affichage de la progression d’Archive infinie vers le haut ou vers le bas.8:|c33f05a11:Achèvement1:C1:E17:Donjon solo <<1>>43:Chargement des données des donjons solo...5:Folie3:FOL10:Masochiste3:MAS47:Aucune donnée de donjon solo n'est disponible.10:Sauvagerie3:SAU12:Donjons solo27:Opacité de l'arrière-plan72:Ajuste l'opacité de l'arrière-plan de la progression des donjons solo.17:Niveau de détail82:Contrôle la quantité d'informations affichées sur les succès des donjons solo.6:Police19:Taille de la police59:Modifie la taille du texte de progression des donjons solo.65:Choisit la police utilisée pour la progression des donjons solo.20:Position horizontale69:Déplace la progression des donjons solo vers la gauche ou la droite.21:Afficher le filigrane107:Affiche ou masque le filigrane répété du joueur et du serveur derrière la progression des donjons solo.18:Position verticale64:Déplace la progression des donjons solo vers le haut ou le bas.8:|c33f05a15:Supplémentaire11:Essai <<1>>3:HM13:HM23:HM32:HM34:Chargement des données d'essai...1:N2:ND40:Aucune donnée d'essai n'est disponible.2:RS3:TRI6:Essais27:Opacité de l'arrière-plan88:Ajuste le degré d'opacité des arrière-plans d'affichage de la progression des essais.17:Niveau de détail80:Contrôle la quantité d’informations sur la réussite de l’essai affichée.6:Police19:Taille de la police53:Modifie la taille du texte de progression des essais.73:Choisit la police utilisée par les affichages de progression des essais.20:Position horizontale80:Déplace l’affichage de la progression des essais vers la gauche ou la droite.21:Afficher le filigrane115:Affiche ou masque le filigrane répété du joueur et du serveur derrière le contenu de la progression des essais.18:Position verticale81:Déplace l'affichage de la progression des épreuves vers le haut ou vers le bas.1:V11:Automatique7:Deutsch7:English8:Español9:Français9:日本語14:Русский12:简体中文6:Langue166:Choisit la langue utilisée par NProgress. Automatique suit la langue du jeu. La nouvelle sélection est appliquée lorsque vous quittez les paramètres de NProgress.9:Apparence5:Poste9:Filigrane7:Arènes15:Donjons de base11:Donjons DLC17:Archives infinies83:Répertoriez la progression de l’arène dans un affichage de progression dédié.94:Répertoriez la progression du donjon du jeu de base dans un affichage de progression dédié.83:Répertoriez la progression du donjon DLC dans un affichage de progression dédié.125:Répertoriez la progression des réalisations d'Infinite Archive et les courses solo et duo enregistrées les plus élevées.82:Répertoriez la progression de l’essai dans un affichage de progression dédié.12:Donjons solo80:Consultez la progression des succès des donjons solo dans un affichage dédié.110:Suivez les records personnels d'Infinite Archive en solo et en duo et configurez les journaux de surveillance.6:Essais20:Suivi des tentatives21:Opacité du filigrane75:Règle l’opacité du filigrane derrière l’affichage de la progression.",
    de = "14:Herausforderer7:Einfach7:Termine4:Voll5:Extra5:Antik12:Gamepad fett13:Gamepad-Licht14:Gamepad mittel15:Handschriftlich13:Tastatur fett15:Tastatur mittel9:Allgemein12:Harter Modus18:Harter Modus <<1>>8:Kein Tod6:Normal15:Geschwindigkeit8:Trifecta9:Unbekannt16:NProgress v<<1>>7:Veteran118:Das Ändern der NProgress-Sprache erfordert ein Neuladen der Benutzeroberfläche. Benutzeroberfläche jetzt neu laden?16:Sprache ändern?229:• Die Fortschrittsanzeigen passen sich deinem Bildschirm und der Schriftgröße an.\
• Stelle die Deckkraft des Wasserzeichens mit Spieler- und Servernamen für jede Anzeige separat ein.\
• Verbesserte Leistung beim Scrollen.58:Sie können Ihr Feedback an folgende Adresse senden:\
<<1>>102:<<1>>: Gegenstandsverfolgung und -suche für alle Charaktere bei besonders geringem Speicherverbrauch.56:<<1>>: Viele Komfortfunktionen in einem einzigen Add-on.63:Vielen Dank für Ihre Unterstützung und die Nutzung von <<1>>!21:Was ist neu in <<1>>?69:Bester Fortschritt: |c<<1>>Arc <<2>> · Zyklus <<3>> · Stufe <<4>>|r59:Bester Fortschritt: Arc <<1>> · Cycle <<2>> · Stage <<3>>31:Bestes Ergebnis: |c<<1>><<2>>|r22:Bestes Ergebnis: <<1>>18:Unendliches Archiv28:Melden Sie sich am besten an129:Protokolliert die aktuell gespeicherte beste Punktzahl und den Fortschritt von Endloses Archiv, wenn die Überwachung aktiv wird.14:Protokollstart84:Protokolliert eine Chat-Nachricht, wenn die Endloses Archiv-Überwachung aktiv wird.14:Protokollstopp156:Protokolliert eine Chat-Nachricht, wenn die Endloses Archiv-Score-Überwachung nach Abschluss, Beenden oder Deaktivierung der Fortschrittsverfolgung stoppt.40:Die Punkteüberwachung ist aktiv: <<1>>.38:Neues Infinite-Archiv am besten: <<1>>63:Noch kein gespeichertes <<1>> bestes Ergebnis oder Fortschritt.106:Der Lauf wurde von SOLO auf DUO geändert. Die Punkte- und Fortschrittsverfolgung wurde neu klassifiziert.37:Gespeichert <<1>> am besten · <<2>>.38:Die Punkteüberwachung wurde gestoppt.29:Verfolgen Sie den Fortschritt129:Ermöglicht die Überwachung von Endloses Archiv-Ereignissen für kontoweite Bestwerte und höchste Arc-, Cycle- und Stage-Werte.6:Arenen20:Hintergrundopazität79:Passt an, wie undurchsichtig der Hintergrund der Arena-Fortschrittsanzeige ist.11:Detailebene63:Steuert, wie viele Arena-Erfolgsinformationen angezeigt werden.10:Schriftart14:Schriftgröße49:Ändert die Größe des Arena-Fortschrittstextes.81:Wählt die Schriftart aus, die von der Arenas-Fortschrittsanzeige verwendet wird.20:Horizontale Position68:Verschiebt die Fortschrittsanzeige der Arena nach links oder rechts.22:Wasserzeichen anzeigen107:Zeigt oder verbirgt das wiederholte Spieler- und Server-Wasserzeichen hinter dem Arenas-Fortschrittsinhalt.18:Vertikale Position66:Verschiebt die Fortschrittsanzeige der Arena nach oben oder unten.8:|c33f05a5:Extra11:Arena <<1>>28:Arenadaten werden geladen...1:N2:ND36:Es sind keine Arenadaten verfügbar.2:SR3:TRI1:V19:Basisspiel-Dungeons77:Verschiebt die Fortschrittsanzeige des Basis-Dungeons nach links oder rechts.75:Verschiebt die Fortschrittsanzeige der Basis-Dungeons nach oben oder unten.8:|c33f05a2:CH12:DLC-Dungeons71:Verschiebt die DLC Dungeons-Fortschrittsanzeige nach links oder rechts.69:Verschiebt die DLC-Dungeons-Fortschrittsanzeige nach oben oder unten.20:Hintergrundopazität84:Passt an, wie undurchsichtig der Hintergrund dieser Dungeon-Fortschrittsanzeige ist.11:Detailebene65:Steuert, wie viele Dungeon-Erfolgsinformationen angezeigt werden.10:Schriftart14:Schriftgröße59:Ändert die Textgröße dieser Dungeon-Fortschrittsanzeige.85:Wählt die Schriftart aus, die von dieser Dungeon-Fortschrittsanzeige verwendet wird.20:Horizontale Position22:Wasserzeichen anzeigen108:Zeigt oder verbirgt das wiederholte Spieler- und Server-Wasserzeichen hinter dem Dungeon-Fortschrittsinhalt.18:Vertikale Position5:Extra13:Dungeon <<1>>3:HM13:HM22:HM30:Dungeondaten werden geladen...1:N2:ND38:Es sind keine Dungeondaten verfügbar.2:SR3:TRI1:V19:Erfolge <<1>>/<<2>>20:Hintergrundopazität89:Passt an, wie undurchsichtig der Hintergrund der Endloses Archiv-Fortschrittsanzeige ist.69:Bester Fortschritt: |c<<1>>Arc <<2>> · Zyklus <<3>> · Stufe <<4>>|r32:Bestes Ergebnis: |c72BEEB<<1>>|r11:Detailebene73:Steuert, wie viele Endloses Archiv-Erfolgsinformationen angezeigt werden.3:Duo10:Schriftart14:Schriftgröße59:Ändert die Größe des Endloses Archiv-Fortschrittstextes.90:Wählt die Schriftart aus, die von der Endloses Archiv-Fortschrittsanzeige verwendet wird.14:<<1>> · <<2>>20:Horizontale Position78:Verschiebt die Fortschrittsanzeige von Endloses Archiv nach links oder rechts.18:Unendliches Archiv18:Unendliches Archiv55:Es sind keine Infinite Archive-Erfolgsdaten verfügbar.22:Wasserzeichen anzeigen116:Zeigt oder verbirgt das wiederholte Spieler- und Server-Wasserzeichen hinter dem Endloses Archiv-Fortschrittsinhalt.4:Solo18:Vertikale Position76:Verschiebt die Fortschrittsanzeige von Endloses Archiv nach oben oder unten.8:|c33f05a9:Abschluss1:A1:E18:Solo-Verlies <<1>>35:Solo-Verliesdaten werden geladen...8:Wahnsinn3:WAH9:Masochist3:MAS43:Es sind keine Solo-Verliesdaten verfügbar.8:Wildheit3:WIL13:Solo-Verliese20:Hintergrundopazität77:Passt die Deckkraft des Hintergrunds der Solo-Verlies-Fortschrittsanzeige an.11:Detailebene75:Steuert, wie viele Erfolgsinformationen zu Solo-Verliesen angezeigt werden.10:Schriftart14:Schriftgröße56:Ändert die Größe des Solo-Verlies-Fortschrittstextes.63:Wählt die Schriftart der Solo-Verlies-Fortschrittsanzeige aus.20:Horizontale Position71:Verschiebt die Solo-Verlies-Fortschrittsanzeige nach links oder rechts.22:Wasserzeichen anzeigen106:Zeigt oder verbirgt das wiederholte Spieler- und Server-Wasserzeichen hinter dem Solo-Verlies-Fortschritt.18:Vertikale Position69:Verschiebt die Solo-Verlies-Fortschrittsanzeige nach oben oder unten.8:|c33f05a5:Extra17:Testversion <<1>>3:HM13:HM23:HM32:HM27:Testdaten werden geladen...1:N2:ND39:Es sind keine Versuchsdaten verfügbar.2:SR3:TRI10:Prüfungen20:Hintergrundopazität85:Passt an, wie undurchsichtig die Hintergründe der Prüfungsfortschrittsanzeige sind.11:Detailebene65:Steuert, wie viele Informationen zum Testerfolg angezeigt werden.10:Schriftart14:Schriftgröße46:Ändert die Größe des Testfortschrittstexts.86:Wählt die Schriftart aus, die für die Fortschrittsanzeigen der Tests verwendet wird.20:Horizontale Position73:Verschiebt die Fortschrittsanzeige der Prüfungen nach links oder rechts.22:Wasserzeichen anzeigen109:Zeigt oder verbirgt das wiederholte Spieler- und Server-Wasserzeichen hinter dem Inhalt des Testfortschritts.18:Vertikale Position71:Verschiebt die Fortschrittsanzeige der Prüfungen nach oben oder unten.1:V11:Automatisch7:Deutsch7:English8:Español9:Français9:日本語14:Русский12:简体中文7:Sprache184:Wählt die von NProgress verwendete Sprache aus. Automatisch übernimmt die Sprache des Spiels. Die neue Auswahl wird angewendet, nachdem du die NProgress-Einstellungen verlassen hast.8:Aussehen8:Position13:Wasserzeichen6:Arenen14:Basis-Dungeons12:DLC-Dungeons18:Unendliches Archiv77:Listen Sie den Arena-Fortschritt in einer speziellen Fortschrittsanzeige auf.95:Listen Sie den Dungeon-Fortschritt des Basisspiels in einer speziellen Fortschrittsanzeige auf.83:Listen Sie den DLC-Dungeon-Fortschritt in einer speziellen Fortschrittsanzeige auf.114:Listen Sie den Erfolgsfortschritt von Infinite Archive und die höchsten aufgezeichneten Solo- und Duo-Läufe auf.75:Listen Sie den Testfortschritt in einer speziellen Fortschrittsanzeige auf.13:Solo-Verliese76:Zeigt den Erfolgsfortschritt von Solo-Verliesen in einer eigenen Anzeige an.137:Verfolgen Sie die persönlichen Bestleistungen von Infinite Archive im Solo- und Duo-Modus und konfigurieren Sie Überwachungsprotokolle.10:Prüfungen21:Durchläufe verfolgen28:Deckkraft des Wasserzeichens74:Legt die Deckkraft des Wasserzeichens hinter der Fortschrittsanzeige fest.",
    jp = "21:チャレンジャー6:基本6:日付6:フル9:余分な18:アンティーク30:ゲームパッドボールド27:ゲームパッドライト24:ゲームパッド媒体9:手書き24:キーボードの太字21:キーボード媒体12:一般的な18:ハードモード24:ハードモード <<1>>21:死はありません6:普通12:スピード21:トライフェクタ6:不明16:NProgress v<<1>>12:ベテラン121:NProgressの言語を変更するにはUIの再読み込みが必要です。今すぐUIを再読み込みしますか？30:言語を変更しますか？263:• 進行状況パネルが画面と文字サイズに合わせて調整されます。\
• プレイヤーとサーバーの透かしの不透明度をパネルごとに調整できます。\
• スクロール時のパフォーマンスを改善しました。66:フィードバックは次の宛先に送信できます。\
<<1>>116:<<1>>：メモリ使用量を抑えながら、全キャラクターのアイテムを追跡・検索できます。80:<<1>>：さまざまな便利機能を一つにまとめたアドオンです。80:いつも<<1>>をご利用いただき、誠にありがとうございます。21:<<1>> の最新情報79:最高の進捗: |c<<1>>Arc <<2>> · サイクル <<3>> · ステージ <<4>>|r76:最高の進捗: アーク <<1>> · サイクル <<2>> · ステージ <<3>>34:ベストスコア: |c<<1>><<2>>|r25:ベストスコア: <<1>>24:無限のアーカイブ15:ログベスト168:監視がアクティブになったときに、現在保存されている 果てしなき保管庫 のベスト スコアと進行状況をログに記録します。15:ログの開始119:果てしなき保管庫 監視がアクティブになったときにチャット メッセージを記録します。12:ログ停止180:完了、終了、または進行状況の追跡の無効化後に 果てしなき保管庫 スコア監視が停止したときにチャット メッセージを記録します。49:スコア監視がアクティブです: <<1>>。37:New Infinite Archive ベスト: <<1>>81:<<1>> のベストスコアや進捗状況はまだ保存されていません。112:ランがSOLOからDUOに変更されました。スコアと進捗状況の追跡が再分類されました。49:ベスト<<1>>・<<2>>をセーブしました。42:スコア監視が停止されました。27:進捗状況を追跡する161:アカウント全体の最高スコアと最高のアーク、サイクル、ステージの 果てしなき保管庫 イベント監視を有効にします。12:アリーナ21:背景の不透明度78:アリーナの進行状況表示の背景の不透明度を調整します。15:詳細レベル78:アリーナの実績情報をどの程度表示するかを制御します。12:フォント21:フォントサイズ72:アリーナの進行状況テキストのサイズを変更します。79:Arenas の進行状況表示で使用されるフォントを選択します。12:水平位置63:アリーナの進行状況表示を左右に移動します。24:透かしを表示する156:アリーナの進行状況コンテンツの後ろに繰り返されるプレーヤーとサーバーの透かしを表示または非表示にします。9:縦位置63:アリーナの進行状況表示を上下に移動します。8:|c33f05a9:おまけ18:アリーナ <<1>>39:アリーナデータをロード中...1:N2:ND42:アリーナデータはありません。2:SR6:トリ1:V30:基本ゲームダンジョン75:ベースダンジョンの進行状況表示を左右に移動します。75:ベースダンジョンの進行状況表示を上下に移動します。8:|c33f05a2:CH18:DLCダンジョン69:DLCダンジョンの進行状況表示を左右に移動します。69:DLCダンジョンの進行状況表示を上下に移動します。21:背景の不透明度84:このダンジョン進行状況表示の背景の不透明度を調整します。15:詳細レベル81:ダンジョンの達成情報をどの程度表示するかを制御します。12:フォント21:フォントサイズ78:このダンジョン進行状況表示の文字サイズを変更します。93:このダンジョンの進行状況表示で使用されるフォントを選択します。12:水平位置24:透かしを表示する150:ダンジョン進行コンテンツの背後に繰り返されるプレーヤーとサーバーの透かしを表示または非表示にします。9:縦位置9:おまけ21:ダンジョン <<1>>3:HM13:HM22:HM42:ダンジョンデータをロード中...1:N2:ND45:ダンジョンデータはありません。2:SR6:トリ1:V17:実績<<1>>/<<2>>21:背景の不透明度91:果てしなき保管庫 の進行状況表示の背景の不透明度を調整します。79:最高の進捗: |c<<1>>Arc <<2>> · サイクル <<3>> · ステージ <<4>>|r35:ベストスコア: |c72BEEB<<1>>|r15:詳細レベル91:果てしなき保管庫 の実績情報をどの程度表示するかを制御します。9:デュオ12:フォント21:フォントサイズ85:果てしなき保管庫 の進行状況テキストのサイズを変更します。97:果てしなき保管庫 の進行状況表示で使用されるフォントを選択します。14:<<1>> · <<2>>12:水平位置76:果てしなき保管庫 の進行状況表示を左右に移動します。24:無限のアーカイブ24:無限のアーカイブ56:Infinite Archive の実績データはありません。24:透かしを表示する184:果てしなき保管庫 の進行状況コンテンツの後ろに繰り返されるプレーヤーとサーバーのウォーターマークを表示または非表示にします。6:ソロ9:縦位置76:果てしなき保管庫 の進行状況表示を上下に移動します。8:|c33f05a6:完了3:完3:追27:ソロダンジョン <<1>>54:ソロダンジョンのデータを読み込み中...6:狂気3:狂15:マゾヒスト6:マゾ69:利用可能なソロダンジョンのデータがありません。6:獰猛3:猛21:ソロダンジョン21:背景の不透明度84:ソロダンジョン進行状況表示の背景の不透明度を調整します。15:詳細レベル87:ソロダンジョンの実績情報をどの程度表示するかを設定します。12:フォント21:フォントサイズ78:ソロダンジョン進行状況テキストのサイズを変更します。87:ソロダンジョン進行状況表示で使用するフォントを選択します。12:水平位置69:ソロダンジョン進行状況表示を左右に移動します。18:透かしを表示156:ソロダンジョン進行状況の背後に繰り返し表示されるプレイヤーとサーバーの透かしを表示または非表示にします。9:縦位置69:ソロダンジョン進行状況表示を上下に移動します。8:|c33f05a9:おまけ24:トライアル版 <<1>>3:HM13:HM23:HM32:HM42:トライアルデータをロード中...1:N2:ND36:試用データはありません。2:SR6:トリ6:試練21:背景の不透明度81:トライアルの進行状況表示の背景の不透明度を調整します。15:詳細レベル81:トライアルの実績情報をどの程度表示するかを制御します。12:フォント21:フォントサイズ75:トライアルの進行状況テキストのサイズを変更します。87:トライアルの進行状況表示で使用されるフォントを選択します。12:水平位置66:トライアルの進行状況表示を左右に移動します。24:透かしを表示する159:トライアルの進行状況コンテンツの後ろに繰り返されるプレーヤーとサーバーの透かしを表示または非表示にします。9:縦位置66:トライアルの進行状況表示を上下に移動します。1:V6:自動7:Deutsch7:English8:Español9:Français9:日本語14:Русский12:简体中文6:言語177:NProgressで使用する言語を選択します。自動ではゲームの言語を使用します。新しい選択はNProgress設定を終了した後に適用されます。6:外観15:ポジション9:透かし12:アリーナ21:拠点ダンジョン18:DLCダンジョン24:無限のアーカイブ84:専用の進行状況表示にアリーナの進行状況を一覧表示します。105:ベースゲームダンジョンの進行状況を専用の進行状況表示に一覧表示します。90:DLCダンジョンの進行状況を専用の進行状況表示に一覧表示します。116:Infinite Archive の達成状況と、ソロおよびデュオで記録された最高記録をリストします。87:専用の進行状況表示にトライアルの進行状況を一覧表示します。21:ソロダンジョン78:ソロダンジョンの実績進行状況を専用画面で確認します。117:Infinite Archive のソロとデュオの自己ベストを追跡し、モニタリング ログを設定します。6:試練15:ランの追跡24:透かしの不透明度81:進行状況表示の背後にある透かしの不透明度を設定します。",
    es = "10:Desafiador7:Básico6:Fechas8:completo5:Extra7:antiguo16:Mando en negrita13:Luz del mando11:Mando medio14:escrito a mano18:Teclado en negrita16:Medio de teclado7:General13:Modo difícil19:Modo difícil <<1>>10:Sin muerte6:Normal9:Velocidad8:trifecta11:Desconocido16:NProgress v<<1>>8:Veterano89:Cambiar el idioma de NProgress requiere recargar la interfaz. ¿Quieres recargarla ahora?20:¿Cambiar el idioma?228:• Los paneles de progreso se adaptan a tu pantalla y al tamaño del texto.\
• Ajusta la opacidad de la marca de agua del jugador y del servidor en cada panel por separado.\
• Se ha mejorado el rendimiento del desplazamiento.43:Puedes enviar cualquier comentario a:\
<<1>>93:<<1>>: Rastrea y busca los objetos de todos tus personajes con un consumo mínimo de memoria.64:<<1>>: Varias mejoras de calidad de vida en un solo complemento.40:¡Gracias por su apoyo y por usar <<1>>!29:¿Qué hay de nuevo en <<1>>?64:Mejor progreso: |c<<1>>Arc <<2>> · Ciclo <<3>> · Etapa <<4>>|r56:Mejor progreso: Arco <<1>> · Ciclo <<2>> · Etapa <<3>>33:Mejor puntuación: |c<<1>><<2>>|r24:Mejor puntuación: <<1>>16:Archivo infinito15:Registrar mejor122:Registra la mejor puntuación y el progreso de Archivo Infinito actualmente guardados cuando se activa la monitorización.18:Inicio de registro81:Registra un mensaje de chat cuando se activa la supervisión de Archivo Infinito.18:Parada de registro166:Registra un mensaje de chat cuando el monitoreo de puntuación de Archivo Infinito se detiene después de completar, salir o deshabilitar el seguimiento del progreso.53:El seguimiento de la puntuación está activo: <<1>>.35:Nuevo Infinite Archive mejor: <<1>>68:Aún no se ha guardado la mejor puntuación ni el progreso de <<1>>.104:La ejecución cambió de SOLO a DUO. Se ha reclasificado el seguimiento de la puntuación y el progreso.30:Guardado <<1>> mejor · <<2>>.48:El seguimiento de la puntuación se ha detenido.24:Seguimiento del progreso141:Habilita el monitoreo de eventos de Archivo Infinito para obtener los mejores puntajes en toda la cuenta y el arco, ciclo y etapa más altos.8:Estadios18:Opacidad del fondo75:Ajusta qué tan opaco es el fondo de visualización del progreso de Arenas.16:Nivel de detalle60:Controla cuánta información de logros de arena se muestra.6:fuente17:Tamaño de fuente50:Cambia el tamaño del texto de progreso de Arenas.64:Elige la fuente utilizada por la pantalla de progreso de Arenas.20:posición horizontal78:Mueve la pantalla de progreso de Arenas hacia la izquierda o hacia la derecha.21:Mostrar marca de agua114:Muestra u oculta la marca de agua repetida del jugador y del servidor detrás del contenido de progreso de Arenas.18:posición vertical74:Mueve la visualización del progreso de Arenas hacia arriba o hacia abajo.8:|c33f05a9:Adicional11:Arena <<1>>29:Cargando datos de la arena...5:norte2:ND34:No hay datos de arena disponibles.2:SR3:TRI1:V24:Mazmorras del juego base85:Mueve la pantalla de progreso de Base Dungeons hacia la izquierda o hacia la derecha.74:Mueve la pantalla de progreso de Base Dungeons hacia arriba o hacia abajo.8:|c33f05a2:CH13:Mazmorras DLC84:Mueve la pantalla de progreso de DLC Dungeons hacia la izquierda o hacia la derecha.73:Mueve la pantalla de progreso de DLC Dungeons hacia arriba o hacia abajo.18:Opacidad del fondo78:Ajusta qué tan opaco es el fondo de la pantalla de progreso de esta mazmorra.16:Nivel de detalle73:Controla cuánta información sobre los logros de la mazmorra se muestra.6:fuente17:Tamaño de fuente79:Cambia el tamaño del texto de la visualización del progreso de esta mazmorra.78:Elige la fuente utilizada por la visualización del progreso de esta mazmorra.20:posición horizontal21:Mostrar marca de agua120:Muestra u oculta la marca de agua repetida del jugador y del servidor detrás del contenido del progreso de la mazmorra.18:posición vertical9:Adicional14:Mazmorra <<1>>3:HM13:HM22:HM29:Cargando datos de mazmorra...5:norte2:ND38:No hay datos de mazmorras disponibles.2:SR3:TRI1:V18:Logros <<1>>/<<2>>18:Opacidad del fondo85:Ajusta qué tan opaco es el fondo de visualización del progreso de Archivo Infinito.64:Mejor progreso: |c<<1>>Arc <<2>> · Ciclo <<3>> · Etapa <<4>>|r34:Mejor puntuación: |c72BEEB<<1>>|r16:Nivel de detalle71:Controla cuánta información de logros de Archivo Infinito se muestra.4:Dúo6:fuente17:Tamaño de fuente60:Cambia el tamaño del texto de progreso de Archivo Infinito.74:Elige la fuente utilizada por la pantalla de progreso de Archivo Infinito.14:<<1>> · <<2>>20:posición horizontal88:Mueve la pantalla de progreso de Archivo Infinito hacia la izquierda o hacia la derecha.16:Archivo infinito16:Archivo infinito55:No hay datos de logros de Infinite Archive disponibles.21:Mostrar marca de agua124:Muestra u oculta la marca de agua repetida del jugador y del servidor detrás del contenido de progreso de Archivo Infinito.12:En solitario18:posición vertical84:Mueve la visualización del progreso de Archivo Infinito hacia arriba o hacia abajo.8:|c33f05a13:Finalización1:F1:E27:Mazmorra en solitario <<1>>43:Cargando datos de mazmorras en solitario...6:Locura3:LOC10:Masoquista3:MAS51:No hay datos de mazmorras en solitario disponibles.7:Salvaje3:SAL22:Mazmorras en solitario18:Opacidad del fondo82:Ajusta la opacidad del fondo de la pantalla de progreso de mazmorras en solitario.16:Nivel de detalle77:Controla cuánta información de logros de mazmorras en solitario se muestra.6:Fuente17:Tamaño de fuente70:Cambia el tamaño del texto de progreso de las mazmorras en solitario.69:Elige la fuente de la pantalla de progreso de mazmorras en solitario.20:Posición horizontal86:Mueve la pantalla de progreso de mazmorras en solitario a la izquierda o a la derecha.21:Mostrar marca de agua116:Muestra u oculta la marca de agua repetida del jugador y el servidor detrás del progreso de mazmorras en solitario.18:Posición vertical77:Mueve la pantalla de progreso de mazmorras en solitario hacia arriba o abajo.8:|c33f05a9:Adicional12:Prueba <<1>>3:HM13:HM23:HM32:HM27:Cargando datos de prueba...5:norte2:ND36:No hay datos de ensayos disponibles.2:SR3:TRI7:Ensayos18:Opacidad del fondo84:Ajusta qué tan opacos son los fondos de visualización del progreso de las Pruebas.16:Nivel de detalle61:Controla cuánta información de logros de prueba se muestra.6:fuente17:Tamaño de fuente56:Cambia el tamaño del texto del progreso de las Pruebas.71:Elige la fuente utilizada por las pantallas de progreso de las Pruebas.20:posición horizontal90:Mueve la visualización del progreso de las pruebas hacia la izquierda o hacia la derecha.21:Mostrar marca de agua120:Muestra u oculta la marca de agua repetida del jugador y del servidor detrás del contenido del progreso de las Pruebas.18:posición vertical79:Mueve la visualización del progreso de las pruebas hacia arriba o hacia abajo.1:V11:Automático7:Deutsch7:English8:Español9:Français9:日本語14:Русский12:简体中文6:Idioma153:Selecciona el idioma que usa NProgress. Automático usa el idioma del juego. La nueva selección se aplica después de salir de los ajustes de NProgress.10:Apariencia9:Posición13:Marca de agua8:Estadios18:Mazmorras básicas13:Mazmorras DLC16:Archivo infinito69:Muestra el progreso de la arena en una pantalla de progreso dedicada.87:Muestra el progreso de la mazmorra del juego base en una pantalla de progreso dedicada.76:Muestra el progreso de la mazmorra DLC en una pantalla de progreso dedicada.115:Enumere el progreso de los logros de Infinite Archive y las carreras en solitario y en dúo más altas registradas.70:Enumere el progreso de la prueba en una pantalla de progreso dedicada.22:Mazmorras en solitario85:Consulta el progreso de logros de mazmorras en solitario en una pantalla específica.130:Realice un seguimiento de los récords personales en solitario y en dúo de Infinite Archive y configure registros de seguimiento.7:Ensayos23:Seguimiento de partidas28:Opacidad de la marca de agua78:Ajusta la opacidad de la marca de agua detrás de la información de progreso.",
    ru = "20:Челленджер14:Базовый8:Даты12:Полный28:Дополнительный22:Антиквариат27:Геймпад жирный35:Подсветка геймпада29:Геймпад средний20:Рукописный33:Клавиатура жирная35:Клавиатура средняя10:Общий25:Сложный режим31:Сложный режим <<1>>19:Нет смерти20:Нормальный16:Скорость16:Трифекта20:Неизвестно13:НКЖ v<<1>>14:Ветеран175:Чтобы изменить язык NProgress, необходимо перезагрузить интерфейс. Перезагрузить интерфейс сейчас?26:Изменить язык?400:• Панели прогресса подстраиваются под ваш экран и размер текста.\
• Настраивайте непрозрачность водяного знака с именем игрока и названием сервера отдельно для каждой панели.\
• Улучшена производительность прокрутки.83:Любой отзыв вы можете отправить по адресу:\
<<1>>153:<<1>>: Отслеживание и поиск предметов всех персонажей при минимальном расходе памяти.117:<<1>>: Разнообразные функции для удобства игры в одном дополнении.89:Спасибо за вашу поддержку и за использование <<1>>!28:Что нового в <<1>>85:Лучший прогресс: |c<<1>>Arc <<2>> · Цикл <<3>> · Этап <<4>>|r81:Лучший прогресс: Дуга <<1>> · Цикл <<2>> · Этап <<3>>47:Лучший результат: |c<<1>><<2>>|r38:Лучший результат: <<1>>33:Бесконечный архив30:Лучшее в журнале220:Регистрирует текущий сохраненный лучший результат Бесконечный архив и прогресс, когда мониторинг становится активным.27:Начало журнала154:Записывает сообщение чата, когда мониторинг Бесконечный архив становится активным.33:Остановка журнала272:Записывает сообщение чата, когда мониторинг оценок Бесконечный архив прекращается после завершения, выхода или отключения отслеживания прогресса.56:Мониторинг оценок активен: <<1>>.69:Лучшее в новом бесконечном архиве: <<1>>107:Пока нет сохраненных <<1>> лучших результатов или прогресса.152:Пробег изменен с SOLO на DUO. Отслеживание оценок и прогресса было реклассифицировано.47:Сохранено <<1>> лучшее · <<2>>.55:Мониторинг оценок остановлен.41:Отслеживайте прогресс286:Включает мониторинг событий Бесконечный архив для получения лучших результатов по всей учетной записи, а также самых высоких значений дуги, цикла и стадии.10:Арены37:Непрозрачность фона117:Регулирует непрозрачность фона отображения прогресса на арене.37:Уровень детализации107:Управляет отображением информации о достижениях на арене.10:Шрифт25:Размер шрифта73:Изменяет размер текста прогресса Арены.119:Выбирает шрифт, используемый для отображения прогресса на арене.47:Горизонтальное положение110:Перемещает отображение прогресса на арене влево или вправо.40:Показать водяной знак188:Показывает или скрывает повторяющийся водяной знак игрока и сервера за содержимым прогресса на арене.43:Вертикальное положение106:Перемещает отображение прогресса на арене вверх или вниз.8:|c33f05a12:Экстра16:Арена <<1>>43:Загрузка данных арены...2:Н15:без даты36:Данных об арене нет.4:СР6:ТРИ2:В44:Подземелья базовой игры122:Перемещает дисплей прогресса базовых подземелий влево или вправо.114:Перемещает экран прогресса базовых подземелий вверх или вниз.8:|c33f05a4:СН45:Дополнения «Подземелья»99:Перемещает дисплей прогресса DLC Dungeons влево или вправо.95:Перемещает дисплей прогресса DLC Dungeons вверх или вниз.37:Непрозрачность фона126:Регулирует непрозрачность фона дисплея прогресса в этом подземелье.37:Уровень детализации117:Управляет отображением информации о достижениях в подземельях.10:Шрифт25:Размер шрифта114:Изменяет размер текста на дисплее прогресса этого подземелья.136:Выбирает шрифт, используемый для отображения прогресса в этом подземелье.47:Горизонтальное положение40:Показать водяной знак196:Показывает или скрывает повторяющийся водяной знак игрока и сервера за содержимым прогресса в подземелье.43:Вертикальное положение12:Экстра26:Подземелье <<1>>5:ХМ15:ХМ24:ХМ53:Загрузка данных подземелья...2:Н15:без даты46:Данных о подземельях нет.4:СР6:ТРИ2:В32:Достижения <<1>>/<<2>>37:Непрозрачность фона135:Регулирует непрозрачность фона отображения прогресса Бесконечный архив.85:Лучший прогресс: |c<<1>>Arc <<2>> · Цикл <<3>> · Этап <<4>>|r48:Лучший результат: |c72BEEB<<1>>|r37:Уровень детализации125:Управляет отображением информации о достижениях Бесконечный архив.12:Вдвоём10:Шрифт25:Размер шрифта100:Изменяет размер текста прогресса Бесконечного архива.137:Выбирает шрифт, используемый для отображения прогресса Бесконечный архив.14:<<1>> · <<2>>47:Горизонтальное положение128:Перемещает индикатор прогресса Бесконечного архива влево или вправо.33:Бесконечный архив33:Бесконечный архив79:Данные о достижениях Infinite Archive отсутствуют.40:Показать водяной знак206:Показывает или скрывает повторяющийся водяной знак игрока и сервера за содержимым прогресса Бесконечный архив.19:В одиночку43:Вертикальное положение124:Перемещает индикатор прогресса Бесконечного архива вверх или вниз.8:|c33f05a20:Завершение2:З2:Д45:Одиночное подземелье <<1>>72:Загрузка данных одиночных подземелий...14:Безумие6:БЕЗ16:Мазохист6:МАЗ74:Данные одиночных подземелий недоступны.20:Свирепость6:СВИ39:Одиночные подземелья37:Непрозрачность фона120:Настраивает непрозрачность фона прогресса одиночных подземелий.37:Уровень детализации144:Определяет объем отображаемой информации о достижениях одиночных подземелий.10:Шрифт25:Размер шрифта102:Изменяет размер текста прогресса одиночных подземелий.117:Выбирает шрифт для отображения прогресса одиночных подземелий.47:Горизонтальное положение109:Перемещает прогресс одиночных подземелий влево или вправо.44:Показывать водяной знак193:Показывает или скрывает повторяющийся водяной знак игрока и сервера за прогрессом одиночных подземелий.43:Вертикальное положение105:Перемещает прогресс одиночных подземелий вверх или вниз.8:|c33f05a12:Экстра33:Пробная версия <<1>>5:ХМ15:ХМ25:ХМ34:ХМ47:Загрузка пробных данных...2:Н15:без даты46:Данных об испытаниях нет.4:СР6:ТРИ18:Испытания37:Непрозрачность фона135:Регулирует степень непрозрачности фона отображения прогресса испытаний.37:Уровень детализации128:Управляет объемом отображаемой информации о достижениях в испытании.10:Шрифт25:Размер шрифта71:Изменяет размер текста хода испытаний.122:Выбирает шрифт, используемый для отображения прогресса испытаний.47:Горизонтальное положение105:Перемещает дисплей прогресса испытаний влево или вправо.40:Показать водяной знак191:Показывает или скрывает повторяющийся водяной знак игрока и сервера за содержимым прогресса испытаний.43:Вертикальное положение101:Перемещает дисплей прогресса испытаний вверх или вниз.2:В8:Авто7:Deutsch7:English8:Español9:Français9:日本語14:Русский12:简体中文8:Язык187:Выбирает язык NProgress. Авто использует язык игры. Новый выбор применяется после выхода из настроек NProgress.21:Внешний вид14:Позиция23:Водяной знак10:Арены35:Базовые подземелья45:Дополнения «Подземелья»33:Бесконечный архив116:Отобразите прогресс на арене на специальном дисплее прогресса.131:Отобразите прогресс в подземельях базовой игры на специальном дисплее.130:Отобразите прогресс в подземельях DLC на специальном дисплее прогресса.197:Перечислите прогресс в достижениях Infinite Archive и самые высокие зарегистрированные забеги в одиночку и в паре.123:Отображайте ход судебного разбирательства на специальном дисплее.39:Одиночные подземелья144:Просматривайте прогресс достижений одиночных подземелий на отдельном экране.183:Отслеживайте личные рекорды Infinite Archive в одиночку и в паре, а также настраивайте журналы мониторинга.18:Испытания39:Отслеживание забегов56:Непрозрачность водяного знака118:Задаёт непрозрачность водяного знака за сведениями о прогрессе.",
    zh = "9:挑战者6:基础6:枣子3:满9:额外的6:古董18:游戏手柄粗体15:游戏手柄灯18:游戏手柄中号6:手写12:键盘粗体12:键盘介质9:一般的12:困难模式18:困难模式 <<1>>12:没有死亡9:普通的6:速度9:三重奏6:未知16:NProgress v<<1>>6:老将83:更改 NProgress 的语言需要重新加载界面。现在重新加载界面吗？15:更改语言？167:• 进度面板会根据屏幕和文字大小自动调整。\
• 可单独调整每个面板上玩家和服务器水印的不透明度。\
• 优化了滚动性能。42:您可以将任何反馈发送至：\
<<1>>71:<<1>>：以极低的内存占用追踪和搜索所有角色的物品。53:<<1>>：在一个插件中集成多种便捷功能。35:感谢您的支持和使用<<1>>！18:<<1>> 的新变化69:最佳进度： |c<<1>>Arc <<2>> · 自行车 <<3>> · 阶段 <<4>>|r59:最佳进度：弧形 <<1>> · 循环 <<2>> · 舞台 <<3>>29:最佳成绩：|c<<1>><<2>>|r20:最佳成绩：<<1>>12:无限档案12:记录最佳78:当监控激活时，记录当前保存的无限存档最佳分数和进度。12:日志开始51:当无限存档监控激活时记录聊天消息。12:日志停止104:当 无尽档案塔 分数监控在完成、退出或禁用进度跟踪后停止时记录聊天消息。41:分数监控处于活动状态：<<1>>。29:新无限存档最佳：<<1>>41:尚未保存<<1>>最佳成绩或进度。64:跑步从SOLO改为DUO。分数和进度跟踪已重新分类。30:已保存最佳<<1>>·<<2>>。24:分数监控已停止。12:跟踪进度108:启用无限存档事件监控，以获取帐户范围内的最佳分数和最高弧度、周期和阶段。12:阿里纳斯18:背景不透明度54:调整竞技场进度显示背景的不透明程度。12:细节级别42:控制显示多少竞技场成就信息。6:字体12:字体大小39:更改竞技场进度文本的大小。48:选择竞技场进度显示所使用的字体。12:水平位置45:向左或向右移动竞技场进度显示。12:显示水印78:显示或隐藏竞技场进度内容后面重复的玩家和服务器水印。12:垂直位置45:向上或向下移动竞技场进度显示。8:|c33f05a6:额外15:竞技场 <<1>>30:正在加载竞技场数据...3:氮2:ND33:没有可用的竞技场数据。2:SR3:TRI1:V21:基础游戏地下城51:向左或向右移动基础地下城进度显示。51:向上或向下移动基础地下城进度显示。8:|c33f05a2:CH13:DLC 地下城50:向左或向右移动 DLC 地下城进度显示。50:向上或向下移动 DLC 地下城进度显示。18:背景不透明度57:调整该地下城进度显示背景的不透明程度。12:细节级别42:控制显示多少地下城成就信息。6:字体12:字体大小48:更改该地下城进度显示的文本大小。51:选择该地下城进度显示所使用的字体。12:水平位置12:显示水印78:显示或隐藏地下城进度内容后面重复的玩家和服务器水印。12:垂直位置6:额外15:地下城 <<1>>3:HM13:HM22:HM30:正在加载地下城数据...3:氮2:ND33:没有可用的地下城数据。2:SR3:TRI1:V17:成就<<1>>/<<2>>18:背景不透明度57:调整无限存档进度显示背景的不透明程度。69:最佳进度： |c<<1>>Arc <<2>> · 自行车 <<3>> · 阶段 <<4>>|r30:最佳成绩：|c72BEEB<<1>>|r12:细节级别45:控制显示多少无限存档成就信息。6:双人6:字体12:字体大小42:更改无限存档进度文本的大小。51:选择无限存档进度显示所使用的字体。14:<<1>> · <<2>>12:水平位置48:向左或向右移动无限存档进度显示。12:无限档案12:无限档案42:没有可用的无限存档成就数据。12:显示水印81:显示或隐藏无限存档进度内容后面重复的玩家和服务器水印。6:单人12:垂直位置48:向上或向下移动无限存档进度显示。8:|c33f05a6:完成3:完3:额21:单人地下城 <<1>>36:正在加载单人地下城数据...6:疯狂3:疯9:受虐狂3:虐39:没有可用的单人地下城数据。6:凶残3:凶15:单人地下城18:背景不透明度57:调整单人地下城进度显示背景的不透明度。12:细节级别48:控制显示多少单人地下城成就信息。6:字体12:字体大小45:更改单人地下城进度文本的大小。51:选择单人地下城进度显示使用的字体。12:水平位置51:向左或向右移动单人地下城进度显示。12:显示水印81:显示或隐藏单人地下城进度内容后重复的玩家和服务器水印。12:垂直位置51:向上或向下移动单人地下城进度显示。8:|c33f05a6:额外11:试用<<1>>3:HM13:HM23:HM32:HM27:正在加载试用数据...3:氮2:ND30:没有可用的试验数据。2:SR3:TRI6:试炼18:背景不透明度51:调整试炼进度显示背景的不透明程度。12:细节级别39:控制显示多少试验成果信息。6:字体12:字体大小36:更改试验进度文本的大小。45:选择试验进度显示所使用的字体。12:水平位置42:向左或向右移动试验进度显示。12:显示水印75:显示或隐藏试炼进度内容后面重复的玩家和服务器水印。12:垂直位置42:向上或向下移动试验进度显示。1:V6:自动7:Deutsch7:English8:Español9:Français9:日本語14:Русский12:简体中文6:语言127:选择 NProgress 使用的语言。选择“自动”时会使用游戏语言。退出 NProgress 设置后将应用新选择。6:外观6:职位6:水印12:阿里纳斯15:基地地下城13:DLC 地下城12:无限档案48:在专用进度显示中列出竞技场进度。63:在专用进度显示中列出基础游戏地下城的进度。53:在专用进度显示中列出 DLC 地下城进度。81:列出无限档案成就进度以及最高记录的单人和双人跑步记录。45:在专用进度显示中列出试验进度。15:单人地下城54:在专用显示中查看单人地下城成就进度。81:跟踪 Infinite Archive 单人和双人个人最佳成绩并配置监控日志。6:试炼12:挑战追踪18:水印不透明度48:设置进度信息背后水印的不透明度。",
}
-- NPROGRESS_LOCALIZATION_DATA_END

local function DecodeActiveLanguage(language)
    local keys = TRANSLATION_KEYS
    local packed = PACKED_TRANSLATIONS and PACKED_TRANSLATIONS[language]
    local unpackedValues = TRANSLATIONS[language]

    -- Release inactive locale payloads before allocating the selected table.
    TRANSLATION_KEYS = nil
    PACKED_TRANSLATIONS = nil

    for storedLanguage in pairs(TRANSLATIONS) do
        if storedLanguage ~= DEFAULT_LANGUAGE and storedLanguage ~= language then
            TRANSLATIONS[storedLanguage] = nil
        end
    end

    if language == DEFAULT_LANGUAGE or unpackedValues or not packed then return end

    local values = {}
    local offset = 1
    for index = 1, #keys do
        local separatorIndex = string.find(packed, ":", offset, true)
        if not separatorIndex then return end

        local valueLength = tonumber(string.sub(packed, offset, separatorIndex - 1))
        if not valueLength then return end

        offset = separatorIndex + 1
        values[keys[index]] = string.sub(packed, offset, offset + valueLength - 1)
        offset = offset + valueLength
    end

    TRANSLATIONS[language] = values
end

local function ResolveLanguage(value)
    local language = string.lower(tostring(value or DEFAULT_LANGUAGE)):gsub("_", "-")
    language = LANGUAGE_ALIASES[language] or language
    if not SUPPORTED_LANGUAGES[language] then
        local prefix = language:match("^([a-z][a-z])")
        language = LANGUAGE_ALIASES[prefix] or prefix
    end
    return SUPPORTED_LANGUAGES[language] and language or nil
end

local function NormalizeLanguage(value)
    return ResolveLanguage(value) or DEFAULT_LANGUAGE
end

local function NormalizeLanguagePreference(value)
    if type(value) ~= "string" or value == "" then
        return DEFAULT_LANGUAGE_PREFERENCE
    end

    if string.lower(value) == DEFAULT_LANGUAGE_PREFERENCE then
        return DEFAULT_LANGUAGE_PREFERENCE
    end

    return ResolveLanguage(value) or DEFAULT_LANGUAGE_PREFERENCE
end

local function InitializeLanguageSettings()
    local defaults = { language = DEFAULT_LANGUAGE_PREFERENCE }
    languageSettings = ZO_SavedVars:NewAccountWide(
        LANGUAGE_SAVED_VARIABLES_NAME,
        LANGUAGE_SAVED_VARIABLES_VERSION,
        nil,
        defaults,
        nil,
        INSTALLATION_WIDE
    )

    return languageSettings
end

local function RequestLanguageSettingsSave()
    local addOnManager = GetAddOnManager and GetAddOnManager()
    if addOnManager and addOnManager.RequestAddOnSavedVariablesPrioritySave then
        addOnManager:RequestAddOnSavedVariablesPrioritySave(NProgress.name or "NProgress")
    end
end

local gameLanguage = NormalizeLanguage(GetCVar and GetCVar("Language.2") or DEFAULT_LANGUAGE)
local languagePreference = DEFAULT_LANGUAGE_PREFERENCE
local activeLanguage = gameLanguage
local initialized = false

local function FormatWithoutEso(text, ...)
    local arguments = { ... }
    return (text:gsub("<<[A-Za-z]?:?(%d+)>>", function(index)
        local value = arguments[tonumber(index)]
        return value == nil and "" or tostring(value)
    end))
end

function Lexicon.NormalizeLanguage(value) return NormalizeLanguage(value) end
function Lexicon.GetLanguage() return activeLanguage end
function Lexicon.GetGameLanguage() return gameLanguage end
function Lexicon.IsSupportedLanguage(value) return ResolveLanguage(value) ~= nil end
function Lexicon.Initialize()
    if initialized then return activeLanguage end

    local currentSettings = InitializeLanguageSettings()
    languagePreference = NormalizeLanguagePreference(currentSettings.language)
    currentSettings.language = languagePreference
    languageSettings = currentSettings
    activeLanguage = languagePreference == DEFAULT_LANGUAGE_PREFERENCE and gameLanguage or languagePreference
    DecodeActiveLanguage(activeLanguage)
    initialized = true

    for index = 1, #refreshCallbacks do
        refreshCallbacks[index]()
    end
    refreshCallbacks = {}
    return activeLanguage
end
function Lexicon.RegisterRefreshCallback(callback)
    if type(callback) ~= "function" then return end
    if initialized then
        callback()
    else
        callback()
        refreshCallbacks[#refreshCallbacks + 1] = callback
    end
end
function Lexicon.LocalizedList(definitions)
    local values = {}
    Lexicon.RegisterRefreshCallback(function()
        for index, definition in ipairs(definitions) do
            if type(definition) == "table" then
                values[index] = Lexicon.Get(Unpack(definition))
            else
                values[index] = Lexicon.Get(definition)
            end
        end
    end)
    return values
end
function Lexicon.RegisterTableField(values, fieldName, definitions)
    Lexicon.RegisterRefreshCallback(function()
        for index, definition in ipairs(definitions) do
            if type(definition) == "table" then
                values[index][fieldName] = Lexicon.Get(Unpack(definition))
            else
                values[index][fieldName] = Lexicon.Get(definition)
            end
        end
    end)
end
function Lexicon.GetLanguagePreference()
    local savedPreference = initialized
        and NormalizeLanguagePreference(languageSettings.language)
        or DEFAULT_LANGUAGE_PREFERENCE
    if savedPreference ~= languagePreference then
        languagePreference = savedPreference
    end
    return languagePreference
end
function Lexicon.GetLanguagePreferenceDefault() return DEFAULT_LANGUAGE_PREFERENCE end
function Lexicon.NormalizeLanguagePreference(value) return NormalizeLanguagePreference(value) end
function Lexicon.IsLanguagePreference(value)
    return type(value) == "string"
        and (string.lower(value) == DEFAULT_LANGUAGE_PREFERENCE or ResolveLanguage(value) ~= nil)
end
function Lexicon.SetLanguagePreference(value)
    local normalizedValue = NormalizeLanguagePreference(value)
    if not initialized then return false end

    languageSettings.language = normalizedValue
    languagePreference = normalizedValue
    RequestLanguageSettingsSave()

    return languageSettings.language == normalizedValue
end
function Lexicon.GetLanguageChoices()
    local choices = {}
    for index, value in ipairs(LANGUAGE_CHOICES) do choices[index] = value end
    return choices
end
function Lexicon.GetLanguageChoiceNames()
    local names = {}
    for index, key in ipairs(LANGUAGE_CHOICE_KEYS) do names[index] = Lexicon.Get(key) end
    return names
end
function Lexicon.Get(key, ...)
    local languageTable = TRANSLATIONS[activeLanguage] or TRANSLATIONS[DEFAULT_LANGUAGE]
    local text = languageTable[key] or TRANSLATIONS[DEFAULT_LANGUAGE][key] or tostring(key)
    if select("#", ...) == 0 then return text end
    if zo_strformat then return zo_strformat(text, ...) end
    return FormatWithoutEso(text, ...)
end

Lexicon.SupportedLanguages = SUPPORTED_LANGUAGES
Lexicon.Translations = TRANSLATIONS
NProgress.Lexicon = Lexicon
NProgress.L = Lexicon.Get
