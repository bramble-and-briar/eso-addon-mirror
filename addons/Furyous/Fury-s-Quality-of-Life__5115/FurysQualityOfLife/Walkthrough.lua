-- Fury's Quality of Life - Start here: a first-time walkthrough with the real switches in it
-- (LibFury). It opens the first time you type /fqol on a new install; the Start here button on the
-- main window, the settings page and /fqol start bring it back.
-- 1.0.49: nothing here turns itself on: a few switches carry the word "suggested", and each one is
-- your own click. The last step names everything that is on.
-- 2026.12.21.06: rebuilt around what a player wants to do, not around the settings list: one need
-- per step, a few switches and a try-it button each, and one closing line that says where the rest
-- is. Every step names the main window group its features live in, so the guide and the window
-- match. New: Run scorecard, the Group finder window, try-it buttons, the game's own pop-ups in
-- Move my windows. The last step lists what is on and what is still off.

local QOL = FurysQualityOfLife

local NOTE_FIRST = GetString(FURYSQUALITYOFLIFE_WALK_NOTE_FIRST)
local NOTE_LAST = GetString(FURYSQUALITYOFLIFE_YOU_CAN_OPEN_THIS_GUIDE_AGAIN)
local MAIN = GetString(FURYSQUALITYOFLIFE_WALK_MAIN_WINDOW)
-- The place of the "Put them where you want" step in the list: its button puts the guide away and
-- brings it back on the same step. Found from the list itself in QOL.ShowWalkthrough.
local MOVE_STEP = 1
local walk

-- The same switch as in the settings (same saved value), under a name that reads well on its own.
local function W(field, name, suggested)
    local option = QOL.walkSwitches[field]
    return { type = "checkbox", name = name or option.name, tooltip = option.tooltip,
             getFunc = option.getFunc, setFunc = option.setFunc, suggested = suggested }
end

local function Text(text) return { type = "description", text = text } end

-- Names from string ids, in one line: "Combat, Upkeep".
local function Names(...)
    local names = {}
    for i = 1, select("#", ...) do names[i] = GetString((select(i, ...))) end
    return table.concat(names, ", ")
end

-- The line at the top of a step: the main window groups its features live in.
local function Group(...)
    return zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_GROUP), Names(...))
end

-- The closing line of a step: more features in a main window group, by their own names.
local function Also(group, ...)
    return Text(zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_ALSO), MAIN, GetString(group), Names(...)))
end

-- Every feature that has a switch, split into on and off. Armory style is left out once Fury's
-- Armory Toolset has taken it over.
local function OnAndOff()
    local on, off = {}, {}
    local armory = GetString(LIBFURY_W_ARMORY_STYLE)
    for _, feature in ipairs(QOL.walkFeatures) do
        if not (feature.name == armory and QOL.ArmoryMoved()) then
            local list = feature.state() and on or off
            list[#list + 1] = feature.name
        end
    end
    return on, off
end

-- The stack row of the class you are on: class id = { saved field, what the row is called }.
local CLASS_STACK = {
    [1] = { "stackMW", GetString(FURYSQUALITYOFLIFE_MOLTEN_WHIP) }, [2] = { "stackBA", GetString(FURYSQUALITYOFLIFE_BOUND_ARMAMENTS) }, [3] = { "stackGF", GetString(FURYSQUALITYOFLIFE_GRIM_FOCUS) },
    [4] = { "stackFI", GetString(FURYSQUALITYOFLIFE_FETCHER_INFECTION) }, [5] = { "stackFS", GetString(FURYSQUALITYOFLIFE_FLAME_SKULL) }, [117] = { "stackCrux", GetString(FURYSQUALITYOFLIFE_CRUX) },
}
local ARCANIST = 117

local function StepWelcome()
    return { title = GetString(FURYSQUALITYOFLIFE_WELCOME_TO_FURY_S_QUALITY_OF), note = NOTE_FIRST,
        intro = GetString(FURYSQUALITYOFLIFE_WALK_INTRO),
        controls = {
            { type = "description", text = function()
                local on = OnAndOff()
                if #on == 0 then return GetString(FURYSQUALITYOFLIFE_WALK_ALL_OFF) end
                return zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_SOME_ON), #on)
              end },
            Text(GetString(FURYSQUALITYOFLIFE_WALK_SUGGESTED)),
            Text(GetString(FURYSQUALITYOFLIFE_WALK_TIP)),
            Text(GetString(FURYSQUALITYOFLIFE_WALK_ENDS)),
            Text(GetString(FURYSQUALITYOFLIFE_CLICK_NEXT_TO_START)),
        } }
