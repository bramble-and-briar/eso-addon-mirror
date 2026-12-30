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
        Both morphs of Core of Flame (Soul of Flame, Heart of Flame) are
        tracked; each has its own bar colour.

    WHAT ELSE LIVES HERE (version 1.3.0)
      * GEAR SETS: proc, buff and cooldown IDs of your own set procs, with
        their buff duration and cooldown (Rallying Cry 20 s / 15 s ...).
      * MAJOR DEBUFFS: the IDs of every known Major Breach / Vulnerability /
        Defile / Maim / Cowardice / Brittle application (from ESO Logs data),
        plus each debuff's icon file as a fallback for IDs added in later
        patches. Icon paths are the same in every game language.
      * SIEGE TILES: icon and default countdown of each siege type.
      * SYNERGIES: every player synergy with its IDs and the default
        Synergy Priority order (Nova and Fulminating Rune on top).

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
-- tile     : siege only. The siege icon tracker (SiegeTracker.lua) shows
--            this siege type as an icon with a countdown while it hits you:
--              duration  seconds shown after a hit when the game gives no
--                        exact effect end time (burn / area length)
--              iconId    ability whose game icon is shown
--              icon      the same icon as a file path (fallback)
--              tint      true: tint the icon in the entry colour (cold-fire
--                        shares the fire ballista icon)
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
    "SIEGE_COLD_FIRE",
}

