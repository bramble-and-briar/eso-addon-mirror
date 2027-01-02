-- Fury's Quality of Life - settings page, the group "Groups and dungeons": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local Text = GetString
local Box, On, Sub, Note, OtherAddons = P.Box, P.On, P.Sub, P.Note, P.OtherAddons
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
        if #choices == 0 then choices[1] = Text(SI_FURYSQUALITYOFLIFE_GF_LIST_EMPTY) end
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
    local button = Unless(NothingToRemove, HalfButton(Text(SI_FURYSQUALITYOFLIFE_GF_REMOVE),
        Text(SI_FURYSQUALITYOFLIFE_GF_REMOVE_TIP), Remove))
    return drop, button
end

-- One tick per group finder category: which ones the window's drop-down and key go through.
local function CategoryTicks()
    local ticks = {}
    for _, c in ipairs(QOL.GroupFinderCategoryChoices()) do
        ticks[#ticks + 1] = Under("gf", { type = "checkbox", name = c.name, default = true,
            tooltip = Text(SI_FURYSQUALITYOFLIFE_GF_CATEGORY_TICK_TIP),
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
    return Box(Text(SI_FURYSQUALITYOFLIFE_AUTO_INVITE), On("autoInvite"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_INVITE_BY_CODE_ANYONE_WHO_TYPES_YOUR)),
        Tick("autoInvite", Text(SI_FURYSQUALITYOFLIFE_AUTO_INVITE),
            Text(SI_FURYSQUALITYOFLIFE_LETS_THE_WINDOW_FAUTOINVITE_AND_THE), QOL.RefreshAutoInvite),
        Under("autoInvite", HalfButton(Text(SI_FURYSQUALITYOFLIFE_OPEN_AUTO_INVITE),
            Text(SI_FURYSQUALITYOFLIFE_OPENS_THE_AUTO_INVITE_WINDOW_FAUTOINVITE), QOL.ToggleAutoInvite)),
        Under("autoInvite", HalfButton(Text(SI_FURYSQUALITYOFLIFE_RESET_PLACE),
            Text(SI_FURYSQUALITYOFLIFE_PUTS_THE_WINDOW_BACK_IN_THE), QOL.ResetAutoInviteSpot)),
        QOL.Theme.ChatLines("autoinvite"),
        OtherAddons(),
    })
end

function B.Callouts()
    return Box(Text(SI_FURYSQUALITYOFLIFE_CHEST_AND_HEAVY_SACK), On("chestCallout", "sackCallout"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_ADDONS_CAN_T_SEND_CHAT_BY_2)),
        Switch("chestCallout", Text(SI_FURYSQUALITYOFLIFE_CHEST_CALLOUT),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_FINISH_PICKING_A_CHEST), QOL.RefreshCallouts),
        Switch("chestOverland", Text(SI_FURYSQUALITYOFLIFE_CHESTS_OUTSIDE_DUNGEONS_TOO),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_CHEST_CALLOUT_IS)),
        Saved("chestText", { type = "editbox", name = Text(SI_FURYSQUALITYOFLIFE_CHEST_TEXT),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_WHAT_THE_CHEST_CALLOUT_PUTS_IN), default = "Chest found (%s)" }),
        Switch("sackCallout", Text(SI_FURYSQUALITYOFLIFE_HEAVY_SACK_CALLOUT),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LOOT_A_HEAVY_SACK), QOL.RefreshCallouts),
        Saved("sackText", { type = "editbox", name = Text(SI_FURYSQUALITYOFLIFE_HEAVY_SACK_TEXT),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_WHAT_THE_HEAVY_SACK_CALLOUT_PUTS), default = "Heavy sack here" }),
    })
end

-- Idea from AdvancedLockWeaponSwap (CloudrestSwap.lua)
function B.CloudrestSwap()
    return Box(Text(SI_FURYSQUALITYOFLIFE_CLOUDREST_BAR_SWAP), On("cloudrestSwap"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_IN_CLOUDREST_VOLTAIC_OVERLOAD_HURTS_YOU_EACH)),
        Switch("cloudrestSwap", Text(SI_FURYSQUALITYOFLIFE_LOCK_THE_BAR_SWAP_AFTER_ONE),
            Text(SI_FURYSQUALITYOFLIFE_INSIDE_CLOUDREST_ONLY_AFTER_YOUR_FIRST), QOL.RefreshCloudrestSwap),
        OtherAddons(Text(SI_FURYSQUALITYOFLIFE_IF_ANOTHER_ADDON_OF_YOURS_LOCKS)),
    })
