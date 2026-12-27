-- TakeUp: a scan of a trader that stopped short, kept per trader in the saved data while it can be taken up, the
-- one rule at his return of whether it is, and what a page read at that trader meanwhile does.
--
-- James, 2026-12-11 13:55: "anytime it is closed, we save the progress (whether or not we caused it and caught it
-- or whatever)"; his standing rule: "everything should be cancellable and resumable if possible".
--
-- The record (Traders.Scan, one text a trader, absent when none). Written at every page a scan takes in (so a UI
-- load mid-scan, which runs no end, finds it as of its last page) and as the scan ends, however it ends (Scan's
-- flow undo: Flow's Finish runs it once for his Stop and Back, the trader closing under it or a loading screen, his
-- own search, no answer, no room, a throw); let go as a scan of that trader begins anew or its whole end begins,
-- and at a UI load once past TAKE_UP_MS. Its form, Digits:
--   flags 1 (UNBROKEN: pages of it are proven read in order, facts/Reads' one value; OVER: more listings
--   missed than MISSED_MOST; DISORDERED: taken up by its record, pages came out of the order asked), began 4 (minutes since 2026: the first go of the series), at 5 (seconds since 2026:
--   its last page), next 2 (the page it stopped before, the game's count, first 0), oldest 3 (Saved.Hours: the end of the
--   last listing on its proven pages), pages 2, listings 3, new 3, bought 2, again 2; then for each listing it
--   missed 17: item 3, kind 2, stack 2, price 5, end hour 3, seller's place 2 (the listings store's own widths).
--   Missed: a listing known as its read began that ends more than SLACK_H after `oldest` and that the read did not
--   show. The store lists newest first, by end, so every other listing known that ends there was shown. Once a stopped
--   read's end is written it names none: that end took out all that ends there.
--
-- The rule at his return (TakeUp.Of): a scan of the trader begins anew where no record is, where it stopped before
-- its second page (a page costs the same), and, saying why, where no page of it was proven read in order; where its last page is more than TAKE_UP_MS ago (James, 21:58: "I would rather be able to resume
-- within 15 minutes or so"); where a new trader week has begun since its first go; where, its own read let go, more
-- than MISSED_MOST listings it passed had gone (an earlier stop may only save pages, never cost the proof: James,
-- 21:31; the same read holds what it missed itself); where a take-up of it by its record found the pages out of the
-- order asked (DISORDERED). Else it
-- is taken up, one of two ways, by what memory still holds:
--   the same read   the read Reads keeps is the stopped scan's own (nothing read elsewhere since): Reads.Again,
--                   its listings taken by the game's id (`seen`); a page read at that trader meanwhile (his
--                   search, an item's search, the Buy List's round, Find Deals) is taken into it beside its own
--                   pages (TakeUp.Beside, TakeUp.Take: Reads.Beside, Reads.Aside): it adds and proves nothing
--   by its record  anything else let that read go (another trader's read, a fold, a forget, a UI load): a new
--                   read, in which every listing known that ends after the record's oldest + SLACK_H is taken as
--                   shown by the first go, save the missed (Reads.ShownAbove). The page it turns to must begin
--                   ANCHOR_H after that (TakeUp.Joins), so every listing ending before it stands there or later
-- Either way its end may be whole by the four proofs of its own pages; a listing the first go showed that went
-- since stays held until the next whole read.
--
--   TakeUp.Note(c, seen)       Scan, after each page it takes in, before its read is ended short and as it ends: its
--                              context (c) and its table of the listings its read took (TraderPage). Keeps the record
--                              while the last page proven says more follow; else lets it go. As it ends, where the read
--                              is kept, the same read too
--   TakeUp.Begun(guildId)      Scan, as its read opens: while it runs, that trader's record is no take-up
--   TakeUp.Clear(guildId)      Scan, as a scan of that trader begins anew or its whole end begins; Search, as its
--                              one page of the whole store ends whole
--   TakeUp.Of(guildId) -> note | nil, why   the note where a scan of that trader begun now takes it up (note.same:
--                              by its own read; else by its record); else nothing and, where one is kept, which
--                              limit failed, in words the player reads (Scan's "scan began", features/trader's
--                              alert). note: began, at (seconds), next, oldest, pages, listings, newAll, bought,
--                              again, missed, text, and with the same read: read, search, seen
--   TakeUp.From(note) -> page  the game's page (first 0) a take-up asks first: BACK_PAGES before `next`
--   TakeUp.Page(guildId) -> page   the same page as the player counts it (first 1); nothing where none
--   TakeUp.ShownAbove(oldest, text, missed)   Scan, a read by record begun (the note's fields): hands Reads the
--                              listings the first go showed
--   TakeUp.Ask(c, guildId, note, from) -> asked   Scan's first ask (c: its context): on the stopped scan's own
--                              search and read, the page it goes on from is asked; else nothing is asked
--   TakeUp.Sent(c, guildId, note, from)   the store's search sent anew: the take-up goes on its own read where
--                              that read is kept, else by its record; either way it turns to `from` past the newest
--   TakeUp.Joins(c, seen) -> true or false   Scan, as a page has come and before any of it is taken: whether it joins
--                              the pages proven (facts/Reads' one value). Its number follows them, or it is the page the
--                              take-up turned to and overlaps what was shown: on the same read it shows a listing off
--                              a proven page (TraderPage.Overlaps); by record it begins ANCHOR_H above the record's
--                              oldest. Every listing above it was shown then, to one go or the other
--   TakeUp.Turn(c)             Scan, as a page is taken in (c.joined: whether it joined): the page it goes on from turned
--                              to, once the newest are read (pages that joined, down to one with an older listing). Where that page joined nothing the scan reads on from the
--                              last page proven: the pages it passed, in order
--   TakeUp.Next(c) -> page     the page to ask for: the one a take-up turns to, else the one after those proven
--   TakeUp.Beside(guildId) -> true or false   opens the stopped scan's own read for the page in hand (Search)
--   TakeUp.Take(deadlineMs) -> finished   takes that page into it beside its own pages, and keeps the read again
local GM = GuildMarket
local Clock = GM.Clock
local Events = GM.Events
local Digits = GM.Digits
local Saved = GM.Saved
local Signal = GM.Signal
local Reads = GM.Reads
local Items = GM.Items
local Stands = GM.Stands
local Traders = GM.Traders
local TraderPage = GM.TraderPage
local TradingHouse = GM.TradingHouse

local TakeUp = {}

local Put, Get1, Get2, Get3, Get4, Get5 = Digits.Put, Digits.Get1, Digits.Get2, Digits.Get3, Digits.Get4, Digits.Get5

local TAKE_UP_MS = 900000      -- a stopped scan is taken up this long after its last page (James, 21:58: "I would
                                -- rather be able to resume within 15 minutes or so")
-- A scan taken up begins this many pages before the page it stopped before: listings that sold, were taken down or
-- ran out among the pages it had read pull the rest up, so the page it stopped before now begins past where it left
-- off; a page back covers up to a page's worth gone since, about ten times what his guilds' traders sold in
-- TAKE_UP_MS in export 114 (53 sales in 20 minutes over his 4 guilds, console.log 49538-50033). What it reads twice
-- adds nothing.
local BACK_PAGES = 1
local LAPSE_MS = 1000          -- after TAKE_UP_MS: the same read is let go this much later, past every test of it
-- A listing's end is kept to the nearest hour (Saved.Hours): one ending SLACK_H + 1 hours or more after the oldest
-- the first go showed ended after it, so it stood on a page that go read.
local SLACK_H = 1
-- A page turned to by record whose newest listing ends ANCHOR_H past the oldest shown has every listing ending at or
-- before oldest + SLACK_H after its first: the pages before it hold none the first go did not cover.
local ANCHOR_H = SLACK_H + 2
local MISSED_MOST = 100        -- 27 + 100 x 17 bytes: one text under Text.LONGEST
local HEAD, MISS = 27, 17
local UNBROKEN, OVER, DISORDERED = 1, 2, 4
-- Scan.WHY's word for a take-up by its record that found a page out of the order asked: it concludes nothing.
TakeUp.DISORDERED = "the listings came out of the order asked"

local buf = {}
local missed = 0               -- while a record is written: how many listings it missed
-- The note handed out by TakeUp.Of: one table, read anew from the record each time.
local note = { began = 0, at = 0, next = 0, oldest = 0, pages = 0, listings = 0, newAll = 0, bought = 0, again = 0,
  missed = 0, text = nil, same = false, read = 0, search = nil, seen = nil }
-- The read Reads keeps for the scan that stopped short last, while it may be taken up as the same read.
local kept = { guildId = nil, read = 0, search = nil, seen = nil }
local unlapse = nil             -- the undo of the timer of the kept read's lapse
local running = nil             -- the guild whose trader a scan is reading: its record is no take-up while it runs

local function Lapse()
  unlapse = nil
  Reads.Let(kept.read)
  kept.guildId = nil
end

local function AddMissed(item, kind, stack, price, hour, seller)
  missed = missed + 1
  if missed <= MISSED_MOST then
    local n = HEAD + (missed - 1) * MISS
    n = Put(buf, n, item, 3)
    n = Put(buf, n, kind, 2)
    n = Put(buf, n, stack, 2)
    n = Put(buf, n, price, 5)
    n = Put(buf, n, hour, 3)
    Put(buf, n, seller, 2)
  end
end

local function Count(value, width)
  local most = Digits.Most(width)
  return value < 0 and 0 or value > most and most or math.floor(value)
end

-- The record of the scan as it stands (c: Scan's context). Until the page it turns to has come, a take-up stopped
-- goes on from where the go before it stopped.
local function Write(trader, c)
  local pages, oldest = Reads.Proven()
  local next = (c.turn or c.jump) and math.max(pages, c.upTo) or pages
  missed = 0
  if oldest then
    Reads.Missed(oldest + SLACK_H, AddMissed)
  end
  local flags = (oldest and UNBROKEN or 0) + (missed > MISSED_MOST and OVER or 0) + (c.unordered and c.byRecord and DISORDERED or 0)
  local n = Put(buf, 0, flags, 1)
  n = Put(buf, n, Saved.Minutes(c.firstBegan or c.beganS), 4)
  n = Put(buf, n, Count(Clock.Seconds() - Saved.EPOCH, 5), 5)
  n = Put(buf, n, Count(next, 2), 2)
  n = Put(buf, n, Count(oldest or 0, 3), 3)
  n = Put(buf, n, Count(c.pages, 2), 2)
  n = Put(buf, n, Count(c.listings, 3), 3)
  n = Put(buf, n, Count(c.newAll, 3), 3)
  n = Put(buf, n, Count(c.bought, 2), 2)
  Put(buf, n, Count(c.again, 2), 2)
  local size = HEAD + (missed <= MISSED_MOST and missed or 0) * MISS
  Traders.SetScan(trader, Digits.Text(buf, 1, size))
end

function TakeUp.Begun(guildId)
  running = guildId
end

function TakeUp.Note(c, seen)
  local trader = Traders.Number(c.guildId)
  if c.readOpen == false and running == c.guildId then
    running = nil
  end
  if not trader then
    return
  elseif c.taken > 0 and (not c.search or select(3, Reads.Proven())) or c.empty then
    Traders.SetScan(trader, nil)
    return
  end
  if c.taken > 0 and c.readOpen then
    Write(trader, c)            -- (a go that took no page of its own leaves the record as it was)
  end
  if c.readOpen == false and c.read and Reads.Number() == c.read and select(2, Reads.Kept()) == c.read then
    kept.guildId, kept.read, kept.search, kept.seen = c.guildId, c.read, c.search, seen
    Reads.Hold(c.read)
    if unlapse then
      unlapse()
    end
    unlapse = Events.Later("scan: a stopped scan's read let go", TAKE_UP_MS + LAPSE_MS, Lapse)
  end
end

function TakeUp.Clear(guildId)
  if running == guildId then
    running = nil
  end
  local trader = guildId and Traders.Number(guildId)
  if trader and Traders.Scan(trader) then
    Traders.SetScan(trader, nil)
  end
end

-- Whether a record whose last page was at `at` (seconds) is past TAKE_UP_MS at `now`. A last page later than now
-- (the console's clock set back) is of no known age: past it too.
local function Past(now, at)
  return now < at or now - at > TAKE_UP_MS / 1000
end

local function Read(text)
  note.began, note.at = Saved.OfMinutes(Get4(text, 2)), Saved.EPOCH + Get5(text, 6)
  note.next, note.oldest, note.pages = Get2(text, 11), Get3(text, 13), Get2(text, 16)
  note.listings, note.newAll, note.bought, note.again = Get3(text, 18), Get3(text, 21), Get2(text, 24), Get2(text, 26)
  note.missed, note.text = (#text - HEAD) / MISS, text
  return Get1(text, 1)
end

local function MissedAt(text, m)
  local at = HEAD + (m - 1) * MISS + 1
  return Get3(text, at), Get2(text, at + 3), Get2(text, at + 5), Get5(text, at + 7), Get3(text, at + 12),
    Get2(text, at + 15)
end

-- Whether an item of a listing the record names was joined with another since: under its new item its kind has another
-- number, so the listing cannot be told among the others (Items.Fold).
local function Joined(n)
  for m = 1, n.missed do
    local item = MissedAt(n.text, m)
    if Items.Into(item) ~= item then
      return true
    end
  end
  return false
end

function TakeUp.Of(guildId)
  local trader = guildId and running ~= guildId and Traders.Number(guildId)
  local text = trader and Traders.Scan(trader)
  if not text then
    return nil
  end
  local flags = Read(text)
  local now = Clock.Seconds()
  if flags >= DISORDERED then
    return nil, "its listings came out of the order asked"
  elseif note.next <= 1 then
    return nil
  elseif flags % 2 ~= UNBROKEN then
    return nil, "it had not read from the first page in order, unfiltered"
  elseif Past(now, note.at) then
    return nil, "it stopped more than 15 min before"
  elseif (Stands.Began(now) or 0) > note.began then
    return nil, "a new trader week has begun since"
  end
  local keptGuild, keptRead = Reads.Kept()
  note.same = kept.guildId == guildId and keptGuild == guildId and keptRead == kept.read
  if flags % 4 >= OVER and not note.same then    -- (its own read holds what it missed: only the record needs the list)
    return nil, "more than " .. MISSED_MOST .. " of the listings it had passed were gone"
  elseif not note.same and Joined(note) then
    return nil, "an item it had passed was joined with another since"
  end
  note.read, note.search, note.seen = kept.read, kept.search, kept.seen
  return note
end

function TakeUp.From(n)
  return math.max(1, n.next - BACK_PAGES)
end

function TakeUp.Page(guildId)
  local n = guildId and TakeUp.Of(guildId)
  return n and TakeUp.From(n) + 1 or nil
end

function TakeUp.ShownAbove(oldest, text, n)
  Reads.ShownAbove(oldest + SLACK_H, text, n, MissedAt)
end

-- A page turned to by record whose newest listing ends at `hour` may be turned to.
local function Anchored(oldest, hour)
  return hour >= oldest + ANCHOR_H
end

-- Scan's side of a take-up, on Scan's context c. Its first go's read goes on (Reads.Again), or its record is taken
-- up: the pages, listings and purchases count on from it.
local function Resumed(c, n)
  c.resumed, c.firstBegan, c.upFrom = true, n.began, TakeUp.From(n)
  c.upMin = math.floor((Clock.Seconds() - n.at) / 60)
  c.pages, c.listings, c.newAll, c.bought, c.again = n.pages, n.listings, n.newAll, n.bought, n.again
  c.upTo = n.next               -- (where its first go stopped)
end

local function GoesOn(c, guildId, n)
  if not (n.same and Reads.Again(guildId, n.read)) then
    return false
  end
  Resumed(c, n)
  c.same, c.read = true, n.read
  return true
end

function TakeUp.Ask(c, guildId, n, from)
  if not (n.search == (TradingHouse.Search()) and GoesOn(c, guildId, n)) then
    return false
  end
  c.turn, c.search, c.takenUp = from, n.search, true
  TradingHouse.AskPage(from)
  return true
end

function TakeUp.Sent(c, guildId, n, from)
  if not GoesOn(c, guildId, n) then
    -- (by its record: a read of its own, in which what the first go showed is taken as shown)
    Resumed(c, n)
    c.byRecord, c.upOldest, c.upText, c.upMissed = true, n.oldest, n.text, n.missed
  end
  c.jump, c.takenUp = from, true
end

function TakeUp.Joins(c, seen)
  if Reads.Joins(c.page) or c.page ~= c.turn or c.unordered then
    return Reads.Joins(c.page)
  elseif c.byRecord then
    local newest, _, oldest = TraderPage.Newest(), Reads.Proven()
    return newest ~= nil and oldest ~= nil and Anchored(oldest, Saved.Hours(newest))
  end
  return TraderPage.Overlaps(seen)
end

function TakeUp.Turn(c)
  if c.turn == c.page then
    c.turn, c.wentBack = nil, not c.joined
  elseif c.jump and not c.fresh and c.more then
    -- (taken up: the newest listings read, on from the page the last scan stopped before, unless it has read that far)
    c.turn, c.jump = c.jump > (Reads.Proven()) and c.jump or nil, nil
  end
end

function TakeUp.Next(c)
  return c.turn or (Reads.Proven())
end

function TakeUp.Beside(guildId)
  local n = TakeUp.Of(guildId)
  return n ~= nil and n.same and Reads.Beside(guildId, kept.read)
end

function TakeUp.Take(deadlineMs)
  if not (Reads.Gather(deadlineMs) and TraderPage.Take(kept.seen, deadlineMs, true)) then
    return false
  end
  Reads.Aside()
  local n = TakeUp.Of(kept.guildId)
  if not (n and n.same) then
    Reads.Let(kept.read)        -- (its time ran out while the page was taken: the lapse found the read open)
  end
  return true
end

-- A stopped read's end is written: it took out all that its record says was missed (it reaches as deep as the record's
-- oldest), so the record names them no more: a take-up by it would else take another one alike for one of them. A UI that
-- goes before that finds them named.
Signal.On("read ended", function(guildId, _, _, _, _, _, covered)
  local trader = covered and guildId and Traders.Number(guildId)
  local text = trader and Traders.Scan(trader)
  if text then
    local flags = Get1(text, 1)
    Put(buf, 0, flags % 4 >= OVER and flags - OVER or flags, 1)
    Traders.SetScan(trader, Digits.Text(buf, 1, 1) .. string.sub(text, 2, HEAD))
  end
end)

-- At a UI load: a record past TAKE_UP_MS is let go, so the saved data keeps only those that may still be taken up.
-- The key `scanProbe` the probe build 1.0.5 kept its scan records under is let go with them: nothing reads it.
Saved.Part("takeup", function()
  return true
end, function(world)
  world.scanProbe = nil
  local now = Clock.Seconds()
  for trader = 1, Traders.Count() do
    local text = Traders.Scan(trader)
    if text and (#text < HEAD or Past(now, Saved.EPOCH + Get5(text, 6))) then
      Traders.SetScan(trader, nil)
    end
  end
end)

GM.TakeUp = TakeUp