-- Siege types shown by the siege icon tracker, in display order.
Data.SIEGE_ORDER = {
    "SIEGE_FIRE_BALLISTA",
    "SIEGE_COLD_FIRE",
    "SIEGE_OIL",
    "SIEGE_MEATBAG",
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
        tile     = { duration = 4.0, iconId = 15774, icon = "/esoui/art/icons/ava_siege_weapon_002.dds" },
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
        tile     = { duration = 5.0, iconId = 14610, icon = "/esoui/art/icons/ava_siege_weapon_003.dds", tint = true },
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

    -- Regular (orange) fire siege. Key kept from 1.0 so saved settings stay.
    SIEGE_FIRE_BALLISTA = {
        label    = "Siege: Fire (Fire Ballista + Firepot Trebuchet)",
        text     = "MOVE: FIRE SIEGE",
        color    = "#F97316",
        priority = 70,
        tile     = { duration = 4.0, iconId = 228143, icon = "/esoui/art/icons/ava_siege_weapon_001.dds" },
        ids = {
            -- Fire Ballista. Cyrodiil, Imperial City and battleground /
            -- campaign variants each have their own IDs.
            [14361]  = true, -- Fire Ballista Bolt (impact)
            [14367]  = true, -- Fire Ballista Bolt
            [16775]  = true, -- Fire Ballista Bolt
            [28480]  = true, -- Fire Ballista Bolt (burn)
            [92306]  = true, -- Fire Ballista Bolt
            [92307]  = true, -- Fire Ballista Bolt
            [92308]  = true, -- Fire Ballista Bolt (burn)
            [92309]  = true, -- Fire Ballista Bolt (area)
            [108078] = true, -- Fire Ballista Bolt
            [108079] = true, -- Fire Ballista Bolt (burn)
            [118039] = true, -- Fire Ballista Bolt
            [118040] = true, -- Fire Ballista Bolt (burn)
            [132145] = true, -- Fire Ballista Bolt
            [132146] = true, -- Fire Ballista Bolt (burn)
            [132159] = true, -- Fire Ballista Bolt
            [166938] = true, -- Fire Ballista Bolt
            [166940] = true, -- Fire Ballista Bolt (burn)
            [179103] = true, -- Fire Ballista Bolt
            [179104] = true, -- Fire Ballista Bolt (burn)
            [179106] = true, -- Fire Ballista Bolt
            [202445] = true, -- Fire Ballista Bolt
            [202446] = true, -- Fire Ballista Bolt (burn)
            [202447] = true, -- Fire Ballista Bolt
            [228153] = true, -- Fire Ballista Bolt (hit)
            [228593] = true, -- Fire Ballista Bolt (arrow)
            [243059] = true, -- Fire Ballista Bolt
            [243060] = true, -- Fire Ballista Bolt (burn)
            [243061] = true, -- Fire Ballista Bolt (hit)
            [132157] = true, -- Fire Ballista (hit)
            [132158] = true, -- Fire Ballista
            [179105] = true, -- Fire Ballista
            [179107] = true, -- Fire Ballista (hit)
            [202448] = true, -- Fire Ballista (hit)
            [202449] = true, -- Fire Ballista
            -- Firepot Trebuchet (fire trebuchet)
            [7007]   = true, -- Firepot Trebuchet (impact)
            [7010]   = true, -- Firepot Trebuchet
            [7429]   = true, -- Firepot Trebuchet
            [25869]  = true, -- Firepot Trebuchet
            [28483]  = true, -- Firepot Trebuchet (4 s burn)
            [35102]  = true, -- Firepot Trebuchet (impact)
            [228602] = true, -- Firepot Trebuchet (area)
            [228603] = true, -- Firepot Trebuchet (projectile)
            [228660] = true, -- Firepot Trebuchet (projectile)
        },
        names = { "Fire Ballista Bolt", "Fire Ballista", "Firepot Trebuchet", "Firepot Trebuchet Proj" },
    },

    -- Cold-Fire (blue flame) siege from Imperial City / Cold Harbour. Kept
    -- strictly apart from regular fire siege: own IDs, text and colour.
    SIEGE_COLD_FIRE = {
        label    = "Siege: Cold-Fire (Cold Fire Ballista + Trebuchet)",
        text     = "MOVE: COLD-FIRE SIEGE",
        color    = "#22D3EE",
        priority = 70,
        tile     = { duration = 6.0, iconId = 228143, icon = "/esoui/art/icons/ava_siege_weapon_001.dds", tint = true },
        ids = {
            -- Cold Fire Ballista
            [66239]  = true, -- Cold Fire Ballista Bolt (impact)
            [239730] = true, -- Cold Fire Ballista Bolt (area)
            [242596] = true, -- Cold Fire Ballista Bolt (impact)
            [242597] = true, -- Cold Fire Ballista Bolt (area)
            [247607] = true, -- Cold Fire Ballista Bolt (impact)
            [247608] = true, -- Cold Fire Ballista Bolt (area)
            [250092] = true, -- Cold Fire Ballista Bolt (area)
            [239727] = true, -- Cold Firebolt Ballista (projectile)
            [243859] = true, -- Cold Firebolt Ballista (6 s burn)
            [66242]  = true, -- Cold Harbor Ballista Bolt
            [66243]  = true, -- Cold Harbor Ballista Bolt (burn)
            [66244]  = true, -- Cold Harbor Ballista Bolt
            -- Cold Fire Trebuchet
            [66240]  = true, -- Cold Harbor Trebuchet (impact)
            [66245]  = true, -- Cold Harbor Trebuchet (4 s burn)
            [66246]  = true, -- Cold Harbor Trebuchet
            [66247]  = true, -- Cold Harbor Trebuchet
            [66248]  = true, -- Cold Harbor Trebuchet
        },
        ignoreIds = {
            [242599] = true, -- Cold Fire Ballista Bolt (on the siege operator)
            [247609] = true, -- Cold Fire Ballista Bolt (on the siege operator)
            [239726] = true, -- Cold Firebolt Ballista launch effect
        },
        names = {
            "Cold Fire Ballista Bolt", "Cold Harbor Ballista Bolt", "Cold Harbor Trebuchet",
            "Cold Firebolt Ballista Proj", "Cold Firebolt Ballista DMG",
        },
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
-- Players can override any colour (RGBA) in the settings; the colour here
-- is the default.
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
    "HEART_OF_FLAME",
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

    -- Core of Flame morph 1. Key kept from 1.0 (Deep Breath) so saved
    -- settings stay.
    DEEP_BREATH = {
        label    = "Soul of Flame (Core of Flame morph)",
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

    -- Core of Flame morph 2.
    HEART_OF_FLAME = {
        label    = "Heart of Flame (Core of Flame morph)",
        color    = "#F97316", -- solid orange
        -- Tooltip: heals every 2 seconds over 4 seconds; when it completes
        -- it releases a blast of fire on nearby enemies.
        duration = 4.0,
        castIds = {
            [32785] = true, -- Heart of Flame (rank I)
            [33721] = true, -- Heart of Flame (rank II)
            [33726] = true, -- Heart of Flame (rank III)
            [33732] = true, -- Heart of Flame (rank IV)
        },
        tickIds = {
            [32786] = true, -- Heart of Flame (heal tick)
            [32787] = true, -- Heart of Flame (fire blast area)
            [32788] = true, -- Heart of Flame (2.5 s self effect)
            [32789] = true, -- Heart of Flame
        },
        names = { "Heart of Flame" },
    },
}

----------------------------------------------------------------------
-- GEAR SET PROCS (your own procs only)
-- key          : internal id, also used in SavedVariables (do not rename)
-- label        : settings menu label
-- short        : short name (kept for older saved settings)
-- color        : icon border colour (hex)
-- fixedIcon    : always show this game icon (no lookup by ability ID)
-- iconIds      : the ability whose game icon is the set's icon (its buff,
--                as shown on your buff bar). Checked first, then buffIds,
--                then procIds; placeholder icons are skipped.
-- icon         : the same icon as a file path, used if the game returns
--                no real icon for those abilities
-- setId        : the game's item set ID (LibSets data, December 2026), used
--                by findByName
-- duration     : seconds the buff / effect lasts after a proc
-- cooldown     : seconds before the set can proc again (0 = none)
-- procIds      : combat events YOU cause when the set procs
-- buffIds      : the buff the proc puts on YOU (exact end time)
-- cooldownIds  : an effect on you that marks the cooldown (exact time)
-- cooldownOnFade: the cooldown starts when the buff ends, not at the proc
-- maxStacks    : with cooldownOnFade, the cooldown also starts here
-- showStacks   : show the buff's stack count
-- fullText     : at maxStacks the icon pulses gold with this word on it,
--                and stacks show as "7/10"
-- selfOnly     : the buff can only come from you (skip the source check)
-- findByName   : if the game's name for buffIds is not the set's name, look
--                for the buff by the set's own (localised) name instead
--
-- RE-PROC CUE: when a set's cooldown ends while its buff is still running
-- (Rallying Cry: 15 s cooldown, 20 s buff = a 5 s window), the icon glows
-- green so you can proc it again for 100% uptime.
----------------------------------------------------------------------
Data.SET_ORDER = {
    "RALLYING_CRY",
    "DARK_CONVERGENCE",
    "POWERFUL_ASSAULT",
    "ROAR_OF_ALKOSH",
    "MECHANICAL_ACUITY",
    "GORETHIEF",
}

Data.SETS = {
    RALLYING_CRY = {
        label    = "Rallying Cry",
        short    = "Rally",
        color    = "#F59E0B",
        setId    = 629,    -- Cyrodiil PvP set
        iconIds  = { [166731] = true },
        icon     = "/esoui/art/icons/ability_healer_005.dds",
        -- "When your healing critically strikes while Battle Spirit is
        -- active, you and group members ... gain ... for 20 seconds. This
        -- effect can occur once every 15 seconds."
        duration = 20.0,
        cooldown = 15.0,
        procIds = {
            [166729] = true, -- Rallying Cry (group area)
            [166733] = true, -- Rallying Cry (proc trigger on you)
        },
        buffIds = {
            [166730] = true, -- Rallying Cry (20 s buff)
            [166731] = true, -- Rallying Cry (20 s buff)
        },
    },

    DARK_CONVERGENCE = {
        label    = "Dark Convergence",
        short    = "DC",
        color    = "#8B5CF6",
        setId    = 616,    -- Cyrodiil PvP set
        -- The purple explosion: the game's picture for the detonation
        -- (159387). Set by path, because looking the icon up by ID on PS5
        -- found nothing and 1.3.x showed one of the set's staves instead.
        fixedIcon = "/esoui/art/icons/death_recap_magic_aoe.dds",
        -- "... pulls enemies after a 1 second delay ... After 4 seconds,
        -- the area deals ... This effect can occur once every 25 seconds."
        -- The bar counts down to the detonation.
        duration = 4.0,
        cooldown = 25.0,
        procIds = {
            [159384] = true, -- Dark Convergence (0.1 s trigger)
            [159385] = true, -- Dark Convergence (on you)
            [159386] = true, -- Dark Convergence (damage)
            [159387] = true, -- Dark Convergence (area damage)
            [159388] = true, -- Dark Convergence (3 s area)
            [159390] = true, -- Dark Convergence (area)
            [159391] = true, -- Dark Convergence (snare)
            [160317] = true, -- Dark Convergence (1 s stun)
            [160862] = true, -- Dark Convergence
            [161193] = true, -- Dark Convergence (on you)
            [161194] = true, -- Dark Convergence
            [168781] = true, -- Dark Convergence
            [168784] = true, -- Dark Convergence (on you)
        },
    },

    POWERFUL_ASSAULT = {
        label    = "Powerful Assault",
        short    = "PA",
        color    = "#EF4444",
        setId    = 180,    -- Imperial City set
        icon     = "/esoui/art/icons/ability_healer_019.dds",
        -- "When you cast an Assault ability while in combat, you and up to
        -- 5 group members ... gain ... Weapon and Spell Damage for 15
        -- seconds." No cooldown: every Assault cast refreshes it.
        duration = 15.0,
        cooldown = 0,
        procIds = {
            [61774] = true, -- Powerful Assault (proc)
        },
        buffIds = {
            [61771] = true, -- Powerful Assault (15 s buff)
        },
    },

    ROAR_OF_ALKOSH = {
        label    = "Roar of Alkosh",
        short    = "Alkosh",
        color    = "#EAB308",
        setId    = 232,    -- trial set
        iconIds  = { [76667] = true },
        icon     = "/esoui/art/icons/gear_dromathra_medium_head_a.dds",
        -- "When you activate a synergy, you send a shockwave ... Reduces the
        -- Physical and Spell Resistance of any enemy hit ... for the
        -- duration" (10 s). The bar shows the debuff window on enemies.
        duration = 10.0,
        cooldown = 0,
        procIds = {
            [75752] = true, -- Roar of Alkosh (shockwave)
            [75753] = true, -- Line-Breaker (10 s resistance debuff on enemies)
        },
    },

    MECHANICAL_ACUITY = {
        label    = "Mechanical Acuity",
        short    = "MA",
        color    = "#22C55E",
        setId    = 353,    -- crafted set: not in the set collection
        iconIds  = { [99204] = true },
        icon     = "/esoui/art/icons/gear_clockwork_medium_head_a.dds",
        -- "... gain a stack of Mechanical Acuity for 4 seconds, granting
        -- 20% Critical Strike chance per stack ... up to 5 times. Upon
        -- reaching max stacks or after the effect ends, this effect cannot
        -- occur again for 25 seconds."
        duration = 4.0,
        cooldown = 25.0,
        cooldownOnFade = true,
        maxStacks  = 5,     -- the cooldown starts at max stacks
        showStacks = true,
        selfOnly   = true,  -- only you can give yourself this buff
        buffIds = {
            [99204] = true, -- Mechanical Acuity (4 s stacking buff)
        },
        cooldownIds = {
            [164087] = true, -- Mechanical Acuity (25 s cooldown marker on you)
        },
    },

    GORETHIEF = {
        label    = "Gorethief",
        short    = "Gore",
        color    = "#DC2626",
        setId    = 855,    -- PvP set (Rewards for the Worthy)
        -- Only used if the game has no icon of its own for the buff.
        icon     = "/esoui/art/icons/achievement_u23_qualifiedblooddonor.dds",
        -- "Dealing direct damage generates a stack of Gorethief for 30
        -- seconds, up to 10 stacks. ... Roll Dodge consumes 1 stack and
        -- heals you ... At max stacks ... bash an enemy to consume all
        -- stacks and deal ... Bleed Damage"
        duration = 30.0,
        cooldown = 0,
        maxStacks  = 10,
        showStacks = true,
        fullText   = "BASH",
        selfOnly   = true,  -- only you can give yourself this buff
        findByName = true,
        buffIds = {
            [260047] = true, -- Gorethief (30 s stacking buff)
        },
    },
}

----------------------------------------------------------------------
-- RIPOSTE (Champion star, Warfare, slottable; RiposteTracker.lua)
-- starAbilityId : GetChampionAbilityId of the star, to see if it is slotted
--                 (live game, API 101051)
-- buffIds       : the "next direct damage attack" effect on you
-- duration      : seconds the empowered hit waits to be used
-- cooldown      : "This effect can occur once every 5 seconds"
-- icon          : the effect's game icon by path (used if the lookup by ID
--                 returns no real icon)
----------------------------------------------------------------------
Data.RIPOSTE = {
    label         = "Riposte",
    starAbilityId = 60229,
    buffIds = {
        [60230] = true, -- Riposte (next hit deals 33% more)
    },
    duration = 5.0,
    cooldown = 5.0,
    icon     = "/esoui/art/icons/achievement_102.dds",
}