end

local function StepDecon()
    return { title = GetString(FURYSQUALITYOFLIFE_WALK_DECON_TITLE), note = Group(FURYSQUALITYOFLIFE_GEAR_AND_BAGS),
        intro = GetString(FURYSQUALITYOFLIFE_WALK_DECON_INTRO),
        controls = {
            W("selectAll", GetString(FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_BUTTONS_2), true),
            W("refineAll", GetString(FURYSQUALITYOFLIFE_REFINE_ALL_BUTTON_AT_CRAFTING_STATIONS)),
            W("lockButtons", GetString(FURYSQUALITYOFLIFE_LOCK_WHAT_I_M_WEARING_BUTTONS), true),
            Text(GetString(FURYSQUALITYOFLIFE_WALK_DECON_1)),
            Text(GetString(FURYSQUALITYOFLIFE_WALK_DECON_2)),
            Text(GetString(FURYSQUALITYOFLIFE_WALK_DECON_3)),
            Text(zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_DECON_MORE), MAIN,
                Names(FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT, FURYSQUALITYOFLIFE_AUTO_REFINE, FURYSQUALITYOFLIFE_TRAITS_TO_KEEP),
                Names(LIBFURY_W_DECONSTRUCT, FURYSQUALITYOFLIFE_REFINE_ALL))),
        } }
end

local function StepBags()
    return { title = GetString(FURYSQUALITYOFLIFE_WALK_BAGS_TITLE), note = Group(FURYSQUALITYOFLIFE_GEAR_AND_BAGS),
        intro = GetString(FURYSQUALITYOFLIFE_WALK_BAGS_INTRO),
        controls = {
            W("openAll", GetString(FURYSQUALITYOFLIFE_OPEN_ALL_BUTTON_ON_THE_INVENTORY)),
            W("bonusOpen", GetString(FURYSQUALITYOFLIFE_OPEN_BONUS_CONTAINERS_AS_THEY_LAND_2)),
            W("filletButton", GetString(FURYSQUALITYOFLIFE_FILLET_ALL_BUTTON)),
            W("bindOnLoot", GetString(FURYSQUALITYOFLIFE_BIND_UNCOLLECTED_SET_PIECES_WHEN_I)),
            W("lockedConfirm", GetString(FURYSQUALITYOFLIFE_LOCKED_ITEMS_TYPE_CONFIRM_FOR_ME)),
            Also(FURYSQUALITYOFLIFE_GEAR_AND_BAGS, FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_2, FURYSQUALITYOFLIFE_STICKERBOOK_BIND),
        } }
end

