-- Fury's DPS Toolset - Learn (a tab of the DPS Toolset window)
-- What damage guides agree on, in our own words, each with where the addon shows it; the growth
-- path (the three steps of Start here with the level each aims for); and short Why cards behind
-- the numbers. Outcomes, not recipes: no named skill, set or champion star anywhere.

local DT = FurysDPSToolset
local LE = {}
DT.Learn = LE

local GOALS = {
    SI_FURYSDPSTOOLSET_GOAL_1, SI_FURYSDPSTOOLSET_GOAL_2, SI_FURYSDPSTOOLSET_GOAL_3, SI_FURYSDPSTOOLSET_GOAL_4,
    SI_FURYSDPSTOOLSET_GOAL_5, SI_FURYSDPSTOOLSET_GOAL_6, SI_FURYSDPSTOOLSET_GOAL_7, SI_FURYSDPSTOOLSET_GOAL_8,
}

local CARDS = {
    { SI_FURYSDPSTOOLSET_WHY_WEAVE_TITLE, SI_FURYSDPSTOOLSET_WHY_WEAVE },
    { SI_FURYSDPSTOOLSET_WHY_GAPS_TITLE, SI_FURYSDPSTOOLSET_WHY_GAPS },
    { SI_FURYSDPSTOOLSET_WHY_KEEP_TITLE, SI_FURYSDPSTOOLSET_WHY_KEEP },
    { SI_FURYSDPSTOOLSET_WHY_EARLY_TITLE, SI_FURYSDPSTOOLSET_WHY_EARLY },
    { SI_FURYSDPSTOOLSET_WHY_FINISHER_TITLE, SI_FURYSDPSTOOLSET_WHY_FINISHER },
    { SI_FURYSDPSTOOLSET_WHY_CAPS_TITLE, SI_FURYSDPSTOOLSET_WHY_CAPS },
}

local GROWTH = {
    start = SI_FURYSDPSTOOLSET_GROW_START, dungeon = SI_FURYSDPSTOOLSET_GROW_DUNGEON, trial = SI_FURYSDPSTOOLSET_GROW_TRIAL,
}

function LE.Fill(L)
    L.Add(GetString(SI_FURYSDPSTOOLSET_LEARN_INTRO), "sub", 0)
    L.Add(GetString(SI_FURYSDPSTOOLSET_GOALS_TITLE), "title")
    for _, goal in ipairs(GOALS) do L.Add(GetString(goal), nil, 4) end
    L.Add(GetString(SI_FURYSDPSTOOLSET_GROW_TITLE), "title")
    local current = DT.SV().step
    for _, step in ipairs(DT.STEPS) do
        local here = step.key == current
        L.Add(step.name .. (here and ("  " .. GetString(SI_FURYSDPSTOOLSET_GROW_YOU_ARE_HERE)) or ""), here and "good" or nil, 10)
        L.Add(GetString(GROWTH[step.key]), "sub", 2)
    end
    if not current then L.Add(GetString(SI_FURYSDPSTOOLSET_PAGE_NO_STEP), "sub") end
    L.Add(GetString(SI_FURYSDPSTOOLSET_WHY_TITLE), "title")
    for _, card in ipairs(CARDS) do
        L.Add(GetString(card[1]), "good", 10)
        L.Add(GetString(card[2]), nil, 2)
    end
end
