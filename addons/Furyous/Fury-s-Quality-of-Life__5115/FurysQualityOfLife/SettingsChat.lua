-- Fury's Quality of Life - settings page, the group "Chat": one function per box.
-- SettingsParts.lua has the building blocks, SettingsKinds.lua the groups.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local Text = GetString
local Box, On, Sub, Note, OtherAddons = P.Box, P.On, P.Sub, P.Note, P.OtherAddons
local Switch, Tick, TickOn, Saved, Under, Button = P.Switch, P.Tick, P.TickOn, P.Saved, P.Under, P.Button
local Unless = P.Unless

local function ChatTabDrop(slot, name)
    return Under("chatWindows", { type = "dropdown", name = name, reference = "FurysQualityOfLife_ChatWin" .. slot,
        tooltip = Text(SI_FURYSQUALITYOFLIFE_THE_CHAT_TAB_THIS_WINDOW_COPIES),
        choices = QOL.chatTabChoices, choicesValues = QOL.chatTabValues, default = "",
        getFunc = function() return QOL.SV().chatWinTabs[slot] end,
        setFunc = function(value)
            QOL.SV().chatWinTabs[slot] = value
            QOL.RefreshChatWindows()
        end })
end

local function ChatTabs()
    return {
        Note(Text(SI_FURYSQUALITYOFLIFE_SHOW_CHAT_TABS_IN_THEIR_OWN_WINDOWS)),
        Note(Text(SI_FURYSQUALITYOFLIFE_CHATTAB_DRAG), Text(SI_FURYSQUALITYOFLIFE_CHATTAB_TITLE)),
        Note(Text(SI_FURYSQUALITYOFLIFE_A_WINDOW_CAN_ONLY_COPY_A), Text(SI_FURYSQUALITYOFLIFE_FIRST_MAKE_THE_TABS)),
        Switch("chatWindows", Text(SI_FURYSQUALITYOFLIFE_SHOW_CHAT_WINDOWS),
            Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_CHAT_WINDOWS_ON_PICK), QOL.RefreshChatWindows),
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        ChatTabDrop(1, Text(SI_FURYSQUALITYOFLIFE_WINDOW_1)),
        ChatTabDrop(2, Text(SI_FURYSQUALITYOFLIFE_WINDOW_2)),
        ChatTabDrop(3, Text(SI_FURYSQUALITYOFLIFE_WINDOW_3)),
    }
end

local function ChatLook()
    return {
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHEN_IT_SHOWS)),
        Under("chatWindows", TickOn("chatWinFade", Text(SI_FURYSQUALITYOFLIFE_FADE_WHEN_IDLE),
            Text(SI_FURYSQUALITYOFLIFE_LIKE_THE_GAME_S_CHAT_THE), QOL.RefreshChatWindows)),
        Sub(Text(SI_FURYSQUALITYOFLIFE_HISTORY)),
        Under("chatWindows", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_HOURS_TO_KEEP),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_LINES_FROM_THIS_MANY_HOURS_BACK), min = 0, max = 48, step = 1,
            getFunc = function() return QOL.SV().chatWinHours end,
            setFunc = function(value) QOL.SetChatWinHours(value) end, default = 3 }),
        Sub(Text(SI_LIBFURY_W_LOOK)),
        Under("chatWindows", Tick("chatWinMatch", Text(SI_FURYSQUALITYOFLIFE_MATCH_THE_MAIN_CHAT),
            Text(SI_FURYSQUALITYOFLIFE_THE_BACKGROUND_LOOKS_LIKE_YOUR_MAIN), QOL.RefreshChatWindows)),
        Unless(function() return not QOL.SV().chatWindows or QOL.SV().chatWinMatch end, Saved("chatWinDark", {
            type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_BACKGROUND_DARKNESS),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_HOW_DARK_THE_CHAT_WINDOWS_ARE), min = 0, max = 100, step = 5,
            default = 0 }, QOL.RefreshChatWindows)),
        Under("chatWindows", Tick("chatWinLock", Text(SI_FURYSQUALITYOFLIFE_LOCK_WINDOWS),
            Text(SI_FURYSQUALITYOFLIFE_STOPS_MOVING_AND_RESIZING_THE_CHAT), QOL.RefreshChatWindows)),
        Under("chatWindows", Button(Text(SI_FURYSQUALITYOFLIFE_RESET_WINDOW_SPOTS),
            Text(SI_FURYSQUALITYOFLIFE_PUTS_EVERY_CHAT_WINDOW_BACK_IN), QOL.ResetChatWindowSpots)),
        OtherAddons(),
    }
