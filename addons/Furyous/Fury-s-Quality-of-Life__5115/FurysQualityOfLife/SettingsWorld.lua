-- Fury's Quality of Life - settings page, the group "World and game": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local Text = GetString
local Box, On, Sub, Note, OtherAddons = P.Box, P.On, P.Sub, P.Note, P.OtherAddons
local Switch, Tick, TickOn, Saved, Under, Button = P.Switch, P.Tick, P.TickOn, P.Saved, P.Under, P.Button
local HalfButton, SoundDrop, Unless = P.HalfButton, P.SoundDrop, P.Unless

-- The side panel's "which banker" (and so on) lists.
function QOL.AssistantSetting(key, title)
    local kind
    for _, k in ipairs(QOL.ASSISTANTS) do
        if k.key == key then kind = k end
    end
    local list = QOL.assistantChoices[kind.key]
    local field = "panel_" .. key
    return { type = "dropdown", name = title,
        tooltip = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_WHICH_ASSISTANT_THE_SIDE_PANEL_SUMMONS), QOL.Lower(title)),
        choices = list.names, choicesValues = list.values,
        reference = "FurysQualityOfLife_Assist_" .. key,
        disabled = function() return #list.values <= 2 end,
        getFunc = function() return QOL.SV()[field] or 0 end,
        setFunc = function(value) QOL.SV()[field] = value; QOL.RefreshSidePanel() end,
        default = 0 }
end

local function SurveySortDrop(field, name, tip, default)
    return Under("surveys", Saved(field, { type = "dropdown", name = name, tooltip = tip,
        choices = { Text(SI_FURYSQUALITYOFLIFE_ZONE_NAME), Text(SI_FURYSQUALITYOFLIFE_KINDS_OF_SURVEY),
            Text(SI_FURYSQUALITYOFLIFE_SURVEY_REPORTS), Text(SI_FURYSQUALITYOFLIFE_TREASURE_MAPS) },
        choicesValues = { "name", "kinds", "surveys", "maps" }, default = default }, QOL.RefreshSurveys))
end

-- Ideas from Kyzderp's Derps by Kyzeragon (credited on the ESOUI page only)
function B.Rapport()
    return Box(Text(SI_FURYSQUALITYOFLIFE_COMPANION_RAPPORT), On("rapportLines"), {
        Switch("rapportLines", Text(SI_FURYSQUALITYOFLIFE_SAY_IN_CHAT_WHEN_RAPPORT_CHANGES),
            Text(SI_FURYSQUALITYOFLIFE_ONE_CHAT_LINE_EACH_TIME_YOUR_2), QOL.RefreshRapport),
        Under("rapportLines", TickOn("rapportTotal", Text(SI_FURYSQUALITYOFLIFE_SHOW_THE_NEW_TOTAL_AND_LEVEL),
            Text(SI_FURYSQUALITYOFLIFE_ADDS_YOUR_COMPANION_S_RAPPORT_NOW))),
    })
end

function B.Fishing()
    return Box(Text(SI_FURYSQUALITYOFLIFE_FISHING),
        On("fishAlert", "fishBait", "fishBagWarn", "fishRare", "filletButton", "autoFillet"), {
        Switch("fishAlert", Text(SI_FURYSQUALITYOFLIFE_BITE_ALERT),
            Text(SI_FURYSQUALITYOFLIFE_PLAYS_A_SOUND_AND_FLASHES_FISH_2), QOL.RefreshFishing),
        SoundDrop("fishSound", Text(SI_FURYSQUALITYOFLIFE_BITE_ALERT_SOUND),
            Text(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_BITE_ALERT_PLAYS), "DUEL_START"),
        Button(Text(SI_FURYSQUALITYOFLIFE_TRY_THE_ALERT), Text(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE),
            QOL.FishAlert),
        Switch("fishBait", Text(SI_FURYSQUALITYOFLIFE_CHOOSE_THE_RIGHT_BAIT),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LOOK_AT_A_FISHING_2), QOL.RefreshFishing),
        Switch("fishBagWarn", Text(SI_FURYSQUALITYOFLIFE_BAG_NEARLY_FULL_WARNING),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_A_FISH_BITES_AND_YOUR), QOL.RefreshFishing),
        Switch("fishRare", Text(SI_FURYSQUALITYOFLIFE_RARE_FISH_CALLOUT),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_A_RARE_FISH_THE_KIND), QOL.RefreshFishing),
        Switch("filletButton", Text(SI_FURYSQUALITYOFLIFE_FILLET_ALL_BUTTON),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_FILLET_ALL_UNDER_YOUR_WEAPONS), QOL.RefreshOpenAllButtons),
        Switch("autoFillet", Text(SI_FURYSQUALITYOFLIFE_AUTO_FILLET),
            Text(SI_FURYSQUALITYOFLIFE_FILLETS_EACH_FISH_AS_IT_LANDS), QOL.RefreshAutoFillet),
        Button(Text(SI_FURYSQUALITYOFLIFE_FILLET_ALL_2), Text(SI_FURYSQUALITYOFLIFE_FILLETS_EVERY_FISH_IN_YOUR_BAG),
            QOL.FilletAll),
        QOL.Theme.ChatLines("fishing"),
    })
