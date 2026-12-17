-- Sold: a listing of the account's taken off its guild's listings when the game's own store of that guild's sales
-- shows it sold. The add-on asks the game for no history: LibSalesHistory, where installed, fills the store and
-- says how far back it is whole (game/SalesHistory.lua). A guild's store is read only where the library says it is
-- whole from where reading begins to now; without the library, or where it does not say whole, nothing is taken
-- off and a listing sold stays counted as before (Trade: until its guild's listings are read again or it expires).
--
-- The rule is Guild Market's for the same question (guild-market src/features/journal/Matching.lua:17-28, :292-304;
-- capture/History.lua:89-94, :136-140), over All Inventories' own facts:
--   a sale of his  an event of the guild's trader history, not redacted, with a link and a quantity and price above
--                  0, whose seller is the account: compared without a leading "@" on either and without case, as
--                  Guild Market's Text.SameAccount (the history names him without the "@")
--   it ends        one listing of that guild of the same item (Items.Find of the sale's link is the listing's item,
--                  the one test of sameness every count uses), the same count and the same price (both for the whole
--                  stack), seen standing at or before the sale: a listing on his list at `seen` had not sold before
--                  it, so an earlier sale was another listing's. Of several alike, the one seen first (then the first
--                  in the list). One sale ends one listing
--   once           the store keeps its sales, so each guild's place keeps the last sale read (Store.SoldMark: its
--                  time and event id) and a later run reads only past it. Reading begins at the later of that mark
--                  and the guild's oldest listing seen, and only where the library says whole from there to now
-- Sales are read oldest first, as Guild Market orders them, Sold.EVENTS_STEP a step at most.
--
-- When: a job, "sold", run at every arrival (started after the arrival's own job, so the listings past their time
-- are gone first) and whenever the library tells that a guild's store may have moved; told while under way, the job
-- reads again before it ends. Nothing runs each frame but the job's steps.
--
--   Sold.Start()            at the add-on's load: the library's callback registered where it is installed
--   Sold.Found() -> text    what was found of the library at the load (Session's load line)
--   Sold.Run()              a run of the job (Session, at every arrival)
--   Sold.EVENTS_STEP        events read a step at most
local AI = AllInventories
local Store, Items, Link, Kinds = AI.Store, AI.Items, AI.Link, AI.Kinds
local Jobs, Trader, GuildHistory, SalesHistory = AI.Jobs, AI.Trader, AI.GuildHistory, AI.SalesHistory

local Sold = {}

-- Guild Market's step of the same reading of the same store (capture/History.lua:16, :57: SLICE_EVENTS 100, about
-- 3 ms a step on the console there).
Sold.EVENTS_STEP = 100

local NAME = "sold"
local AT, UPPER_A, UPPER_Z = 64, 65, 90
local byte = string.byte

local me = nil            -- the account's name past its "@", in lower case (read as first needed)
local attached = false    -- an arrival has attached the store: before it there are no listings to read
local again = false       -- the library told while a run was under way

-- Whether the history's name for a seller is the account (Guild Market's Text.SameAccount). Makes no text.
local function IsMe(name)
  if type(name) ~= "string" then
    return false
  end
  local i = byte(name, 1) == AT and 1 or 0
  local n = #name - i
  if n < 1 or n ~= #me then
    return false
  end
  for k = 1, n do
    local c = byte(name, i + k)
    if c >= UPPER_A and c <= UPPER_Z then
      c = c + 32
    end
    if c ~= byte(me, k) then
      return false
    end
  end
  return true
end

