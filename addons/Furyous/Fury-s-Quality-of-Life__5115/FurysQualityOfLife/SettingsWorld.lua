-- Fury's Quality of Life - settings page, the group "World and game": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local G = GetString
local Box, On, Sub, Note, OtherAddons, Cmd = P.Box, P.On, P.Sub, P.Note, P.OtherAddons, P.Cmd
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
        tooltip = zo_strformat(G(SI_FURYSQUALITYOFLIFE_WHICH_ASSISTANT_THE_SIDE_PANEL_SUMMONS), QOL.Lower(title)),
        choices = list.names, choicesValues = list.values,
        reference = "FurysQualityOfLife_Assist_" .. key,
        disabled = function() return #list.values <= 2 end,
        getFunc = function() return QOL.SV()[field] or 0 end,
        setFunc = function(value) QOL.SV()[field] = value; QOL.RefreshSidePanel() end,
        default = 0 }
end

local function ChatTabDrop(slot, name)
    return Under("chatWindows", { type = "dropdown", name = name, reference = "FurysQualityOfLife_ChatWin" .. slot,
        tooltip = G(SI_FURYSQUALITYOFLIFE_THE_CHAT_TAB_THIS_WINDOW_COPIES),
        choices = QOL.chatTabChoices, choicesValues = QOL.chatTabValues, default = "",
        getFunc = function() return QOL.SV().chatWinTabs[slot] end,
        setFunc = function(value)
            QOL.SV().chatWinTabs[slot] = value
            QOL.RefreshChatWindows()
        end })
end

local function SurveySortDrop(field, name, tip, default)
    return Under("surveys", Saved(field, { type = "dropdown", name = name, tooltip = tip,
        choices = { G(SI_FURYSQUALITYOFLIFE_ZONE_NAME), G(SI_FURYSQUALITYOFLIFE_KINDS_OF_SURVEY),
            G(SI_FURYSQUALITYOFLIFE_SURVEY_REPORTS), G(SI_FURYSQUALITYOFLIFE_TREASURE_MAPS) },
        choicesValues = { "name", "kinds", "surveys", "maps" }, default = default }, QOL.RefreshSurveys))
end

