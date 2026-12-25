-- TrialPositions_Data.lua
-- Canonical trial and mechanic definitions.
--
-- Add new trials to TP.TRIALS and new mechanics to the trial's ordered
-- "mechanics" array. The runtime lookup tables are generated below, so trial
-- order, mechanic order and position data each have one source of truth.

TrialPositions = TrialPositions or {}
local TP = TrialPositions

-- TP.VERSION is the shared runtime release identity declared in TrialPositions.lua.
TP.author = "@AlexMoin"

-- Stable ESO Zone IDs. These are not zone indexes returned by GetUnitZoneIndex.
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

-- The HoF key remains stable for SavedVariables compatibility; its displayed
-- mechanic name is supplied separately as "Execute" below.
TP.MECHANIC_KEYS = {
    HOF_LAST_BOSS = "Last Boss",
    KNOT_HM = "Knot(HM)",
    KNOT_TIGHT_GRIP = "Knot(Tight Grip)",
}

-- Role names are deliberately independent of ESO's numeric LFG role constants.
-- Core.lua maps "tank", "healer" and "dps" to the current ESO constants.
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

-- Role slot numbers are 1-based indexes into the mechanic's positions array.
local function roleAssignment(strategy, roleOrder, roleSlots)
    return {
        strategy = strategy,
        roleOrder = roleOrder,
        roleSlots = roleSlots,
    }
end

