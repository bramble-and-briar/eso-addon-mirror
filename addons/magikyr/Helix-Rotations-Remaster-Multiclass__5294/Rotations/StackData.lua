-- StackData.lua
-- Zentrale Tabelle für Skill-Stack-Regeln
-- Wird VOR Rotations.lua geladen. Overrides & neue Regeln lassen sich ingame
-- unter /hr -> "StackData.lua: Overrides & Export (Sync)" anlegen und
-- aus den SavedVariables gezielt hierher übernehmen.


Rotations = Rotations or {}
local Rotations = Rotations
Rotations.StackDB = Rotations.StackDB or {}
local HelixStackDB = Rotations.StackDB

HelixStackDB.Rules = {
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

    -- ---- Werwolf: Wildes & Brutales Blutbad (auf 3 Stacks hochziehen) ----
    [137185] = {
        name = "wildes Blutbad",
        threshold = 3,
        operator = "<",
        target = "reticleover",
        kind = "BUFF",
        only = false,
        procPriority = 2,
        refreshLead = 2.5,
        skillIds = { 137164, 137185 },
        matchNames = { "wildes blutbad", "feral carnage" },
        note = "Wildes Blutbad (Debuff 137185) bis 3 Stacks auf dem Ziel aufbauen",
    },
    [137257] = {
        name = "brutales Blutbad",
        threshold = 3,
        operator = "<",
        target = "reticleover",
        kind = "BUFF",
        only = false,
        procPriority = 2,
        refreshLead = 2.5,
        skillIds = { 137184, 137257 },
        matchNames = { "brutales blutbad", "brutal carnage" },
        note = "Brutales Blutbad (Debuff 137257) bis 3 Stacks auf dem Ziel aufbauen",
    },


}


