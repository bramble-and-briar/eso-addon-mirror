-- ReadEnd: the end of a read of a trader (facts/Reads: Reads.End and Reads.EndStep are its interface, and say what
-- it does), its steps and its line, and the over of a read; it works on what the read knows (facts/ReadKnown).
--
--   ReadEnd.End(now, proof, weigh, near) -> whole    Reads.End's work once the gathering is over (its `weigh` and
--                               `near` as Reads.End resolved them)
--   ReadEnd.Step(deadlineMs) -> finished             Reads.EndStep
--   ReadEnd.ClosePage()         writes out what the listings taken since the last page changed
--   ReadEnd.Over(whole [, covered])   the read is over: written out, and "read ended" emitted
--   ReadEnd.Sort(i [, now]) -> how   how known listing i went were it taken out now, as its end writes it (`went`
--                               below, without SEARCH): Goings.FREE, UNDERCUT, RELISTED or BOTH; with `now`, false
--                               where an end then counts it lapsed. A cheaper copy counts where it stands at `now`
--                               (else the read's end's clock) by Listings.Stands. Reads.Missed hands it on, so what a page says of
--                               a listing is what the read's end will write
--   ReadEnd.Reach() -> hour      the hour a range would end at were the read open to end now (the last listing on its
--                               proven pages, plus MARGIN_H): what it did not show ending after it, it takes out;
--                               nothing where no page is proven
--   ReadEnd.MARGIN_H            the hours a range ends above that listing
--   ReadEnd.TallyFrom(trader, at) -> seconds
--                               from when a trader's tally counts what was taken out: its last whole read, else
--                               the oldest read kept that could have shown a listing (its oldest partial read),
--                               else `at`
--
-- How a read tells the listings inside its scope it did not show, by the old add-on's comparison (rule digest 2.3):
--   lapsed    its end is no later than an hour after the read: taken out, counted, no going
--   stayed    where 20 or more of them have a like among the read's new listings (same but for the end), each a like
--             of its own, and those outnumber the listings that stayed, the ends are not gone by: each such pair is one listing
--   went      every other: a going with how it went (Goings.FREE; UNDERCUT where a listing of its kind that stands
--             asked less for one: one it showed, or in a range one it did not prove gone, either standing (Listings.Stands); RELISTED where its seller has a new listing of the kind; BOTH; plus SEARCH in
--             a search), the hours it had left, its window (hours since the trader's last whole read, or since
--             the later partial read that covered it) and its last digit
-- A going's last digit, 0 to 9, is round(9 / (1 + C)): C sums, over the listings of its item and kind that stand
-- at other traders as it goes and ask less for one, w x (its price for one - theirs) / its price for one, where
-- w is 1 for a trader near its own and else what `weigh` says of that trader. No cheaper copy elsewhere gives 9.
-- THE STEPS. A step looks at the clock after each piece, and what is saved between two steps is whole:
--   1. where the ends may be off (more to tell apart than stayed), the pairs are counted (Pairing)
--   2. the listings to tell apart go in the order the read knows them, BATCH known listings at a time. All that a
--      batch's hang on is worked out first, over as many steps as it takes, and nothing written (Prepare); then in one step
--      they are taken out, their goings are written, and the tree is written out (Commit). So the tree between two steps is
--      one a batch ended with. What a batch rests on is held to the facts at each step's start (Holds): moved, the batch
--      is worked out again, as if whatever moved it (a purchase, a sale, a merge) had come before it
--   3. whole, what stands is counted and the trader's list of items written aside (Counting), begun again where a
--      listing was taken out meanwhile; then the trader's record, line and list are set in one step (Close)
--
-- The read's line counts against the known set at its start: before (with those upkeep shed), stayed, went,
-- lapsed, new, and likely sold (went with neither a cheaper one staying nor a relisting); to before, went, lapsed
-- and likely it adds what the ranges and his guilds' sales since the last whole read took out (Traders.Ranged), so
-- a line says what went in its window whichever read, or sale read from a history, found it. His own purchase is
-- no part of it: what he buys says nothing of what others buy there.
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Saved = GM.Saved
local Listings = GM.Listings
local Goings = GM.Goings
local Traders = GM.Traders
local Items = GM.Items
local Own = GM.Own
local Log = GM.Log
local Gone = GM.Gone
local Beside = GM.Beside
local Copies = GM.Copies
local Pages = GM.Pages
local K = GM.ReadKnown

