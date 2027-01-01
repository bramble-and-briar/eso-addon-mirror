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
-- alone, and any other search but the one below nothing but its listings.
--
-- A search with no filters whose first page is its only page showed the whole store, however few its listings or
-- none: its read ends whole (the four proofs of Saved.Whole, a scan's own), so the trader's last full scan is then.
-- At a guild store opened from a banker nothing scans by itself, and an empty store's results are never active, so
-- they hold no Scan Trader to press: his empty search is the one full scan such a store can have there.
--
--   Search.Item(link, cheapest) -> true or false   sends the game's own search of one item at the trader that is open
--                                        (TradingHouse.SearchItem's order); a scan under way is stopped
--   Search.Saved(search) -> true or false   the same of a saved search (TradingHouse.SearchSaved): its pages prove nothing
--   Search.Reading(search) -> job or nothing   the job (work/Work) that reads the page of that search that came, until it
--                                        ends: what waits for "search read" awaits it. Nothing: no read of it is under way
-- A page of the add-on's own that lands after what asked for it ended (TradingHouse.Unawaited: a scan or a buy
-- he backed out of; James, 20:41, "it's as if our market screen was still there but invisible") is not read: no
-- one awaits it, and src/features/trader/Stock.lua gives his list back from it.
--
-- A page that comes at a trader whose stopped scan can be taken up (capture/TakeUp's one rule) is no read of its own:
-- it is taken into that scan's read beside its own pages (TakeUp.Beside, TakeUp.Take), adds what it shows and proves
-- nothing, so the take-up can go on and end whole. A search of one item read so proves none of its listings gone:
-- the take-up's whole end does.
--
--   "search read" (guildId, page, new, known, proved, item, search)
--                              a page was taken in, and its read is over: how many of its listings were not known
--                              before and how many were; proved: the read ended with the proof (what the item's
--                              search, or the store's one page, did not show, went); item: the item searched for,
--                              where it was a search of one; search: the search's identity (TradingHouse.Search)
--   "search not read" (search, why)   a page of that search that came was not read, and why: "the page before it
--                              was still being taken", "another read was being written", "a scan began", "the trader
--                              scans were being forgotten" (facts/Forget: no read opens while it runs), "its taking
--                              failed". Every page
--                              Search takes up ends in one of the two
--
-- The step "search: keep the Browse filters": listed before a flow's own search of an item, it keeps the Browse
-- tab's filters as they stand (TradingHouse.KeepFilters) and puts them back as that flow ends, or at the step
-- "search: put the Browse filters back" where the flow lists it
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
local TakeUp = GM.TakeUp
local Forget = GM.Forget

local Search = {}

local WAIT_FRAMES = 600

Signal.Declare("search read")
Signal.Declare("search not read")

local job = nil
local seen = {}
-- The page being read: one table used again by each.
local s = {}

local function Done(_, reason)
  job = nil
  if reason == "failed" then
    -- (its work threw: the read it opened is ended, proving nothing, or no other read would open again)
    if s.phase == "take" and s.beside then
      Reads.Aside()
    elseif s.phase == "take" and Reads.Open() == s.guildId and not Flow.Running(Scan.FLOW) then
      Reads.End(Clock.Seconds(), nil)
    end
    Signal.Emit("search not read", s.search, "its taking failed")
  end
end

local function Begin()
  s.phase = "take"
  s.beside = TakeUp.Beside(s.guildId)
  if s.beside then
    s.scope = nil
  else
    for k in pairs(seen) do
      seen[k] = nil
    end
    Reads.Begin(s.guildId, s.guildName, Clock.Seconds(), TraderPage.Me(), s.scope)
  end
end

-- The page's listings taken and the page closed; then the read ended, with the proof where it may prove. A page
-- read beside a stopped scan's read is taken into it and closed, and the read kept as it was (TakeUp.Take).
local function Take(deadlineMs)
  local trader = Traders.Number(s.guildId)
  if s.beside then
    if not TakeUp.Take(deadlineMs) then
      return false
    end
  elseif not Reads.Gather(deadlineMs) or not TraderPage.Take(seen, deadlineMs) then
    return false
  else
    Reads.Page(s.more)
  end
  s.new = TraderPage.New()
  local now = Clock.Seconds()
  local same = (TradingHouse.Search()) == s.search and TradingHouse.Open() == s.guildId
  local proof = (s.scope or s.store) and Saved.Whole(not s.more, s.page == 0, s.plain, same) or nil
  if not s.beside and Reads.End(now, proof, TraderTable.Rank, TraderTable.Near) then
    s.phase = "end"
    if s.store then
      TakeUp.Clear(s.guildId)     -- (read whole: a scan stopped here before has nothing left to take up)
    end
    return false
  end
  -- (a later page holds the dearer ones: the lowest of it is not the item's here)
  local lowest = s.item and s.page == 0 and TraderPage.Lowest(s.link)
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
    if Reads.Ending() then
      Reads.EndStep(deadlineMs)  -- (a read's end in steps: this page waits for it, and helps it on)
    end
    if Reads.Open() then
      s.waited = s.waited + 1
      if s.waited > WAIT_FRAMES then
        Signal.Emit("search not read", s.search, "another read was being written")
        return true
      end
      return false
    end
    if Forget.Running() then
      Signal.Emit("search not read", s.search, "the trader scans were being forgotten")
      return true
    end
    Begin()
  end
  if s.phase == "take" and not Take(deadlineMs) then
    return false
  end
  if s.phase == "end" and not Reads.EndStep(deadlineMs) then
    return false
  end
  if s.phase == "end" and s.store then
    Log.Add("scan S01", "%s: read whole by a search with no filters, its one page holding %s listing(s); %s of the listings "
      .. "were not known before", s.guildName, s.slots, s.new)
  end
  Signal.Emit("search read", s.guildId, s.page, s.new, TraderPage.Taken() - s.new + TraderPage.Passed(), s.phase == "end", s.item,
    s.search)
  return true
end

Signal.On("page came", function(search, page, slots, more)
  local guildId, guildName = TradingHouse.Open()
  local _, kind, plain = TradingHouse.Search()
  if not guildId or Flow.Running(Scan.FLOW) or TradingHouse.Unawaited() then
    return
  end
  if job then
    Signal.Emit("search not read", search, "the page before it was still being taken")
    return
  end
  local link = kind == TradingHouse.ITEM and TradingHouse.Item() or nil
  local item = link and Items.Find(link) or nil
  s.search, s.guildId, s.guildName, s.page, s.more, s.plain = search, guildId, guildName, page, more, plain == true
  s.link, s.item, s.scope, s.phase, s.waited, s.new = link, item, nil, "wait", 0, 0
  s.store, s.slots = kind ~= TradingHouse.ITEM and plain == true and page == 0 and not more, slots
  -- (the game's search of an item asks for its link's quality too: of an item known in one kind, a search by another kind's
  -- link, as the Short List may hold one, says nothing of that one)
  if item and plain == true and page == 0 and not more and Items.Kinds(item) == 1 and Items.Link(item, 1) == link then
    s.scope = item
  end
  TraderPage.Copy()
  job = Work.Add({ name = "search: a page", rank = Work.FRESH, step = Step, done = Done })
end)

-- He bought a listing of the page while its copy waited to be taken: it is not taken in as standing.
Signal.On("purchase answered", function(bought, guildId, _, _, _, _, _, id)
  if bought and job and guildId == s.guildId and id ~= nil then
    TraderPage.Bought(id)
  end
end)

function Search.Item(link, cheapest)
  if Flow.Running(Scan.FLOW) then
    Scan.Stop("his search")
  end
  return TradingHouse.SearchItem(link, cheapest)
end

function Search.Saved(search)
  if Flow.Running(Scan.FLOW) then
    Scan.Stop("his search")
  end
  return TradingHouse.SearchSaved(search)
end

function Search.Reading(search)
  return s.search == search and job or nil
end

-- A flow that sends the add-on's own search of an item lists this step before it: the Browse tab's filters are
-- kept, and put back as the flow ends, however it ends. Begun while another such flow runs (Buy in the middle of the Short
-- List's round), it keeps what that one kept: the tab holds that one's search now, and not his filters.
local held = { kept = nil, flows = 0 }

local function FiltersBack(kept)
  TradingHouse.PutFiltersBack(kept)
  if held.kept == kept then
    held.flows = held.flows - 1
    held.kept = held.flows > 0 and kept or nil
  end
end

Flow.Step("search: keep the Browse filters", function(flow, context)
  local search, kind = TradingHouse.Search()
  local theirs = held.kept and held.kept.guildId == TradingHouse.Open() and (kind ~= TradingHouse.OTHER or held.kept.search == search)
  if not theirs then
    held.kept, held.flows = TradingHouse.KeepFilters(), 0
  end
  held.flows = held.flows + 1
  context.filtersKept = held.kept and Flow.Took(flow, FiltersBack, held.kept) or nil
  -- (and, given back first as it ends, its search not yet sent: withdrawn, so it never goes out after it)
  context.itemWithdrawn = Flow.Took(flow, TradingHouse.Withdraw, TradingHouse.ITEM)
  return Flow.NEXT
end)

-- A flow that goes on to search the store after its searches of an item (the arrival: the Shopping List's round,
-- then the scan) lists this step between: what the step above took is given back now, not as the flow ends, so the
-- filters put back are on the Browse tab before the store's search is sent (which clears them), never after it.
Flow.Step("search: put the Browse filters back", function(flow, context)
  Flow.Give(flow, context.itemWithdrawn)
  Flow.Give(flow, context.filtersKept)
  return Flow.NEXT
end)

GM.Search = Search
