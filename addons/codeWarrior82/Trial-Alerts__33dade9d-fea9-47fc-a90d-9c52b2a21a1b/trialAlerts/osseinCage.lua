osseinCage = osseinCage or {}
trialAlerts = trialAlerts or {}

osseinCage.bossTracking = {}
osseinCage.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
osseinCage.bossHealth = {
    ["Shaper of Flesh"] = {
        --TODO normal HP not yet indexed on UESP
        veteran = 6706426,
        hardMode = 8383033,
    },
    ["Jynorah"] = {
        normal = 10906420,
        veteran = 37257920,
        hardMode = 85320632,
    },
    ["Skorkhif"] = {
        normal = 10906420,
        veteran = 37257920,
        hardMode = 85320632,
    },
    ["Overfiend Kazpian"] = {
        normal = 28402136,
        veteran = 77620640,
        --TODO hardMode HP not yet indexed on UESP (verify live via GetUnitPower("boss1", POWERTYPE_HEALTH))
    },
}


