local function StepFindGroup()
    return { title = GetString(FURYSQUALITYOFLIFE_WALK_FIND_TITLE), note = Group(FURYSQUALITYOFLIFE_GROUPS_AND_DUNGEONS),
        intro = GetString(FURYSQUALITYOFLIFE_WALK_FIND_INTRO),
        controls = {
            W("queueAlert", GetString(FURYSQUALITYOFLIFE_ALERT_WHEN_A_QUEUE_IS_READY), true),
            { type = "button", name = GetString(FURYSQUALITYOFLIFE_TRY_THE_QUEUE_ALERT),
              tooltip = GetString(FURYSQUALITYOFLIFE_WALK_TRY_TIP),
              func = function() QOL.QueueAlert() end },
            W("dungeonSort", GetString(FURYSQUALITYOFLIFE_DUNGEON_FINDER_DUNGEONS_IN_A_TO), true),
            W("stickerQueue", GetString(FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE_DROP_DOWN)),
            W("gf", GetString(FURYSQUALITYOFLIFE_GF_WALK)),
            Text(GetString(FURYSQUALITYOFLIFE_WALK_GF_HOW)),
            Also(FURYSQUALITYOFLIFE_GROUPS_AND_DUNGEONS, FURYSQUALITYOFLIFE_ACCEPT_THE_READY_CHECK_FOR_ME, FURYSQUALITYOFLIFE_AUTO_INVITE),
            Text(zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_SWITCH_FIRST), GetString(FURYSQUALITYOFLIFE_AUTO_INVITE), "/fautoinvite")),
            Text(GetString(FURYSQUALITYOFLIFE_WALK_PLEDGES)),
        } }
end

local function StepInGroup()
    return { title = GetString(FURYSQUALITYOFLIFE_WALK_INGROUP_TITLE),
        note = Group(FURYSQUALITYOFLIFE_GROUPS_AND_DUNGEONS, FURYSQUALITYOFLIFE_GEAR_AND_BAGS, FURYSQUALITYOFLIFE_COMBAT),
        intro = GetString(FURYSQUALITYOFLIFE_WALK_INGROUP_INTRO),
        controls = {
            W("groupNames", GetString(FURYSQUALITYOFLIFE_NAMES_IN_THE_GROUP_WINDOW), true),
            W("gearCheck", GetString(FURYSQUALITYOFLIFE_GEAR_CHECK_WHEN_I_ARRIVE_IN)),
            { type = "button", name = GetString(FURYSQUALITYOFLIFE_CHECK_NOW),
              tooltip = GetString(FURYSQUALITYOFLIFE_CHECKS_YOUR_GEAR_NOW_WHEREVER_YOU),
              func = function() QOL.GearCheckNow() end },
            W("petsAway", GetString(FURYSQUALITYOFLIFE_PUT_MY_PET_AWAY_IN_GROUPS)),
            W("companionAway", GetString(FURYSQUALITYOFLIFE_PUT_MY_COMPANION_AWAY_IN_GROUPS)),
            W("chestCallout", GetString(FURYSQUALITYOFLIFE_SAY_IN_GROUP_CHAT_WHEN_I)),
            W("pullCallout", GetString(FURYSQUALITYOFLIFE_WHO_PULLED_SAY_WHO_STARTED_THE)),
            Also(FURYSQUALITYOFLIFE_GROUPS_AND_DUNGEONS, FURYSQUALITYOFLIFE_CLOUDREST_BAR_SWAP,
                FURYSQUALITYOFLIFE_GROUP_NOTIFICATIONS, FURYSQUALITYOFLIFE_QUEST_TRACKER_IN_TRIALS, FURYSQUALITYOFLIFE_TRAVEL_TO_GROUP_LEADER),
        } }
end

local function StepRun()
    return { title = GetString(FURYSQUALITYOFLIFE_WALK_RUN_TITLE), note = Group(FURYSQUALITYOFLIFE_COMBAT),
        intro = GetString(FURYSQUALITYOFLIFE_WALK_RUN_INTRO),
        controls = {
            W("runSummary", GetString(FURYSQUALITYOFLIFE_RUN_SWITCH)),
            { type = "button", name = GetString(FURYSQUALITYOFLIFE_RUN_OPEN_NOW), tooltip = GetString(FURYSQUALITYOFLIFE_RUN_OPEN_TIP),
              disabled = function() return not QOL.SV().runSummary end,
              func = function() QOL.ToggleRunSummary() end },
            Text(GetString(FURYSQUALITYOFLIFE_WALK_RUN_FIRST)),
            W("logDungeons", GetString(FURYSQUALITYOFLIFE_COMBAT_LOG_ON_BY_ITSELF_IN)),
            W("logTrials", GetString(FURYSQUALITYOFLIFE_COMBAT_LOG_ON_BY_ITSELF_IN_2)),
            Text(zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_LOG_MORE), MAIN, GetString(FURYSQUALITYOFLIFE_COMBAT_LOG))),
        } }
