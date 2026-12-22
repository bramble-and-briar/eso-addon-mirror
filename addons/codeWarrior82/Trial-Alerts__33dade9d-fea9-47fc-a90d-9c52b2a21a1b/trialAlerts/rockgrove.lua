--TODO: add mechanics and trial lead health based
--track prime meteor after 30% in Flame-Herald Bahsei fight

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

--threshold notifications for each boss and difficulty, local because of running once at runtime TODO
local healthNotifications = {
    ["Oaxiltso"] = {
        normal = {
            [95] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill mini boss, Havocrel", 4000)
                    elseif trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Off Tank taunts mini boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyNorm("Havocrel spawning", 2000)
                    end
                end
            end,
            [75] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill mini boss, Havocrel", 4000)
                    elseif trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Off Tank taunts mini boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyNorm("Havocrel spawning", 2000)
                    end
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill mini boss, Havocrel", 4000)
                    elseif trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Off Tank taunts mini boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyNorm("Havocrel spawning", 2000)
                    end
                end
            end,
            [25] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill mini boss, Havocrel", 4000)
                    elseif trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Off Tank taunts mini boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyNorm("Havocrel spawning", 2000)
                    end
                end
            end,
        },
        veteran = {
            [95] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill mini boss, Havocrel", 4000)
                    elseif trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Off Tank taunts mini boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyNorm("Havocrel spawning", 2000)
                    end
                end
            end,
            [75] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill mini boss, Havocrel", 4000)
                    elseif trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Off Tank taunts mini boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyNorm("Havocrel spawning", 2000)
                    end
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill mini boss, Havocrel", 4000)
                    elseif trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Off Tank taunts mini boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyNorm("Havocrel spawning", 2000)
                    end
                end
            end,
            [25] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill mini boss, Havocrel", 4000)
                    elseif trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Off Tank taunts mini boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyNorm("Havocrel spawning", 2000)
                    end
                end
            end,
        },
        hardMode = {
            [95] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill mini boss, Havocrel", 4000)
                    elseif trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Off Tank taunts mini boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyNorm("Havocrel spawning", 2000)
                    end
                end
            end,
            [75] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill mini boss, Havocrel", 4000)
                    elseif trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Off Tank taunts mini boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyNorm("Havocrel spawning", 2000)
                    end
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill mini boss, Havocrel", 4000)
                    elseif trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Off Tank taunts mini boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyLoud("Boss starts to double charge", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyNorm("Havocrel spawning", 2000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyNorm("Double charges", 2000)
                    end
                end
            end,
            [25] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill mini boss, Havocrel", 4000)
                    elseif trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Off Tank taunts mini boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" or trialAlerts.savedVariables.roleType == "tank" then
                    trialAlerts.notifyNorm("Havocrel spawning", 2000)
                    end
                end
            end,
        },
    },

    ["Flame-Herald Bahsei"] = {
        normal = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [85] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [80] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [75] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [65] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Bohemoth", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Bohemoth", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
            [25] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Bohemoth", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
            [20] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Bohemoth", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
            [10] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Main Boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
        },
        veteran = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [85] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [80] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [75] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [65] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Bohemoth", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Bohemoth", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
            [25] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Bohemoth", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
            [20] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Bohemoth", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
            [10] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Main Boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
        },
        hardMode = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [85] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [80] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [75] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [65] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Abomination", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Abomination", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Abomination Spawning", 2000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Bohemoth", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Bohemoth", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
            [25] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Bohemoth", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
            [20] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Bohemoth", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
            [10] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then 
                        trialAlerts.notifyLoud("Off Tank takes Bohemoth", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Focus damage on the Main Boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                        trialAlerts.notifyNorm("Bohemoth Spawning", 2000)
                end
            end,
        },
    },

    ["Xalvakka"] = {
        normal = {
            [70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Run, along bridge and up stairs", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Run", 2000)
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Run, along bridge and up stairs", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Run", 2000)
                end
            end,
        },
        veteran = {
            [70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Run, along bridge and up stairs", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Run", 2000)
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Run, along bridge and up stairs", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Run", 2000)
                end
            end,
        },
        hardMode = {
            [70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Run, along bridge and up stairs", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Run", 2000)
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Run, along bridge and up stairs", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Run", 2000)
                end
            end,
        },
    },
}

rockgrove.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this trials variables
function rockgrove.resetLocal()
    rockgrove.bossTracking = {}
    rockgrove.currentMode = nil
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("rockBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("rockBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("rockBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("rockBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("rockCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("rockGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("rockGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "rockCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "rockEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("rockBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("rockBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("rockCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("rockGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("rockCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("rockEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function rockgrove.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Rockgrove, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function rockgrove.stopTracking()
    unRegisterAlerts()
    rockgrove.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Rockgrove")
end