end

function B.HouseEditor()
    return Box(Text(SI_FURYSQUALITYOFLIFE_HE_TITLE), On("houseEditor"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_HE_DESC)),
        Switch("houseEditor", Text(SI_FURYSQUALITYOFLIFE_HE_TITLE), Text(SI_FURYSQUALITYOFLIFE_HE_SWITCH_TIP),
            function() QOL.RefreshHouseEditor(); QOL.RefreshSidePanel() end),
        Under("houseEditor", TickOn("heWithEditor", Text(SI_FURYSQUALITYOFLIFE_HE_WITH_EDITOR),
            Text(SI_FURYSQUALITYOFLIFE_HE_WITH_EDITOR_TIP))),
        Button(Text(SI_FURYSQUALITYOFLIFE_HE_OPEN), Text(SI_FURYSQUALITYOFLIFE_HE_OPEN_TIP), QOL.ToggleHouseEditor),
    })
end

-- Buttons only, nothing runs until pressed (HouseLights.lua).
function B.HouseLights()
    return Box(Text(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS), nil, {
        Note(Text(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_DESC)),
        Note(Text(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_PANEL_NOTE)),
        Button(Text(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_ON_NOW), Text(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_ON_TIP),
            QOL.HouseLightsOn),
        Button(Text(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_OFF_NOW), Text(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_OFF_TIP),
            QOL.HouseLightsOff),
        Saved("houseMatRange", { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_HOUSE_MAT_RANGE),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_HOUSE_MAT_RANGE_TIP),
            choices = { Text(SI_FURYSQUALITYOFLIFE_HOUSE_MAT_ALL), Text(SI_FURYSQUALITYOFLIFE_HOUSE_MAT_CLOSE),
            Text(SI_FURYSQUALITYOFLIFE_HOUSE_MAT_MID), Text(SI_FURYSQUALITYOFLIFE_HOUSE_MAT_FAR) },
            choicesValues = { 0, 1, 2, 3 }, default = 0 }, QOL.RefreshSidePanel),
    })
end

-- Nothing runs until the key or button is pressed, Safe fall until switched on (Fly.lua).
function B.Housefly()
    return Box(Text(SI_FURYSQUALITYOFLIFE_FLY), nil, {
        Note(Text(SI_FURYSQUALITYOFLIFE_FLY_DESC)),
        Note(zo_strformat(Text(SI_FURYSQUALITYOFLIFE_FLY_ITEMS), QOL.FlyRideNames())),
        Note(Text(SI_FURYSQUALITYOFLIFE_FLY_HOW)),
        Button(Text(SI_FURYSQUALITYOFLIFE_FLY_NOW), Text(SI_FURYSQUALITYOFLIFE_FLY_NOW_TIP), QOL.ToggleFly),
        Switch("safeFall", Text(SI_FURYSQUALITYOFLIFE_SAFE_FALL), Text(SI_FURYSQUALITYOFLIFE_SAFE_FALL_TIP),
            QOL.RefreshSafeFall),
    })
end

function B.Leads()
    return Box(Text(SI_FURYSQUALITYOFLIFE_LEADS), On("leads"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_A_WINDOW_WITH_EVERY_ANTIQUITY_LEAD_ZONE)),
        Tick("leads", Text(SI_FURYSQUALITYOFLIFE_LEADS_WINDOW), Text(SI_FURYSQUALITYOFLIFE_LETS_FQOL_LEADS_THE_KEY_AND)),
        Under("leads", HalfButton(Text(SI_LIBFURY_W_OPEN_THE_WINDOW),
            Text(SI_FURYSQUALITYOFLIFE_OPENS_THE_LEADS_WINDOW_FQOL_LEADS), QOL.ToggleLeads)),
        Under("leads", HalfButton(Text(SI_FURYSQUALITYOFLIFE_RESET_PLACE_AND_SIZE),
            Text(SI_FURYSQUALITYOFLIFE_PUTS_THE_WINDOW_BACK_IN_THE_2), QOL.ResetLeadsSpot)),
        OtherAddons(),
    })
