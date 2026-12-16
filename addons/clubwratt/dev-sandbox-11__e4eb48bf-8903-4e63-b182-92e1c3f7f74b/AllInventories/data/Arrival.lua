-- Arrival: the work over whole places, as steps for the job runner (design sections 5 and 6).
--
--   Arrival.Step(budget) -> done        the arrival pass: indexes the saved places waiting for it, a whole place at
--                                       a time (so a capture between two steps meets each place counted whole or not
--                                       at all), until `budget` records have been read; asks the game nothing. Done
--                                       when every place is counted: Store.Ready() is true from then.
--   Arrival.FreezeStep(budget) -> done  builds the frozen form of a place no longer live aside, `budget` slots a
--                                       step, and swaps it in with one assignment; a place opened again meanwhile
--                                       is passed over. Done when no place waits. Stacks of one item are merged.
--
-- One pass and one freeze run at a time: each keeps its cursor here.
local AI = AllInventories
local Store, Forms, Items, Postings = AI.Store, AI.Forms, AI.Items, AI.Postings

local Arrival = {}

local cursor = {}

function Arrival.Step(budget)
  if Store.Ready() then
    return true
  end
  local read = 0
  while read < budget do
    local p = Store.NextPending()
    if not p then
      Store.PassEnded()
      return true
    end
    local t = Store.Table(p)
    local slots = not Forms.IsFrozen(t)
    if slots then
      Store.BeginSlots(p)
    end
    Forms.ReadBegin(cursor)
    local slot, a, b, count, link = Forms.ReadNext(t, cursor)
    while slot do
      Store.Index(p, slot, a, b, count, link)
      read = read + 1
      slot, a, b, count, link = Forms.ReadNext(t, cursor)
    end
    Store.Indexed(p, slots)
  end
  return false
end

local job = { builder = {}, seen = {} }

-- (A house visited for the first time has no table yet: its kind and owner are the place's own.)
local function Finish()
  Store.Frozen(job.p, Forms.BuildEnd(job.builder, Store.SavedKind(job.p)))
end

local function Clear()
  local seen = job.seen
  for item in pairs(seen) do
    seen[item] = nil
  end
  job.p, job.map, job.slots = nil, nil, nil
end

-- A house visited: its frozen form from the visit's map, in one step (the map may not change while it is walked).
local function FreezeMap(p, m)
  local seen, builder, done = job.seen, job.builder, 0
  for _, item in pairs(m) do
    if not seen[item] then
      seen[item] = true
      Forms.BuildPut(builder, Items.A(item), Items.B(item), Postings.At(item, p), Items.LongLink(item))
    end
    done = done + 1
  end
  Finish()
  Clear()
  return done
end

local function FreezeSlots(p, budget)
  local t, s, seen, builder, done = Store.Table(p), job.slots, job.seen, job.builder, 0
  local slot, last = job.slot, t.n
  while slot < last and done < budget do
    slot, done = slot + 1, done + 1
    local item = s[slot]
    if item and not seen[item] then
      seen[item] = true
      Forms.BuildPut(builder, t.a[slot], t.b[slot], Postings.At(item, p), t.l[slot])
    end
  end
  job.slot = slot
  if slot >= last then
    Finish()
    Clear()
  end
  return done
end

function Arrival.FreezeStep(budget)
  local done = 0
  while done < budget do
    if not job.p then
      local p, version, m, s = Store.NextToFreeze()
      if not p then
        -- the job's end: its builder's buffer (up to a block of numbers) let go, not held all session
        job.builder.buf = nil
        return true
      end
      job.p, job.version, job.map, job.slots, job.slot = p, version, m, s, 0
      Forms.BuildBegin(job.builder)
    end
    if Store.Version(job.p) ~= job.version then
      Clear()
    elseif job.map then
      done = done + FreezeMap(job.p, job.map)
    else
      done = done + FreezeSlots(job.p, budget - done)
    end
  end
  return false
end

AI.Arrival = Arrival