local function ChatTabs()
    return {
        Note(G(SI_FURYSQUALITYOFLIFE_SHOW_CHAT_TABS_IN_THEIR_OWN_WINDOWS)),
        Note(G(SI_FURYSQUALITYOFLIFE_A_WINDOW_CAN_ONLY_COPY_A), G(SI_FURYSQUALITYOFLIFE_FIRST_MAKE_THE_TABS)),
        Switch("chatWindows", G(SI_FURYSQUALITYOFLIFE_SHOW_CHAT_WINDOWS),
            G(SI_FURYSQUALITYOFLIFE_TURNS_THE_CHAT_WINDOWS_ON_PICK), QOL.RefreshChatWindows),
        Sub(G(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        ChatTabDrop(1, G(SI_FURYSQUALITYOFLIFE_WINDOW_1)),
        ChatTabDrop(2, G(SI_FURYSQUALITYOFLIFE_WINDOW_2)),
        ChatTabDrop(3, G(SI_FURYSQUALITYOFLIFE_WINDOW_3)),
    }
end

local function ChatLook()
    return {
        Sub(G(SI_FURYSQUALITYOFLIFE_WHEN_IT_SHOWS)),
        Under("chatWindows", TickOn("chatWinFade", G(SI_FURYSQUALITYOFLIFE_FADE_WHEN_IDLE),
            G(SI_FURYSQUALITYOFLIFE_LIKE_THE_GAME_S_CHAT_THE), QOL.RefreshChatWindows)),
        Sub(G(SI_FURYSQUALITYOFLIFE_HISTORY)),
        Under("chatWindows", { type = "slider", name = G(SI_FURYSQUALITYOFLIFE_HOURS_TO_KEEP),
            tooltip = G(SI_FURYSQUALITYOFLIFE_LINES_FROM_THIS_MANY_HOURS_BACK), min = 0, max = 48, step = 1,
            getFunc = function() return QOL.SV().chatWinHours end,
            setFunc = function(value) QOL.SetChatWinHours(value) end, default = 3 }),
        Sub(G(SI_LIBFURY_W_LOOK)),
        Under("chatWindows", Tick("chatWinMatch", G(SI_FURYSQUALITYOFLIFE_MATCH_THE_MAIN_CHAT),
            G(SI_FURYSQUALITYOFLIFE_THE_BACKGROUND_LOOKS_LIKE_YOUR_MAIN), QOL.RefreshChatWindows)),
        Unless(function() return not QOL.SV().chatWindows or QOL.SV().chatWinMatch end, Saved("chatWinDark", {
            type = "slider", name = G(SI_FURYSQUALITYOFLIFE_BACKGROUND_DARKNESS),
            tooltip = G(SI_FURYSQUALITYOFLIFE_HOW_DARK_THE_CHAT_WINDOWS_ARE), min = 0, max = 100, step = 5,
            default = 0 }, QOL.RefreshChatWindows)),
        Under("chatWindows", Tick("chatWinLock", G(SI_FURYSQUALITYOFLIFE_LOCK_WINDOWS),
            G(SI_FURYSQUALITYOFLIFE_STOPS_MOVING_AND_RESIZING_THE_CHAT), QOL.RefreshChatWindows)),
        Under("chatWindows", Button(G(SI_FURYSQUALITYOFLIFE_RESET_WINDOW_SPOTS),
            G(SI_FURYSQUALITYOFLIFE_PUTS_EVERY_CHAT_WINDOW_BACK_IN), QOL.ResetChatWindowSpots)),
        OtherAddons(),
    }
end

function B.ChatWindows()
    return Box(G(SI_FURYSQUALITYOFLIFE_CHAT_WINDOWS), On("chatWindows"), ChatTabs(), ChatLook())
end

-- Ideas from Kyzderp's Derps by Kyzeragon (credited on the ESOUI page only)
function B.Rapport()
    return Box(G(SI_FURYSQUALITYOFLIFE_COMPANION_RAPPORT), On("rapportLines"), {
        Switch("rapportLines", G(SI_FURYSQUALITYOFLIFE_SAY_IN_CHAT_WHEN_RAPPORT_CHANGES),
            G(SI_FURYSQUALITYOFLIFE_ONE_CHAT_LINE_EACH_TIME_YOUR_2), QOL.RefreshRapport),
        Under("rapportLines", TickOn("rapportTotal", G(SI_FURYSQUALITYOFLIFE_SHOW_THE_NEW_TOTAL_AND_LEVEL),
            G(SI_FURYSQUALITYOFLIFE_ADDS_YOUR_COMPANION_S_RAPPORT_NOW))),
    })
end

function B.Fishing()
    return Box(G(SI_FURYSQUALITYOFLIFE_FISHING),
        On("fishAlert", "fishBait", "fishBagWarn", "fishRare", "filletButton", "autoFillet"), {
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_FILLET_FILLET_EVERY_FISH_IN),
        Switch("fishAlert", G(SI_FURYSQUALITYOFLIFE_BITE_ALERT),
            G(SI_FURYSQUALITYOFLIFE_PLAYS_A_SOUND_AND_FLASHES_FISH_2), QOL.RefreshFishing),
        SoundDrop("fishSound", G(SI_FURYSQUALITYOFLIFE_BITE_ALERT_SOUND),
            G(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_BITE_ALERT_PLAYS), "DUEL_START"),
        Button(G(SI_FURYSQUALITYOFLIFE_TRY_THE_ALERT), G(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE),
            QOL.FishAlert),
        Switch("fishBait", G(SI_FURYSQUALITYOFLIFE_CHOOSE_THE_RIGHT_BAIT),
            G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LOOK_AT_A_FISHING_2), QOL.RefreshFishing),
        Switch("fishBagWarn", G(SI_FURYSQUALITYOFLIFE_BAG_NEARLY_FULL_WARNING),
            G(SI_FURYSQUALITYOFLIFE_WHEN_A_FISH_BITES_AND_YOUR), QOL.RefreshFishing),
        Switch("fishRare", G(SI_FURYSQUALITYOFLIFE_RARE_FISH_CALLOUT),
            G(SI_FURYSQUALITYOFLIFE_WHEN_A_RARE_FISH_THE_KIND), QOL.RefreshFishing),
        Switch("filletButton", G(SI_FURYSQUALITYOFLIFE_FILLET_ALL_BUTTON),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_FILLET_ALL_UNDER_YOUR_WEAPONS), QOL.RefreshOpenAllButtons),
        Switch("autoFillet", G(SI_FURYSQUALITYOFLIFE_AUTO_FILLET),
            G(SI_FURYSQUALITYOFLIFE_FILLETS_EACH_FISH_AS_IT_LANDS), QOL.RefreshAutoFillet),
        Button(G(SI_FURYSQUALITYOFLIFE_FILLET_ALL_2), G(SI_FURYSQUALITYOFLIFE_FILLETS_EVERY_FISH_IN_YOUR_BAG),
            QOL.FilletAll),
        QOL.Theme.ChatLines("fishing"),
    })
