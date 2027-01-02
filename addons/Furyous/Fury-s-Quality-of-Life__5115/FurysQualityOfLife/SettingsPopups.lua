-- Fury's Quality of Life - settings page, the group "Pop-ups and prompts": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local Text = GetString
local Box, On, Sub, Note, OtherAddons, Switch = P.Box, P.On, P.Sub, P.Note, P.OtherAddons, P.Switch
local SwitchOn, Under = P.SwitchOn, P.Under

function B.AutoConfirm()
    return Box(Text(SI_FURYSQUALITYOFLIFE_AUTO_CONFIRM), On("lockedConfirm", "destroyConfirm"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_IMPROVE_RETRAIT_OR_ENCHANT_2)),
        Switch("lockedConfirm", Text(SI_FURYSQUALITYOFLIFE_TYPE_CONFIRM_FOR_ME),
            Text(SI_FURYSQUALITYOFLIFE_FILLS_IN_CONFIRM_IN_THE_GAME), QOL.RefreshPopups),
        Switch("destroyConfirm", Text(SI_FURYSQUALITYOFLIFE_TYPE_DESTROY_FOR_ME),
            Text(SI_FURYSQUALITYOFLIFE_FILLS_IN_DESTROY), QOL.RefreshPopups),
        OtherAddons(),
    })
end

function B.CloseBooks()
    return Box(Text(SI_FURYSQUALITYOFLIFE_CLOSE_BOOKS), On("booksClose", "motifBooksClose"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_BOOKS_NOTES_AND_LETTERS_YOU_OPEN_2)),
        Switch("booksClose", Text(SI_FURYSQUALITYOFLIFE_CLOSE_BOOKS_AT_ONCE),
            Text(SI_FURYSQUALITYOFLIFE_CLOSES_BOOKS_NOTES_AND_LETTERS_YOU), QOL.RefreshBooks),
        Sub(Text(SI_FURYSQUALITYOFLIFE_CLOSE_MOTIF_BOOKS)),
        Note(Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LEARN_A_CRAFTING_MOTIF_2)),
        Switch("motifBooksClose", Text(SI_FURYSQUALITYOFLIFE_CLOSE_MOTIF_BOOKS_AT_ONCE),
            Text(SI_FURYSQUALITYOFLIFE_CLOSES_THE_BOOK_PAGE_THAT_OPENS), QOL.RefreshMotifBooks),
        OtherAddons(),
    })
end

function B.FriendLines()
    return Box(Text(SI_FURYSQUALITYOFLIFE_FRIENDS_NOTIFICATION), On("friendLines"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_HIDES_THE_CHAT_LINES_THAT_SAY)),
        Switch("friendLines", Text(SI_FURYSQUALITYOFLIFE_HIDE_FRIEND_ONLINE_AND_OFFLINE_LINES),
            Text(SI_FURYSQUALITYOFLIFE_HIDES_THE_CHAT_LINES_HAS_LOGGED), QOL.RefreshChatLines),
        OtherAddons(),
    })
end

function B.GroupNotices()
    return Box(Text(SI_FURYSQUALITYOFLIFE_GROUP_NOTIFICATIONS), On("leaveNoAsk", "largeNoAsk", "largeHideLine"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_LEAVE_GROUP_FROM_THE_GROUP_WINDOW_OR), Text(SI_FURYSQUALITYOFLIFE_LEAVE_GROUP)),
        Switch("leaveNoAsk", Text(SI_FURYSQUALITYOFLIFE_LEAVE_GROUP_WITHOUT_ASKING),
            Text(SI_FURYSQUALITYOFLIFE_LEAVES_THE_GROUP_AT_ONCE_WITHOUT), QOL.RefreshPopups),
        Under("leaveNoAsk", SwitchOn("leaveAskInstance",
            Text(SI_FURYSQUALITYOFLIFE_STILL_ASK_INSIDE_DUNGEONS_TRIALS_AND),
            Text(SI_FURYSQUALITYOFLIFE_LEAVING_THERE_THROWS_YOU_OUT_OF), QOL.RefreshPopups)),
        Note(Text(SI_FURYSQUALITYOFLIFE_INVITING_A_FIFTH_PLAYER_SENDS_THE_2), Text(SI_FURYSQUALITYOFLIFE_LARGE_GROUP)),
        Switch("largeNoAsk", Text(SI_FURYSQUALITYOFLIFE_INVITE_INTO_A_LARGE_GROUP_WITHOUT),
            Text(SI_FURYSQUALITYOFLIFE_SENDS_THE_INVITE_AT_ONCE_WITHOUT), QOL.RefreshPopups),
        Switch("largeHideLine", Text(SI_FURYSQUALITYOFLIFE_HIDE_THE_LARGE_GROUP_AND_SMALL),
            Text(SI_FURYSQUALITYOFLIFE_HIDES_YOUR_GROUP_IS_NOW_A), QOL.RefreshChatLines),
        OtherAddons(),
    })
