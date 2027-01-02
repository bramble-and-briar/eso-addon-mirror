-- On console all add-ons share one pool of memory, and the game reloads the whole UI when it is full.
-- Leftovers of every add-on pile up in it until Lua clears them, which can come too late. So when the pool gets fairly
-- full this clears them early, in slices far too small to feel.
local PS = PixelSquad
local EM = EVENT_MANAGER
local NAME = PS.name .. "Memory"
local START, WARN = 0.65, 0.88      -- how full the pool is
local REST_MS = 20000               -- between two clean-ups
local MAX_MS = 2                    -- a slice that takes longer makes the next one smaller

local sweeping, rounds, slice, restUntil, startedAt, warned = false, 0, 100, 0, 0, false
PS.sweeps = 0

function PS.MemoryUse()
    if not GetTotalUserAddOnMemoryPoolUsageMB or not GetTotalUserAddOnMemoryPoolCapacityMB then return end
    local size = GetTotalUserAddOnMemoryPoolCapacityMB()
    if not size or size <= 0 then return end
    return GetTotalUserAddOnMemoryPoolUsageMB(), size
end

local function Sweep()
    local before = GetGameTimeMilliseconds()
    local finished = collectgarbage("step", slice)
    local took = GetGameTimeMilliseconds() - before
    if took > MAX_MS then slice = zo_max(10, zo_floor(slice / 2)) elseif took == 0 then slice = zo_min(400, slice + 10) end
    if finished then rounds = rounds + 1 end
    -- The first round may have started halfway, so only the second has seen everything.
    if rounds >= 2 or before - startedAt > 30000 then
        EM:UnregisterForUpdate(NAME .. "Sweep")
        sweeping, restUntil = false, before + REST_MS
        PS.sweeps = PS.sweeps + 1
    end
end

local function Watch()
    local used, size = PS.MemoryUse()
    if not used then return end
    local now = GetGameTimeMilliseconds()
    -- Kept in the saved settings, so it can still be read after the game reloaded.
    local log = PS.sv.memory
    if used > log.peak + 0.5 then log.peak, log.peakAt = zo_round(used * 10) / 10, zo_round((now - PS.startedAt) / 60000) end
    if not sweeping and used / size >= START and now >= restUntil then
        sweeping, rounds, startedAt = true, 0, now
        EM:RegisterForUpdate(NAME .. "Sweep", 0, PS.Safe(Sweep))
    elseif not sweeping and not warned and PS.sweeps > 0 and used / size >= WARN then
        warned = true
        PS.Say(string.format("your add-ons together use %d of %d MB of memory, even after cleaning up. The game reloads when it is full, so switch off a few you do not need.", used, size))
    end
end

function PS.StartMemory()
    PS.startedAt = GetGameTimeMilliseconds()
    PS.sv.lastMemory = type(PS.sv.memory) == "table" and PS.sv.memory or nil
    PS.sv.memory = { peak = 0, peakAt = 0 }
    EM:RegisterForUpdate(NAME, 1000, PS.Safe(Watch))
end

function PS.MemoryReport()
    local used, size = PS.MemoryUse()
    if not used then return "memory: not shown by this version of the game" end
    local text = string.format("memory of all add-ons: %d of %d MB, highest %d, cleaned up %d times", used, size, PS.sv.memory.peak, PS.sweeps)
    local last = PS.sv.lastMemory
    if last and last.peak and last.peak > 0 then
        text = text .. string.format(". Before the last reload: highest %d MB after %d minutes", last.peak, last.peakAt or 0)
    end
    return text
end
