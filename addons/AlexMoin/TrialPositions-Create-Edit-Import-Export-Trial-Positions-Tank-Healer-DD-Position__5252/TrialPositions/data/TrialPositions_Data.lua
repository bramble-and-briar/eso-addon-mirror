-- TrialPositions_Data.lua

TrialPositions = TrialPositions or {}
local TP = TrialPositions


TP.author = "@AlexMoin"


TP.ZONE_IDS = {
    HEL_RA_CITADEL = 636,
    MAW_OF_LORKHAJ = 725,
    HALLS_OF_FABRICATION = 975,
    ASYLUM_SANCTORIUM = 1000,
    CLOUDREST = 1051,
    SUNSPIRE = 1121,
    KYNES_AEGIS = 1196,
    ROCKGROVE = 1263,
    DREADSAIL_REEF = 1344,
    SANITYS_EDGE = 1427,
    LUCENT_CITADEL = 1478,
    OSSEIN_CAGE = 1548,
}

TP.MECHANIC_KEYS = {
    HOF_LAST_BOSS = "Last Boss",
    KNOT_HM = "Knot(HM)",
    KNOT_TIGHT_GRIP = "Knot(Tight Grip)",
}

TP.ASSIGNMENT_STRATEGIES = {
    KNOT = "knot",
    HOF_LAST_BOSS = "hof_last_boss",
    ROLE_SLOTS = "role_slots",
}

local function mechanic(key, positions, options)
    local definition = {
        key = key,
        positions = positions,
    }

    if options then
        for optionKey, value in pairs(options) do
            definition[optionKey] = value
        end
    end

    return definition
end


local function roleAssignment(strategy, roleOrder, roleSlots)
    return {
        strategy = strategy,
        roleOrder = roleOrder,
        roleSlots = roleSlots,
    }
end