end

function B.ChatWindows()
    return Box(Text(SI_FURYSQUALITYOFLIFE_CHAT_WINDOWS), On("chatWindows"), ChatTabs(), ChatLook())
end

-- One tick a kind of line: { saved switch, name, hover text, starts ticked }.
local NOTE_KINDS = {
    { "noteFinds", SI_FURYSQUALITYOFLIFE_NOTES_FINDS, SI_FURYSQUALITYOFLIFE_NOTES_FINDS_TIP, true },
    { "noteDeaths", SI_FURYSQUALITYOFLIFE_NOTES_DEATHS, SI_FURYSQUALITYOFLIFE_NOTES_DEATHS_TIP },
    { "noteRuns", SI_FURYSQUALITYOFLIFE_NOTES_RUNS, SI_FURYSQUALITYOFLIFE_NOTES_RUNS_TIP, true },
    { "noteGroup", SI_FURYSQUALITYOFLIFE_NOTES_GROUP, SI_FURYSQUALITYOFLIFE_NOTES_GROUP_TIP, true },
    { "noteGuild", SI_FURYSQUALITYOFLIFE_NOTES_GUILD, SI_FURYSQUALITYOFLIFE_NOTES_GUILD_TIP },
    { "noteLevels", SI_FURYSQUALITYOFLIFE_NOTES_LEVELS, SI_FURYSQUALITYOFLIFE_NOTES_LEVELS_TIP },
    { "noteLoot", SI_FURYSQUALITYOFLIFE_NOTES_LOOT, SI_FURYSQUALITYOFLIFE_NOTES_LOOT_TIP, true },
    { "noteMail", SI_FURYSQUALITYOFLIFE_NOTES_MAIL, SI_FURYSQUALITYOFLIFE_NOTES_MAIL_TIP },
    { "notePlaces", SI_FURYSQUALITYOFLIFE_NOTES_PLACES, SI_FURYSQUALITYOFLIFE_NOTES_PLACES_TIP },
    { "noteQuests", SI_FURYSQUALITYOFLIFE_NOTES_QUESTS, SI_FURYSQUALITYOFLIFE_NOTES_QUESTS_TIP },
    { "noteSystem", SI_FURYSQUALITYOFLIFE_NOTES_SYSTEM, SI_FURYSQUALITYOFLIFE_NOTES_SYSTEM_TIP, true },
}

local function NoteKinds()
    local options = { Sub(Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_SAVES)) }
    for _, kind in ipairs(NOTE_KINDS) do
        local Make = kind[4] and TickOn or Tick
        options[#options + 1] = Under("notes", Make(kind[1], Text(kind[2]), Text(kind[3]), QOL.RefreshChatNotes))
    end
    return options
end

function B.ChatNotes()
    return Box(Text(SI_FURYSQUALITYOFLIFE_NOTES), On("notes"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_NOTES_TEXT)),
        Switch("notes", Text(SI_FURYSQUALITYOFLIFE_NOTES_SWITCH), Text(SI_FURYSQUALITYOFLIFE_NOTES_SWITCH_TIP),
            QOL.RefreshChatNotes),
        Under("notes", TickOn("noteGameLog", Text(SI_FURYSQUALITYOFLIFE_NOTES_GAMELOG),
            Text(SI_FURYSQUALITYOFLIFE_NOTES_GAMELOG_TIP), QOL.RefreshChatNotes)),
        Under("notes", { type = "checkbox", name = Text(SI_FURYSQUALITYOFLIFE_NOTES_SKIP),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_NOTES_SKIP_TIP), getFunc = QOL.IsAccountLeftOut,
            setFunc = QOL.LeaveAccountOut, default = false }),
    }, NoteKinds(), { Note(Text(SI_FURYSQUALITYOFLIFE_NOTES_WHEN)) })