-- This is the only hand-maintained trial catalog.
-- Mechanics are arrays so their display order is explicit and cannot drift
-- away from a separate order list.
TP.TRIALS = {
    -- HEL RA CITADEL
    -- Splits the group into upstairs and downstairs teams.
    {
        id = "hel_ra_citadel",
        name = "Hel Ra Citadel",
        zoneId = TP.ZONE_IDS.HEL_RA_CITADEL,
        mechanics = {
            -- 2Groups: Four players are assigned upstairs and four downstairs.
            mechanic("2Groups", {
                "Upstairs", "Upstairs", "Upstairs", "Upstairs",
                "Downstairs", "Downstairs", "Downstairs", "Downstairs",
            }),
        },
    },
    -- MAW OF LORKHAJ
    -- Covers the exit/entrance group split and a separate three-player runner assignment.
    {
        id = "maw_of_lorkhaj",
        name = "Maw of Lorkhaj",
        zoneId = TP.ZONE_IDS.MAW_OF_LORKHAJ,
        mechanics = {
            -- 2Groups: Four players are assigned to the exit side and four to the entrance side.
            mechanic("2Groups", {
                "Exit", "Exit", "Exit", "Exit",
                "Entrance", "Entrance", "Entrance", "Entrance",
            }),
            -- Runner: Assign one player to each of the left, middle and right runner positions.
            mechanic("Runner", {"R.Left", "R.Middle", "R.Right"}),
        },
    },
    -- HALLS OF FABRICATION
    -- Includes directional portals, a left/right group split and a role-specific final-boss plan.
    {
        id = "halls_of_fabrication",
        name = "Halls of Fabrication",
        zoneId = TP.ZONE_IDS.HALLS_OF_FABRICATION,
        mechanics = {
            -- Portals: One assignment is provided for each cardinal direction.
            mechanic("Portals", {"N", "S", "W", "E"}),
            -- 2Groups: Split the group evenly between the left and right sides.
            mechanic("2Groups", {
                "Left", "Left", "Left", "Left",
                "Right", "Right", "Right", "Right",
            }),
            -- Execute: Orange 1/2 are healers, Red 1/2 are tanks, and two DPS cover each compass direction.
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
    -- ASYLUM SANCTORIUM
    -- Uses a numbered list of eight player positions.
    {
        id = "asylum_sanctorium",
        name = "Asylum Sanctorium",
        zoneId = TP.ZONE_IDS.ASYLUM_SANCTORIUM,
        mechanics = {
            -- Positions: Eight numbered player slots, in display and assignment order.
            mechanic("Positions", {"1", "2", "3", "4", "5", "6", "7", "8"}),
        },
    },
    -- CLOUDREST
    -- Defines paired portal assignments and one shared Orbs assignment.
    {
        id = "cloudrest",
        name = "Cloudrest",
        zoneId = TP.ZONE_IDS.CLOUDREST,
        mechanics = {
            -- Portals: Two players are assigned to P1 and two to P2.
            mechanic("Portals", {"P1", "P1", "P2", "P2"}),
            -- Orbs: A single shared position label for the Orbs assignment.
            mechanic("Orbs", {"Orbs"}),
        },
    },
    -- SUNSPIRE
    -- Includes tombs, portals and hard-mode assignment groups.
    {
        id = "sunspire",
        name = "Sunspire",
        zoneId = TP.ZONE_IDS.SUNSPIRE,
        mechanics = {
            -- Tombs(D-D-D): Three DDs cover the tombs; one separate healer slot is assigned in addition.
            mechanic("Tombs(D-D-D)", {"T1", "T2", "T3", "Healer"}, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                    {"healer", "dps"},
                    {healer = {4}, dps = {1, 2, 3}}
                ),
            }),
            -- Tombs(H-H-D): T1 and T2 are healer slots; T3 is a DD slot.
            mechanic("Tombs(H-H-D)", {"T1", "T2", "T3"}, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                    {"healer", "dps"},
                    {healer = {1, 2}, dps = {3}}
                ),
            }),
            -- Tombs(HM): Two sub-slots (A/B) are defined for each of the three tombs.
            mechanic("Tombs(HM)", {"T1A", "T1B", "T2A", "T2B", "T3A", "T3B"}),
            -- Portals: Assign the left, middle and right portal positions.
            mechanic("Portals", {"P.Left", "P.Middle", "P.Right"}),
            -- Positions(HM): Eight numbered slots for the hard-mode assignment.
            mechanic("Positions(HM)", {"1", "2", "3", "4", "5", "6", "7", "8"}),
        },
    },
    -- KYNE'S AEGIS
    -- Provides numbered positions plus boat, conga and hard-mode stack assignments.
    {
        id = "kynes_aegis",
        name = "Kyne's Aegis",
        zoneId = TP.ZONE_IDS.KYNES_AEGIS,
        mechanics = {
            -- Positions: Eight numbered player slots.
            mechanic("Positions", {"1", "2", "3", "4", "5", "6", "7", "8"}),
            -- Boat: One shared boat assignment.
            mechanic("Boat", {"Boat"}),
            -- Conga: Five distinct positions numbered from 1 to 5.
            mechanic("Conga", {"1", "2", "3", "4", "5"}),
            -- Stack(HM): Two players are assigned to each of the four numbered stacks.
            mechanic("Stack(HM)", {"1", "1", "2", "2", "3", "3", "4", "4"}),
        },
    },
    -- ROCKGROVE
    -- Includes the existing Kite assignment and two non-overlapping three-DD portal groups.
    {
        id = "rockgrove",
        name = "Rockgrove",
        zoneId = TP.ZONE_IDS.ROCKGROVE,
        mechanics = {
            -- Kite: A single assignment slot for the kite player.
            mechanic("Kite", {"Kite"}),
            -- Portals(HM): Three unique DDs in Group 1 and three different DDs in Group 2.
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
    -- DREADSAIL REEF
    -- Covers interrupts, reef groups, bridge pairs and hard-mode interrupt positions.
    {
        id = "dreadsail_reef",
        name = "Dreadsail Reef",
        zoneId = TP.ZONE_IDS.DREADSAIL_REEF,
        mechanics = {
            -- Interrupts: Labels identify exit/entrance and right/left positions; some include a swap.
            mechanic("Interrupts", {"Exit.R & Swap", "Exit.L & Swap", "Entrance.R", "Entrance.L"}),
            -- Reefs: The three numeric reef-group labels identify their assigned positions.
            mechanic("Reefs", {"1-2-5-8", "3-6-9", "4-7-10"}),
            -- Bridges: Assign two players to each bridge (B1, B2 and B3).
            mechanic("Bridges", {"B1", "B1", "B2", "B2", "B3", "B3"}),
            -- Interrupts(HM): Dome and Interrupt positions use separate display and chat sections.
            mechanic("Interrupts(HM)", {
                "Dome: Exit.R", "Dome: Exit.L", "Dome: Entrance.R", "Dome: Entrance.L",
                "Interrupt: Exit.R", "Interrupt: Exit.L", "Interrupt: Entrance.R", "Interrupt: Entrance.L",
            }, {
                chatSections = {
                    {title = "DOME", first = 1, last = 4, prefix = "Dome: "},
                    {title = "INTERRUPT", first = 5, last = 8, prefix = "Interrupt: "},
                },
            }),
        },
    },
    -- SANITY'S EDGE
    -- Includes portal groups, a left/right split and Ansuul portal slots.
    {
        id = "sanitys_edge",
        name = "Sanity's Edge",
        zoneId = TP.ZONE_IDS.SANITYS_EDGE,
        mechanics = {
            -- Portals: Four players are assigned to P1 and four to P2.
            mechanic("Portals", {"P1", "P1", "P1", "P1", "P2", "P2", "P2", "P2"}),
            -- 2Groups: Split the group evenly between left and right.
            mechanic("2Groups", {
                "Left", "Left", "Left", "Left",
                "Right", "Right", "Right", "Right",
            }),
            -- Ansuul Portal: Three slots use the shared +Portal label.
            mechanic("Ansuul Portal", {"+Portal", "+Portal", "+Portal"}),
        },
    },
    -- LUCENT CITADEL
    -- Includes Dark/Light groups, compass-based Mirrors and two role-driven Knot variants.
    {
        id = "lucent_citadel",
        name = "Lucent Citadel",
        zoneId = TP.ZONE_IDS.LUCENT_CITADEL,
        mechanics = {
            -- 2Groups: Four players are assigned to Dark and four to Light.
            mechanic("2Groups", {"Dark", "Dark", "Dark", "Dark", "Light", "Light", "Light", "Light"}),
            -- Mirrors: Eight compass and diagonal directions define the mirror positions.
            mechanic("Mirrors", {"N", "S", "E", "W", "NE", "SE", "SW", "NW"}),
            -- Knot(HM): Tanks take slots 1 and 4, healers 2 and 3, and DPS 5-12.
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
            -- Knot(Tight Grip): Same tank/healer order as HM, with two DPS slots (5-6).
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
            -- Xoryn(HM): Orange 1/2 are healer slots; positions 1-8 are DPS slots.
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
    -- OSSEIN CAGE
    -- Includes a four-DD portal assignment, a separate Healer slot and a left/right group split.
    {
        id = "ossein_cage",
        name = "Ossein Cage",
        zoneId = TP.ZONE_IDS.OSSEIN_CAGE,
        mechanics = {
            -- Portal: Four DD portal slots plus one separate Healer slot.
            mechanic("Portal", {"+P", "+P", "+P", "+P", "Healer"}, {
                assignment = roleAssignment(
                    TP.ASSIGNMENT_STRATEGIES.ROLE_SLOTS,
                    {"healer", "dps"},
                    {healer = {5}, dps = {1, 2, 3, 4}}
                ),
            }),
            -- 2Groups: Split the group evenly between left and right.
            mechanic("2Groups", {
                "Left", "Left", "Left", "Left",
                "Right", "Right", "Right", "Right",
            }),
        },
    },
}

-- Build fast lookup indexes from the ordered catalog. These are derived data,
-- never a second hand-maintained source of truth.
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