end

-- The same two buttons as on top of the game's settings page.
function P.MoveButtons()
    return HalfButton(Text(SI_FURYSQUALITYOFLIFE_MOVE_MY_WINDOWS), Text(SI_FURYSQUALITYOFLIFE_CLOSES_THE_SETTINGS_AND_SHOWS_EVERY),
            QOL.StartMoving),
        HalfButton(Text(SI_FURYSQUALITYOFLIFE_RESET_PLACES), Text(SI_FURYSQUALITYOFLIFE_PUTS_EVERY_QUALITY_OF_LIFE_WINDOW),
            QOL.ResetPlaces)
end

function B.MoveWindows()
    return Box(Text(SI_FURYSQUALITYOFLIFE_MOVE_MY_WINDOWS), nil,
        { Note(Text(SI_FURYSQUALITYOFLIFE_CLOSES_THE_SETTINGS_AND_SHOWS_EVERY)), P.MoveButtons() })
end

-- The three lights CommandCenter.lua offers.
function B.CommandCenter()
    return Box(Text(SI_FURYSQUALITYOFLIFE_CC_LIGHTS), nil, {
        Note(Text(SI_FURYSQUALITYOFLIFE_CC_LIGHTS_TEXT)),
        Note(Text(SI_FURYSQUALITYOFLIFE_LIGHTS_WHILE_THE_GAME_S_COMBAT), Text(SI_FURYSQUALITYOFLIFE_COMBAT_LOG_ON)),
        Note(Text(SI_FURYSQUALITYOFLIFE_ONE_LIGHT_FOR_ANYTHING_IN_THIS), Text(SI_FURYSQUALITYOFLIFE_QUALITY_OF_LIFE_NEEDS_YOU)),
        Note(Text(SI_FURYSQUALITYOFLIFE_GF_CC_TIP), Text(SI_FURYSQUALITYOFLIFE_GF_CC_NAME)),
    })
end

function B.SidePanel()
    return Box(Text(SI_FURYSQUALITYOFLIFE_SIDE_PANEL), On("panelOn"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_SIX_BUTTONS_ON_THE_GAME_SCREEN)),
        Note(Text(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_PANEL_GUIDE)),
        Note(Text(SI_FURYSQUALITYOFLIFE_PANEL_FEATURES_GUIDE)),
        Switch("panelOn", Text(SI_FURYSQUALITYOFLIFE_SIDE_PANEL), Text(SI_FURYSQUALITYOFLIFE_SHOWS_THE_SIDE_PANEL_ON_THE),
            QOL.RefreshSidePanel),
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHICH_ASSISTANT)),
        QOL.AssistantSetting("armorer", Text(SI_FURYSQUALITYOFLIFE_ARMORER)),
        QOL.AssistantSetting("banker", Text(SI_FURYSQUALITYOFLIFE_BANKER)),
        QOL.AssistantSetting("merchant", Text(SI_FURYSQUALITYOFLIFE_MERCHANT)),
        QOL.AssistantSetting("ragpicker", Text(SI_FURYSQUALITYOFLIFE_RAGPICKER)),
        QOL.AssistantSetting("smuggler", Text(SI_FURYSQUALITYOFLIFE_SMUGGLER)),
    })
end

local function SurveyList()
    return {
        Note(Text(SI_FURYSQUALITYOFLIFE_A_SMALL_LIST_ON_SCREEN_OF_EVERY)),
        Tick("surveys", Text(SI_FURYSQUALITYOFLIFE_SHOW_THE_SURVEY_MAPS_LIST),
            Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_LIST_ON_BAG_ONLY),
            function() QOL.SV().surveysShown = true; QOL.RefreshSurveys() end),
        Under("surveys", Tick("surveysWorldMap", Text(SI_FURYSQUALITYOFLIFE_ALSO_SHOW_IT_WITH_THE_WORLD),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_THE_LIST_WHILE_THE_WORLD), QOL.RefreshSurveys)),
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_COUNTS)),
        Under("surveys", Tick("surveysBank", Text(SI_FURYSQUALITYOFLIFE_COUNT_THE_BANK_TOO),
            Text(SI_FURYSQUALITYOFLIFE_ADDS_THE_SURVEY_REPORTS_AND_MAPS), QOL.RefreshSurveys)),
        Under("surveys", Tick("surveysAlts", Text(SI_FURYSQUALITYOFLIFE_COUNT_MY_OTHER_CHARACTERS_TOO),
            Text(SI_FURYSQUALITYOFLIFE_ADDS_THE_SURVEY_REPORTS_AND_MAPS_2), QOL.RefreshSurveys)),
        Under("surveys", TickOn("surveysShowSurveys", Text(SI_FURYSQUALITYOFLIFE_ZONES_WITH_SURVEY_REPORTS),
            Text(SI_FURYSQUALITYOFLIFE_LISTS_ZONES_YOU_HOLD_SURVEY_REPORTS), QOL.RefreshSurveys)),
        Under("surveys", TickOn("surveysShowMaps", Text(SI_FURYSQUALITYOFLIFE_ZONES_WITH_TREASURE_MAPS),
            Text(SI_FURYSQUALITYOFLIFE_LISTS_ZONES_YOU_HOLD_TREASURE_MAPS), QOL.RefreshSurveys)),
    }
