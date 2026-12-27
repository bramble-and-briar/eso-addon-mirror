-- Saved: the saved tree and what every part of it shares.
--
--   Saved.Open(root, worldName) -> true or false
--                               reads the tree under `root` (the table of the saved variable, handed in by
--                               whoever starts the add-on) and opens the world of the megaserver named. A root
--                               with no layout number is made a new tree; a world not yet there is made. A tree
--                               this build cannot read (another layout number, a part of another shape) is
--                               refused: one line in the log, the tree left exactly as it is, no world open,
--                               false returned. Nothing is thrown, whatever the tree holds
--   Saved.World()               the world open (nothing where none is)
--   Saved.Root()                the root it was opened under
--   Saved.Part(name, valid, attach [, flush [, waits]])
--                               a file of facts registers its part as the file loads: valid(world) says whether
--                               the part as saved can be read, attach(world, root) reads it (making it where
--                               it is missing), flush() writes out what the part has gathered,
--                               waits() says whether that may as well be written with what comes next (Runs.Waits)
--   Saved.Flush([more])         every part writes out what it gathered, and then "item touched" is emitted once
--                               for each item noted since the last flush. Whoever changed facts ends its step
--                               with it, so the tree saved between two steps holds whole steps only, and a
--                               listener hears of an item when its facts are written. `more`: the caller goes on in
--                               this same step and flushes again before it returns (with no `more`), so where every part
--                               can wait none is written yet; where one cannot, all are, so what one change wrote in two
--                               parts reaches the tree together. The items are told either way
--   Saved.Store(name, runs [, retain])
--                               a part names a `Runs` store of its own, for upkeep's merges. A store whose records have an
--                               age past which none is kept brings its retention with it: retain(now) sets what a merge
--                               of it sheds as of `now` (nil: nothing), and upkeep asks it as it begins one
--   Saved.Stores()              those stores, a list of { name, runs, retain }, emptied as a tree opens
--   Saved.Whole(lastPageSaidNoMore, noPageSkipped, unfiltered, neverChanged) -> proof or nothing
--                               the proof that a read of a trader was whole: made where all four are true and
--                               in no other way. Only with it are a going, a lapse and a whole read's line written
--   Saved.IsWhole(proof)        the value is that proof
--   Saved.Purchase(answered) -> proof or nothing
--                               the proof of a purchase by the player: made where the game's own answer said
--                               the purchase was made (`answered` is true), and in no other way. Only with it
--                               is a listing taken out as bought and its going written
--   Saved.IsPurchase(proof)     the value is that proof
--   Saved.Covered(newestUnbroken) -> proof or nothing
--                               the proof that a read of a trader not read whole covered an age range: its pages ran
--                               newest first, unbroken, from the first page (`newestUnbroken` true), and in no other
--                               way. Only with it does a read stopped short take out the listings inside that range
--                               it did not show, and write their goings
--   Saved.IsCovered(proof)      the value is that proof
--   Saved.Sold(fromHistory) -> proof or nothing
--                               the proof that a sale was read from a guild's own sales history (`fromHistory`
--                               true: a sale Sales kept, which only that history feeds), and in no other way. Only with it is the one listing it ended taken out as gone
--   Saved.IsSale(proof)         the value is that proof
--   Saved.Touch(item)           notes an item whose facts a writer changed, for the flush to tell
--   Saved.Hours(seconds), Saved.Minutes(seconds), Saved.Days(seconds)
--                               a time (seconds since 1970) as the tree keeps it: whole hours (to the nearest),
--                               minutes or days since Saved.EPOCH, 2026-01-01 00:00 UTC; a time before it is 0
--   Saved.OfHours(h), Saved.OfMinutes(m), Saved.OfDays(d)
--                               back to seconds since 1970
--   Saved.LAYOUT                the number of the tree's form this build writes and reads: 1
--
-- What is saved under the root: `layout`; `settings`, `choices` and `answers` (tables other layers fill); and
-- `worlds[megaserver]`, a table whose parts are each described at the top of the file that owns it.
local GM = GuildMarket
local Log = GM.Log
local Signal = GM.Signal

local Saved = {}

local floor = math.floor

Saved.LAYOUT = 1
Saved.EPOCH = 1767225600

local EPOCH = Saved.EPOCH
local WHOLE = {}        -- the one proof of a whole read; no other value is it
local BOUGHT = {}       -- the one proof of a purchase
local COVERED = {}      -- the one proof of a range read newest first
local SOLD = {}         -- the one proof of a sale read from a guild's history

local parts, partCount = {}, 0
local stores, storeCount = {}, 0
local openRoot, openWorld = nil, nil
local touched, isTouched, touchedCount = {}, {}, 0    -- the items noted since the last flush, each once

