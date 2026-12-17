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
--   ReadEnd.Reach() -> hour      the hour a range would end at were the read open to end now (the oldest listing its
--                               pages showed, plus MARGIN_H): what it did not show ending after it, it takes out;
--                               nothing where its pages showed none
--   ReadEnd.TallyFrom(trader, at) -> seconds
--                               from when a trader's tally counts what was taken out: its last whole read, else
--                               the oldest read kept that could have shown a listing (its oldest partial read),
--                               else `at`
--
-- How a read tells the listings inside its scope it did not show, by the old add-on's comparison (rule digest 2.3):
--   lapsed    its end is no later than an hour after the read: taken out, counted, no going
--   stayed    where 20 or more of them have a like among the read's new listings (same but for the end) and
--             those outnumber the listings that stayed, the ends are not gone by: each such pair is one listing
--   went      every other: a going with how it went (Goings.FREE; UNDERCUT where a listing of its kind that stands
--             asked less for one: one it showed, or in a range one it did not prove gone, either standing (Listings.Stands); RELISTED where its seller has a new listing of the kind; BOTH; plus SEARCH in
--             a search), the hours it had left, its window (hours since the trader's last whole read, or since
--             the later partial read that covered it) and its last digit
-- A going's last digit, 0 to 9, is round(9 / (1 + C)): C sums, over the listings of its item and kind that stand
-- at other traders as it goes and ask less for one, w x (its price for one - theirs) / its price for one, where
-- w is 1 for a trader near its own and else what `weigh` says of that trader. No cheaper copy elsewhere gives 9.
-- The read's line counts against the known set at its start: before (with those upkeep shed), stayed, went,
-- lapsed, new, and likely sold (went with neither a cheaper one staying nor a relisting); to before, went, lapsed
-- and likely it adds what the ranges and his guilds' sales since the last whole read took out (Traders.Ranged), so
-- a line says what went in its window whichever read, or sale read from a history, found it. His own purchase is
-- no part of it: what he buys says nothing of what others buy there.
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Digits = GM.Digits
local Saved = GM.Saved
local Listings = GM.Listings
local Goings = GM.Goings
local Traders = GM.Traders
local Items = GM.Items
local Own = GM.Own
local Log = GM.Log
local Gone = GM.Gone
local Beside = GM.Beside
local K = GM.ReadKnown

local ReadEnd = {}

local floor, ceil = math.floor, math.ceil

local UNSEEN, STAYED, NEW, PAIRED, TAKEN, LAPSED, SHOWN_BEFORE, DUE = K.UNSEEN, K.STAYED, K.NEW, K.PAIRED, K.TAKEN,
  K.LAPSED, K.SHOWN_BEFORE, K.DUE
