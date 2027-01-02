-----------------------------------------------------------
-- Resource Trace
-- Records what the client tells about the player's bars during a fight, to check combat/resources.lua against it:
-- how many presses become casts, what recovery does while blocking, which sources fill Fury, and in which order an
-- energize and its bar update arrive. In builds with debugUploads only.
--
-- The newest KEPT_FIGHTS fights of MIN_FIGHT_MS or longer stay in SavedVariables.resourceTraces, so a UI reload
-- between the fight and the upload loses nothing. They travel in the debug block of a share (network/debugblock.lua).
--
-- A trace is text, entries split by ";". Each starts with the milliseconds since the entry before it, then a letter:
--   m value,max       Magicka         s value,max    Stamina         w value,max    Fury
--   r magicka,stamina Recovery stats  b 0|1          Blocking        d 0|1          Dead
--   p id,magicka,stamina,slot         A skill was pressed, with its slot costs
--   e result,id,mechanic              The client or server refused something the player did
--   a result,id                       First answer of the server about a pressed skill
--   g mechanic,id,amount              Energize on the player
-----------------------------------------------------------

if not BattleScrollsEnvironment.enabled or not BattleScrollsEnvironment.debugUploads then
    return
end

BattleScrolls = BattleScrolls or {}

---@class ResourceTrace
---@field startedAtS number
---@field durationMs number
---@field chunks string[] The text in pieces: a string in SavedVariables holds up to 2,000 characters

---@class BattleScrollsResourceTrace : StateObserver, TickListener
local resourceTrace = {}

BattleScrolls.resourceTrace = resourceTrace

local KEPT_FIGHTS = 3
local MIN_FIGHT_MS = 60000
local CHUNK_CHARS = 1900
local MAX_CHUNKS = 25

---@type table<number, string>
local POWER_LETTERS = {
    [COMBAT_MECHANIC_FLAGS_MAGICKA] = "m",
    [COMBAT_MECHANIC_FLAGS_STAMINA] = "s",
    [COMBAT_MECHANIC_FLAGS_WEREWOLF] = "w",
}

---@type string[]|nil Chunks of the running fight; nil when none is recorded
local chunks = nil
---@type string[]
local entries = {}
local entryChars = 0
local lastMs = 0
---@type table<number, boolean> Skills pressed and not answered yet
local waiting = {}
local lastRegen, lastBlocking, lastDead = "", false, false

