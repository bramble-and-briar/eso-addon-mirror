-- Visit: a visit to an owned house (design section 5, "When a place is live", and 8.3). From an arrival inside an
-- owned house until the next departure, the ten storage bags and the Furnishing Vault are live places (read whole
-- on the runner, then kept by their slot events) and the placed furnishings are read over frames into the visit's
-- map, a link each, kept by the placed and removed events. At the departure the storage places are closed (frozen
-- on the runner); the house's frozen form is built from the map once it changed and work is idle, and at the end.
-- Outside a house the game reads 0 for storage, and nothing reads it there: its handlers live for the visit only.
-- A reading or walk the player left before it ended is let go, and the place keeps its saved form (Store.Abandon).
--
--   Visit.Begin(houseId)     at an arrival in an owned house: the visit's job started
--   Visit.End()              at the departure (EVENT_PLAYER_DEACTIVATED)
--   Visit.Idle()             once a frame: the house frozen once it changed, SETTLE_MS have passed and no job runs
local AI = AllInventories
local Store, Kinds = AI.Store, AI.Kinds
local Bags, Houses, Frame, Logger = AI.Bags, AI.Houses, AI.Frame, AI.Logger
local Jobs, Live = AI.Jobs, AI.Live

local Visit = {}

-- Furnishings walked a step: one to three game calls each (the next id, its link, its class for an item met first).
Visit.WALK_FURNISHINGS = 40
-- A burst of placements in the housing editor is let end before the house is packed again (chosen, not measured).
Visit.SETTLE_MS = 5000

local BAGS, KINDS = {}, {}
for i, bag in ipairs(Bags.STORAGE) do
  BAGS[i], KINDS[i] = bag, Kinds.STORAGE
end
BAGS[#BAGS + 1], KINDS[#KINDS + 1] = Bags.VAULT, Kinds.VAULT

local visit = { placed = 0, removed = 0, furnishings = 0 }
local frames = 0

local function Add(furnitureId)
  local link = Houses.Link(furnitureId)
  if link then
    local itemType, equipType, idOnly = Live.LinkClass(link)
    Store.AddFurnishing(visit.p, Houses.Key(furnitureId), link, itemType, equipType, idOnly)
    return true
  end
end

local function Placed(furnitureId)
  if visit.p and Add(furnitureId) then
    visit.placed, visit.changedAt = visit.placed + 1, Frame.Clock()
  end
end

local function Removed(furnitureId)
  if visit.p then
    Store.RemoveFurnishing(visit.p, Houses.Key(furnitureId))
    visit.removed, visit.changedAt = visit.removed + 1, Frame.Clock()
  end
end

local function Begin(state)
  state.bag, state.kind, state.owner, state.pool, state.frames = BAGS, KINDS, BAGS, Logger.Pool(), frames
  visit.p = Store.OpenHouse(visit.houseId)
  Houses.OnPlaced(Placed)
  Houses.OnRemoved(Removed)
  return true
end

local function Walk()
  for _ = 1, Visit.WALK_FURNISHINGS do
    local id = Houses.NextFurniture(visit.last)
    if not id then
      visit.walked = true
      return true
    end
    if Add(id) then
      visit.furnishings = visit.furnishings + 1
    end
    visit.last = id
  end
  return false
end

local function End(state)
  Store.FreezeHouse(visit.p)
  Live.Freeze()
  local stored, filled = 0, state.filled or {}
  for i = 1, #BAGS - 1 do
    stored = stored + (filled[i] or 0)
  end
  AI.Log("house %d: %d slots read in %d bags, filled: storage %d, vault %d (highest slot id %s); %d furnishings; "
    .. "%d frames, steps %d, longest step %.1f ms, pool %.1f -> %.1f MB", visit.houseId, state.slots or 0,
    state.places or 0, stored, filled[#BAGS] or 0, tostring(Live.HighestSlot(Bags.VAULT) or "none"),
    visit.furnishings, frames - state.frames, state.steps + 1, state.longest, state.pool, Logger.Pool())
  return true
end

local STEPS = { Live.Timed(Begin), Live.Timed(Live.ReadStep), Live.Timed(Walk), Live.Timed(End) }

-- The visit's line is its last step's: any other end (a throw in the reading or the walk, the house left first)
-- is told here.
local function Ended(_, outcome)
  if outcome ~= "done" then
    AI.Log("house %s: the job ended %s", tostring(visit.houseId), outcome)
  end
end

function Visit.Begin(houseId)
  visit.houseId, visit.p, visit.walked, visit.last, visit.changedAt = houseId, nil, false, nil, nil
  visit.placed, visit.removed, visit.furnishings = 0, 0, 0
  Jobs.Start("house", STEPS, Ended)
end

function Visit.End()
  if not visit.houseId then
    return
  end
  Jobs.Stop("house", "left the house")
  Houses.Unattend()
  local unfinished = 0
  for _, bag in ipairs(BAGS) do
    local p = Live.Place(bag)
    if p then
      if Live.Whole(bag) then
        Store.CloseLive(p)
      else
        Store.Abandon(p)
        unfinished = unfinished + 1
      end
      Live.Leave(bag)
    end
  end
  if visit.p and visit.walked then
    Store.EndVisit(visit.p)
  elseif visit.p then
    Store.Abandon(visit.p)
    unfinished = unfinished + 1
  end
  AI.Log("house %d left: %d placed, %d removed%s", visit.houseId, visit.placed, visit.removed,
    unfinished > 0 and (", " .. unfinished .. " place(s) left unfinished keep their saved form") or "")
  visit.houseId, visit.p = nil, nil
  Live.Freeze()
end

function Visit.Idle()
  frames = frames + 1
  if visit.changedAt and visit.walked and Jobs.Count() == 0 and Frame.Clock() - visit.changedAt >= Visit.SETTLE_MS then
    visit.changedAt = nil
    Store.FreezeHouse(visit.p)
    Live.Freeze()
  end
end

AI.Visit = Visit
