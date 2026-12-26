-- Fury's Quality of Life - settings page, the group "Groups and dungeons": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local G = GetString
local Box, On, Sub, Note, OtherAddons, Cmd = P.Box, P.On, P.Sub, P.Note, P.OtherAddons, P.Cmd
local Switch, SwitchOn, Tick, TickOn, Saved, Under = P.Switch, P.SwitchOn, P.Tick, P.TickOn, P.Saved, P.Under
local Unless, Button, HalfButton, SoundDrop = P.Unless, P.Button, P.HalfButton, P.SoundDrop

QOL.gfListFills = {}   -- fill the Group finder lists below again

-- A list of the Group finder window kept by right-click (watched places, hidden places, blacklist): a
-- drop-down of the names and a Remove button. It is filled again each time the page opens and after
-- each Remove.
local function NameList(field, title, tip)
    local choices, chosen = {}, nil
    local ref = "FurysQualityOfLife_GF_" .. field
    local function Fill()
        ZO_ClearNumericallyIndexedTable(choices)
        if QOL.SV()[field] then
            for _, name in ipairs(QOL.GroupFinderListChoices(field)) do choices[#choices + 1] = name end
        end
        if #choices == 0 then choices[1] = G(SI_FURYSQUALITYOFLIFE_GF_LIST_EMPTY) end
        chosen = choices[1]
        local drop = _G[ref]
        if drop then
            drop:UpdateChoices(choices)
            drop:UpdateValue()
        end
    end
    local function NothingToRemove()
        local sv = QOL.SV()
        return not sv.gf or not sv[field] or not sv[field][chosen]
    end
    local function Remove()
        QOL.SV()[field][chosen] = nil
        Fill()
        QOL.GroupFinderResearch()
    end
    QOL.gfListFills[#QOL.gfListFills + 1] = Fill
    Fill()
    local drop = Under("gf", { type = "dropdown", name = title, tooltip = tip, choices = choices, reference = ref, width = "half",
        getFunc = function() return chosen end, setFunc = function(value) chosen = value end })
    local button = Unless(NothingToRemove, HalfButton(G(SI_FURYSQUALITYOFLIFE_GF_REMOVE),
        G(SI_FURYSQUALITYOFLIFE_GF_REMOVE_TIP), Remove))
    return drop, button
end

-- One tick per group finder category: which ones the window's drop-down and key go through.
local function CategoryTicks()
    local ticks = {}
    for _, c in ipairs(QOL.GroupFinderCategoryChoices()) do
        ticks[#ticks + 1] = Under("gf", { type = "checkbox", name = c.name, default = true,
            tooltip = G(SI_FURYSQUALITYOFLIFE_GF_CATEGORY_TICK_TIP),
            getFunc = function() return not QOL.SV().gfSkipCat[c.id] end,
            setFunc = function(value) QOL.SV().gfSkipCat[c.id] = (not value) or nil end })
    end
    return ticks
end

local function ShowGroupFinder()
    QOL.SV().gfShown = true
    QOL.RefreshGroupFinder()
end

function B.AutoInvite()
    return Box(G(SI_FURYSQUALITYOFLIFE_AUTO_INVITE), On("autoInvite"), {
        Note(G(SI_FURYSQUALITYOFLIFE_INVITE_BY_CODE_ANYONE_WHO_TYPES_YOUR)),
        Cmd(SI_FURYSQUALITYOFLIFE_FAUTOINVITE_OPEN_OR_CLOSE_THE_AUTO),
        Tick("autoInvite", G(SI_FURYSQUALITYOFLIFE_AUTO_INVITE),
            G(SI_FURYSQUALITYOFLIFE_LETS_THE_WINDOW_FAUTOINVITE_AND_THE), QOL.RefreshAutoInvite),
        Under("autoInvite", HalfButton(G(SI_FURYSQUALITYOFLIFE_OPEN_AUTO_INVITE),
            G(SI_FURYSQUALITYOFLIFE_OPENS_THE_AUTO_INVITE_WINDOW_FAUTOINVITE), QOL.ToggleAutoInvite)),
        Under("autoInvite", HalfButton(G(SI_FURYSQUALITYOFLIFE_RESET_PLACE),
            G(SI_FURYSQUALITYOFLIFE_PUTS_THE_WINDOW_BACK_IN_THE), QOL.ResetAutoInviteSpot)),
        QOL.Theme.ChatLines("autoinvite"),
        OtherAddons(),
    })
end

function B.Callouts()
    return Box(G(SI_FURYSQUALITYOFLIFE_CHEST_AND_HEAVY_SACK), On("chestCallout", "sackCallout"), {
        Note(G(SI_FURYSQUALITYOFLIFE_ADDONS_CAN_T_SEND_CHAT_BY_2)),
        Switch("chestCallout", G(SI_FURYSQUALITYOFLIFE_CHEST_CALLOUT),
            G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_FINISH_PICKING_A_CHEST), QOL.RefreshCallouts),
        Switch("chestOverland", G(SI_FURYSQUALITYOFLIFE_CHESTS_OUTSIDE_DUNGEONS_TOO),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_CHEST_CALLOUT_IS)),
        Saved("chestText", { type = "editbox", name = G(SI_FURYSQUALITYOFLIFE_CHEST_TEXT),
            tooltip = G(SI_FURYSQUALITYOFLIFE_WHAT_THE_CHEST_CALLOUT_PUTS_IN), default = "Chest found (%s)" }),
        Switch("sackCallout", G(SI_FURYSQUALITYOFLIFE_HEAVY_SACK_CALLOUT),
            G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LOOT_A_HEAVY_SACK), QOL.RefreshCallouts),
        Saved("sackText", { type = "editbox", name = G(SI_FURYSQUALITYOFLIFE_HEAVY_SACK_TEXT),
            tooltip = G(SI_FURYSQUALITYOFLIFE_WHAT_THE_HEAVY_SACK_CALLOUT_PUTS), default = "Heavy sack here" }),
    })
