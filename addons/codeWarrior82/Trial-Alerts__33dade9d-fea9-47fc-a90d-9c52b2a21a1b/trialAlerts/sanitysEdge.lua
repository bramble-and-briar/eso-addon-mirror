sanitysEdge = sanitysEdge or {}
trialAlerts = trialAlerts or {}

sanitysEdge.bossTracking = {}
sanitysEdge.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health values for each boss and difficulty
sanitysEdge.bossHealth = {
    ["Exarchanic Yaseyla"] = {
        normal = 21812840,
        veteran = 65201356,
        hardMode = 97802032,
    },
    ["Archwizard Twelvane"] = {
        normal = 5112387,
        veteran = 17464648,
        hardMode = 34929296,
    },
    ["Chimera"] = {
        normal = 6359630,
        veteran = 46572396,
        hardMode = 93144792,
    },
    ["Ansuul the Tormentor"] = {
        normal = 40899072,
        veteran = 69858576,
        hardMode = 160674720,
    },
}




