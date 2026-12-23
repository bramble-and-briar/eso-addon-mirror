-- Fury's Healer Toolset - Learn (a tab of the Healer Toolset window).
-- Why cards: short notes in our own words behind the numbers the addon shows. Growth path: the
-- three steps of Start here, each with the outcome it aims for (the same lines as the Healer
-- test's levels). Outcomes, not recipes: no named skill, set or champion star anywhere.

local HT = FurysHealerToolset
local LE = {}
HT.Learn = LE

local CARDS = {
    { SI_FURYSHEALERTOOLSET_WHY_OVERHEAL_TITLE, SI_FURYSHEALERTOOLSET_WHY_OVERHEAL },
    { SI_FURYSHEALERTOOLSET_WHY_ORDER_TITLE, SI_FURYSHEALERTOOLSET_WHY_ORDER },
    { SI_FURYSHEALERTOOLSET_WHY_STACK_TITLE, SI_FURYSHEALERTOOLSET_WHY_STACK },
    { SI_FURYSHEALERTOOLSET_WHY_REACH_TITLE, SI_FURYSHEALERTOOLSET_WHY_REACH },
    { SI_FURYSHEALERTOOLSET_WHY_BARS_TITLE, SI_FURYSHEALERTOOLSET_WHY_BARS },
    { SI_FURYSHEALERTOOLSET_WHY_RHYTHM_TITLE, SI_FURYSHEALERTOOLSET_WHY_RHYTHM },
}

local GOALS = {
    SI_FURYSHEALERTOOLSET_GOAL_1, SI_FURYSHEALERTOOLSET_GOAL_2, SI_FURYSHEALERTOOLSET_GOAL_3, SI_FURYSHEALERTOOLSET_GOAL_4,
    SI_FURYSHEALERTOOLSET_GOAL_5, SI_FURYSHEALERTOOLSET_GOAL_6, SI_FURYSHEALERTOOLSET_GOAL_7, SI_FURYSHEALERTOOLSET_GOAL_8,
    SI_FURYSHEALERTOOLSET_GOAL_9, SI_FURYSHEALERTOOLSET_GOAL_10, SI_FURYSHEALERTOOLSET_GOAL_11, SI_FURYSHEALERTOOLSET_GOAL_12,
    SI_FURYSHEALERTOOLSET_GOAL_13, SI_FURYSHEALERTOOLSET_GOAL_14,
}

local GROWTH = {
    start = SI_FURYSHEALERTOOLSET_GROW_START, dungeon = SI_FURYSHEALERTOOLSET_GROW_DUNGEON, trial = SI_FURYSHEALERTOOLSET_GROW_TRIAL,
}

function LE.Fill(L)
    L.Add(GetString(SI_FURYSHEALERTOOLSET_LEARN_INTRO), "sub", 0)
    -- The goals healing guides agree on (outcomes only; where they disagree the addon takes no side).
    L.Add(GetString(SI_FURYSHEALERTOOLSET_GOALS_TITLE), "title")
    L.Add(GetString(SI_FURYSHEALERTOOLSET_GOALS_INTRO), "sub")
    for _, goal in ipairs(GOALS) do L.Add(GetString(goal), nil, 4) end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_GROW_TITLE), "title")
    local current = HT.SV().step
    for _, step in ipairs(HT.STEPS) do
        local here = step.key == current
        L.Add(step.name .. (here and ("  " .. GetString(SI_FURYSHEALERTOOLSET_GROW_YOU_ARE_HERE)) or ""), here and "good" or nil, 10)
        L.Add(GetString(GROWTH[step.key]), "sub", 2)
    end
    if not current then L.Add(GetString(SI_FURYSHEALERTOOLSET_PAGE_NO_STEP), "sub") end
    L.Add(GetString(SI_FURYSHEALERTOOLSET_WHY_TITLE), "title")
    for _, card in ipairs(CARDS) do
        L.Add(GetString(card[1]), "good", 10)
        L.Add(GetString(card[2]), nil, 2)
    end
end
