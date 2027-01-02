-- Fury's Quality of Life - the eight kinds of help. Every feature box (SettingsCombat, Gear, Groups, Popups, Upkeep,
-- World) is sorted here by what it does for you. A row is one feature; the choices that repeat (a button, by
-- itself, an alert, a sound...) are the small buttons at its end, and the rest of the box is on the row's card.
-- The settings window and the game's settings page are both made from this list (LibFury, SettingsKinds.lua).

local QOL = FurysQualityOfLife
local Text = GetString

-- What the small buttons say.
local COLUMNS = { button = SI_LIBFURY_KIND_BUTTON, auto = SI_LIBFURY_KIND_AUTO, alert = SI_LIBFURY_KIND_ALERT,
    sound = SI_LIBFURY_W_SOUND, chat = SI_LIBFURY_KIND_CHAT, skip = SI_LIBFURY_KIND_SKIP, show = SI_LIBFURY_KIND_SHOW,
    hide = SI_LIBFURY_KIND_HIDE, on = SI_CHECK_BUTTON_ON }

-- A row: its box (the key in QOL.SettingsBoxes), then column = the saved field of the switch behind that button.
-- chat = true: the box's Chat lines list. own: more fields of this row. A box with several rows is split where a
-- row's switch stands; main: gets what is left over. prefix: box name before the row's. box: the box's name.
local KINDS = {
    { title = SI_FURYSQUALITYOFLIFE_KIND_DO, text = SI_FURYSQUALITYOFLIFE_KIND_DO_TEXT, columns = { "button", "auto" },
        rows = {
            { "ArmorLock", button = "lockButtons" }, { "AutoCharge", auto = "chargeWeapons" },
            { "AutoInvite", auto = "autoInvite" }, { "AutoRepair", auto = "repairKits", own = { "repairMerchant" } },
            { "Callouts", auto = "chestCallout" }, { "Callouts", auto = "sackCallout" },
            { "CloudrestSwap", auto = "cloudrestSwap" }, { "CombatLog" },
            { "Containers", button = "openAll", auto = "bonusOpen" }, { "CraftOrder" },
            { "Deconstruct", button = "selectAll", auto = "autoDecon" }, { "DestroyWrits", button = "destroyWrits" },
            { "DismissPets", auto = "petsAway" }, { "Fishing", auto = "fishBait", prefix = true },
            { "Fishing", button = "filletButton", auto = "autoFillet", prefix = true }, { "Food", auto = "foodEat" },
            { "GroupShare", auto = "shareNumbers" }, { "LinkGear" },
            { "RefineAll", button = "refineAll", auto = "autoRefine" }, { "SneakLoot", auto = "stolenSneak" },
            { "StickerbookBind", auto = "bindOnLoot" }, { "TomeChallenges", auto = "tomeClaim" },
            { "Werewolf", auto = "wolfPounce", prefix = true }, { "Werewolf", auto = "wolfBack", prefix = true },
            { "Werewolf", auto = "wolfHunger", prefix = true }, { "Werewolf", auto = "wolfFrenzy", prefix = true },
        } },
    { title = SI_FURYSQUALITYOFLIFE_KIND_TELL, text = SI_FURYSQUALITYOFLIFE_KIND_TELL_TEXT,
        columns = { "alert", "sound", "chat" },
        rows = {
            { "AutoCharge", alert = "chargeWarn", sound = "chargeSound", chat = true },
            { "AutoRepair", alert = "repairWarn", sound = "repairSound", chat = true },
            { "Fishing", alert = "fishAlert", sound = "fishSound", prefix = true },
            { "Fishing", alert = "fishBagWarn", prefix = true }, { "Fishing", alert = "fishRare", prefix = true },
            { "Food", alert = "foodWarn", sound = "foodWarnSound", chat = true }, { "GearCheck", alert = "gearCheck" },
            { "Pledges" },
            { "QueueAlert", alert = "queueAlert", sound = "queueSound", chat = true },
            { "Rapport", alert = "rapportLines" }, { "Reminders", alert = "researchRemind" },
            { "Reminders", alert = "ridingRemind" },
            { "StackTracker", alert = "stackWarn", sound = "stackWarnSound", prefix = true },
            { "SurveyMaps", alert = "surveysAlertScreen", sound = "surveysAlertSound", prefix = true },
            { "WhoPulled", alert = "pullCallout", chat = true },
        } },
    { title = SI_FURYSQUALITYOFLIFE_KIND_ASK, text = SI_FURYSQUALITYOFLIFE_KIND_ASK_TEXT, columns = { "skip" },
        rows = {
            { "AutoConfirm", skip = "lockedConfirm" }, { "AutoConfirm", skip = "destroyConfirm" },
            { "CloseBooks", skip = "booksClose" }, { "CloseBooks", skip = "motifBooksClose" },
            { "FriendLines", skip = "friendLines" }, { "GroupNotices", skip = "leaveNoAsk" },
            { "GroupNotices", skip = "largeNoAsk" }, { "LeaderPrompt", skip = "leaderNoPrompt" },
            { "MailNotices", skip = "mailNoAsk" }, { "QueueAlert", skip = "queueAccept" },
            { "SkipDialog", skip = "skipArmory", prefix = true }, { "SkipDialog", skip = "skipBank", prefix = true },
            { "SkipDialog", skip = "skipDecon", prefix = true }, { "SkipDialog", skip = "skipFence", prefix = true },
            { "SkipDialog", skip = "skipLaunder", prefix = true }, { "SkipDialog", skip = "skipMerchant", prefix = true },
            { "SkipDialog", skip = "skipStable", prefix = true }, { "Wayshrine", skip = "wayshrineNoAsk" },
        } },
    { title = SI_FURYSQUALITYOFLIFE_KIND_SHOW, text = SI_FURYSQUALITYOFLIFE_KIND_SHOW_TEXT, columns = { "show", "hide" },
        rows = {
            { "CommandCenter" }, { "GroupFinder", show = "gf" },
            { "GroupFrames", show = "groupFrames", hide = "groupHideGame" },
            { "GroupFrames", show = "groupCompanions", hide = "companionHideGame" }, { "Leads", show = "leads" },
            { "LootHistory", show = "lootHist", hide = "lootHideGame" }, { "MoveWindows" },
            { "QuestTracker", hide = "trackerHide" },
            { "QuickslotPicker", show = "quickPicker" }, { "ResourceBars", show = "resBars", hide = "resHideGame" },
            { "RunSummary", show = "runSummary" }, { "SidePanel", show = "panelOn" },
            { "SkillBars", show = "barWidget", hide = "barHideGame" }, { "StackTracker", main = true },
            { "SurveyMaps", show = "surveys", main = true, box = true },
        } },
    { title = SI_FURYSQUALITYOFLIFE_KIND_CHAT, text = SI_FURYSQUALITYOFLIFE_KIND_CHAT_TEXT, columns = { "on" },
        rows = {
            { "ChatNotes", on = "notes" }, { "OwnChat", on = "ownChat" }, { "ChatWindows", on = "chatWindows" },
        } },
    { title = SI_FURYSQUALITYOFLIFE_KIND_TIDY, text = SI_FURYSQUALITYOFLIFE_KIND_TIDY_TEXT, columns = { "on" },
        rows = {
            { "ArmoryStyle", on = "armoryStyle" }, { "DungeonOrder", on = "dungeonSort" },
            { "DungeonOrder", on = "dungeonDlcGold" }, { "DungeonOrder", on = "dungeonDaily" },
            { "GearSets", on = "gearSetsBank" }, { "GroupNames", on = "groupNames" }, { "GroupNames", on = "boardNames" },
            { "GroupNames", on = "emperorNames" }, { "StickerbookQueue", on = "stickerQueue" },
        } },
    { title = SI_FURYSQUALITYOFLIFE_KIND_UI, text = SI_FURYSQUALITYOFLIFE_KIND_UI_TEXT, columns = { "on" },
        rows = {
            { "UiLists", on = "uiTallLists" }, { "UiLists", on = "uiSlimRows" }, { "UiLists", on = "uiIconStill" },
            { "UiLists", on = "uiShortTop" }, { "UiAddons", on = "uiTallAddons" },
            { "UiMenus", on = "uiQuickMenus" }, { "UiTurn", on = "uiNoTurn" },
            { "UiActions", on = "uiKeepActions" }, { "UiKeyBar", on = "uiSmallBar" },
            { "UiOpen", on = "uiOpenQuests" }, { "UiOpen", on = "uiOpenSkills" },
            { "UiCompass", on = "uiCompassRed" }, { "UiDark", on = "uiDarkBacks" }, { "UiShort", on = "uiShortFooter" },
            { "UiLoot", on = "uiLootFit" },
        } },
    { title = SI_FURYSQUALITYOFLIFE_KIND_HOUSE, text = SI_FURYSQUALITYOFLIFE_KIND_HOUSE_TEXT, columns = { "on" },
        rows = {
            { "GameSettings" }, { "HouseEditor", on = "houseEditor" }, { "Housefly" },
            { "HouseLights" },
        } },
}