end

function B.DismissPets()
    return Box(Text(SI_FURYSQUALITYOFLIFE_DISMISS_PETS_AND_COMPANIONS), On("petsAway", "companionAway"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_PUTS_YOUR_VANITY_PET_AND_YOUR_COMPANION), Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_DOES)),
        Switch("petsAway", Text(SI_FURYSQUALITYOFLIFE_PUT_MY_PET_AWAY),
            Text(SI_FURYSQUALITYOFLIFE_PUTS_YOUR_VANITY_PET_AWAY_WHEN), QOL.RefreshPets),
        Switch("companionAway", Text(SI_FURYSQUALITYOFLIFE_PUT_MY_COMPANION_AWAY),
            Text(SI_FURYSQUALITYOFLIFE_PUTS_YOUR_COMPANION_AWAY_WHEN_YOU), QOL.RefreshPets),
        Note(Text(SI_FURYSQUALITYOFLIFE_TRIALS_IS_TICKED_TO_BEGIN_WITH), Text(SI_FURYSQUALITYOFLIFE_WHERE)),
        SwitchOn("petsTrials", Text(SI_RAIDCATEGORY0), Text(SI_FURYSQUALITYOFLIFE_PUT_THEM_AWAY_IN_TRIALS_TICKED),
            QOL.RefreshPets),
        Switch("petsDungeons", Text(SI_FURYSQUALITYOFLIFE_GROUP_DUNGEONS_2),
            Text(SI_FURYSQUALITYOFLIFE_PUT_THEM_AWAY_IN_GROUP_DUNGEONS), QOL.RefreshPets),
        Switch("petsArenas", Text(SI_MAPFILTER19), Text(SI_FURYSQUALITYOFLIFE_PUT_THEM_AWAY_IN_DRAGONSTAR_MAELSTROM),
            QOL.RefreshPets),
        Switch("petsEndless", Text(SI_FURYSQUALITYOFLIFE_ENDLESS_ARCHIVE),
            Text(SI_FURYSQUALITYOFLIFE_PUT_THEM_AWAY_IN_THE_ENDLESS), QOL.RefreshPets),
        Note(Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LEAVE_FOR_ANYWHERE_ELSE_2), Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LEAVE)),
        QOL.Theme.ChatLines("pets"),
    })
end

function B.DungeonOrder()
    return Box(Text(SI_FURYSQUALITYOFLIFE_DUNGEON_A_TO_Z), On("dungeonSort", "dungeonDlcGold", "dungeonDaily"), {
        Switch("dungeonSort", Text(SI_FURYSQUALITYOFLIFE_DUNGEONS_IN_A_TO_Z_ORDER),
            Text(SI_FURYSQUALITYOFLIFE_PUTS_THE_NORMAL_AND_VETERAN_DUNGEON_2), QOL.RefreshDungeons),
        Switch("dungeonDlcGold", Text(SI_FURYSQUALITYOFLIFE_DLC_DUNGEONS_IN_GOLD),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_DUNGEONS_THAT_COME_WITH_A), QOL.RefreshDungeons),
        Switch("dungeonDaily", Text(SI_FURYSQUALITYOFLIFE_MARK_TODAY_S_PLEDGES),
            Text(SI_FURYSQUALITYOFLIFE_ADDS_DAILY_AFTER_TODAY_S_THREE), QOL.RefreshDungeons),
    })
end

-- Today's and tomorrow's pledges, read again each time the card shows.
function B.Pledges()
    return Box(Text(SI_FURYSQUALITYOFLIFE_PLEDGES), nil, {
        Note(Text(SI_FURYSQUALITYOFLIFE_PLEDGES_TEXT)),
        Note(function() return table.concat({ QOL.PledgeLines() }, "\n") end),
        Button(Text(SI_FURYSQUALITYOFLIFE_PLEDGES_SAY), Text(SI_FURYSQUALITYOFLIFE_PLEDGES_SAY_TIP), QOL.PledgesChat),
    })
end

