aetherianArchive = aetherianArchive or {}
trialAlerts = trialAlerts or {}

aetherianArchive.bossTracking = {}
aetherianArchive.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
aetherianArchive.bossHealth = {
    ["Lightning Storm Atronach"] = {
        normal = 10906420,
        veteran = 46572396,
    },
    ["Foundation Stone Atronach"] = {
        normal = 8725138,
        veteran = 37257920,
    },
    ["Varlariel"] = {
        normal = 10906422,
        veteran = 55886880,
    },
    ["The Mage"] = {
        normal = 14769112,
        veteran = 68996120,
        hardMode = 77620648,
    },
}



