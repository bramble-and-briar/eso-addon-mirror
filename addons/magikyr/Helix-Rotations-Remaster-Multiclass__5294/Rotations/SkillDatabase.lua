-- SkillDatabase.lua
-- Sprachunabhängige Ability-, Gruppen- & Metadaten-Datenbank 
-- Rein ID-basiert ohne Namens-Fallbacks.

Rotations = Rotations or {}
Rotations.SkillDB = Rotations.SkillDB or {}
local HelixSkillDB = Rotations.SkillDB

-- Reine Proc-IDs (nicht als eigene slottbare Fähigkeit tracken)
HelixSkillDB.ProcIds = {
    [61930]  = true, -- Merciless Resolve Proc
    [114716] = true, -- Crystal Shards Proc
}

-- Zentrale Buff-IDs für Ressourcen-/Stapelmechaniken
HelixSkillDB.SpecialBuffIds = {
    crux = { 184220 }, -- Arkanist Krux / Crux
}

-- Set-/Item-Referenzen (z. B. Eichenseelenring)
HelixSkillDB.ItemSets = {
    oakensoul = {
        setIds        = { 654 }, -- Eichenseelenring
        fallbackNames = { "eichenseelenring", "eichenseelen", "oakensoul" },
    },
}

-- Zentrale Gruppen (verifizierte Basis- & Morph-IDs aus ESO)
HelixSkillDB.Groups = {
    -- ---- Nachtklinge / Fokus ----
    merciless_resolve = {
        ids              = { 61902, 61919, 61927 }, -- Grimmiger Fokus, Gnadenlose Entschlossenheit, Unermüdlicher Fokus
        buffIds          = { 61905, 61920, 61928, 122585, 122586, 122587 },
        procDisplayId    = 61930,
        family           = "family:focus",
        stackRole        = "focus",
        type             = "PROC",
        priority         = 1,
        defaultStackMode = "AT_LEAST",
        dropHp           = 0.25,
    },



    -- ---- Zauberer / Kristallsplitter ----
    crystal_shards = {
        ids              = { 43714, 46324, 46331 }, -- Kristallscherbe, Kristallfragmente, Kristallexplosion
        buffIds          = { 46327 },
        procDisplayId    = 114716,
        family           = "family:crystal_shards",
        type             = "SPAM",
        defaultSpamOrder = 3,
    },

    -- ---- Zauberer / Gebundene Waffen ----
    bound_armaments = {
        ids              = { 24158, 24163, 24165 }, -- Gebundene Rüstung, Gebundene Ägis, Gebundene Wehr
        buffIds          = { 24158, 24163, 24165, 203447 },
        stackRole        = "boundArmaments",
        defaultStackMode = "AT_LEAST",
    },

    -- ---- Drachenritter / Geschmolzene Peitsche ----
    molten_whip = {
        ids              = { 23806, 20805, 20816 }, -- Lavapeitsche, Geschmolzene Peitsche, Flammenpeitsche
        buffIds          = { 122658 }, -- Brodelnde Wut / Seething Fury
        family           = "family:molten_whip",
        type             = "SPAM",
        defaultSpamOrder = 5,
        priority         = 55,
        stackRole        = "whip",
    },
    -- ---- Drachenritter (ergänzt) ----
    dk_engulfing_flames   = { ids = { 20917, 20930, 31874 }, type = "DOT", defaultDotOrder = 5 }, -- Feuriger Odem, Einhüllende Flammen, Giftiger Odem
    dk_molten_weapons     = { ids = { 20319, 20323, 20328 }, type = "DOT", duration = 60, defaultDotOrder = 34 }, -- Geschmolzene Waffen & Morphs

    -- ---- Drachenritter / Krallen ----
    dk_talons = {
        ids       = { 20245, 20251, 20252 }, -- Dunkle Krallen, Würgende Krallen, Brennende Krallen
        type      = "DOT",
        priority  = 35,
        stackRole = "talons",
    },

    -- ---- Drachenritter / Steinriese ----
    stone_giant = {
        ids       = { 31816, 133027, 134340 }, -- Magmafaust, Steinriese, Steinfäuste
        buffIds   = { 31816, 133027, 134340 },
        debuffIds = { 134336 }, -- Taumeln / Stagger
        type      = "SPAM",
        priority  = 50,
        stackRole = "stoneGiant",
    },

    -- ---- Arkanist / Krux-Verbraucher ----
    crux_spender = {
        ids       = { 185805, 183122, 186366, 185817, 185823, 186189, 186193, 186200 },
        stackRole = "cruxSpender",
    },

    -- ---- Kriegergilde / Falle ----
    barbed_trap = {
        ids             = { 35750, 40382, 40372 }, -- Bestienfalle, Stachelige Falle, Leichte Bestienfalle
        family          = "family:beast_trap",
        type            = "DOT",
        priority        = 1,
        duration        = 16,
        dropHp          = 0.05,
        defaultDotOrder = 19,
        weaponPrio      = true,
    },

    -- ---- Zusätzliche Klassen- & Gilden-IDs ----
    nb_twisting_path     = { ids = { 33195, 36049, 36028 }, type = "DOT",  dropHp = 0.05, defaultDotOrder = 10 },
    nb_dark_shade        = { ids = { 33211, 35434, 35441 }, type = "DOT",  dropHp = 0.05, defaultDotOrder = 18 },
    nb_debilitate        = { ids = { 33326, 36957, 36943 }, type = "DOT",  dropHp = 0.25, defaultDotOrder = 25 },
    nb_siphoning_attacks = { ids = { 33319, 36935, 36908 }, type = "IGNORE", priority = 95 }, -- Auslaugende Schläge & Morphs (rein passiver Leisten-Effekt)
    nb_shadow_cloak      = { ids = { 25375, 25377 }, type = "IGNORE", priority = 95 }, -- Schattenmantel, Dunkler Mantel (Utility/Stealth/Heal)
    nb_shadowy_disguise  = { ids = { 25380 }, buffIds = { 234617 }, type = "DOT", duration = 15, defaultDotOrder = 12 }, -- Schattenkleid (Aus Schatten geboren: +15% NSC-Schaden für 15s)
    nb_piercing_mark     = { ids = { 33357, 36967, 36968 }, type = "DOT", duration = 20, dropHp = 0.05, defaultDotOrder = 29 }, -- Mal des Schnitters, Durchdringende Markierung
    nb_concealed_weapon  = { ids = { 25255, 25260, 25267 }, type = "SPAM", dropHp = 0.25, defaultSpamOrder = 1 },
    nb_swallow_soul      = { ids = { 33291, 34838, 34835 }, type = "SPAM", dropHp = 0.25, defaultSpamOrder = 2 },

    sorc_daedric_prey      = { ids = { 24326, 24328, 24330 }, type = "DOT", defaultDotOrder = 11 },
    sorc_volatile_familiar = { ids = { 23304, 77182, 23316 }, type = "DOT", duration = 10, defaultDotOrder = 26 },

    
    dk_flames_of_oblivion = { ids = { 20546, 35823, 32853 }, type = "DOT", defaultDotOrder = 6 },
    dk_burning_embers     = { ids = { 20657, 20668, 20660 }, type = "DOT", defaultDotOrder = 7 },
    dk_eruption           = { ids = { 20697, 32710, 34534 }, type = "DOT", defaultDotOrder = 23 },

    templar_solar_barrage     = { ids = { 21726, 22095, 21732 }, type = "DOT",  dropHp = 0.20, defaultDotOrder = 8 },
    templar_blazing_spear     = { ids = { 26188, 26869, 26858 }, type = "DOT",  dropHp = 0.05, defaultDotOrder = 9 },
    templar_ritual            = { ids = { 22259, 22262, 22265 }, type = "DOT",  dropHp = 0.05, defaultDotOrder = 29 },
    templar_channeled_focus   = { ids = { 22234, 22240, 22237 }, type = "DOT", duration = 20, dropHp = 0.05, defaultDotOrder = 31 },
    templar_purifying_light   = { ids = { 21761, 21765, 21763 }, type = "DOT",  dropHp = 0.05, defaultDotOrder = 33 },
    templar_puncturing_sweeps = { ids = { 26114, 26797, 26792 }, type = "SPAM", dropHp = 0.25, defaultSpamOrder = 4 },

    warden_deep_fissure      = { ids = { 85982, 86009, 86015 }, type = "DOT", defaultDotOrder = 14 },
    warden_winters_revenge   = { ids = { 86161, 86169, 86165 }, type = "DOT", defaultDotOrder = 15 },
    warden_fetcher_infection = { ids = { 86019, 86027, 86031 }, type = "DOT", defaultDotOrder = 27 },
    warden_blue_betty        = { ids = { 86050, 86054, 86058 }, type = "DOT", duration = 25, defaultDotOrder = 32 },

    necro_flame_skull       = {
        ids              = { 114108, 117624, 117637, 123699, 123704, 123718 }, -- Flammenschädel, Giftschädel, Querschläger-Schädel
        buffIds          = { 117625 },                                         -- Zähler-Buff fürs 3. Wirken
        family           = "family:necro_skull",
        type             = "SPAM",
        priority         = 52,
        defaultSpamOrder = 4,
    },
    necro_blastbones        = { ids = { 114860, 117749, 117690, 123683, 123685, 123690 }, type = "DOT", duration = 5, defaultDotOrder = 13 },
    necro_avid_boneyard     = { ids = { 115254, 117809, 117850 }, type = "DOT", defaultDotOrder = 17 },
    necro_skeletal_mage     = { ids = { 114317, 118680, 118726 }, type = "DOT", defaultDotOrder = 21 },
    necro_detonating_siphon = { ids = { 115924, 118763, 118008 }, type = "DOT", defaultDotOrder = 22 },

    arc_inspired_scholarship = { ids = { 185839, 185842, 185845 }, type = "DOT",  defaultDotOrder = 12 },
    arc_fulminating_rune     = { ids = { 182988, 186477, 186481 }, type = "DOT",  defaultDotOrder = 15 },
    arc_runeblades           = { ids = { 182977, 188780, 188787 }, type = "SPAM", defaultSpamOrder = 4 },

    guild_mystic_orb       = { ids = { 39298, 42028, 42038 },  type = "DOT",  dropHp = 0.10, defaultDotOrder = 16 },
    guild_channeled_accel  = { ids = { 103706, 103710 },       type = "DOT",  duration = 34.7, dropHp = 0.05, defaultDotOrder = 20 },
    guild_scalding_rune    = { ids = { 31632, 40470, 40465 },  type = "DOT",  duration = 12, defaultDotOrder = 24 },
    guild_degeneration     = { ids = { 28567, 40457, 40452 },  type = "DOT",  dropHp = 0.25, defaultDotOrder = 28 },
    guild_elemental_weapon = { ids = { 103571, 103652 },       type = "SPAM", defaultSpamOrder = 6 },
    -- ---- Zerstörungsstab ----
    unstable_wall = {
        ids             = { 39053, 39052, 39067, 39073 }, -- Instabile Feuer-, Elementare, Frost-, Sturmwand
        family          = "family:unstable_wall",
        type            = "DOT",
        priority        = 3,
        duration        = 14,
        dropHp          = 0.05,
        defaultDotOrder = 3,
        weapon          = true,
        weaponRole      = "GROUND_AOE",
    },
    wall_of_elements = {
        ids        = { 28858, 28807, 28849, 28854, 39011, 39012, 39028, 39018 }, -- Elementare Wand & Blockaden
        family     = "family:wall_of_elements",
        type       = "DOT",
        priority   = 3,
        duration   = 15,
        weapon     = true,
        weaponRole = "GROUND_AOE",
    },
    destructive_touch = {
        ids        = { 29091, 29073, 29078, 29089, 38984, 38985, 38989, 38993, 38937, 38944, 38970, 38978 },
        type       = "DOT",
        priority   = 4,
        duration   = 20,
        weapon     = true,
        weaponRole = "DOT",
    },
    elemental_drain = {
        ids        = { 29173, 39089, 39095 },
        type       = "DOT",
        priority   = 4,
        duration   = 30,
        weapon     = true,
        weaponRole = "DOT",
    },
    force_shock = {
        ids              = { 46340, 46356, 46348 }, -- Kraftschlag, Kraftimpuls, Zermalmender Schlag
        type             = "SPAM",
        priority         = 48,
        weapon           = true,
        weaponRole       = "SPAM",
        defaultSpamOrder = 7,
    },

    -- ---- Zweihänder ----
    two_handed_aoe = {
        ids        = { 28269, 38788, 38778 }, -- Kritisches Stürmen, Ansturm, Kritisches Preschen
        type       = "DOT",
        priority   = 2,
        duration   = 15,
        weapon     = true,
        weaponRole = "2H_AOE",
    },
    cleave_carve = {
        ids        = { 20919, 38754, 38745 }, -- Trennen, Schläger, Schnitzen
        type       = "DOT",
        priority   = 4,
        duration   = 10,
        weapon     = true,
        weaponRole = "DOT",
    },
    momentum = {
        ids        = { 28297, 38794, 38802 }, -- Momentum, Gerichtetes Momentum, Ruhendes Momentum
        type       = "DOT",
        priority   = 4,
        duration   = 20,
        weapon     = true,
        weaponRole = "DOT",
    },
    reverse_slash = {
        ids        = { 28302, 38819, 38823 }, -- Umkehrschnitt, Henker, Umkehrschlag
        type       = "EXEC",
        priority   = 15,
        execute    = true,
        weapon     = true,
        weaponRole = "EXEC",
    },
    uppercut = {
        ids        = { 28279, 38807, 38814 }, -- Aufwärtsschnitt, Vernichtender Schlag, Verwirrender Schwung
        type       = "SPAM",
        priority   = 48,
        weapon     = true,
        weaponRole = "SPAM",
    },

    -- ---- Bogen ----
    endless_hail = {
        ids        = { 38689 }, -- Endloser Hagel
        family     = "family:volley",
        type       = "DOT",
        priority   = 3,
        duration   = 14,
        weapon     = true,
        weaponRole = "GROUND_AOE",
    },
    volley = {
        ids        = { 28876, 38695 }, -- Pfeilsalve, Pfeilhagel
        family     = "family:volley",
        type       = "DOT",
        priority   = 3,
        duration   = 10,
        weapon     = true,
        weaponRole = "GROUND_AOE",
    },
    poison_arrow = {
        ids        = { 28869, 38645, 38660 }, -- Giftpfeil, Giftschuss, Giftinjektion
        type       = "DOT",
        priority   = 4,
        duration   = 20,
        weapon     = true,
        weaponRole = "DOT",
    },
    snipe = {
        ids        = { 28882, 38685, 38687 }, -- Präzisionsschuss, Tödlicher Pfeil, Gezielter Schuss
        type       = "SPAM",
        priority   = 48,
        weapon     = true,
        weaponRole = "SPAM",
    },
    arrow_spray = {
        ids        = { 31271, 38701, 38705 }, -- Pfeilfächer, Säurefächer, Bombarde
        type       = "SPAM",
        priority   = 48,
        weapon     = true,
        weaponRole = "SPAM",
    },

    -- ---- Zweiwaffen ----
    blade_cloak = {
        ids        = { 28613, 38901, 38906 }, -- Klingenmantel, Flinkmantel, Todesmantel
        family     = "family:blade_cloak",
        type       = "DOT",
        priority   = 3,
        duration   = 20,
        weapon     = true,
        weaponRole = "GROUND_AOE",
    },
    twin_slashes = {
        ids        = { 28379, 38839, 38845 }, -- Doppelschnitte, Trennschnitte, Blutwahn
        type       = "DOT",
        priority   = 4,
        duration   = 20,
        weapon     = true,
        weaponRole = "DOT",
    },
    whirlwind = {
        ids        = { 28591, 38861, 38891 }, -- Wirbelwind, Stahltornado, Wirbelnde Klingen
        type       = "SPAM",
        priority   = 48,
        weapon     = true,
        weaponRole = "SPAM",
    },
    flurry = {
        ids        = { 28607, 38846, 38857 }, -- Unruhe, Blutdurst, Schnelle Stöße
        type       = "SPAM",
        priority   = 48,
        weapon     = true,
        weaponRole = "SPAM",
    },
    hidden_blade = {
        ids        = { 21157, 38910, 38914 }, -- Verborgene Klinge, Fliegende Klinge, Verhüllte Dolche
        type       = "SPAM",
        priority   = 48,
        weapon     = true,
        weaponRole = "SPAM",
    },

    -- ---- Klassen-Executes ----
    radiant_oppression = {
        ids       = { 63029, 63046, 63044 },
        type      = "EXEC",
        priority  = 40,
        execute   = true,
        isChannel = true,
    },
    impale = {
        ids      = { 33386, 34843, 34851 },
        type     = "EXEC",
        priority = 40,
        execute  = true,
    },

    -- ---- Heilung & Ausnahmen ----
    vigor = {
        ids      = { 61503, 61505, 61507 }, -- Elan, Widerhallender Elan, Auflösender Elan
        type     = "HEALING",
        priority = 5,
    },
    bitter_harvest = {
        ids        = { 115238, 118623, 118639 }, -- Bittere Ernte & Morphs (situativer Leichen-Verbraucher)
        type       = "IGNORE",
        priority   = 95,
        noAutoHeal = true,
    },


    -- ---- Schriftlehre / Bannerträger (Toggle-Aura: einmalig aktivieren, solange aus) ----
    scribing_banner_bearer = {
        ids        = { 217699, 217700, 217701, 217702, 217703, 217704, 217705 }, -- Alle Banner-Varianten
        craftedIds = { 12 },                                                     -- Schriftlehre-ID 12 (Bannerträger-Grimoire)
        family     = "family:scribing_banner",
        type       = "DOT",
        priority   = 2,
        duration   = 300,
    },


    -- ---- Vampir ----
    vampire_toggle = {
        ids      = { 33308, 34721, 34727 }, -- Blutraserei, Siedende Raserei, Gesättigter Zorn
        type     = "IGNORE",
        priority = 95,
        vampire  = "TOGGLE",
    },
    vampire_utility = {
        ids      = { 32986, 38963, 38965, 33316, 38972, 38975 }, -- Nebelgestalt & Hypnotisieren + Morphs
        type     = "IGNORE",
        priority = 95,
        vampire  = "UTILITY",
    },
    vampire_spam = {
        ids      = { 32893, 38949, 38956 }, -- Ausweiden, Blut für Blut, Arterielles Platzen
        type     = "SPAM",
        priority = 50,
        vampire  = "SPAM",
    },
    vampire_drain = {
        ids      = { 32850, 38945, 38947 }, -- Vampirisches Entziehen, Entkräftendes Entziehen, Berauschendes Entziehen
        type     = "DOT",
        priority = 28,
        vampire  = "DRAIN",
    },

    -- ---- Werwolf ----
    ww_pounce = {
        ids              = { 32633, 39104, 39105 }, -- Anspringen, Wildes Anspringen, Brutales Anspringen
        family           = "family:ww_pounce",
        type             = "DOT",
        priority         = 3,
        duration         = 9,
        werewolf         = true,
    },
    ww_bloodthirst = {
        ids      = { 137164, 137184 }, -- Wildes Blutbad, Brutales Blutbad (Anspringen-Folgeangriff)
        family   = "family:ww_pounce",
        type     = "DOT",
        priority = 3,
        duration = 9,
        werewolf = true,
    },


    ww_claws = {
        ids      = { 58850, 58855, 58864 }, -- Zerfleischende Krallen, Krallenwut
        type     = "DOT",
        priority = 4,
        duration = 10,
        werewolf = true,
    },
    ww_roar = {
        ids              = { 32635, 39113, 39114 }, -- Brüllen, Bösartiges Brüllen, Taubmachendes Brüllen
        type             = "DOT",
        priority         = 10,
        durationOverride = 20,
        werewolf         = true,
    },
    ww_gnash = {
        ids      = { 58405, 58742, 58798 }, -- Knirschen, Beißen und Reißen, Blutiges Knirschen
        type     = "SPAM",
        priority = 50,
        werewolf = true,
    },
    ww_hircine = {
        ids      = { 58310, 58317, 58325 }, -- Hircines Belohnung, Hircines Zorn, Hircines Tapferkeit
        type     = "IGNORE",
        priority = 90,
        duration = 20,
        werewolf = true,
    },
    ww_carnage = {
        ids      = { 137185, 137257 }, -- Gemetzel-Folgeangriff
        type     = "EXEC",
        priority = 10,
        execute  = true,
        werewolf = true,
    },
    ww_howl = {
        ids      = { 58096, 58879, 58885 }, -- Durchdringendes Heulen & Morphs
        type     = "SPAM",
        priority = 50,
        werewolf = true,
    },
}

