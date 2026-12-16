-- Memory: the two readings of memory, as plain numbers. The pool is every add-on's memory together, which the
-- game switches off at 90 MB; the heap is the whole Lua heap, the game's own UI included. The two are read side by
-- side and never taken for each other (eso-addon-memory, The pool).
--
--   Memory.Pool()   the add-on pool in MB (GetTotalUserAddOnMemoryPoolUsageMB), nil where the game gives none
--   Memory.Heap()   the Lua heap in MB, as Collector reads it, nil where unread
--
-- The pool's size is the game's (GetTotalUserAddOnMemoryPoolCapacityMB, read once as the file loads), or the 100 MB
-- his PlayStation's pool holds where the game gives none: an Xbox's pool may be another size (the publish plan's
-- 2a). Every figure that hangs on it is Room's share of it (Room.SIZE_MB, LIMIT_MB, TIGHT_MB) and the Scans' gauge.
-- Memory.Size() -> megabytes, given   the size, and whether the game gave it (diag's meter words it in its line at
-- the load event: the line belongs to the support log, so a build without diag and a game with no pool stay silent).
--
-- As its file loads, Memory hands the pool's reading and its size to Room. Collector reads the heap itself, since it is the one
-- caller of collectgarbage.
local GM = GuildMarket
local Room = GM.Room
local Collector = GM.Collector

local Memory = {}

function Memory.Pool()
  local ran, pool = pcall(GetTotalUserAddOnMemoryPoolUsageMB)
  if ran and type(pool) == "number" then
    return pool
  end
  return nil
end

function Memory.Heap()
  return Collector.Heap()
end

-- The pool's size as the game gives it, nil where it gives none.
local function Read()
  local ran, size = pcall(GetTotalUserAddOnMemoryPoolCapacityMB)
  return ran and type(size) == "number" and size > 0 and size or nil
end

local given = Read()
Room.Set(Memory.Pool, given)

function Memory.Size()
  return Room.SIZE_MB, given ~= nil
end

GM.Memory = Memory
