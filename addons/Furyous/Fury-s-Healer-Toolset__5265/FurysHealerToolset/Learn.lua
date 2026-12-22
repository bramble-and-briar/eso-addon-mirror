-- Fury's Healer Toolset - Learn (a tab of the Healer Toolset window).
-- Why cards: short notes in our own words behind the numbers the addon shows. Growth path: the
-- three steps of Start here, each with the outcome it aims for (the same lines as the Healer
-- test's levels). Outcomes, not recipes: no named skill, set or champion star anywhere.

local HT = FurysHealerToolset
local LE = {}
HT.Learn = LE

local CARDS = {
    { FURYSHEALERTOOLSET_WHY_OVERHEAL_TITLE, FURYSHEALERTOOLSET_WHY_OVERHEAL },
    { FURYSHEALERTOOLSET_WHY_ORDER_TITLE, FURYSHEALERTOOLSET_WHY_ORDER },
    { FURYSHEALERTOOLSET_WHY_STACK_TITLE, FURYSHEALERTOOLSET_WHY_STACK },
    { FURYSHEALERTOOLSET_WHY_REACH_TITLE, FURYSHEALERTOOLSET_WHY_REACH },
    { FURYSHEALERTOOLSET_WHY_BARS_TITLE, FURYSHEALERTOOLSET_WHY_BARS },
    { FURYSHEALERTOOLSET_WHY_RHYTHM_TITLE, FURYSHEALERTOOLSET_WHY_RHYTHM },
}

local GOALS = {
    FURYSHEALERTOOLSET_GOAL_1, FURYSHEALERTOOLSET_GOAL_2, FURYSHEALERTOOLSET_GOAL_3, FURYSHEALERTOOLSET_GOAL_4,
    FURYSHEALERTOOLSET_GOAL_5, FURYSHEALERTOOLSET_GOAL_6, FURYSHEALERTOOLSET_GOAL_7, FURYSHEALERTOOLSET_GOAL_8,
    FURYSHEALERTOOLSET_GOAL_9, FURYSHEALERTOOLSET_GOAL_10, FURYSHEALERTOOLSET_GOAL_11, FURYSHEALERTOOLSET_GOAL_12,
    FURYSHEALERTOOLSET_GOAL_13, FURYSHEALERTOOLSET_GOAL_14,
}

local GROWTH = {
    start = FURYSHEALERTOOLSET_GROW_START, dungeon = FURYSHEALERTOOLSET_GROW_DUNGEON, trial = FURYSHEALERTOOLSET_GROW_TRIAL,
}

function LE.Fill(L)
    L.Add(GetString(FURYSHEALERTOOLSET_LEARN_INTRO), "sub", 0)
    -- The goals healing guides agree on (outcomes only; where they disagree the addon takes no side).
    L.Add(GetString(FURYSHEALERTOOLSET_GOALS_TITLE), "title")
    L.Add(GetString(FURYSHEALERTOOLSET_GOALS_INTRO), "sub")
    for _, goal in ipairs(GOALS) do L.Add(GetString(goal), nil, 4) end
    L.Add(GetString(FURYSHEALERTOOLSET_GROW_TITLE), "title")
    local current = HT.SV().step
    for _, step in ipairs(HT.STEPS) do
        local here = step.key == current
        L.Add(step.name .. (here and ("  " .. GetString(FURYSHEALERTOOLSET_GROW_YOU_ARE_HERE)) or ""), here and "good" or nil, 10)
        L.Add(GetString(GROWTH[step.key]), "sub", 2)
    end
    if not current then L.Add(GetString(FURYSHEALERTOOLSET_PAGE_NO_STEP), "sub") end
    L.Add(GetString(FURYSHEALERTOOLSET_WHY_TITLE), "title")
    for _, card in ipairs(CARDS) do
        L.Add(GetString(card[1]), "good", 10)
        L.Add(GetString(card[2]), nil, 2)
    end
end