TP.TRIALS = {


    {
        id = "hel_ra_citadel",
        name = "Hel Ra Citadel",
        zoneId = TP.ZONE_IDS.HEL_RA_CITADEL,
        mechanics = {

            mechanic("2Groups", {
                "Upstairs", "Upstairs", "Upstairs", "Upstairs",
                "Downstairs", "Downstairs", "Downstairs", "Downstairs",
            }),
        },
    },


    {
        id = "maw_of_lorkhaj",
        name = "Maw of Lorkhaj",
        zoneId = TP.ZONE_IDS.MAW_OF_LORKHAJ,
        mechanics = {

            mechanic("2Groups", {
                "Exit", "Exit", "Exit", "Exit",
                "Entrance", "Entrance", "Entrance", "Entrance",
            }),

            mechanic("Runner", {"R.Left", "R.Middle", "R.Right"}),
        },
    },


    {
        id = "halls_of_fabrication",
        name = "Halls of Fabrication",
        zoneId = TP.ZONE_IDS.HALLS_OF_FABRICATION,
        mechanics = {

            mechanic("Portals", {"N", "S", "W", "E"}),

            mechanic("2Groups", {
                "Left", "Left", "Left", "Left",
                "Right", "Right", "Right", "Right",
            }),

            mechanic(TP.MECHANIC_KEYS.HOF_LAST_BOSS, {
                "Orange 1", "Orange 2", "Red 1", "Red 2",
                "N", "N", "W", "W", "E", "E", "S", "S",
            }, {
                displayName = "Execute",
                description = "Orange 1/2 = healers; Red 1/2 = tanks; two DPS per compass direction.",
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS,
                    {"healer", "tank", "dps"},
                    {
                        healer = {1, 2},
                        tank = {3, 4},
                        dps = {5, 6, 7, 8, 9, 10, 11, 12},
                    }
                ),
            }),
        },
    },


    {
        id = "asylum_sanctorium",
        name = "Asylum Sanctorium",
        zoneId = TP.ZONE_IDS.ASYLUM_SANCTORIUM,
        mechanics = {

            mechanic("Positions", {"1", "2", "3", "4", "5", "6", "7", "8"}),

            mechanic("Kite(H-H)", {"Front Kite", "Back Kite"}, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                    {"healer"},
                    {healer = {1, 2}}
                ),
            }),

            mechanic("Kite(H-T)", {"Front Kite", "Back Kite", "Group Healer"}, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                    {"healer", "tank"},
                    {healer = {1, 3}, tank = {2}}
                ),
            }),
        },
    },


    {
        id = "cloudrest",
        name = "Cloudrest",
        zoneId = TP.ZONE_IDS.CLOUDREST,
        mechanics = {

            mechanic("Portals", {"P1", "P1", "P2", "P2"}),

            mechanic("Orbs", {"Orbs"}),
        },
    },


    {
        id = "sunspire",
        name = "Sunspire",
        zoneId = TP.ZONE_IDS.SUNSPIRE,
        mechanics = {

            mechanic("Tombs(D-D-D)", {"T1", "T2", "T3", "Healer"}, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                    {"healer", "dps"},
                    {healer = {4}, dps = {1, 2, 3}}
                ),
            }),

            mechanic("Tombs(H-H-D)", {"T1", "T2", "T3"}, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                    {"healer", "dps"},
                    {healer = {1, 2}, dps = {3}}
                ),
            }),

            mechanic("Tombs(HM)", {"T1A", "T1B", "T2A", "T2B", "T3A", "T3B"}),

            mechanic("Positions(HM)", {
                "Orange 1", "Orange 2", "1", "2", "3", "4", "5", "6", "7", "8",
            }, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                    {"healer", "dps"},
                    {healer = {1, 2}, dps = {3, 4, 5, 6, 7, 8, 9, 10}}
                ),
            }),

            mechanic("Head&Wing(HM)", {
                "Head", "Head", "Head", "Head", "Head",
                "Wing", "Wing", "Wing", "Wing", "Wing",
            }, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                    {"healer", "dps"},
                    {healer = {1, 6}, dps = {2, 3, 4, 5, 7, 8, 9, 10}}
                ),
            }),

            mechanic("Portals", {"P.Left", "P.Middle", "P.Right"}),
        },
    },


    {
        id = "kynes_aegis",
        name = "Kyne's Aegis",
        zoneId = TP.ZONE_IDS.KYNES_AEGIS,
        mechanics = {

            mechanic("Positions", {"1", "2", "3", "4", "5", "6", "7", "8"}),

            mechanic("Boat", {"Boat"}),

            mechanic("Conga", {"1", "2", "3", "4", "5"}),

            mechanic("Stack(HM)", {"1", "1", "2", "2", "3", "3", "4", "4"}),
        },
    },


    {
        id = "rockgrove",
        name = "Rockgrove",
        zoneId = TP.ZONE_IDS.ROCKGROVE,
        mechanics = {

            mechanic("Kite", {"Kite"}),

            mechanic("Portals(HM)", {
                "Group 1", "Group 1", "Group 1",
                "Group 2", "Group 2", "Group 2",
            }, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                    {"dps"},
                    {dps = {1, 2, 3, 4, 5, 6}}
                ),
            }),
        },
    },


    {
        id = "dreadsail_reef",
        name = "Dreadsail Reef",
        zoneId = TP.ZONE_IDS.DREADSAIL_REEF,
        mechanics = {

            mechanic("Interrupts", {"Exit.R & Swap", "Exit.L & Swap", "Entrance.R", "Entrance.L"}),

            mechanic("Interrupts(HM)", {
                "Dome: Exit.R", "Dome: Exit.L", "Dome: Entrance.R", "Dome: Entrance.L",
                "Interrupt: Exit.R", "Interrupt: Exit.L", "Interrupt: Entrance.R", "Interrupt: Entrance.L",
            }, {
                chatSections = {
                    {title = "DOME", first = 1, last = 4, prefix = "Dome: "},
                    {title = "INTERRUPT", first = 5, last = 8, prefix = "Interrupt: "},
                },
            }),

            mechanic("Reefs", {"1+2-5-8", "3-6-9", "4-7-10"}),

            mechanic("Reefs(Backup)", {
                "1+2-5-8", "1+2-5-8", "3-6-9", "3-6-9", "4-7-10", "4-7-10",
            }),

            mechanic("Bridges", {"B1", "B1", "B2", "B2", "B3", "B3"}),
        },
    },


    {
        id = "sanitys_edge",
        name = "Sanity's Edge",
        zoneId = TP.ZONE_IDS.SANITYS_EDGE,
        mechanics = {

            mechanic("Portals", {"P1", "P1", "P1", "P1", "P2", "P2", "P2", "P2"}),

            mechanic("2Groups", {
                "Left", "Left", "Left", "Left",
                "Right", "Right", "Right", "Right",
            }),

            mechanic("Ansuul Portal", {"+Portal", "+Portal", "+Portal"}),
        },
    },


    {
        id = "lucent_citadel",
        name = "Lucent Citadel",
        zoneId = TP.ZONE_IDS.LUCENT_CITADEL,
        mechanics = {

            mechanic("2Groups", {"Dark", "Dark", "Dark", "Dark", "Light", "Light", "Light", "Light"}),

            mechanic("Mirrors", {"N", "S", "E", "W", "NE", "SE", "SW", "NW"}),

            mechanic(TP.MECHANIC_KEYS.KNOT_HM, {
                "1", "2", "3", "4", "5", "6",
                "7", "8", "9", "10", "11", "12",
            }, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.KNOT,
                    {"tank", "healer", "dps"},
                    {
                        tank = {1, 4},
                        healer = {2, 3},
                        dps = {5, 6, 7, 8, 9, 10, 11, 12},
                    }
                ),
            }),

            mechanic(TP.MECHANIC_KEYS.KNOT_TIGHT_GRIP, {
                "1", "2", "3", "4", "5", "6",
            }, {
                legacyKey = "Knot (tight grip)",
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.KNOT,
                    {"tank", "healer", "dps"},
                    {
                        tank = {1, 4},
                        healer = {2, 3},
                        dps = {5, 6},
                    }
                ),
            }),

            mechanic("Xoryn(HM)", {
                "Orange1", "Orange2", "1", "2", "3",
                "4", "5", "6", "7", "8",
            }, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                    {"healer", "dps"},
                    {
                        healer = {1, 2},
                        dps = {3, 4, 5, 6, 7, 8, 9, 10},
                    }
                ),
            }),
        },
    },


    {
        id = "ossein_cage",
        name = "Ossein Cage",
        zoneId = TP.ZONE_IDS.OSSEIN_CAGE,
        mechanics = {

            mechanic("Portal", {"+P", "+P", "+P", "+P", "Healer"}, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                    {"healer", "dps"},
                    {healer = {5}, dps = {1, 2, 3, 4}}
                ),
            }),

            mechanic("2Groups", {
                "Left", "Left", "Left", "Left",
                "Right", "Right", "Right", "Right",
            }),
        },
    },
}