end

-- Idea from AdvancedLockWeaponSwap (CloudrestSwap.lua)
function B.CloudrestSwap()
    return Box(G(SI_FURYSQUALITYOFLIFE_CLOUDREST_BAR_SWAP), On("cloudrestSwap"), {
        Note(G(SI_FURYSQUALITYOFLIFE_IN_CLOUDREST_VOLTAIC_OVERLOAD_HURTS_YOU_EACH)),
        Switch("cloudrestSwap", G(SI_FURYSQUALITYOFLIFE_LOCK_THE_BAR_SWAP_AFTER_ONE),
            G(SI_FURYSQUALITYOFLIFE_INSIDE_CLOUDREST_ONLY_AFTER_YOUR_FIRST), QOL.RefreshCloudrestSwap),
        OtherAddons(G(SI_FURYSQUALITYOFLIFE_IF_ANOTHER_ADDON_OF_YOURS_LOCKS)),
    })
end

function B.DismissPets()
    return Box(G(SI_FURYSQUALITYOFLIFE_DISMISS_PETS_AND_COMPANIONS), On("petsAway", "companionAway"), {
        Note(G(SI_FURYSQUALITYOFLIFE_PUTS_YOUR_VANITY_PET_AND_YOUR_COMPANION), G(SI_FURYSQUALITYOFLIFE_WHAT_IT_DOES)),
        Switch("petsAway", G(SI_FURYSQUALITYOFLIFE_PUT_MY_PET_AWAY),
            G(SI_FURYSQUALITYOFLIFE_PUTS_YOUR_VANITY_PET_AWAY_WHEN), QOL.RefreshPets),
        Switch("companionAway", G(SI_FURYSQUALITYOFLIFE_PUT_MY_COMPANION_AWAY),
            G(SI_FURYSQUALITYOFLIFE_PUTS_YOUR_COMPANION_AWAY_WHEN_YOU), QOL.RefreshPets),
        Note(G(SI_FURYSQUALITYOFLIFE_TRIALS_IS_TICKED_TO_BEGIN_WITH), G(SI_FURYSQUALITYOFLIFE_WHERE)),
        SwitchOn("petsTrials", G(SI_RAIDCATEGORY0), G(SI_FURYSQUALITYOFLIFE_PUT_THEM_AWAY_IN_TRIALS_TICKED),
            QOL.RefreshPets),
        Switch("petsDungeons", G(SI_FURYSQUALITYOFLIFE_GROUP_DUNGEONS_2),
            G(SI_FURYSQUALITYOFLIFE_PUT_THEM_AWAY_IN_GROUP_DUNGEONS), QOL.RefreshPets),
        Switch("petsArenas", G(SI_MAPFILTER19), G(SI_FURYSQUALITYOFLIFE_PUT_THEM_AWAY_IN_DRAGONSTAR_MAELSTROM),
            QOL.RefreshPets),
        Switch("petsEndless", G(SI_FURYSQUALITYOFLIFE_ENDLESS_ARCHIVE),
            G(SI_FURYSQUALITYOFLIFE_PUT_THEM_AWAY_IN_THE_ENDLESS), QOL.RefreshPets),
        Note(G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LEAVE_FOR_ANYWHERE_ELSE_2), G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LEAVE)),
        QOL.Theme.ChatLines("pets"),
    })
