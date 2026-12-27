-- StackData.lua
-- Zentrale Tabelle für Skill-Stack-Regeln (Helix Rotations v2.6.5)
-- Wird VOR Rotations.lua geladen. Overrides & neue Regeln lassen sich ingame
-- unter /hr -> "StackData.lua: Overrides & Export (Sync)" anlegen und per
-- Sync_StackData.bat gezielt hierher übernehmen.

HelixStackDB = HelixStackDB or {}

HelixStackDB.Rules = {
    -- ---- Nachtklinge: Fokus-Reihe (alle 3 Morphs mit eigener Buff-ID) ----
     -- ---- Nachtklinge: Fokus-Reihe (alle 3 Morphs mit eigener Buff-ID) ----
    [122585] = {
        name = "Grimmiger Fokus",
        threshold = 4,
        operator = ">=",
        target = "player",
        kind = "BUFF",
        only = true,
        skillIds = { 61902 },
        matchNames = {},
        note = "Spektraler Pfeil ab 4 Stacks",
    },
    [122586] = {
        name = "Gnadenlose Entschlossenheit",
        threshold = 4,
        operator = ">=",
        target = "player",
        kind = "BUFF",
        only = true,
        skillIds = { 61919 },
        matchNames = {},
        note = "Spektraler Pfeil ab 4 Stacks",
    },
    [122587] = {
        name = "Unermüdlicher Fokus",
        threshold = 4,
        operator = ">=",
        target = "player",
        kind = "BUFF",
        only = true,
        skillIds = { 61927 },
        matchNames = {},
        note = "Spektraler Pfeil ab 4 Stacks",
    },

    -- ---- Zauberer: Gebundene Waffen (Gebundene Rüstung / Ägis / Wehr) ----
    [203447] = {
        name = "Gebundene Wehr",
        threshold = 4,
        operator = ">=",
        target = "player",
        kind = "BUFF",
        only = false,
        skillIds = { 24158, 24163, 24165 },
        matchNames = {},
        note = "Dolche ab 4 Stacks abfeuern",
    },

    -- ---- Drachenritter: Geschmolzene Peitsche (Brodelnde Wut) ----
    [122658] = {
        name = "Brodelnde Wut",
        threshold = 3,
        operator = ">=",
        target = "player",
        kind = "BUFF",
        only = true,
        skillIds = { 23806, 20805, 20816 },
        matchNames = {},
        note = "Peitsche erst bei 3 Stacks nutzen",
    },

    -- ---- Drachenritter: Steinriese (Taumeln auf dem Ziel) ----
    [134336] = {
        name = "Taumeln (Steinriese)",
        threshold = 3,
        operator = "<",
        target = "reticleover",
        kind = "BUFF",
        only = false,
        skillIds = { 31816, 133027, 134340 },
        matchNames = {},
        note = "Steinriese wirken, solange Ziel unter 3 Taumeln-Stacks liegt",
    },

    -- ---- Nekromant: Flammenschädel / Giftschädel / Querschläger (3. Wirken) ----
    [117625] = {
        name = "Giftschädel (3. Wirken)",
        threshold = 3,
        operator = ">=",
        target = "player",
        kind = "BUFF",
        only = false,
        procPriority = 15,
        skillIds = { 114108, 117624, 117637, 123699, 123704, 123718 },
        matchNames = {},
        note = "3. Wirken (+50% Schaden + Leichnam) ab 3 Stacks priorisieren, bei 0-2 Stacks normaler Füller",
    },
}

