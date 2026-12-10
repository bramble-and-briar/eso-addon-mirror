-- Search: a page of a trader's results that no scan asked for (the player's own search, or the add-on's search
-- of one item) is read for what it shows. Each such page is one read of its own (facts/Reads): it adds the
-- listings not known and, as a rule, proves nothing gone.
--
-- A search proves a listing gone only where the record alone decides that it would have shown it: the add-on's
-- own search of one item (TradingHouse.SearchItem), no range set beside the item's own filters, its first page
-- its only page, the search and the store unchanged, and the item of one kind only (the game's filters for a
-- link are of that link's form: where the item has other forms, the search could hide a listing of it). Then the
-- read is of that item alone and ends with the proof: the item's listings it did not show went, and the trader
-- keeps the sighting (when, and the lowest price for one). Every other search of one item leaves the sighting
-- alone, and any other search nothing but its listings.
--
--   Search.Item(link) -> true or false   sends the game's own search of one item at the trader that is open
-- A page of the add-on's own that lands after what asked for it ended (TradingHouse.Unawaited: a scan or a buy
-- he backed out of; James, 20:41, "it's as if our market screen was still there but invisible") is not read: no
-- one awaits it, and src/features/trader/Stock.lua gives his list back from it. One he paged to himself while a
-- stopped scan can still go on reading its read (Scan.Kept) is left to that scan: a read of its own would end it.
--
--   "search read" (guildId, page, new, known, proved, item, search)
--                              a page was taken in, and its read is over: how many of its listings were not known
--                              before and how many were; proved: the read ended with the proof (what the item's
--                              search did not show, went); item: the item searched for, where it was a search of
--                              one; search: the search's identity (TradingHouse.Search)
--   "search not read" (search, why)   a page of that search that came was not read, and why: "the page before it
--                              was still being taken", "another read was being written", "a scan began". Every page
--                              Search takes up ends in one of the two
--
-- The step "search: keep the Browse filters": listed before a flow's own search of an item, it keeps the Browse
-- tab's filters as they stand (TradingHouse.KeepFilters) and puts them back as that flow ends
-- (TradingHouse.PutFiltersBack: not over a search of his made since, nor at another visit); before that, an item
-- search of the add-on's that the game still holds unsent is withdrawn (TradingHouse.Withdraw). The game's category
-- filter goes back with the name and the price range: its LoadFromTable is the game's (the stand-in models the
-- name and the price range only).
--
-- A page that comes while the page before it is still being taken, or while another read is being written for
-- longer than WAIT_FRAMES, is not read: one line in the log says so. It could only have added.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Flow = GM.Flow
local Work = GM.Work
local TradingHouse = GM.TradingHouse
local Saved = GM.Saved
local Items = GM.Items
local Reads = GM.Reads
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local TraderPage = GM.TraderPage
local Scan = GM.Scan

local Search = {}

local WAIT_FRAMES = 600

Signal.Declare("search read")
Signal.Declare("search not read")

local job = nil
local seen = {}
-- The page being read: one table used again by each.
local s = {}

local function Done()
  job = nil
end

local function Begin()
  for k in pairs(seen) do
    seen[k] = nil
  end
  Reads.Begin(s.guildId, s.guildName, Clock.Seconds(), TraderPage.Me(), s.scope)
  s.phase = "take"
end

-- The page's listings taken and the page closed; then the read ended, with the proof where it may prove.
local function Take(deadlineMs)
  if not Reads.Gather(deadlineMs) or not TraderPage.Take(seen, deadlineMs) then
    return false
  end
  local trader = Traders.Number(s.guildId)
  local _, _, before = Traders.Info(trader)
  Reads.Page(s.more)
  local _, _, after = Traders.Info(trader)
  s.new = after - before
  local now = Clock.Seconds()
  local same = (TradingHouse.Search()) == s.search and TradingHouse.Open() == s.guildId
  local proof = s.scope and Saved.Whole(not s.more, s.page == 0, s.plain, same) or nil
  if Reads.End(now, proof, TraderTable.Rank, TraderTable.Near) then
    s.phase = "end"
    return false
  end
  local lowest = s.item and TraderPage.Lowest(s.link)
  if lowest then
    Traders.Sighted(trader, s.item, now, lowest)
    Saved.Flush()
  end
  return true
end

local function Step(_, deadlineMs)
  if s.phase == "wait" then
    if Flow.Running(Scan.FLOW) then
      Signal.Emit("search not read", s.search, "a scan began")
      return true       -- (a scan began meanwhile: the page in hand is its own now)
    end
    if Reads.Open() then
      s.waited = s.waited + 1
      if s.waited > WAIT_FRAMES then
        Log.Add("capture", "a page of a search was not read: another read was being written")
        Signal.Emit("search not read", s.search, "another read was being written")
        return true
      end
      return false
    end
    Begin()
  end
  if s.phase == "take" and not Take(deadlineMs) then
    return false
  end
  if s.phase == "end" and not Reads.EndStep(deadlineMs) then
    return false
  end
  Signal.Emit("search read", s.guildId, s.page, s.new, TraderPage.Taken() - s.new + TraderPage.Passed(), s.phase == "end", s.item,
    s.search)
  return true
end

Signal.On("page came", function(search, page, slots, more)
  local guildId, guildName = TradingHouse.Open()
  local _, kind, plain = TradingHouse.Search()
  if not guildId or Flow.Running(Scan.FLOW) or Scan.Kept(search) or TradingHouse.Unawaited() then
    return
  end
  if job then
    Log.Add("capture", "a page of a search was not read: the page before it was still being taken")
    Signal.Emit("search not read", search, "the page before it was still being taken")
    return
  end
  local link = kind == TradingHouse.ITEM and TradingHouse.Item() or nil
  local item = link and Items.Find(link) or nil
  s.search, s.guildId, s.guildName, s.page, s.more, s.plain = search, guildId, guildName, page, more, plain == true
  s.link, s.item, s.scope, s.phase, s.waited, s.new = link, item, nil, "wait", 0, 0
  if item and plain == true and page == 0 and not more and Items.Kinds(item) == 1 then
    s.scope = item
  end
  TraderPage.Copy()
  job = Work.Add({ name = "search: a page", rank = Work.FRESH, step = Step, done = Done })
end)

function Search.Item(link)
  if Flow.Running(Scan.FLOW) then
    Scan.Stop("his search")
  end
  return TradingHouse.SearchItem(link)
end

-- A flow that sends the add-on's own search of an item lists this step before it: the Browse tab's filters are
-- kept, and put back as the flow ends, however it ends.
Flow.Step("search: keep the Browse filters", function(flow)
  local kept = TradingHouse.KeepFilters()
  if kept then
    Flow.Took(flow, TradingHouse.PutFiltersBack, kept)
  end
  -- (and, given back first as it ends, its search not yet sent: withdrawn, so it never goes out after it)
  Flow.Took(flow, TradingHouse.Withdraw, TradingHouse.ITEM)
  return Flow.NEXT
end)

GM.Search = Search
