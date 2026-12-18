--[[
    Tech - AbilityData.lua
    ------------------------------------------------------------------
    Every ESO ability ID used by the add-on lives in this file.

    HOW MATCHING WORKS
      1. Every ID below gets its own engine-filtered event registration
         (REGISTER_FILTER_ABILITY_ID), so the game only wakes Tech up for
         these exact abilities. Works in every game language.
      2. Debug mode adds broad listeners that also match the exact English
         names in each `names` list, and prints the ID of anything that
         matched by name only. That is how a renamed / new ID is found.
      3. `ignoreIds` are IDs that share a tracked name but must never count
         (stack counters, buffs on the enemy's own group). Debug skips them.

    HOW TO ADD OR FIX AN ID
      * Turn on Debug in the settings (or type /tech debug). Tech then
        prints the ID and name of every unknown hostile ability that hits
        you, and of any burst skill that matched by NAME but not by ID. Add
        the printed ID to the right table below, save, then reload the UI.
      * Lines look like:   [12345] = true, -- what it is
      * ID sources used when writing this (Dec 2026, live API 101051):
        LuiExtended effect tables, ESO Logs ability IDs from the Update 49
        and 50 meta builds, and in-game tooltips for timings.

    COLOURS are "#RRGGBB" hex strings.
]]

local Tech = Tech
Tech.Data = Tech.Data or {}
local Data = Tech.Data

----------------------------------------------------------------------
-- ENEMY DANGER ALERTS
-- key      : internal id, also used in SavedVariables (do not rename)
-- label    : shown in the settings menu
-- text     : default on-screen alert (players can change it in settings)
-- color    : alert text colour
-- priority : higher priority replaces a lower alert that is still visible
-- ids      : ability IDs that trigger the alert when they damage you,
--            put a debuff on you, or start a cast at you
-- names    : English fallback names (exact spelling, case matters)
----------------------------------------------------------------------
Data.DANGER_ORDER = {
    "NEGATE",
    "STANDARD",
    "EYE_OF_THE_STORM",
    "ELEMENTAL_RAGE",
    "CORROSIVE_ARMOR",
    "NORTHERN_STORM",
    "PERMAFROST",
    "SIEGE_OIL",
    "SIEGE_MEATBAG",
    "SIEGE_FIRE_BALLISTA",
}

Data.DANGER = {
    NEGATE = {
        label    = "Negate Magic (and morphs)",
        text     = "MOVE: ENEMY NEGATE",
        color    = "#EF4444",
        priority = 100,
        ids = {
            -- Negate Magic (Sorcerer ultimate, base)
            [27706] = true, -- Negate Magic
            [29824] = true, -- Negate Magic (area effect)
            [47147] = true, -- Negate Magic (silence / stun effect)
            -- Suppression Field (morph)
            [28341] = true, -- Suppression Field
            [28343] = true, -- Suppression Field
            [47159] = true, -- Suppression Field
            [47160] = true, -- Suppression Field
            [80435] = true, -- Suppression Field
            -- Absorption Field (morph)
            [28348] = true, -- Absorption Field
            [47167] = true, -- Absorption Field
            [47168] = true, -- Absorption Field
            [80405] = true, -- Absorption Field
        },
        names = { "Negate Magic", "Suppression Field", "Absorption Field" },
    },

    STANDARD = {
        label    = "Dragonknight Standard (and morphs)",
        text     = "MOVE: DK STANDARD",
        color    = "#F59E0B",
        priority = 90,
        ids = {
            -- Dragonknight Standard (base)
            [28988] = true, -- Dragonknight Standard
            [28995] = true, -- Dragonknight Standard (damage)
            [29230] = true, -- Major Defile (from Dragonknight Standard)
            -- Shifting Standard (morph)
            [32958] = true, -- Shifting Standard
            [32960] = true, -- Shifting Standard
            [32962] = true, -- Shifting Standard
            [32964] = true, -- Shifting Standard
            [32966] = true, -- Shifting Standard
            [32967] = true, -- Shifting Standard
            [70735] = true, -- Shifting Standard
            [32961] = true, -- Major Defile (from Shifting Standard)
            [32965] = true, -- Major Defile (from Shifting Standard)
            -- Standard of Might (morph)
            [32947] = true, -- Standard of Might
            [32948] = true, -- Standard of Might
            [32950] = true, -- Standard of Might
            [32956] = true, -- Standard of Might
            [32957] = true, -- Standard of Might
            [32949] = true, -- Major Defile (from Standard of Might)
            -- Shackle synergy fired by the enemy DK's group
            [98438] = true, -- Shackle (damage)
            [98447] = true, -- Shackle (snare)
        },
        names = { "Dragonknight Standard", "Shifting Standard", "Standard of Might" },
    },

    EYE_OF_THE_STORM = {
        label    = "Eye of the Storm (+ base Elemental Storm)",
        text     = "MOVE: EYE OF THE STORM",
        color    = "#38BDF8",
        priority = 85,
        ids = {
            -- Eye of the Storm (morph). The name changes with the staff element.
            [83642] = true, -- Eye of the Storm
            [83682] = true, -- Eye of Flame
            [83683] = true, -- Eye of Flame
            [83684] = true, -- Eye of Frost
            [83685] = true, -- Eye of Frost
            [83686] = true, -- Eye of Lightning
            [83687] = true, -- Eye of Lightning
            -- Elemental Storm (base). Same ground storm, so it shares this alert.
            [83619] = true, -- Elemental Storm
            [83625] = true, -- Fire Storm
            [83626] = true, -- Fire Storm
            [83628] = true, -- Ice Storm
            [83629] = true, -- Ice Storm
            [83630] = true, -- Thunder Storm
            [83631] = true, -- Thunder Storm
        },
        names = {
            "Eye of the Storm", "Eye of Flame", "Eye of Frost", "Eye of Lightning",
            "Elemental Storm", "Fire Storm", "Ice Storm", "Thunder Storm",
        },
    },

    ELEMENTAL_RAGE = {
        label    = "Elemental Rage (Destruction Staff)",
        text     = "MOVE: ELEMENTAL RAGE",
        color    = "#38BDF8",
        priority = 85,
        ids = {
            [84434]  = true, -- Elemental Rage
            [85126]  = true, -- Fiery Rage
            [85127]  = true, -- Fiery Rage
            [85128]  = true, -- Icy Rage
            [85129]  = true, -- Icy Rage
            [104825] = true, -- Icy Rage
            [85130]  = true, -- Thunderous Rage
            [85131]  = true, -- Thunderous Rage
        },
        names = { "Elemental Rage", "Fiery Rage", "Icy Rage", "Thunderous Rage" },
    },

    CORROSIVE_ARMOR = {
        label    = "Corrosive Armor (Dragonknight)",
        text     = "BACK OFF: CORROSIVE ARMOR",
        color    = "#84CC16",
        priority = 80,
        ids = {
            [17878] = true, -- Corrosive Armor
            [17879] = true, -- Corrosive Armor (damage aura)
        },
        names = { "Corrosive Armor" },
    },

    NORTHERN_STORM = {
        label    = "Northern Storm (+ base Sleet Storm)",
        text     = "MOVE: NORTHERN STORM",
        color    = "#93C5FD",
        priority = 80,
        ids = {
            [86113]  = true, -- Northern Storm
            [88858]  = true, -- Northern Storm
            [88860]  = true, -- Northern Storm
            [132429] = true, -- Northern Storm
            [86109]  = true, -- Sleet Storm (base)
            [86247]  = true, -- Sleet Storm
            [86250]  = true, -- Sleet Storm
        },
        ignoreIds = {
            [88859] = true, -- Major Protection on the enemy's own group, never on you
            [86249] = true, -- Major Protection (Sleet Storm), same
        },
        names = { "Northern Storm", "Sleet Storm" },
    },

    PERMAFROST = {
        label    = "Permafrost (Warden)",
        text     = "MOVE: PERMAFROST",
        color    = "#93C5FD",
        priority = 80,
        ids = {
            [86117] = true, -- Permafrost
            [88861] = true, -- Permafrost
            [88863] = true, -- Permafrost
        },
        ignoreIds = {
            [88862] = true, -- Major Protection on the caster's group
        },
        names = { "Permafrost" },
    },

    SIEGE_OIL = {
        label    = "Siege: Oil (keep oil pots + oil catapult)",
        text     = "MOVE: OIL",
        color    = "#FB923C",
        priority = 70,
        ids = {
            [15775]  = true, -- Flaming Oil (keep wall oil pot)
            [15776]  = true, -- Flaming Oil
            [16789]  = true, -- Oil Catapult
            [16790]  = true, -- Oil Catapult
            [64108]  = true, -- Oil Catapult
            [104699] = true, -- Oil Catapult
            [76105]  = true, -- Stamina Hit (Oil Catapult drain)
        },
        names = { "Flaming oil", "Flaming Oil", "Oil Catapult" },
    },

    SIEGE_MEATBAG = {
        label    = "Siege: Meatbag Catapult",
        text     = "MOVE: MEATBAG",
        color    = "#A3E635",
        priority = 70,
        ids = {
            [88714]  = true, -- Meatbag
            [14774]  = true, -- Meatbag Catapult
            [32035]  = true, -- Meatbag Catapult
            [36408]  = true, -- Meatbag Catapult
            [104693] = true, -- Meatbag Catapult
        },
        names = { "Meatbag", "Meatbag Catapult" },
    },

    SIEGE_FIRE_BALLISTA = {
        label    = "Siege: Fire Ballista",
        text     = "MOVE: FIRE BALLISTA",
        color    = "#F97316",
        priority = 70,
        ids = {
            [14367] = true, -- Fire Ballista Bolt
            [16775] = true, -- Fire Ballista Bolt
            [28480] = true, -- Fire Ballista Bolt
            [66242] = true, -- Fire Ballista Bolt (Cold Fire Ballista)
            [66244] = true, -- Fire Ballista Bolt (Cold Fire Ballista)
        },
        names = { "Fire Ballista Bolt" },
    },
}

----------------------------------------------------------------------
-- GROUP / SELF BURST TIMERS
-- key        : internal id, also used in SavedVariables (do not rename)
-- label      : bar text and settings label
-- color      : bar colour (hex)
-- duration   : seconds from cast to detonation (fallback when the game
--              gives no real duration)
-- startIds   : IDs seen when the skill is CAST or its pending effect is
--              GAINED. These start a bar.
-- hitIds     : IDs seen when the skill DEALS DAMAGE. Only your own hits
--              are visible to the client. A hit ends a bar early when
--              the bar is close to 0 anyway, which keeps it in sync.
-- names      : English fallback names
-- trustEffectDuration : true = use the real end time from the buff on
--              the caster when the game provides one
-- maxPerCaster : how many bars of this skill one player can have
-- followUp   : optional second bar shown after the first detonation
-- repeating  : bar restarts every `duration` seconds while the skill
--              stays toggled on (or while your own hits keep landing)
-- toggleIds  : for toggled auras, the buff ID on the caster. Gained turns
--              the repeating bar on, faded removes it.
-- ignoreIds  : same-named IDs that must never start or end a bar
--
-- BURST_ORDER is also the wire order for group sync (GroupSync.lua): the
-- skill is sent as its position in this list. Only ADD new skills at the
-- END, or Tech users on different versions will see the wrong skill.
----------------------------------------------------------------------
Data.BURST_ORDER = {
    "DEEP_FISSURE",
    "PROXIMITY_DETONATION",
    "INCINERATE",
    "DEEP_BREATH",
}

Data.BURST = {
    DEEP_FISSURE = {
        label    = "Deep Fissure",
        color    = "#3B82F6", -- blue
        -- Live tooltip: shalk attack after 3 seconds, burrow for 6 seconds,
        -- then resurface for a second hit.
        duration = 3.0,
        followUp = { delay = 6.0, label = "Deep Fissure (2nd hit)" },
        trustEffectDuration = false,
        maxPerCaster = 1,
        startIds = {
            [86015] = true, -- Deep Fissure (cast / pending effect)
        },
        hitIds = {
            [91245]  = true, -- Deep Fissure
            [91246]  = true, -- Deep Fissure
            [91248]  = true, -- Deep Fissure
            [91250]  = true, -- Deep Fissure
            [93781]  = true, -- Deep Fissure
            [93790]  = true, -- Deep Fissure
            [94421]  = true, -- Deep Fissure
            [94422]  = true, -- Deep Fissure
            [94423]  = true, -- Deep Fissure
            [94424]  = true, -- Deep Fissure
            [94429]  = true, -- Deep Fissure
            [94430]  = true, -- Deep Fissure
            [94434]  = true, -- Deep Fissure
            [94435]  = true, -- Deep Fissure
            [181331] = true, -- Deep Fissure
        },
        ignoreIds = {
            -- Stack counters on the caster. A stack change must not restart the bar.
            [178028] = true, -- Deep Fissure (stack counter)
            [178029] = true, -- Deep Fissure (stack counter)
        },
        names = { "Deep Fissure" },
    },

    PROXIMITY_DETONATION = {
        label    = "Proximity Detonation",
        color    = "#A855F7", -- purple
        -- Live tooltip: bomb on yourself that explodes after 8 seconds.
        duration = 8.0,
        trustEffectDuration = true,
        maxPerCaster = 1,
        startIds = {
            [61500] = true, -- Proximity Detonation (cast + bomb buff on caster)
            [66499] = true, -- Magicka Detonation (hidden bomb effect)
        },
        hitIds = {
            [61502] = true, -- Proximity Detonation (explosion)
        },
        names = { "Proximity Detonation" },
    },

    INCINERATE = {
        label    = "Incinerate",
        color    = "#F97316", -- orange
        -- Update 49 rework: Incinerate (was Flames of Oblivion) is now a
        -- toggled aura that launches a wave of flames every 5 seconds.
        -- The bar counts down to the next wave and restarts while active.
        duration = 5.0,
        repeating = true,
        trustEffectDuration = false,
        maxPerCaster = 1,
        -- The aura buff on the caster. Gained = toggled on, faded = off.
        toggleIds = {
            [32853] = true, -- Incinerate (toggle)
        },
        startIds = {
            [32853]  = true, -- Incinerate (toggle on)
            [257754] = true, -- Incinerate (rework bundle)
        },
        hitIds = {
            [258586] = true, -- Fire Keeper (wave pulse)
            [257754] = true, -- Incinerate (rework bundle)
        },
        names = { "Incinerate" },
    },

    DEEP_BREATH = {
        label    = "Deep Breath",
        color    = "#F97316", -- orange
        -- Tooltip: after 2.5 seconds you exhale fire.
        duration = 2.5,
        trustEffectDuration = false,
        maxPerCaster = 1,
        startIds = {
            [32792] = true, -- Deep Breath (cast)
            [32796] = true, -- Deep Breath (initial inhale)
        },
        hitIds = {
            [32794] = true, -- Deep Breath (exhale)
            [32795] = true, -- Deep Breath (exhale)
            [32797] = true, -- Deep Breath (exhale interrupt)
            [32805] = true, -- Deep Breath
        },
        names = { "Deep Breath" },
    },
}

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------

-- "#3B82F6" -> 0.23, 0.51, 0.96
function Data.HexToRGB(hex)
    hex = (hex or ""):gsub("#", "")
    if #hex ~= 6 then
        return 1, 1, 1
    end
    local r = tonumber(hex:sub(1, 2), 16) or 255
    local g = tonumber(hex:sub(3, 4), 16) or 255
    local b = tonumber(hex:sub(5, 6), 16) or 255
    return r / 255, g / 255, b / 255
end

-- Builds the flat lookup tables used by the combat handlers and by the
-- per-ID event registration in Core.lua.
function Data.BuildLookups()
    local L = {
        dangerById     = {},  -- [id] = danger key   (one listener pair per id)
        dangerByName   = {},
        burstStartById = {},  -- [id] = skill key    (combat + effect listeners)
        burstHitById   = {},  -- [id] = skill key
        burstCombatIds = {},  -- [id] = true, start and hit ids together
        burstByName    = {},
        ignoreById     = {},  -- [id] = true, skipped by debug name matching
    }

    local function AddIgnored(entry)
        if entry.ignoreIds then
            for id in pairs(entry.ignoreIds) do
                L.ignoreById[id] = true
            end
        end
    end

    for key, entry in pairs(Data.DANGER) do
        for id in pairs(entry.ids) do
            L.dangerById[id] = key
        end
        for i = 1, #entry.names do
            L.dangerByName[entry.names[i]] = key
        end
        AddIgnored(entry)
        entry.r, entry.g, entry.b = Data.HexToRGB(entry.color)
    end

    for key, entry in pairs(Data.BURST) do
        for id in pairs(entry.startIds) do
            L.burstStartById[id] = key
            L.burstCombatIds[id] = true
        end
        for id in pairs(entry.hitIds) do
            L.burstHitById[id] = key
            L.burstCombatIds[id] = true
        end
        for i = 1, #entry.names do
            L.burstByName[entry.names[i]] = key
        end
        AddIgnored(entry)
        entry.r, entry.g, entry.b = Data.HexToRGB(entry.color)
    end

    return L
end
