-- Fury's Quality of Life - pets and companions away. In the places you pick (trials, group dungeons,
-- arenas, the Endless Archive), your vanity pet and your companion are put away when you ARRIVE. They
-- come back out when you leave for anywhere else. Pets wait for the end of a fight.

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
    Report(petName, companionName, SI_FURYSQUALITYOFLIFE_PUT_AWAY_YOUR_PET, SI_FURYSQUALITYOFLIFE_PUT_AWAY_YOUR_COMPANION,
        SI_FURYSQUALITYOFLIFE_PUT_AWAY_YOUR_PET_AND_COMPANION)
end

local CONFIRM_MS = 3000   -- one look after asking: did it come out, and is the other one still owed
local tried = {}          -- per place: the game is asked once for each, so a refusal shows one alert at most
local askedNow = false

local function PetOut(id)
    local active = GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_VANITY_PET, PLAYER)
    return active ~= 0, active == id
end

local function CompanionOut()
    return HasActiveCompanion() or HasPendingCompanion() or HasSuppressedCompanion(), true
end

local function Allowed(id)
    return not IsCollectibleBlocked(id, PLAYER) and not IsCollectibleBlacklisted(id) and IsCollectibleUsable(id, PLAYER)
end

-- One saved pet or companion: forgotten only once one is really out (the game can say "usable" and
-- still refuse, as in a house). Returns its name when ours came out. One ask per pass.
local function Return(key, isOut)
    local saved = Saved()
    local id = saved[key]
    if not id then return nil end
    local out, same = isOut(id)
    if out then
        saved[key] = nil
        return tried[key] and same and Name(id) or nil
    end
    if askedNow or tried[key] or not Allowed(id) then return nil end
    UseCollectible(id, PLAYER)
    tried[key] = true
    askedNow = true
    return nil
end

local function BringBack()
    askedNow = false
    local petName = Return("pet", PetOut)
    local companionName = Return("companion", CompanionOut)
    Report(petName, companionName, SI_FURYSQUALITYOFLIFE_BROUGHT_BACK_YOUR_PET, SI_FURYSQUALITYOFLIFE_BROUGHT_BACK_YOUR_COMPANION,
        SI_FURYSQUALITYOFLIFE_BROUGHT_BACK_YOUR_PET_AND_COMPANION)
    if askedNow then Later(CONFIRM_MS) end
end

-- Something is still owed: you just left, or the last place would not let one come back out.
local function Waiting()
    local saved = Saved()
    return saved.inside or saved.pet ~= nil or saved.companion ~= nil
end

function QOL.CheckPets()
    local sv = QOL.SV()
    if not sv.petsAway and not sv.companionAway then return end
    -- the fight's end checks again
    if IsUnitInCombat("player") or IsUnitDeadOrReincarnating("player") then
        return
    end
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
        if Waiting() then BringBack() end   -- part of the switch: what was out on arrival comes back
        saved.inside = nil
    end
end

-- Inside, only the arrival counts: a check is wanted while the arrival is still to be done
-- (arrived during a fight) or within the first seconds after it.
local function Wanted()
    if not InChosenPlace() then return Waiting() end
    return not Saved().inside or (arrivedAt ~= nil and GetFrameTimeSeconds() - arrivedAt <= GRACE_S)
end

local function OnActivated()
    tried = {}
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
