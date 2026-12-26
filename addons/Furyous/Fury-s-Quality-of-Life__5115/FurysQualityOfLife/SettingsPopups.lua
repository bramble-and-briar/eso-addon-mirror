-- Fury's Quality of Life - settings page, the group "Pop-ups and prompts": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local G = GetString
local Box, On, Sub, Note, OtherAddons, Switch = P.Box, P.On, P.Sub, P.Note, P.OtherAddons, P.Switch
local SwitchOn, Under = P.SwitchOn, P.Under

function B.AutoConfirm()
    return Box(G(SI_FURYSQUALITYOFLIFE_AUTO_CONFIRM), On("lockedConfirm", "destroyConfirm"), {
        Note(G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_IMPROVE_RETRAIT_OR_ENCHANT_2)),
        Switch("lockedConfirm", G(SI_FURYSQUALITYOFLIFE_TYPE_CONFIRM_FOR_ME),
            G(SI_FURYSQUALITYOFLIFE_FILLS_IN_CONFIRM_IN_THE_GAME), QOL.RefreshPopups),
        Switch("destroyConfirm", G(SI_FURYSQUALITYOFLIFE_TYPE_DESTROY_FOR_ME),
            G(SI_FURYSQUALITYOFLIFE_FILLS_IN_DESTROY), QOL.RefreshPopups),
        OtherAddons(),
    })
end

function B.CloseBooks()
    return Box(G(SI_FURYSQUALITYOFLIFE_CLOSE_BOOKS), On("booksClose", "motifBooksClose"), {
        Note(G(SI_FURYSQUALITYOFLIFE_BOOKS_NOTES_AND_LETTERS_YOU_OPEN_2)),
        Switch("booksClose", G(SI_FURYSQUALITYOFLIFE_CLOSE_BOOKS_AT_ONCE),
            G(SI_FURYSQUALITYOFLIFE_CLOSES_BOOKS_NOTES_AND_LETTERS_YOU), QOL.RefreshBooks),
        Sub(G(SI_FURYSQUALITYOFLIFE_CLOSE_MOTIF_BOOKS)),
        Note(G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LEARN_A_CRAFTING_MOTIF_2)),
        Switch("motifBooksClose", G(SI_FURYSQUALITYOFLIFE_CLOSE_MOTIF_BOOKS_AT_ONCE),
            G(SI_FURYSQUALITYOFLIFE_CLOSES_THE_BOOK_PAGE_THAT_OPENS), QOL.RefreshMotifBooks),
        OtherAddons(),
    })
end

function B.FriendLines()
    return Box(G(SI_FURYSQUALITYOFLIFE_FRIENDS_NOTIFICATION), On("friendLines"), {
        Note(G(SI_FURYSQUALITYOFLIFE_HIDES_THE_CHAT_LINES_THAT_SAY)),
        Switch("friendLines", G(SI_FURYSQUALITYOFLIFE_HIDE_FRIEND_ONLINE_AND_OFFLINE_LINES),
            G(SI_FURYSQUALITYOFLIFE_HIDES_THE_CHAT_LINES_HAS_LOGGED), QOL.RefreshChatLines),
        OtherAddons(),
    })
end

function B.GroupNotices()
    return Box(G(SI_FURYSQUALITYOFLIFE_GROUP_NOTIFICATIONS), On("leaveNoAsk", "largeNoAsk", "largeHideLine"), {
        Note(G(SI_FURYSQUALITYOFLIFE_LEAVE_GROUP_FROM_THE_GROUP_WINDOW_OR), G(SI_FURYSQUALITYOFLIFE_LEAVE_GROUP)),
        Switch("leaveNoAsk", G(SI_FURYSQUALITYOFLIFE_LEAVE_GROUP_WITHOUT_ASKING),
            G(SI_FURYSQUALITYOFLIFE_LEAVES_THE_GROUP_AT_ONCE_WITHOUT), QOL.RefreshPopups),
        Under("leaveNoAsk", SwitchOn("leaveAskInstance",
            G(SI_FURYSQUALITYOFLIFE_STILL_ASK_INSIDE_DUNGEONS_TRIALS_AND),
            G(SI_FURYSQUALITYOFLIFE_LEAVING_THERE_THROWS_YOU_OUT_OF), QOL.RefreshPopups)),
        Note(G(SI_FURYSQUALITYOFLIFE_INVITING_A_FIFTH_PLAYER_SENDS_THE_2), G(SI_FURYSQUALITYOFLIFE_LARGE_GROUP)),
        Switch("largeNoAsk", G(SI_FURYSQUALITYOFLIFE_INVITE_INTO_A_LARGE_GROUP_WITHOUT),
            G(SI_FURYSQUALITYOFLIFE_SENDS_THE_INVITE_AT_ONCE_WITHOUT), QOL.RefreshPopups),
        Switch("largeHideLine", G(SI_FURYSQUALITYOFLIFE_HIDE_THE_LARGE_GROUP_AND_SMALL),
            G(SI_FURYSQUALITYOFLIFE_HIDES_YOUR_GROUP_IS_NOW_A), QOL.RefreshChatLines),
        OtherAddons(),
    })
end