local function GroupFinderIntro()
    return {
        Note(Text(SI_FURYSQUALITYOFLIFE_GF_DESC)),
        Switch("gf", Text(SI_FURYSQUALITYOFLIFE_GF_SWITCH), Text(SI_FURYSQUALITYOFLIFE_GF_SWITCH_TIP),
            ShowGroupFinder),
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        Note(Text(SI_FURYSQUALITYOFLIFE_GF_CATEGORIES_NOTE)),
    }
end

local function GroupFinderShows()
    local hidden, removeHidden = NameList("gfHidden", Text(SI_FURYSQUALITYOFLIFE_GF_HIDDEN_LIST),
        Text(SI_FURYSQUALITYOFLIFE_GF_HIDDEN_LIST_TIP))
    return {
        Under("gf", TickOn("gfAllRoles", Text(SI_FURYSQUALITYOFLIFE_GF_ALL_ROLES),
            Text(SI_FURYSQUALITYOFLIFE_GF_ALL_ROLES_TIP), QOL.GroupFinderResearch)),
        Under("gf", Tick("gfHideCP", Text(SI_FURYSQUALITYOFLIFE_GF_HIDE_CP), Text(SI_FURYSQUALITYOFLIFE_GF_HIDE_CP_TIP),
            QOL.GroupFinderResearch)),
        Under("gf", TickOn("gfWords", Text(SI_FURYSQUALITYOFLIFE_GF_WORDS), Text(SI_FURYSQUALITYOFLIFE_GF_WORDS_TIP),
            QOL.GroupFinderResearch)),
        { type = "editbox", name = Text(SI_FURYSQUALITYOFLIFE_GF_WORD_LIST),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_GF_WORD_LIST_TIP),
            disabled = function() return not QOL.SV().gf or not QOL.SV().gfWords end,
            getFunc = function() return QOL.GroupFinderWords() end,
            setFunc = function(value) QOL.SetGroupFinderWords(value) end,
            default = Text(SI_FURYSQUALITYOFLIFE_GF_WORDS_DEFAULT) },
        Under("gf", TickOn("gfMarks", Text(SI_FURYSQUALITYOFLIFE_GF_MARKS), Text(SI_FURYSQUALITYOFLIFE_GF_MARKS_TIP),
            QOL.GroupFinderResearch)),
        Under("gf", TickOn("gfTipName", Text(SI_FURYSQUALITYOFLIFE_GF_TIP_NAME),
            Text(SI_FURYSQUALITYOFLIFE_GF_TIP_NAME_TIP))),
        hidden, removeHidden,
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHEN_IT_SHOWS)),
        Under("gf", Tick("gfHideInstance", Text(SI_FURYSQUALITYOFLIFE_GF_HIDE_INSTANCE),
            Text(SI_FURYSQUALITYOFLIFE_GF_HIDE_INSTANCE_TIP), QOL.RefreshGroupFinder)),
        Note(Text(SI_FURYSQUALITYOFLIFE_GF_ALWAYS_HIDDEN)),
    }
end

local function GroupFinderAlerts()
    local watched, removeWatched = NameList("gfWatchList", Text(SI_FURYSQUALITYOFLIFE_GF_WATCH_LIST),
        Text(SI_FURYSQUALITYOFLIFE_GF_WATCH_LIST_TIP))
    return {
        Sub(Text(SI_FURYSQUALITYOFLIFE_GF_ALERTS_AND_JOINING)),
        Under("gf", TickOn("gfWatch", Text(SI_FURYSQUALITYOFLIFE_GF_WATCH), Text(SI_FURYSQUALITYOFLIFE_GF_WATCH_TIP))),
        watched, removeWatched,
        Under("gf", Tick("gfWatchBoss", Text(SI_FURYSQUALITYOFLIFE_GF_WATCH_BOSS),
            Text(SI_FURYSQUALITYOFLIFE_GF_WATCH_BOSS_TIP))),
        Under("gf", { type = "editbox", name = Text(SI_FURYSQUALITYOFLIFE_GF_WHISPER_TEXT),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_GF_WHISPER_TEXT_TIP),
            getFunc = function() return QOL.GroupFinderWhisper() end,
            setFunc = function(value) QOL.SetGroupFinderWhisper(value) end,
            default = Text(SI_FURYSQUALITYOFLIFE_GF_WHISPER_DEFAULT) }),
        Under("gf", Tick("gfGearCheck", Text(SI_FURYSQUALITYOFLIFE_GF_GEAR_CHECK),
            Text(SI_FURYSQUALITYOFLIFE_GF_GEAR_CHECK_TIP))),
        Under("gf", TickOn("gfTools", Text(SI_FURYSQUALITYOFLIFE_GF_TOOLS), Text(SI_FURYSQUALITYOFLIFE_GF_TOOLS_TIP))),
    }
