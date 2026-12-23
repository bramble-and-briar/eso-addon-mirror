-- Fury's Quality of Life - pets and companions away
-- In the places you pick (trials, group dungeons, arenas, the Endless Archive), your vanity pet
-- and your companion are put away when you ARRIVE. They come back out when you leave for anywhere
-- else. Pets wait for the end of a fight.
--
-- 1.0.56 (Albert: "If I summon a companion/pet after I am in a dungeon or trial, let it stay up,
-- I only want that checked when entering"): only on arrival. For 10 seconds after arriving, one
-- the game brings out by itself while loading is put away too; after that, what you summon
-- stays. Dismissing really dismisses, so a companion the game only hid in a full group can't
-- pop back out on its own. Only your own companion: addons can't touch other players'.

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

local GRACE_S = 10      -- seconds after arriving that the game may still bring one out by itself
local arrivedAt = nil   -- not saved: a reload inside is not an arrival, so nothing is checked then

-- One chat line naming the pet, the companion or both (each a whole sentence for translators).
local function Report(pet, companion, petId, companionId, bothId)
    local text
    if pet and companion then text = zo_strformat(GetString(bothId), pet, companion)
    elseif pet then text = zo_strformat(GetString(petId), pet)
    elseif companion then text = zo_strformat(GetString(companionId), companion) end
    if text then QOL.Msg(text, "pets", "minor") end
end

-- Only what you had out when you ARRIVED is brought back when you leave. A companion the game
-- pops out later is put away again but never brought back, and
-- nothing you dismissed yourself comes back.
local function PutAway(arrived)
    local sv = QOL.SV()
    local saved = Saved()
    local petName, companionName
    if sv.petsAway then
        local pet = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_VANITY_PET, PLAYER)
        if pet ~= 0 then
            UseCollectible(pet, PLAYER)
            if arrived then saved.pet = pet end
            petName = Name(pet)
        end
    end
    if sv.companionAway then
        local companion = ActiveCompanion()
        if companion ~= 0 then
            UseCollectible(companion, PLAYER)
            if arrived then saved.companion = companion end
            companionName = Name(companion)
        end
    end
    Report(petName, companionName, SI_FURYSQUALITYOFLIFE_PUT_AWAY_YOUR_PET, SI_FURYSQUALITYOFLIFE_PUT_AWAY_YOUR_COMPANION, SI_FURYSQUALITYOFLIFE_PUT_AWAY_YOUR_PET_AND_COMPANION)
end

local function BringBack()
    local saved = Saved()
    local petName, companionName
    if saved.pet then
        if GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_VANITY_PET, PLAYER) ~= 0 then
            saved.pet = nil   -- you already have a pet out
        elseif IsCollectibleUsable(saved.pet, PLAYER) then
            UseCollectible(saved.pet, PLAYER)
            petName = Name(saved.pet)
            saved.pet = nil
        end                   -- else not allowed here (a house, Cyrodiil): try again next place
    end
    if saved.companion then
        if HasActiveCompanion() or HasPendingCompanion() or HasSuppressedCompanion() then
            saved.companion = nil
        elseif IsCollectibleUsable(saved.companion, PLAYER) then
            UseCollectible(saved.companion, PLAYER)
            companionName = Name(saved.companion)
            saved.companion = nil
        end
    end
    Report(petName, companionName, SI_FURYSQUALITYOFLIFE_BROUGHT_BACK_YOUR_PET, SI_FURYSQUALITYOFLIFE_BROUGHT_BACK_YOUR_COMPANION, SI_FURYSQUALITYOFLIFE_BROUGHT_BACK_YOUR_PET_AND_COMPANION)
end

function QOL.CheckPets()
    local sv = QOL.SV()
    if not sv.petsAway and not sv.companionAway then return end
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then return end   -- the fight's end checks again
    local saved = Saved()
    if InChosenPlace() then
        if not saved.inside then              -- saved.inside survives a reload, so a reload isn't an arrival
            saved.inside = true
            arrivedAt = GetFrameTimeSeconds()
            PutAway(true)
        elseif arrivedAt and GetFrameTimeSeconds() - arrivedAt <= GRACE_S then
            PutAway(false)                    -- still loading in: the game brought one out by itself
        end
    else
        arrivedAt = nil
        if saved.inside then BringBack() end   -- part of the switch: what was out on arrival comes back
        saved.inside = nil
    end
end

-- Inside, only the arrival counts: a check is wanted while the arrival is still to be done
-- (arrived during a fight) or within the first seconds after it.
local function Wanted()
    if not InChosenPlace() then return Saved().inside end
    return not Saved().inside or (arrivedAt ~= nil and GetFrameTimeSeconds() - arrivedAt <= GRACE_S)
end

local function OnActivated()
    Later(2000)     -- let the game finish loading what you have out
end

local function OnCollectibleUpdated()
    if Wanted() then Later(1000) end
end

local function OnCombatState(_, inCombat)
    if not inCombat and Wanted() then Later(1000) end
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
