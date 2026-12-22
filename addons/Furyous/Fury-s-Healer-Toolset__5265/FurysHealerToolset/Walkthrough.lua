-- Fury's Healer Toolset - Start here: a walkthrough (2026.12.20.07: opens over the Healer Toolset
-- window the first time it opens, and from its Start here button; /fheal start) in its own window (LibFury T.SettingsWindow
-- with steps), one part per step, with the real switches in it. Nothing sends you to the settings:
-- every choice is made right here. The one-page explanation is still there as "What each part
-- does" (last step, and /fheal guide).

local HT = FurysHealerToolset

-- The place of the "Place your boxes" step in the list in HT.ShowWalkthrough: its button puts the
-- guide away while the boxes are dragged and brings it back on the same step.
local MOVE_STEP = 13
local walk

-- The same switch or slider as on the settings page (it reads and writes the same saved setting).
-- A copy, so the guide never changes the settings page's own option.
-- suggested: the switch carries a (suggested) tag, a word and not a color.
local function O(field, suggested)
    local source = HT.WalkOption(field)
    local option = {}
    for key, value in pairs(source) do option[key] = value end
    if suggested then
        option.suggested = true
    elseif HT.InAStep(field) then
        option.suggested = function() return HT.StepSuggests(field) end
    end
    return option
end

local function Text(id) return { type = "description", text = GetString(id) } end

