-- Live: the places the game reads now and sends slot events for (design sections 5 and 8.1, 8.2): this
-- character's bag and worn gear and the bank for the whole session; the housing storage bags and the vault for a
-- visit to an owned house. A place is read whole on the job runner, then kept true by its slot events; a later
-- arrival checks it by numbers only. The store's live form is by position (Forms: 1..n): a sized bag's slot s is
-- position s + 1; the Furnishing Vault's slots are the game's slot ids, sparse and of any size (Bags.SlotsAreIds),
-- so each is given the next position as it is first met in a reading, and the visit keeps the map from slot id to
-- position for its slot events: no walk runs to the highest slot id.
--
--   Live.ReadStep(state) -> done     a job's step: reads the places named in state.bag[i] (bag id), state.kind[i]
--                                    and state.owner[i], READ_SLOTS slots a step: each opened (Store.OpenLive),
--                                    attended (its slot events heard from then) and swapped in whole at its end;
--                                    state.filled[i] counts the filled slots read (for the logs: was it readable)
--   Live.CheckStep(state) -> done    a job's step: the bags state.bag[i] read whole before, compared slot by slot
--                                    by item id and count (two calls a slot); a slot that differs is made true
--                                    and counted in state.differed; state.slots counts the slots compared
--   Live.Place(bag) -> p | nil;  Live.Whole(bag) -> true when its reading ended
--   Live.Leave(bag)                  its slot events let go (a visit ended); the place itself is the caller's
--   Live.Freeze()                    the places no longer live frozen, on the job runner (Arrival.FreezeStep)
--   Live.LinkClass(link) -> itemType, equipType, idOnly   from the item already numbered when there is one, so
--                                    the game is asked by link only about an item met for the first time
--   Live.Links() -> links read since the load (a figure for the logs)
--   Live.HighestSlot(bag) -> the highest slot id met in the reading under way or last read (the vault's, for the
--                                    house line), or nil when none
--   Live.Timed(step) -> step         the step measured on the game's clock: state.steps and state.longest (ms), for
--                                    a job's log line
--   Live.Start()                     the one slot handler set
local AI = AllInventories
local Store, Items, Record, Arrival = AI.Store, AI.Items, AI.Record, AI.Arrival
local Bags, Logger, Frame, Jobs = AI.Bags, AI.Logger, AI.Frame, AI.Jobs

local Live = {}