----------------------------------------------------------------------
-- MAJOR DEBUFFS (on your target and on you)
-- key   : internal id, also used in SavedVariables (do not rename)
-- label : settings menu label
-- color : tile border colour (hex)
-- icon  : the game's icon for this debuff (also used to recognise IDs
--         that are not listed yet)
-- ids   : every known application of the debuff (all skills and sets that
--         apply it). Generated from ESO Logs ability data, December 2026.
----------------------------------------------------------------------
Data.DEBUFF_ORDER = {
    "BREACH",
    "VULNERABILITY",
    "DEFILE",
    "MAIM",
    "COWARDICE",
    "BRITTLE",
}

Data.MAJOR_DEBUFFS = {
    BREACH = {
        label = "Major Breach",
        color = "#EF4444",
        icon  = "/esoui/art/icons/ability_debuff_major_breach.dds",
        ids = {
            [28307] = true, [33363] = true, [34386] = true, [36972] = true, [36980] = true, [37591] = true,
            [37599] = true, [37607] = true, [37618] = true, [37627] = true, [37636] = true, [40254] = true,
            [48946] = true, [53881] = true, [61743] = true, [62474] = true, [62485] = true, [62486] = true,
            [62489] = true, [62491] = true, [62772] = true, [62773] = true, [62774] = true, [62775] = true,
            [62780] = true, [62783] = true, [62786] = true, [62787] = true, [62789] = true, [62792] = true,
            [62795] = true, [63921] = true, [63923] = true, [63925] = true, [78609] = true, [85362] = true,
            [88865] = true, [89054] = true, [91175] = true, [91200] = true, [93452] = true, [93796] = true,
            [94443] = true, [94449] = true, [94455] = true, [100988] = true, [103628] = true, [108951] = true,
            [111788] = true, [116519] = true, [117818] = true, [118438] = true, [120010] = true, [163062] = true,
            [167888] = true, [190219] = true, [191763] = true, [192837] = true, [192892] = true, [193226] = true,
            [194997] = true, [196546] = true, [209725] = true, [213286] = true, [215812] = true, [216945] = true,
            [226349] = true, [226553] = true, [240548] = true,
        },
    },

    VULNERABILITY = {
        label = "Major Vulnerability",
        color = "#F97316",
        icon  = "/esoui/art/icons/ability_debuff_major_vulnerability.dds",
        ids = {
            [106754] = true, [106755] = true, [106758] = true, [106760] = true, [106762] = true, [115293] = true,
            [118783] = true, [118799] = true, [122177] = true, [122389] = true, [122397] = true, [148976] = true,
            [163060] = true, [167061] = true, [176815] = true, [192836] = true, [195242] = true, [226400] = true,
            [248427] = true,
        },
    },

    DEFILE = {
        label = "Major Defile",
        color = "#A855F7",
        icon  = "/esoui/art/icons/ability_debuff_major_defile.dds",
        ids = {
            [24153] = true, [24686] = true, [24702] = true, [24703] = true, [29230] = true, [32949] = true,
            [32961] = true, [32965] = true, [33399] = true, [33957] = true, [33961] = true, [33965] = true,
            [33969] = true, [33974] = true, [33979] = true, [33984] = true, [33989] = true, [33994] = true,
            [34011] = true, [34017] = true, [34023] = true, [34527] = true, [34876] = true, [36509] = true,
            [36515] = true, [37511] = true, [37515] = true, [37519] = true, [37523] = true, [37528] = true,
            [37533] = true, [37538] = true, [37542] = true, [37546] = true, [38838] = true, [44229] = true,
            [58869] = true, [61727] = true, [62513] = true, [62514] = true, [62515] = true, [62578] = true,
            [62579] = true, [62580] = true, [63148] = true, [68163] = true, [68164] = true, [68165] = true,
            [80838] = true, [81017] = true, [83955] = true, [85944] = true, [91312] = true, [91332] = true,
            [93375] = true, [93858] = true, [93864] = true, [93870] = true, [97531] = true, [97715] = true,
            [97717] = true, [97718] = true, [97719] = true, [97722] = true, [97723] = true, [97724] = true,
            [97725] = true, [97726] = true, [97727] = true, [97728] = true, [97731] = true, [97732] = true,
            [97733] = true, [97734] = true, [97735] = true, [97736] = true, [97737] = true, [97738] = true,
            [97739] = true, [97740] = true, [97741] = true, [97742] = true, [97744] = true, [97745] = true,
            [97746] = true, [97747] = true, [97748] = true, [97753] = true, [97754] = true, [97755] = true,
            [97756] = true, [97757] = true, [97758] = true, [97759] = true, [97761] = true, [97762] = true,
            [97765] = true, [99786] = true, [102382] = true, [104511] = true, [104912] = true, [105100] = true,
            [113106] = true, [117726] = true, [117727] = true, [133058] = true, [133060] = true, [133703] = true,
            [154897] = true, [163066] = true, [168764] = true, [186134] = true, [196728] = true, [212606] = true,
            [214635] = true, [217788] = true, [230314] = true, [237628] = true, [242071] = true, [246315] = true,
        },
    },

    MAIM = {
        label = "Major Maim",
        color = "#EAB308",
        icon  = "/esoui/art/icons/ability_debuff_major_maim.dds",
        ids = {
            [21754] = true, [21760] = true, [61725] = true, [78607] = true, [92026] = true, [92041] = true,
            [93078] = true, [94277] = true, [94285] = true, [94293] = true, [108833] = true, [118358] = true,
            [133214] = true, [133292] = true, [134444] = true, [141927] = true, [147746] = true, [159376] = true,
            [159664] = true, [163064] = true, [183389] = true, [212073] = true, [214441] = true, [214457] = true,
            [214759] = true, [217105] = true, [237701] = true, [238180] = true, [244073] = true, [244075] = true,
        },
    },

    COWARDICE = {
        label = "Major Cowardice",
        color = "#94A3B8",
        icon  = "/esoui/art/icons/ability_debuff_major_cowardice.dds",
        ids = {
            [111354] = true, [147643] = true, [163065] = true, [177247] = true, [177249] = true, [177251] = true,
            [187899] = true, [192835] = true, [210081] = true, [228087] = true, [228088] = true,
        },
    },

    BRITTLE = {
        label = "Major Brittle",
        color = "#38BDF8",
        icon  = "/esoui/art/icons/ability_debuff_major_brittle.dds",
        ids = {
            [145977] = true, [167681] = true,
        },
    },
}