-- Ideas from Bandits User Interface ("Automation"), our own code (Automation.lua).
function B.MailNotices()
    return Box(G(SI_FURYSQUALITYOFLIFE_MAIL_NOTIFICATIONS), On("mailNoAsk"), {
        Note(G(SI_FURYSQUALITYOFLIFE_DELETING_A_MAIL_WITH_NOTHING_ATTACHED_2)),
        Switch("mailNoAsk", G(SI_FURYSQUALITYOFLIFE_DELETE_EMPTY_MAIL_WITHOUT_ASKING),
            G(SI_FURYSQUALITYOFLIFE_DELETES_A_MAIL_WITH_NOTHING_ATTACHED), QOL.RefreshPopups),
        OtherAddons(),
    })
end

-- One switch per service, A to Z
function B.SkipDialog()
    return Box(G(SI_FURYSQUALITYOFLIFE_SKIP_THE_FIRST_DIALOG),
        On("skipArmory", "skipBank", "skipDecon", "skipFence", "skipLaunder", "skipMerchant", "skipStable"), {
        Note(G(SI_FURYSQUALITYOFLIFE_OPENS_WHAT_A_PERSON_OFFERS_AT)),
        Switch("skipArmory", G(SI_ARMORY_TITLE), G(SI_FURYSQUALITYOFLIFE_ARMORY_ASSISTANTS_AND_ARMORY_STATIONS_OPEN),
            QOL.RefreshSkipDialog),
        Switch("skipBank", G(SI_BAG2), G(SI_FURYSQUALITYOFLIFE_BANKERS_AND_BANKER_ASSISTANTS_OPEN_YOUR),
            QOL.RefreshSkipDialog),
        Switch("skipDecon", G(SI_LIBFURY_W_DECONSTRUCT),
            G(SI_FURYSQUALITYOFLIFE_DECONSTRUCTION_ASSISTANTS_OPEN_DECONSTRUCTION_AT), QOL.RefreshSkipDialog),
        Switch("skipFence", G(SI_FURYSQUALITYOFLIFE_FENCE), G(SI_FURYSQUALITYOFLIFE_FENCES_OPEN_THEIR_STORE_AT_ONCE),
            QOL.RefreshSkipDialog),
        Switch("skipLaunder", G(SI_ITEM_ACTION_LAUNDER), G(SI_FURYSQUALITYOFLIFE_FENCES_OPEN_THE_LAUNDER_WINDOW_AT),
            QOL.RefreshSkipDialog),
        Switch("skipMerchant", G(SI_FURYSQUALITYOFLIFE_MERCHANT),
            G(SI_FURYSQUALITYOFLIFE_MERCHANTS_AND_MERCHANT_ASSISTANTS_OPEN_THEIR), QOL.RefreshSkipDialog),
        Switch("skipStable", G(SI_FURYSQUALITYOFLIFE_STABLES),
            G(SI_FURYSQUALITYOFLIFE_STABLE_MASTERS_OPEN_THE_STABLE_AT), QOL.RefreshSkipDialog),
    })
end

function B.TomeChallenges()
    return Box(G(SI_FURYSQUALITYOFLIFE_TOME_CHALLENGES), On("tomeClaim"), {
        Switch("tomeClaim", G(SI_FURYSQUALITYOFLIFE_CLAIM_TOME_POINTS_AT_ONCE),
            G(SI_FURYSQUALITYOFLIFE_WHEN_A_TAMRIEL_TOMES_CHALLENGE_IS), QOL.RefreshTome),
    })
end

function B.LeaderPrompt()
    return Box(G(SI_FURYSQUALITYOFLIFE_TRAVEL_TO_GROUP_LEADER), On("leaderNoPrompt"), {
        Note(G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_JOIN_A_GROUP_WHOSE_2)),
        Switch("leaderNoPrompt", G(SI_FURYSQUALITYOFLIFE_NO_TRAVEL_TO_GROUP_LEADER_PROMPT),
            G(SI_FURYSQUALITYOFLIFE_HIDES_THE_GAME_S_TRAVEL_TO), QOL.RefreshLeaderPrompt),
        OtherAddons(),
    })
end

function B.Wayshrine()
    return Box(G(SI_FURYSQUALITYOFLIFE_WAYSHRINE_CONFIRMATION), On("wayshrineNoAsk"), {
        Note(G(SI_FURYSQUALITYOFLIFE_AT_A_WAYSHRINE_PICKING_A_PLACE_ON)),
        Switch("wayshrineNoAsk", G(SI_FURYSQUALITYOFLIFE_TRAVEL_AT_ONCE_FROM_A_WAYSHRINE),
            G(SI_FURYSQUALITYOFLIFE_PICKING_A_PLACE_ON_THE_MAP), QOL.RefreshPopups),
        Under("wayshrineNoAsk", Switch("wayshrineRecall", G(SI_FURYSQUALITYOFLIFE_ALSO_FROM_THE_MAP_ANYWHERE_COSTS),
            G(SI_FURYSQUALITYOFLIFE_TRAVEL_FROM_THE_MAP_AWAY_FROM_2), QOL.RefreshPopups)),
        OtherAddons(),
    })
end