end

local function GroupFinderLook()
    local blacklist, removeBlacklisted = NameList("gfBlacklist", Text(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST_LIST),
        Text(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST_LIST_TIP))
    return {
        Sub(Text(SI_LIBFURY_W_LOOK)),
        Under("gf", TickOn("gfVetButton", Text(SI_FURYSQUALITYOFLIFE_GF_VET_BUTTON),
            Text(SI_FURYSQUALITYOFLIFE_GF_VET_BUTTON_TIP), QOL.RefreshGroupFinder)),
        Under("gf", Tick("gfBlink", Text(SI_FURYSQUALITYOFLIFE_GF_BLINK), Text(SI_FURYSQUALITYOFLIFE_GF_BLINK_TIP),
            QOL.RefreshGroupFinder)),
        Under("gf", TickOn("gfGrow", Text(SI_FURYSQUALITYOFLIFE_GF_GROW), Text(SI_FURYSQUALITYOFLIFE_GF_GROW_TIP))),
        Under("gf", Saved("gfRows", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_GF_ROWS),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_GF_ROWS_TIP), min = 3, max = 30, step = 1,
            default = 15 }, QOL.RefreshGroupFinder)),
        Under("gf", Tick("gfLock", Text(SI_FURYSQUALITYOFLIFE_LOCK_THE_WINDOW), Text(SI_FURYSQUALITYOFLIFE_GF_LOCK_TIP))),
        Under("gf", Button(Text(SI_FURYSQUALITYOFLIFE_RESET_WINDOW_SPOT), Text(SI_FURYSQUALITYOFLIFE_GF_RESET_SPOT_TIP),
            QOL.ResetGroupFinderSpot)),
        Sub(Text(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST_HEAD)),
        blacklist, removeBlacklisted,
        Note(Text(SI_FURYSQUALITYOFLIFE_GF_BLACKLIST_NOTE)),
        OtherAddons(),
    }
end

function B.GroupFinder()
    return Box(Text(SI_FURYSQUALITYOFLIFE_GF_BOX), On("gf"), GroupFinderIntro(), CategoryTicks(), GroupFinderShows(), GroupFinderAlerts(),
        GroupFinderLook())
end

function B.GroupNames()
    return Box(Text(SI_FURYSQUALITYOFLIFE_GROUP_NAMES), On("groupNames", "boardNames", "emperorNames"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_SHOWS_NAMES_INSTEAD_OF_CHARACTER_NAMES_2)),
        Switch("groupNames", Text(SI_FURYSQUALITYOFLIFE_NAMES_IN_THE_GROUP_WINDOW),
            Text(SI_FURYSQUALITYOFLIFE_THE_GROUP_WINDOW_GROUP_MENU_SHOWS), QOL.RefreshGroupNames),
        Switch("boardNames", Text(SI_FURYSQUALITYOFLIFE_NAMES_IN_THE_LEADERBOARDS),
            Text(SI_FURYSQUALITYOFLIFE_THE_LEADERBOARDS_TRIALS_ARENAS_ENDLESS_ARCHIVE), QOL.RefreshGroupNames),
        Switch("emperorNames", Text(SI_FURYSQUALITYOFLIFE_NAMES_IN_THE_EMPEROR_LIST),
            Text(SI_FURYSQUALITYOFLIFE_THE_ALLIANCE_WAR_EMPEROR_LIST_SHOWS), QOL.RefreshGroupNames),
    })
end