end

-- Ideas from Bandits User Interface ("Automation"), our own code (Automation.lua).
function B.MailNotices()
    return Box(Text(SI_FURYSQUALITYOFLIFE_MAIL_NOTIFICATIONS), On("mailNoAsk"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_DELETING_A_MAIL_WITH_NOTHING_ATTACHED_2)),
        Switch("mailNoAsk", Text(SI_FURYSQUALITYOFLIFE_DELETE_EMPTY_MAIL_WITHOUT_ASKING),
            Text(SI_FURYSQUALITYOFLIFE_DELETES_A_MAIL_WITH_NOTHING_ATTACHED), QOL.RefreshPopups),
        OtherAddons(),
    })
end

-- One switch per service, A to Z
function B.SkipDialog()
    return Box(Text(SI_FURYSQUALITYOFLIFE_SKIP_THE_FIRST_DIALOG),
        On("skipArmory", "skipBank", "skipDecon", "skipFence", "skipLaunder", "skipMerchant", "skipStable"), {
        Switch("skipArmory", Text(SI_ARMORY_TITLE), Text(SI_FURYSQUALITYOFLIFE_ARMORY_ASSISTANTS_AND_ARMORY_STATIONS_OPEN),
            QOL.RefreshSkipDialog),
        Switch("skipBank", Text(SI_BAG2), Text(SI_FURYSQUALITYOFLIFE_BANKERS_AND_BANKER_ASSISTANTS_OPEN_YOUR),
            QOL.RefreshSkipDialog),
        Switch("skipDecon", Text(SI_LIBFURY_W_DECONSTRUCT),
            Text(SI_FURYSQUALITYOFLIFE_DECONSTRUCTION_ASSISTANTS_OPEN_DECONSTRUCTION_AT), QOL.RefreshSkipDialog),
        Switch("skipFence", Text(SI_FURYSQUALITYOFLIFE_FENCE), Text(SI_FURYSQUALITYOFLIFE_FENCES_OPEN_THEIR_STORE_AT_ONCE),
            QOL.RefreshSkipDialog),
        Switch("skipLaunder", Text(SI_ITEM_ACTION_LAUNDER), Text(SI_FURYSQUALITYOFLIFE_FENCES_OPEN_THE_LAUNDER_WINDOW_AT),
            QOL.RefreshSkipDialog),
        Switch("skipMerchant", Text(SI_FURYSQUALITYOFLIFE_MERCHANT),
            Text(SI_FURYSQUALITYOFLIFE_MERCHANTS_AND_MERCHANT_ASSISTANTS_OPEN_THEIR), QOL.RefreshSkipDialog),
        Switch("skipStable", Text(SI_FURYSQUALITYOFLIFE_STABLES),
            Text(SI_FURYSQUALITYOFLIFE_STABLE_MASTERS_OPEN_THE_STABLE_AT), QOL.RefreshSkipDialog),
    })
end

function B.TomeChallenges()
    return Box(Text(SI_FURYSQUALITYOFLIFE_TOME_CHALLENGES), On("tomeClaim"), {
        Switch("tomeClaim", Text(SI_FURYSQUALITYOFLIFE_CLAIM_TOME_POINTS_AT_ONCE),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_A_TAMRIEL_TOMES_CHALLENGE_IS), QOL.RefreshTome),
    })
end

function B.LeaderPrompt()
    return Box(Text(SI_FURYSQUALITYOFLIFE_TRAVEL_TO_GROUP_LEADER), On("leaderNoPrompt"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_JOIN_A_GROUP_WHOSE_2)),
        Switch("leaderNoPrompt", Text(SI_FURYSQUALITYOFLIFE_NO_TRAVEL_TO_GROUP_LEADER_PROMPT),
            Text(SI_FURYSQUALITYOFLIFE_HIDES_THE_GAME_S_TRAVEL_TO), QOL.RefreshLeaderPrompt),
        OtherAddons(),
    })
end

function B.Wayshrine()
    return Box(Text(SI_FURYSQUALITYOFLIFE_WAYSHRINE_CONFIRMATION), On("wayshrineNoAsk"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_AT_A_WAYSHRINE_PICKING_A_PLACE_ON)),
        Switch("wayshrineNoAsk", Text(SI_FURYSQUALITYOFLIFE_TRAVEL_AT_ONCE_FROM_A_WAYSHRINE),
            Text(SI_FURYSQUALITYOFLIFE_PICKING_A_PLACE_ON_THE_MAP), QOL.RefreshPopups),
        Under("wayshrineNoAsk", Switch("wayshrineRecall", Text(SI_FURYSQUALITYOFLIFE_ALSO_FROM_THE_MAP_ANYWHERE_COSTS),
            Text(SI_FURYSQUALITYOFLIFE_TRAVEL_FROM_THE_MAP_AWAY_FROM_2), QOL.RefreshPopups)),
        OtherAddons(),
    })
end
