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
--                              it goes on in the same read, so it can still end whole (a purchase off a page it
--                              has read: the page read last is read again, below)
--   Scan.Start(asked) -> flow, or nothing, why and whose
--                              begins a scan of the trader that is open. `asked`: the player asked for it (a
--                              screen's button); without it a scan begins only while the player has started no
--                              search of his own this visit. Refused: "no trader", "his search", "running", "a
--                              read is open" (whose: "the last scan's end", "a page of a search of one item", "a
--                              page of his search": the read being written), and whatever the flow's first step
--                              ends as ("no room", "filters")
--   Scan.Stop(why)             ends the scan under way; what it read is kept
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
--   Scan.TakeUp() -> page      the page a scan of the trader open would be taken up from, begun now (the first
--                              page is 0): the last page the stopped scan read, read again (BACK_PAGES); nothing
--                              where it would begin at the first page
--   Scan.Resumes(guildId) -> page   the same for a named trader while no scan runs: the page its stopped scan would
--                              be taken up from at its next scan (the Scans' "resume"); nothing where it would
--                              begin at the first page
--   Scan.Progress() -> pages, listings   how many pages the scan under way has taken in and how many listings
--                              of them the read took; nothing where no scan runs
--   Scan.Kept(search) -> true or false   a page of that search is a stopped scan's own, whose read its take-up
--                              goes on (below): no other read is to be made of it meanwhile
--   Scan.Shown(seek) -> listing   of the scan under way at the trader open, a listing a page of its read showed
--                              and the read still holds as standing, of seek = { item, kind, guildId, stack,
--                              price, seller (name, or nil for any), ends (or nil) }: as capture's step
--                              "purchase: send" takes it, { id, price, link, stack, secondsLeft, seller, name },
--                              with the game's id of it as the page gave it. The game buys a listing of the
--                              trader open by its id from any page (console.log 20992, the old add-on's probe on
--                              his console: a listing seen on page 2, page 1 in hand, bought), so a purchase of it
--                              needs no search: the scan, held, owes the page read last (below). Nothing where no
--                              scan of that trader runs or its read was shown none such
--
-- On the bar (Work.Show): from its first page to the end of its read's writing a scan shows "Scanning: page N"
-- and a fraction: "of about M" where the trader was read whole before (M from its listings then), "of up to M"
-- where it was not and Smart Trader counted its guild's members, else no M; "Scanning: finishing" from its
-- last page on; a page read again shows as that page. Its jobs carry no label of their own. In the log: one "scan:"
-- line as it ends, with what it read, and, where he bought at the trader during it, how many pages it read again.
--
-- The bar's phases (Work.Phase). The pages are read newest first, so the listings put up since the trader was last
-- read lead the read, and a scan stopped early has them (its partial read covers them: Reads.End's `newest`).
-- Where the trader was read before this visit (or a scan of this visit began before this one) and the scan begins
-- at the first page, that stretch is the phase of the newest listings: the bar is green until the first page with
-- a listing put up before then (a listing runs RUN_S from when it was put up: the time left says when); a scan
-- taken up after its search was sent anew turns there to the page it stopped before (below). The phase ends inside
-- that page, at the share of its listings that were newer. A page read by a search of his this visit (his empty
-- search's first page) is still in the phase: the time decides, not whether a listing is known. At a trader never
-- read every listing is new: a scan of it from the first page is green all the way. The rest of a scan, and all
-- of a scan taken up at a later page, is gold. The words are the same in both colours.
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
-- trader's scan begins again within TAKE_UP_MS of its stop, in this UI load and in the trader week its first go
-- began in (James, 21:58: "I would rather be able to resume within 15 minutes or so"), and where its read can go on
-- (Reads.Again: no other read made since, so a page of a search read meanwhile, his or the Buy List round's, ends
-- it; its first go from the first page, unfiltered, no page skipped). Else it begins from the first page. An earlier stopped scan may only save pages, never cost the proof (James, 21:31).
-- Two goes, one read: the listings the first go took are passed over (TraderPage's `seen` is kept), its pages and
-- listings count on, and the end proves the two goes whole together. Where the search in hand is still its own (the
-- trader not left, nothing else searched) it asks for the page it goes on from; else (a later visit) it sends the
-- store's search anew, reads from the first page while the page in hand holds only listings put up since its first
-- go began (the phase of the newest listings: all of them, however many pages they fill), and at the first page
-- with an older one turns to the page it goes on from, unless it has read that far. The page it goes on from is
-- BACK_PAGES before the page it stopped before, the last its first go read, and must still show a listing that go
-- took and that ends strictly before the page's first listing (TraderPage.Older: a listing tied with it in its end
-- may stand either side of it, and a search sent anew may order a tie the other way). Listings are in the order of
-- their ends (every listing runs RUN_S), the same in a search sent anew, so every listing ending after it stands at
-- that page or later; every listing before it either stood when the
-- first go read past it (shown then) or was put up since that go began (in the phase of the newest). Where the page
-- shows none (more than a page's worth gone among the pages read) or is no more, the scan reads the pages it
-- passed after all, in order, in the same read, and is whole by a fresh scan's own proof. What moves unseen is what
-- moves during any scan: another player's purchases. Leaving the trader cancels his search (a page of it in flight
-- is never read: Scan.Kept), and a UI load forgets the stop: a scan begins at the first page.
--
-- The four proofs (Saved.Whole), as this file fills them:
--   the last page said no more   the highest page taken in order said itself that no page follows; an answer with
--                                no listing after the first page is never a page taken
--   no page skipped              it began at the first page, every page came in order, and no page is owed a
--                                reading again after a purchase (below)
--   unfiltered                   every page was of the add-on's own whole-store search, its filters read as none
--   never changed                the search in hand and the store open are, at its end, the ones it began with
--
-- A purchase by the player at the trader it reads. A listing bought off a page that came moves every listing after
-- it up one place: each page from its own to the page that came last gains at its end the first listing of the
-- page after it. All of those were read but one, the listing that moved onto the page that came last from the
-- first page not read. So the scan reads the page that came last again (it is owed: the proof waits for it), then
-- goes on in order; the listings it already took are passed over (TraderPage's `seen`), and the listing bought is
-- marked seen, so a page copied before the purchase never takes it back in. Purchases that come before the page
-- owed has come again owe nothing more up to a page's worth (PAGE_SLOTS): the one reading again shows every listing
-- they moved onto it; each page's worth beyond that owes the page before it too (the review of `whole`, 1.2). A page
-- asked for and not yet come as the purchase is answered may come as it was before or after it (the game sends a
-- page that waits out the search's cooldown after a purchase sent meanwhile): its answer is dropped, and it is
-- asked again in order. A listing bought off a page not read moves nothing read: nothing is owed. Another player's
-- purchase moves the pages the same way unseen: the proof does not cover it.
--
-- However it ends, a page it asked for that the game still holds back unsent (its cooldown) is withdrawn
-- (TradingHouse.Withdraw), so nothing of the scan's goes out after it; one already sent is noted as awaited by
-- nobody: as it lands it is not read (Search) and the trader's results it makes active give his tab's list back
-- (src/features/trader/Stock.lua).
--
-- What stops it: the trader left ("left"), a search not its own ("his search"), a page asked for that the game
-- gave up unsent ("given up": its pending search was cancelled), a page that never comes after
-- TRIES_MOST asks ("no answer"), the pool near its limit ("no room": one line in the log), PAGES_MOST pages, a
-- cancel. However it ends, the read is ended once and "scan ended" is told once.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Text = GM.Text
local Flow = GM.Flow
local Work = GM.Work
local Room = GM.Room
local TradingHouse = GM.TradingHouse
local SmartTrader = GM.SmartTrader
local Saved = GM.Saved
local Reads = GM.Reads
local Traders = GM.Traders
local Stands = GM.Stands
local TraderTable = GM.TraderTable
local TraderPage = GM.TraderPage
local Items = GM.Items

local Scan = {}

Scan.FLOW = "scan"
Scan.WHY = { "left", "his search", "given up", "no answer", "no room", "too many pages", "an empty answer", "taken up",
  "a page skipped", "a purchase moved the pages", "filtered", "the search changed", "the last page not reached",
  "the page taken up from not read" }

local ANSWER_MS = 20000         -- a page asked for that has neither come nor failed by then is asked for again
local RETRY_MS = 2000           -- after a page did not come, before it is asked for again: this much a try
local GIVEN_UP_MS = 250         -- after a pending page was given up: the trader left is told within this, where it was
local TRIES_MOST = 4            -- times one page is asked for before the scan gives up
local PAGES_MOST = 300
local WORK_MS = 120000          -- the longest a page's taking or a read's gathering may run
local PAGE_SLOTS = 100          -- the listings of a full page, for the bar's guess of how many pages a trader has
local LISTINGS_A_MEMBER = 30    -- the most one member of a guild can have listed
local HALF_PAGES = 15
local TAKE_UP_MS = 900000      -- a stopped scan is taken up this long after it stopped (James, 21:58: "I would rather be
                                -- able to resume within 15 minutes or so")
-- A scan taken up begins this many pages before the page it stopped before: listings that sold, were taken down or
-- ran out among the pages it had read pull the rest up, so the page it stopped before now begins past where it left
-- off; a page back covers up to PAGE_SLOTS gone since, about ten times what his guilds' traders sold in TAKE_UP_MS in
-- export 114 (53 sales in 20 minutes over his 4 guilds, console.log 49538-50033). What it reads twice adds nothing.
local BACK_PAGES = 1
local RUN_S = 30 * 86400        -- a listing runs 30 days from when it was put up: the game's one length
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
-- Where the last scan that stopped short can be taken up, and what its read had come to (`unbroken`: begun at the
-- first page, unfiltered, no page skipped, so a go on its own search may end it whole).
local stopped = { guildId = nil, search = 0, next = 0, at = 0, unbroken = false, read = 0, pages = 0, listings = 0,
  newAll = 0, bought = 0, again = 0, began = 0 }
-- The trader open: the time its newest listings are counted from (its last read before this visit, then the
-- beginning of the last scan of this visit); 0 where it was never read.
local visit = { guildId = nil, since = 0 }

local function Reset()
  for k in pairs(c) do
    c[k] = nil
  end
  c.pages, c.listings, c.tries, c.next, c.first, c.newAll, c.expect, c.most = 0, 0, 0, 0, 0, 0, 0, 0
  c.plain, c.skipped, c.empty, c.readOpen, c.ending, c.told = true, false, false, false, false, false
  -- (a purchase: c.owed, the page owed a reading again; c.out, a page asked for and not come; c.copied, a page come
  -- and not yet counted; c.stale, the answer of the page out is dropped; c.staleCopy, the page copied is read again
  -- once taken; c.bought, purchases at this trader; c.again, the pages read again after one; c.owedBy, purchases
  -- off pages read since a page was owed)
  c.out, c.copied, c.stale, c.staleCopy, c.bought, c.again, c.owedBy = false, false, false, false, 0, 0, 0
end

-- Whether the pages so far ran newest first, unbroken, from the first: what a partial read may say it covered.
local function Unbroken()
  return c.first == 0 and not c.skipped and not c.owed and c.pages > 0
end


local function Tell(whole, why)
  if not c.told then
    c.told = true
    if visit.guildId == c.guildId then
      visit.since = math.max(visit.since, c.beganS or 0)
    end
    Log.Add("scan", "%s: %s after %s page(s) and %s listing(s) in %.0f s%s; %s of the listings were not known before%s",
      c.guildName or "a trader", whole and "read whole" or "not whole (" .. tostring(why) .. ")", c.pages, c.listings,
      (Clock.Ms() - (c.began or Clock.Ms())) / 1000, c.resumed and (", taken up from page " .. (c.upFrom + 1)
      .. " of a scan stopped " .. c.upMin .. " min before" .. (c.wentBack and ", the pages it passed read after all" or ""))
      or "", c.newAll, c.bought > 0 and "; " .. c.again .. " page(s) read again after a purchase" or "")
    Signal.Emit("scan ended", c.guildId, whole, why, c.pages, c.listings)
  end
end

-- The bar's word and fraction for the scan: the page it is on, and how far `done` pages are (c.next, or a part of
-- a page where the newest listings end inside it). A trader read whole before: of about the pages its listings
-- then made. One never read whole whose guild Smart Trader counted: of up to the pages its members could fill
-- (LISTINGS_A_MEMBER each). Neither known: a fraction that nears full and never reaches it, each HALF_PAGES pages
-- taking half of what is left, so it moves and promises no end.
local function Gauge(done)
  local pages = c.expect > 0 and math.ceil(c.expect / PAGE_SLOTS) or 0
  local page = "Scanning: page " .. Text.Whole(c.next + 1)
  if c.lastMore == false then
    return "Scanning: finishing", 1
  elseif pages >= c.next + 1 then
    return page .. " of about " .. Text.Whole(pages), done / pages
  elseif pages > 0 then
    return page, 0.95
  elseif c.most >= c.next + 1 then
    return page .. " of up to " .. Text.Whole(c.most), done / c.most
  end
  return page, Work.Nearing(done, HALF_PAGES)
end

local function Show()
  c.shown.label, c.shown.progress = Gauge(c.next)
end

-- Of the listings of the page in hand, how many were put up after `since`, and how many it holds.
local function PutUpSince(since)
  local now, newer, listings = Clock.Seconds(), 0, 0
  for slot = 1, TradingHouse.Slots() do
    local link, _, _, _, _, _, left = TradingHouse.Listing(slot)
    if link then
      listings = listings + 1
      if now + left - RUN_S > since then
        newer = newer + 1
      end
    end
  end
  return newer, listings
end

-- The phase of the newest listings ends in the page in hand where a listing of it is older, at the share of it that
-- was newer: gold from there.
local function Fresh()
  if not c.fresh then
    return
  end
  local newer, listings = PutUpSince(c.since)
  if newer < listings then
    local _, progress = Gauge(c.page + (listings > 0 and newer / listings or 0))
    c.shown.progress, c.fresh = progress, false
    Work.Phase(c.shown, Work.GOLD)
  end
end

-- Notes where a scan that stopped short of the last page can be taken up: the page after the highest it took.
local function Stopped()
  if c.search and c.lastMore == true and not c.empty then
    stopped.guildId, stopped.search, stopped.next, stopped.at = c.guildId, c.search, c.next, Clock.Ms()
    stopped.began = c.firstBegan or c.beganS
    stopped.unbroken, stopped.read = c.first == 0 and not c.skipped and c.plain, c.read
    stopped.pages, stopped.listings, stopped.newAll, stopped.bought, stopped.again = c.pages, c.listings, c.newAll,
      c.bought, c.again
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

-- The flow's undo for the bar: the scan's word goes with the flow, unless the read's end is still being written
-- (its job takes the word off as it ends).
local function HideShown()
  if c.shown and not c.ending then
    Work.Hide(c.shown)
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

-- Whether a scan of that guild's trader begun now goes on from where the last one stopped (TAKE_UP_MS, this UI
-- load: the note lives in memory only; in the trader week its first go began in; its read the last one made).
local function TakesUp(guildId)
  return stopped.guildId == guildId and Clock.Ms() - stopped.at <= TAKE_UP_MS and stopped.next > 1
    and (Stands.Began(Clock.Seconds()) or 0) <= stopped.began and stopped.unbroken and Reads.Number() == stopped.read
end

-- The page a scan taken up goes on from: BACK_PAGES before the page it stopped before, never the first.
local function From()
  return math.max(1, stopped.next - BACK_PAGES)
end

-- The first ask of a scan: the page a take-up goes on from on its own search (going on its first go's read where
-- that read may still end whole), or the store's search sent anew. Returns false and why where it was not sent.
-- Its first go's read goes on (Reads.Again): the pages, listings and purchases count on from it.
local function GoesOn(guildId)
  if not (stopped.unbroken and Reads.Again(guildId, stopped.read)) then
    return false
  end
  c.resumed, c.read, c.firstBegan, c.upFrom = true, stopped.read, stopped.began, From()
  c.upMin = math.floor((Clock.Ms() - stopped.at) / 60000)
  c.pages, c.listings, c.newAll, c.bought, c.again = stopped.pages, stopped.listings, stopped.newAll,
    stopped.bought, stopped.again
  return true
end

local function FirstAsk(guildId, takeUp, from)
  if takeUp and stopped.search == (TradingHouse.Search()) and GoesOn(guildId) then
    -- (the pages from the first are its first go's; the page asked for is the overlap)
    c.next, c.search, c.takenUp, c.overlap = from, stopped.search, true, true
    TradingHouse.AskPage(from)
  else
    local sent, why = SendStore()
    if not sent then
      return false, why
    end
    -- (a later visit, or after another search: the store's search anew, its newest listings read, then the page it
    -- goes on from, under the overlap proof; where its read cannot go on, a scan of its own from the first page)
    if takeUp and GoesOn(guildId) then
      c.jump, c.takenUp = from, true
    end
  end
  c.out = true
  return true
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
  c.guildId, c.guildName, c.began, c.beganS = guildId, guildName, Clock.Ms(), Clock.Seconds()
  local takeUp = TakesUp(guildId)
  stopped.guildId = nil
  local from = takeUp and From() or 0
  local sent, why = FirstAsk(guildId, takeUp, from)
  if not sent then
    return Flow.End(why)
  end
  Flow.Took(flow, TradingHouse.Withdraw, TradingHouse.STORE)   -- (its page not yet sent, or awaited by nobody)
  Flow.Took(flow, TellStopped, flow)
  if not c.resumed then
    for k in pairs(seen) do
      seen[k] = nil
    end
    Reads.Begin(guildId, guildName, Clock.Seconds(), TraderPage.Me())
    c.read = Reads.Number()
  end
  c.readOpen = true
  Flow.Took(flow, EndRead)
  local trader = Traders.Number(guildId)
  if trader then
    local whole, _, listings = Traders.Info(trader)
    c.expect = whole > 0 and listings or 0
  end
  c.since = visit.guildId == guildId and visit.since or 0
  if c.jump then
    c.since = c.firstBegan    -- (its newest listings: all put up since its first go began, which that go never saw)
  end
  c.fresh = c.first == 0 and (not c.resumed or c.jump ~= nil) and (c.since > 0 or not c.jump)     -- (never read: every listing is newer than 0)
  local _, members = SmartTrader.Guild(guildId)
  c.most = members and math.ceil(members * LISTINGS_A_MEMBER / PAGE_SLOTS) or 0
  c.shown = Work.Show({ label = "Scanning", rank = Work.FRESH })
  Work.Phase(c.shown, c.fresh and Work.GREEN or Work.GOLD)
  Flow.Took(flow, HideShown)
  Show()
  AddJob("gather", "scan: the known listings", GatherStep)
  Signal.Emit("scan began", guildId, c.takenUp == true, c.takenUp and (c.jump or from) or 0)
  return Flow.NEXT
end)

Flow.Step("scan: await the page", function(flow, _, signal, search, page, slots, more)
  if signal == "page came" and search == c.search then
    c.out = false
    if c.stale then
      c.stale = false           -- (asked before a purchase moved the pages: asked again)
      return Flow.To("scan: ask")
    end
    c.copied = true
    local _, kind, plain = TradingHouse.Search()
    c.page, c.slots, c.more = page, slots, more
    c.plain = c.plain and kind == TradingHouse.STORE and plain == true
    TraderPage.Copy()
    return Flow.NEXT
  end
  if signal == "search failed" and page == "given up" then
    c.out = false
    c.givenUp = true        -- (the game gives a pending search up as the trader is left, too: that word comes next)
    return Flow.To("scan: wait to ask")
  end
  if signal == Flow.TIMEOUT or (signal == "search failed" and (search == c.search or not c.search)) then
    c.out = false
    c.tries = c.tries + 1
    if c.tries >= TRIES_MOST then
      return Flow.End("no answer")
    end
    return Flow.To("scan: wait to ask")
  end
  return Flow.Wait(ANSWER_MS, "page came", "search failed")
end)

-- The page's place among the pages taken: the next in order, one read again, or one past a gap. A page copied
-- before a purchase moved the pages is owed a reading again: the scan goes back to it. The page owed, come again,
-- is paid.
local function Count()
  Fresh()
  if c.page >= c.next then
    c.skipped = c.skipped or c.page > c.next
    c.next, c.lastMore = c.page + 1, c.more
  end
  if c.anchorAt == c.page then
    -- (the page it turned to must show a listing its read took: then every listing above it was shown, to one go or
    -- the other; where none shows, the pages it passed are read after all, in order)
    c.anchorAt = nil
    if TraderPage.Older() == 0 then
      c.next, c.wentBack = c.backTo, true
    end
  end
  if c.jump and not c.fresh and c.more then
    -- (taken up: the newest listings read, on from the page the last scan stopped before)
    if c.jump > c.next then
      c.backTo, c.next, c.anchorAt = c.next, c.jump, c.jump
    end
    c.jump = nil
  end
  c.copied = false
  if c.overlap then
    -- (the first page of a go that goes on its first go's read: it must still show a listing that go took; where it
    -- shows none, the pages before it are read after all, from the first, in order)
    c.overlap = nil
    if TraderPage.Older() == 0 then
      c.next, c.wentBack = 0, true
    end
  end
  if c.staleCopy then
    c.staleCopy, c.next = false, c.owed
  elseif c.owed == c.page then
    c.owed, c.owedBy, c.again = nil, 0, c.again + 1
  end
  c.pages, c.listings, c.tries, c.newAll = c.pages + 1, c.listings + TraderPage.Taken(), 0, c.newAll + (c.new or 0)
  Show()
  Signal.Emit("scan page", c.guildId, c.page, c.new, TraderPage.Taken() - c.new + TraderPage.Passed(), c.more)
end

Flow.Step("scan: take the page", function(flow, _, signal, what)
  if signal == nil then
    if c.slots == 0 and (c.anchorAt == c.page or c.overlap) then
      c.copied, c.anchorAt, c.overlap, c.wentBack = false, nil, nil, true   -- (the page taken up from is no more)
      c.next = c.backTo or 0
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
  end
  Count()
  if c.page == c.next - 1 and not c.more then
    return Flow.To("scan: end")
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
  elseif c.takenUp and (c.first > 0 or c.skipped) then
    return "taken up"
  elseif c.skipped then
    return "a page skipped"
  elseif c.owed then
    return "a purchase moved the pages"
  elseif c.anchorAt then
    return "the page taken up from not read"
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
  HideShown()
  Tell(reason == "done", reason ~= "done" and "failed" or nil)
end

Flow.Step("scan: end", function()
  local search, kind, plain = TradingHouse.Search()
  local same = search == c.search and TradingHouse.Open() == c.guildId
  local unfiltered = c.plain and kind == TradingHouse.STORE and plain == true
  local proof = Saved.Whole(c.pages > 0 and c.lastMore == false and not c.empty and c.why == nil,
    c.first == 0 and not c.skipped and not c.owed and not c.anchorAt, unfiltered, same)
  local covered = Unbroken()
  c.readOpen = false
  if Reads.End(Clock.Seconds(), proof, TraderTable.Rank, TraderTable.Near, covered) then
    c.ending = true
    Work.Add({ name = "scan: the read's end", rank = Work.FRESH, step = EndStep, done = Ended })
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
  if c.ending then
    return nil, "a read is open", "the last scan's end"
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
    if at == place then
      return { id = id, price = seek.price, link = Items.Link(seek.item, seek.kind), stack = seek.stack,
        secondsLeft = Saved.OfHours(hour) - Clock.Seconds(), seller = seller, name = Items.Name(seek.item) }
    end
  end
  return nil
end

function Scan.Kept(search)
  return not Flow.Running(Scan.FLOW) and stopped.unbroken and stopped.search == search
    and TakesUp(stopped.guildId) and TradingHouse.Open() == stopped.guildId
end

function Scan.Resumes(guildId)
  if not Flow.Running(Scan.FLOW) and TakesUp(guildId) then
    return From()
  end
  return nil
end

function Scan.TakeUp()
  local guildId = TradingHouse.Open()
  if guildId and TakesUp(guildId) then
    return From()
  end
  return nil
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

-- The player bought a listing at the trader read, or may have: where it was on a page that came, the page that came
-- last is owed a reading again (the rule above). `bought`: the game said so, and the listing is marked seen.
local function Moved(id, bought)
  local read = seen[id] or c.copied
  if bought then
    seen[id] = read or true
  end
  c.bought = c.bought + 1
  c.stale = c.stale or c.out
  if c.copied and not c.staleCopy then
    c.staleCopy, c.owed, c.owedBy = true, c.page, 0
  elseif read and not c.owed then
    c.next = c.next - 1
    c.owed, c.owedBy = c.next, 0
  end
  if (read or c.copied) and c.owed then
    -- (each further page's worth of purchases before the page owed comes moves one more listing past it: one page
    -- further back is owed)
    c.owedBy = c.owedBy + 1
    if c.owedBy > PAGE_SLOTS and (c.owedBy - 1) % PAGE_SLOTS == 0 and c.owed > 0 then
      c.owed = c.owed - 1
      c.next = c.copied and c.next or c.owed
    end
  end
  if c.shown then
    Show()
  end
end

Signal.On("purchase answered", function(bought, guildId, _, _, _, _, _, id)
  if bought and Flow.Running(Scan.FLOW) and guildId == c.guildId and id ~= nil then
    Moved(id, true)
  end
end)

-- A purchase the game gave up on (its own time-out) may yet be made by the server, and after the time-out the game
-- lets the next search out ahead of its answer (CanDoCommonOperation, tradinghouse_shared.lua:557): it is taken as
-- made now, for the pages (the page read last owed again), and the listing is not marked seen (it may stand). A late
-- answer that it was made owes one page more.
Signal.On("purchase given up", function(id)
  if Flow.Running(Scan.FLOW) and TradingHouse.Open() == c.guildId and id ~= nil then
    Moved(id, false)
  end
end)

GM.Scan = Scan