end

-- An addon of its own in the same download, for addon authors. OptionalDependsOn loads it before this one.
function B.AddonChecker()
    local checker = FurysQualityOfLifeChecker
    local list = { Note(G(SI_FURYSQUALITYOFLIFE_CHECKER_DESC)) }
    if checker then
        list[2] = Cmd(SI_FURYSQUALITYOFLIFE_CHECKER_SLASH)
        list[3] = Button(G(SI_LIBFURY_W_OPEN_THE_WINDOW), G(SI_FURYSQUALITYOFLIFE_CHECKER_OPEN_TIP), checker.ToggleWindow)
    else
        list[2] = Note(G(SI_FURYSQUALITYOFLIFE_CHECKER_IS_OFF))
    end
    return Box(G(SI_FURYSQUALITYOFLIFE_CHECKER), function() return checker ~= nil end, list)
end

function B.HouseEditor()
    return Box(G(SI_FURYSQUALITYOFLIFE_HE_TITLE), On("houseEditor"), {
        Note(G(SI_FURYSQUALITYOFLIFE_HE_DESC)),
        Cmd(SI_FURYSQUALITYOFLIFE_HE_SLASH),
        Switch("houseEditor", G(SI_FURYSQUALITYOFLIFE_HE_TITLE), G(SI_FURYSQUALITYOFLIFE_HE_SWITCH_TIP),
            function() QOL.RefreshHouseEditor(); QOL.RefreshSidePanel() end),
        Under("houseEditor", TickOn("heWithEditor", G(SI_FURYSQUALITYOFLIFE_HE_WITH_EDITOR),
            G(SI_FURYSQUALITYOFLIFE_HE_WITH_EDITOR_TIP))),
        Button(G(SI_FURYSQUALITYOFLIFE_HE_OPEN), G(SI_FURYSQUALITYOFLIFE_HE_OPEN_TIP), QOL.ToggleHouseEditor),
    })
end

-- Buttons only, nothing runs until pressed (HouseLights.lua).
function B.HouseLights()
    return Box(G(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS), nil, {
        Note(G(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_DESC)),
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_LIGHTS_TURN_ON_EVERY_LIGHT),
        Note(G(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_PANEL_NOTE)),
        Button(G(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_ON_NOW), G(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_ON_TIP),
            QOL.HouseLightsOn),
        Button(G(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_OFF_NOW), G(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_OFF_TIP),
            QOL.HouseLightsOff),
        Saved("houseMatRange", { type = "dropdown", name = G(SI_FURYSQUALITYOFLIFE_HOUSE_MAT_RANGE),
            tooltip = G(SI_FURYSQUALITYOFLIFE_HOUSE_MAT_RANGE_TIP),
            choices = { G(SI_FURYSQUALITYOFLIFE_HOUSE_MAT_ALL), G(SI_FURYSQUALITYOFLIFE_HOUSE_MAT_CLOSE),
            G(SI_FURYSQUALITYOFLIFE_HOUSE_MAT_MID), G(SI_FURYSQUALITYOFLIFE_HOUSE_MAT_FAR) },
            choicesValues = { 0, 1, 2, 3 }, default = 0 }, QOL.RefreshSidePanel),
    })
end

-- Nothing runs until the key or button is pressed, Safe fall until switched on (Fly.lua).
function B.Housefly()
    return Box(G(SI_FURYSQUALITYOFLIFE_FLY), On("safeFall"), {
        Note(G(SI_FURYSQUALITYOFLIFE_FLY_DESC)),
        Note(zo_strformat(G(SI_FURYSQUALITYOFLIFE_FLY_ITEMS), QOL.FlyRideNames())),
        Note(G(SI_FURYSQUALITYOFLIFE_FLY_HOW)),
        Cmd(SI_FURYSQUALITYOFLIFE_FLY_CMD),
        Button(G(SI_FURYSQUALITYOFLIFE_FLY_NOW), G(SI_FURYSQUALITYOFLIFE_FLY_NOW_TIP), QOL.ToggleFly),
        Switch("safeFall", G(SI_FURYSQUALITYOFLIFE_SAFE_FALL), G(SI_FURYSQUALITYOFLIFE_SAFE_FALL_TIP),
            QOL.RefreshSafeFall),
    })
