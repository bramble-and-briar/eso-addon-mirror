-- Fury's Quality of Life - Start here: a first-time walkthrough with the real switches in it
-- (LibFury). It opens the first time you type /qol on a new install; the Start here button on the
-- main window, the settings page and /qol start bring it back.
-- 1.0.49: the features come in the same five groups as the settings, one small step each. Nothing
-- here turns itself on: a few switches carry the word "suggested", and each one is your own click.
-- A new step says how to use the addon, and the last step names everything that is on.
-- 2026.12.18.02: rewritten in plain words, one subject per step, and now covers every feature:
-- deconstruct and refine, group frames and resource bars, fishing, survey maps and leads, Skip the
-- first dialog, chat windows, Loot history, the side panel, Move my windows and the Jump to links.

local QOL = FurysQualityOfLife

local NOTE_FIRST = GetString(FURYSQUALITYOFLIFE_THIS_GUIDE_SHOWS_YOU_EVERY_PART)
local NOTE_MIDDLE = GetString(FURYSQUALITYOFLIFE_ONLY_EACH_FEATURE_S_MAIN_SWITCH)
local NOTE_LAST = GetString(FURYSQUALITYOFLIFE_YOU_CAN_OPEN_THIS_GUIDE_AGAIN)
-- The place of the "Put things on screen" step in the list in QOL.ShowWalkthrough: its button
-- puts the guide away and brings it back on the same step.
local MOVE_STEP = 7
local walk

-- The same switch as in the settings (same saved value), under a name that reads well on its own.
local function W(field, name, suggested)
    local option = QOL.walkSwitches[field]
    return { type = "checkbox", name = name or option.name, tooltip = option.tooltip,
             getFunc = option.getFunc, setFunc = option.setFunc, suggested = suggested }
end

local function Text(text) return { type = "description", text = text } end

-- The stack row of the class you are on: class id = { saved field, what the row is called }.
local CLASS_STACK = {
    [1] = { "stackMW", GetString(FURYSQUALITYOFLIFE_MOLTEN_WHIP) }, [2] = { "stackBA", GetString(FURYSQUALITYOFLIFE_BOUND_ARMAMENTS) }, [3] = { "stackGF", GetString(FURYSQUALITYOFLIFE_GRIM_FOCUS) },
    [4] = { "stackFI", GetString(FURYSQUALITYOFLIFE_FETCHER_INFECTION) }, [5] = { "stackFS", GetString(FURYSQUALITYOFLIFE_FLAME_SKULL) }, [117] = { "stackCrux", GetString(FURYSQUALITYOFLIFE_CRUX) },
}

local function StepWelcome()
    return { title = GetString(FURYSQUALITYOFLIFE_WELCOME_TO_FURY_S_QUALITY_OF), note = NOTE_FIRST,
        intro = GetString(FURYSQUALITYOFLIFE_THINK_OF_IT_AS_A_DRAWER),
        controls = {
            Text(GetString(FURYSQUALITYOFLIFE_NOTHING_IS_TURNED_ON_YET_SO)),
            Text(GetString(FURYSQUALITYOFLIFE_EACH_STEP_SHOWS_A_FEW_FEATURES)),
            Text(GetString(FURYSQUALITYOFLIFE_REST_YOUR_MOUSE_ON_ANY_SWITCH)),
            Text(GetString(FURYSQUALITYOFLIFE_LATER_TYPE_FQOL_TO_OPEN_THE)),
            Text(GetString(FURYSQUALITYOFLIFE_CLICK_NEXT_TO_START)),
        } }
end