local function Lines(ids)
    local controls = {}
    for _, id in ipairs(ids) do controls[#controls + 1] = Text(id) end
    return controls
end

local function Add(controls, more)
    for _, control in ipairs(more) do controls[#controls + 1] = control end
    return controls
end

local function StepWelcome()
    return { title = GetString(FURYSHEALERTOOLSET_WALK_WELCOME), note = GetString(FURYSHEALERTOOLSET_WALK_NOTE_FIRST),
        intro = GetString(FURYSHEALERTOOLSET_WALK_WELCOME_INTRO),
        controls = Lines({ FURYSHEALERTOOLSET_WALK_WELCOME_A, FURYSHEALERTOOLSET_WALK_ROLE, LIBFURY_W_CLICK_NEXT_TO_START }) }
end

local function StepWhere()
    local controls = {}
    for index, step in ipairs(HT.STEPS) do
        controls[#controls + 1] = { type = "button", name = step.name, tooltip = step.text, width = "half",
            func = function() HT.PickStep(index) end }
        controls[#controls + 1] = { type = "description", text = step.text }
    end
    return { title = GetString(FURYSHEALERTOOLSET_WHERE_ARE_YOU),
        intro = GetString(FURYSHEALERTOOLSET_WALK_STEPS_INTRO), controls = controls }
end

local function StepAlerts()
    return { title = GetString(FURYSHEALERTOOLSET_ALERTS), intro = GetString(FURYSHEALERTOOLSET_GUIDE_2_A),
        controls = {
            O("alertsOn"),
            O("alertLow"), O("lowSelf"), O("lowTank"), O("lowOther"),
            O("alertCleanse"), O("cleanseNeedSkill"),
            O("alertDead"),
            O("alertDry"), O("dryPct"),
            O("alertDrop"),
            O("alertRange"),
            O("alertsCombatOnly"), O("alertsHealerOnly", true), O("alertsStay"),
            O("alertsScale"),
        } }
end

local function StepHeavy()
    return { title = GetString(FURYSHEALERTOOLSET_HEAVY_HITS), intro = GetString(FURYSHEALERTOOLSET_HEAVY_INTRO),
        controls = {
            Text(FURYSHEALERTOOLSET_WALK_HEAVY_NEEDS_ALERTS),
            O("heavySelf"), O("heavyGroup"), O("heavyMinMs"), O("heavySound"),
            O("heavySoundKey"), O("heavySoundTest"),
        } }
end

local function StepKeep()
    return { title = GetString(FURYSHEALERTOOLSET_KEEP_TITLE), intro = GetString(FURYSHEALERTOOLSET_GUIDE_3_A),
        controls = {
            O("keepOn"),
            O("keepHots"), O("keepBuffs"), O("keepDebuffs"), O("keepSynergies"), O("keepSets"),
            O("keepLapse"), O("keepCasting"), O("keepPotion"),
            Text(FURYSHEALERTOOLSET_GUIDE_3_B),
            O("keepCombatOnly"), O("keepHealerOnly", true), O("keepStay"), O("keepScale"),
        } }
end

local function StepOverheal()
    return { title = GetString(FURYSHEALERTOOLSET_KEEP_OVERHEAL), intro = GetString(FURYSHEALERTOOLSET_OVERHEAL_INTRO),
        controls = {
            Text(FURYSHEALERTOOLSET_WALK_OVERHEAL_NEEDS_KEEP),
            O("ohVerve"), O("ohCure"), O("ohMaelstrom"), O("ohOverflow"),
        } }
end

local function StepGrid()
    local controls = { O("gridOn"), O("gridOnlyMissing"), { type = "header", name = GetString(FURYSHEALERTOOLSET_GRID_COLUMNS) } }
    for _, source in ipairs(HT.gridColOptions or {}) do
        local option = {}
        for key, value in pairs(source) do option[key] = value end
        controls[#controls + 1] = option
    end
    controls[#controls + 1] = O("gridCombatOnly")
    controls[#controls + 1] = O("gridHealerOnly", true)
    controls[#controls + 1] = O("gridStay")
    controls[#controls + 1] = O("gridScale")
    return { title = GetString(FURYSHEALERTOOLSET_GRID_TITLE), intro = GetString(FURYSHEALERTOOLSET_GUIDE_4_A),
        controls = controls }
end

local function StepDebuffs()
    return { title = GetString(FURYSHEALERTOOLSET_SETUP_DEBUFFS), intro = GetString(FURYSHEALERTOOLSET_SHOW_DEB_TIP),
        controls = { O("debOn"), O("debCombatOnly"), O("debHealerOnly", true), O("debStay"), O("debScale") } }
end

local function StepSets()
    return { title = GetString(FURYSHEALERTOOLSET_SETS_TITLE), intro = GetString(FURYSHEALERTOOLSET_SHOW_SETS_TIP),
        controls = { O("setsOn"), O("setsCombatOnly"), O("setsHealerOnly", true), O("setsStay"), O("setsScale") } }
end

local function StepHorn()
    return { title = GetString(FURYSHEALERTOOLSET_HORN), intro = GetString(FURYSHEALERTOOLSET_GUIDE_5_A),
        controls = { O("resOn"), O("resCombatOnly"), O("resHealerOnly", true), O("resStay"), O("resScale") } }
end

local function StepSummary()
    return { title = GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY), intro = GetString(FURYSHEALERTOOLSET_GUIDE_6_A),
        controls = {
            O("summaryOn"), O("summaryBossOnly"), O("summaryHealerOnly", true), O("summaryMinSeconds"), O("summaryOpen"),
            O("encounterLog"),
            Text(FURYSHEALERTOOLSET_GUIDE_6_B),
            Text(FURYSHEALERTOOLSET_GUIDE_6_C),
            { type = "button", name = GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY), width = "half",
              tooltip = GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY_TIP),
              func = function() walk:Hide() HT.ShowSummary() end },
        } }
end

-- More facts (information only): one switch per line.
local function StepFacts()
    local controls = { Text(FURYSHEALERTOOLSET_X_WALK) }
    for _, f in ipairs(HT.FACTS) do controls[#controls + 1] = O(f[1]) end
    return { title = GetString(FURYSHEALERTOOLSET_X_HEADING), intro = GetString(FURYSHEALERTOOLSET_X_NOTE), controls = controls }
end

local function StepMove()
    return { title = GetString(FURYSHEALERTOOLSET_WALK_MOVE_TITLE), intro = GetString(FURYSHEALERTOOLSET_WALK_MOVE_INTRO),
        controls = Add({
            { type = "button", name = GetString(FURYSHEALERTOOLSET_MOVE_BOXES), width = "half",
              tooltip = GetString(FURYSHEALERTOOLSET_MOVE_BOXES_TIP),
              func = function()
                  walk:Hide()
                  HT.Theme.StartMoving(function() walk:Show(MOVE_STEP) end)
              end },
            { type = "button", name = GetString(FURYSHEALERTOOLSET_RESET_PLACES), width = "half",
              tooltip = GetString(FURYSHEALERTOOLSET_RESET_PLACES_TIP),
              func = function() HT.ResetPlaces() end },
        }, Lines({ FURYSHEALERTOOLSET_WALK_MOVE_1, LIBFURY_W_2_WHEN_YOU_ARE_HAPPY_CLICK, FURYSHEALERTOOLSET_WALK_MOVE_3 })) }
end

local function StepTest()
    return { title = GetString(FURYSHEALERTOOLSET_HEALER_TEST), intro = GetString(FURYSHEALERTOOLSET_GUIDE_7_A),
        controls = {
            Text(FURYSHEALERTOOLSET_GUIDE_7_B),
            { type = "button", name = GetString(FURYSHEALERTOOLSET_HEALER_TEST), width = "half",
              tooltip = GetString(FURYSHEALERTOOLSET_HEALER_TEST_TIP),
              func = function() walk:Hide() HT.Test.ShowTest() end },
            { type = "button", name = GetString(FURYSHEALERTOOLSET_MY_CARDS), width = "half",
              tooltip = GetString(FURYSHEALERTOOLSET_MY_CARDS_TIP),
              func = function() walk:Hide() HT.Test.ShowLastCard() end },
        } }
end

local function StepDone()
    local parts = {
        { "alertsOn", GetString(FURYSHEALERTOOLSET_ALERTS) }, { "heavySelf", GetString(FURYSHEALERTOOLSET_HEAVY_HITS) },
        { "keepOn", GetString(FURYSHEALERTOOLSET_KEEP_TITLE) }, { "gridOn", GetString(FURYSHEALERTOOLSET_GRID_TITLE) },
        { "debOn", GetString(FURYSHEALERTOOLSET_SETUP_DEBUFFS) }, { "resOn", GetString(FURYSHEALERTOOLSET_HORN) },
        { "setsOn", GetString(FURYSHEALERTOOLSET_SETS_TITLE) }, { "summaryOn", GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY) },
    }
    return { title = GetString(FURYSHEALERTOOLSET_WALK_DONE_TITLE), note = GetString(FURYSHEALERTOOLSET_WALK_NOTE_LAST),
        controls = {
            { type = "description", text = function()
                local sv, names = HT.SV(), {}
                for _, part in ipairs(parts) do
                    local on = sv[part[1]]
                    if part[1] == "heavySelf" then on = sv.alertsOn and (sv.heavySelf or sv.heavyGroup) end
                    if on then names[#names + 1] = part[2] end
                end
                if #names == 0 then return GetString(FURYSHEALERTOOLSET_WALK_DONE_NONE) end
                return string.format(GetString(FURYSHEALERTOOLSET_WALK_DONE_COUNT), #names, #parts, table.concat(names, ", "))
              end },
            { type = "button", name = GetString(FURYSHEALERTOOLSET_WALK_WHAT_EACH), width = "half",
              tooltip = GetString(FURYSHEALERTOOLSET_WALK_WHAT_EACH_TIP),
              func = function() walk:Hide() HT.ShowGuide() end },
            Text(FURYSHEALERTOOLSET_GUIDE_8_A),
        } }
end

function HT.ShowWalkthrough()
    HT.SV().walkthroughPending = false
    HT.HideGuide()
    -- 2026.12.21.14: the Healer Toolset window under Start here showed its text between the
    -- options (every window is see-through). It closes while Start here is open.
    HT.HidePage()
    if not walk then
        walk = HT.Theme.SettingsWindow(nil, {
            title = GetString(FURYSHEALERTOOLSET_WALK_TITLE), version = HT.version,
            -- MOVE_STEP (top of the file) is the place of StepMove here.
            steps = { StepWelcome(), StepWhere(), StepAlerts(), StepHeavy(), StepKeep(), StepOverheal(),
                StepGrid(), StepDebuffs(), StepHorn(), StepSets(), StepSummary(), StepFacts(), StepMove(), StepTest(), StepDone() },
        })
    end
    walk:Show(1)
end
