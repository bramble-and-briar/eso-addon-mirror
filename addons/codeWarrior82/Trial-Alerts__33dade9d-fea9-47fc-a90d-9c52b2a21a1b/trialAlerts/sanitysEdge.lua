--TODO: add mechanics and trial lead health based
--track last shrapnel after 25% using timer
--countdown for the ritual, ansuul fight, when detect mini boss health portal was takem ? end countdown, maybe track attunement
--track phobia in hard mode after 20% with timer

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

--threshold notifications for each boss and difficulty, local because of running once at runtime
local healthNotifications = {
    ["Exarchanic Yaseyla"] = {
        normal = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Portals, enter and Kill Ghosts", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Portals", 2000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyLoud("Double Frost Bombs for rest of fight", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyNorm("Double Frost Bombs started", 2000)
                    end
                end
            end,
            [35] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Portals, enter and Kill Ghosts", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Portals", 2000)
                end
            end,
            [30] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [20] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [10] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
        },
        veteran = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Portals, enter and Kill Ghosts", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Portals", 2000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyLoud("Double Frost Bombs for rest of fight", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyNorm("Double Frost Bombs started", 2000)
                    end
                end
            end,
            [35] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Portals, enter and Kill Ghosts", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Portals", 2000)
                end
            end,
            [30] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [20] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [10] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
        },
        hardMode = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [80] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Shrapnel, Stack up for healers", 4000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyLoud("Shrapnel, Heal the group", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Shrapnel", 2000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyNorm("Shrapnel Heal Check", 2000)
                    end
                end
            end,
            [70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Portals, enter and Kill Ghosts", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Portals", 2000)
                end
            end,
            [58] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [55] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Shrapnel, Stack up for healers", 4000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyLoud("Shrapnel, Heal the group", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Shrapnel", 2000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyNorm("Shrapnel Heal Check", 2000)
                    end
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyLoud("Double Frost Bombs for rest of fight", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyNorm("Double Frost Bombs started", 2000)
                    end
                end
            end,
            [35] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Portals, enter and Kill Ghosts", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Portals", 2000)
                end
            end,
            [33] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [30] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [25] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Shrapnel, Stack up for healers", 4000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyLoud("Shrapnel, Heal the group", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    if trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Shrapnel", 2000)
                    elseif trialAlerts.savedVariables.roleType == "healer" then
                        trialAlerts.notifyNorm("Shrapnel Heal Check", 2000)
                    end
                end
            end,
            [20] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
            [10] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyLoud("Kill the Wamasu and interupt archers", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" and trialAlerts.savedVariables.roleType == "dd" then
                    trialAlerts.notifyNorm("Wamasu and Archers", 2000)
                end
            end,
        },
    },

    ["Ansuul the Tormentor"] = {
        normal = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Swap taunt on Main Boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the red manifestation add", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    if trialAlerts.savedVariables.roleType == "tank" or trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Manic Phobia", 2000)
                    end
                end
            end,
            [80] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Get to the edge", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("The Ritual", 2000)
                end
            end,
            [70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Swap taunt on Main Boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the red manifestation add", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    if trialAlerts.savedVariables.roleType == "tank" or trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Manic Phobia", 2000)
                    end
                end
            end,
            [60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Get to the edge", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("The Ritual", 2000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Swap taunt on Main Boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the red manifestation add", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    if trialAlerts.savedVariables.roleType == "tank" or trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Manic Phobia", 2000)
                    end
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Get to the edge", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("The Ritual", 2000)
                end
            end,
            [30] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Swap taunt on Main Boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the red manifestation add", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    if trialAlerts.savedVariables.roleType == "tank" or trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Manic Phobia", 2000)
                    end
                end
            end,
            [20] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Gold Health Bar means move to next boss", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Ansuul Split", 2000)
                end
            end,
        },
        veteran = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Swap taunt on Main Boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the red manifestation add", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    if trialAlerts.savedVariables.roleType == "tank" or trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Manic Phobia", 2000)
                    end
                end
            end,
            [80] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Get to the edge", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("The Ritual", 2000)
                end
            end,
            [70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Swap taunt on Main Boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the red manifestation add", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    if trialAlerts.savedVariables.roleType == "tank" or trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Manic Phobia", 2000)
                    end
                end
            end,
            [60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Get to the edge", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("The Ritual", 2000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Swap taunt on Main Boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the red manifestation add", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    if trialAlerts.savedVariables.roleType == "tank" or trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Manic Phobia", 2000)
                    end
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Get to the edge", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("The Ritual", 2000)
                end
            end,
            [30] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Swap taunt on Main Boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the red manifestation add", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    if trialAlerts.savedVariables.roleType == "tank" or trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Manic Phobia", 2000)
                    end
                end
            end,
            [20] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Gold Health Bar means move to next boss", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Ansuul Split", 2000)
                end
            end,
        },
        hardMode = {
            [90] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Swap taunt on Main Boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the red manifestation add", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    if trialAlerts.savedVariables.roleType == "tank" or trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Manic Phobia", 2000)
                    end
                end
            end,
            [80] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Get to the edge", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("The Ritual", 2000)
                end
            end,
            [70] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Swap taunt on Main Boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the red manifestation add", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    if trialAlerts.savedVariables.roleType == "tank" or trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Manic Phobia", 2000)
                    end
                end
            end,
            [60] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Get to the edge", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("The Ritual", 2000)
                end
            end,
            [50] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Swap taunt on Main Boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the red manifestation add", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    if trialAlerts.savedVariables.roleType == "tank" or trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Manic Phobia", 2000)
                    end
                end
            end,
            [40] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    trialAlerts.notifyLoud("Get to the edge", 4000)
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("The Ritual", 2000)
                end
            end,
            [30] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Swap taunt on Main Boss", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Kill the red manifestation add", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == " Normal" then
                    if trialAlerts.savedVariables.roleType == "tank" or trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyNorm("Manic Phobia", 2000)
                    end
                end
            end,
            [20] = function()
                if trialAlerts.savedVariables.notificationType == "Obnoxious" then
                    if trialAlerts.savedVariables.roleType == "tank" then
                        trialAlerts.notifyLoud("Ansuul split and Phobia", 4000)
                    elseif trialAlerts.savedVariables.roleType == "dd" then
                        trialAlerts.notifyLoud("Gold Health Bar means move to next boss", 4000)
                    end
                elseif trialAlerts.savedVariables.notificationType == "Normal" then
                    trialAlerts.notifyNorm("Ansuul Split and Phobia", 2000)
                end
            end,
        },
    },
}