local ReadEnd = {}

local floor, ceil = math.floor, math.ceil

local UNSEEN, STAYED, NEW, PAIRED, TAKEN, LAPSED, SHOWN_BEFORE, DUE = K.UNSEEN, K.STAYED, K.NEW, K.PAIRED, K.TAKEN,
  K.LAPSED, K.SHOWN_BEFORE, K.DUE
local BATCH = 4                       -- known listings whose goings are written in one step
local PIECE = 16                      -- known listings counted, or paired, between two looks at the clock
local TIMES_OFF_MIN = 20
local MARGIN_H = 1                    -- a range ends this many hours above the last listing proven shown (Reads' header)
local RUN_S = 30 * 86400              -- a listing runs 30 days from when it was put up

ReadEnd.MARGIN_H = MARGIN_H

Signal.Declare("read ended")

local r = K.r
local toGather, newItems, sellerAt = K.toGather, K.newItems, K.sellerAt
local Like, Of, State, Be, Kin, Empty = K.Like, K.Of, K.State, K.Be, K.Kin, K.Empty
local MOVED = Listings.MOVED
local sorts = {}                      -- a range's end: how many it took out by how they went (the log line)
-- The batch under way: how many of its listings are worked out, by which walk (Copies.Number) the last was, and r.moves as
-- it was. Of each by its place in the batch: its item and that item's version (`moved` false: nothing to tell apart), the
-- end in hours of the standing listing it is (false: it stands no more), how it went (false: told as it is written, where
-- a pair of the same batch may change it), its digit, band and cheaper copies.
local batch = { ready = 0, walk = 0, moves = 0 }
local itemOf, moved, endOf, howOf, clear, band, copies = {}, {}, {}, {}, {}, {}, {}
local weights = nil                   -- by trader, what a cheaper copy there weighs (Gone.Weights), asked anew at each step
-- What stands, counted a piece at a time: the next listing, r.moves as it was, the next page of its items; `pass` numbers
-- the count, and is what `sells` holds by a seller's place once the count has met a listing of his.
local count = { at = 1, moves = nil, page = 1, pass = 0, standing = 0, sellers = 0, split = 0, lowest = nil }
local sells = Pages.New()

-- What the listings taken since the last page changed of the trader: its items and its counts. Written at each write of the
-- facts too (below), beside the listings themselves: the game may save the tree between any two steps of a page.
local function PageSoFar()
  local trader = r.trader
  if r.newItems > 0 then
    Traders.AddItems(trader, newItems, r.newItems)
  end
  Traders.Counted(trader, r.pageNew, r.newItems, r.pageSellers)
  r.pageNew, r.newItems, r.pageSellers = 0, 0, 0
end

-- Writes out what the listings taken since the last page changed.
function ReadEnd.ClosePage()
  PageSoFar()
  Saved.Flush()
end

Saved.Part("reads", function()
  return true
end, function()
end, function()
  if r.open and (r.newItems > 0 or r.pageNew > 0 or r.pageSellers > 0) then
    PageSoFar()
  end
end)

-- The read is over.
function ReadEnd.Over(whole, covered)
  Saved.Flush()
  Items.Hold(r.kept and r.holds)      -- (a read kept for its take-up holds the folds: Reads.Hold)
  r.open, r.ending = false, false
  Own.Looked(whole and not r.scope and not r.again, r.now)
  Signal.Emit("read ended", r.guildId, whole, r.new, r.went, r.lapsed, r.stayed, covered or false)
end

function ReadEnd.Reach()
  return r.hour and r.hour + MARGIN_H or nil
end

-- From when the listings a range down to hour `reach` covered were put up, in seconds.
local function PutUp(reach)
  return Saved.OfHours(reach + 1) - RUN_S
end

-- From when a trader's tally counts what was taken out: its last whole read, else the oldest read kept that could
-- have shown a listing (its oldest partial read), else `at`.
function ReadEnd.TallyFrom(trader, at)
  local whole = Traders.Info(trader)
  local partials = Traders.Partials(trader)
  return whole > 0 and whole or partials > 0 and (Traders.Partial(trader, partials)) or at
end

-- The partial read kept of the goes before this end (r.partialAt: when; a read taken up again) goes, in the step that
-- keeps what stands for all of its goes.
local function DropGoes()
  if r.partialAt then
    Traders.DropPartial(r.trader, r.partialAt)
    r.partialAt = nil
  end
end

-- A read stopped short is over: kept as a partial read covering what it proved since `since` (0: nothing), and
-- the tally of what it took out added, so the next whole read's line counts it. Taken up again (Reads.Again), its next end
-- adds what it took out since, and its partial read takes the place of this one.
-- A range moves the tally's span to its end, whatever it found: the hours it watched are counted as its finds are.
local function Stopped(since)
  local from = since > 0 and ReadEnd.TallyFrom(r.trader, r.now) or nil
  DropGoes()
  Traders.AddPartial(r.trader, r.now, since, r.taken)
  r.partialAt = r.now
  Traders.AddRanged(r.trader, r.went - r.wentKept, r.lapsed - r.lapsedKept, r.likely - r.likelyKept, from, from and r.now)
  r.wentKept, r.lapsedKept, r.likelyKept = r.went, r.lapsed, r.likely
  ReadEnd.Over(false, since > 0)
  r.kept = not r.scope
end

-- Whether a listing that ends at `ends` lapsed at a read's end in `hour`: its end no later than an hour after it.
local function Lapses(ends, hour)
  return ends <= hour + 1
end

function ReadEnd.End(now, proof, weigh, near)
  ReadEnd.ClosePage()
  local whole = Saved.IsWhole(proof) and r.pages > 0 and r.more == false
  local reach = r.pages > 0 and ReadEnd.Reach()
  if r.pages > 0 and not r.came then
    Stopped(reach and PutUp(reach) or 0)      -- (taken up, and no page came: what it covered stands, as of when it did)
    return false
  end
  r.now = now
  local range = not whole and Saved.IsCovered(proof) and not r.scope and reach
  if not whole and not range then
    Stopped(0)
    return false
  end
  r.ending, r.proof, r.weigh, r.near, r.endAt = true, proof, weigh, near, 1
  r.range, r.wentAt, r.lapsedAt, r.likelyAt = range or nil, r.went, r.lapsed, r.likely
  local due, lapsed = K.Due(r.before, range or nil, Saved.Hours(now) + 1)      -- (Lapses)
  -- (the pairs are among those due: no more of these than stayed, and the ends are not off, with no pair looked for)
  r.timesOff, r.pairAt, r.pairMoves = false, due >= TIMES_OFF_MIN and due > r.stayed and 1 or nil, nil
  batch.ready, count.moves = 0, nil
  Copies.Let()
  r.kept = range and true or false    -- (a range may be taken up once its end is stepped: Reads.Again)
  if range and due + lapsed == 0 then
    r.endAt = r.before + 1            -- (nothing in its range to tell apart: over at once)
    ReadEnd.Step(nil)
  end
  return whole
end

function ReadEnd.Sort(i, now)
  if now and Lapses(select(2, State(i)), Saved.Hours(now)) then
    return false
  end
  local item, kind, stack, price, seller = Of(i)
  local each, clock, off = price / stack, now or r.now, not now and r.timesOff
  local cheaper, relisted = false, false
  local j, state, ends, itsEach, itsSeller = Kin(nil, item, kind)
  while j do
    -- (UNSEEN is left only beyond a range's scope at an end: not proven gone, it stands while its end is to come;
    -- the known set takes in listings past their end, which the end counts lapsed: those stand no more)
    cheaper = cheaper or (itsEach < each and (state == STAYED or state == PAIRED or state == SHOWN_BEFORE
      or state == UNSEEN) and Listings.Stands(Saved.OfHours(ends), clock))
    -- (the ends off: one due whose like is among the new stands under its new end, and that like is no listing put up again)
    if off and state == DUE and itsEach < each and not cheaper then
      local _, _, itsStack, itsPrice = Of(j)
      cheaper = Like(MOVED, item, kind, itsStack, itsPrice, itsSeller, NEW, ends) ~= nil
    end
    if state == NEW and seller > 0 and itsSeller == seller and not relisted then
      local _, _, itsStack, itsPrice = Of(j)
      relisted = not (off and Like(MOVED, item, kind, itsStack, itsPrice, itsSeller, DUE, ends))
    end
    j, state, ends, itsEach, itsSeller = Kin(j, item, kind)
  end
  return Goings.FREE + (cheaper and 1 or 0) + (relisted and 2 or 0)
end

-- Whether known listing i, due, has a like of its own among the read's new ones: there are as many new alike as there are due
-- alike up to it.
local function Paired(i)
  local item, kind, stack, price, seller = Of(i)
  local left = 0
  local j, state, _, _, itsSeller = Kin(nil, item, kind)
  while j do
    if itsSeller == seller and (state == NEW or state == DUE and j <= i) then
      local _, _, itsStack, itsPrice = Of(j)
      left = left + (itsStack ~= stack and 0 or itsPrice ~= price and 0 or state == NEW and 1 or -1)
    end
    j, state, _, _, itsSeller = Kin(j, item, kind)
  end
  return left >= 0
end

-- Whether the ends are off: TIMES_OFF_MIN or more of the listings due have a like among the read's new ones, and more
-- of them than stayed. Begun again where a listing of the set moved meanwhile. Returns whether it is told.
local function Pairing(deadlineMs)
  if r.pairMoves ~= r.moves then
    r.pairAt, r.pairMoves, r.apart = 1, r.moves, 0
  end
  repeat
    for i = r.pairAt, math.min(r.before, r.pairAt + PIECE - 1) do
      if State(i) == DUE and Paired(i) then
        r.apart = r.apart + 1
      end
    end
    r.pairAt = r.pairAt + PIECE
    if r.pairAt > r.before then
      r.timesOff = r.apart >= TIMES_OFF_MIN and r.apart > r.stayed
      r.pairAt = nil
      return true
    end
  until deadlineMs and Clock.Ms() >= deadlineMs
  return false
end

-- Whether what the batch has worked out so far still stands on the facts as they are: no other walk was made meanwhile (it
-- gave the item's listings out anew), no item of it and nothing the read knows moved, and every trader weighs what it did.
local function Holds()
  local reweighed
  weights, reweighed = Gone.Weights(r.trader, r.weigh, r.near)
  local holds = batch.ready == 0 or not reweighed and batch.walk == Copies.Number() and batch.moves == r.moves
  for k = 1, batch.ready do
    holds = holds and (not moved[k] or moved[k] == Listings.Version(itemOf[k]))
  end
  return holds
end

-- Works out what the batch's listings hang on, one after another. Returns whether all of them are; writes nothing.
local function Prepare(deadlineMs)
  local last = math.min(BATCH, r.before - r.endAt + 1)
  while batch.ready < last do
    local k = batch.ready + 1
    local i = r.endAt + k - 1
    local state, ends = State(i)
    moved[k] = false
    if state == DUE or state == LAPSED then
      local item, kind, stack, price, seller = Of(i)
      local read = Copies.Read(item, r.trader, r.now, deadlineMs)
      batch.walk = Copies.Number()
      if not read then
        return false                  -- (left half way: the next step goes on with it)
      end
      itemOf[k], moved[k] = item, Listings.Version(item)
      if state == DUE then
        clear[k] = Gone.Clear(r.trader, item, kind, price / stack, r.now, weights)
        band[k], copies[k] = Beside.Of(r.trader, item, kind, price / stack, r.now)
        howOf[k] = not r.timesOff and ReadEnd.Sort(i)
      end
      -- (last: it is given out, and one worked out half and begun again would be given another, or none)
      endOf[k] = Copies.Own(kind, stack, price, ends, seller) or false
    end
    batch.ready, batch.walk, batch.moves = k, Copies.Number(), r.moves
    if k < last and deadlineMs and Clock.Ms() >= deadlineMs then
      return false
    end
  end
  return true
end

-- Takes the batch's k-th listing, known listing i, out of the standing listings, where it still is.
local function Out(i, k)
  local item, kind, stack, price, seller = Of(i)
  Listings.Settle(item)
  if endOf[k] then
    Copies.Out(item, kind, r.trader, stack, price, endOf[k], seller)
  end
end

-- Known listing i, the batch's k-th, was not shown and had time left: it is one of a pair where the ends are off, or it
-- went.
local function Went(i, k)
  local item, kind, stack, price, seller = Of(i)
  local _, ends = State(i)
  local like = r.timesOff and Like(MOVED, item, kind, stack, price, seller, NEW, ends)
  if like then
    Be(like, PAIRED)
    Be(i, TAKEN)
    r.stayed, r.new = r.stayed + 1, r.new - 1
    Out(i, k)
    sorts[1] = (sorts[1] or 0) + 1
    return
  end
  local how = howOf[k] or ReadEnd.Sort(i)
  Be(i, TAKEN)
  Out(i, k)
  sorts[how] = (sorts[how] or 0) + 1
  local window = ceil((r.now - Gone.Seen(r.trader, r.wholeBefore, ends, r.now)) / 3600)
  Goings.Add(r.proof, item, kind, r.trader, stack, price, r.now, how + (r.scope and Goings.SEARCH or 0),
    ends - Saved.Hours(r.now), window > 1 and window or 1, clear[k], seller > 0 and sellerAt[seller] or 0, band[k], copies[k])
  r.went = r.went + 1
  if how == Goings.FREE then
    r.likely = r.likely + 1
  end
end

-- What the end has taken out so far, in the trader's count and its tally (a search of one item is no read of the trader:
-- the count alone): written with the listings themselves, so a UI that goes half way through leaves both true.
local function Tally(out)
  if out > 0 then
    Traders.Counted(r.trader, -out, 0, 0)
  end
  if not r.scope then
    Traders.AddRanged(r.trader, r.went - r.wentKept, r.lapsed - r.lapsedKept, r.likely - r.likelyKept,
      r.range and ReadEnd.TallyFrom(r.trader, r.now) or nil, r.range and r.now)
    r.wentKept, r.lapsedKept, r.likelyKept = r.went, r.lapsed, r.likely
  end
end

-- The batch worked out is written, whole, in this step.
local function Commit()
  local worked, out = false, 0
  for k = 1, batch.ready do
    local i = r.endAt
    r.endAt = i + 1
    if moved[k] then
      worked = true
      if State(i) == DUE then
        Went(i, k)
        out = out + 1                 -- (one of a pair too: its like was counted as its page was closed)
      else
        Be(i, TAKEN)
        Out(i, k)
        if endOf[k] then
          r.lapsed, out = r.lapsed + 1, out + 1
        else
          r.counted = r.counted - 1   -- (upkeep shed it meanwhile and counted it for the trader)
        end
      end
    end
  end
  batch.ready = 0
  if worked then
    Tally(out)
    Saved.Flush(true)                 -- (the step goes on, or writes out as it returns)
  end
end

-- Counts one listing that stands.
local function Stands(i, state, ends)
  local item, _, stack, price, place = Of(i)
  local each = price / stack
  count.standing = count.standing + 1
  count.lowest = (not count.lowest or each < count.lowest) and each or count.lowest
  if place > 0 and Pages.Get(sells, place) ~= count.pass then
    Pages.Set(sells, place, count.pass)
    count.sellers = count.sellers + 1
  end
  if not r.scope then
    K.List(item)
  end
  if i <= r.before and (state == STAYED or state == SHOWN_BEFORE)
      and Saved.OfHours(ends) - RUN_S - 1800 > r.wholeBefore then
    count.split = count.split + 1
  end
end

-- Counts what stands as the read ends: its listings, sellers and lowest price, the listings put up since the whole read
-- before, and, but for a search of one item, the trader's list of items, written aside. Begun again where a listing of
-- the set moved meanwhile. Returns whether it is done.
local function Counting(deadlineMs)
  if count.moves ~= r.moves then
    count.at, count.moves, count.page, count.pass = 1, r.moves, 1, count.pass + 1
    count.standing, count.sellers, count.split, count.lowest = 0, 0, 0, nil
    if not r.scope then
      K.ListNone()
      Traders.NewList()
    end
  end
  while count.at <= r.known or not r.scope and count.page <= K.ListPages() do
    if count.at <= r.known then
      for i = count.at, math.min(r.known, count.at + PIECE - 1) do
        local state, ends = State(i)
        if state == STAYED or state == NEW or state == PAIRED or state == SHOWN_BEFORE then
          Stands(i, state, ends)
        end
      end
      count.at = count.at + PIECE
    else
      Traders.ListItems(toGather, K.Listed(count.page, toGather))
      count.page = count.page + 1
    end
    if deadlineMs and Clock.Ms() >= deadlineMs then
      return false
    end
  end
  return true
end

-- A whole read's last step: its line, and the trader's counts, items and time. A search of one item leaves a
-- sighting instead: it is no read of the trader. The counts are of what stands: its listings, its different items
-- and its different sellers (James, 2026-12-16: "the sellers column should update"; until then a seller once met
-- stayed counted, since a page only ever adds the sellers new to the trader).
local function Close()
  local trader, proof, now = r.trader, r.proof, r.now
  local _, _, listings, items, sellers, shed = Traders.Info(trader)
  if r.scope then
    if count.lowest then
      Traders.Sighted(trader, r.scope, now, count.lowest)
    end
    return
  end
  DropGoes()
  local partials = Traders.Partials(trader)
  local rw, rl, rk, rf = Traders.Ranged(trader)
  rw, rl, rk = rw - r.wentKept, rl - r.lapsedKept, rk - r.likelyKept     -- (the tally holds this end's own: Tally)
  -- A listing it knew that was put up after the whole read before (shown first by a stopped scan between) is new
  -- in this window: out of `before`, new where it stands. Its end is kept to the nearest hour, so only one put up
  -- over half an hour after that read is certain; the line says so (SPLIT), and so that it compares whole reads.
  local splitting = r.wholeBefore > 0 and partials > 0
  local split = splitting and count.split or 0
  -- (with no whole read before, the window opens where the tally's counts do: its oldest partial read may be newer)
  local since = r.wholeBefore > 0 and r.wholeBefore or rf or (partials > 0 and Traders.Partial(trader, partials) or 0)
  if since > 0 then
    local window = ceil((now - since) / 3600)
    local flags = (partials > 0 or r.wholeBefore == 0) and Traders.OLD_PARTIAL or 0
    Traders.AddLine(proof, trader, now, window > 1 and window or 1, r.counted + shed + rw + rl - split, r.stayed - split,
      r.went + rw, r.lapsed + shed + rl, r.new + split, flags + (r.timesOff and Traders.TIMES_OFF or 0)
      + (splitting and Traders.SPLIT or 0) + (r.wholeBefore > 0 and Traders.AFTER_WHOLE or 0), r.likely + rk)
  end
  local _, different = Traders.SetItems(proof, trader)
  Traders.Counted(trader, count.standing - listings, different - items, count.sellers - sellers)
  Traders.Whole(proof, trader, now)
end

-- A range's last step: the trader's count, the partial read it keeps (covering what it proved) and its tally, and
-- one line: what it took out by how, and how deep its range reached.
local function CloseRange()
  local went, lapsed = r.went - r.wentAt, r.lapsed - r.lapsedAt
  local since = PutUp(r.range)
  Log.Add("scan S06", "%s: a scan stopped short took out %s of the listings it knew put up in the %s hours its pages "
    .. "covered and did not show: %s free, %s undercut, %s relisted, %s both, %s lapsed; %s pairs of ends off",
    select(2, Traders.Guild(r.trader)), went + lapsed, floor((r.now - since) / 3600), sorts[Goings.FREE] or 0,
    sorts[Goings.UNDERCUT] or 0, sorts[Goings.RELISTED] or 0, sorts[Goings.BOTH] or 0, lapsed, sorts[1] or 0)
  Stopped(since)
end

function ReadEnd.Step(deadlineMs)
  if not r.ending then
    return true
  end
  if not Holds() then
    batch.ready = 0
    Copies.Let()
  end
  repeat
    local whole = true                -- (its piece ended before the deadline did)
    if r.pairAt then
      whole = Pairing(deadlineMs)
    elseif r.endAt <= r.before then
      whole = Prepare(deadlineMs)
      if whole then
        Commit()
      end
    elseif r.range or Counting(deadlineMs) then
      if r.range then
        CloseRange()
      else
        Close()
        ReadEnd.Over(true)
      end
      Empty(sorts)
      return true
    end
  until not whole or deadlineMs and Clock.Ms() >= deadlineMs
  Saved.Flush()
  return false
end

GM.ReadEnd = ReadEnd