-- Laufzeit-Indizes (einmalig aufgebaut, O(1)-Zugriff)
HelixSkillDB.Index = {
    byAbilityId  = {},
    byBuffId     = {},
    byCraftedId  = {},
    byStackRole  = {},
    byWeaponRole = {},
}

function HelixSkillDB.BuildIndexes()
    local idx = {
        byAbilityId  = {},
        byBuffId     = {},
        byCraftedId  = {},
        byStackRole  = {},
        byWeaponRole = {},
    }

    for groupKey, grp in pairs(HelixSkillDB.Groups) do
        grp.key = groupKey
        if grp.stackRole then
            idx.byStackRole[grp.stackRole] = idx.byStackRole[grp.stackRole] or {}
            table.insert(idx.byStackRole[grp.stackRole], grp)
        end
        if grp.weaponRole then
            idx.byWeaponRole[grp.weaponRole] = idx.byWeaponRole[grp.weaponRole] or {}
            table.insert(idx.byWeaponRole[grp.weaponRole], grp)
        end
        for _, id in ipairs(grp.ids or {}) do
            idx.byAbilityId[id] = grp
        end
        for _, cid in ipairs(grp.craftedIds or {}) do
            idx.byCraftedId[cid] = grp
        end
        for _, bid in ipairs(grp.buffIds or {}) do
            idx.byBuffId[bid] = grp
        end
    end

    HelixSkillDB.Index = idx