Signal.Declare("item touched")

function Saved.Part(name, valid, attach, flush, waits)
  partCount = partCount + 1
  parts[partCount] = { name = name, valid = valid, attach = attach, flush = flush, waits = waits }
end

function Saved.Store(name, runs, retain)
  storeCount = storeCount + 1
  stores[storeCount] = { name = name, runs = runs, retain = retain }
end

function Saved.Stores()
  return stores, storeCount
end

function Saved.World()
  return openWorld
end

function Saved.Root()
  return openRoot
end

-- Why the tree cannot be read, or nothing where it can. Changes nothing.
local function Fault(root, worldName)
  if type(root) ~= "table" then
    return "the saved variable is not a table"
  end
  if type(worldName) ~= "string" or worldName == "" then
    return "the megaserver has no name"
  end
  if root.layout == nil then
    return nil
  end
  if root.layout ~= Saved.LAYOUT then
    return "its layout is " .. tostring(root.layout) .. " and this build reads " .. tostring(Saved.LAYOUT)
  end
  if type(root.worlds) ~= "table" then
    return "it holds no worlds"
  end
  local world = root.worlds[worldName]
  if world == nil then
    return nil
  end
  if type(world) ~= "table" then
    return "the world of " .. worldName .. " is not a table"
  end
  for i = 1, partCount do
    if not parts[i].valid(world) then
      return "the part \"" .. parts[i].name .. "\" has another shape"
    end
  end
  return nil
end

local function Attach(root, worldName)
  root.settings = root.settings or {}
  root.choices = root.choices or {}
  root.answers = root.answers or {}
  root.worlds = root.worlds or {}
  root.worlds[worldName] = root.worlds[worldName] or {}
  root.layout = Saved.LAYOUT      -- (last: a tree refused memory before is read as new at the next load, not as one without worlds)
  local world = root.worlds[worldName]
  for i = 1, storeCount do
    stores[i] = nil
  end
  storeCount = 0
  for i = 1, partCount do
    parts[i].attach(world, root)
  end
  openRoot, openWorld = root, world
end

function Saved.Open(root, worldName)
  openRoot, openWorld = nil, nil
  local read, fault = pcall(Fault, root, worldName)
  if read and not fault then
    read, fault = pcall(Attach, root, worldName)
    if read then
      return true
    end
    openRoot, openWorld = nil, nil
  end
  Log.Add("saved D03", "the saved data was not read and is left as it is: %s", tostring(fault))
  return false
end

function Saved.Flush(more)
  for i = 1, more and partCount or 0 do
    local waits = parts[i].waits
    more = more and not (waits and not waits())
  end
  for i = 1, partCount do
    local flush = parts[i].flush
    if flush and not (more and parts[i].waits) then
      flush()
    end
  end
  for i = 1, touchedCount do
    local item = touched[i]
    isTouched[item] = nil
    Signal.Emit("item touched", item)
  end
  touchedCount = 0
end

function Saved.Whole(lastPageSaidNoMore, noPageSkipped, unfiltered, neverChanged)
  if lastPageSaidNoMore == true and noPageSkipped == true and unfiltered == true and neverChanged == true then
    return WHOLE
  end
  return nil
end

function Saved.IsWhole(proof)
  return proof == WHOLE
end

function Saved.Purchase(answered)
  return answered == true and BOUGHT or nil
end

function Saved.IsPurchase(proof)
  return proof == BOUGHT
end

function Saved.Covered(newestUnbroken)
  return newestUnbroken == true and COVERED or nil
end

function Saved.IsCovered(proof)
  return proof == COVERED
end

function Saved.Sold(fromHistory)
  return fromHistory == true and SOLD or nil
end

function Saved.IsSale(proof)
  return proof == SOLD
end

function Saved.Touch(item)
  if not isTouched[item] then
    isTouched[item] = true
    touchedCount = touchedCount + 1
    touched[touchedCount] = item
  end
end

function Saved.Hours(seconds)
  local hours = floor((seconds - EPOCH) / 3600 + 0.5)
  return hours > 0 and hours or 0
end

function Saved.Minutes(seconds)
  local minutes = floor((seconds - EPOCH) / 60)
  return minutes > 0 and minutes or 0
end

function Saved.Days(seconds)
  local days = floor((seconds - EPOCH) / 86400)
  return days > 0 and days or 0
end

function Saved.OfHours(hours)
  return EPOCH + hours * 3600
end

function Saved.OfMinutes(minutes)
  return EPOCH + minutes * 60
end

function Saved.OfDays(days)
  return EPOCH + days * 86400
end

GM.Saved = Saved