function B.GroupFrames()
    return Box(Text(SI_FURYSQUALITYOFLIFE_GROUP_FRAMES), On("groupFrames", "groupCompanions"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_OUR_OWN_GROUP_FRAMES_TANKS_FIRST)),
        Switch("groupFrames", Text(SI_FURYSQUALITYOFLIFE_GROUP_FRAMES),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_OUR_GROUP_FRAMES_ON_THE), QOL.RefreshGroupFrames),
        Switch("groupHideGame", Text(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_GROUP_FRAMES_2),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_GROUP_FRAMES_IS), QOL.RefreshGroupFrames),
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        Switch("groupAlways", Text(SI_FURYSQUALITYOFLIFE_SHOW_WHEN_NOT_IN_A_GROUP),
            Text(SI_FURYSQUALITYOFLIFE_KEEPS_THE_GROUP_FRAMES_ON_SCREEN), QOL.RefreshGroupFrames),
        Switch("groupFade", Text(SI_FURYSQUALITYOFLIFE_FADE_MEMBERS_OUT_OF_RANGE),
            Text(SI_FURYSQUALITYOFLIFE_A_MEMBER_OUT_OF_SUPPORT_RANGE), QOL.RefreshGroupFrames),
        Switch("groupDeathSound", Text(SI_FURYSQUALITYOFLIFE_DEATH_SOUND),
            Text(SI_FURYSQUALITYOFLIFE_PLAYS_A_SOUND_WHEN_A_GROUP), QOL.RefreshGroupFrames),
        Sub(Text(SI_FURYSQUALITYOFLIFE_GROUP_COMPANIONS)),
        Switch("groupCompanions", Text(SI_FURYSQUALITYOFLIFE_GROUP_COMPANIONS),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_EVERY_COMPANION_IN_YOUR_GROUP), QOL.RefreshGroupFrames),
        Switch("companionHideGame", Text(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_COMPANION_FRAME_2),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_GROUP_COMPANIONS_IS), QOL.RefreshGroupFrames),
    })
end

function B.QueueAlert()
    return Box(Text(SI_FURYSQUALITYOFLIFE_QUEUE_ALERT), On("queueAlert", "queueAccept"), {
        Switch("queueAlert", Text(SI_FURYSQUALITYOFLIFE_ALERT_WHEN_A_QUEUE_IS_READY),
            Text(SI_FURYSQUALITYOFLIFE_PLAYS_A_SOUND_AND_FLASHES_YOUR), QOL.RefreshQueueAlert),
        SoundDrop("queueSound", Text(SI_FURYSQUALITYOFLIFE_QUEUE_ALERT_SOUND),
            Text(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_QUEUE_ALERT_PLAYS), "DUEL_START"),
        Button(Text(SI_FURYSQUALITYOFLIFE_TRY_THE_QUEUE_ALERT), Text(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE_2),
            QOL.QueueAlert),
        Switch("queueAccept", Text(SI_FURYSQUALITYOFLIFE_ACCEPT_THE_READY_CHECK_FOR_ME),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_THE_DUNGEON_FINDER_A_BATTLEGROUND_2), QOL.RefreshQueueAccept),
        Under("queueAccept", Saved("queueAcceptDelay", { type = "slider",
            name = Text(SI_FURYSQUALITYOFLIFE_WAIT_BEFORE_ACCEPTING),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_HOW_MANY_SECONDS_TO_WAIT_BEFORE), min = 0, max = 10, step = 1,
            default = 3 })),
        QOL.Theme.ChatLines("queue"),
    })
end

function B.QuestTracker()
    return Box(Text(SI_FURYSQUALITYOFLIFE_QUEST_TRACKER_IN_TRIALS), On("trackerHide"), {
        Switch("trackerHide", Text(SI_FURYSQUALITYOFLIFE_HIDE_THE_QUEST_TRACKER_IN_TRIALS),
            Text(SI_FURYSQUALITYOFLIFE_HIDES_THE_QUEST_TRACKER_TOP_RIGHT_2), QOL.RefreshQuestTracker),
        Under("trackerHide", Tick("trackerDungeons", Text(SI_FURYSQUALITYOFLIFE_IN_GROUP_DUNGEONS_AND_ARENAS_TOO),
            Text(SI_FURYSQUALITYOFLIFE_ALSO_HIDES_IT_IN_GROUP_DUNGEONS), QOL.RefreshQuestTracker)),
    })
end

-- Idea from Dungeon Queue 4 Stickerbook (Stickerbook.lua)
function B.StickerbookQueue()
    return Box(Text(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE), On("stickerQueue"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_A_STICKERBOOK_QUEUE_DROP_DOWN_BESIDE_THE)),
        Switch("stickerQueue", Text(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE_DROP_DOWN),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_THE_STICKERBOOK_QUEUE_DROP_DOWN), QOL.RefreshStickerbook),
        OtherAddons(Text(SI_FURYSQUALITYOFLIFE_IF_ANOTHER_ADDON_OF_YOURS_TICKS)),
    })
end
