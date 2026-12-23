-- Fury's Quality of Life - House lights (2026.12.20.01, Albert's ask)
-- Turns every light and other on/off furnishing in the house you are in on (or off), one at a
-- time, paced so the server keeps up. Our own code.
--
-- How it knows "on": a furnishing with more than one state names each state (the same names the
-- game shows when you preview it). A state named like the game's own "On" is on, one named like
-- "Off" is off. A furnishing with exactly two states and other names (Lit/Extinguished, Turned
-- Up/Turned Down) is on in its first state. With three or more states: when all but one share a
-- name (Inactive, Active, Active) the odd one is off; a Dueling Mat is on at All Ranges and off at
-- Inactive; anything else (weather, time of day) goes back to its first state either way. Needs the owner's or a decorator's rights; the game's own words say why when not.
-- Nothing runs until you press a button, a key or type the command.

local QOL = FurysQualityOfLife

local NAME = QOL.name .. "HouseLights"
local STEP_MS = 200   -- one change per step
local run             -- { list = {ids}, index, want, done, failed, firstError }

local function Same(a, b)
    return a ~= "" and zo_strlower(a) == zo_strlower(b)
end

local ON_WORDS, OFF_WORDS
local function Words()
    if not ON_WORDS then
        ON_WORDS  = { GetString(SI_CHECK_BUTTON_ON),  GetString(SI_FURNITUREPATHSTATE1), "On" }
        OFF_WORDS = { GetString(SI_CHECK_BUTTON_OFF), GetString(SI_FURNITUREPATHSTATE0), "Off" }
    end
    return ON_WORDS, OFF_WORDS
end

local function IsWord(name, words)
    for _, word in ipairs(words) do
        if Same(name, word) then return true end
    end
    return false
end

-- The on and off state indexes (0-based, as the game counts states); off is nil when the
-- furnishing has no plain off state. "On" counts as any state that isn't off, so a light with
-- several on stages (dim, bright...) counts as on in each of them.
-- Dueling Mat, by its furniture data id (the same in every language; from Albert's lightsdebug).
local DUELING_MAT_IDS = { [10589] = true }
local function IsDuelingMat(furnitureId)
    local _, _, dataId = GetPlacedHousingFurnitureInfo(furnitureId)
    return DUELING_MAT_IDS[dataId] == true
end

local function States(furnitureId)
    local numStates = GetPlacedHousingFurnitureNumObjectStates(furnitureId)
    if numStates < 2 then return nil, nil end
    local names = {}
    for state = 0, numStates - 1 do
        names[state] = zo_strlower(GetPlacedFurniturePreviewVariationDisplayName(furnitureId, state + 1))
    end
    if numStates == 2 then
        local onWords, offWords = Words()
        -- a state named like the game's On or Off decides; otherwise (Lit/Extinguished, Turned Up/
        -- Turned Down) Albert's lightsdebug showed the lit state is always state 0 (2026.12.19.14)
        if IsWord(names[1], onWords) or IsWord(names[0], offWords) then return 1, 0 end
        -- 2026.12.21.14: a first state named like the second with a bit in front is the off one
        -- (music box: Inactive/Active; in German Inaktiv/Aktiv), so it plays when switched on.
        if #names[0] > #names[1] and names[1] ~= "" and string.sub(names[0], -#names[1]) == names[1] then
            return 1, 0
        end
        return 0, 1
    end
    -- 2026.12.19.17: three or more states. A light with one off state and several on stages that
    -- all share one name (Null Arca, Replica: Inactive, Active, Active): the odd one is off.
    for off = 0, numStates - 1 do
        local onName, same = nil, true
        for state = 0, numStates - 1 do
            if state ~= off then
                if onName == nil then onName = names[state]
                elseif names[state] ~= onName then same = false break end
            end
        end
        if same and onName ~= names[off] then
            return (off == 0) and 1 or 0, off
        end
    end
    -- 2026.12.19.18 (Albert's picks): stages that all differ. Dueling Mat: on = All Ranges (0),
    -- off = Inactive (last). Everything else (Sacred Hourglass of Alkosh, Kynareth's Icon of Storm
    -- Control): back to its first state for both on and off, so the house keeps its own weather
    -- and time of day.
    if IsDuelingMat(furnitureId) then return 0, numStates - 1 end
    return 0, 0
end

-- The state to change to for want (true = on), or nil when it is already there or has no on/off.
local function Target(furnitureId, want)
    local onIndex, offIndex = States(furnitureId)
    if not offIndex then return nil end
    local current = GetPlacedHousingFurnitureCurrentObjectStateIndex(furnitureId)
    if onIndex == offIndex then
        -- one state for both (weather, time of day): only put it back there
        if current ~= onIndex then return onIndex end
    elseif want then
        if current == offIndex then return onIndex end
    elseif current ~= offIndex then
        return offIndex
    end
    return nil
end

local function Finish()
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    local r = run
    run = nil
    local text
    if r.want then
        text = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_TURNED_ON), r.done)
    else
        text = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_TURNED_OFF), r.done)
    end
    if r.failed > 0 then
        text = text .. " " .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_FAILED), r.failed, r.firstError)
    end
    QOL.Msg(text)
end