end

function B.DungeonOrder()
    return Box(G(SI_FURYSQUALITYOFLIFE_DUNGEON_A_TO_Z), On("dungeonSort", "dungeonDlcGold", "dungeonDaily"), {
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_PLEDGES_TODAY_S_AND_TOMORROW),
        Switch("dungeonSort", G(SI_FURYSQUALITYOFLIFE_DUNGEONS_IN_A_TO_Z_ORDER),
            G(SI_FURYSQUALITYOFLIFE_PUTS_THE_NORMAL_AND_VETERAN_DUNGEON_2), QOL.RefreshDungeons),
        Switch("dungeonDlcGold", G(SI_FURYSQUALITYOFLIFE_DLC_DUNGEONS_IN_GOLD),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_DUNGEONS_THAT_COME_WITH_A), QOL.RefreshDungeons),
        Switch("dungeonDaily", G(SI_FURYSQUALITYOFLIFE_MARK_TODAY_S_PLEDGES),
            G(SI_FURYSQUALITYOFLIFE_ADDS_DAILY_AFTER_TODAY_S_THREE), QOL.RefreshDungeons),
    })
end

local function GroupFinderIntro()
    return {
        Note(G(SI_FURYSQUALITYOFLIFE_GF_DESC)),
        Cmd(SI_FURYSQUALITYOFLIFE_GF_SLASH),
        Switch("gf", G(SI_FURYSQUALITYOFLIFE_GF_SWITCH), G(SI_FURYSQUALITYOFLIFE_GF_SWITCH_TIP),
            ShowGroupFinder),
        Sub(G(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        Note(G(SI_FURYSQUALITYOFLIFE_GF_CATEGORIES_NOTE)),
    }
end

local function GroupFinderShows()
    local hidden, removeHidden = NameList("gfHidden", G(SI_FURYSQUALITYOFLIFE_GF_HIDDEN_LIST),
        G(SI_FURYSQUALITYOFLIFE_GF_HIDDEN_LIST_TIP))
    return {
        Under("gf", TickOn("gfAllRoles", G(SI_FURYSQUALITYOFLIFE_GF_ALL_ROLES),
            G(SI_FURYSQUALITYOFLIFE_GF_ALL_ROLES_TIP), QOL.GroupFinderResearch)),
        Under("gf", Tick("gfHideCP", G(SI_FURYSQUALITYOFLIFE_GF_HIDE_CP), G(SI_FURYSQUALITYOFLIFE_GF_HIDE_CP_TIP),
            QOL.GroupFinderResearch)),
        Under("gf", TickOn("gfWords", G(SI_FURYSQUALITYOFLIFE_GF_WORDS), G(SI_FURYSQUALITYOFLIFE_GF_WORDS_TIP),
            QOL.GroupFinderResearch)),
        { type = "editbox", name = G(SI_FURYSQUALITYOFLIFE_GF_WORD_LIST),
            tooltip = G(SI_FURYSQUALITYOFLIFE_GF_WORD_LIST_TIP),
            disabled = function() return not QOL.SV().gf or not QOL.SV().gfWords end,
            getFunc = function() return QOL.GroupFinderWords() end,
            setFunc = function(value) QOL.SetGroupFinderWords(value) end,
            default = G(SI_FURYSQUALITYOFLIFE_GF_WORDS_DEFAULT) },
        Under("gf", TickOn("gfMarks", G(SI_FURYSQUALITYOFLIFE_GF_MARKS), G(SI_FURYSQUALITYOFLIFE_GF_MARKS_TIP),
            QOL.GroupFinderResearch)),
        Under("gf", TickOn("gfTipName", G(SI_FURYSQUALITYOFLIFE_GF_TIP_NAME),
            G(SI_FURYSQUALITYOFLIFE_GF_TIP_NAME_TIP))),
        hidden, removeHidden,
        Sub(G(SI_FURYSQUALITYOFLIFE_WHEN_IT_SHOWS)),
        Under("gf", Tick("gfHideInstance", G(SI_FURYSQUALITYOFLIFE_GF_HIDE_INSTANCE),
            G(SI_FURYSQUALITYOFLIFE_GF_HIDE_INSTANCE_TIP), QOL.RefreshGroupFinder)),
        Note(G(SI_FURYSQUALITYOFLIFE_GF_ALWAYS_HIDDEN)),
    }
end

local function GroupFinderAlerts()
    local watched, removeWatched = NameList("gfWatchList", G(SI_FURYSQUALITYOFLIFE_GF_WATCH_LIST),
        G(SI_FURYSQUALITYOFLIFE_GF_WATCH_LIST_TIP))
    return {
        Sub(G(SI_FURYSQUALITYOFLIFE_GF_ALERTS_AND_JOINING)),
        Under("gf", TickOn("gfWatch", G(SI_FURYSQUALITYOFLIFE_GF_WATCH), G(SI_FURYSQUALITYOFLIFE_GF_WATCH_TIP))),
        watched, removeWatched,
        Under("gf", Tick("gfWatchBoss", G(SI_FURYSQUALITYOFLIFE_GF_WATCH_BOSS),
            G(SI_FURYSQUALITYOFLIFE_GF_WATCH_BOSS_TIP))),
        Under("gf", { type = "editbox", name = G(SI_FURYSQUALITYOFLIFE_GF_WHISPER_TEXT),
            tooltip = G(SI_FURYSQUALITYOFLIFE_GF_WHISPER_TEXT_TIP),
            getFunc = function() return QOL.GroupFinderWhisper() end,
            setFunc = function(value) QOL.SetGroupFinderWhisper(value) end,
            default = G(SI_FURYSQUALITYOFLIFE_GF_WHISPER_DEFAULT) }),
        Under("gf", Tick("gfGearCheck", G(SI_FURYSQUALITYOFLIFE_GF_GEAR_CHECK),
            G(SI_FURYSQUALITYOFLIFE_GF_GEAR_CHECK_TIP))),
        Under("gf", TickOn("gfTools", G(SI_FURYSQUALITYOFLIFE_GF_TOOLS), G(SI_FURYSQUALITYOFLIFE_GF_TOOLS_TIP))),
    }
end

local function GroupFinderLook()
    local blacklist, removeBlacklisted = NameList("gfBlacklist", G(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST_LIST),
        G(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST_LIST_TIP))
    return {
        Sub(G(SI_LIBFURY_W_LOOK)),
        Under("gf", TickOn("gfVetButton", G(SI_FURYSQUALITYOFLIFE_GF_VET_BUTTON),
            G(SI_FURYSQUALITYOFLIFE_GF_VET_BUTTON_TIP), QOL.RefreshGroupFinder)),
        Under("gf", Tick("gfBlink", G(SI_FURYSQUALITYOFLIFE_GF_BLINK), G(SI_FURYSQUALITYOFLIFE_GF_BLINK_TIP),
            QOL.RefreshGroupFinder)),
        Under("gf", TickOn("gfGrow", G(SI_FURYSQUALITYOFLIFE_GF_GROW), G(SI_FURYSQUALITYOFLIFE_GF_GROW_TIP))),
        Under("gf", Saved("gfRows", { type = "slider", name = G(SI_FURYSQUALITYOFLIFE_GF_ROWS),
            tooltip = G(SI_FURYSQUALITYOFLIFE_GF_ROWS_TIP), min = 3, max = 30, step = 1,
            default = 15 }, QOL.RefreshGroupFinder)),
        Under("gf", Tick("gfLock", G(SI_FURYSQUALITYOFLIFE_LOCK_THE_WINDOW), G(SI_FURYSQUALITYOFLIFE_GF_LOCK_TIP))),
        Under("gf", Button(G(SI_FURYSQUALITYOFLIFE_RESET_WINDOW_SPOT), G(SI_FURYSQUALITYOFLIFE_GF_RESET_SPOT_TIP),
            QOL.ResetGroupFinderSpot)),
        Sub(G(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST_HEAD)),
        blacklist, removeBlacklisted,
        Note(G(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST_NOTE)),
        Note(G(SI_FURYSQUALITYOFLIFE_GF_KEYS_NOTE), G(SI_FURYSQUALITYOFLIFE_GF_KEYS)),
        OtherAddons(),
    }
end

function B.GroupFinder()
    return Box(G(SI_FURYSQUALITYOFLIFE_GF_BOX), On("gf"), GroupFinderIntro(), CategoryTicks(), GroupFinderShows(), GroupFinderAlerts(),
        GroupFinderLook())
end

function B.GroupNames()
    return Box(G(SI_FURYSQUALITYOFLIFE_GROUP_NAMES), On("groupNames", "boardNames", "emperorNames"), {
        Note(G(SI_FURYSQUALITYOFLIFE_SHOWS_NAMES_INSTEAD_OF_CHARACTER_NAMES_2)),
        Switch("groupNames", G(SI_FURYSQUALITYOFLIFE_NAMES_IN_THE_GROUP_WINDOW),
            G(SI_FURYSQUALITYOFLIFE_THE_GROUP_WINDOW_GROUP_MENU_SHOWS), QOL.RefreshGroupNames),
        Switch("boardNames", G(SI_FURYSQUALITYOFLIFE_NAMES_IN_THE_LEADERBOARDS),
            G(SI_FURYSQUALITYOFLIFE_THE_LEADERBOARDS_TRIALS_ARENAS_ENDLESS_ARCHIVE), QOL.RefreshGroupNames),
        Switch("emperorNames", G(SI_FURYSQUALITYOFLIFE_NAMES_IN_THE_EMPEROR_LIST),
            G(SI_FURYSQUALITYOFLIFE_THE_ALLIANCE_WAR_EMPEROR_LIST_SHOWS), QOL.RefreshGroupNames),
    })
end

function B.GroupFrames()
    return Box(G(SI_FURYSQUALITYOFLIFE_GROUP_FRAMES), On("groupFrames", "groupCompanions"), {
        Note(G(SI_FURYSQUALITYOFLIFE_OUR_OWN_GROUP_FRAMES_TANKS_FIRST)),
        Switch("groupFrames", G(SI_FURYSQUALITYOFLIFE_GROUP_FRAMES),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_OUR_GROUP_FRAMES_ON_THE), QOL.RefreshGroupFrames),
        Switch("groupHideGame", G(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_GROUP_FRAMES_2),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_GROUP_FRAMES_IS), QOL.RefreshGroupFrames),
        Sub(G(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        Switch("groupAlways", G(SI_FURYSQUALITYOFLIFE_SHOW_WHEN_NOT_IN_A_GROUP),
            G(SI_FURYSQUALITYOFLIFE_KEEPS_THE_GROUP_FRAMES_ON_SCREEN), QOL.RefreshGroupFrames),
        Switch("groupFade", G(SI_FURYSQUALITYOFLIFE_FADE_MEMBERS_OUT_OF_RANGE),
            G(SI_FURYSQUALITYOFLIFE_A_MEMBER_OUT_OF_SUPPORT_RANGE), QOL.RefreshGroupFrames),
        Switch("groupDeathSound", G(SI_FURYSQUALITYOFLIFE_DEATH_SOUND),
            G(SI_FURYSQUALITYOFLIFE_PLAYS_A_SOUND_WHEN_A_GROUP), QOL.RefreshGroupFrames),
        Sub(G(SI_FURYSQUALITYOFLIFE_GROUP_COMPANIONS)),
        Switch("groupCompanions", G(SI_FURYSQUALITYOFLIFE_GROUP_COMPANIONS),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_EVERY_COMPANION_IN_YOUR_GROUP), QOL.RefreshGroupFrames),
        Switch("companionHideGame", G(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_COMPANION_FRAME_2),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_GROUP_COMPANIONS_IS), QOL.RefreshGroupFrames),
    })