-- What a row's card tells besides its settings: how it works, its slash commands, its keys (the ends of the names in
-- Bindings.xml). tipFirst: the switch's hover text comes before the rest. Each is found by the saved field of the
-- row's first small button, or by its box when it has none.
local SKIP = { tipFirst = true, about = { SI_FURYSQUALITYOFLIFE_TALKING_TO_A_BANKER_MERCHANT_STABLE,
    SI_FURYSQUALITYOFLIFE_HOLD_SHIFT_AS_YOU_START_TALKING } }
local INFO = {
    -- Do it for me
    lockButtons = {
        cmds = { SI_FURYSQUALITYOFLIFE_FQOL_LOCK_LOCK_EVERYTHING_YOU_ARE,
            SI_FURYSQUALITYOFLIFE_FQOL_UNLOCK_UNLOCK_EVERYTHING_YOU_ARE },
        keys = { "LOCK", "UNLOCK" },
    },
    chargeWeapons = {
        about = { SI_FURYSQUALITYOFLIFE_ORDINARY_FILLED_SOUL_GEMS_GO_FIRST,
            SI_FURYSQUALITYOFLIFE_WHERE_PICKS_GROUP_DUNGEONS_TRIALS_ARENAS_2 },
        cmds = { SI_FURYSQUALITYOFLIFE_FQOL_CHARGEDEBUG_LISTS_YOUR_WEAPONS_CHARGE },
    },
    autoInvite = {
        about = { SI_FURYSQUALITYOFLIFE_FILL_TO_SAYS_HOW_FAR_IT },
        cmds = { SI_FURYSQUALITYOFLIFE_FAUTOINVITE_OPEN_OR_CLOSE_THE_AUTO },
        keys = { "AUTO_INVITE" },
    },
    repairKits = {
        about = { SI_FURYSQUALITYOFLIFE_A_CROWN_REPAIR_KIT_FROM_THE, SI_FURYSQUALITYOFLIFE_OF_THE_ORDINARY_KITS_THE_CHEAPEST },
    },
    chestCallout = {
        about = { SI_FURYSQUALITYOFLIFE_CHESTS_WHEN_YOU_FINISH_PICKING_A, SI_FURYSQUALITYOFLIFE_YOU_CAN_CHANGE_BOTH_TEXTS_IN },
    },
    sackCallout = {
        about = { SI_FURYSQUALITYOFLIFE_HEAVY_SACKS_WHEN_YOU_LOOT_A, SI_FURYSQUALITYOFLIFE_ADDONS_CAN_T_SEND_CHAT_BY },
        cmds = { SI_FURYSQUALITYOFLIFE_CMD_SACKDEBUG },
    },
    CombatLog = {
        about = { SI_FURYSQUALITYOFLIFE_GROUP_DUNGEONS_TRIALS_AND_ARENAS_EACH, SI_FURYSQUALITYOFLIFE_A_LOG_MARKER_ON_SCREEN_ITS },
        cmds = { SI_FURYSQUALITYOFLIFE_FQOL_LOG_TURN_THE_COMBAT_LOG },
        keys = { "COMBAT_LOG" },
    },
    openAll = {
        about = { SI_FURYSQUALITYOFLIFE_OPEN_BONUS_CONTAINERS_AS_THEY_LAND, SI_FURYSQUALITYOFLIFE_ONLY_OUT_OF_COMBAT_WHEN_YOU },
        cmds = { SI_FURYSQUALITYOFLIFE_FQOL_OPENALL_OPEN_EVERY_CONTAINER_IN },
        keys = { "OPEN_ALL" },
    },
    CraftOrder = {
        about = { SI_FURYSQUALITYOFLIFE_CRAFT_GUIDE_2 },
        cmds = { SI_FURYSQUALITYOFLIFE_CRAFT_SLASH },
        keys = { "CRAFT_ORDER" },
    },
    selectAll = {
        about = { SI_FURYSQUALITYOFLIFE_SELECT_NONE_RIGHT_UNDER_IT_EMPTIES, SI_FURYSQUALITYOFLIFE_AFTER_EACH_CLICK_A_CHAT_LINE,
            SI_FURYSQUALITYOFLIFE_A_POP_UP_ASKS_FIRST_LISTING, SI_FURYSQUALITYOFLIFE_IT_WAITS_UNLESS_METICULOUS_DISASSEMBLY_IS,
            SI_FURYSQUALITYOFLIFE_THE_SELECT_ALL_BUTTONS_ARE_PART },
        cmds = { SI_FURYSQUALITYOFLIFE_FQOL_SELECT_SELECT_ALL_ON_THE, SI_FURYSQUALITYOFLIFE_CMD_WRITCHECK },
        keys = { "SELECT_ALL" },
    },
    destroyWrits = { cmds = { SI_FURYSQUALITYOFLIFE_FQOL_DESTROYWRITS_DESTROY_EVERY_EVENT_WRIT }, keys = { "DESTROY_WRITS" } },
    petsAway = { about = { SI_FURYSQUALITYOFLIFE_IN_A_FULL_GROUP_THE_GAME } },
    fishBait = {
        about = { SI_FURYSQUALITYOFLIFE_WHEN_YOU_LOOK_AT_A_FISHING, SI_FURYSQUALITYOFLIFE_WITH_NEITHER_IN_THE_BAG_SIMPLE,
            SI_FURYSQUALITYOFLIFE_THE_BAIT_IS_CHOSEN_ONCE_EACH, SI_FURYSQUALITYOFLIFE_THE_WATER_IS_READ_FROM_THE },
        cmds = { SI_FURYSQUALITYOFLIFE_CMD_FISHDEBUG },
    },
    filletButton = {
        about = { SI_FURYSQUALITYOFLIFE_FILLET_ALL_A_BUTTON_ON_THE, SI_FURYSQUALITYOFLIFE_AUTO_FILLET_ITS_OWN_SWITCH_EACH,
            SI_FURYSQUALITYOFLIFE_BOTH_STOP_WHEN_YOUR_BAG_GETS },
        cmds = { SI_FURYSQUALITYOFLIFE_FQOL_FILLET_FILLET_EVERY_FISH_IN },
        keys = { "FILLET_ALL" },
    },
    foodEat = {
        about = { SI_FURYSQUALITYOFLIFE_FOOD_FRESH },
        cmds = { SI_FURYSQUALITYOFLIFE_CMD_FOODDEBUG },
    },
    shareNumbers = { about = { SI_FURYSQUALITYOFLIFE_SHARE_WHY, SI_FURYSQUALITYOFLIFE_SHARE_KNOW } },
    LinkGear = { cmds = { SI_FURYSQUALITYOFLIFE_LINK_GEAR_SLASH }, keys = { "LINK_GEAR" } },
    refineAll = {
        about = { SI_FURYSQUALITYOFLIFE_IT_ONLY_SELECTS_NOTHING_IS_REFINED,
            SI_FURYSQUALITYOFLIFE_AUTO_REFINE_ITS_OWN_SWITCH_WHEN },
        cmds = { SI_FURYSQUALITYOFLIFE_CMD_WRITCHECK },
    },
    stolenSneak = { about = { SI_FURYSQUALITYOFLIFE_TAKING_STOLEN_ITEMS_CAN_EARN_A } },
    bindOnLoot = {
        cmds = { SI_FURYSQUALITYOFLIFE_FQOL_BIND_BIND_YOUR_UNCOLLECTED_SET, SI_FURYSQUALITYOFLIFE_CMD_BINDDEBUG },
        keys = { "BIND" },
    },
    tomeClaim = {
        about = { SI_FURYSQUALITYOFLIFE_WHEN_A_TAMRIEL_TOMES_CHALLENGE_WEEKLY,
            SI_FURYSQUALITYOFLIFE_ONE_CHAT_LINE_SAYS_WHAT_WAS },
    },
    -- Tell me
    fishAlert = { about = { SI_FURYSQUALITYOFLIFE_PLAYS_A_SOUND_AND_FLASHES_FISH } },
    gearCheck = {
        about = { SI_FURYSQUALITYOFLIFE_ARMOR_WEIGHT_FOR_MY_ROLE_ITS, SI_FURYSQUALITYOFLIFE_ALSO_WHEN_THE_QUEUE_POPS_ITS },
        cmds = { SI_FURYSQUALITYOFLIFE_FQOL_GEARCHECK_CHECK_YOUR_GEAR_NOW },
    },
    Pledges = { cmds = { SI_FURYSQUALITYOFLIFE_FQOL_PLEDGES_TODAY_S_AND_TOMORROW } },
    queueAlert = { about = { SI_FURYSQUALITYOFLIFE_WHEN_THE_DUNGEON_FINDER_A_BATTLEGROUND } },
    rapportLines = { about = { SI_FURYSQUALITYOFLIFE_ONE_CHAT_LINE_EACH_TIME_YOUR } },
    researchRemind = {
        about = { SI_FURYSQUALITYOFLIFE_WHEN_A_RESEARCH_FINISHES_WHILE_YOU, SI_FURYSQUALITYOFLIFE_IT_SHOWS_AS_A_SMALL_POP },
    },
    ridingRemind = { about = { SI_FURYSQUALITYOFLIFE_POP_UP_OR_CHAT_LINE_THE } },
    surveysAlertScreen = { about = { SI_FURYSQUALITYOFLIFE_AT_A_SURVEY_SPOT_A_NODE } },
    pullCallout = { about = { SI_FURYSQUALITYOFLIFE_YOU_CAN_SKIP_IT_WHEN_A } },
    -- Don't ask me
    leaveNoAsk = { keys = { "LEAVE_GROUP" } },
    skipArmory = SKIP,
    skipBank = SKIP,
    skipDecon = SKIP,
    skipFence = SKIP,
    skipLaunder = SKIP,
    skipMerchant = SKIP,
    skipStable = SKIP,
    -- Show me
    chatWindows = {
        about = { SI_FURYSQUALITYOFLIFE_CHATTAB_DRAG, SI_FURYSQUALITYOFLIFE_EACH_WINDOW_IS_A_COPY_THE,
            SI_FURYSQUALITYOFLIFE_THE_WINDOWS_LOOK_TORN_OFF_YOUR,
            SI_FURYSQUALITYOFLIFE_DRAG_THE_TAB_ON_TOP_TO },
    },
    gf = {
        about = { SI_FURYSQUALITYOFLIFE_GF_GUIDE_2, SI_FURYSQUALITYOFLIFE_GF_GUIDE_3 },
        cmds = { SI_FURYSQUALITYOFLIFE_GF_SLASH },
        keys = { "GF_TOGGLE", "GF_NEXT", "GF_DIFFICULTY", "GF_REPOST" },
    },
    groupFrames = {
        about = { SI_FURYSQUALITYOFLIFE_UP_TO_4_MEMBERS_THEY_STAND, SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_GROUP_FRAMES },
    },
    groupCompanions = { about = { SI_FURYSQUALITYOFLIFE_EVERY_COMPANION_IN_YOUR_GROUP_YOURS } },
    leads = { cmds = { SI_FURYSQUALITYOFLIFE_FQOL_LEADS_OPEN_OR_CLOSE_THE }, keys = { "LEADS" } },
    lootHist = { about = { SI_FURYSQUALITYOFLIFE_LOOT_GUIDE_2 } },
    MoveWindows = { cmds = { QOL.MOVE_COMMAND } },
    trackerHide = { about = { SI_FURYSQUALITYOFLIFE_HIDES_THE_QUEST_TRACKER_TOP_RIGHT } },
    uiTallLists = { about = { SI_FURYSQUALITYOFLIFE_UI_LISTS_ABOUT } },
    uiQuickMenus = { about = { SI_FURYSQUALITYOFLIFE_UI_MENUS_ABOUT } },
    uiSmallBar = { about = { SI_FURYSQUALITYOFLIFE_UI_KEYBAR_ABOUT } },
    uiNoTurn = { about = { SI_FURYSQUALITYOFLIFE_UI_TURN_ABOUT } },
    uiLootFit = { about = { SI_FURYSQUALITYOFLIFE_UI_LOOT_ABOUT } },
    uiTallAddons = { about = { SI_FURYSQUALITYOFLIFE_UI_ADDONS_ABOUT } },
    uiKeepActions = { about = { SI_FURYSQUALITYOFLIFE_UI_ACTIONS_ABOUT } },
    uiDarkBacks = { about = { SI_FURYSQUALITYOFLIFE_UI_DARK_ABOUT } },
    uiShortFooter = { about = { SI_FURYSQUALITYOFLIFE_UI_SHORT_ABOUT } },
    uiCompassRed = { about = { SI_FURYSQUALITYOFLIFE_UI_COMPASS_ABOUT } },
    uiOpenQuests = { about = { SI_FURYSQUALITYOFLIFE_UI_OPEN_ABOUT } },
    quickPicker = { about = { SI_FURYSQUALITYOFLIFE_UP_AND_DOWN_OR_SIDE_BY } },
    runSummary = {
        about = { SI_FURYSQUALITYOFLIFE_RUN_GUIDE_2 },
        cmds = { SI_FURYSQUALITYOFLIFE_RUN_HELP, SI_FURYSQUALITYOFLIFE_CMD_RUNDEBUG },
        keys = { "RUN_SUMMARY" },
    },
    panelOn = {
        about = { SI_FURYSQUALITYOFLIFE_A_SMALL_UPRIGHT_BAR_OF_SIX, SI_FURYSQUALITYOFLIFE_COMPANION_CLICK_IT_FOR_A_MENU,
            SI_FURYSQUALITYOFLIFE_DIFFICULTY_SHOWS_NORMAL_OR_VETERAN_CLICK,
            SI_FURYSQUALITYOFLIFE_EMOTES_CLICK_IT_FOR_YOUR_FAVORITE, SI_FURYSQUALITYOFLIFE_FLY_PANEL_GUIDE,
            SI_FURYSQUALITYOFLIFE_ROLE_SHOWS_YOUR_GROUP_FINDER_ROLE, SI_FURYSQUALITYOFLIFE_TOOLS_CLICK_IT_FOR_A_MENU,
            SI_FURYSQUALITYOFLIFE_THE_BUTTONS_NEED_THE_MOUSE_CURSOR },
    },
    barWidget = {
        about = { SI_FURYSQUALITYOFLIFE_EVERY_SLOT_SHOWS_HOW_LONG_ITS, SI_FURYSQUALITYOFLIFE_IT_ONLY_SHOWS_YOUR_KEYS_STILL },
    },
    StackTracker = {
        about = { SI_FURYSQUALITYOFLIFE_A_ROW_SHOWS_WHILE_ITS_SKILL, SI_FURYSQUALITYOFLIFE_FOR_ARCANISTS_PUTS_THE_NUMBER_OF },
    },
    surveys = { cmds = { SI_FURYSQUALITYOFLIFE_FQOL_SURVEYS_SHOW_OR_HIDE_THE }, keys = { "SURVEYS" } },
    -- Tidy the game's own screens
    armoryStyle = {
        about = { SI_FURYSQUALITYOFLIFE_LOADING_THE_BUILD_PUTS_THEM_BACK, SI_FURYSQUALITYOFLIFE_SHOW_THE_SAVED_LOOK_ON_THE,
            SI_FURYSQUALITYOFLIFE_BUILDS_YOU_SAVED_BEFORE_TURNING_IT },
        cmds = { SI_FURYSQUALITYOFLIFE_FQOL_STYLES_THE_LOOK_SAVED_WITH, SI_FURYSQUALITYOFLIFE_CMD_ARMORYCHECK },
    },
    dungeonDaily = { cmds = { SI_FURYSQUALITYOFLIFE_FQOL_PLEDGES_TODAY_S_AND_TOMORROW } },
    stickerQueue = {
        about = { SI_FURYSQUALITYOFLIFE_ONLY_THE_GROUP_LEADER_OR_YOU },
        cmds = { SI_FURYSQUALITYOFLIFE_CMD_STICKERDEBUG },
    },
    -- House and game
    houseEditor = {
        about = { SI_FURYSQUALITYOFLIFE_HE_HOW_KEYS },
        cmds = { SI_FURYSQUALITYOFLIFE_HE_SLASH },
        keys = { "HOUSE_EDITOR" },
    },
    Housefly = { cmds = { SI_FURYSQUALITYOFLIFE_FLY_CMD }, keys = { "FLY", "FLY_UP", "FLY_DOWN" } },
    HouseLights = {
        about = { SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_GUIDE_2 },
        cmds = { SI_FURYSQUALITYOFLIFE_FQOL_LIGHTS_TURN_ON_EVERY_LIGHT, SI_FURYSQUALITYOFLIFE_CMD_LIGHTSDEBUG },
        keys = { "HOUSE_LIGHTS_ON", "HOUSE_LIGHTS_OFF" },
    },
}