-- The listing a sale of his ends (the file's top comment): its index in the guild's place, or nil.
local function Ended(p, link, quantity, price, time)
  local item = Items.Find(link)
  if not item then
    return nil
  end
  local best, bestSeen = nil, nil
  for k = 1, Store.NumListings(p) do
    local count, listed, _, seen = Store.Listing(p, k)
    if count == quantity and listed == price and seen <= time and Store.ListingItem(p, k) == item
        and (not bestSeen or seen < bestSeen) then
      best, bestSeen = k, seen
    end
  end
  return best
end

-- The guilds with listings, the run's figures zeroed.
local function Begin(state)
  again = false
  local guilds, p = {}, Store.NextPlace()
  while p do
    local kind, owner = Store.Info(p)
    if kind == Kinds.LISTED and Store.NumListings(p) > 0 then
      guilds[#guilds + 1] = owner
    end
    p = Store.NextPlace(p)
  end
  state.guilds, state.at, state.from, state.after = guilds, 1, nil, nil
  state.read, state.his, state.taken, state.whole = state.read or 0, state.his or 0, state.taken or 0,
    state.whole or 0
  return true
end

-- Where the guild's reading begins (the later of its mark and its oldest listing seen), into state; false where
-- the library does not say the store whole from there to now.
local function Open(state, p, guildId)
  local markTime, markId = Store.SoldMark(p)
  local from, after = markTime, markId
  for k = 1, Store.NumListings(p) do
    local _, _, _, seen = Store.Listing(p, k)
    if k == 1 or seen < from then
      from = seen
    end
  end
  if from <= markTime then
    from, after = markTime, markId
  else
    after = 0
  end
  if not SalesHistory.IsWhole(guildId, from) then
    return false
  end
  if not me then
    local name = GuildHistory.Me() or ""
    me = string.lower(byte(name, 1) == AT and string.sub(name, 2) or name)
  end
  state.from, state.after, state.whole = from, after, state.whole + 1
  return true
end

-- One sale read: a listing taken off where it ends one.
local function Take(state, p, guildId, index)
  local id, time, seller, link, quantity, price, redacted = GuildHistory.Sale(guildId, index)
  if time < state.from or time == state.from and id <= state.after then
    return false
  end
  state.from, state.after, state.read = time, id, state.read + 1
  if redacted or not IsMe(seller) or type(link) ~= "string" or not (quantity and quantity > 0 and price
      and price > 0) then
    return true
  end
  state.his = state.his + 1
  local k = Ended(p, link, quantity, price, time)
  if k then
    Store.RemoveListing(p, k)
    state.taken = state.taken + 1
    AI.Log("listing sold: guild %d, item %d x%d at %d, sold at %d", guildId, Link.Id(link) or 0, quantity, price,
      time)
  end
  return true
end

-- A step of the guild's reading, oldest first: true when it has read to now. The mark moves with every step, in
-- the same table as the listings it took off, so a reload between steps reads nothing twice.
local function Read(state, p, guildId)
  local newest, oldest = GuildHistory.Range(guildId, Trader.Now(), state.from)
  if not newest then
    return true
  end
  local index, read = oldest, 0
  while index >= newest and read < Sold.EVENTS_STEP do
    if Take(state, p, guildId, index) then
      read = read + 1
    end
    index = index - 1
  end
  Store.SetSoldMark(p, state.from, state.after)
  return index < newest
end

local function Walk(state)
  local guildId = state.guilds[state.at]
  if not guildId then
    if again then
      return not Begin(state)
    end
    return true
  end
  local p = Store.Place(Kinds.LISTED, guildId)
  if not p or not state.from and not Open(state, p, guildId) or Read(state, p, guildId) then
    state.at, state.from, state.after = state.at + 1, nil, nil
  end
  return false
end

local STEPS = { Begin, Walk }

local function Done(_, outcome, state)
  if outcome ~= "done" then
    AI.Log("sold: the job ended %s", outcome)
  elseif state.read > 0 then
    AI.Log("sold: %d guilds read whole, %d sales read, %d of them his, %d listings taken off", state.whole,
      state.read, state.his, state.taken)
  end
end

function Sold.Run()
  attached = true
  if not Jobs.Start(NAME, STEPS, Done) then
    again = true
  end
end

local function Told()
  if attached then
    Sold.Run()
  end
end

local found = "not looked for"

function Sold.Start()
  found = SalesHistory.OnGuild(Told)
end

function Sold.Found()
  return found
end

AI.Sold = Sold