end

function HelixSkillDB.GetByAbilityId(abilityId, craftedId)
    local idx = HelixSkillDB.Index
    if abilityId and idx.byAbilityId[abilityId] then
        return idx.byAbilityId[abilityId]
    end
    if craftedId and idx.byCraftedId[craftedId] then
        return idx.byCraftedId[craftedId]
    end
    return nil
end

function HelixSkillDB.ResolveGroup(abilityId, lowerName, craftedId)
    return HelixSkillDB.GetByAbilityId(abilityId, craftedId)
end

function HelixSkillDB.HasRole(abilityId, roleName, lowerName, craftedId)
    local grp = HelixSkillDB.GetByAbilityId(abilityId, craftedId)
    if grp then
        return grp.stackRole == roleName
    end
    return false
end

function HelixSkillDB.ExportLegacyTables()
    Rotations = Rotations or {}
    local dotEntries, spamEntries = {}, {}
    local durations, dropHp = {}, {}

    for _, grp in pairs(HelixSkillDB.Groups) do
        local primaryId = grp.ids and grp.ids[1] or nil
        if primaryId then
            if grp.defaultDotOrder then
                table.insert(dotEntries, { order = grp.defaultDotOrder, id = primaryId })
            end
            if grp.defaultSpamOrder then
                table.insert(spamEntries, { order = grp.defaultSpamOrder, id = primaryId })
            end
        end
        local effectiveDur = (type(grp.durationOverride) == "number" and grp.durationOverride > 0)
            and grp.durationOverride
            or grp.duration

        for _, id in ipairs(grp.ids or {}) do
            if type(effectiveDur) == "number" and effectiveDur > 0 then
                durations[id] = effectiveDur
            end
            if type(grp.dropHp) == "number" and grp.dropHp > 0 then
                dropHp[id] = grp.dropHp
            end
        end
        if grp.procDisplayId and type(grp.dropHp) == "number" and grp.dropHp > 0 then
            dropHp[grp.procDisplayId] = grp.dropHp
        end
    end

    table.sort(dotEntries, function(a, b) return a.order < b.order end)
    table.sort(spamEntries, function(a, b) return a.order < b.order end)

    Rotations.Dots = {}
    for _, e in ipairs(dotEntries) do
        table.insert(Rotations.Dots, e.id)
    end
    Rotations.Spammables = {}
    for _, e in ipairs(spamEntries) do
        table.insert(Rotations.Spammables, e.id)
    end
    Rotations.AdditionalSkillDurations = durations
    Rotations.SkillsToDropAtHpPercent = dropHp
end

HelixSkillDB.BuildIndexes()
HelixSkillDB.ExportLegacyTables()