end

local function Seconds(field, name, tip, min, max, default)
    return Saved(field, { type = "slider", name = name, tooltip = tip, min = min, max = max, step = 1, default = default },
        QOL.RefreshChatFade)
end

local function ChatFade()
    local function NoFade() return not QOL.SV().ownChat or not QOL.SV().chatTextFade end
    local function NoBackFade() return not QOL.SV().ownChat or not QOL.SV().chatBackFade end
    return {
        Sub(Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_FADING)),
        Under("ownChat", Tick("chatInMenus", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_MENUS),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_MENUS_TIP), QOL.RefreshChatInMenus)),
        Under("ownChat", TickOn("chatTextFade", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_FADE),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_FADE_TIP), QOL.RefreshChatFade)),
        Unless(NoFade, Seconds("chatTextStay", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_STAY),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_STAY_TIP), QOL.CHAT_STAY_MIN, QOL.CHAT_STAY_MAX, QOL.GAME_CHAT_STAY)),
        Unless(NoFade, Seconds("chatTextFadeTime", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_FADETIME),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_FADETIME_TIP), 0, QOL.CHAT_FADE_MAX, QOL.GAME_CHAT_FADE)),
        Under("ownChat", TickOn("chatBackFade", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_BACKFADE),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_BACKFADE_TIP), QOL.RefreshChatFade)),
        Unless(NoBackFade, Seconds("chatBackStay", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_BACK),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_BACK_TIP), 0, 60, 3)),
    }
end

-- The game's own chat settings, the same ones as in Settings > Social
local colorOf = CHAT_CATEGORY_SAY
local function ShowNewColor()
    local page = QOL.settingsWindow and QOL.settingsWindow.current
    for _, refresh in ipairs(page and page.refresh or {}) do refresh() end
end

local function GameChat()
    QOL.FillChatColorChoices()
    local social = zo_strformat(Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_GAME), Text(SI_GAME_MENU_SETTINGS),
        Text("SI_SETTINGSYSTEMPANEL", SETTING_PANEL_SOCIAL))
    return {
        Sub(Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_GAME_TITLE)),
        Note(social),
        { type = "slider", name = Text(SI_SOCIAL_OPTIONS_TEXT_SIZE), tooltip = Text(SI_SOCIAL_OPTIONS_TEXT_SIZE_TOOLTIP),
            min = 8, max = 24, step = 1, default = 18, getFunc = GetChatFontSize, setFunc = QOL.SetChatTextSize },
        { type = "slider", name = Text(SI_SOCIAL_OPTIONS_MIN_ALPHA), tooltip = Text(SI_SOCIAL_OPTIONS_MIN_ALPHA_TOOLTIP),
            min = 0, max = 100, step = 1, default = 0,
            getFunc = function() return zo_round(QOL.ChatRest() * 100) end,
            setFunc = function(value) QOL.SetChatRest(value / 100) end },
        { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_CHANNEL),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_CHANNEL_TIP),
            choices = QOL.chatColorChoices, choicesValues = QOL.chatColorValues, default = CHAT_CATEGORY_SAY,
            getFunc = function() return colorOf end, setFunc = function(value) colorOf = value end },
        Button(Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_PICK), Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_CHANNEL_TIP),
            function() QOL.PickChatColor(colorOf, ShowNewColor) end),
    }
end