local function Step()
    if not run then return end
    if GetCurrentZoneHouseId() == 0 then Finish() return end   -- left the house
    while run.index <= #run.list do
        local furnitureId = run.list[run.index]
        local state = Target(furnitureId, run.want)
        if state then
            local result = HousingEditorRequestChangeState(furnitureId, state)
            if result == HOUSING_REQUEST_RESULT_REQUEST_IN_PROGRESS then
                return   -- the last one hasn't settled yet: try this one again next step
            end
            run.index = run.index + 1
            if result == HOUSING_REQUEST_RESULT_SUCCESS then
                run.done = run.done + 1
            else
                run.failed = run.failed + 1
                if run.failed == 1 then run.firstError = GetString("SI_HOUSINGREQUESTRESULT", result) end
                -- no rights here: every other one would say the same
                if result == HOUSING_REQUEST_RESULT_PERMISSION_FAILED then
                    run.failed = run.failed + (#run.list - run.index + 1)
                    run.index = #run.list + 1
                end
            end
            return   -- one change per step
        end
        run.index = run.index + 1
    end
    Finish()
end

-- 2026.12.19.10: for the side panel button. True in a house where you may change the lights.
function QOL.CanChangeHouseLights()
    if GetCurrentZoneHouseId() == 0 then return false end
    return IsOwnerOfCurrentHouse() or HasAnyEditingPermissionsForCurrentHouse()
end

-- How many on/off furnishings here are on, and how many there are.
function QOL.HouseLightsCount()
    local on, total = 0, 0
    if GetCurrentZoneHouseId() == 0 then return 0, 0 end
    local id = GetNextPlacedHousingFurnitureId(nil)
    while id do
        if GetPlacedHousingFurnitureNumObjectStates(id) > 1 then
            local onState, offState = States(id)
            if offState and onState ~= offState then
                total = total + 1
                if GetPlacedHousingFurnitureCurrentObjectStateIndex(id) ~= offState then on = on + 1 end
            end
        end
        id = GetNextPlacedHousingFurnitureId(id)
    end
    return on, total
end

-- want = true turns everything on, false turns everything off.
function QOL.HouseLights(want)
    if run then return end   -- already busy
    if GetCurrentZoneHouseId() == 0 then
        QOL.Msg(GetString(SI_HOUSINGREQUESTRESULT28))   -- the game's "You are not in a house."
        return
    end
    local list = {}
    local id = GetNextPlacedHousingFurnitureId(nil)
    while id do
        if GetPlacedHousingFurnitureNumObjectStates(id) > 1 then list[#list + 1] = id end
        id = GetNextPlacedHousingFurnitureId(id)
    end
    run = { list = list, index = 1, want = want ~= false, done = 0, failed = 0, firstError = "" }
    EVENT_MANAGER:RegisterForUpdate(NAME, STEP_MS, Step)
    Step()
end

function QOL.HouseLightsOn() QOL.HouseLights(true) end
function QOL.HouseLightsOff() QOL.HouseLights(false) end

-- /fqol lightsdebug: every furnishing here with more than one state, its state names, which one
-- it is in now and the on/off states House lights picked, so a furnishing that misbehaves can be
-- looked at. 2026.12.19.16: furnishings with three or more states come first and all show; two-state
-- ones fill up to 30 lines.
local function DebugLine(id, numStates)
    local names = {}
    for state = 0, numStates - 1 do
        names[#names + 1] = state .. "=" .. GetPlacedFurniturePreviewVariationDisplayName(id, state + 1)
    end
    local onState, offState = States(id)
    local itemName, _, dataId = GetPlacedHousingFurnitureInfo(id)
    QOL.Msg(zo_strformat("<<t:1>> (<<6>>): <<2>> [<<3>>] = <<4>> -> <<5>>",
        itemName, table.concat(names, ", "),
        GetNumPlacedFurniturePreviewVariations(id),
        GetPlacedHousingFurnitureCurrentObjectStateIndex(id), tostring(onState) .. "/" .. tostring(offState), dataId))
end

-- 2026.12.19.20: /fqol lightsdebug <words> lists only furnishings whose name holds those words.
function QOL.HouseLightsDebug(filter)
    if GetCurrentZoneHouseId() == 0 then
        QOL.Msg(GetString(SI_HOUSINGREQUESTRESULT28))
        return
    end
    local many, two = {}, {}
    local id = GetNextPlacedHousingFurnitureId(nil)
    while id do
        local numStates = GetPlacedHousingFurnitureNumObjectStates(id)
        if filter and filter ~= "" and not string.find(zo_strlower(GetPlacedHousingFurnitureInfo(id)), filter, 1, true) then
            numStates = 0
        end
        if numStates > 2 then many[#many + 1] = id
        elseif numStates == 2 then two[#two + 1] = id end
        id = GetNextPlacedHousingFurnitureId(id)
    end
    local shown = 0
    for _, furnitureId in ipairs(many) do
        DebugLine(furnitureId, GetPlacedHousingFurnitureNumObjectStates(furnitureId))
        shown = shown + 1
    end
    for _, furnitureId in ipairs(two) do
        if shown >= 30 then break end
        DebugLine(furnitureId, 2)
        shown = shown + 1
    end
    QOL.Msg(zo_strformat("<<1>> / <<2>>", shown, #many + #two))
end