end

local function SurveyOrder()
    return {
        Sub(Text(SI_FURYSQUALITYOFLIFE_ORDER_AND_TEXT)),
        Under("surveys", TickOn("surveysHereFirst", Text(SI_FURYSQUALITYOFLIFE_THE_ZONE_YOU_ARE_IN_FIRST),
            Text(SI_FURYSQUALITYOFLIFE_PUTS_THE_ZONE_YOU_ARE_IN), QOL.RefreshSurveys)),
        SurveySortDrop("surveysSortBy", Text(SI_FURYSQUALITYOFLIFE_SORT_BY),
            Text(SI_FURYSQUALITYOFLIFE_THE_ORDER_OF_THE_LIST_NUMBERS), "name"),
        SurveySortDrop("surveysThenBy", Text(SI_FURYSQUALITYOFLIFE_THEN_BY),
            Text(SI_FURYSQUALITYOFLIFE_THE_ORDER_FOR_ZONES_THAT_ARE), "surveys"),
        Under("surveys", Saved("surveysFormat", { type = "editbox", name = Text(SI_FURYSQUALITYOFLIFE_LINE_FORMAT),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_HOW_EACH_ZONE_S_LINE_READS) }, QOL.RefreshSurveys)),
    }
end

local function SurveyAlerts()
    return {
        Sub(Text(SI_FURYSQUALITYOFLIFE_AT_A_SURVEY_SPOT)),
        Under("surveys", TickOn("surveysCounter", Text(SI_FURYSQUALITYOFLIFE_NODE_COUNTER),
            Text(SI_FURYSQUALITYOFLIFE_AFTER_YOU_USE_A_SURVEY_REPORT), QOL.RefreshSurveys)),
        Under("surveys", Saved("surveysAlertWhen", { type = "dropdown",
            name = Text(SI_FURYSQUALITYOFLIFE_ALERT_ON_YOUR_LAST_REPORT_FOR),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_WHEN_THE_ALERT_COMES_ON_THE),
            choices = { Text(SI_FURYSQUALITYOFLIFE_ON_THE_FIRST_NODE), Text(SI_FURYSQUALITYOFLIFE_ON_THE_LAST_NODE) },
            choicesValues = { "first", "last" }, default = "last" })),
        Under("surveys", Tick("surveysAlertScreen", Text(SI_FURYSQUALITYOFLIFE_ALERT_ON_SCREEN),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_LAST_SURVEY_FOR_THIS_SPOT))),
        Under("surveys", Tick("surveysAlertSound", Text(SI_FURYSQUALITYOFLIFE_ALERT_SOUND),
            Text(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_BELOW_STARTS_TURNED))),
        Under("surveys", SoundDrop("surveysSound", Text(SI_LIBFURY_W_SOUND), Text(SI_FURYSQUALITYOFLIFE_THE_ALERT_S_SOUND),
            "NEW_NOTIFICATION")),
        Button(Text(SI_FURYSQUALITYOFLIFE_TRY_THE_ALERT), Text(SI_FURYSQUALITYOFLIFE_SHOWS_THE_ON_SCREEN_ALERT_AND),
            QOL.TrySurveyAlert),
        OtherAddons(Text(SI_FURYSQUALITYOFLIFE_IF_ANOTHER_ADDON_OF_YOURS_SHOWS)),
    }
end

function B.SurveyMaps()
    return Box(Text(SI_FURYSQUALITYOFLIFE_SURVEY_MAPS), On("surveys"), SurveyList(), SurveyOrder(), SurveyAlerts())
end