-- Slots a step: a step stays a small part of the frame's 4 ms share (Jobs.SHARE_MS) at about seven game calls a
-- filled slot (numbers, link, class); chosen without a console measurement.
Live.READ_SLOTS = 40
-- Slots compared a step by numbers alone: two calls a slot.
Live.CHECK_SLOTS = 120
-- Slots frozen a step (Arrival.FreezeStep's budget): numbers only, nothing asked of the game.
Live.FREEZE_SLOTS = 200

local placeOf, whole, links = {}, {}, 0
-- By bag whose slots are ids, for the reading and the visit: slot id -> position, the positions given, the highest
-- slot id met.
local positionOf, positions, highest = {}, {}, {}

function Live.Place(bag) return placeOf[bag] end
function Live.Whole(bag) return whole[bag] == true end
function Live.Links() return links end
function Live.HighestSlot(bag) return highest[bag] end

-- The store's position of the game's slot; for a bag whose slots are ids, a slot met first is given the next
-- position where `give` (a filled slot), else nil.
local function Position(bag, slot, give)
  local map = positionOf[bag]
  if not map then
    return slot + 1
  end
  local s = map[slot]
  if not s and give then
    s = positions[bag] + 1
    positions[bag], map[slot] = s, s
    if not highest[bag] or slot > highest[bag] then
      highest[bag] = slot
    end
  end
  return s
end

function Live.Timed(fn)
  return function(state)
    local began = Frame.Clock()
    local done = fn(state)
    local took = Frame.Clock() - began
    state.steps = (state.steps or 0) + 1
    if took > (state.longest or 0) then
      state.longest = took
    end
    return done
  end
end

-- The class an item was numbered with: the game's facts about it, the same for every copy (design section 4).
local function Class(n)
  local b = Items.B(n)
  return Record.Field(b, Record.ITEM_TYPE), Record.Field(b, Record.EQUIP_TYPE), Record.Has(b, Record.ID_ONLY)
end

function Live.LinkClass(link)
  local n = Items.Find(link)
  if n then
    return Class(n)
  end
  return Bags.LinkClass(link)
end

-- The store's slot made true to the game's, given the numbers just read; says what it did, for the detail line.
local function Refresh(p, bag, slot, id, count)
  local s = Position(bag, slot, count > 0)
  if not s then
    return "emptied"
  end
  if count == 0 then
    Store.EmptySlot(p, s)
    return "emptied"
  end
  local heldId, heldCount, idOnly = Store.Slot(p, s)
  local same = heldId == id and idOnly
  local link, item
  if not same then
    link = Bags.Link(bag, slot)
    links = links + 1
    item = Items.Find(link)
    same = heldId == id and item ~= nil and item == Store.SlotItem(p, s)
  end
  if same then
    if heldCount ~= count then
      Store.SetCount(p, s, count)
    end
    return "count"
  end
  local itemType, equipType, isIdOnly
  if item then
    itemType, equipType, isIdOnly = Class(item)
  else
    itemType, equipType, isIdOnly = Bags.Class(bag, slot)
  end
  Store.WriteSlot(p, s, link, itemType, equipType, isIdOnly, count)
  return "written"
end

local function OnSlot(bag, slot)
  local p = placeOf[bag]
  if not p then
    return
  end
  local id, count = Bags.Numbers(bag, slot)
  local what = Refresh(p, bag, slot, id, count)
  Logger.Detail("slot: bag %d slot %d: item %d x%d, %s", bag, slot, id, count, what)
end

function Live.Start()
  Bags.OnSlot(OnSlot)
end

local function Open(state, i)
  local bag = state.bag[i]
  state.p, state.size, state.slot = Store.OpenLive(state.kind[i], state.owner[i]), Bags.Size(bag), nil
  if not placeOf[bag] then
    Bags.Attend(bag)
  end
  if Bags.SlotsAreIds(bag) then
    local map = positionOf[bag] or {}
    for slot in pairs(map) do
      map[slot] = nil
    end
    positionOf[bag], positions[bag], highest[bag] = map, 0, nil
  end
  placeOf[bag], whole[bag] = state.p, false
  state.places, state.filled = (state.places or 0) + 1, state.filled or {}
  state.filled[i] = 0
end

function Live.ReadStep(state)
  local done = 0
  state.at, state.slots = state.at or 1, state.slots or 0
  while done < Live.READ_SLOTS do
    local i = state.at
    local bag = state.bag[i]
    if not bag then
      return true
    end
    if not state.p then
      Open(state, i)
    end
    local slot = Bags.Next(bag, state.slot, state.size)
    if slot then
      local id, count = Bags.Numbers(bag, slot)
      Refresh(state.p, bag, slot, id, count)
      if count > 0 then
        state.filled[i] = state.filled[i] + 1
      end
      state.slot, state.slots, done = slot, state.slots + 1, done + 1
    else
      Store.EndReading(state.p)
      whole[bag], state.p, state.at = true, nil, i + 1
    end
  end
  return false
end

function Live.CheckStep(state)
  local done = 0
  state.at, state.slots, state.differed = state.at or 1, state.slots or 0, state.differed or 0
  while done < Live.CHECK_SLOTS do
    local bag = state.bag[state.at]
    if not bag then
      return true
    end
    local p = whole[bag] and placeOf[bag]
    if p and not state.size then
      state.size = Bags.Size(bag)
    end
    local slot = p and Bags.Next(bag, state.slot, state.size)
    if slot then
      local id, count = Bags.Numbers(bag, slot)
      local s = Position(bag, slot, false)
      local heldId, heldCount
      if s then
        heldId, heldCount = Store.Slot(p, s)
      end
      if heldId ~= (count > 0 and id or nil) or (count > 0 and heldCount ~= count) then
        state.differed = state.differed + 1
        Refresh(p, bag, slot, id, count)
      end
      state.slot, state.slots, done = slot, state.slots + 1, done + 1
    else
      state.at, state.slot, state.size = state.at + 1, nil, nil
    end
  end
  return false
end

function Live.Leave(bag)
  if placeOf[bag] then
    Bags.Unattend(bag)
  end
  placeOf[bag], whole[bag], positionOf[bag] = nil, nil, nil
end

local frozen = {}

local function FreezeStep()
  return Arrival.FreezeStep(Live.FREEZE_SLOTS)
end

local function Frozen(_, outcome)
  local n = Store.FrozenKeys(frozen)
  if n > 0 or outcome ~= "done" then
    AI.Log("frozen: %d place(s)%s%s", n, n > 0 and ": " or "", table.concat(frozen, ", ", 1, n))
    if outcome ~= "done" then
      AI.Log("frozen: the job ended %s", outcome)
    end
  end
end

function Live.Freeze()
  Jobs.Start("freeze", { FreezeStep }, Frozen)
end

AI.Live = Live