TP.TRIALS_BY_ZONE_ID = {}
TP.TRIALS_BY_ID = {}

for trialIndex, trial in ipairs(TP.TRIALS) do
    assert(type(trial.id) == "string" and trial.id ~= "", "Trial requires a stable id.")
    assert(type(trial.name) == "string" and trial.name ~= "", "Trial requires a display name.")
    assert(type(trial.zoneId) == "number", "Trial " .. trial.id .. " requires a numeric zoneId.")
    assert(not TP.TRIALS_BY_ZONE_ID[trial.zoneId], "Duplicate trial Zone ID: " .. trial.zoneId)
    assert(not TP.TRIALS_BY_ID[trial.id], "Duplicate trial id: " .. trial.id)
    assert(type(trial.mechanics) == "table" and #trial.mechanics > 0,
        "Trial " .. trial.id .. " must define at least one mechanic.")

    trial.index = trialIndex
    trial.mechanicOrder = {}
    trial.mechanicsByKey = {}

    for mechanicIndex, definition in ipairs(trial.mechanics) do
        assert(type(definition.key) == "string" and definition.key ~= "",
            "Mechanic in " .. trial.id .. " requires a key.")
        assert(not trial.mechanicsByKey[definition.key],
            "Duplicate mechanic key " .. definition.key .. " in " .. trial.id .. ".")
        assert(type(definition.positions) == "table" and #definition.positions > 0,
            "Mechanic " .. definition.key .. " in " .. trial.id .. " requires positions.")
        for positionIndex, positionLabel in ipairs(definition.positions) do
            assert(type(positionLabel) == "string" and positionLabel ~= "",
                "Invalid position label at slot " .. positionIndex .. " in " .. definition.key .. ".")
        end

        definition.index = mechanicIndex
        table.insert(trial.mechanicOrder, definition.key)
        trial.mechanicsByKey[definition.key] = definition

        if definition.chatSections then
            local sectionSlots = {}
            for _, section in ipairs(definition.chatSections) do
                assert(type(section.title) == "string" and section.title ~= "",
                    "Chat section in " .. definition.key .. " requires a title.")
                assert(type(section.first) == "number" and type(section.last) == "number"
                    and section.first >= 1 and section.last >= section.first
                    and section.last <= #definition.positions
                    and section.first % 1 == 0 and section.last % 1 == 0,
                    "Invalid chat section range in " .. definition.key .. ".")
                assert(type(section.prefix) == "string" and section.prefix ~= "",
                    "Chat section in " .. definition.key .. " requires a display prefix.")
                for slotIndex = section.first, section.last do
                    assert(not sectionSlots[slotIndex],
                        "Overlapping chat sections in " .. definition.key .. ".")
                    assert(string.sub(definition.positions[slotIndex], 1, #section.prefix) == section.prefix,
                        "Position label does not match chat section prefix in " .. definition.key .. ".")
                    sectionSlots[slotIndex] = true
                end
            end
        end

        if definition.assignment then
            local assignment = definition.assignment
            assert(assignment.strategy == TP.ASSIGNMENT_STRATEGIES.KNOT
                or assignment.strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS
                or assignment.strategy == TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                "Unknown assignment strategy for " .. definition.key .. ".")

            assert(type(assignment.roleOrder) == "table" and #assignment.roleOrder > 0,
                "Role assignment for " .. definition.key .. " requires roleOrder.")
            assert(type(assignment.roleSlots) == "table",
                "Role assignment for " .. definition.key .. " requires roleSlots.")

            local coveredSlots = {}
            local orderedRoles = {}
            for _, roleName in ipairs(assignment.roleOrder) do
                assert(not orderedRoles[roleName],
                    "Duplicate role in roleOrder for " .. definition.key .. ".")
                orderedRoles[roleName] = true

                local slots = assignment.roleSlots[roleName]
                assert(type(slots) == "table" and #slots > 0,
                    "Missing role slots for " .. roleName .. " in " .. definition.key .. ".")
                for _, slotIndex in ipairs(slots) do
                    assert(type(slotIndex) == "number" and slotIndex >= 1
                        and slotIndex <= #definition.positions and slotIndex % 1 == 0,
                        "Invalid role slot in " .. definition.key .. ".")
                    assert(not coveredSlots[slotIndex],
                        "Overlapping role slots in " .. definition.key .. ".")
                    coveredSlots[slotIndex] = roleName
                end
            end
            for roleName in pairs(assignment.roleSlots) do
                assert(orderedRoles[roleName],
                    "Role slots for " .. roleName .. " are missing from roleOrder in " .. definition.key .. ".")
            end
            for slotIndex = 1, #definition.positions do
                assert(coveredSlots[slotIndex],
                    "Unassigned role slot " .. slotIndex .. " in " .. definition.key .. ".")
            end
        end

    end

    TP.TRIALS_BY_ZONE_ID[trial.zoneId] = trial
    TP.TRIALS_BY_ID[trial.id] = trial
end

function TP.GetTrialData(zoneId)
    return TP.TRIALS_BY_ZONE_ID[tonumber(zoneId)]
end

function TP.GetTrialById(trialId)
    return TP.TRIALS_BY_ID[trialId]
end

function TP.GetMechanicDefinition(zoneId, mechanicKey)
    local trial = TP.GetTrialData(zoneId)
    return trial and trial.mechanicsByKey[mechanicKey] or nil
end

function TP.GetMechanicPositions(zoneId, mechanicKey)
    local definition = TP.GetMechanicDefinition(zoneId, mechanicKey)
    return definition and definition.positions or nil
end

function TP.GetMechanicOrder(zoneId)
    local trial = TP.GetTrialData(zoneId)
    return trial and trial.mechanicOrder or nil
end

function TP.GetMechanicAssignment(zoneId, mechanicKey)
    local definition = TP.GetMechanicDefinition(zoneId, mechanicKey)
    return definition and definition.assignment or nil
end

function TP.GetMechanicAssignmentStrategy(zoneId, mechanicKey)
    local assignment = TP.GetMechanicAssignment(zoneId, mechanicKey)
    return assignment and assignment.strategy or nil
end

function TP.IsSupportedTrialZone(zoneId)
    return TP.GetTrialData(zoneId) ~= nil
end
