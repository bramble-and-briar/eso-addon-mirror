local RMS = RobusMatrixschrank

-- ========================================
-- ROBUS MATRIXSCHRANK
-- AUTHOR: ROBUSTUM
-- VERSION 0.0.3
-- SCHRITT 21.1.3
-- RAID BOSS UND TRASH DATENBANK
-- ========================================

RMS.RaidBossDatabase = {

    [638] = {
        tag = "AA",
        name = "Ätherisches Archiv",
        setups = {
            "Trash",
            "Gewitteratronach",
            "Grundsteinatronach",
            "Varlariel",
            "Die Magierin",
        },
    },

    [639] = {
        tag = "SO",
        name = "Sanctum Ophidia",
        setups = {
            "Trash",
            "Besessener Mantikor",
            "Steinbrecher",
            "Ozara",
            "Die Schlange",
        },
    },

    [636] = {
        tag = "HRC",
        name = "Zitadelle von Hel Ra",
        setups = {
            "Trash",
            "Ra Kotu",
            "Yokeda Rok'dun",
            "Yokeda Kai",
            "Der Krieger",
        },
    },

    [725] = {
        tag = "MOL",
        name = "Schlund von Lorkhaj",
        setups = {
            "Trash",
            "Zhaj'hassa der Vergessene",
            "Zwillinge",
            "Rakkhat",
        },
    },

    [975] = {
        tag = "HOF",
        name = "Hallen der Fertigung",
        setups = {
            "Trash",
            "Abfänger Negatrix",
            "Perfektioniertes Faktotum",
            "Erzaufseher",
            "Reaktor",
            "Montagegeneral",
        },
    },

    [1000] = {
        tag = "AS",
        name = "Anstalt Sanctorium",
        setups = {
            "Trash",
            "Heiliger Olms der Gerechte",
            "Heiliger Felms der Tapfere",
            "Heiliger Llothis der Fromme",
        },
    },

    [1051] = {
        tag = "CR",
        name = "Wolkenruh",
        setups = {
            "Z'Maja",
            "Schatten von Galenwe",
            "Schatten von Siroria",
            "Schatten von Relequen",
        },
    },

    [1121] = {
        tag = "SS",
        name = "Sonnspitz",
        setups = {
            "Trash",
            "Lokkestiiz",
            "Yolnahkriin",
            "Nahviintaas",
        },
    },

    [1196] = {
        tag = "KA",
        name = "Kynes Ägis",
        setups = {
            "Trash",
            "Yandir der Ausweider",
            "Kapitän Vrol",
            "Fürst Falgravn",
        },
    },

    [1263] = {
        tag = "RG",
        name = "Felshain",
        setups = {
            "Trash",
            "Oaxiltso",
            "Flammenheroldin Bahsei",
            "Xalvakka",
            "Sonnt-in-Schlangen",
            "Aschtitan",
        },
    },

    [1344] = {
        tag = "DSR",
        name = "Grauenssegelriff",
        setups = {
            "Trash",
            "Lylanar",
            "Riffwächter",
            "Gezeitengeborene Taleria",
            "Segelreißerin",
            "Bogenbrecher",
        },
    },

    [1427] = {
        tag = "SE",
        name = "Rand des Wahnsinns",
        setups = {
            "Trash",
            "Gewundender Herablasser",
            "Exarchanikerin Yaseyla",
            "Erzzaubermeisterin Twelvane",
            "Ansuul die Quälende",
        },
    },

    [1478] = {
        tag = "LC",
        name = "Lucent Citadel",
        setups = {
            "Trash",
            "Count Ryelaz and Zilyesset",
            "Cavot Agnan",
            "Orphic Shattered Shard",
            "Arcane Knot",
        },
    },

    [1548] = {
        tag = "OC",
        name = "Ossein Cage",
        setups = {
            "Trash",
            "Red Witch Gedna Relvel",
            "Hall of Fleshcraft",
            "Tortured Ranyu",
            "Jynorah and Skorkhif",
            "Blood Drinker Thisa",
            "Overfiend Kazpian",
        },
    },

}

-- ========================================
-- RAID BOSS DATEN ABRUFEN
-- ========================================

function RMS.GetRaidBossData(zoneId)

    if type(zoneId) ~= "number" then
        return nil
    end

    return RMS.RaidBossDatabase[zoneId]

end

-- ========================================
-- STANDARD SETUP NAMEN ABRUFEN
-- ========================================

function RMS.GetRaidDefaultSetupNames(zoneId)

    local raid = RMS.GetRaidBossData(zoneId)
    local names = {}

    if not raid
        or type(raid.setups) ~= "table" then

        return { "Trash" }

    end

    for index, name in ipairs(raid.setups) do

        names[index] = name

    end

    return names

end

-- ========================================
-- STANDARD SETUP ANZAHL
-- ========================================

function RMS.GetRaidDefaultSetupCount(zoneId)

    return #RMS.GetRaidDefaultSetupNames(zoneId)

end

-- ========================================
-- ANZAHL HINTERLEGTER RAIDS
-- ========================================

function RMS.GetRaidBossDatabaseCount()

    local count = 0

    for _ in pairs(RMS.RaidBossDatabase) do

        count = count + 1

    end

    return count

end

-- ========================================
-- DATEIENDE
-- ========================================