end

local function StepBars()
    local class = GetUnitClassId("player")
    local controls = {
        W("barWidget", GetString(FURYSQUALITYOFLIFE_SKILL_BARS_FRONT_AND_BACK_BAR)),
        Text(GetString(FURYSQUALITYOFLIFE_SKILL_BAR_TIMERS_NEED_THE_GAME)),
        W("resBars", GetString(FURYSQUALITYOFLIFE_RESOURCE_BARS_HEALTH_MAGICKA_STAMINA)),
        W("groupFrames", GetString(FURYSQUALITYOFLIFE_GROUP_FRAMES)),
    }
    local stack = CLASS_STACK[class]
    if stack then
        controls[#controls + 1] = W(stack[1], zo_strformat(GetString(FURYSQUALITYOFLIFE_STACK_TRACKER_THE_ROW_FOR_THIS_CLASS), stack[2]))
    end
    -- The Crux counter is an Arcanist's: the other classes don't see it here.
    if class == ARCANIST then
        controls[#controls + 1] = W("cruxCounter", GetString(FURYSQUALITYOFLIFE_CRUX_COUNTER_ARCANIST))
    end
    controls[#controls + 1] = W("quickPicker", GetString(FURYSQUALITYOFLIFE_QUICKSLOT_PICKER_CLICK_A_BOX_TO))
    controls[#controls + 1] = Text(GetString(FURYSQUALITYOFLIFE_WALK_BARS_NEXT))
    controls[#controls + 1] = Text(zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_BARS_HIDE), MAIN))
    return { title = GetString(FURYSQUALITYOFLIFE_WALK_BARS_TITLE),
        note = Group(FURYSQUALITYOFLIFE_COMBAT, FURYSQUALITYOFLIFE_GROUPS_AND_DUNGEONS),
        intro = GetString(FURYSQUALITYOFLIFE_WALK_BARS_INTRO),
        controls = controls }
end

local function StepMove()
    return { title = GetString(FURYSQUALITYOFLIFE_WALK_MOVE_TITLE), isMove = true,
        intro = GetString(FURYSQUALITYOFLIFE_TURNED_ON_SKILL_BARS_GROUP_FRAMES),
        controls = {
            { type = "button", name = GetString(FURYSQUALITYOFLIFE_MOVE_MY_WINDOWS),
              tooltip = GetString(FURYSQUALITYOFLIFE_PUTS_THIS_GUIDE_AWAY_AND_SHOWS),
              func = function()
                  walk:Hide()
                  if QOL.Theme.IsMoving() then QOL.Theme.StopMoving() end
                  QOL.Theme.StartMoving(function() walk:Show(MOVE_STEP) end)
              end },
            Text(GetString(FURYSQUALITYOFLIFE_N1_DRAG_EACH_WINDOW_WITH_THE)),
            Text(GetString(FURYSQUALITYOFLIFE_N2_WHEN_YOU_ARE_HAPPY_CLICK)),
            Text(GetString(FURYSQUALITYOFLIFE_N3_EVERYTHING_LOCKS_IN_PLACE_AND)),
            Text(GetString(FURYSQUALITYOFLIFE_WALK_MOVE_GAME)),
            Text(GetString(FURYSQUALITYOFLIFE_MADE_A_MESS_QUALITY_OF_LIFE)),
        } }
end

local function StepUpkeep()
    return { title = GetString(FURYSQUALITYOFLIFE_WALK_UPKEEP_TITLE), note = Group(FURYSQUALITYOFLIFE_UPKEEP),
        intro = GetString(FURYSQUALITYOFLIFE_STAYING_FED_REPAIRED_AND_CHARGED_AND),
        controls = {
            W("foodWarn", GetString(FURYSQUALITYOFLIFE_NO_FOOD_WARNING), true),
            { type = "button", name = GetString(FURYSQUALITYOFLIFE_TRY_THE_WARNING),
              tooltip = GetString(FURYSQUALITYOFLIFE_WALK_TRY_TIP),
              func = function() QOL.NoFoodAlert() end },
            W("foodEat", GetString(FURYSQUALITYOFLIFE_AUTO_EAT)),
            W("repairKits", GetString(FURYSQUALITYOFLIFE_AUTO_REPAIR_WITH_REPAIR_KITS)),
            W("repairMerchant", GetString(FURYSQUALITYOFLIFE_REPAIR_AT_MERCHANTS)),
            W("chargeWeapons", GetString(FURYSQUALITYOFLIFE_AUTO_CHARGE_WEAPONS)),
            W("researchRemind", GetString(FURYSQUALITYOFLIFE_RESEARCH_REMINDER)),
            W("ridingRemind", GetString(FURYSQUALITYOFLIFE_RIDING_REMINDER)),
            Text(zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_UPKEEP_MORE), MAIN, GetString(FURYSQUALITYOFLIFE_UPKEEP))),
        } }
end

local function StepFewerClicks()
    return { title = GetString(FURYSQUALITYOFLIFE_WALK_CLICKS_TITLE),
        note = Group(FURYSQUALITYOFLIFE_WORLD_AND_GAME, FURYSQUALITYOFLIFE_GROUPS_AND_DUNGEONS),
        intro = GetString(FURYSQUALITYOFLIFE_SKIP_THE_QUESTIONS_YOU_ALWAYS_ANSWER),
        controls = {
            W("wayshrineNoAsk", GetString(FURYSQUALITYOFLIFE_WAYSHRINE_TRAVEL_WITHOUT_ASKING)),
            W("mailNoAsk", GetString(FURYSQUALITYOFLIFE_DELETE_EMPTY_MAIL_WITHOUT_ASKING)),
            W("leaveNoAsk", GetString(FURYSQUALITYOFLIFE_LEAVE_GROUP_WITHOUT_ASKING)),
            W("booksClose", GetString(FURYSQUALITYOFLIFE_CLOSE_BOOKS_AT_ONCE)),
            { type = "header", name = GetString(FURYSQUALITYOFLIFE_SKIP_THE_FIRST_DIALOG) },
            Text(GetString(FURYSQUALITYOFLIFE_TALK_TO_SOMEONE_AND_GO_STRAIGHT)),
            -- These three carry the names the settings give them.
            W("skipBank"),
            W("skipMerchant"),
            W("skipStable"),
            Text(zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_CLICKS_MORE), MAIN,
                table.concat({ QOL.walkSwitches.skipArmory.name, QOL.walkSwitches.skipDecon.name,
                    QOL.walkSwitches.skipFence.name, QOL.walkSwitches.skipLaunder.name }, ", "),
                Names(FURYSQUALITYOFLIFE_SKIP_THE_FIRST_DIALOG, FURYSQUALITYOFLIFE_GROUP_NOTIFICATIONS, FURYSQUALITYOFLIFE_CLOSE_MOTIF_BOOKS,
                    FURYSQUALITYOFLIFE_FRIENDS_NOTIFICATION, FURYSQUALITYOFLIFE_SNEAK_AUTO_LOOT, FURYSQUALITYOFLIFE_TOME_CHALLENGES))),
        } }
end

local function StepWorld()
    return { title = GetString(FURYSQUALITYOFLIFE_WALK_WORLD_TITLE), note = Group(FURYSQUALITYOFLIFE_WORLD_AND_GAME),
        intro = GetString(FURYSQUALITYOFLIFE_WALK_WORLD_INTRO),
        controls = {
            W("fishAlert", GetString(FURYSQUALITYOFLIFE_FISHING_BITE_ALERT), true),
            { type = "button", name = GetString(FURYSQUALITYOFLIFE_TRY_THE_ALERT),
              tooltip = GetString(FURYSQUALITYOFLIFE_WALK_TRY_TIP),
              func = function() QOL.FishAlert() end },
            W("fishBait", GetString(FURYSQUALITYOFLIFE_FISHING_CHOOSE_THE_RIGHT_BAIT)),
            W("lootHist", GetString(FURYSQUALITYOFLIFE_FURY_S_LOOT_HISTORY_WINDOW)),
            W("panelOn", GetString(FURYSQUALITYOFLIFE_SIDE_PANEL_BUTTONS_FOR_YOUR_ASSISTANTS)),
            W("chatWindows", GetString(FURYSQUALITYOFLIFE_CHAT_WINDOWS_OF_YOUR_OWN)),
            Also(FURYSQUALITYOFLIFE_WORLD_AND_GAME, FURYSQUALITYOFLIFE_COMPANION_RAPPORT, FURYSQUALITYOFLIFE_HIDDEN_GAME_SETTINGS,
                FURYSQUALITYOFLIFE_HOUSE_LIGHTS, FURYSQUALITYOFLIFE_LEADS, FURYSQUALITYOFLIFE_SURVEY_MAPS),
            Text(zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_FRAME_RATE), GetString(FURYSQUALITYOFLIFE_HIDDEN_GAME_SETTINGS))),
            Text(zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_SWITCH_FIRST), GetString(FURYSQUALITYOFLIFE_LEADS), "/fqol leads")),
            Text(zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_SURVEYS_ENGLISH), GetString(FURYSQUALITYOFLIFE_SURVEY_MAPS))),
        } }