local function flush()
    if chunks and #entries > 0 then
        chunks[#chunks + 1] = table.concat(entries, ";")
        entries, entryChars = {}, 0
    end
end

---@param letter string
---@param ... number
local function add(letter, ...)
    if not chunks or #chunks >= MAX_CHUNKS then
        return
    end
    local now = GetGameTimeMilliseconds()
    local entry = (now - lastMs) .. letter .. table.concat({ ... }, ",")
    lastMs = now
    if entryChars + #entry + 1 > CHUNK_CHARS then
        flush()
    end
    entries[#entries + 1] = entry
    entryChars = entryChars + #entry + 1
end

local function readStats()
    local magicka = GetPlayerStat(STAT_MAGICKA_REGEN_COMBAT, STAT_BONUS_OPTION_APPLY_BONUS) or 0
    local stamina = GetPlayerStat(STAT_STAMINA_REGEN_COMBAT, STAT_BONUS_OPTION_APPLY_BONUS) or 0
    local regen = magicka .. "," .. stamina
    if regen ~= lastRegen then
        lastRegen = regen
        add("r", magicka, stamina)
    end
    local blocking, dead = IsBlockActive(), IsUnitDead("player")
    if blocking ~= lastBlocking then
        lastBlocking = blocking
        add("b", blocking and 1 or 0)
    end
    if dead ~= lastDead then
        lastDead = dead
        add("d", dead and 1 or 0)
    end
end

function resourceTrace:OnStateInitialized()
    chunks, entries, entryChars, waiting = {}, {}, 0, {}
    lastRegen, lastBlocking, lastDead = "", false, false
    lastMs = BattleScrolls.state.fightStartTimeMs
    for power, letter in pairs(POWER_LETTERS) do
        local value, max = GetUnitPower("player", power)
        add(letter, value or 0, max or 0)
    end
    readStats()
end

function resourceTrace:OnCombatTick(_calc, _bossCalc)
    if chunks then
        readStats()
    end
end

function resourceTrace:OnStatePreReset()
    if not chunks then
        return
    end
    flush()
    local state = BattleScrolls.state
    local durationMs = (state.lastDamageDoneMs or 0) - state.fightStartTimeMs
    local saved = BattleScrolls.storage.savedVariables
    if saved and durationMs >= MIN_FIGHT_MS then
        saved.resourceTraces = saved.resourceTraces or {}
        table.insert(saved.resourceTraces, { startedAtS = state.fightStartRealTimeS, durationMs = durationMs, chunks = chunks })
        while #saved.resourceTraces > KEPT_FIGHTS do
            table.remove(saved.resourceTraces, 1)
        end
    end
    chunks = nil
end

---@param slot number
local function onSlotUsed(slot)
    if not chunks then
        return
    end
    local id = GetSlotBoundId(slot)
    if GetSlotType(slot) == ACTION_TYPE_CRAFTED_ABILITY then
        id = GetAbilityIdForCraftedAbilityId(id)
    end
    id = id or 0
    waiting[id] = true
    add("p", id, GetSlotAbilityCost(slot, COMBAT_MECHANIC_FLAGS_MAGICKA) or 0,
        GetSlotAbilityCost(slot, COMBAT_MECHANIC_FLAGS_STAMINA) or 0, slot)
end

function resourceTrace:Initialize()
    BattleScrolls.state:RegisterObserver(self)
    BattleScrolls.combatTicker:registerListener(self)

    EVENT_MANAGER:RegisterForEvent("BattleScrolls_Trace_Slot", EVENT_ACTION_SLOT_ABILITY_USED,
        function(_, slot) onSlotUsed(slot) end)

    EVENT_MANAGER:RegisterForEvent("BattleScrolls_Trace_Power", EVENT_POWER_UPDATE,
        function(_, _, _, powerType, value, max)
            local letter = POWER_LETTERS[powerType]
            if letter then
                add(letter, value, max)
            end
        end)
    EVENT_MANAGER:AddFilterForEvent("BattleScrolls_Trace_Power", EVENT_POWER_UPDATE,
        REGISTER_FILTER_UNIT_TAG, "player")

    EVENT_MANAGER:RegisterForEvent("BattleScrolls_Trace_Energize", EVENT_COMBAT_EVENT,
        function(_, _, _, _, _, _, _, _, _, _, hitValue, powerType, _, _, _, _, abilityId)
            if POWER_LETTERS[powerType] then
                add("g", powerType, abilityId, hitValue)
            end
        end)
    EVENT_MANAGER:AddFilterForEvent("BattleScrolls_Trace_Energize", EVENT_COMBAT_EVENT,
        REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_POWER_ENERGIZE,
        REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
        REGISTER_FILTER_IS_ERROR, false)

    EVENT_MANAGER:RegisterForEvent("BattleScrolls_Trace_Refused", EVENT_COMBAT_EVENT,
        function(_, result, _, _, _, _, _, _, _, _, _, powerType, _, _, _, _, abilityId)
            add("e", result, abilityId, powerType or 0)
        end)
    EVENT_MANAGER:AddFilterForEvent("BattleScrolls_Trace_Refused", EVENT_COMBAT_EVENT,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
        REGISTER_FILTER_IS_ERROR, true)

    EVENT_MANAGER:RegisterForEvent("BattleScrolls_Trace_Answer", EVENT_COMBAT_EVENT,
        function(_, result, _, _, _, _, _, _, _, _, _, _, _, _, _, _, abilityId)
            if waiting[abilityId] then
                waiting[abilityId] = nil
                add("a", result, abilityId)
            end
        end)
    EVENT_MANAGER:AddFilterForEvent("BattleScrolls_Trace_Answer", EVENT_COMBAT_EVENT,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
        REGISTER_FILTER_IS_ERROR, false)
end
