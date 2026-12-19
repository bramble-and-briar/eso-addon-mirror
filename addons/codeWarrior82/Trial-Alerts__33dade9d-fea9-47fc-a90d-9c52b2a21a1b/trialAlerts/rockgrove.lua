rockgrove = rockgrove or {}
trialAlerts = trialAlerts or {}

rockgrove.bossTracking = {}
rockgrove.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
rockgrove.bossHealth = {
    ["Basks-In-Snakes"] = {
        normal = 14723668,
        veteran = 18628960,
    },
    ["Oaxiltso"] = {
        normal = 19086236,
        veteran = 62872740,
        hardMode = 125745480,
    },
    ["Flame-Herald Bahsei"] = {
        normal = 21812840,
        veteran = 65201356,
        hardMode = 123882576,
    },
    ["Xalvakka"] = {
        normal = 25084768,
        veteran = 53558256,
        hardMode = 214233024,
    },
}





