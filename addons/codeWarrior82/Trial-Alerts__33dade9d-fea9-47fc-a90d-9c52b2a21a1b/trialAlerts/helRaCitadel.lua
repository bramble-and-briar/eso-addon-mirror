helRaCitadel = helRaCitadel or {}
trialAlerts = trialAlerts or {}

helRaCitadel.bossTracking = {}
helRaCitadel.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
helRaCitadel.bossHealth = {
    ["Ra Kotu"] = {
        normal = 8725138,
        veteran = 37257920,
    },
    ["Yokeda Rok'dun"] = {
        normal = 6134864,
        veteran = 20957576,
    },
    ["Yokeda Kai"] = {
        normal = 6134864,
        veteran = 20957576,
    },
    ["The Warrior"] = {
        normal = 18177368,
        veteran = 62096516,
        hardMode = 77620648,
    },
}