local TIMES_OFF_MIN = 20
local MARGIN_H = 1                    -- a range ends this many hours above its oldest listing shown (Reads' header)
local RUN_S = 30 * 86400              -- a listing runs 30 days from when it was put up

Signal.Declare("read ended")

local r = K.r
local kItem, kKind, kStack, kPrice, kHour, kSeller, kState = K.item, K.kind, K.stack, K.price, K.hour, K.seller, K.state
local kNext, first, toGather, newItems, sellerAt, placeOf = K.next, K.first, K.toGather, K.newItems, K.sellerAt, K.placeOf
local Like, Empty = K.Like, K.Empty
local sorts = {}                      -- a range's end: how many it took out by how they went (the log line)
local selling = {}                    -- scratch, by a seller's place: it has a listing standing (Close; emptied there)
local Lapses                          -- (below)

-- Writes out what the listings taken since the last page changed.
function ReadEnd.ClosePage()
  local trader = r.trader
  if r.newItems > 0 then
    Traders.AddItems(trader, newItems, r.newItems)
  end
  Traders.Counted(trader, r.pageNew, r.newItems, r.pageSellers)
  r.pageNew, r.newItems, r.pageSellers = 0, 0, 0
  Saved.Flush()
end

-- The read is over.
function ReadEnd.Over(whole, covered)
  Saved.Flush()
  Items.Hold(r.kept and r.holds)      -- (a read kept for its take-up holds the folds: Reads.Hold)
  r.open, r.ending = false, false
  Own.Looked(whole and not r.scope and not r.again, r.now)
  Signal.Emit("read ended", r.guildId, whole, r.new, r.went, r.lapsed, r.stayed, covered or false)
end

function ReadEnd.Reach()
  return r.oldest and r.oldest + MARGIN_H
end

-- From when a trader's tally counts what was taken out: its last whole read, else the oldest read kept that could
-- have shown a listing (its oldest partial read), else `at`.
function ReadEnd.TallyFrom(trader, at)
  local whole = Traders.Info(trader)
  local partials = Traders.Partials(trader)
  return whole > 0 and whole or partials > 0 and (Traders.Partial(trader, partials)) or at
end

-- A read stopped short is over: kept as a partial read covering what it proved since `since` (0: nothing), and
-- the tally of what it took out added, so the next whole read's line counts it (Reads.Again takes it away again).
-- A range moves the tally's span to its end, whatever it found: the hours it watched are counted as its finds are.
local function Stopped(since)
  local from = since > 0 and ReadEnd.TallyFrom(r.trader, r.now) or nil
  Traders.AddPartial(r.trader, r.now, since, r.taken)
  Traders.AddRanged(r.trader, r.went, r.lapsed, r.likely, from, from and r.now)
  Traders.AddRangedBands(r.trader, K.went, K.lapsed, 1)
  ReadEnd.Over(false, since > 0)
  r.kept = not r.scope
end

-- Whether known listing i lapsed at a read's end in `hour`: its end no later than an hour after it.
Lapses = function(i, hour)
  return kHour[i] <= hour + 1
end

function ReadEnd.End(now, proof, weigh, near)
  ReadEnd.ClosePage()
  r.now = now
  local whole = Saved.IsWhole(proof) and r.pages > 0 and r.more == false
  local range = not whole and Saved.IsCovered(proof) and not r.scope and ReadEnd.Reach()
  if not whole and not range then
    Stopped(0)
    return false
  end
  r.ending, r.proof, r.weigh, r.near, r.endAt = true, proof, weigh, near, 1
  r.range, r.wentAt, r.lapsedAt, r.likelyAt = range or nil, r.went, r.lapsed, r.likely
  local hour = Saved.Hours(now)
  local apart, due = 0, 0
  for i = 1, r.before do
    if kState[i] == UNSEEN and (not range or kHour[i] > range) then
      due = due + 1
      if Lapses(i, hour) then
        kState[i] = LAPSED
      else
        kState[i] = DUE
        if Like(kItem[i], kKind[i], kStack[i], kPrice[i], kSeller[i], NEW, kHour[i], Digits.Most(3)) then
          apart = apart + 1
        end
      end
    end
  end
  r.timesOff = apart >= TIMES_OFF_MIN and apart > r.stayed
  r.kept = range and true or false    -- (a range may be taken up once its end is stepped: Reads.Again)
  if range and due == 0 then
    r.endAt = r.before + 1            -- (nothing in its range to tell apart: over at once)
    ReadEnd.Step(nil)
  end
  return whole
end

-- Takes a known listing out of the standing listings. Returns whether it was still there.
local function Out(i)
  local at = Listings.Seek(kItem[i], kKind[i], r.trader, kStack[i], kPrice[i], kHour[i], kSeller[i])
  if at then
    Listings.Remove(at)
  end
  return at ~= nil
end

function ReadEnd.Sort(i, now)
  if now and Lapses(i, Saved.Hours(now)) then
    return false
  end
  local kind, seller, each, clock = kKind[i], kSeller[i], kPrice[i] / kStack[i], now or r.now
  local cheaper, relisted = false, false
  local j = first[kItem[i]]
  while j do
    if kKind[j] == kind then
      local state = kState[j]
      -- (UNSEEN is left only beyond a range's scope at an end: not proven gone, it stands while its end is to come;
      -- the known set takes in listings past their end, which the end counts lapsed: those stand no more)
      cheaper = cheaper or ((state == STAYED or state == PAIRED or state == SHOWN_BEFORE or state == UNSEEN)
        and kPrice[j] / kStack[j] < each and Listings.Stands(Saved.OfHours(kHour[j]), clock))
      relisted = relisted or (state == NEW and seller > 0 and kSeller[j] == seller)
    end
    j = kNext[j]
  end
  return Goings.FREE + (cheaper and 1 or 0) + (relisted and 2 or 0)
end

-- Known listing i was not shown and had time left: it is one of a pair where the ends are off, or it went.
local function Went(i)
  local item, kind, stack, price, seller = kItem[i], kKind[i], kStack[i], kPrice[i], kSeller[i]
  local like = Like(item, kind, stack, price, seller, NEW, kHour[i], Digits.Most(3))
  if r.timesOff and like then
    kState[like], kState[i] = PAIRED, TAKEN
    r.stayed, r.new = r.stayed + 1, r.new - 1
    Out(i)
    sorts[1] = (sorts[1] or 0) + 1
    return
  end
  local each, how = price / stack, ReadEnd.Sort(i)
  kState[i] = TAKEN
  local clear = Gone.Clear(r.trader, item, kind, each, r.now, r.weigh, r.near)   -- (read before the listing is taken out)
  local band, copies = Beside.Of(r.trader, item, kind, each, r.now)
  Out(i)
  sorts[how] = (sorts[how] or 0) + 1
  local window = ceil((r.now - Gone.Seen(r.trader, r.wholeBefore, kHour[i], r.now)) / 3600)
  Goings.Add(r.proof, item, kind, r.trader, stack, price, r.now, how + (r.scope and Goings.SEARCH or 0),
    kHour[i] - Saved.Hours(r.now), window > 1 and window or 1, clear, seller > 0 and sellerAt[seller] or 0, band, copies)
  r.went = r.went + 1
  K.Band(K.went, i, 1)
  if how == Goings.FREE then
    r.likely = r.likely + 1
  end
end

-- The scan's own verdict on a listing a guild's sale ended at this trader since its last whole read (Traders.Pend),
-- as Went would have judged it had the sale not been read first: undercut where a cheaper one of its item and kind
-- stands here, relisted where its seller has a new listing of the kind in this read. Kept beside the rule's own
-- `how`, which stays FREE (facts/Goings: Goings.Judge).
local judging = 0                     -- the item whose goings are being judged
local pending = {}                    -- the trader's items waiting

local function Verdict(kind, stack, price, seller)
  local each, place = price / stack, seller > 0 and placeOf[seller] or nil
  local cheaper, relisted = false, false
  local j = first[judging]
  while j do
    if kKind[j] == kind then
      local state = kState[j]
      cheaper = cheaper or ((state == STAYED or state == PAIRED or state == SHOWN_BEFORE) and kPrice[j] / kStack[j] < each)
      relisted = relisted or (state == NEW and place ~= nil and kSeller[j] == place)
    end
    j = kNext[j]
  end
  return Goings.FREE + (cheaper and 1 or 0) + (relisted and 2 or 0)
end

local function Judge(trader)
  for p = 1, Traders.Pending(trader, pending) do
    judging = Items.Into(pending[p])
    Goings.Judge(judging, trader, Verdict)
  end
  Traders.Judged(trader)
end

-- A whole read's line by age band (Traders.AddLine's `bands`): the read's own counted before and went (K.counted,
-- less the split; K.went), the tally's (Traders.RangedBands), and what upkeep shed in the oldest band: a listing it
-- shed had run its 30 days, so it was at least 30 days less the window old as the window opened. Nothing where the
-- tally counts what it keeps no bands of (begun before a build that kept them).
local lineBands = {}