end

function B.QueueAlert()
    return Box(G(SI_FURYSQUALITYOFLIFE_QUEUE_ALERT), On("queueAlert", "queueAccept"), {
        Switch("queueAlert", G(SI_FURYSQUALITYOFLIFE_ALERT_WHEN_A_QUEUE_IS_READY),
            G(SI_FURYSQUALITYOFLIFE_PLAYS_A_SOUND_AND_FLASHES_YOUR), QOL.RefreshQueueAlert),
        SoundDrop("queueSound", G(SI_FURYSQUALITYOFLIFE_QUEUE_ALERT_SOUND),
            G(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_QUEUE_ALERT_PLAYS), "DUEL_START"),
        Button(G(SI_FURYSQUALITYOFLIFE_TRY_THE_QUEUE_ALERT), G(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE_2),
            QOL.QueueAlert),
        Switch("queueAccept", G(SI_FURYSQUALITYOFLIFE_ACCEPT_THE_READY_CHECK_FOR_ME),
            G(SI_FURYSQUALITYOFLIFE_WHEN_THE_DUNGEON_FINDER_A_BATTLEGROUND_2), QOL.RefreshQueueAccept),
        Under("queueAccept", Saved("queueAcceptDelay", { type = "slider",
            name = G(SI_FURYSQUALITYOFLIFE_WAIT_BEFORE_ACCEPTING),
            tooltip = G(SI_FURYSQUALITYOFLIFE_HOW_MANY_SECONDS_TO_WAIT_BEFORE), min = 0, max = 10, step = 1,
            default = 3 })),
        QOL.Theme.ChatLines("queue"),
    })
