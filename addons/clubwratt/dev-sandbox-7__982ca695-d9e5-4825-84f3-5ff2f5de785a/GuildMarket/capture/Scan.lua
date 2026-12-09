-- Scan: the reading of a guild trader page by page, newest listings first, as a flow other flows can hold.
--
-- A scan is one read of the trader (facts/Reads): it begins the read, takes each page in, and ends the read with
-- the proof that it was whole, or without it. Only a read ended with the proof writes anything as gone; every
-- other scan adds the listings it saw and proves nothing.
--
--   Scan.FLOW                  "scan": the flow's name. A flow that needs the trader for a moment (a purchase)
--                              holds it between two pages:
--                                Flow.Hold(Scan.FLOW); Flow.Took(flow, Flow.Release, Scan.FLOW)
--                              A held scan finishes the page it is taking and asks for no page until released;
--                              it goes on in the same read, so it can still end whole
--   Scan.Start(asked) -> flow, or nothing and why
--                              begins a scan of the trader that is open. `asked`: the player asked for it (a
--                              screen's button); without it a scan begins only while the player has started no
--                              search of his own this visit. Refused: "no trader", "his search", "running", "a
--                              read is open" (the last scan's end is being written, or a search is being read),
--                              and whatever the flow's first step ends as ("no room", "filters")
--   Scan.Stop(why)             ends the scan under way; what it read is kept
--   Scan.ByItself(on)          whether a scan begins by itself as a trader opens (it does until told otherwise;
--                              never at a trader of a guild the player is in)
--   Scan.Arrival(fn)           a feature that owns the arrival at a trader hands in fn(guildId): wherever a scan
--                              would begin by itself as a trader opens, fn is called in its place, and the
--                              feature calls Scan.Start as its own flow's last step
--   Scan.Running() -> guildId  the guild whose trader is being scanned; nothing where no scan runs
--   Scan.TakeUp() -> page      the page a scan of the trader open would be taken up from, begun now (the first
--                              page is 0); nothing where it would begin at the first page
--   Scan.Resumes(guildId) -> page   the same for a named trader, open or not, while no scan runs: the page its
--                              stopped scan would be taken up from at its next scan (the Scans' "resume")
--   Scan.Progress() -> pages, listings   how many pages the scan under way has taken in and how many listings
--                              of them the read took; nothing where no scan runs
--
-- What it tells:
--   "scan began" (guildId, takenUp, firstPage)     takenUp: it goes on from the page a scan stopped at
--   "scan page" (guildId, page, new, known, more)  a page was taken in: how many of its listings were not known
--                                                  before and how many were; whether the game says more follow
--   "scan ended" (guildId, whole, why, pages, listings)
--                                                  once for each scan begun. whole: the read was proven whole and
--                                                  its end is written (what went, went). Else `why`, one of
--                                                  Scan.WHY's texts or the reason it was stopped with
--
-- Its steps, each registered by name: "scan: begin", "scan: await the page", "scan: take the page", "scan: ask",
-- "scan: wait to ask", "scan: end".
--
-- Begun again or taken up. A scan that stopped short after its second page or later is taken up when the same
-- trader's scan begins again within TAKE_UP_MS: where the search in hand is still its own (the trader was not
-- left, nothing else was searched) it asks for the page it stopped before; else it sends the store's search anew,
-- reads the first page (the newest listings), and goes on from the page it stopped before. Either way it is a
-- read that adds and proves nothing ("taken up"). In every other case a scan begins from the first page and
-- reads on in order. The search is sent with the Browse tab's filters cleared by the tab's own Reset Search.
--
-- The four proofs (Saved.Whole), as this file fills them:
--   the last page said no more   the highest page taken in order said itself that no page follows; an answer with
--                                no listing after the first page is never a page taken
--   no page skipped              it began at the first page, every page came in order, and no purchase by the
--                                player took a listing off a page already read (the pages after it move up by
--                                one, and the listing that moved onto a page already read is never shown)
--   unfiltered                   every page was of the add-on's own whole-store search, its filters read as none
--   never changed                the search in hand and the store open are, at its end, the ones it began with
--
-- What stops it: the trader left ("left"), a search not its own ("his search"), a page asked for that the game
-- gave up unsent ("given up": its pending search was cancelled), a page that never comes after
-- TRIES_MOST asks ("no answer"), the pool near its limit ("no room": one line in the log), PAGES_MOST pages, a
-- cancel. However it ends, the read is ended once and "scan ended" is told once.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Flow = GM.Flow
local Work = GM.Work
local Room = GM.Room
local TradingHouse = GM.TradingHouse
local Saved = GM.Saved
local Reads = GM.Reads
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local TraderPage = GM.TraderPage

local Scan = {}

Scan.FLOW = "scan"
Scan.WHY = { "left", "his search", "given up", "no answer", "no room", "too many pages", "an empty answer", "taken up",
  "a page skipped", "a purchase moved the pages", "filtered", "the search changed", "the last page not reached" }

local ANSWER_MS = 20000         -- a page asked for that has neither come nor failed by then is asked for again
local RETRY_MS = 2000           -- after a page did not come, before it is asked for again: this much a try
local GIVEN_UP_MS = 250         -- after a pending page was given up: the trader left is told within this, where it was
local TRIES_MOST = 4            -- times one page is asked for before the scan gives up
local PAGES_MOST = 300
local WORK_MS = 120000          -- the longest a page's taking or a read's gathering may run
-- The bar's word for each kind of work a scan adds.
local LABELS = { gather = "Scanning: known listings", page = "Scanning: taking in a page" }
local TAKE_UP_MS = 600000
local BEGIN_MB, PAGE_MB = 2, 0.5

Signal.Declare("scan began")
Signal.Declare("scan page")
Signal.Declare("scan ended")
Signal.Declare("scan worked")

local byItself = true
local arrival = nil             -- the function of the feature that owns the arrival
-- The scan under way: its flow's context, one table used again by each scan.
local c = {}
local seen = {}                 -- the listings this read took, by the game's id of each
-- Where the last scan that stopped short can be taken up.
local stopped = { guildId = nil, search = 0, next = 0, at = 0 }

local function Reset()
  for k in pairs(c) do
    c[k] = nil
  end
  for k in pairs(seen) do
    seen[k] = nil
  end
  c.pages, c.listings, c.tries, c.next, c.first = 0, 0, 0, 0, 0
  c.plain, c.skipped, c.moved, c.empty, c.readOpen, c.ending, c.told = true, false, false, false, false, false, false
end

-- Whether the pages so far ran newest first, unbroken, from the first: what a partial read may say it covered.
local function Unbroken()
  return c.first == 0 and not c.skipped and not c.moved and c.pages > 0
end

local function Tell(whole, why)
  if not c.told then
    c.told = true
    Signal.Emit("scan ended", c.guildId, whole, why, c.pages, c.listings)
  end
end

-- Notes where a scan that stopped short of the last page can be taken up: the page after the highest it took.
local function Stopped()
  if c.search and c.lastMore == true and not c.empty then
    stopped.guildId, stopped.search, stopped.next, stopped.at = c.guildId, c.search, c.next, Clock.Ms()
  end
end

-- The flow's first undo, so its last to run: a scan that did not end whole is told.
local function TellStopped(flow)
  if not c.ending then
    Tell(false, c.why or flow.ended)
  end
end

-- The flow's second undo: however the flow ends, the page's work stops and a read still open is ended, not whole.
local function EndRead()
  if c.job then
    Work.Cancel(c.job)
    c.job = nil
  end
  if c.readOpen then
    c.readOpen = false
    Reads.End(Clock.Seconds(), nil, nil, nil, Unbroken())
    Stopped()
  end
end

local function Worked(job, reason)
  if c.job == job then
    c.job = nil
    if reason == "done" then
      Signal.Emit("scan worked", job.what)
    end
  end
end

local function GatherStep(job, deadlineMs)
  return Reads.Gather(deadlineMs)
end

-- One page's work: the read's known listings gathered, the copy's listings taken, the page closed.
local function TakeStep(job, deadlineMs)
  if not Reads.Gather(deadlineMs) or not TraderPage.Take(seen, deadlineMs) then
    return false
  end
  local trader = Traders.Number(c.guildId)
  local _, _, before = Traders.Info(trader)
  Reads.Page(c.more)
  local _, _, after = Traders.Info(trader)
  c.new = after - before
  return true
end

local function AddJob(what, name, step)
  c.job = Work.Add({ name = name, label = LABELS[what], rank = Work.FRESH, step = step, done = Worked, what = what })
end

-- Sends the whole-store search and notes its identity where it went out at once.
local function SendStore()
  local before = TradingHouse.Search()
  c.search = nil
  local sent, why = TradingHouse.SearchStore(true)
  if not sent then
    return false, why
  end
  local search, kind = TradingHouse.Search()
  c.search = (search ~= before and kind == TradingHouse.STORE) and search or nil
  return true
end

-- Whether a scan of that guild's trader begun now goes on from where the last one stopped.
local function TakesUp(guildId)
  return stopped.guildId == guildId and Clock.Ms() - stopped.at <= TAKE_UP_MS and stopped.next > 1
end

Flow.Step("scan: begin", function(flow)
  local guildId, guildName = TradingHouse.Open()
  if not guildId then
    return Flow.End("no trader")
  end
  if Reads.Open() then
    return Flow.End("a read is open")
  end
  if not Room.For(BEGIN_MB) then
    Log.Add("scan", "no scan of %s: add-on memory is near its limit", guildName)
    return Flow.End("no room")
  end
  c.guildId = guildId
  local takeUp = TakesUp(guildId)
  stopped.guildId = nil
  if takeUp and stopped.search == (TradingHouse.Search()) then
    c.first, c.next, c.search = stopped.next, stopped.next, stopped.search
    TradingHouse.AskPage(c.first)
  else
    local sent, why = SendStore()
    if not sent then
      return Flow.End(why)
    end
    c.jump = takeUp and stopped.next or nil
  end
  c.takenUp = takeUp
  Flow.Took(flow, TellStopped, flow)
  Reads.Begin(guildId, guildName, Clock.Seconds(), TraderPage.Me())
  c.readOpen = true
  Flow.Took(flow, EndRead)
  AddJob("gather", "scan: the known listings", GatherStep)
  Signal.Emit("scan began", guildId, takeUp, c.jump or c.first)
  return Flow.NEXT
end)

Flow.Step("scan: await the page", function(flow, _, signal, search, page, slots, more)
  if signal == "page came" and search == c.search then
    local _, kind, plain = TradingHouse.Search()
    c.page, c.slots, c.more = page, slots, more
    c.plain = c.plain and kind == TradingHouse.STORE and plain == true
    TraderPage.Copy()
    return Flow.NEXT
  end
  if signal == "search failed" and page == "given up" then
    c.givenUp = true        -- (the game gives a pending search up as the trader is left, too: that word comes next)
    return Flow.To("scan: wait to ask")
  end
  if signal == Flow.TIMEOUT or (signal == "search failed" and (search == c.search or not c.search)) then
    c.tries = c.tries + 1
    if c.tries >= TRIES_MOST then
      return Flow.End("no answer")
    end
    return Flow.To("scan: wait to ask")
  end
  return Flow.Wait(ANSWER_MS, "page came", "search failed")
end)

-- The page's place among the pages taken: the next in order, one read again, or one past a gap.
local function Count()
  if c.page >= c.next then
    c.skipped = c.skipped or c.page > c.next
    c.next, c.lastMore = c.page + 1, c.more
  end
  c.pages, c.listings, c.tries = c.pages + 1, c.listings + TraderPage.Taken(), 0
  Signal.Emit("scan page", c.guildId, c.page, c.new, TraderPage.Taken() - c.new + TraderPage.Passed(), c.more)
end

Flow.Step("scan: take the page", function(flow, _, signal, what)
  if signal == nil then
    if c.slots == 0 and (c.page > 0 or c.more) then
      c.empty = true
      return Flow.To("scan: end")
    end
    if c.job then
      Work.Cancel(c.job)      -- (the gathering: the page's own work gathers what is left first)
    end
    AddJob("page", "scan: a page", TakeStep)
    return Flow.Wait(WORK_MS, "scan worked")
  end
  if signal == Flow.TIMEOUT then
    return Flow.End("failed")
  end
  if what ~= "page" then
    return Flow.Wait(WORK_MS, "scan worked")
  end
  Count()
  if c.page == c.next - 1 and not c.more then
    return Flow.To("scan: end")
  end
  if c.jump and c.page == 0 then
    c.next, c.skipped, c.jump = c.jump, true, nil      -- (taken up: on from the page the last scan stopped at)
  end
  if c.pages >= PAGES_MOST then
    c.why = "too many pages"
  elseif not Room.For(PAGE_MB) then
    c.why = "no room"
    Log.Add("scan", "the scan stops after %s page(s): add-on memory is near its limit", c.pages)
  end
  return c.why and Flow.To("scan: end") or Flow.NEXT
end)

Flow.Step("scan: ask", function()
  if TradingHouse.Open() ~= c.guildId then
    return Flow.End("left")
  end
  if c.pages == 0 and c.first == 0 then
    local sent, why = SendStore()      -- (the first page did not come: the search itself is sent again)
    if not sent then
      return Flow.End(why)
    end
  elseif (TradingHouse.Search()) ~= c.search then
    return Flow.End("his search")
  else
    TradingHouse.AskPage(c.next)
  end
  return Flow.To("scan: await the page")
end)

Flow.Step("scan: wait to ask", function(flow, _, signal)
  if signal == Flow.TIMEOUT then
    return c.givenUp and Flow.End("given up") or Flow.To("scan: ask")
  end
  return Flow.Wait(c.givenUp and GIVEN_UP_MS or RETRY_MS * c.tries)
end)

-- Why a scan that reached its end is not whole: the first of the proofs that fails, in words.
local function WhyNot(sameSearch, unfiltered)
  if c.why then
    return c.why
  elseif c.empty then
    return "an empty answer"
  elseif c.takenUp and (c.first > 0 or c.skipped) then
    return "taken up"
  elseif c.skipped then
    return "a page skipped"
  elseif c.moved then
    return "a purchase moved the pages"
  elseif not unfiltered then
    return "filtered"
  elseif not sameSearch then
    return "the search changed"
  end
  return "the last page not reached"
end

local function EndStep(job, deadlineMs)
  return Reads.EndStep(deadlineMs)
end

local function Ended(job, reason)
  c.ending = false
  Tell(reason == "done", reason ~= "done" and "failed" or nil)
end

Flow.Step("scan: end", function()
  local search, kind, plain = TradingHouse.Search()
  local same = search == c.search and TradingHouse.Open() == c.guildId
  local unfiltered = c.plain and kind == TradingHouse.STORE and plain == true
  local proof = Saved.Whole(c.pages > 0 and c.lastMore == false and not c.empty and c.why == nil,
    c.first == 0 and not c.skipped and not c.moved, unfiltered, same)
  local covered = Unbroken()
  c.readOpen = false
  if Reads.End(Clock.Seconds(), proof, TraderTable.Rank, TraderTable.Near, covered) then
    c.ending = true
    Work.Add({ name = "scan: the read's end", label = "Scanning: finishing", rank = Work.FRESH, step = EndStep, done = Ended })
    return Flow.NEXT
  end
  c.why = WhyNot(same, unfiltered)
  Stopped()
  return Flow.End(c.why)
end)

Flow.Define(Scan.FLOW, { "scan: begin", "scan: await the page", "scan: take the page", "scan: ask", "scan: wait to ask",
  "scan: end" })

function Scan.Running()
  return Flow.Running(Scan.FLOW) and c.guildId or nil
end

function Scan.Start(asked)
  if not TradingHouse.Open() then
    return nil, "no trader"
  end
  if Flow.Running(Scan.FLOW) then
    return nil, "running"
  end
  if not asked and TradingHouse.Searched() > 0 then
    return nil, "his search"
  end
  if c.ending or Reads.Open() then
    return nil, "a read is open"
  end
  Reset()
  local flow = Flow.Start(Scan.FLOW, c)
  if flow and flow.ended and flow.ended ~= "done" and not c.readOpen and c.pages == 0 then
    return nil, flow.ended
  end
  return flow
end

function Scan.Stop(why)
  local flow = Flow.Running(Scan.FLOW)
  if flow then
    Flow.Cancel(flow, why or "stopped")
  end
end

function Scan.ByItself(on)
  byItself = on and true or false
end

function Scan.Arrival(fn)
  arrival = fn
end

function Scan.Progress()
  if Flow.Running(Scan.FLOW) then
    return c.pages, c.listings
  end
  return nil
end

function Scan.Resumes(guildId)
  if not Flow.Running(Scan.FLOW) and TakesUp(guildId) then
    return stopped.next
  end
  return nil
end

function Scan.TakeUp()
  local guildId = TradingHouse.Open()
  if guildId and TakesUp(guildId) then
    return stopped.next
  end
  return nil
end

Signal.On("trader opened", function(guildId)
  if byItself and not TradingHouse.Member() then
    if arrival then
      arrival(guildId)
    else
      Scan.Start(false)
    end
  end
end)

Signal.On("trader left", function()
  Scan.Stop("left")
end)

-- A request went out: the scan's own search is learned by it, and one that is not its own stops it.
Signal.On("search asked", function(search, kind)
  local flow = Flow.Running(Scan.FLOW)
  if not flow or not c.guildId then
    return
  end
  if not c.search and kind == TradingHouse.STORE then
    c.search = search
  elseif search ~= c.search then
    Flow.Cancel(flow, "his search")
  end
end)

-- The player bought a listing this read had taken: the pages after it moved up by one.
Signal.On("purchase answered", function(bought, guildId, _, _, _, _, _, id)
  if bought and Flow.Running(Scan.FLOW) and guildId == c.guildId and id ~= nil and seen[id] then
    c.moved = true
  end
end)

GM.Scan = Scan