local function StepGear()
    return { title = GetString(FURYSQUALITYOFLIFE_GEAR_AND_BAGS), note = NOTE_MIDDLE,
        intro = GetString(FURYSQUALITYOFLIFE_TAKING_THINGS_APART_OPENING_CONTAINERS_AND),
        controls = {
            W("selectAll", GetString(FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_BUTTONS_2), true),
            W("refineAll", GetString(FURYSQUALITYOFLIFE_REFINE_ALL_BUTTON_AT_CRAFTING_STATIONS)),
            W("lockButtons", GetString(FURYSQUALITYOFLIFE_LOCK_WHAT_I_M_WEARING_BUTTONS), true),
            W("openAll", GetString(FURYSQUALITYOFLIFE_OPEN_ALL_BUTTON_ON_THE_INVENTORY)),
            W("bonusOpen", GetString(FURYSQUALITYOFLIFE_OPEN_BONUS_CONTAINERS_AS_THEY_LAND_2)),
            W("destroyWrits", GetString(FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_BUTTON_ON_THE)),
            W("gearCheck", GetString(FURYSQUALITYOFLIFE_GEAR_CHECK_WHEN_I_ARRIVE_IN)),
            W("lockedConfirm", GetString(FURYSQUALITYOFLIFE_LOCKED_ITEMS_TYPE_CONFIRM_FOR_ME)),
            W("bindOnLoot", GetString(FURYSQUALITYOFLIFE_BIND_UNCOLLECTED_SET_PIECES_WHEN_I)),
            Text(GetString(FURYSQUALITYOFLIFE_DECONSTRUCT_ALSO_HAS_TRAITS_TO_KEEP)),
        } }
end

local function StepGroups()
    return { title = GetString(FURYSQUALITYOFLIFE_GROUPS_AND_DUNGEONS), note = NOTE_MIDDLE,
        intro = GetString(FURYSQUALITYOFLIFE_QUEUES_THE_DUNGEON_FINDER_AND_BEING),
        controls = {
            W("queueAlert", GetString(FURYSQUALITYOFLIFE_ALERT_WHEN_A_QUEUE_IS_READY), true),
            W("dungeonSort", GetString(FURYSQUALITYOFLIFE_DUNGEON_FINDER_DUNGEONS_IN_A_TO), true),
            W("groupNames", GetString(FURYSQUALITYOFLIFE_NAMES_IN_THE_GROUP_WINDOW), true),
            W("chestCallout", GetString(FURYSQUALITYOFLIFE_SAY_IN_GROUP_CHAT_WHEN_I)),
            W("petsAway", GetString(FURYSQUALITYOFLIFE_PUT_MY_PET_AWAY_IN_GROUPS)),
            W("companionAway", GetString(FURYSQUALITYOFLIFE_PUT_MY_COMPANION_AWAY_IN_GROUPS)),
            W("leaveNoAsk", GetString(FURYSQUALITYOFLIFE_LEAVE_GROUP_WITHOUT_ASKING)),
            W("largeNoAsk", GetString(FURYSQUALITYOFLIFE_INVITE_INTO_A_LARGE_GROUP_WITHOUT)),
            W("leaderNoPrompt", GetString(FURYSQUALITYOFLIFE_NO_TRAVEL_TO_GROUP_LEADER_PROMPT)),
            W("trackerHide", GetString(FURYSQUALITYOFLIFE_HIDE_THE_QUEST_TRACKER_IN_TRIALS)),
            W("gf", GetString(FURYSQUALITYOFLIFE_GF_WALK)),
            W("stickerQueue", GetString(FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE_DROP_DOWN)),
            W("cloudrestSwap", GetString(FURYSQUALITYOFLIFE_CLOUDREST_LOCK_THE_BAR_SWAP_DURING)),
            Text(GetString(FURYSQUALITYOFLIFE_AUTO_INVITE_INVITE_ANYONE_WHO_TYPES)),
        } }
end