----------------------------------------------------------------------
-- SYNERGIES (Synergy Priority, Synergy.lua)
-- SYNERGY_ORDER is the DEFAULT priority, top first. Players reorder it in
-- "Tech: Synergy Priority"; their order is saved as these keys, so keys
-- must never be renamed. New synergies can be added anywhere: saved
-- orders get them inserted at their default position.
--
-- key      : internal id (saved)
-- nameId   : ability whose game name is shown (localised by the game)
-- sourceId : the skill that creates the synergy, shown after the name
-- icon     : the synergy's icon file name. When the game offers a synergy
--            whose ID is not listed, Tech recognises it by this icon and
--            remembers the ID (only icons unique to one entry are used).
-- ids      : synergy ability IDs (every rank / variant), the IDs that
--            GetSynergyInfoAtIndex reports and SetSynergyPriorityOverride
--            takes. From UESP / ESO Logs ability data, December 2026.
----------------------------------------------------------------------
Data.SYNERGY_ORDER = {
    "SUPERNOVA",          -- Nova
    "GRAVITY_CRUSH",      -- Solar Prison
    "RUNEBREAK",          -- Fulminating Rune
    "SHACKLE",            -- Dragonknight Standard
    "PURIFY",             -- Cleansing Ritual
    "HARVEST",            -- Healing Seed
    "BLOOD_FUNNEL",       -- Blood Altar
    "BLOOD_FEAST",        -- Overflowing Altar
    "GRAVE_ROBBER",       -- Boneyard
    "RADIATE",            -- Inner Fire
    "SPINAL_SURGE",       -- Bone Shield
    "COMBUSTION",         -- Necrotic Orb
    "HEALING_COMBUSTION", -- Energy Orb
    "BLESSED_SHARDS",     -- Spear Shards
    "HOLY_SHARDS",        -- Luminous Shards
    "CONDUIT",            -- Lightning Splash
    "IGNITE",             -- Dark Talons
    "CHARGED_LIGHTNING",  -- Summon Storm Atronach
    "PURE_AGONY",         -- Agony Totem
    "SOUL_LEECH",         -- Soul Shred
    "SPAWN_BROODLINGS",   -- Trapping Webs
    "BLACK_WIDOW",        -- Shadow Silk
    "ARACHNOPHOBIA",      -- Tangling Webs
    "FEEDING_FRENZY",     -- werewolf
    "DEVOUR",             -- werewolf
    "SANGUINE_BURST",     -- Lady Thorn set
    "HIDDEN_REFRESH",     -- Consuming Darkness (stealth: low by default)
    "ICY_ESCAPE",         -- Frozen Gate (teleport: last, no accidents)
    "PASSAGE",            -- Apocryphal Gate (teleport: last, no accidents)
}

