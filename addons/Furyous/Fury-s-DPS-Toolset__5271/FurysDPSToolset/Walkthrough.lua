-- Fury's DPS Toolset - Start here: a walkthrough (opens over the DPS Toolset window the first
-- time it opens, and from its Start here button; /fdps start) in its own window (LibFury
-- T.SettingsWindow with steps), one part per step, with the real switches in it. Nothing sends
-- you to the settings: every choice is made right here.

local DT = FurysDPSToolset

-- The place of the "Place your boxes" step in the list in DT.ShowWalkthrough.
local MOVE_STEP = 9
local walk

-- The same switch or slider as on the settings page (a copy that reads and writes the same
-- saved setting). suggested: the switch carries a (suggested) tag.
local function O(field, suggested)
    local source = DT.WalkOption(field)
    local option = {}
    for key, value in pairs(source) do option[key] = value end
    if suggested then
        option.suggested = true
    elseif DT.InAStep(field) then
        option.suggested = function() return DT.StepSuggests(field) end
    end
    return option
end

local function Text(id) return { type = "description", text = GetString(id) } end

local function Box(key, extra)
    local controls = { O(key .. "On") }
    for _, field in ipairs(extra or {}) do controls[#controls + 1] = O(field) end
    controls[#controls + 1] = O(key .. "CombatOnly")
    controls[#controls + 1] = O(key .. "DpsOnly", true)
    controls[#controls + 1] = O(key .. "Stay")
    controls[#controls + 1] = O(key .. "Scale")
    return controls
end

local function StepWelcome()
    return { title = GetString(SI_FURYSDPSTOOLSET_WALK_WELCOME), note = GetString(SI_FURYSDPSTOOLSET_WALK_NOTE_FIRST),
        intro = GetString(SI_FURYSDPSTOOLSET_WALK_WELCOME_INTRO),
        controls = { Text(SI_FURYSDPSTOOLSET_WALK_WELCOME_A), Text(SI_FURYSDPSTOOLSET_WALK_ROLE), Text(SI_LIBFURY_W_CLICK_NEXT_TO_START) } }
end

local function StepWhere()
    local controls = {}
    for index, step in ipairs(DT.STEPS) do
        controls[#controls + 1] = { type = "button", name = step.name, tooltip = step.text, width = "half",
            func = function() DT.PickStep(index) end }
        controls[#controls + 1] = { type = "description", text = step.text }
    end
    controls[#controls + 1] = O("heavyBuild")
    return { title = GetString(SI_FURYSDPSTOOLSET_WHERE_ARE_YOU), intro = GetString(SI_FURYSDPSTOOLSET_WALK_STEPS_INTRO), controls = controls }
end

local function StepRhythm()
    return { title = GetString(SI_FURYSDPSTOOLSET_RHYTHM), intro = GetString(SI_FURYSDPSTOOLSET_GUIDE_2_A), controls = Box("rhythm") }
end

local function StepKeep()
    return { title = GetString(SI_FURYSDPSTOOLSET_KEEP_TITLE), intro = GetString(SI_FURYSDPSTOOLSET_GUIDE_3_A), controls = Box("keep") }
end

local function StepAlerts()
    return { title = GetString(SI_FURYSDPSTOOLSET_ALERTS), intro = GetString(SI_FURYSDPSTOOLSET_GUIDE_4_A),
        controls = Box("alerts", { "alertFinisher", "alertOff", "alertUlt", "alertDry", "dryPct", "alertPotion" }) }
end

local function StepDebuffs()
    return { title = GetString(SI_LIBFURY_BOX_DEBUFFS), intro = GetString(SI_FURYSDPSTOOLSET_DEB_TIP), controls = Box("deb") }
end

local function StepSets()
    return { title = GetString(SI_LIBFURY_BOX_SETS), intro = GetString(SI_FURYSDPSTOOLSET_SETS_TIP), controls = Box("sets") }
end

local function StepFights()
    return { title = GetString(SI_FURYSDPSTOOLSET_FIGHTS), intro = GetString(SI_FURYSDPSTOOLSET_GUIDE_5_A),
        controls = { O("fightsOn"), O("fightsBossOnly"), O("bossDmgOnly"), O("fightsDpsOnly", true), O("fightsMinSeconds"), O("fightsOpen"),
            Text(SI_FURYSDPSTOOLSET_GUIDE_5_B) } }
end

local function StepMove()
    return { title = GetString(SI_FURYSDPSTOOLSET_WALK_MOVE_TITLE), intro = GetString(SI_FURYSDPSTOOLSET_WALK_MOVE_INTRO),
        controls = {
            { type = "button", name = GetString(SI_FURYSDPSTOOLSET_MOVE_BOXES), width = "half",
              tooltip = GetString(SI_FURYSDPSTOOLSET_MOVE_BOXES_TIP),
              func = function()
                  walk:Hide()
                  DT.Theme.StartMoving(function() walk:Show(MOVE_STEP) end)
              end },
            { type = "button", name = GetString(SI_FURYSDPSTOOLSET_RESET_PLACES), width = "half",
              tooltip = GetString(SI_FURYSDPSTOOLSET_RESET_PLACES_TIP),
              func = function() DT.ResetPlaces() end },
            Text(SI_FURYSDPSTOOLSET_WALK_MOVE_1), Text(SI_LIBFURY_W_2_WHEN_YOU_ARE_HAPPY_CLICK),
        } }
end

local function StepTest()
    return { title = GetString(SI_FURYSDPSTOOLSET_DPS_TEST), intro = GetString(SI_FURYSDPSTOOLSET_GUIDE_6_A),
        controls = {
            Text(SI_FURYSDPSTOOLSET_GUIDE_6_B), Text(SI_FURYSDPSTOOLSET_GUIDE_6_C),
            { type = "button", name = GetString(SI_FURYSDPSTOOLSET_DPS_TEST), width = "half",
              tooltip = GetString(SI_FURYSDPSTOOLSET_DPS_TEST_TIP),
              func = function() walk:Hide() DT.ShowPage("test") end },
        } }
end

local function StepDone()
    local parts = {
        { "rhythmOn", GetString(SI_FURYSDPSTOOLSET_RHYTHM) }, { "keepOn", GetString(SI_FURYSDPSTOOLSET_KEEP_TITLE) },
        { "alertsOn", GetString(SI_FURYSDPSTOOLSET_ALERTS) }, { "debOn", GetString(SI_LIBFURY_BOX_DEBUFFS) },
        { "setsOn", GetString(SI_LIBFURY_BOX_SETS) }, { "fightsOn", GetString(SI_FURYSDPSTOOLSET_FIGHTS) },
    }
    return { title = GetString(SI_FURYSDPSTOOLSET_WALK_DONE_TITLE), note = GetString(SI_FURYSDPSTOOLSET_WALK_NOTE_LAST),
        controls = {
            { type = "description", text = function()
                local sv, names = DT.SV(), {}
                for _, part in ipairs(parts) do
                    if sv[part[1]] then names[#names + 1] = part[2] end
                end
                if #names == 0 then return GetString(SI_FURYSDPSTOOLSET_WALK_DONE_NONE) end
                return string.format(GetString(SI_FURYSDPSTOOLSET_WALK_DONE_COUNT), #names, #parts, table.concat(names, ", "))
              end },
            { type = "button", name = GetString(SI_FURYSDPSTOOLSET_WALK_WHAT_EACH), width = "half",
              tooltip = GetString(SI_FURYSDPSTOOLSET_WALK_WHAT_EACH_TIP),
              func = function() walk:Hide() DT.ShowGuide() end },
            Text(SI_FURYSDPSTOOLSET_GUIDE_7_A),
        } }
end

function DT.ShowWalkthrough()
    DT.SV().walkthroughPending = false
    DT.HideGuide()
    -- 2026.12.21.07: Start here is see-through like every window, so the DPS Toolset window
    -- under it showed its text between the options. It closes while Start here is open.
    DT.HidePage()
    if not walk then
        walk = DT.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSDPSTOOLSET_WALK_TITLE), version = DT.version,
            -- MOVE_STEP (top of the file) is the place of StepMove here.
            steps = { StepWelcome(), StepWhere(), StepRhythm(), StepKeep(), StepAlerts(), StepDebuffs(), StepSets(), StepFights(), StepMove(), StepTest(), StepDone() },
        })
    end
    walk:Show(1)
end
