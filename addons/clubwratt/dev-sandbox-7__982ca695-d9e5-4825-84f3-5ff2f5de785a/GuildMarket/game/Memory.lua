-- Memory: the two readings of memory, as plain numbers. The pool is every add-on's memory together, which the
-- game switches off at 90 MB; the heap is the whole Lua heap, the game's own UI included. The two are read side by
-- side and never taken for each other (eso-addon-memory, The pool).
--
--   Memory.Pool()   the add-on pool in MB (GetTotalUserAddOnMemoryPoolUsageMB), nil where the game gives none
--   Memory.Heap()   the Lua heap in MB, as Collector reads it, nil where unread
--
-- As its file loads, Memory hands the pool's reading to Room. Collector reads the heap itself, since it is the one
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

Room.Set(Memory.Pool)

GM.Memory = Memory
