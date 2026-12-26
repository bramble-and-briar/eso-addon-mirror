-- Fury's DPS Toolset - Learn (a tab of the DPS Toolset window).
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

function LE.Fill(lines)
    DT.Check.Learn(lines, { title = SI_FURYSDPSTOOLSET_GOALS_TITLE, goals = GOALS, growth = GROWTH, why = CARDS })
end