local function LineShows()
    return {
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        Under("ownChat", TickOn("chatLinks", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_LINKS),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_LINKS_TIP))),
        Under("ownChat", TickOn("chatNoRepeats", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_REPEAT),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_REPEAT_TIP))),
        Under("ownChat", Tick("chatTravel", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_TRAVEL),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_TRAVEL_TIP), QOL.RefreshChatTravel)),
        Under("ownChat", Tick("chatNewLines", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_NEWLINES_SWITCH),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_NEWLINES_TIP), QOL.RefreshChatNewLines)),
        Under("ownChat", Button(Text(SI_FURYSQUALITYOFLIFE_COPYCHAT_OPEN), Text(SI_FURYSQUALITYOFLIFE_COPYCHAT_TIP),
            function() QOL.ShowChatCopy() end)),
        Under("ownChat", Tick("chatTabChannel", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_TABCHANNEL),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_TABCHANNEL_TIP))),
    }
end

local function ChatSound(field, name, tip)
    local names, keys = P.SoundList(QOL.ChatWords.Sounds())
    return Under("ownChat", Saved(field, { type = "dropdown", name = name, tooltip = tip, choices = names,
        choicesValues = keys, default = "NONE", offValue = "NONE" }))
end

local function LineAlerts()
    return {
        Sub(Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_ALERTS)),
        Under("ownChat", Saved("chatWords", { type = "editbox", name = Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_WORDS),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_WORDS_TIP), default = "" })),
        Under("ownChat", Button(Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_WORDCOLOR), Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_WORDCOLOR_TIP),
            function() QOL.ChatWords.PickColor(ShowNewColor) end)),
        Under("ownChat", TickOn("chatWordMark", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_WORDMARK),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_WORDMARK_TIP))),
        ChatSound("chatWordSound", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_WORDSOUND),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_WORDSOUND_TIP)),
        ChatSound("chatTellSound", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_TELLSOUND),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_TELLSOUND_TIP)),
    }
end

local function LineLook()
    return {
        Sub(Text(SI_LIBFURY_W_LOOK)),
        Under("ownChat", Saved("chatNames", { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_NAMES),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_NAMES_TIP),
            choices = { Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_NAMES_GAME), Text(SI_LIBFURY_AT_ACCOUNT), Text(SI_LIBFURY_CHARACTER),
                Text(SI_LIBFURY_CHARACTER) .. Text(SI_LIBFURY_AT_ACCOUNT) },
            choicesValues = { "game", "account", "character", "both" }, default = "game" })),
        Under("ownChat", TickOn("chatBrackets", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_BRACKETS),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_BRACKETS_TIP))),
        Under("ownChat", Tick("chatGuildNumbers", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_NUMBERS),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_NUMBERS_TIP))),
        Under("ownChat", Tick("chatShort", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_SHORT),
            Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_SHORT_TIP))),
        Under("ownChat", Tick("chatSame", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_SAME), Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_SAME_TIP),
            QOL.RefreshChatSame)),
        Under("ownChat", Saved("chatDark", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_BACKGROUND_DARKNESS),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_DARK_TIP), min = 0, max = 100, step = 5, default = 0 },
            QOL.RefreshChatDark)),
    }
end

-- Asked of the game's addon list: pChat loads after this page is built, so its own global isn't there yet.
local function PChatOn()
    local list = GetAddOnManager()
    for i = 1, list:GetNumAddOns() do
        local name, _, _, _, enabled = list:GetAddOnInfo(i)
        if name == "pChat" then return enabled end
    end
    return false
end

local function TakeOver()
    if not PChatOn() then return {} end
    return {
        Button(Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_TAKE), Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_TAKE_TIP), QOL.TakeOverPChat),
        Note(Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_TAKE_NOTE)),
    }
end

function B.OwnChat()
    return Box(Text(SI_FURYSQUALITYOFLIFE_OWNCHAT), On("ownChat"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_TEXT)),
        Switch("ownChat", Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_SWITCH), Text(SI_FURYSQUALITYOFLIFE_OWNCHAT_SWITCH_TIP),
            QOL.RefreshOwnChat),
    }, TakeOver(), LineShows(), LineAlerts(), LineLook(), ChatFade(), GameChat(), { OtherAddons() })
end
