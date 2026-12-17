-- Session: a UI load's life as the capture sees it (design sections 6, 8.2, 8.4, 8.6). At the first arrival the
-- session is attached to the saved root and the arrival job runs in the order design section 6 gives: this
-- character's bag and worn gear and the bank read from the game and indexed first, then the pass over the saved
-- places (nothing asked of the game), then whatever is no longer live frozen. The last character's places are found
-- saved as live arrays by the pass and frozen with the rest, which is the whole of a character switch. At a later
-- arrival, and at the game's full update, the live places are checked by numbers only. An arrival inside an owned
-- house begins a visit (Visit), which the next departure ends. Every arrival removes the listings past their
-- expiry (Trade), then runs the reading of the guilds' sales for listings sold (Sold).
--
--   Session.Start(root)        the saved root as the game handed it; the handlers registered
--   Session.Character() -> id  the character played (nil before the first arrival)
--   Session.Last() -> number, steps, longest ms, why   the last arrival job's figures, for /ai
local AI = AllInventories
local Store, Arrival, Kinds, Saved, Items, Postings = AI.Store, AI.Arrival, AI.Kinds, AI.Saved, AI.Items, AI.Postings
local Bags, Characters, Currencies, Guilds, Houses, Logger = AI.Bags, AI.Characters, AI.Currencies, AI.Guilds,
  AI.Houses, AI.Logger
local Jobs, Live, Visit, Trade, Sold = AI.Jobs, AI.Live, AI.Visit, AI.Trade, AI.Sold

local Session = {}

-- Saved records the pass indexes a step (a step is at least one whole place): the core measured the pass at
-- 51 ms for 56,865 postings at an account's maximum here, so 100 records is about 0.1 ms here, a step well inside
-- the frame's share at the bench's factor of 13 for the console.
Session.PASS_RECORDS = 100

local root, character, arrivals, why = nil, nil, 0, nil
local last = { number = 0, steps = 0, longest = 0, why = "none" }
local owners = {}
local LIVE_BAGS = { Bags.BACKPACK, Bags.WORN, Bags.BANK, Bags.SUBSCRIBER_BANK }
local LIVE_KINDS = { Kinds.BAG, Kinds.WORN, Kinds.BANK, Kinds.BANK }

function Session.Character() return character end
function Session.Last() return last.number, last.steps, last.longest, last.why end

local Timed = Live.Timed

local function Begin(state)
  state.number, state.why, state.pool, state.links = arrivals, why, Logger.Pool(), Live.Links()
  state.bag, state.kind, state.owner = LIVE_BAGS, LIVE_KINDS, owners
  return true
end

-- The game's lists of the account's characters and guilds as read at the first arrival, and how many each held.
local ids, guilds, numCharacters, numGuilds = {}, {}, 0, 0

local function Fill(set, count, at)
  for k in pairs(set) do
    set[k] = nil
  end
  for i = 1, count do
    set[at(i)] = true
  end
  return count
end

-- At login: the places of characters and guilds the account no longer has dropped (design 8.6), and the amounts
-- the character holds written. A list that read 0 drops nothing: nothing shows the game's lists whole at the first
-- arrival, and one short read would delete every other character's or guild's saved places for good.
local function Login()
  local p = Store.NextPlace()
  while p do
    local kind, owner = Store.Info(p)
    if (kind == Kinds.CHARACTER and numCharacters > 0 and not ids[owner])
      or (kind == Kinds.LISTED and numGuilds > 0 and not guilds[owner]) then
      Store.DropPlace(p)
      if kind == Kinds.CHARACTER then
        Store.DropCurrencies(owner)
      end
      AI.Log("dropped: %s %s, gone from the account's %s", Kinds.NAME[kind], tostring(owner),
        kind == Kinds.CHARACTER and "characters" or "guilds")
    end
    p = Store.NextPlace(p)
  end
  for t = Currencies.FIRST, Currencies.LAST do
    local amount = Currencies.Held(t)
    if amount then
      Store.WriteCurrency(character, t, amount)
    end
  end
  return true
