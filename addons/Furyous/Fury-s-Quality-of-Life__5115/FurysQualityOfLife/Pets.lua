-- Fury's Quality of Life - pets and companions away
-- In the places you pick (trials, group dungeons, arenas, the Endless Archive), your vanity pet
-- and your companion are put away when you arrive, and again if one comes out while you are
-- there. They come back out when you leave for anywhere else. Pets wait for the end of a fight.
--
-- In a full group the game only hides your companion, and it pops back out when someone drops
-- (link dead), then taunts or hits the wrong thing. So the companion is really dismissed, hidden
-- or not, and again whenever it comes out, including right after a fight. In combat it tries once to put the companion away (the game may refuse) and then again
-- as soon as the fight is over. Only your own companion: addons can't touch other players'.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Pets"
local LATER_NAME = QOL.name .. "PetsLater"
local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER

-- The kinds of places, in the order of the settings: { saved switch, the CombatLog place }.
QOL.PET_PLACES = {
    { "petsTrials", "logTrials" },
    { "petsDungeons", "logDungeons" },
    { "petsArenas", "logArenas" },
    { "petsEndless", "logEndless" },
}

local function InChosenPlace()
    local place = QOL.PlaceSwitch()
    if not place then return false end
    local sv = QOL.SV()
    for _, entry in ipairs(QOL.PET_PLACES) do
        if entry[2] == place and sv[entry[1]] then return true end
    end
    return false
end

local function Name(id)
    return zo_strformat("<<1>>", GetCollectibleName(id))
end

local function Saved()
    local sv = QOL.SV()
    sv.petsPutAway = sv.petsPutAway or {}
    local char = GetCurrentCharacterId()
    sv.petsPutAway[char] = sv.petsPutAway[char] or {}
    return sv.petsPutAway[char]
end

-- Your companion, out or hidden: in a full group the game only hides (suppresses) it, and it
-- comes back by itself as soon as there is room again. Dismissing the hidden one stops that.
local function ActiveCompanion()
    if not (HasActiveCompanion() or HasPendingCompanion() or HasSuppressedCompanion()) then return 0 end
    local id = GetCompanionCollectibleId(GetActiveCompanionDefId())
    if id == 0 then id = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_COMPANION, PLAYER) end
    return id
end

local function Later(ms)
    EVENT_MANAGER:UnregisterForUpdate(LATER_NAME)
    EVENT_MANAGER:RegisterForUpdate(LATER_NAME, ms, function()
        EVENT_MANAGER:UnregisterForUpdate(LATER_NAME)
        QOL.CheckPets()
    end)
end

local triedInCombat = false

-- Only what you had out when you ARRIVED is brought back when you leave. A companion the game
-- pops out later is put away again but never brought back, and
-- nothing you dismissed yourself comes back.
local function PutAway(arrived)
    local sv = QOL.SV()
    local saved = Saved()
    local done = {}
    if sv.petsAway then
        local pet = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_VANITY_PET, PLAYER)
        if pet ~= 0 then
            UseCollectible(pet, PLAYER)
            if arrived then saved.pet = pet end
            done[#done + 1] = "your pet " .. Name(pet)
        end
    end
    if sv.companionAway then
        local companion = ActiveCompanion()
        if companion ~= 0 then
            UseCollectible(companion, PLAYER)
            if arrived then saved.companion = companion end
            done[#done + 1] = "your companion " .. Name(companion)
        end
    end
    if #done > 0 then QOL.Msg("Put away " .. table.concat(done, " and ") .. ".") end
end

local function BringBack()
    local saved = Saved()
    local done = {}
    if saved.pet then
        if GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_VANITY_PET, PLAYER) ~= 0 then
            saved.pet = nil   -- you already have a pet out
        elseif IsCollectibleUsable(saved.pet, PLAYER) then
            UseCollectible(saved.pet, PLAYER)
            done[#done + 1] = "your pet " .. Name(saved.pet)
            saved.pet = nil
        end                   -- else not allowed here (a house, Cyrodiil): try again next place
    end
    if saved.companion then
        if HasActiveCompanion() or HasPendingCompanion() or HasSuppressedCompanion() then
            saved.companion = nil
        elseif IsCollectibleUsable(saved.companion, PLAYER) then
            UseCollectible(saved.companion, PLAYER)
            done[#done + 1] = "your companion " .. Name(saved.companion)
            saved.companion = nil
        end
    end
    if #done > 0 then QOL.Msg("Brought back " .. table.concat(done, " and ") .. ".") end
end

function QOL.CheckPets()
    local sv = QOL.SV()
    if not sv.petsAway and not sv.companionAway then return end
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then
        -- a companion that pops out mid-fight is the one that causes trouble: try once now
        if sv.companionAway and not triedInCombat and InChosenPlace() and ActiveCompanion() ~= 0 then
            triedInCombat = true
            UseCollectible(ActiveCompanion(), PLAYER)
        end
        Later(3000)
        return
    end
    triedInCombat = false
    local saved = Saved()
    if InChosenPlace() then
        PutAway(not saved.inside)   -- saved.inside survives a reload, so a reload isn't an arrival
        saved.inside = true
    else
        if saved.inside then BringBack() end   -- part of the switch: what was out on arrival comes back
        saved.inside = nil
    end
end

local function OnActivated()
    Later(2000)     -- let the game finish loading what you have out
end

local function OnCollectibleUpdated()
    if InChosenPlace() then Later(1000) end
end

local function OnCombatState(_, inCombat)
    if not inCombat then Later(1000) end
end

function QOL.RefreshPets()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_COLLECTIBLE_UPDATED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_ACTIVE_COMPANION_STATE_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE)
    local sv = QOL.SV()
    if not sv.petsAway and not sv.companionAway then return end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, OnActivated)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_COLLECTIBLE_UPDATED, OnCollectibleUpdated)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ACTIVE_COMPANION_STATE_CHANGED, OnCollectibleUpdated)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    Later(1000)
end

function QOL.InitPets()
    QOL.RefreshPets()
end
