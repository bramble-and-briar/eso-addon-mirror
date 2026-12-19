sanctumOphidia = sanctumOphidia or {}
trialAlerts = trialAlerts or {}

sanctumOphidia.bossTracking = {}
sanctumOphidia.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
sanctumOphidia.bossHealth = {
    ["Possessed Mantikora"] = {
        normal = 10906420,
        veteran = 34929296,
    },
    ["Stonebreaker"] = {
        normal = 6816516,
        veteran = 25614820,
    },
    ["Ozara"] = {
        normal = 6816516,
        veteran = 27943440,
    },
    ["The Serpent"] = {
        normal = 22721708,
        veteran = 47434832,
        hardMode = 53364196,
    },
}



