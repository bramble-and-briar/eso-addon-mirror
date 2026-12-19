asylumSanctorium = asylumSanctorium or {}
trialAlerts = trialAlerts or {}

asylumSanctorium.bossTracking = {}
asylumSanctorium.currentMode = nil

local trackedCombatIds = {
    [133515] = true, -- Example: 
}

local trackedEffectIds = {
    [133516] = true, -- Example: 
}

--max health ranges for each boss and difficulty
asylumSanctorium.bossHealth = {
    ["Saint Llothis the Pious"] = {
        normal = 10906422,
        veteran = 46572396,
    },
    ["Saint Felms the Bold"] = {
        normal = 10906420,
        veteran = 46572396,
    },
    ["Saint Olms the Just"] = {
        normal = 26129964,
        veteran = 89263744,
        -- TODO: Asylum Sanctorium +1 / +2 (HM) adds Llothis/Felms to the Olms fight without changing Olms's 89,263,744 base HP
    },
}




