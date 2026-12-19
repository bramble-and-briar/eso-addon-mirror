--[[
    Tech - AbilityData.lua
    ------------------------------------------------------------------
    Every ESO ability ID used by the add-on lives in this file.

    ID SOURCES (December 2026, live API 101051)
      * UESP mined skill data (esolog.uesp.net minedSkills), including the
        rank chains: every skill has a separate ID for ranks I, II, III and
        IV, and the game reports the rank you actually have. Rank I alone
        misses most max-level players, so all four ranks are listed.
      * LuiExtended effect tables, ESO Logs ability IDs from top builds,
        and in-game tooltips for timings.

    GAME CHANGES THAT MATTER HERE (Update 49 Dragonknight refresh, live
    since March 2026)
      * Dragonknight Standard and Standard of Might no longer hurt enemies.
        They buff the caster's group. Enemies are only hit when one of the
        caster's allies activates the Shackle synergy (damage + immobilize).
        Shifting Standard still burns enemies and applies Major Defile.
        Vengeance campaigns use their own damaging Standard.
      * Incinerate is a 15 second aura that pulses a flame wave every 5 s.
      * Deep Breath is now called Soul of Flame: a 4 second channel that
        releases a fire blast when it completes. Same ID as before (32792).

    HOW MATCHING WORKS
      1. Every ID below gets its own engine-filtered event registration
         (REGISTER_FILTER_ABILITY_ID), so the game only wakes Tech up for
         these exact abilities. Works in every game language.
      2. Debug mode adds broad listeners that also match the exact English
         names in each `names` list and prints the ID of anything that
         matched by name only. /techdebug prints every hostile ability that
         touches you for 10 seconds.
      3. `ignoreIds` / `tickIds` share a tracked name but must never start
         a timer or an alert. Debug skips them.

    HOW TO ADD OR FIX AN ID
      * Type /techdebug (or use "Log hostile abilities for 10 s" in the
        settings), get hit by the ability, and read the IDs in chat. Add the
        ID to the right table below, save, then reload the UI.
      * Lines look like:   [12345] = true, -- what it is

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
-- ids      : every ID of the skill: the cast (all ranks), the ground aura /
--            debuff it puts on you, and its periodic damage ticks. Any of
--            them hitting, snaring, silencing or debuffing you triggers it.
-- ignoreIds: same-named IDs that never land on you (caster self-buffs,
--            buffs on the caster's own group)
-- names    : English names for debug name matching (exact, case matters)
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
            -- Negate Magic (Sorcerer ultimate, base). Casts, ranks I-IV:
            [27706]  = true, -- Negate Magic (rank I)
            [29833]  = true, -- Negate Magic (rank II)
            [29839]  = true, -- Negate Magic (rank III)
            [29844]  = true, -- Negate Magic (rank IV)
            [29824]  = true, -- Negate Magic (globe area effect)
            [47147]  = true, -- Negate Magic (stun / silence on you)
            -- Suppression Field (morph)
            [28341]  = true, -- Suppression Field (rank I)
            [29849]  = true, -- Suppression Field (rank II)
            [29855]  = true, -- Suppression Field (rank III)
            [29861]  = true, -- Suppression Field (rank IV)
            [28343]  = true, -- Suppression Field (globe area effect)
            [47159]  = true, -- Suppression Field (damage tick)
            [47160]  = true, -- Suppression Field (stun / silence on you)
            [80435]  = true, -- Suppression Field
            -- Absorption Field (morph)
            [28348]  = true, -- Absorption Field (rank I)
            [29867]  = true, -- Absorption Field (rank II)
            [29874]  = true, -- Absorption Field (rank III)
            [29881]  = true, -- Absorption Field (rank IV)
            [28351]  = true, -- Absorption Field (globe area effect)
            [47167]  = true, -- Absorption Field
            [47168]  = true, -- Absorption Field (stun / silence on you)
            [80405]  = true, -- Absorption Field
            -- Vengeance campaigns
            [237856] = true, -- Vengeance Negate Magic (cast)
            [237857] = true, -- Vengeance Negate Magic (stun on you)
            [237858] = true, -- Vengeance Negate Magic (silence on you)
            [237860] = true, -- Vengeance Negate Magic (globe area effect)
        },
        ignoreIds = {
            [29823] = true, -- Negate Magic (self effect on the caster)
            [29826] = true, -- Negate Magic (self effect on the caster)
        },
        names = { "Negate Magic", "Suppression Field", "Absorption Field", "Vengeance Negate Magic" },
    },

    STANDARD = {
        label    = "Dragonknight Standard (morphs + Shackle)",
        text     = "MOVE: ENEMY STANDARD",
        color    = "#F59E0B",
        priority = 90,
        ids = {
            -- Shifting Standard: the morph that still burns enemies.
            [32958]  = true, -- Shifting Standard (rank I)
            [33967]  = true, -- Shifting Standard (rank II)
            [33977]  = true, -- Shifting Standard (rank III)
            [33987]  = true, -- Shifting Standard (rank IV)
            [32960]  = true, -- Shifting Standard (ground flame damage tick)
            [32964]  = true, -- Shifting Standard (ground flame damage tick)
            [32962]  = true, -- Shifting Standard (area)
            [32963]  = true, -- Shifting Standard (area, after Shift Standard)
            [32966]  = true, -- Shifting Standard
            [32961]  = true, -- Major Defile (from Shifting Standard)
            [32965]  = true, -- Major Defile (from Shifting Standard)
            -- Dragonknight Standard (base). Since Update 49 it buffs the
            -- caster's group; these IDs stay for older / ground versions.
            [28988]  = true, -- Dragonknight Standard (rank I)
            [33955]  = true, -- Dragonknight Standard (rank II)
            [33959]  = true, -- Dragonknight Standard (rank III)
            [33963]  = true, -- Dragonknight Standard (rank IV)
            [28995]  = true, -- Dragonknight Standard (ground damage tick)
            [29230]  = true, -- Dragonknight Standard / Major Defile
            -- Standard of Might (morph). Group buff since Update 49.
            [32947]  = true, -- Standard of Might (rank I)
            [34009]  = true, -- Standard of Might (rank II)
            [34015]  = true, -- Standard of Might (rank III)
            [34021]  = true, -- Standard of Might (rank IV)
            [32948]  = true, -- Standard of Might (ground damage tick)
            [32950]  = true, -- Standard of Might (area)
            [32949]  = true, -- Major Defile (from Standard of Might)
            -- Shackle synergy: an ally of the enemy DK activates it, and it
            -- is now how the base Standard and Standard of Might hurt you.
            [98437]  = true, -- Shackle (area effect)
            [98438]  = true, -- Shackle (flame damage)
            [98447]  = true, -- Shackle (snare / immobilize on you)
            [32905]  = true, -- Shackle
            -- Vengeance campaigns: a separate Standard that damages enemies.
            [237627] = true, -- Vengeance Dragonknight Standard (cast)
            [237629] = true, -- Vengeance Dragonknight Standard (flame damage)
            [237628] = true, -- Major Defile (Vengeance Standard)
        },
        ignoreIds = {
            [32956]  = true, -- Standard of Might (self buff on the caster)
            [32957]  = true, -- Standard of Might (self buff on the caster)
            [32967]  = true, -- Shifting Standard (self buff on the caster)
            [70735]  = true, -- Shifting Standard (self buff on the caster)
            [32970]  = true, -- Shift Standard (caster's move-the-standard skill)
            [100100] = true, -- Shift Standard (self)
            [98448]  = true, -- Shackle Immune FX
        },
        names = {
            "Dragonknight Standard", "Shifting Standard", "Standard of Might",
            "Shackle", "Shackle Damage", "Shackle Snare", "Vengeance Dragonknight Standard",
        },
    },

    EYE_OF_THE_STORM = {
        label    = "Eye of the Storm (+ base Elemental Storm)",
        text     = "MOVE: EYE OF THE STORM",
        color    = "#38BDF8",
        priority = 85,
        ids = {
            -- Eye of the Storm (morph). The name follows the staff element.
            [83642] = true, -- Eye of the Storm (rank I)
            [86530] = true, -- Eye of the Storm (rank II)
            [86532] = true, -- Eye of the Storm (rank III)
            [86534] = true, -- Eye of the Storm (rank IV)
            [83675] = true, -- Eye of the Storm (area damage)
            [83682] = true, -- Eye of Flame
            [83683] = true, -- Eye of Flame (area damage)
            [83684] = true, -- Eye of Frost
            [83685] = true, -- Eye of Frost (area damage)
            [83686] = true, -- Eye of Lightning
            [83687] = true, -- Eye of Lightning (area damage)
            -- Elemental Storm (base). Same ground storm, so it shares this alert.
            [83619] = true, -- Elemental Storm (rank I)
            [86481] = true, -- Elemental Storm (rank II)
            [86483] = true, -- Elemental Storm (rank III)
            [86485] = true, -- Elemental Storm (rank IV)
            [83622] = true, -- Elemental Storm (area damage)
            [83625] = true, -- Fire Storm
            [83626] = true, -- Fire Storm (area damage)
            [83628] = true, -- Ice Storm
            [83629] = true, -- Ice Storm (area damage)
            [83630] = true, -- Thunder Storm
            [83631] = true, -- Thunder Storm (area damage)
        },
        ignoreIds = {
            [86487] = true, -- Elemental Storm Dummy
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
            [84434]  = true, -- Elemental Rage (rank I)
            [86506]  = true, -- Elemental Rage (rank II)
            [86508]  = true, -- Elemental Rage (rank III)
            [86510]  = true, -- Elemental Rage (rank IV)
            [84438]  = true, -- Elemental Rage (area damage)
            [85126]  = true, -- Fiery Rage
            [85127]  = true, -- Fiery Rage (area damage)
            [85128]  = true, -- Icy Rage
            [85129]  = true, -- Icy Rage (area damage)
            [104825] = true, -- Icy Rage (chill on you)
            [85130]  = true, -- Thunderous Rage
            [85131]  = true, -- Thunderous Rage (area damage)
        },
        names = { "Elemental Rage", "Fiery Rage", "Icy Rage", "Thunderous Rage" },
    },

    CORROSIVE_ARMOR = {
        label    = "Corrosive Armor (Dragonknight)",
        text     = "BACK OFF: CORROSIVE ARMOR",
        color    = "#84CC16",
        priority = 80,
        ids = {
            [17878] = true, -- Corrosive Armor (rank I)
            [33844] = true, -- Corrosive Armor (rank II)
            [33848] = true, -- Corrosive Armor (rank III)
            [33852] = true, -- Corrosive Armor (rank IV)
            [17879] = true, -- Corrosive Armor (flame damage aura)
        },
        ignoreIds = {
            [17880] = true, -- Corrosive Armor (self buff on the caster)
            [17881] = true, -- Corrosive Armor (self buff on the caster)
        },
        names = { "Corrosive Armor" },
    },

    NORTHERN_STORM = {
        label    = "Northern Storm (+ base Sleet Storm)",
        text     = "MOVE: NORTHERN STORM",
        color    = "#93C5FD",
        priority = 80,
        ids = {
            [86113]  = true, -- Northern Storm (rank I)
            [86114]  = true, -- Northern Storm (rank II)
            [86115]  = true, -- Northern Storm (rank III)
            [86116]  = true, -- Northern Storm (rank IV)
            [88858]  = true, -- Northern Storm (frost damage tick)
            [88860]  = true, -- Northern Storm (area)
            [132429] = true, -- Northern Storm
            [86109]  = true, -- Sleet Storm (rank I)
            [86110]  = true, -- Sleet Storm (rank II)
            [86111]  = true, -- Sleet Storm (rank III)
            [86112]  = true, -- Sleet Storm (rank IV)
            [86247]  = true, -- Sleet Storm (frost damage tick)
            [86250]  = true, -- Sleet Storm (snare on you)
            -- Vengeance campaigns
            [238098] = true, -- Vengeance Sleet Storm (cast)
            [238099] = true, -- Vengeance Sleet Storm (stun on you)
            [238100] = true, -- Vengeance Sleet Storm (area)
        },
        ignoreIds = {
            [88859]  = true, -- Major Protection on the caster's group
            [86249]  = true, -- Major Protection (Sleet Storm), same
            [238101] = true, -- Major Protection (Vengeance Sleet Storm)
            [86108]  = true, -- Sleet Storm Dummy
        },
        names = { "Northern Storm", "Sleet Storm", "Vengeance Sleet Storm" },
    },

    PERMAFROST = {
        label    = "Permafrost (Warden)",
        text     = "MOVE: PERMAFROST",
        color    = "#93C5FD",
        priority = 80,
        ids = {
            [86117] = true, -- Permafrost (rank I)
            [86118] = true, -- Permafrost (rank II)
            [86119] = true, -- Permafrost (rank III)
            [86120] = true, -- Permafrost (rank IV)
            [88861] = true, -- Permafrost (chill / snare on you)
            [88863] = true, -- Permafrost (area damage)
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
            [15774]  = true, -- Flaming Oil (keep wall oil pot, impact)
            [15775]  = true, -- Flaming Oil (burn)
            [15776]  = true, -- Flaming oil (burn)
            [16788]  = true, -- Oil Catapult (impact)
            [16789]  = true, -- Oil Catapult
            [16790]  = true, -- Oil Catapult
            [64108]  = true, -- Oil Catapult
            [104699] = true, -- Oil Catapult (snare)
            [76105]  = true, -- Oil Catapult (stamina drain)
        },
        names = { "Flaming oil", "Flaming Oil", "Oil Catapult" },
    },

    SIEGE_MEATBAG = {
        label    = "Siege: Meatbag Catapult",
        text     = "MOVE: MEATBAG",
        color    = "#A3E635",
        priority = 70,
        ids = {
            [14773]  = true, -- Meatbag Catapult (impact area)
            [14774]  = true, -- Meatbag Catapult
            [32035]  = true, -- Meatbag Catapult (healing reduction)
            [36408]  = true, -- Meatbag Catapult (area)
            [88714]  = true, -- Meatbag (disease area)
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
            [14361] = true, -- Fire Ballista Bolt (impact)
            [14367] = true, -- Fire Ballista Bolt
            [16775] = true, -- Fire Ballista Bolt
            [28480] = true, -- Fire Ballista Bolt (burn)
            [66239] = true, -- Cold Fire Ballista Bolt (impact)
            [66242] = true, -- Cold Harbor Ballista Bolt
            [66243] = true, -- Cold Harbor Ballista Bolt (burn)
            [66244] = true, -- Cold Harbor Ballista Bolt
        },
        names = { "Fire Ballista Bolt", "Cold Fire Ballista Bolt", "Cold Harbor Ballista Bolt" },
    },
}

----------------------------------------------------------------------
-- GROUP / SELF BURST TIMERS
-- key       : internal id, also used in SavedVariables (do not rename)
-- label     : settings menu label (bars show colour + countdown only)
-- color     : solid bar colour (hex)
-- duration  : FULL skill duration in seconds, anchored at the cast. The
--             bar always runs this long; periodic ticks never reset it.
-- followUp  : optional second bar after the first one ends
--             (Deep Fissure: 3 s to the first hit, then 6 s to the second)
-- endsOnFade: optional. The cast aura lasts exactly as long as the bar,
--             so if it fades early (caster died, purged) the bar goes too.
-- castIds   : the initial cast / the buff it puts on the caster, every
--             rank. ONLY these start a bar. While a caster's bar for this
--             skill is running, repeats are ignored, unless the event
--             proves a brand-new cast (a cast-begin, or the buff restarting
--             at full length).
-- tickIds   : periodic damage / pulse / explosion IDs. Never listened to
--             for timers, so a 5 s pulse can never restart a 15 s bar.
--             Listed so debug never suggests adding them as castIds.
-- names     : English names for debug name matching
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
        color    = "#3B82F6", -- solid blue
        -- Tooltip: shalk attack after 3 seconds, burrow for 6 seconds, then
        -- resurface for a second hit (9 s in total).
        duration = 3.0,
        followUp = { delay = 6.0 },
        castIds = {
            [86015] = true, -- Deep Fissure (rank I)
            [86016] = true, -- Deep Fissure (rank II)
            [86017] = true, -- Deep Fissure (rank III)
            [93778] = true, -- Deep Fissure (rank IV)
        },
        tickIds = {
            [91245]  = true, -- Deep Fissure (hit)
            [91246]  = true, -- Deep Fissure (hit)
            [91248]  = true, -- Deep Fissure
            [91250]  = true, -- Deep Fissure (area)
            [93781]  = true, -- Deep Fissure (hit)
            [93790]  = true, -- Deep Fissure (hit)
            [94421]  = true, -- Deep Fissure
            [94422]  = true, -- Deep Fissure
            [94423]  = true, -- Deep Fissure
            [94424]  = true, -- Deep Fissure (area)
            [94429]  = true, -- Deep Fissure (hit)
            [94430]  = true, -- Deep Fissure (hit)
            [94434]  = true, -- Deep Fissure (hit)
            [94435]  = true, -- Deep Fissure (hit)
            [181331] = true, -- Deep Fissure (area)
            [178028] = true, -- Deep Fissure (stack counter on the caster)
            [178029] = true, -- Deep Fissure (stack counter on the caster)
            [91251]  = true, -- Remover of Deep Fissure Stun
        },
        names = { "Deep Fissure" },
    },

    PROXIMITY_DETONATION = {
        label    = "Proximity Detonation",
        color    = "#A855F7", -- solid purple
        -- Tooltip: bomb on yourself that explodes after 8 seconds.
        duration = 8.0,
        endsOnFade = true, -- the bomb buff vanishing early (purge, death) ends the bar
        castIds = {
            [61500] = true, -- Proximity Detonation (rank I, cast + bomb on caster)
            [63296] = true, -- Proximity Detonation (rank II)
            [63299] = true, -- Proximity Detonation (rank III)
            [63302] = true, -- Proximity Detonation (rank IV)
        },
        tickIds = {
            [61502] = true, -- Proximity Detonation (explosion)
            [66491] = true, -- Magicka Detonation (0.1 s trigger)
            [66499] = true, -- Magicka Detonation (0.1 s trigger)
            [66498] = true, -- Magicka Detonation (area)
            [63305] = true, -- Magicka Detonation Dummy
        },
        names = { "Proximity Detonation" },
    },

    INCINERATE = {
        label    = "Incinerate",
        color    = "#F97316", -- solid orange
        -- Tooltip: a 15 second aura that launches a wave of flames every
        -- 5 seconds. One bar for the full 15 s.
        duration = 15.0,
        endsOnFade = true, -- the aura ending early (caster died) ends the bar
        castIds = {
            [32853] = true, -- Incinerate (rank I, cast + aura on caster)
            [34066] = true, -- Incinerate (rank II)
            [34073] = true, -- Incinerate (rank III)
            [34080] = true, -- Incinerate (rank IV)
        },
        tickIds = {
            -- 257754 is a 1 s effect re-applied on every 5 s wave. It used to
            -- start bars, which is what reset the timer every 5 seconds.
            [257754] = true, -- Incinerate (per-wave pulse)
            [258586] = true, -- Fire Keeper (wave pulse)
        },
        names = { "Incinerate" },
    },

    DEEP_BREATH = {
        label    = "Deep Breath (Soul of Flame)",
        color    = "#F97316", -- solid orange
        -- Update 49 renamed Deep Breath to Soul of Flame: a 4 second
        -- channel that releases a fire blast when it completes.
        duration = 4.0,
        castIds = {
            [32792] = true, -- Soul of Flame / Deep Breath (rank I)
            [33702] = true, -- Soul of Flame (rank II)
            [33708] = true, -- Soul of Flame (rank III)
            [33715] = true, -- Soul of Flame (rank IV)
        },
        tickIds = {
            [32794] = true, -- Soul of Flame (fire blast)
            [32795] = true, -- Deep Breath
            [32797] = true, -- Soul of Flame (blast area)
            [32805] = true, -- Soul of Flame (2 s stun)
        },
        names = { "Soul of Flame", "Deep Breath" },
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
        dangerById   = {},  -- [id] = danger key   (one listener pair per id)
        dangerByName = {},
        burstCastById = {}, -- [id] = skill key    (combat + effect listeners)
        burstByName  = {},
        ignoreById   = {},  -- [id] = true, skipped by debug name matching
    }

    local function AddIgnored(list)
        if list then
            for id in pairs(list) do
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
        AddIgnored(entry.ignoreIds)
        entry.r, entry.g, entry.b = Data.HexToRGB(entry.color)
    end

    for key, entry in pairs(Data.BURST) do
        for id in pairs(entry.castIds) do
            L.burstCastById[id] = key
        end
        for i = 1, #entry.names do
            L.burstByName[entry.names[i]] = key
        end
        AddIgnored(entry.tickIds)
        entry.r, entry.g, entry.b = Data.HexToRGB(entry.color)
    end

    return L
end
