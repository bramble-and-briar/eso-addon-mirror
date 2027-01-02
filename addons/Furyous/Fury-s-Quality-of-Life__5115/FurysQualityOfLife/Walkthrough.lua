-- Fury's Quality of Life - Start here: a short guide with the real switches in it, in LibFury's guide
-- window. It opens the first time you type /fqol on a new install; the Start here button on the main
-- window, the settings page and /fqol start bring it back. Nothing here turns itself on: a few switches
-- carry the word "suggested", and each one is your own click.

local QOL = FurysQualityOfLife

local VIDEO_URL = "https://www.youtube.com/watch?v=6ZNde13Ybws"
local walk
local Guide   -- LibFury's guide parts; the theme is made after this file ran

-- The same switch as in the settings (same saved value), under a name that reads well on its own.
local function W(field, name, hint, suggested)
    local option = QOL.walkSwitches[field]
    return { type = "checkbox", name = GetString(name), tooltip = option.tooltip, hint = hint,
             getFunc = option.getFunc, setFunc = option.setFunc, disabled = option.disabled, suggested = suggested }
end

local function Button(name, hint, tooltip, func)
    return { type = "button", name = name, hint = hint, tooltip = tooltip and GetString(tooltip), func = func }
end

local function StepWelcome()
    return Guide.Welcome(SI_FURYSQUALITYOFLIFE_WELCOME_TO_FURY_S_QUALITY_OF, SI_FURYSQUALITYOFLIFE_SH1_IDEA,
        { SI_FURYSQUALITYOFLIFE_SH1_2_1, SI_FURYSQUALITYOFLIFE_SH1_2_2, SI_FURYSQUALITYOFLIFE_SH1_2_3,
          SI_FURYSQUALITYOFLIFE_SH1_2_4, SI_FURYSQUALITYOFLIFE_SH1_2_5 },
        { Guide.Know(SI_FURYSQUALITYOFLIFE_SH1_3) })
end

local function StepBags()
    return { title = SI_FURYSQUALITYOFLIFE_SH2_TITLE, idea = SI_FURYSQUALITYOFLIFE_SH2_IDEA, controls = {
        W("selectAll", SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_BUTTONS_2, SI_FURYSQUALITYOFLIFE_SH2_1, true),
        W("lockButtons", SI_FURYSQUALITYOFLIFE_LOCK_WHAT_I_M_WEARING_BUTTONS, SI_FURYSQUALITYOFLIFE_SH2_2, true),
        W("refineAll", SI_FURYSQUALITYOFLIFE_REFINE_ALL_BUTTON_AT_CRAFTING_STATIONS, SI_FURYSQUALITYOFLIFE_SH2_3),
        W("openAll", SI_FURYSQUALITYOFLIFE_OPEN_ALL_BUTTON_ON_THE_INVENTORY, SI_FURYSQUALITYOFLIFE_SH2_4),
        W("filletButton", SI_FURYSQUALITYOFLIFE_FILLET_ALL_BUTTON, SI_FURYSQUALITYOFLIFE_SH2_5),
    } }
end

