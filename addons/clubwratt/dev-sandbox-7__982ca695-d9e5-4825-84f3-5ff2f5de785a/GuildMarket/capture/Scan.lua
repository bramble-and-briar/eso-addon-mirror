-- Scan: the reading of a guild trader page by page, newest listings first, as a flow other flows can hold.
--
-- A scan is one read of the trader (facts/Reads): it begins the read, takes each page in, and ends the read. How much of
-- the trader is proven read in order is one value the read holds and one function there moves (facts/Reads, "THE ONE
-- VALUE"); this file tells it what happens: a page that joins, his purchase. Where the proven pages are the whole trader
-- the read ends whole and writes gone what it did not show; stopped short, it writes gone what it did not show of
-- the listings ending above the last one proven shown (facts/Reads' range); with no page proven it adds and proves nothing.
-- Either end runs in steps after the flow, as a job ("scan: the read's end", "scan: the stopped read's end").
--
--   Scan.FLOW                  "scan": the flow's name. A flow that needs the trader for a moment (a purchase)
--                              holds it between two pages:
--                                Flow.Hold(Scan.FLOW); Flow.Took(flow, Flow.Release, Scan.FLOW)
--                              A held scan finishes the page it is taking and asks for no page until released;
--                              it goes on in the same read, so it can still end whole (a purchase off a page it
--                              has read: the page read last is read again, below)
--   Scan.Start(asked) -> flow, or nothing, why and whose
--                              begins a scan of the trader that is open. `asked`: the player asked for it (a
--                              screen's button); without it a scan begins only while the player has started no
--                              search of his own this visit. Refused: "no trader", "his search", "running",
--                              "save error" (the game raised its save error in this game run: capture/SaveError),
--                              "forgetting" (the trader scans are being forgotten: facts/Forget), "a read is open" (whose: "the last scan's end", "a page of a search of one item", "a
--                              page of his search": the read being written), and whatever the flow's first step
--                              ends as ("no room", "filters")
--   Scan.Stop(why)             ends the scan under way; what it read is kept. The game's save error ends one so,
--                              as "save error"
--   Scan.ByItself(on)          whether anything may begin by itself as a trader opens (it may until told
--                              otherwise: a test's switch)
--   the one rule of what begins by itself at the store open (Here, below), from where he opened
--                              it (TradingHouse.Where): at a guild trader's stall he walked up to, a scan (and
--                              what the arrival puts before it), at a trader of a guild the player is in as at
--                              any other; at a guild store opened from a banker, nothing: there a scan begins by
--                              his hand alone (the trader's Scan Trader, Scan.Start(true))
--   Scan.Arrival(fn)           a feature that owns the arrival at a trader hands in fn(guildId, here): called as
--                              each trader opens (while ByItself is on) in place of the scan by itself, with
--                              that rule's answer; where it is true the feature calls Scan.Start as its own flow's last
--                              step
--   Scan.Running() -> guildId  the guild whose trader is being scanned; nothing where no scan runs
--   Scan.Progress() -> pages, listings   how many of the store's pages the scan under way has reached (a page
--                              read again counts once, both goes of a take-up together) and how many listings
--                              the read took, each once; nothing where no scan runs
--   Scan.Shown(seek) -> listing   of the scan under way at the trader open, a listing a page of its read showed
--                              and the read still holds as standing, of seek = { item, kind, guildId, stack,
--                              price, seller (name, or nil for any), ends (or nil) }: as capture's step
--                              "purchase: send" takes it, { id, price, link, stack, secondsLeft, seller, name },
--                              with the game's id of it as the page gave it. The game buys a listing of the
--                              trader open by its id from any page (console.log 20992, the old add-on's probe on
--                              his console: a listing seen on page 2, page 1 in hand, bought), so a purchase of it
--                              needs no search: the scan, held, reads the page read last again (below). Nothing where no
--                              scan of that trader runs or its read was shown none such, or where the game refused
--                              a purchase of that id as gone (the item's own search then looks for it)
--   Scan.PlaceOf(id) -> place  the place in the read of the scan under way, or stopped and kept, of the listing of that
--                              game's id, where the read took it (Reads.Take's number); nothing else
--
-- On the bar (Work.Show), its picture of past reads, its words and fraction: capture/ScanBar. In the log: one "scan:"
-- line as it ends, with what it read, and, where he bought at the trader during it, how many pages it read again.
--
-- What it tells:
--   "scan began" (guildId, takenUp, firstPage, notWhy)
--                                                  takenUp: it goes on from the page a scan stopped at (firstPage,
--                                                  the game's, first 0); notWhy: a scan of that trader stopped short
--                                                  was noted and is not taken up, why in plain words (TakeUp.Of)
--   "scan page" (guildId, page, new, known, more)  a page was taken in: how many of its listings were not known
--                                                  before and how many were; whether the game says more follow
--   "scan newest read" (guildId)                   at a trader read whole before, the phase of the newest listings
--                                                  ended in the page just taken and more pages follow (no hearer in
--                                                  the add-on; kept for the trail)
--   "scan ended" (guildId, whole, why, pages, listings)
--                                                  once for each scan begun. whole: the read was proven whole and
--                                                  its end is written (what went, went). Else `why`, one of
--                                                  Scan.WHY's texts or the reason it was stopped with
--
-- Its steps, each registered by name: "scan: begin", "scan: await the page", "scan: take the page", "scan: ask",
-- "scan: wait to ask", "scan: end".
--
-- Begun again or taken up. A scan that stopped short is taken up when the same trader's scan begins again within the
-- limits capture/TakeUp holds (the note, its limits, and the rule that a page read at that trader meanwhile is read
-- beside the stopped scan's read, so that read can go on: Reads.Again). Else it begins from the first page, and one
-- line says which limit failed where a stopped scan of that trader was noted. An earlier stopped scan may only save
-- pages, never cost the proof (James, 21:31).
-- Two goes, one read: the listings the first go took are passed over (TraderPage's `seen` is kept), its pages and
-- listings count on, and the end proves the two goes whole together. Where the search in hand is still its own (the
-- trader not left, nothing else searched) it asks for the page it goes on from; else (a later visit) it sends the
-- store's search anew, reads from the first page while the page in hand holds only listings put up since its first
-- go began (the phase of the newest listings: all of them, however many pages they fill), and at the first page
-- with an older one turns to the page it goes on from, unless it has read that far. The page it goes on from is
-- TakeUp's BACK_PAGES before the page it stopped before, the last its first go read, and must still show a listing that go
-- took and that ends strictly before the page's first listing (TraderPage.Overlaps: a listing tied with it in its end
-- may stand either side of it, and a search sent anew may order a tie the other way). Listings are in the order of
-- their ends (every listing runs RUN_S), the same in a search sent anew, so every listing ending after it stands at
-- that page or later; every listing before it either stood when the
-- first go read past it (shown then) or was put up since that go began (in the phase of the newest). Where the page
-- shows none (more than a page's worth gone among the pages read) or is no more, it joins nothing, and the scan reads the
-- pages it passed after all, in order, in the same read, and is whole by a fresh scan's own proof. What moves unseen is what
-- moves during any scan: another player's purchases. Taken up by its record (TakeUp: another trader's read, a
-- fold, a forget or a UI load let the first go's read go), the read is a new one in which what the first go showed
-- is taken as shown (Reads.ShownAbove), and the page it turns to must begin hours above where that go stopped
-- (TakeUp.Joins) in place of TraderPage.Overlaps.
--
-- The four proofs (Saved.Whole), as this file fills them:
--   the last page said no more   the last page proven said itself that no page follows; an answer with
--                                no listing after the first page is never a page taken
--   no page skipped              the pages proven are the whole trader (Reads.Proven)
--   unfiltered                   every page was of the add-on's own whole-store search, its filters read as none
--   never changed                the search in hand and the store open are, at its end, the ones it began with
--
-- A purchase by the player at the trader it reads. A listing bought off a page that came moves every listing after
-- it up one place: each page from its own to the page that came last gains at its end the first listing of the
-- page after it. All of those were read but one, the listing that moved onto the page that came last from the
-- first page not read. So the read is told (Reads.Slid), the pages proven are one listing short, and the scan asks for
-- the page that came last again, then goes on in order; the listings it already took are passed over (TraderPage's `seen`),
-- and the listing bought is marked seen, so a page copied before the purchase never takes it back in. Up to a page's worth
-- of purchases before that page has come again cost the one page: it shows every listing they moved onto it; each
-- page's worth beyond that costs the page before it too (the review of `whole`, 1.2). A page in hand was cut before the
-- purchase: it counts as it came, and the purchase after it. A page
-- asked for and not yet come as the purchase is answered may come as it was before or after it (the game sends a
-- page that waits out the search's cooldown after a purchase sent meanwhile): its answer is dropped, and it is
-- asked again in order. A listing bought off a page not read moves nothing read, nor does any once the last page was read:
-- none is asked again. Another player's
-- purchase moves the pages the same way unseen: the proof does not cover it.
--
-- A page out of the order asked (TraderPage.Disorder). The game's word that an answer came names no search
-- (EVENT_TRADING_HOUSE_RESPONSE_RECEIVED gives the kind and the result; ZO_TradingHouseSearch:OnResponseReceived,
-- tradinghouse_shared.lua, takes any answer of the kind it awaits, and forgets as the trader is left what it awaited), so
-- one sent for a search of the visit before may land as this scan's page. Such a page is dropped unread and asked for
-- again. Where the next answer is out of order too, that is how the store lists: the scan reads on by the
-- pages' numbers and may end whole, and what ends where proves nothing (Reads.Unordered); a take-up by its record, which
-- rests on the order, ends there not whole (TakeUp.DISORDERED; James: "We want to keep all the data but not use it in the
-- places where we don't know if it applies").
--
-- A page it asked for that the game still holds back unsent as he buys is taken back to let the purchase out first
-- (Dealings.Buy, TradingHouse.Yield), and asked again: the same ask, a little later.
--
-- However it ends, a page it asked for that the game still holds back unsent (its cooldown) is withdrawn
-- (TradingHouse.Withdraw), so nothing of the scan's goes out after it; one already sent is noted as awaited by
-- nobody: as it lands it is not read (Search) and the trader's results it makes active give his tab's list back
-- (src/features/trader/Stock.lua).
--
-- What stops it: the trader left ("left"), a search not its own ("his search"), a page asked for that the game
-- gave up unsent ("given up": its pending search was cancelled), a page that never comes after
-- TRIES_MOST asks ("no answer"), the pool near its limit ("no room": one line in the log), PAGES_MOST pages, a
-- take-up by its record whose pages come out of the order asked (TakeUp.DISORDERED), a cancel. However it ends, the read is
-- ended once and "scan ended" is told once.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Flow = GM.Flow
local Work = GM.Work
local Room = GM.Room
local TradingHouse = GM.TradingHouse
local Dealings = GM.Dealings
local Saved = GM.Saved
local Reads = GM.Reads
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local TraderPage = GM.TraderPage
local TakeUp = GM.TakeUp
local ScanBar = GM.ScanBar
local Items = GM.Items
local Forget = GM.Forget
local SaveError = GM.SaveError

local Scan = {}

Scan.FLOW = "scan"
Scan.WHY = { "left", "his search", "given up", "no answer", "no room", "too many pages", "an empty answer",
  "filtered", "the search changed", "the last page not reached", TakeUp.DISORDERED }

local ANSWER_MS = 20000         -- a page asked for that has neither come nor failed by then is asked for again
local LATE_MS = 6000            -- and by then the bar says that the trader is waited for (a page comes about every 3 s)
local RETRY_MS = 2000           -- after a page did not come, before it is asked for again: this much a try
local GIVEN_UP_MS = 250         -- after a pending page was given up: the trader left is told within this, where it was
local TRIES_MOST = 4            -- times one page is asked for before the scan gives up
local PAGES_MOST = 300
local WORK_MS = 120000          -- the longest a page's taking or a read's gathering may run
local BEGIN_MB = 2

Signal.Declare("scan began")
Signal.Declare("scan page")
Signal.Declare("scan ended")
Signal.Declare("scan newest read")
Signal.Declare("scan worked")

local byItself = true
local arrival = nil             -- the function of the feature that owns the arrival
-- The scan under way: its flow's context, one table used again by each scan.
local c = {}
local seen = {}                 -- the listings this read took, by the game's id of each (TraderPage.Take)
local refused = {}              -- of those, the ones a purchase by its id was refused as gone: never Shown again
-- The trader open: the time its newest listings are counted from (its last read before this visit, then the
-- beginning of the last scan of this visit); 0 where it was never read.
local visit = { guildId = nil, since = 0 }
-- A request of any search at a trader whose answer has not come (when it went out, ms), and those that were out as their trader
-- was left, the first first: each answer may land in a visit after, and nothing on it says so.
local outAt, late = nil, {}

local function Reset()
  for k in pairs(c) do
    c[k] = nil
  end
  c.pages, c.taken, c.listings, c.tries, c.newAll, c.expect, c.most = 0, 0, 0, 0, 0, 0, 0
  c.plain, c.empty, c.readOpen, c.ending, c.told, c.late, c.triesMost = true, false, false, false, false, false, TRIES_MOST
  -- (a purchase: c.out, a page asked for and not come; c.copied, a page come and not yet counted; c.stale, the answer of
  -- the page out is dropped; c.moved, purchases while a page was in hand; c.bought, purchases at this trader; c.back, the
  -- page read last is to be read again after one; c.again, the pages read again so)
  c.out, c.copied, c.stale, c.moved, c.bought, c.back, c.again = false, false, false, 0, 0, false, 0
end

local function Tell(whole, why)
  if not c.told then
    c.told = true
    if visit.guildId == c.guildId then
      visit.since = math.max(visit.since, c.beganS or 0)
    end
    local kept = not whole and TakeUp.Page(c.guildId)
    Log.Add("scan S01", "%s: %s after %s page(s) and %s listing(s) in %.0f s%s; %s of the listings were not known before%s%s",
      c.guildName or "a trader", whole and "read whole" or "not whole (" .. tostring(why) .. ")", c.pages, c.listings,
      (Clock.Ms() - (c.began or Clock.Ms())) / 1000, c.resumed and (", taken up from page " .. (c.upFrom + 1)
      .. " of a scan stopped " .. c.upMin .. " min before" .. (c.byRecord and " (by its record)" or "")
      .. (c.wentBack and ", the pages it passed read after all" or "")) or "", c.newAll,
      c.bought > 0 and "; " .. c.again .. " page(s) read again after a purchase" or "",
      kept and "; kept for 15 min: Resume Scan takes it up from page " .. kept or "")
    Signal.Emit("scan ended", c.guildId, whole, why, c.pages, c.listings)
  end
end

-- The flow's first undo, so its last to run: a scan that did not end whole is told.
local function TellStopped(flow)
  if not c.ending then
    Tell(false, c.why or flow.ended)
  end
end

local function EndStep(job, deadlineMs)
  return Reads.EndStep(deadlineMs)
end

-- The stopped read's end written: the bar that said so goes.
local function Unstopped(job)
  Work.Hide(job.shown)
end

-- A read stopped short whose end has listings to take out: its steps, as a job of their own (the bar says so while
-- they run, where ScanBar.Stopped kept it).
local function Closing()
  if Reads.Ending() then
    Work.Add({ name = "scan: the stopped read's end", rank = Work.FRESH, step = EndStep,
      done = c.stopping and Unstopped or nil, shown = c.shown })
  end
end

-- The flow's second undo: however the flow ends, the page's work stops and a read still open is ended, not whole.
local function EndRead()
  if c.job then
    Work.Cancel(c.job)
    c.job = nil
  end
  if c.readOpen then
    if not c.ending then
      TakeUp.Note(c, seen)      -- (before the end: it takes out what the record says was missed)
    end
    c.readOpen = false
    ScanBar.Stopped(c)
    Reads.End(Clock.Seconds(), Saved.Covered(Reads.Reach() ~= nil))
    Closing()
    c.stopping = c.stopping and Reads.Ending()
  end
  if not c.ending then
    TakeUp.Note(c, seen)        -- (the one place every end of a scan passes: what it read is kept for its take-up)
  end
end

-- The flow's undo for the bar: the scan's word goes with the flow, unless the read's end is still being written
-- (its job takes the word off as it ends).
local function HideShown()
  ScanBar.Hide(c)
end

local function Worked(job, reason)
  if c.job == job then
    c.job = nil
    if reason ~= "cancelled" then
      Signal.Emit("scan worked", job.what, reason ~= "done")
    end
  end
end

local function GatherStep(job, deadlineMs)
  return Reads.Gather(deadlineMs)
end

-- One page's work: the read's known listings gathered, the copy's listings taken, the page closed.
local function TakeStep(job, deadlineMs)
  if not Reads.Gather(deadlineMs) or not TraderPage.Take(seen, deadlineMs, not c.joined) then
    return false
  end
  Reads.Page(c.more, c.joined and c.page or nil)
  c.new = TraderPage.New()
  return true
end

local function AddJob(what, name, step)
  c.job = Work.Add({ name = name, rank = Work.FRESH, step = step, done = Worked, what = what })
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

-- The first ask of a scan: the page a take-up goes on from on its own search (TakeUp.Ask), or the store's search
-- sent anew. Returns false and why where it was not sent.
local function FirstAsk(guildId, takeUp, from)
  if not (takeUp and TakeUp.Ask(c, guildId, takeUp, from)) then
    local sent, why = SendStore()
    if not sent then
      return false, why
    end
    -- (a later visit, or after another search: the store's search anew, its newest listings read, then the page it
    -- goes on from, under the overlap proof; where its read cannot go on, a scan of its own from the first page)
    if takeUp then
      TakeUp.Sent(c, guildId, takeUp, from)
    end
  end
  c.out = true
  return true
end

-- The scan's read: its own, or, taken up by its record, one in which what the first go showed is taken as shown;
-- the same read is open already (TakeUp.Ask, TakeUp.Sent).
local function OpenRead(guildId, guildName)
  if not c.same then
    for k in pairs(seen) do
      seen[k] = nil
    end
    for k in pairs(refused) do
      refused[k] = nil
    end
    Reads.Begin(guildId, guildName, Clock.Seconds(), TraderPage.Me())
    c.read = Reads.Number()
    if c.byRecord then
      TakeUp.ShownAbove(c.upOldest, c.upText, c.upMissed)
    end
  end
  c.readOpen = true
  TakeUp.Begun(guildId)
end

Flow.Step("scan: begin", function(flow)
  Flow.Took(flow, HideShown)        -- (its last undo: off the bar however the scan ends, once its read's end says so)
  local guildId, guildName = TradingHouse.Open()
  if not guildId then
    return Flow.End("no trader")
  end
  if Reads.Open() then
    return Flow.End("a read is open")
  end
  if not Room.For(BEGIN_MB) then
    Log.Add("scan S02", "no scan of %s: add-on memory is near its limit", guildName)
    return Flow.End("no room")
  end
  c.guildId, c.guildName, c.began, c.beganS = guildId, guildName, Clock.Ms(), Clock.Seconds()
  local takeUp, why = TakeUp.Of(guildId)
  if why then
    c.notWhy = why
  end
  if not takeUp then
    TakeUp.Clear(guildId)
  end
  local from = takeUp and TakeUp.From(takeUp) or 0
  local sent, why = FirstAsk(guildId, takeUp, from)
  if not sent then
    return Flow.End(why)
  end
  Flow.Took(flow, TradingHouse.Withdraw, TradingHouse.STORE)   -- (its page not yet sent, or awaited by nobody)
  Flow.Took(flow, TellStopped, flow)
  OpenRead(guildId, guildName)
  Flow.Took(flow, EndRead)
  local trader = Traders.Number(guildId)
  c.never = true              -- (never read whole, by the saved fact: its scan is green from start to end)
  if trader then
    local whole, _, listings = Traders.Info(trader)
    c.expect = whole > 0 and listings or 0
    c.never = whole == 0
  end
  c.since = visit.guildId == guildId and visit.since or 0
  if c.jump then
    c.since = c.firstBegan    -- (its newest listings: all put up since its first go began, which that go never saw)
  end
  c.fresh = (not c.resumed or c.jump ~= nil) and (c.since > 0 or not c.jump)     -- (never read: every listing is newer than 0)
  ScanBar.Begin(c, guildId)
  AddJob("gather", "scan: the known listings", GatherStep)
  Signal.Emit("scan began", guildId, c.takenUp == true, c.takenUp and (c.jump or from) or 0, not c.takenUp and c.notWhy or nil)
  return Flow.NEXT
end)

-- The first page of a visit begun within ANSWER_MS of leaving a trader with an answer on the way: it may be that answer, so it
-- is dropped and asked for again, once for each trader so left.
local function Late()
  while late[1] and Clock.Ms() - late[1] > ANSWER_MS do
    table.remove(late, 1)
  end
  return table.remove(late, 1) ~= nil
end

-- The page in hand came out of the order asked: true where it is dropped and asked for again (the first of two such in a
-- row); else, the second, the store is taken to list so.
local function Strange()
  if not TraderPage.Disorder() or c.unordered then
    c.strange = false
    return false
  end
  c.strange = not c.strange
  if c.strange then
    return true
  end
  c.unordered = true
  Reads.Unordered()
  if c.byRecord then
    c.why = TakeUp.DISORDERED
  end
  return false
end

-- The page asked for got no answer: `why`, and how the request stands with the game.
local function NoAnswer(why)
  if Log.On() then
    Log.Add("scan S10", "%s: no answer for page %s (%s), try %s of %s: %s", c.guildName, TakeUp.Next(c) + 1, why, c.tries + 1,
      TRIES_MOST, TradingHouse.Request())
  end
end

local function Wait(ms)
  return Flow.Wait(ms, "page came", "search failed")
end

Flow.Step("scan: await the page", function(flow, _, signal, search, page, slots, more)
  if signal == "page came" and search == c.search then
    c.out = false
    if c.late then
      c.late = false
      ScanBar.Show(c)           -- (it answered: said now, since a page dropped below is asked for again)
    end
    if c.stale then
      c.stale = false           -- (asked before a purchase moved the pages: asked again)
      return Flow.To("scan: ask")
    end
    local _, kind, plain = TradingHouse.Search()
    c.page, c.slots, c.more = page, slots, more
    TraderPage.Copy()
    if Late() or Strange() then
      return Flow.To("scan: ask")
    end
    c.copied = true
    c.plain = c.plain and kind == TradingHouse.STORE and plain == true
    c.why = c.why or not c.plain and "filtered" or nil
    c.joined = c.plain and TakeUp.Joins(c, seen)
    return Flow.NEXT
  end
  if signal == "search failed" and page == "withdrawn" and (search == c.search or not c.search) then
    c.out = false           -- (taken back to let his purchase out first: asked again, once the scan is let go on)
    return Flow.To("scan: ask")
  end
  if signal == "search failed" and page == "given up" then
    c.out = false
    c.givenUp = true        -- (the game gives a pending search up as the trader is left, too: that word comes next)
    return Flow.To("scan: wait to ask")
  end
  local ranOut = signal == Flow.TIMEOUT
  if ranOut and not c.late then
    c.late = true
    NoAnswer("none yet")      -- (said now, since he may stop the scan before the try is over)
    ScanBar.Show(c)
    return Wait(ANSWER_MS - LATE_MS)
  end
  if ranOut or (signal == "search failed" and (search == c.search or not c.search)) then
    NoAnswer(ranOut and "given up by the scan" or page)
    c.out, c.late = false, true
    c.tries = c.tries + 1
    if c.tries >= TRIES_MOST then
      return Flow.End("no answer")
    end
    ScanBar.Show(c)
    return Flow.To("scan: wait to ask")
  end
  return Wait(c.late and ANSWER_MS or LATE_MS)
end)

-- The page in hand is done with: what he bought meanwhile, he bought after the page was cut.
local function Landed()
  local pages = Reads.Proven()
  for _ = 1, c.moved do
    Reads.Slid()
  end
  c.back = c.back and not c.joined or Reads.Proven() < pages
  c.copied, c.moved = false, 0
end

local function Count()
  if c.joined and ScanBar.Fresh(c) and not c.never and c.more then
    Signal.Emit("scan newest read", c.guildId)
  end
  TakeUp.Turn(c)                -- (taken up: the page it goes on from, and whether it held)
  c.again = c.again + (c.back and c.joined and 1 or 0)
  Landed()
  -- (pages: the store's pages the read has reached, each once, both goes together: a page read again, after a
  -- purchase or at a take-up, is counted by c.again or not at all; c.taken counts every page taken in, for PAGES_MOST)
  c.pages = c.page >= c.pages and c.page + 1 or c.pages
  -- (a take-up by record counts on its first go's listings: of the pages that go read, only those new since)
  local taken = (c.byRecord and c.page < c.upTo) and (c.new or 0) or TraderPage.Taken()
  c.taken, c.listings, c.tries, c.newAll = c.taken + 1, c.listings + taken, 0, c.newAll + (c.new or 0)
  TakeUp.Note(c, seen)
  ScanBar.Page(c)
  ScanBar.Show(c)
  Signal.Emit("scan page", c.guildId, c.page, c.new, TraderPage.Taken() - c.new + TraderPage.Passed(), c.more)
end

Flow.Step("scan: take the page", function(flow, _, signal, what, threw)
  if signal == nil then
    if c.slots == 0 and c.turn == c.page then
      c.joined = false          -- (the page taken up from is no more)
      TakeUp.Turn(c)
      Landed()
      return Flow.To("scan: ask")
    elseif c.slots == 0 and (c.page > 0 or c.more) then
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
  elseif threw then
    return Flow.End("failed")
  end
  Count()
  if select(3, Reads.Proven()) then
    return Flow.To("scan: end")
  end
  if c.taken >= PAGES_MOST then
    c.why = "too many pages"
  end
  return c.why and Flow.To("scan: end") or Flow.NEXT
end)

Flow.Step("scan: ask", function()
  if TradingHouse.Open() ~= c.guildId then
    return Flow.End("left")
  end
  if not c.search or c.pages == 0 then
    local sent, why = SendStore()      -- (the first page did not come, or its search was taken back: it is sent again)
    if not sent then
      return Flow.End(why)
    end
  elseif (TradingHouse.Search()) ~= c.search then
    return Flow.End("his search")
  else
    TradingHouse.AskPage(TakeUp.Next(c))
  end
  c.out, c.stale = true, false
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
  elseif not unfiltered then
    return "filtered"
  elseif not sameSearch then
    return "the search changed"
  end
  return "the last page not reached"
end

local function Ended(job, reason)
  c.ending = false
  HideShown()
  Tell(reason == "done", reason ~= "done" and "failed" or nil)
end

Flow.Step("scan: end", function()
  local search, kind, plain = TradingHouse.Search()
  local same = search == c.search and TradingHouse.Open() == c.guildId
  local unfiltered = c.plain and kind == TradingHouse.STORE and plain == true
  local all = select(3, Reads.Proven())
  local proof = Saved.Whole(all and c.why == nil, all, unfiltered, same)
  if not proof then
    TakeUp.Note(c, seen)
  end
  c.readOpen = false
  if Reads.End(Clock.Seconds(), proof or Saved.Covered(Reads.Reach() ~= nil), TraderTable.Rank, TraderTable.Near) then
    c.ending = true
    TakeUp.Clear(c.guildId)
    Work.Add({ name = "scan: the read's end", rank = Work.FRESH, step = EndStep, done = Ended })
    return Flow.NEXT
  end
  Closing()
  c.why = WhyNot(same, unfiltered)
  return Flow.End(c.why)          -- (its undo EndRead keeps it for its take-up)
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
  if SaveError.Heard() then
    return nil, "save error"
  end
  if Forget.Running() then
    return nil, "forgetting"
  end
  if c.ending then
    return nil, "a read is open", "the last scan's end"
  end
  while Reads.Ending() do       -- (a stopped scan's end not yet stepped, its job resting: he asks, so it ends now)
    Reads.EndStep(nil)
  end
  local open, item = Reads.Open()
  if open then
    return nil, "a read is open", item and "a page of a search of one item" or "a page of his search"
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

function Scan.Shown(seek)
  if not Flow.Running(Scan.FLOW) or seek.guildId ~= c.guildId or TradingHouse.Open() ~= c.guildId then
    return nil
  end
  local place, hour, seller = Reads.Shown(seek.item, seek.kind, seek.stack, seek.price, seek.seller, seek.ends)
  if not place then
    return nil
  end
  for id, at in pairs(seen) do
    if at == place and not refused[id] then
      return { id = id, price = seek.price, link = Items.Link(seek.item, seek.kind), stack = seek.stack,
        secondsLeft = Saved.OfHours(hour) - Clock.Seconds(), seller = seller, name = Items.Name(seek.item) }
    end
  end
  return nil
end

function Scan.PlaceOf(id)
  local had = id ~= nil and c.read ~= nil and Reads.Number() == c.read and seen[id]
  local place = had and (had < 0 and -1 - had or had) or 0
  return place > 0 and place or nil
end

local function Here()
  return TradingHouse.Where() == TradingHouse.STALL
end

Signal.On("trader opened", function(guildId)
  local trader = Traders.Number(guildId)
  visit.guildId, visit.since = guildId, trader and select(2, Traders.Info(trader)) or 0
  if not byItself then
    return
  end
  local here = Here()
  if arrival then
    arrival(guildId, here)
  elseif here then
    Scan.Start(false)
  end
end)

Signal.On("page came", function()
  outAt = nil
end)

Signal.On("search failed", function(_, why)
  outAt = why == "given up" and outAt or nil      -- (said as the trader is left, of one sent too)
end)

Signal.On("trader left", function()
  late[#late + 1] = outAt
  outAt = nil
  Scan.Stop("left")
end)

Signal.On(SaveError.HEARD, function(_, _, stops)
  if stops then
    Scan.Stop("save error")
  end
end)

-- A request went out: the scan's own search is learned by it, and one that is not its own stops it.
Signal.On("search asked", function(search, kind)
  outAt = Clock.Ms()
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

-- The room is full (Room.FULL: everything rests): the scan ends where it stands. A page in hand and not yet taken
-- is let go with its job, which rests as every job does; what the scan took is kept, and its take-up reads that
-- page.
Signal.On("room changed", function(room)
  local flow = Flow.Running(Scan.FLOW)
  if room == Room.FULL and flow then
    c.why = "no room"
    Log.Add("scan S02", "the scan stops after %s page(s): add-on memory is near its limit", c.pages)
    Flow.Cancel(flow, "no room")
  end
end)

-- The player bought a listing at the trader read, or may have, that ends then: the read is told (the rule above), at once
-- or, with a page in hand, once that page is counted. `bought`: the game said so, and the listing is marked seen.
local function Moved(id, bought, ends)
  local had = id ~= nil and seen[id]
  if bought then
    seen[id] = had or 0
  end
  c.bought = c.bought + 1
  c.stale = c.stale or c.out
  if c.copied then
    c.moved = c.moved + 1
  else
    -- (one shown on a proven page stood there, whatever its end; held below 0: shown on another, TraderPage)
    local pages = Reads.Proven()
    Reads.Slid(not (had and had >= 0) and ends or nil)
    c.back = c.back or Reads.Proven() < pages
  end
  if c.shown then
    ScanBar.Show(c)
  end
end

-- He took down a listing of his own at the trader read: every page after it begins one listing later, as after a purchase. Where it
-- stood is not known (his own are not among the listings the read keeps), so the page read last is always read again.
Signal.On("listing cancelled", function(guildId)
  if Flow.Running(Scan.FLOW) and guildId == c.guildId then
    Moved(nil, false)
  end
end)

-- A purchase refused as gone (his console, console.log 122195-122225: refused, and the next press offered the same
-- id again): the read still holds the listing as standing, as it was shown, but it is never offered by its id again.
Signal.On("purchase answered", function(bought, guildId, _, _, _, ends, _, id, _, _, _, why)
  if bought and Flow.Running(Scan.FLOW) and guildId == c.guildId and id ~= nil then
    Moved(id, true, ends)
  elseif why == Dealings.GONE and id ~= nil and seen[id] ~= nil then
    refused[id] = true
  end
end)

-- A purchase the game gave up on (its own time-out) may yet be made by the server, and after the time-out the game
-- lets the next search out ahead of its answer (CanDoCommonOperation, tradinghouse_shared.lua:557): it is taken as
-- made now, for the pages (the page read last is read again), and the listing is not marked seen (it may stand). A late
-- answer that it was made costs one page more.
Signal.On("purchase given up", function(id)
  if Flow.Running(Scan.FLOW) and TradingHouse.Open() == c.guildId and id ~= nil then
    Moved(id, false)
  end
end)

GM.Scan = Scan
