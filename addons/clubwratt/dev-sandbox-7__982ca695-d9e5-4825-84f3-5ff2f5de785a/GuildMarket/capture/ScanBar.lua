-- ScanBar: a scan's activity on the bar (Work.Show): its words, its fraction and its picture, all read from the
-- scan's own context (capture/Scan's `c`), which it is handed at each call.
--
--   ScanBar.Begin(c, guildId)  the scan's first page is asked: its activity shown
--   ScanBar.Show(c)            the words and the fraction as the scan stands (the page it is on)
--   ScanBar.Page(c)            a page was taken: its goings and its listings of Shopping List items (below), and the
--                              time it took to come
--   ScanBar.Fresh(c) -> ended  a page is in hand: true where the phase of the newest listings (c.fresh) ends inside
--                              it, which a take-up's turn reads (capture/TakeUp)
--   ScanBar.Stopped(c)         the scan stops short with the proof of its range, before its read ends: the bar says
--                              so (below) and stays while the range's end is written
--   ScanBar.Said(c)            the scan has ended: one line, scan S09, of what its bar showed (below)
--   ScanBar.Hide(c)            the scan's activity taken off the bar (not while its read's end is being written)
--
-- The picture (pages-bar-design 4.1), worked out as the bar opens and handed to the drawing on the activity
-- (shown.picture; ui/Bar draws it and reads nothing of facts): the bar's axis is listing age, 0 at the left to the 30
-- days a listing runs at the right, a day a segment (DAYS). Each segment says whether past reads saw that stretch: at
-- the middle of each of its four quarters of a day, the age g, a listing put up then (now - g) was covered by the
-- trader's latest proving read (Still.Covered); a segment is unseen where half its points or more were covered by
-- none (1.0.20's rule), which the bar draws dark green, where the fill has yet to go. The picture slides with the
-- clock and shifts nothing: it is worked out from put-up times at each opening, so what past scans saw moves right as
-- time passes. Nothing past the axis's 30 days is in it: a listing runs RUN_S, the points stop at the last day, and a
-- lapsed listing is no going (below).
--   picture.now                the clock as the bar opened (seconds): ages on the axis are counted from it
--   picture.unseen[1..DAYS]    true where no scan of the trader had covered that day as the bar opened
--   picture.fresh              the seconds of listing age since the trader's newest proving read (Still.Newest) as
--                              the bar opened: the stretch at the axis's start that no read can have covered, known
--                              to the second where a day's points are too coarse to say it; 0 where it was never read
--                              (every day is unseen then)
--   picture.covered[1..hours]  true where a proving read had covered a listing put up at an age in that hour of the
--                              axis as the bar opened (Still.Covered at the hour's youngest second, its middle and
--                              its oldest second, so a read whose cover begins inside the hour counts): the hours a
--                              going can be placed at (AgeHour), so the drawing paints none of them green
--   picture.days, picture.span DAYS, and the seconds of listing age the axis spans (RUN_S)
--   picture.changes            a count that grows each time the picture does (as it opens, each page): the drawing
--                              lays it again only then
--   picture.target             the scan's target depth, the setting scanTarget (days, 0 unless he set it) as the bar
--                              opened, in seconds of listing age: the bar marks it, the words say when it is passed;
--                              0 is off (James, 2026-12-16: "0 means that it's off (it doesn't show)"): no mark, no
--                              words of it, and scan S09 says no target
--   picture.hours              the hours of listing age the axis spans (HOURS): an end is kept to the hour, so an
--                              hour is the finest the goings below can say
--   picture.sold[1..hours], picture.gone[1..hours]
--                              the goings the scan found, by the hour of listing age they stood at, added page by
--                              page (ScanBar.Page): of the listings the read knew, did not show, and that a range
--                              ending at this page would take out (Reads.Missed at Reads.Reach) above the page
--                              before's reach, every one the end would write gone, by how it would write it
--                              (Reads.Missed's `how`, one rule with the end's): how many likely sold (FREE), one a
--                              listing whatever its stack or price (James, 2026-12-16: "more indicative of number of
--                              things sold than how much they were sold for"), and how many gone otherwise
--                              (UNDERCUT, RELISTED, BOTH). A lapsed listing (its 30 days run out) is neither:
--                              Reads.Missed's `how` is false for it (ReadEnd.Sort). A page reached again adds none
--                              anew, nor the first go's of a take-up
--   picture.listed[1..hours]   the listings of items on the active Shopping List (ShoppingList.Holds) that the scan's
--                              pages showed, by the hour of listing age they stood at, as the goings' are, added page
--                              by page (ScanBar.Page) from what the page's take took (TraderPage.Took: the item its
--                              read resolved, the hour it ends), each listing once a read (a listing a page shows
--                              again is passed over by the take), his own listings aside (the read keeps none). James,
--                              2026-12-16: "just as it's encountered, the bar should turn purple for a little segment";
--                              then "show a purple tab on the bottom, but it takes precedence over the white one"
--   picture.slices, picture.most
--                              the bar's slices as the drawing last laid them (ui/ScanPicture writes them as it
--                              counts the sold into its slices, which only it can, since a slice is so many pixels
--                              wide): how many slices hold a listing likely sold and the most in one; 0 where never
--                              laid
--   picture.ms                 how long the fill takes to run to the depth the fraction says now (ui/Bar animates it):
--                              the time the page just taken took to come, from the page before it or, the first
--                              page, from the scan's asking; 0 where it is set at once (as the bar opens, a take-up
--                              begun, finishing)
--
-- On the bar, its words (pages-bar-design 4.3; ages in Text.Span's form) and its fraction, one value the screen's
-- bar fills and the widget's ring shows, that never falls (I6):
--   as it opens         "Scanning: new since 5h, whole 3d ago" (since the trader's newest proving read, Still.Newest,
--                       and its last whole read), or "Scanning: first scan of this trader" where it was never read
--                       whole; the fraction at the axis's 0
--   page by page        "Scanning: to 1d; page 12 of about 53": how deep in listing age its pages reached (the oldest
--                       listing they showed: Reads.Oldest, as the bar opened; a take-up by record from its first go's
--                       depth) and the page it is on, "of about M" where the trader was read whole before (M from its
--                       listings then), "of up to M" where it was not and Smart Trader counted its guild's members,
--                       else no M; the fraction that age over the RUN_S the axis spans. Past the target depth (the
--                       setting scanTarget, where it is on): "Scanning: to 8d, past 7d; page 31 of about 53"
--   stopped short       "Scan stopped at 1d: 12 gone" while its range's end is written (ScanBar.Stopped): what the
--                       end takes out (Reads.Missed at Reads.Reach)
--   its last page       "Scanning: finishing", the bar full, to the end of its read's writing
-- A page read again shows as that page.
--
-- In the log, as the scan ends, one line: how many days stood unscanned as the bar opened, how deep its pages
-- reached against the target, in how many pages, and the goings it drew: how many listings likely sold, in how many
-- slices of the bar and the most in one slice, and how many gone otherwise at how many hours of age, so an export
-- can hold the bar against the trader's kept reads (X04) and the S06 line's goings; and how many listings of
-- Shopping List items its pages showed, at how many hours of age:
--   scan S09: Harbingers of Dismay: bar opened 2 days unscanned; reached 1d of 7d in 10 pages: 12 listings likely
--   sold in 5 slices, the most in one 4; 3 gone otherwise at 3 ages; 2 listings of Shopping List items at 2 ages
-- ("reached 1d, no target, in 10 pages" where the target is off)
--
-- The phase of the newest listings (c.fresh, which a take-up's turn reads: capture/TakeUp). At a trader read before,
-- the pages are read newest first, so the listings put up since it was last read (c.since) lead the read; the phase
-- ends at the first page with a listing put up before then (a listing runs RUN_S from when it was put up: the time
-- left says when). It has no colour of its own on the bar since the picture came: the bar's slices are green over the
-- ages no read had seen as the bar opened (dark green ahead of them) and gold past them (ui/ScanPicture), which is
-- where those listings stand.
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Work = GM.Work
local TradingHouse = GM.TradingHouse
local SmartTrader = GM.SmartTrader
local Traders = GM.Traders
local Still = GM.Still
local Reads = GM.Reads
local Saved = GM.Saved
local Goings = GM.Goings
local Settings = GM.Settings
local ShoppingList = GM.ShoppingList
local TraderPage = GM.TraderPage
local Log = GM.Log

local ScanBar = {}

local PAGE_SLOTS = 100          -- the listings of a full page, for the bar's guess of how many pages a trader has
local LISTINGS_A_MEMBER = 30    -- the most one member of a guild can have listed
local RUN_S = 30 * 86400        -- a listing runs 30 days from when it was put up: the game's one length
local DAY = 86400
local HOUR = 3600
local HOURS = RUN_S / HOUR      -- the goings' places on the axis: an hour each, the finest an end is kept to
local DAYS = RUN_S / DAY        -- the picture's segments: a day each, over the days a listing runs
local QUARTERS = 4              -- a segment is read at the middle of each quarter of its day
local QUARTER_S = DAY / QUARTERS
local TARGET = "scanTarget"     -- the setting: how deep in listing age, in days, he wants a scan to reach
Settings.Default(TARGET, 0)     -- (0, off: James, 2026-12-16, "make that setting for the scan target default to 0")

local unseen = {}               -- the picture's days, filled in place at each opening
local covered = {}              -- its hours of age a read had covered, filled in place at each opening
local sold, gone = {}, {}       -- its goings by hour of age, emptied in place at each opening
local listed = {}               -- its listings of Shopping List items by hour of age, emptied in place at each opening
local picture = { now = 0, span = RUN_S, target = 0, unseen = unseen, covered = covered, fresh = 0, days = DAYS,
  hours = HOURS, sold = sold, gone = gone, listed = listed, ms = 0, changes = 0, slices = 0, most = 0 }
local above = 0                 -- the page before's reach: a page's goings are of the listings ending at or under it
local landed = 0                -- when the page before came (Clock.Ms), or the scan asked its first

-- The page it is on, and of how many (above): of about the pages a trader read whole before had; of up to the pages
-- its guild's members could fill (LISTINGS_A_MEMBER each).
local function Page(c)
  local pages = c.expect > 0 and math.ceil(c.expect / PAGE_SLOTS) or 0
  local page = "page " .. Text.Whole(c.next + 1)
  if pages >= c.next + 1 then
    return page .. " of about " .. Text.Whole(pages)
  elseif pages == 0 and c.most >= c.next + 1 then
    return page .. " of up to " .. Text.Whole(c.most)
  end
  return page
end

-- How deep in listing age the scan's pages reached, as the bar opened (seconds); nil where they showed none.
local function Depth(c)
  local oldest = Reads.Oldest()
  if c.upOldest and not (oldest and oldest < c.upOldest) then
    oldest = c.upOldest     -- (a take-up by record: from its first go's depth)
  end
  return oldest and math.max(0, picture.now - (Saved.OfHours(oldest) - RUN_S))
end

-- The scan's fraction on the bar, `share` of the axis; never below what it stood at.
local function Put(c, share)
  c.shown.progress = math.max(c.shown.progress or 0, share)
end

function ScanBar.Show(c)
  local depth = Depth(c)
  if c.lastMore == false then
    c.shown.label = "Scanning: finishing"
    picture.ms = 0
    Put(c, 1)
  elseif depth then
    c.shown.label = "Scanning: to " .. Text.Span(depth) .. (picture.target > 0 and depth > picture.target and ", past "
      .. Text.Span(picture.target) or "") .. "; " .. Page(c)
    Put(c, math.min(1, depth / RUN_S))
  else
    c.shown.label = c.next == 0 and c.opening or "Scanning: " .. Page(c)
    Put(c, 0)
  end
end

-- The scan stops short with the proof of its range, its read not yet ended: the bar says how deep it reached and
-- what the range's end will take out, and stays while that is written (c.stopping; capture/Scan hides it after).
local function Nothing()
end

function ScanBar.Stopped(c)
  local reach, depth = Reads.Reach(), Depth(c)
  if c.shown and reach and depth then
    c.stopping = true
    c.shown.label = "Scan stopped at " .. Text.Span(depth) .. ": " .. Text.Whole(Reads.Missed(reach, Nothing)) .. " gone"
  end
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

function ScanBar.Fresh(c)
  if not c.fresh then
    return
  end
  local newer, listings = PutUpSince(c.since)
  if newer < listings then
    c.fresh = false
    return true
  end
  return false
end

-- The picture of the trader's past reads as the bar opens (above), at `now`.
local function Picture(trader, now)
  for day = 1, DAYS do
    local seen = 0
    for q = 1, QUARTERS do
      local put = now - ((day - 1) * DAY + (q - 0.5) * QUARTER_S)
      if trader and Still.Covered(trader, put) > 0 then
        seen = seen + 1
      end
    end
    unseen[day] = seen * 2 <= QUARTERS
  end
  for h = 1, HOURS do
    local young = now - (h - 1) * HOUR      -- (the put-up of the hour's youngest second of age)
    covered[h] = trader ~= nil and (Still.Covered(trader, young) > 0 or Still.Covered(trader, young - HOUR / 2) > 0
      or Still.Covered(trader, young - HOUR + 1) > 0)
  end
end

-- The place on the axis, an hour of listing age (1 to HOURS), of a listing ending at `hour` (Saved.Hours): its age
-- as the bar opened, from when it was put up (a listing runs RUN_S).
local function AgeHour(hour)
  local age = math.max(0, picture.now - (Saved.OfHours(hour) - RUN_S))
  return math.min(HOURS, math.floor(age / HOUR) + 1)
end

-- A listing the read did not show that a range ending at this page would take out (Reads.Missed): where it is
-- the page's and goes, at its hour of age: counted as likely sold or as gone otherwise.
local function Flag(item, kind, stack, price, hour, seller, how)
  if how and hour <= above then
    local h = AgeHour(hour)
    if how == Goings.FREE then
      sold[h] = sold[h] + 1
    else
      gone[h] = gone[h] + 1
    end
  end
end

-- The page's listings of items on the active Shopping List, at their hours of age, from what its take took; whether
-- it had any.
local function Listed()
  local any = false
  for k = 1, TraderPage.Taken() do
    local item, hour = TraderPage.Took(k)
    if ShoppingList.Holds(item) then
      local h = AgeHour(hour)
      listed[h], any = listed[h] + 1, true
    end
  end
  return any
end

function ScanBar.Page(c)
  local now = Clock.Ms()
  picture.ms, landed = now - landed, now
  local changed = Listed()
  local reach = Reads.Reach()
  if reach and reach < above then
    Reads.Missed(reach, Flag, above)    -- (the stretch this page added: no listing is sorted twice)
    above, changed = reach, true
  end
  if changed then
    picture.changes = picture.changes + 1
  end
end

function ScanBar.Begin(c, guildId)
  local _, members = SmartTrader.Guild(guildId)
  c.most = members and math.ceil(members * LISTINGS_A_MEMBER / PAGE_SLOTS) or 0
  c.shown = Work.Show({ label = "Scanning", rank = Work.FRESH })
  local trader = Traders.Number(guildId)
  picture.now, picture.target = Clock.Seconds(), Settings.Get(TARGET) * DAY
  Picture(trader, picture.now)
  -- (the listings put up since the trader's newest proving read: no read can have covered them, whatever the days'
  -- points say; the bar begins green over exactly that stretch, as it did before 1.0.20, then turns gold)
  local newest = trader and Still.Newest(trader) or 0
  picture.fresh = newest > 0 and math.max(0, picture.now - newest) or 0
  for h = 1, HOURS do
    sold[h], gone[h], listed[h] = 0, 0, 0
  end
  picture.slices, picture.most = 0, 0
  above = Reads.Reach() or math.huge    -- (a take-up of the same read: on from its first go's)
  picture.ms, landed, picture.changes = 0, Clock.Ms(), picture.changes + 1
  c.shown.holds = true          -- (the bar's words, fill and ring are the scan's until it is hidden: work/Work)
  c.shown.picture = picture
  c.opening = c.never and "Scanning: first scan of this trader" or "Scanning: new since "
    .. Text.Span(picture.now - Still.Newest(trader)) .. ", whole " .. Text.Span(picture.now - Traders.Info(trader)) .. " ago"
  ScanBar.Show(c)
end

function ScanBar.Said(c)
  if not c.shown or c.shown.picture ~= picture then
    return
  end
  local days = 0
  for day = 1, DAYS do
    days = days + (unseen[day] and 1 or 0)
  end
  local likely, otherwise, otherwiseAt, onList, onListAt = 0, 0, 0, 0, 0
  for h = 1, HOURS do
    likely = likely + sold[h]
    otherwise, otherwiseAt = otherwise + gone[h], otherwiseAt + (gone[h] > 0 and 1 or 0)
    onList, onListAt = onList + listed[h], onListAt + (listed[h] > 0 and 1 or 0)
  end
  local depth = Depth(c)
  Log.Add("scan S09", "%s: bar opened %s days unscanned; reached %s%s in %s pages: %s listings likely sold in %s "
    .. "slices, the most in one %s; %s gone otherwise at %s ages; %s listings of Shopping List items at %s ages",
    c.guildName or "a trader", days, depth and Text.Span(depth) or "none",
    picture.target > 0 and " of " .. Text.Span(picture.target) or ", no target,", c.pages, likely, picture.slices,
    picture.most, otherwise, otherwiseAt, onList, onListAt)
end

function ScanBar.Hide(c)
  if c.shown and not c.ending and not c.stopping then
    Work.Hide(c.shown)
  end
end

GM.ScanBar = ScanBar