-- A sub heading or a note with a title starts a new part of a box.
local function StartsPart(option)
    return (option.type == "header" and option.sub == true) or (option.type == "description" and option.title ~= nil)
end

-- Saved field -> the row that has it, and the column when it is one of the row's small buttons.
local function Claims(rows)
    local claims = {}
    for _, row in ipairs(rows) do
        for _, column in ipairs(row.kind.columns) do
            local field = row.spec[column]
            if type(field) == "string" then claims[field] = { row = row, column = column } end
        end
        for _, field in ipairs(row.spec.own or {}) do claims[field] = { row = row } end
    end
    return claims
end

-- The row a part of a box goes to: the first row with a switch in that part, else the box's main row.
local function PartRow(options, from, claims, main)
    for index = from + 1, #options do
        local option = options[index]
        if StartsPart(option) then return main end
        local claim = option.field and claims[option.field]
        if claim then return claim.row end
    end
    return main
end

local function Give(row, option, claim, chatRow)
    local T = QOL.Theme
    if option.furyChatOn and chatRow then
        chatRow.chips.chat = T.ToggleOf(option, Text(COLUMNS.chat))
        row = chatRow
    elseif claim and claim.column then
        row.chips[claim.column] = T.ToggleOf(option, Text(COLUMNS[claim.column]))
        if option.type == "checkbox" then return end   -- a switch is the small button itself
    end
    row.controls[#row.controls + 1] = option
end

-- Hands every option of one box to one of its rows, in the box's own order.
local function Sort(options, rows)
    local claims = Claims(rows)
    local main, chatRow = rows[1], nil
    for _, row in ipairs(rows) do
        if row.spec.main then main = row end
        if row.spec.chat then chatRow = row end
    end
    local current = main
    for index = 2, #options do
        local option = options[index]
        local claim = option.field and claims[option.field]
        if StartsPart(option) then
            current = PartRow(options, index, claims, main)
        elseif claim then
            current = claim.row
        end
        Give(current, option, claim, chatRow)
    end
end

local function FirstSwitch(row)
    for _, column in ipairs(row.kind.columns) do
        local option = row.chips[column]
        if option and not option.furyToggle then return option end
    end
end

-- What the box says it does: its first plain note.
local function WhatItDoes(options)
    for _, option in ipairs(options) do
        if option.type == "description" and type(option.text) == "string" then return option.text end
    end
end

-- A row's name and hover text. A box with one row keeps the box's name; a row of a split box is named by its
-- switch. A row without small buttons says On or Off like its box did.
local function Name(row, options, alone)
    local header, switch = options[1], FirstSwitch(row)
    row.title = header.name
    if switch and not alone and not row.spec.box then
        row.title = row.spec.prefix and (header.name .. ": " .. switch.name) or switch.name
    end
    row.tip = switch and switch.tooltip
    if alone or not switch then row.tip = WhatItDoes(options) or row.tip end
    if not switch then row.state = header.state end
end

-- What INFO holds for a row.
local function InfoOf(spec, columns)
    for _, column in ipairs(columns) do
        if type(spec[column]) == "string" then return INFO[spec[column]] end
    end
    return INFO[spec[1]]
end

-- Text ids to one text. A text already made goes in as it is.
local function Lines(ids, between)
    local lines = {}
    for i, id in ipairs(ids) do lines[i] = type(id) == "string" and id or Text(id) end
    return table.concat(lines, between)
end

local function KeyNames(keys)
    local names = {}
    for i, key in ipairs(keys) do names[i] = Text(_G["SI_BINDING_NAME_FURYSQUALITYOFLIFE_" .. key]) end
    table.sort(names)
    return Text(SI_FURYSQUALITYOFLIFE_KEYS_WHERE) .. "\n" .. table.concat(names, "\n")
end

-- Every key of the addon, for the Overview page. The House editor's own keys are on its card.
function QOL.AllKeys()
    local keys = { "GUIDE" }
    for _, info in pairs(INFO) do
        for _, key in ipairs(info.keys or {}) do keys[#keys + 1] = key end
    end
    return KeyNames(keys)
end

-- Where the commands and keys go on a card: right under the first text that says what the feature does. A card
-- without one gets it here: how it works, or else the hover text of its switch.
local function AfterWhatItDoes(row, info)
    for index, option in ipairs(row.controls) do
        if option.type == "description" and type(option.text) == "string" then
            return index + 1, info.about
        end
    end
    local useTip = info.tipFirst or not info.about
    local text = useTip and row.tip or Lines(info.about, "\n\n")
    table.insert(row.controls, 1, { type = "description", text = text })
    return 2, useTip and info.about or nil
end

local function Inform(row)
    local P = QOL.SettingsParts
    local info = InfoOf(row.spec, row.kind.columns) or {}
    local at, about = AfterWhatItDoes(row, info)
    if info.keys then
        table.insert(row.controls, at, P.Note(KeyNames(info.keys), Text(SI_FURYSQUALITYOFLIFE_GF_KEYS)))
    end
    if info.cmds then
        table.insert(row.controls, at, P.Note(Lines(info.cmds, "\n"), Text(SI_FURYSQUALITYOFLIFE_CMD_TITLE)))
    end
    if about then
        row.controls[#row.controls + 1] = P.Note(Lines(about, "\n\n"), Text(SI_FURYSQUALITYOFLIFE_HOW_IT_WORKS))
    end
end

local function NewKinds()
    local kinds, byBox = {}, {}
    for index, def in ipairs(KINDS) do
        local columns = {}
        for i, key in ipairs(def.columns) do columns[i] = { key = key, title = Text(COLUMNS[key]) } end
        kinds[index] = { title = Text(def.title), text = Text(def.text), columns = columns, rows = {} }
        for _, spec in ipairs(def.rows) do
            local row = { spec = spec, kind = def, home = kinds[index], chips = {}, controls = {} }
            byBox[spec[1]] = byBox[spec[1]] or {}
            table.insert(byBox[spec[1]], row)
        end
    end
    return kinds, byBox
end

-- boxes: box key -> its option list (the heading first). Returns the kinds for T.SettingsWindow and T.KindOptions.
function QOL.BuildKinds(boxes)
    local kinds, byBox = NewKinds()
    for key, options in pairs(boxes) do
        -- A box nobody sorted yet lands in the last kind, whole.
        local rows = byBox[key]
            or { { spec = { key }, kind = KINDS[#KINDS], home = kinds[#kinds], chips = {}, controls = {} } }
        Sort(options, rows)
        for _, row in ipairs(rows) do
            Name(row, options, #rows == 1)
            Inform(row)
            table.insert(row.home.rows, row)
        end
    end
    for _, kind in ipairs(kinds) do
        table.sort(kind.rows, function(a, b) return a.title < b.title end)
    end
    return kinds
end

-- The game's settings page from the kinds. LibFury says Off beside every box that has nothing on. A feature without a
-- switch of its own (a button, a window) says nothing there.
function QOL.KindPage(kinds)
    local options = QOL.Theme.KindOptions(kinds)
    local at = 0
    for _, kind in ipairs(kinds) do
        for _, row in ipairs(kind.rows) do
            repeat at = at + 1 until options[at].type == "header" and options[at].state
            if not row.state and next(row.chips) == nil then options[at].state = nil end
        end
    end
    return options
end