end

local function Pass()
  return Arrival.Step(Session.PASS_RECORDS)
end

local function End(state)
  local pool = Logger.Pool()
  if state.why == "load" then
    local filled = state.filled or {}
    AI.Log("arrival %d (load): places read %d, slots %d (filled: bag %d, worn %d, bank %d, subscriber bank %d), links "
      .. "read %d, steps %d, longest step %.1f ms, pool %.1f -> %.1f MB, heap %.0f KB; ready %s, %d items, %d postings, "
      .. "%d listings expired", state.number, state.places or 0, state.slots or 0, filled[1] or 0, filled[2] or 0,
      filled[3] or 0, filled[4] or 0, Live.Links() - state.links, state.steps + 1, state.longest, state.pool, pool,
      Logger.Heap(), tostring(Store.Ready()), Items.Count(), (Postings.Live()), state.expired or 0)
  else
    AI.Log("arrival %d (%s): checked %d slots by numbers, %d differed, %d links read, steps %d, longest step %.1f ms, "
      .. "pool %.1f -> %.1f MB, %d listings expired", state.number, state.why, state.slots or 0, state.differed or 0,
      Live.Links() - state.links, state.steps + 1, state.longest, state.pool, pool, state.expired or 0)
  end
  last.number, last.steps, last.longest, last.why = state.number, state.steps + 1, state.longest, state.why
  Live.Freeze()
  return true
end

local FIRST = { Timed(Begin), Timed(Login), Timed(Live.ReadStep), Timed(Pass), Timed(Trade.ExpireStep), Timed(End) }
local LATER = { Timed(Begin), Timed(Trade.ExpireStep), Timed(Live.CheckStep), Timed(End) }

local function Ended(_, outcome, state)
  if outcome ~= "done" then
    AI.Log("arrival %d (%s): the job ended %s", state.number or arrivals, tostring(state.why), outcome)
  end
end

local function Check(reason)
  if not Jobs.Running("arrival") then
    why = reason
    Jobs.Start("arrival", LATER, Ended)
  end
end

local function Attach()
  character = Characters.Current()
  local found = root.format
  local world = Characters.World()
  Store.Attach(root, world, character)
  owners[1], owners[2], owners[3], owners[4] = character, character, Bags.BANK, Bags.SUBSCRIBER_BANK
  local places, p = 0, Store.NextPlace()
  while p do
    places, p = places + 1, Store.NextPlace(p)
  end
  numCharacters = Fill(ids, Characters.Count(), Characters.IdAt)
  numGuilds = Fill(guilds, Guilds.Count(), Guilds.IdAt)
  AI.Log("load: build %d (screen %s), saved format %s%s, "
    .. "megaserver %s, character %s, %d saved places, the game lists %d characters and %d guilds%s, pool %.1f MB; "
    .. "LibSalesHistory %s",
    Logger.Build(), tostring(root.screen or "on"), tostring(found), found == Saved.FORMAT and "" or (" replaced by format " .. Saved.FORMAT),
    world, character, places, numCharacters, numGuilds,
    (numCharacters == 0 or numGuilds == 0) and " (a list of 0 drops nothing)" or "", Logger.Pool(), Sold.Found())
end

local function Arrived()
  arrivals = arrivals + 1
  if arrivals == 1 then
    Attach()
    why = "load"
    Jobs.Start("arrival", FIRST, Ended)
  else
    Check("travel")
  end
  Sold.Run()
  local houseId = Houses.Owned()
  if houseId then
    Visit.Begin(houseId)
  end
end

function Session.Start(savedRoot)
  root = savedRoot
  Characters.OnArrived(Arrived)
  Characters.OnLeaving(Visit.End)
  Bags.OnFullUpdate(function()
    if character then
      Check("full update")
    end
  end)
  Currencies.OnChange(function(currencyType, amount)
    if character then
      Store.WriteCurrency(character, currencyType, amount)
    end
  end)
end

AI.Session = Session