end

function B.Leads()
    return Box(G(SI_FURYSQUALITYOFLIFE_LEADS), On("leads"), {
        Note(G(SI_FURYSQUALITYOFLIFE_A_WINDOW_WITH_EVERY_ANTIQUITY_LEAD_ZONE)),
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_LEADS_OPEN_OR_CLOSE_THE),
        Tick("leads", G(SI_FURYSQUALITYOFLIFE_LEADS_WINDOW), G(SI_FURYSQUALITYOFLIFE_LETS_FQOL_LEADS_THE_KEY_AND)),
        Under("leads", HalfButton(G(SI_LIBFURY_W_OPEN_THE_WINDOW),
            G(SI_FURYSQUALITYOFLIFE_OPENS_THE_LEADS_WINDOW_FQOL_LEADS), QOL.ToggleLeads)),
        Under("leads", HalfButton(G(SI_FURYSQUALITYOFLIFE_RESET_PLACE_AND_SIZE),
            G(SI_FURYSQUALITYOFLIFE_PUTS_THE_WINDOW_BACK_IN_THE_2), QOL.ResetLeadsSpot)),
        OtherAddons(),
    })
end

function B.SidePanel()
    return Box(G(SI_FURYSQUALITYOFLIFE_SIDE_PANEL), On("panelOn"), {
        Note(G(SI_FURYSQUALITYOFLIFE_SIX_BUTTONS_ON_THE_GAME_SCREEN)),
        Note(G(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_PANEL_GUIDE)),
        Note(G(SI_FURYSQUALITYOFLIFE_PANEL_FEATURES_GUIDE)),
        Switch("panelOn", G(SI_FURYSQUALITYOFLIFE_SIDE_PANEL), G(SI_FURYSQUALITYOFLIFE_SHOWS_THE_SIDE_PANEL_ON_THE),
            QOL.RefreshSidePanel),
        Sub(G(SI_FURYSQUALITYOFLIFE_WHICH_ASSISTANT)),
        QOL.AssistantSetting("armorer", G(SI_FURYSQUALITYOFLIFE_ARMORER)),
        QOL.AssistantSetting("banker", G(SI_FURYSQUALITYOFLIFE_BANKER)),
        QOL.AssistantSetting("merchant", G(SI_FURYSQUALITYOFLIFE_MERCHANT)),
        QOL.AssistantSetting("ragpicker", G(SI_FURYSQUALITYOFLIFE_RAGPICKER)),
        QOL.AssistantSetting("smuggler", G(SI_FURYSQUALITYOFLIFE_SMUGGLER)),
    })
end

local function SurveyList()
    return {
        Note(G(SI_FURYSQUALITYOFLIFE_A_SMALL_LIST_ON_SCREEN_OF_EVERY)),
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_SURVEYS_SHOW_OR_HIDE_THE),
        Tick("surveys", G(SI_FURYSQUALITYOFLIFE_SHOW_THE_SURVEY_MAPS_LIST),
            G(SI_FURYSQUALITYOFLIFE_TURNS_THE_LIST_ON_BAG_ONLY),
            function() QOL.SV().surveysShown = true; QOL.RefreshSurveys() end),
        Under("surveys", Tick("surveysWorldMap", G(SI_FURYSQUALITYOFLIFE_ALSO_SHOW_IT_WITH_THE_WORLD),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_THE_LIST_WHILE_THE_WORLD), QOL.RefreshSurveys)),
        Sub(G(SI_FURYSQUALITYOFLIFE_WHAT_IT_COUNTS)),
        Under("surveys", Tick("surveysBank", G(SI_FURYSQUALITYOFLIFE_COUNT_THE_BANK_TOO),
            G(SI_FURYSQUALITYOFLIFE_ADDS_THE_SURVEY_REPORTS_AND_MAPS), QOL.RefreshSurveys)),
        Under("surveys", Tick("surveysAlts", G(SI_FURYSQUALITYOFLIFE_COUNT_MY_OTHER_CHARACTERS_TOO),
            G(SI_FURYSQUALITYOFLIFE_ADDS_THE_SURVEY_REPORTS_AND_MAPS_2), QOL.RefreshSurveys)),
        Under("surveys", TickOn("surveysShowSurveys", G(SI_FURYSQUALITYOFLIFE_ZONES_WITH_SURVEY_REPORTS),
            G(SI_FURYSQUALITYOFLIFE_LISTS_ZONES_YOU_HOLD_SURVEY_REPORTS), QOL.RefreshSurveys)),
        Under("surveys", TickOn("surveysShowMaps", G(SI_FURYSQUALITYOFLIFE_ZONES_WITH_TREASURE_MAPS),
            G(SI_FURYSQUALITYOFLIFE_LISTS_ZONES_YOU_HOLD_TREASURE_MAPS), QOL.RefreshSurveys)),
    }