sanitysEdge.healthNotifications = trialAlerts.buildAllHealthNotifications(healthNotifications)

--handle combat returns
local function combatReport(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)

end

--handle effect returns
local function effectReport(eventCode, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)

end

--reset this trials variables
function sanitysEdge.resetLocal()
    sanitysEdge.bossTracking = {}
    sanitysEdge.currentMode = nil
end

--register events
local function registerAlerts()
    if trialAlerts.isTracking then return end
    trialAlerts.isTracking = true
    --detect bosses on arena entry or hard-mode banner changes
    EVENT_MANAGER:RegisterForEvent("sanityBossesChanged", EVENT_BOSSES_CHANGED, trialAlerts.onBossesChanged)
    --keep track of boss health events
    EVENT_MANAGER:RegisterForEvent("sanityBossCheck", EVENT_POWER_UPDATE, trialAlerts.onPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent("sanityBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    EVENT_MANAGER:AddFilterForEvent("sanityBossCheck", EVENT_POWER_UPDATE, REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    --detect wipes and encounter completion after a 5-second out-of-combat delay
    EVENT_MANAGER:RegisterForEvent("sanityCombatState", EVENT_PLAYER_COMBAT_STATE, trialAlerts.onCombatStateChanged)
    --re-check wipe state if the last surviving group member dies while the local player is already dead
    EVENT_MANAGER:RegisterForEvent("sanityGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, trialAlerts.onGroupDeathStateChanged)
    EVENT_MANAGER:AddFilterForEvent("sanityGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    --register for combat notifications, based on list of tracked ids
    for abilityId in pairs(trackedCombatIds) do
        local ns = "sanityCombat_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_COMBAT_EVENT, combatReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    --register for effect notifications, based on list of tracked ids
    for abilityId in pairs(trackedEffectIds) do
        local ns = "sanityEffect_" .. abilityId
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_EFFECT_CHANGED, effectReport)
        EVENT_MANAGER:AddFilterForEvent(ns, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, abilityId)
    end
    trialAlerts.onBossesChanged()
end

--unregister events
local function unRegisterAlerts()
    if not trialAlerts.isTracking then return end
    EVENT_MANAGER:UnregisterForEvent("sanityBossesChanged", EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent("sanityBossCheck", EVENT_POWER_UPDATE)
    EVENT_MANAGER:UnregisterForEvent("sanityCombatState", EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent("sanityGroupDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
    for abilityId in pairs(trackedCombatIds) do
        EVENT_MANAGER:UnregisterForEvent("sanityCombat_" .. abilityId, EVENT_COMBAT_EVENT)
    end

    for abilityId in pairs(trackedEffectIds) do
        EVENT_MANAGER:UnregisterForEvent("sanityEffect_" .. abilityId, EVENT_EFFECT_CHANGED)
    end
    trialAlerts.isTracking = false
end

--start tracking when entering the zone
function sanitysEdge.startTracking()
    registerAlerts()
    trialAlerts.printMessage("Started tracking: Sanity's Edge, " .. tostring(trialAlerts.zoneDifficulty or "Unknown") .. " difficulty detected")
end

--stop tracking and resets state when leaving the zone
function sanitysEdge.stopTracking()
    unRegisterAlerts()
    sanitysEdge.resetLocal()
    trialAlerts.resetToken = nil
    trialAlerts.clearAllBox()
    trialAlerts.printMessage("Stopped tracking: Sanity's Edge")
end