end

local function StepDone()
    return { title = GetString(LIBFURY_W_YOURE_SET), note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                local on, off = OnAndOff()
                if #on == 0 then
                    return GetString(FURYSQUALITYOFLIFE_NOTHING_IS_TURNED_ON_YET_SO_2)
                end
                local text = zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_ON_LIST), #on, #on + #off, table.concat(on, ", "))
                if #off == 0 then return text end
                return text .. "\n\n" .. zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_OFF_LIST), table.concat(off, ", "))
              end },
            { type = "button", name = GetString(FURYSQUALITYOFLIFE_OPEN_THE_MAIN_WINDOW), width = "half",
              tooltip = GetString(FURYSQUALITYOFLIFE_OPENS_QUALITY_OF_LIFE_S_MAIN_3),
              func = function() walk:Hide() QOL.settingsWindow:Show() end },
            { type = "button", name = GetString(LIBFURY_W_OPEN_SETTINGS), width = "half",
              tooltip = GetString(FURYSQUALITYOFLIFE_OPENS_THE_SAME_SETTINGS_IN_THE),
              func = function() walk:Hide() QOL.OpenSettings() end },
            Text(GetString(FURYSQUALITYOFLIFE_WALK_DONE_MAIN)),
            Text(GetString(FURYSQUALITYOFLIFE_WALK_DONE_KEYS)),
            Text(zo_strformat(GetString(FURYSQUALITYOFLIFE_WALK_DONE_LOOK), Names(LIBFURY_THEME, LIBFURY_CHAT_MESSAGES))),
            Text(GetString(FURYSQUALITYOFLIFE_TYPE_FQOL_HELP_TO_SEE_EVERY)),
        } }
end

function QOL.ShowWalkthrough()
    QOL.SV().walkthroughPending = nil
    -- 1.0.51: the main window stays open behind the guide, as in the other Fury addons.
    if not walk then
        local steps = { StepWelcome(), StepDecon(), StepBags(), StepFindGroup(), StepInGroup(), StepRun(), StepBars(),
            StepMove(), StepUpkeep(), StepFewerClicks(), StepWorld(), StepDone() }
        for index, step in ipairs(steps) do
            if step.isMove then MOVE_STEP = index end
        end
        walk = QOL.Theme.SettingsWindow(nil, {
            title = GetString(FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_START), version = QOL.version,
            steps = steps,
        })
    end
    walk:Show(1)
end