end

local function SurveyOrder()
    return {
        Sub(G(SI_FURYSQUALITYOFLIFE_ORDER_AND_TEXT)),
        Under("surveys", TickOn("surveysHereFirst", G(SI_FURYSQUALITYOFLIFE_THE_ZONE_YOU_ARE_IN_FIRST),
            G(SI_FURYSQUALITYOFLIFE_PUTS_THE_ZONE_YOU_ARE_IN), QOL.RefreshSurveys)),
        SurveySortDrop("surveysSortBy", G(SI_FURYSQUALITYOFLIFE_SORT_BY),
            G(SI_FURYSQUALITYOFLIFE_THE_ORDER_OF_THE_LIST_NUMBERS), "name"),
        SurveySortDrop("surveysThenBy", G(SI_FURYSQUALITYOFLIFE_THEN_BY),
            G(SI_FURYSQUALITYOFLIFE_THE_ORDER_FOR_ZONES_THAT_ARE), "surveys"),
        Under("surveys", Saved("surveysFormat", { type = "editbox", name = G(SI_FURYSQUALITYOFLIFE_LINE_FORMAT),
            tooltip = G(SI_FURYSQUALITYOFLIFE_HOW_EACH_ZONE_S_LINE_READS) }, QOL.RefreshSurveys)),
    }
end

local function SurveyAlerts()
    return {
        Sub(G(SI_FURYSQUALITYOFLIFE_AT_A_SURVEY_SPOT)),
        Under("surveys", TickOn("surveysCounter", G(SI_FURYSQUALITYOFLIFE_NODE_COUNTER),
            G(SI_FURYSQUALITYOFLIFE_AFTER_YOU_USE_A_SURVEY_REPORT), QOL.RefreshSurveys)),
        Under("surveys", Saved("surveysAlertWhen", { type = "dropdown",
            name = G(SI_FURYSQUALITYOFLIFE_ALERT_ON_YOUR_LAST_REPORT_FOR),
            tooltip = G(SI_FURYSQUALITYOFLIFE_WHEN_THE_ALERT_COMES_ON_THE),
            choices = { G(SI_FURYSQUALITYOFLIFE_ON_THE_FIRST_NODE), G(SI_FURYSQUALITYOFLIFE_ON_THE_LAST_NODE) },
            choicesValues = { "first", "last" }, default = "last" })),
        Under("surveys", Tick("surveysAlertScreen", G(SI_FURYSQUALITYOFLIFE_ALERT_ON_SCREEN),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_LAST_SURVEY_FOR_THIS_SPOT))),
        Under("surveys", Tick("surveysAlertSound", G(SI_FURYSQUALITYOFLIFE_ALERT_SOUND),
            G(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_BELOW_STARTS_TURNED))),
        Under("surveys", SoundDrop("surveysSound", G(SI_LIBFURY_W_SOUND), G(SI_FURYSQUALITYOFLIFE_THE_ALERT_S_SOUND),
            "NEW_NOTIFICATION")),
        Button(G(SI_FURYSQUALITYOFLIFE_TRY_THE_ALERT), G(SI_FURYSQUALITYOFLIFE_SHOWS_THE_ON_SCREEN_ALERT_AND),
            QOL.TrySurveyAlert),
        OtherAddons(G(SI_FURYSQUALITYOFLIFE_IF_ANOTHER_ADDON_OF_YOURS_SHOWS)),
    }
end

function B.SurveyMaps()
    return Box(G(SI_FURYSQUALITYOFLIFE_SURVEY_MAPS), On("surveys"), SurveyList(), SurveyOrder(), SurveyAlerts())
end
