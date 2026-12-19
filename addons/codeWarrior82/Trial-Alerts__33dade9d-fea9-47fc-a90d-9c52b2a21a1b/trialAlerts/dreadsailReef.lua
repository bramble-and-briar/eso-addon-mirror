dreadsailReef = dreadsailReef or {}
trialAlerts = trialAlerts or {}

dreadsailReef.bossTracking = {}
dreadsailReef.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
dreadsailReef.bossHealth = {
    ["Lylanar"] = {
        normal = 10906420,
        veteran = 27943440,
        hardMode = 55886880,
    },
    ["Turlassil"] = {
        normal = 10906420,
        veteran = 27943440,
        hardMode = 55886880,
    },
    ["Reef Guardian"] = {
        normal = 13633026,
        veteran = 27943440,
        hardMode = 41915160,
    },
    ["Bow Breaker"] = {
        normal = 11928902,
        veteran = 29689904,
    },
    ["Sail Ripper"] = {
        normal = 11928902,
        veteran = 29689904,
    },
    ["Tideborn Taleria"] = {
        normal = 29538220,
        veteran = 100906840,
        hardMode = 181632304,
    },
}