local function StepGroups()
    local scorecard = Button(SI_FURYSQUALITYOFLIFE_RUN_OPEN_NOW, SI_FURYSQUALITYOFLIFE_SH3_7, SI_FURYSQUALITYOFLIFE_RUN_OPEN_TIP,
        function() QOL.ToggleRunSummary() end)
    scorecard.disabled = function() return not QOL.SV().runSummary end
    return { title = SI_FURYSQUALITYOFLIFE_SH3_TITLE, idea = SI_FURYSQUALITYOFLIFE_SH3_IDEA, controls = {
        W("queueAlert", SI_FURYSQUALITYOFLIFE_ALERT_WHEN_A_QUEUE_IS_READY, SI_FURYSQUALITYOFLIFE_SH3_1, true),
        Button(SI_FURYSQUALITYOFLIFE_TRY_THE_QUEUE_ALERT, SI_FURYSQUALITYOFLIFE_SH3_2, SI_FURYSQUALITYOFLIFE_WALK_TRY_TIP,
            function() QOL.QueueAlert() end),
        W("dungeonSort", SI_FURYSQUALITYOFLIFE_DUNGEON_FINDER_DUNGEONS_IN_A_TO, SI_FURYSQUALITYOFLIFE_SH3_3, true),
        W("groupNames", SI_FURYSQUALITYOFLIFE_NAMES_IN_THE_GROUP_WINDOW, SI_FURYSQUALITYOFLIFE_SH3_4, true),
        W("gearCheck", SI_FURYSQUALITYOFLIFE_GEAR_CHECK_WHEN_I_ARRIVE_IN, SI_FURYSQUALITYOFLIFE_SH3_5),
        W("runSummary", SI_FURYSQUALITYOFLIFE_RUN_SWITCH, SI_FURYSQUALITYOFLIFE_SH3_6),
        scorecard,
    } }
end

