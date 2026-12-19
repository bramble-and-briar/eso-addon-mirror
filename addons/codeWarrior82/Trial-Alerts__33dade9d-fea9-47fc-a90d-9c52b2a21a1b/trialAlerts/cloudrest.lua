cloudrest = cloudrest or {}
trialAlerts = trialAlerts or {}

cloudrest.bossTracking = {}
cloudrest.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
cloudrest.bossHealth = {
    ["Shade of Galenwe"] = {
        normal = 6810395,
        veteran = 13971720,
    },
    ["Shade of Relequen"] = {
        normal = 6810395,
        veteran = 13971720,
    },
    ["Shade of Siroria"] = {
        normal = 6810395,
        veteran = 13971720,
    },
    ["Z'Maja"] = {
        normal = 22721708,
        veteran = 58215480,
        -- TODO: On Veteran +1 / +2 / +3 (HM), Z'Maja's max HP scales dynamically based on how many mini-bosses are left alive (up to 116,430,960 on +3)
    },
}