end

function B.QuestTracker()
    return Box(G(SI_FURYSQUALITYOFLIFE_QUEST_TRACKER_IN_TRIALS), On("trackerHide"), {
        Switch("trackerHide", G(SI_FURYSQUALITYOFLIFE_HIDE_THE_QUEST_TRACKER_IN_TRIALS),
            G(SI_FURYSQUALITYOFLIFE_HIDES_THE_QUEST_TRACKER_TOP_RIGHT_2), QOL.RefreshQuestTracker),
        Under("trackerHide", Tick("trackerDungeons", G(SI_FURYSQUALITYOFLIFE_IN_GROUP_DUNGEONS_AND_ARENAS_TOO),
            G(SI_FURYSQUALITYOFLIFE_ALSO_HIDES_IT_IN_GROUP_DUNGEONS), QOL.RefreshQuestTracker)),
    })
end

-- Idea from Dungeon Queue 4 Stickerbook (Stickerbook.lua)
function B.StickerbookQueue()
    return Box(G(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE), On("stickerQueue"), {
        Note(G(SI_FURYSQUALITYOFLIFE_A_STICKERBOOK_QUEUE_DROP_DOWN_BESIDE_THE)),
        Switch("stickerQueue", G(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE_DROP_DOWN),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_THE_STICKERBOOK_QUEUE_DROP_DOWN), QOL.RefreshStickerbook),
        OtherAddons(G(SI_FURYSQUALITYOFLIFE_IF_ANOTHER_ADDON_OF_YOURS_TICKS)),
    })
end