local function Bands(shed)
  if not Traders.RangedBands(r.trader, lineBands) then
    return nil
  end
  for b = 1, 5 do
    lineBands[b] = lineBands[b] + K.counted[b]
    lineBands[5 + b] = lineBands[5 + b] + K.went[b]
  end
  lineBands[5] = lineBands[5] + shed
  return lineBands
end

-- A whole read's last step: its line, and the trader's counts, items and time. A search of one item leaves a
-- sighting instead: it is no read of the trader. The counts are of what stands: its listings, its different items
-- and its different sellers (James, 2026-12-16: "the sellers column should update"; until then a seller once met
-- stayed counted, since a page only ever adds the sellers new to the trader).
local function Close()
  local trader, proof, now = r.trader, r.proof, r.now
  local standing, lowest, sell = 0, nil, 0
  for i = 1, r.known do
    local state = kState[i]
    if state == STAYED or state == NEW or state == PAIRED or state == SHOWN_BEFORE then
      standing = standing + 1
      toGather[standing] = kItem[i]
      local each = kPrice[i] / kStack[i]
      lowest = (not lowest or each < lowest) and each or lowest
      local place = kSeller[i]
      if place > 0 and not selling[place] then
        selling[place], sell = true, sell + 1
      end
    end
  end
  Empty(selling)
  local _, _, listings, items, sellers, shed = Traders.Info(trader)
  if r.scope then
    Traders.Counted(trader, -(r.went + r.lapsed), 0, 0)
    if lowest then
      Traders.Sighted(trader, r.scope, now, lowest)
    end
    return
  end
  Judge(trader)
  local partials = Traders.Partials(trader)
  local rw, rl, rk, rf = Traders.Ranged(trader)
  -- A listing it knew that was put up after the whole read before (shown first by a stopped scan between) is new
  -- in this window: out of `before`, new where it stands. Its end is kept to the nearest hour, so only one put up
  -- over half an hour after that read is certain; the line says so (SPLIT), and so that it compares whole reads.
  local split, splitting = 0, r.wholeBefore > 0 and partials > 0
  for i = 1, splitting and r.before or 0 do
    local state = kState[i]
    if (state == STAYED or state == SHOWN_BEFORE) and Saved.OfHours(kHour[i]) - RUN_S - 1800 > r.wholeBefore then
      split = split + 1
      K.Band(K.counted, i, -1)
    end
  end
  -- (with no whole read before, the window opens where the tally's counts do: its oldest partial read may be newer)
  local since = r.wholeBefore > 0 and r.wholeBefore or rf or (partials > 0 and Traders.Partial(trader, partials) or 0)
  if since > 0 then
    local window = ceil((now - since) / 3600)
    local flags = (partials > 0 or r.wholeBefore == 0) and Traders.OLD_PARTIAL or 0
    Traders.AddLine(proof, trader, now, window > 1 and window or 1, r.counted + shed + rw + rl - split, r.stayed - split,
      r.went + rw, r.lapsed + shed + rl, r.new + split, flags + (r.timesOff and Traders.TIMES_OFF or 0)
      + (splitting and Traders.SPLIT or 0) + (r.wholeBefore > 0 and Traders.AFTER_WHOLE or 0), r.likely + rk, Bands(shed))
  end
  local _, different = Traders.SetItems(proof, trader, toGather, standing)
  Traders.Counted(trader, standing - listings, different - items, sell - sellers)
  Traders.Whole(proof, trader, now)
end

-- A range's last step: the trader's count, the partial read it keeps (covering what it proved) and its tally, and
-- one line: what it took out by how, and how deep its range reached.
local function CloseRange()
  local went, lapsed = r.went - r.wentAt, r.lapsed - r.lapsedAt
  Traders.Counted(r.trader, -(went + lapsed), 0, 0)
  local since = Saved.OfHours(r.range + 1) - RUN_S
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
  repeat
    for _ = 1, 4 do
      local i = r.endAt
      if i > r.before then
        if r.range then
          CloseRange()
        else
          Close()
          ReadEnd.Over(true)
        end
        Empty(sorts)
        return true
      end
      r.endAt = i + 1
      if kState[i] == LAPSED then
        kState[i] = TAKEN
        if Out(i) then
          r.lapsed = r.lapsed + 1
          K.Band(K.lapsed, i, 1)
        else
          r.counted = r.counted - 1   -- (upkeep shed it meanwhile and counted it for the trader)
          K.Band(K.counted, i, -1)
        end
      elseif kState[i] == DUE then
        Went(i)
      end
    end
    Saved.Flush()
  until not deadlineMs or Clock.Ms() >= deadlineMs
  return false
end

GM.ReadEnd = ReadEnd