local function StepScreen()
    local controls = {
        W("barWidget", GetString(FURYSQUALITYOFLIFE_SKILL_BARS_FRONT_AND_BACK_BAR)),
        Text(GetString(FURYSQUALITYOFLIFE_SKILL_BAR_TIMERS_NEED_THE_GAME)),
        W("groupFrames", GetString(FURYSQUALITYOFLIFE_GROUP_FRAMES)),
        W("groupCompanions", GetString(FURYSQUALITYOFLIFE_GROUP_COMPANIONS)),
        W("resBars", GetString(FURYSQUALITYOFLIFE_RESOURCE_BARS_HEALTH_MAGICKA_STAMINA)),
        W("cruxCounter", GetString(FURYSQUALITYOFLIFE_CRUX_COUNTER_ARCANIST)),
    }
    local stack = CLASS_STACK[GetUnitClassId("player")]
    if stack then
        controls[#controls + 1] = W(stack[1], zo_strformat(GetString(FURYSQUALITYOFLIFE_STACK_TRACKER_THE_ROW_FOR_THIS_CLASS), stack[2]))
    end
    controls[#controls + 1] = W("quickPicker", GetString(FURYSQUALITYOFLIFE_QUICKSLOT_PICKER_CLICK_A_BOX_TO))
    controls[#controls + 1] = Text(GetString(FURYSQUALITYOFLIFE_EACH_ONE_REPLACES_OR_ADDS_A))
    return { title = GetString(FURYSQUALITYOFLIFE_WINDOWS_ON_YOUR_SCREEN), note = NOTE_MIDDLE,
        intro = GetString(FURYSQUALITYOFLIFE_YOUR_OWN_SKILL_BARS_GROUP_FRAMES),
        controls = controls }
end

local function StepCombat()
    return { title = GetString(FURYSQUALITYOFLIFE_COMBAT), note = NOTE_MIDDLE,
        intro = GetString(FURYSQUALITYOFLIFE_WHO_PULLED_THE_BOSS_AND_YOUR),
        controls = {
            W("pullCallout", GetString(FURYSQUALITYOFLIFE_WHO_PULLED_SAY_WHO_STARTED_THE)),
            W("logDungeons", GetString(FURYSQUALITYOFLIFE_COMBAT_LOG_ON_BY_ITSELF_IN)),
            W("logTrials", GetString(FURYSQUALITYOFLIFE_COMBAT_LOG_ON_BY_ITSELF_IN_2)),
            Text(GetString(FURYSQUALITYOFLIFE_THE_COMBAT_LOG_SAVES_YOUR_FIGHTS)),
        } }
end

local function StepUpkeep()
    return { title = GetString(FURYSQUALITYOFLIFE_UPKEEP), note = NOTE_MIDDLE,
        intro = GetString(FURYSQUALITYOFLIFE_STAYING_FED_REPAIRED_AND_CHARGED_AND),
        controls = {
            W("foodWarn", GetString(FURYSQUALITYOFLIFE_NO_FOOD_WARNING), true),
            W("foodEat", GetString(FURYSQUALITYOFLIFE_AUTO_EAT)),
            W("repairKits", GetString(FURYSQUALITYOFLIFE_AUTO_REPAIR_WITH_REPAIR_KITS)),
            W("repairMerchant", GetString(FURYSQUALITYOFLIFE_REPAIR_AT_MERCHANTS)),
            W("chargeWeapons", GetString(FURYSQUALITYOFLIFE_AUTO_CHARGE_WEAPONS)),
            W("researchRemind", GetString(FURYSQUALITYOFLIFE_RESEARCH_REMINDER)),
            W("ridingRemind", GetString(FURYSQUALITYOFLIFE_RIDING_REMINDER)),
        } }
end

local function StepMove()
    return { title = GetString(FURYSQUALITYOFLIFE_PUT_THINGS_ON_SCREEN),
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
            Text(GetString(FURYSQUALITYOFLIFE_MADE_A_MESS_QUALITY_OF_LIFE)),
        } }
end

local function StepFishing()
    return { title = GetString(FURYSQUALITYOFLIFE_FISHING_SURVEYS_AND_LEADS), note = NOTE_MIDDLE,
        intro = GetString(FURYSQUALITYOFLIFE_FOR_GATHERERS_AND_TREASURE_HUNTERS),
        controls = {
            W("fishAlert", GetString(FURYSQUALITYOFLIFE_FISHING_BITE_ALERT), true),
            W("fishBait", GetString(FURYSQUALITYOFLIFE_FISHING_CHOOSE_THE_RIGHT_BAIT)),
            W("fishRare", GetString(FURYSQUALITYOFLIFE_FISHING_RARE_FISH_CALLOUT)),
            W("filletButton", GetString(FURYSQUALITYOFLIFE_FILLET_ALL_BUTTON)),
            { type = "checkbox", name = GetString(FURYSQUALITYOFLIFE_SURVEY_MAPS_LIST_ON_SCREEN),
              tooltip = GetString(FURYSQUALITYOFLIFE_A_SMALL_LIST_OF_EVERY_ZONE),
              getFunc = function() return QOL.SV().surveys end,
              setFunc = function(value) QOL.SV().surveys = value; QOL.SV().surveysShown = true; QOL.RefreshSurveys() end },
            { type = "checkbox", name = GetString(FURYSQUALITYOFLIFE_LEADS_WINDOW),
              tooltip = GetString(FURYSQUALITYOFLIFE_A_WINDOW_WITH_EVERY_ANTIQUITY_LEAD_3),
              getFunc = function() return QOL.SV().leads end,
              setFunc = function(value) QOL.SV().leads = value end },
        } }
end

local function StepFewerClicks()
    return { title = GetString(FURYSQUALITYOFLIFE_FEWER_POP_UPS_AND_CLICKS), note = NOTE_MIDDLE,
        intro = GetString(FURYSQUALITYOFLIFE_SKIP_THE_QUESTIONS_YOU_ALWAYS_ANSWER),
        controls = {
            W("wayshrineNoAsk", GetString(FURYSQUALITYOFLIFE_WAYSHRINE_TRAVEL_WITHOUT_ASKING)),
            W("mailNoAsk", GetString(FURYSQUALITYOFLIFE_DELETE_EMPTY_MAIL_WITHOUT_ASKING)),
            W("booksClose", GetString(FURYSQUALITYOFLIFE_CLOSE_BOOKS_AT_ONCE)),
            W("motifBooksClose", GetString(FURYSQUALITYOFLIFE_CLOSE_MOTIF_BOOKS_AT_ONCE)),
            W("friendLines", GetString(FURYSQUALITYOFLIFE_HIDE_FRIEND_ONLINE_AND_OFFLINE_LINES)),
            W("stolenSneak", GetString(FURYSQUALITYOFLIFE_TAKE_STOLEN_ITEMS_WHILE_HIDDEN)),
            W("tomeClaim", GetString(FURYSQUALITYOFLIFE_CLAIM_TOME_POINTS_AT_ONCE)),
            { type = "header", name = GetString(FURYSQUALITYOFLIFE_SKIP_THE_FIRST_DIALOG) },
            Text(GetString(FURYSQUALITYOFLIFE_TALK_TO_SOMEONE_AND_GO_STRAIGHT)),
            W("skipBank", GetString(FURYSQUALITYOFLIFE_BANKER)),
            W("skipMerchant", GetString(FURYSQUALITYOFLIFE_MERCHANT)),
            W("skipStable", GetString(FURYSQUALITYOFLIFE_STABLEMASTER)),
            W("skipFence", GetString(FURYSQUALITYOFLIFE_FENCE)),
            W("skipLaunder", GetString(SI_ITEM_ACTION_LAUNDER)),
            W("skipDecon", GetString(FURYSQUALITYOFLIFE_DECONSTRUCT_ASSISTANT)),
        } }
end

local function StepWorld()
    return { title = GetString(FURYSQUALITYOFLIFE_AROUND_THE_WORLD), note = NOTE_MIDDLE,
        intro = GetString(FURYSQUALITYOFLIFE_COMPANIONS_CHAT_AND_YOUR_LOOT),
        controls = {
            W("rapportLines", GetString(FURYSQUALITYOFLIFE_COMPANION_RAPPORT_IN_CHAT)),
            W("chatWindows", GetString(FURYSQUALITYOFLIFE_CHAT_WINDOWS_OF_YOUR_OWN)),
            W("lootHist", GetString(FURYSQUALITYOFLIFE_FURY_S_LOOT_HISTORY_WINDOW)),
            W("panelOn", GetString(FURYSQUALITYOFLIFE_SIDE_PANEL_BUTTONS_FOR_YOUR_ASSISTANTS)),
            Text(GetString(FURYSQUALITYOFLIFE_THE_MAIN_WINDOW_ALSO_HAS_HIDDEN)),
        } }
end

local function StepUse()
    return { title = GetString(FURYSQUALITYOFLIFE_HOW_TO_USE_THE_MAIN_WINDOW), intro = GetString(FURYSQUALITYOFLIFE_MOST_FEATURES_SIMPLY_WORK_ONCE_THEY),
        controls = {
            Text(GetString(FURYSQUALITYOFLIFE_N1_TYPE_FQOL_THE_MAIN_WINDOW)),
            Text(GetString(FURYSQUALITYOFLIFE_N2_THE_FEATURES_ARE_LISTED_ON)),
            Text(GetString(FURYSQUALITYOFLIFE_N3_TOO_MANY_TO_SCROLL_JUMP)),
            Text(GetString(FURYSQUALITYOFLIFE_N4_OR_TYPE_IN_THE_SEARCH)),
            Text(GetString(FURYSQUALITYOFLIFE_N5_CLICK_A_FEATURE_WHAT_IT)),
            { type = "button", name = GetString(FURYSQUALITYOFLIFE_OPEN_THE_MAIN_WINDOW), width = "half",
              tooltip = GetString(FURYSQUALITYOFLIFE_OPENS_QUALITY_OF_LIFE_S_MAIN_2),
              func = function() QOL.settingsWindow:Show() end },
        } }
end

local function StepDone()
    return { title = GetString(FURYSQUALITYOFLIFE_YOU_RE_SET), note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                local on, total = {}, 0
                for _, feature in ipairs(QOL.walkFeatures) do
                    total = total + 1
                    if feature.state() then on[#on + 1] = feature.name end
                end
                if #on == 0 then
                    return GetString(FURYSQUALITYOFLIFE_NOTHING_IS_TURNED_ON_YET_SO_2)
                end
                return string.format(GetString(FURYSQUALITYOFLIFE_OF_FEATURES_HAVE_SOMETHING_TURNED_ON), #on, total, table.concat(on, ", "))
              end },
            { type = "button", name = GetString(FURYSQUALITYOFLIFE_OPEN_THE_MAIN_WINDOW), width = "half",
              tooltip = GetString(FURYSQUALITYOFLIFE_OPENS_QUALITY_OF_LIFE_S_MAIN_3),
              func = function() walk:Hide() QOL.settingsWindow:Show() end },
            { type = "button", name = GetString(FURYSQUALITYOFLIFE_OPEN_SETTINGS), width = "half",
              tooltip = GetString(FURYSQUALITYOFLIFE_OPENS_THE_SAME_SETTINGS_IN_THE),
              func = function() walk:Hide() QOL.OpenSettings() end },
            Text(GetString(FURYSQUALITYOFLIFE_TYPE_FQOL_HELP_TO_SEE_EVERY)),
        } }
end

function QOL.ShowWalkthrough()
    QOL.SV().walkthroughPending = nil
    -- 1.0.51: the main window stays open behind the guide, as in the other Fury addons.
    if not walk then
        walk = QOL.Theme.SettingsWindow(nil, {
            title = GetString(FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_START), version = QOL.version,
            -- MOVE_STEP (top of the file) is the place of StepMove here.
            steps = { StepWelcome(), StepGear(), StepGroups(), StepScreen(), StepCombat(), StepUpkeep(), StepMove(),
                StepFishing(), StepFewerClicks(), StepWorld(), StepUse(), StepDone() },
        })
    end
    walk:Show(1)
end