Data.SYNERGIES = {
    SUPERNOVA = {
        nameId = 31540, sourceId = 21752, icon = "ability_templar_nova",
        ids = { [31538] = true, [31540] = true, [31562] = true },
    },
    GRAVITY_CRUSH = {
        nameId = 31603, sourceId = 21755, icon = "ability_templar_solar_prison",
        ids = { [31603] = true, [31604] = true, [34443] = true },
    },
    RUNEBREAK = {
        nameId = 191078, sourceId = 182988, icon = "ability_arcanist_004",
        ids = { [191078] = true },
    },
    SHACKLE = {
        nameId = 32910, sourceId = 28988, icon = "ability_dragonknight_006",
        ids = { [32905] = true, [32910] = true, [98428] = true },
    },
    PURIFY = {
        nameId = 22269, sourceId = 22265, icon = "ability_templar_cleansing_ritual",
        ids = {
            [22269] = true, [26295] = true, [26300] = true, [26305] = true,
            [27247] = true, [27253] = true, [27259] = true,
            [27266] = true, [27273] = true, [27279] = true, -- Ritual of Retribution
            [27285] = true, [27292] = true, [27299] = true, -- Extended Ritual
        },
    },
    HARVEST = {
        nameId = 85572, sourceId = 85578, icon = "ability_warden_007",
        ids = {
            [85572] = true, [85577] = true, [85583] = true, [85843] = true,
            [85848] = true, [92900] = true, [92911] = true, [93813] = true,
            [93817] = true, [93821] = true, [93857] = true, [93863] = true,
            [93869] = true,
        },
    },
    BLOOD_FUNNEL = {
        nameId = 39500, sourceId = 39489, icon = "ability_undaunted_001",
        ids = { [39500] = true },
    },
    BLOOD_FEAST = {
        nameId = 41963, sourceId = 41958, icon = "ability_undaunted_001_a",
        ids = { [41963] = true },
    },
    GRAVE_ROBBER = {
        nameId = 115548, sourceId = 115252, icon = "ability_necromancer_004",
        ids = { [115548] = true, [115572] = true, [115573] = true, [118945] = true, [118946] = true },
    },
    RADIATE = {
        nameId = 41838, sourceId = 39475, icon = "ability_undaunted_002",
        ids = { [41838] = true, [41839] = true },
    },
    SPINAL_SURGE = {
        nameId = 42194, sourceId = 39369, icon = "ability_undaunted_005a",
        ids = { [42194] = true, [42198] = true },
    },
    COMBUSTION = {
        nameId = 39301, sourceId = 39298, icon = "ability_undaunted_004",
        ids = { [39301] = true, [95039] = true, [95040] = true },
    },
    HEALING_COMBUSTION = {
        nameId = 63507, sourceId = 42038, icon = "ability_undaunted_004b",
        ids = { [63507] = true, [95041] = true, [95042] = true },
    },
    BLESSED_SHARDS = {
        nameId = 26832, sourceId = 26188, icon = "ability_templar_sun_strike",
        ids = { [26832] = true, [94973] = true, [94974] = true, [116530] = true },
    },
    HOLY_SHARDS = {
        nameId = 95922, sourceId = 26858, icon = "ability_templar_light_strike",
        ids = {
            [95922] = true, [95925] = true, [95926] = true, [95927] = true,
            [95928] = true, [121626] = true, [217139] = true, [217140] = true,
            [217141] = true, [217142] = true,
        },
    },
    CONDUIT = {
        nameId = 23196, sourceId = 23182, icon = "ability_sorcerer_lightning_splash",
        ids = { [23196] = true },
    },
    IGNITE = {
        nameId = 32974, sourceId = 20245, icon = "ability_dragonknight_010",
        ids = { [32974] = true },
    },
    CHARGED_LIGHTNING = {
        nameId = 48076, sourceId = 23634, icon = "ability_sorcerer_storm_atronach",
        ids = {
            [48076] = true, [102310] = true, [102315] = true, [102317] = true,
            [102319] = true, [102321] = true, [102323] = true, [102325] = true,
            [102327] = true, [102331] = true, [102333] = true, [102335] = true,
        },
    },
    PURE_AGONY = {
        nameId = 118604, sourceId = 118404, icon = "ability_necromancer_010_b",
        ids = { [118604] = true, [118618] = true },
    },
    SOUL_LEECH = {
        nameId = 25170, sourceId = 25091, icon = "ability_nightblade_018",
        ids = {
            [25170] = true, [36156] = true, [36162] = true, [36167] = true,
            [36176] = true, [36183] = true, [36190] = true, [36196] = true,
            [36203] = true, [36210] = true,
        },
    },
    -- The three web synergies share icons in game, so they are matched by
    -- ID only (no icon).
    SPAWN_BROODLINGS = {
        nameId = 39432, sourceId = 39425,
        ids = { [39432] = true, [41999] = true },
    },
    BLACK_WIDOW = {
        nameId = 41994, sourceId = 41990,
        ids = { [41994] = true },
    },
    ARACHNOPHOBIA = {
        nameId = 42020, sourceId = 42012,
        ids = {
            [42020] = true, [42021] = true, [43517] = true, [43518] = true,
            [43524] = true, [43525] = true, [43531] = true, [43532] = true,
        },
    },
    FEEDING_FRENZY = {
        nameId = 58775, icon = "ability_werewolf_005_b",
        ids = { [58775] = true },
    },
    DEVOUR = {
        nameId = 32634, icon = "ability_werewolf_007",
        ids = { [32634] = true, [33208] = true, [40124] = true, [40515] = true, [44051] = true, [105104] = true },
    },
    SANGUINE_BURST = {
        nameId = 141920, icon = "ability_u23_bloodball_chokeonit",
        ids = { [141920] = true, [142305] = true },
    },
    HIDDEN_REFRESH = {
        nameId = 37729, sourceId = 25411, icon = "ability_nightblade_015",
        ids = { [37729] = true, [37732] = true, [62073] = true },
    },
    ICY_ESCAPE = {
        nameId = 88884, sourceId = 86175, icon = "ability_warden_005_b",
        ids = { [88884] = true },
    },
    PASSAGE = {
        nameId = 186220, sourceId = 183542, icon = "ability_arcanist_016_b",
        ids = { [186220] = true, [195204] = true },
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

-- "/esoui/art/icons/ability_debuff_major_breach.dds" -> "ability_debuff_major_breach"
function Data.IconKey(path)
    if not path or path == "" then
        return nil
    end
    return string.lower(path):match("([^/]+)%.dds$")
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
        setByProcId     = {}, -- [id] = set key
        setByBuffId     = {},
        setByCooldownId = {},
        debuffById   = {},  -- [id] = Major debuff key
        debuffByIcon = {},  -- ["ability_debuff_major_breach"] = key (fallback)
        synergyById   = {}, -- [synergyAbilityId] = synergy key
        synergyByIcon = {}, -- [icon file name] = synergy key (unique icons only)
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

    local function AddIds(list, target, key)
        if list then
            for id in pairs(list) do
                target[id] = key
            end
        end
    end

    for key, entry in pairs(Data.SETS) do
        AddIds(entry.procIds, L.setByProcId, key)
        AddIds(entry.buffIds, L.setByBuffId, key)
        AddIds(entry.cooldownIds, L.setByCooldownId, key)
        entry.r, entry.g, entry.b = Data.HexToRGB(entry.color)
    end

    for key, entry in pairs(Data.MAJOR_DEBUFFS) do
        AddIds(entry.ids, L.debuffById, key)
        L.debuffByIcon[Data.IconKey(entry.icon)] = key
        entry.r, entry.g, entry.b = Data.HexToRGB(entry.color)
    end

    -- An icon used by two entries cannot tell them apart: drop it.
    local iconUsers = {}
    for key, entry in pairs(Data.SYNERGIES) do
        AddIds(entry.ids, L.synergyById, key)
        if entry.icon then
            iconUsers[entry.icon] = (iconUsers[entry.icon] or 0) + 1
            L.synergyByIcon[entry.icon] = key
        end
    end
    for icon, count in pairs(iconUsers) do
        if count > 1 then
            L.synergyByIcon[icon] = nil
        end
    end

    return L
end