local function StepShare()
    local why = Guide.List(SI_FURYSQUALITYOFLIFE_SHARE_WHY, SI_LIBFURY_ROLE_SHARE_WHY_2, SI_LIBFURY_ROLE_SHARE_WHY_3)
    why.title = SI_LIBFURY_ROLE_SHARE_WHY
    local controls = {
        W("shareNumbers", SI_LIBFURY_SHARE_SWITCH, SI_FURYSQUALITYOFLIFE_SHARE_HINT, true),
        why,
        Guide.Know(SI_FURYSQUALITYOFLIFE_SHARE_KNOW),
    }
    if not QOL.CanShareNumbers() then
        controls[#controls + 1] = Guide.Heads(SI_FURYSQUALITYOFLIFE_SHARE_MISSING)
    end
    return { title = SI_LIBFURY_SHARE_NAME, idea = SI_LIBFURY_ROLE_SHARE_IDEA, controls = controls }
end

local function StepUpkeep()
    return { title = SI_FURYSQUALITYOFLIFE_SH4_TITLE, idea = SI_FURYSQUALITYOFLIFE_SH4_IDEA, controls = {
        W("foodWarn", SI_FURYSQUALITYOFLIFE_NO_FOOD_WARNING, SI_FURYSQUALITYOFLIFE_SH4_1, true),
        Button(SI_FURYSQUALITYOFLIFE_TRY_THE_WARNING, SI_FURYSQUALITYOFLIFE_SH4_2, SI_FURYSQUALITYOFLIFE_WALK_TRY_TIP,
            function() QOL.NoFoodAlert() end),
        W("foodEat", SI_FURYSQUALITYOFLIFE_AUTO_EAT, SI_FURYSQUALITYOFLIFE_SH4_3),
        W("repairKits", SI_FURYSQUALITYOFLIFE_AUTO_REPAIR_WITH_REPAIR_KITS, SI_FURYSQUALITYOFLIFE_SH4_4),
        W("repairMerchant", SI_FURYSQUALITYOFLIFE_REPAIR_AT_MERCHANTS, SI_FURYSQUALITYOFLIFE_SH4_5),
        W("chargeWeapons", SI_FURYSQUALITYOFLIFE_AUTO_CHARGE_WEAPONS, SI_FURYSQUALITYOFLIFE_SH4_6),
    } }
end

local function StepPopUps()
    return { title = SI_FURYSQUALITYOFLIFE_SH5_TITLE, idea = SI_FURYSQUALITYOFLIFE_SH5_IDEA, controls = {
        W("wayshrineNoAsk", SI_FURYSQUALITYOFLIFE_WAYSHRINE_TRAVEL_WITHOUT_ASKING, SI_FURYSQUALITYOFLIFE_SH5_1),
        W("mailNoAsk", SI_FURYSQUALITYOFLIFE_DELETE_EMPTY_MAIL_WITHOUT_ASKING, SI_FURYSQUALITYOFLIFE_SH5_2),
        W("leaveNoAsk", SI_FURYSQUALITYOFLIFE_LEAVE_GROUP_WITHOUT_ASKING, SI_FURYSQUALITYOFLIFE_SH5_3),
        W("booksClose", SI_FURYSQUALITYOFLIFE_CLOSE_BOOKS_AT_ONCE, SI_FURYSQUALITYOFLIFE_SH5_4),
        Guide.Heads(SI_FURYSQUALITYOFLIFE_SH5_5),
    } }
end

-- Puts the guide away for move mode; Done brings it back on the same step.
local function MoveWindows()
    QOL.Theme.WalkAway(walk, function(Back)
        if QOL.Theme.IsMoving() then QOL.Theme.StopMoving() end
        QOL.Theme.StartMoving(Back)
    end)
end

local function StepScreen()
    return { title = SI_FURYSQUALITYOFLIFE_SH6_TITLE, idea = SI_FURYSQUALITYOFLIFE_SH6_IDEA, controls = {
        W("resBars", SI_FURYSQUALITYOFLIFE_RESOURCE_BARS_HEALTH_MAGICKA_STAMINA, SI_FURYSQUALITYOFLIFE_SH6_1),
        W("groupFrames", SI_FURYSQUALITYOFLIFE_GROUP_FRAMES, SI_FURYSQUALITYOFLIFE_SH6_2),
        W("barWidget", SI_FURYSQUALITYOFLIFE_SKILL_BARS_FRONT_AND_BACK_BAR, SI_FURYSQUALITYOFLIFE_SH6_3),
        W("panelOn", SI_FURYSQUALITYOFLIFE_SIDE_PANEL_BUTTONS_FOR_YOUR_ASSISTANTS, SI_FURYSQUALITYOFLIFE_SH6_4),
        W("fishAlert", SI_FURYSQUALITYOFLIFE_FISHING_BITE_ALERT, SI_FURYSQUALITYOFLIFE_SH6_5, true),
        Button(SI_FURYSQUALITYOFLIFE_MOVE_MY_WINDOWS, SI_FURYSQUALITYOFLIFE_SH6_6, SI_FURYSQUALITYOFLIFE_PUTS_THIS_GUIDE_AWAY_AND_SHOWS,
            MoveWindows),
    } }
end

-- The names of the main window's kinds of help, in the order they stand there.
local function Kinds()
    local names = {}
    for i, kind in ipairs(QOL.kinds) do names[i] = kind.title end
    return string.format(GetString(SI_FURYSQUALITYOFLIFE_SH7_3_3), table.concat(names, ", "))
end

local function StepDone(steps)
    return { title = SI_LIBFURY_W_YOURE_SET, idea = SI_LIBFURY_SH_GOOD_WORK, controls = {
        Guide.Recap(steps),
        Guide.Know(SI_FURYSQUALITYOFLIFE_SH7_2),
        Guide.Remember(SI_FURYSQUALITYOFLIFE_SH7_3_1, SI_FURYSQUALITYOFLIFE_SH7_3_2, Kinds),
        Button(SI_LIBFURY_W_OPEN_SETTINGS, SI_FURYSQUALITYOFLIFE_SH7_4, SI_FURYSQUALITYOFLIFE_OPENS_THE_SAME_SETTINGS_IN_THE,
            function()
                walk:Hide()
                QOL.OpenSettings()
            end),
    } }
end

function QOL.ShowWalkthrough()
    QOL.SV().walkthroughPending = nil
    -- The main window stays open behind the guide, as in the other Fury addons.
    if not walk then
        Guide = QOL.Theme.Guide
        local steps = { StepWelcome(), StepBags(), StepGroups(), StepShare(), StepUpkeep(), StepPopUps(), StepScreen() }
        steps[#steps + 1] = StepDone(steps)
        walk = QOL.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_START), version = QOL.version,
            dots = true, video = VIDEO_URL, steps = steps,
        })
    end
    walk:Show(1)
end
