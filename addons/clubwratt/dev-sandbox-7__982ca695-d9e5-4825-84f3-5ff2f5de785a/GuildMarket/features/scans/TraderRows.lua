-- TraderRows: the rows of the Scans. A row is a trader's number in facts/Traders, or, for a guild on record this
-- week whose trader has no number (Stands.Unread: never read) and for a guild of his own never read, the guild's
-- id below 0: a guild of his by the game's name for it, another as Smart Trader names the guild, else by the trader it hired, else by where it stands. Its cells are worded from
-- the trader's record (Traders.Info, Traders.Place, Traders.Partial), from the columns of the engine's reading of
-- the traders (ItemReadings.Guilds: traffic, own, district), from TraderTable.Busy, from the guilds' own sales a
-- day (GuildSales' salesDay) and from TakeUp.Page, never from a listing.
--
--   TraderRows.Read(caller, ask, rows, place) -> cancel
--                        reads the traders and the guilds' sales and hands the rows to the table in four segments
--                        (with `place`, a district's Stalls: the rows of the traders whose Where shows those words
--                        alone, "" those whose place is not known, each the same row as on the Scans):
--                        the trader being scanned; the traders standing in the district of the trader he last
--                        opened (those whose Where shows its place, where the place names his district:
--                        Stands.Place; a trader in a city's outlaws' refuge stands in a district of its own; where
--                        the place names none, that trader alone); the rest read whole before; the rest never read
--                        whole. The first two are
--                        one group, the others a group each (TraderRows.Group): the table draws a line between two
--                        groups, and no heading (James: "there shouldn't be a section for just 'Scanning Now'. The
--                        one that's scanning now is implied that it will be in the 'Here' section ... instead of
--                        having the text 'Scanned Before', just put a horizontal line there"). Inside each segment
--                        the rows are in the
--                        order asked (ask.sort is a column id below, ask.order "up" or "down"), a row with nothing
--                        to show for the column last whichever way. With ask.cursor "trader" the cursor lands on
--                        ask.given.trader
--   TraderRows.Group(row) -> 1, 3 or 4   a row's group: where he stands (the trader being scanned with it), read
--                        whole before, never read whole
--   TraderRows.Cell(id)  the cell function of a column: name (after a guild of his, the mark of how far its
--                        sales history is: a gold star where its last 28 days are held whole, HistoryHeld.Whole,
--                        the timer while they are still read; a guild he has left, the game's Leave Guild icon
--                        in grey, its name in its scan's colour as every guild's), listings, where, items, sellers, full (how long
--                        ago the last whole scan ended, "never" where none: no other word), updated, soldPerDay (what
--                        the trader sells a day: "~<sold>", the estimate TraderTable.Sold gives (its traffic, from
--                        its scans of the stall it stands at, scaled by its district), for every trader with one, his
--                        own guilds' included; his own guild's real rate a day beside it in parentheses, or alone
--                        where it has no estimate (YourGuilds.Sold); the whole in the deal colour where the trader
--                        is busy)
--   TraderRows.Beside(row) -> nil, title, text      the words beside the cursor's row; for a guild of his they
--                        end with what its sales history holds (YourGuilds.Words), the same of all his guilds
--                        where he has more than one, and how far it is, in the reader's words (HistoryReader.Status)
--   TraderRows.Get(row, name)      the names of a trader row: what, trader, guild, guildName (a guild never read:
--                        its guild, and its name as its row words it)
--   TraderRows.Here(guildId, now)  the guild whose trader he opened, and when: where it stands is "here" (Here.Learn,
--                        given the name and the place its row shows). True where the guild of "here" is another
--                        than it was
--   TraderRows.Rows(caller, ready) -> cancel   reads as Read does and hands ready(order, n) every row of the Scans,
--                        in no order: the Districts fold them by place (features/scans/Districts)
--   TraderRows.Place(row, now) -> words or nil   where the row's trader stands, as its Where shows it
--   TraderRows.HereAt(now) -> row, place, district   "here": the row of the guild whose trader he last opened or
--                        the game's names found (Here.Guild), the place its Where shows, and true where that place
--                        names his district (so every trader of the place is here); nothing, nothing, false for none
--   TraderRows.Sold(row) -> figure, source, real   the figure its Sold/Day orders by (his guild's real rate where it
--                        has one, `real` then true; else its estimate), and the estimate's source; nothing where none
--   TraderRows.Aged(time, now) -> text   how long ago, in the colour of its age (Colours.Seen, as Full's, Updated's,
--                        the name's and a listing's Seen);
--                        "" for never
--   TraderRows.Key(id, fn)  one more sort a view of these rows asks for: fn(row) -> a number or a text, blank ("" or
--                        under 0) last
local GM = GuildMarket
local Colours = GM.Colours
local Log = GM.Log
local Text = GM.Text
local Clock = GM.Clock
local Traders = GM.Traders
local Stands = GM.Stands
local SmartTrader = GM.SmartTrader
local TraderTable = GM.TraderTable
local GuildSales = GM.GuildSales
local ItemReadings = GM.ItemReadings
local Readings = GM.Readings
local TakeUp = GM.TakeUp
local Signal = GM.Signal
local Here = GM.Here
local Sold = GM.YourGuilds.Sold
local Words = GM.YourGuilds.Words
local EstimateHours = GM.EstimateHours
local TraderWords = GM.TraderWords
local GuildHistory = GM.GuildHistory
local HistoryHeld = GM.HistoryHeld
local HistoryReader = GM.HistoryReader

local TraderRows = {}

local GREY, BUSY = Colours.DIM, Colours.BUSY
local SALES = "scans: the guilds' sales"
local NEVER = "Never scanned whole: no scan of this trader is kept."
-- The mark after the name of a guild of his (James, 2026-12-11: "instead of (yours), the line should either have a
-- gold star on it at the end of the trader name, or it should be some sort of loading indicator ... dependent on
-- whether we fetch and we have the full sales history"): the game's own gold star (its target marker's) and its
-- gamepad timer, drawn in the cell's text at the height of its letters.
local WHOLE_MARK = " |t24:24:EsoUI/Art/TargetMarkers/Target_Gold_Star_64.dds|t"
local READING_MARK = " |t24:24:EsoUI/Art/Miscellaneous/Gamepad/gp_icon_timer32.dds|t"
-- A guild he has left whose sales are still held (James, 2026-12-13: "it just shows the hourglass icon ... but
-- because I'm no longer in that guild, it's never going to fully fill again ... I'm thinking this should be some
-- sort of other indicator"): the game's own gamepad Leave Guild icon (ingame/guild/gamepad/zo_guildhub_gamepad.lua,
-- ICON_LEAVE) in the grey of a row never read. Its name keeps the colour of its scan's age, as every guild's
-- (James, 2026-12-17: "It's good to have the gray exit icon, but the actual text for the guild should show the same
-- scan status colors that everything else shows").
local LEFT_MARK = " |c999999|t24:24:EsoUI/Art/Guild/Gamepad/gp_guild_menuIcon_leaveGuild.dds:inheritColor|t|r"
local LEFT_WORDS = "You have left this guild: its sales already read are kept until they are 28 days old, and no new ones will come."
local WEEKS_SHOWN = 4

-- held.scanning: the guild whose scan has begun and not ended, its read's end included; held.there: the place whose
-- rows alone are shown (a district's Stalls), nil for every row.
local held = { R = nil, S = nil, slot = {}, order = {}, key = {}, group = {}, down = false, scanning = nil, there = nil,
  unread = {}, listed = {}, place = nil, district = false, hereRow = nil, sized = { 0, 0, 0, 0 } }

-- The segments, top to bottom. His words for each: "a current scan that's in progress", "trader guilds in the same
-- district as me", "the ones that I have scanned in the past", "the traders that I have never scanned before". The
-- group of a segment (GROUP_OF): the trader being scanned stands first in the group of where he stands.
local SCANNING, HERE, SCANNED, NEVER_READ = 1, 2, 3, 4
local SEGMENTS = 4
local GROUP_OF = { HERE, HERE, SCANNED, NEVER_READ }

local function Paint(color, text)
  if not color then
    return text
  end
  return "|c" .. color .. text .. "|r"
end

-- A text in the colour of a read's age (a whole read's for Full, the name and the tooltip's "Scanned ... ago", the
-- newest read's for Updated and "new listings added ... ago"), by the one rule of how long ago a thing was seen, a
-- listing's Seen too (Colours.Seen: fresh green, older orange, old red); grey for never.
local function Toned(text, time, now)
  if time <= 0 then
    return Paint(GREY, text)
  end
  return Colours.Seen(text, now - time)
end

-- The newest partial read's time, 0 for none.
local function PartialAt(trader)
  if Traders.Partials(trader) == 0 then
    return 0
  end
  return (Traders.Partial(trader, 1))
end

-- Whether the trader's scan runs: from its beginning to its end told (Scan's "scan began" to "scan ended"), so a
-- first scan's row keeps its counts so far and its place first while the read's end is written after the last page
-- (seconds on the console: LOG 51403 to 51406).
local function Running(trader)
  local guildId = held.scanning
  return guildId ~= nil and Traders.Number(guildId) == trader
end

Signal.On("scan began", function(guildId) held.scanning = guildId end)
Signal.On("scan ended", function() held.scanning = nil end)

-- The page a stopped scan of the trader would be taken up from, as the player counts it (first 1); nothing where
-- none.
local function Resumes(trader)
  return TakeUp.Page((Traders.Guild(trader)))
end

-- The words of a stopped scan that can be taken up at page `page`.
local function ResumeWords(page)
  return "The scan stopped early. At this trader, Resume Scan takes it up at page " .. Text.Whole(page) .. "."
end

local function Column(name, trader)
  local slot = held.slot[trader]
  local R = held.R
  if not (slot and R) then
    return nil
  end
  return R[name][slot]
end

-- A guild the facts hold no name for: the name Smart Trader holds for it, else the name of the trader it hired,
-- else where it stands.
local function Unnamed(guildId, place)
  local name, _, hired = SmartTrader.Guild(guildId)
  return name or hired or place and ("Trader in " .. place) or "Trader, place not known"
end

local function NameText(trader)
  local guildId, name = Traders.Guild(trader)
  if name == nil or name == "" then
    name = Unnamed(guildId, Traders.Place(trader))
  end
  return name
end

-- A guild's sales a day by its own history: kept only for his own guilds whose history was read (GuildSales holds
-- no other), so a figure here is his guild's real rate.
local function RateOf(guildId)
  local slot = held.S and GuildSales.Slot(held.S, guildId)
  return slot and held.S.salesDay[slot] or nil
end

-- A guild never read: on record this week, or a guild of his own, which the game names.
local function Unread(guildId)
  local his = RateOf(guildId) ~= nil and GuildHistory.Name(guildId)
  if his and his ~= "" then
    return his
  end
  return Unnamed(guildId, Stands.Place(guildId, Clock.Seconds()))
end

-- Whether the game names the guild one of his now (GuildHistory.Guilds: the one list of his guilds).
local guilds = {}
local function Member(guildId)
  for k = 1, GuildHistory.Guilds(guilds) do
    if guilds[k] == guildId then
      return true
    end
  end
  return false
end

-- The mark after a row's name: for a guild of his (one whose sales are kept, or one the traders' table names his),
-- the star where its sales history is whole, else the timer, and the left mark where the game no longer names it
-- his; nothing for another's.
local function Mark(row)
  local guildId = row < 0 and -row or (Traders.Guild(row))
  if RateOf(guildId) == nil and not (row > 0 and Column("own", row) == 1) then
    return ""
  elseif not Member(guildId) then
    return LEFT_MARK
  end
  return HistoryHeld.Whole(guildId) and WHOLE_MARK or READING_MARK
end

-- The guild of a row: a trader's, or the guild of a row never read (its id below 0).
local function GuildOf(row)
  if row < 0 then
    return -row
  end
  return (Traders.Guild(row))
end

-- His guild's real rate as a row's Sold/Day shows it: none for a trader of a guild he has left, which reads as
-- another's, by its estimate alone (the traders' table holds its cut: TraderTable.Cut).
local function RealOf(row)
  local rate = RateOf(GuildOf(row))
  return rate and not (row > 0 and TraderTable.Cut(row)) and rate or nil
end

-- The trader's Sold/Day (TraderTable.Sold, through the engine's reading) and where it came from (Source); nothing
-- where it has none to show.
local function Estimate(row)
  local traffic = row > 0 and Column("traffic", row) or nil
  if traffic and traffic >= 0 then
    return traffic, Column("source", row)
  end
  return nil
end

-- Where a row's trader stands, as its Where shows it: the place kept with the trader (capture's Placing writes it
-- as a read ends), else, as for a guild never read, its guild's place this week. A trader first read has none kept
-- until its read ends, and its row keeps the place it showed as a guild never read.
local function PlaceOf(row, now)
  if row > 0 then
    return Traders.Place(row) or Stands.Place((Traders.Guild(row)), now)
  end
  return Stands.Place(-row, now)
end

local CELLS = {}

function CELLS.name(trader)
  return Toned(NameText(trader), (Traders.Info(trader)), Clock.Seconds()) .. Mark(trader)
end

-- A count of the trader's last whole read; while its first whole read runs, the count so far, marked "+" (it can
-- only grow: James, "the listings count and the number of items ... the stuff that we do know"). Nothing where
-- neither, so a scan stopped early leaves the row as it was. The figure so far feeds no sort, estimate or price.
local function Counted(trader, k)
  local whole = Traders.Info(trader)
  if whole <= 0 then
    return Running(trader) and Text.Count((select(k, Traders.Info(trader)))) .. "+" or ""
  end
  return Text.Count((select(k, Traders.Info(trader))))
end

function CELLS.listings(trader) return Counted(trader, 3) end
function CELLS.items(trader) return Counted(trader, 4) end
function CELLS.sellers(trader) return Counted(trader, 5) end

function CELLS.where(trader)
  return PlaceOf(trader, Clock.Seconds()) or ""
end

-- How long ago the last whole scan of the trader ended, and nothing more (James, 2026-12-09: "it should just say the
-- number of minutes when the last full scan was. It shouldn't say 'stopped,' and that should be implied by the
-- 'updated' column"): a scan under way, stopped or to be resumed shows in Updated, its segment and the words beside.
function CELLS.full(trader)
  local whole = Traders.Info(trader)
  local now = Clock.Seconds()
  return Toned(whole > 0 and Text.Span(now - whole) or "never", whole, now)
end

-- In the colour of its age, by the ages the Full cell and the trader's name take theirs (Toned): James, 2026-12-16,
-- "I also want the guild market scans page 'updated' cells to have coloring".
function TraderRows.Aged(time, now)
  return time > 0 and Toned(Text.Span(now - time), time, now) or ""
end

function CELLS.updated(trader)
  local _, read = Traders.Info(trader)
  return TraderRows.Aged(read, Clock.Seconds())
end

-- A row's Sold/Day (YourGuilds.Sold: "~E (R)", "~E" or "R"); nothing
-- where neither figure is known. In the busy colour where the trader is busy (TraderTable.Busy: the upper group of
-- the natural break of what the traders sell a day, his own by their real rate), the colour its guild's name takes
-- on an item's Listings and Sales: never the deal gold, which says a deal.
function CELLS.soldPerDay(row)
  local estimate, source = Estimate(row)
  local rate = RealOf(row)
  local text = Sold(estimate, rate, source)
  if not text then
    return ""
  end
  return Paint(row > 0 and TraderTable.Busy(row) and BUSY or not rate and source == TraderTable.GUESSED and GREY or nil,
    text)
end

function TraderRows.Cell(id)
  local cell = CELLS[id]
  if id == "soldPerDay" then
    return cell
  end
  return function(row)
    if row > 0 then
      return cell(row)
    end
    return id == "name" and Paint(GREY, Unread(-row)) .. Mark(row) or id == "where" and (Stands.Place(-row, Clock.Seconds()) or "")
      or id == "full" and Paint(GREY, "never") or ""
  end
end

-- The figure Sold/Day orders by: his guild's real rate where it has one (the figure known for certain), though its
-- estimate shows beside it; else the estimate.
local function SoldKey(row)
  return RealOf(row) or Estimate(row) or -1
end

function TraderRows.Sold(row)
  local estimate, source = Estimate(row)
  local rate = RealOf(row)
  return rate or estimate, source, rate ~= nil
end

-- What each sort orders by, a number or a text; a trader with nothing to show is put last. MORE: the sorts another
-- file's columns of these rows ask for (TraderRows.Key), of a row of either kind.
local MORE = {}
function TraderRows.Key(id, fn)
  MORE[id] = fn
end

local KEYS = {
  name = function(trader) return (NameText(trader)) end,
  listings = function(trader) local whole, _, n = Traders.Info(trader) return whole > 0 and n or -1 end,
  items = function(trader) local whole, _, _, n = Traders.Info(trader) return whole > 0 and n or -1 end,
  sellers = function(trader) local whole, _, _, _, n = Traders.Info(trader) return whole > 0 and n or -1 end,
  where = function(trader) return PlaceOf(trader, Clock.Seconds()) or "" end,
  full = function(trader) return (Traders.Info(trader)) end,
  updated = function(trader) local _, read = Traders.Info(trader) return read > 0 and read or -1 end,
  soldPerDay = SoldKey,
}

-- The keys of a guild never read: its name and place as worded, never read, its real rate where it is his, and
-- nothing else.
local function UnreadKey(id, guildId)
  if id == "name" then
    return Unread(guildId)
  elseif id == "where" then
    return Stands.Place(guildId, Clock.Seconds()) or ""
  elseif id == "soldPerDay" then
    return SoldKey(-guildId)
  end
  return id == "full" and 0 or -1
end

-- Blank last whichever way: an empty text, or a number under 0.
local function Blank(key)
  return key == "" or (type(key) == "number" and key < 0)
end

-- The segment first, then the sort's key inside it, a blank last whichever way, then the row's number.
local function Before(a, b)
  local ga, gb = held.group[a], held.group[b]
  if ga ~= gb then
    return ga < gb
  end
  local ka, kb = held.key[a], held.key[b]
  if ka ~= kb then
    local ba, bb = Blank(ka), Blank(kb)
    if ba ~= bb then
      return bb
    end
    if held.down then
      return ka > kb
    end
    return ka < kb
  end
  return a < b
end

-- Whether a row is of one of his guilds: one whose sales are kept, or one the traders' table names his.
local function Mine(row)
  return RateOf(GuildOf(row)) ~= nil or (row > 0 and Column("own", row) == 1)
end

-- A row's segment: the trader being scanned; one standing in the district where he stands (the trader he opened,
-- and, where its place names his district, those of the same place); one read whole; one never read whole.
local function Segment(row, now)
  if row > 0 and Running(row) then
    return SCANNING
  end
  local place = held.place
  if place and (row == held.hereRow or held.district and PlaceOf(row, now) == place) then
    return HERE
  end
  if row < 0 or Traders.Info(row) <= 0 then
    return NEVER_READ
  end
  return SCANNED
end

-- One log line a showing of the Scans, and one more whenever its counts move, never one a row: how long the rows
-- took from the ask (the frame clock's ms), the rows in each segment and where "here" is; how many rows show a Sold/Day figure, how many are his guilds' and show their real
-- rate, and how many guilds' sales were read; how many of here's rows show a figure, and whether he has opened a
-- trader this UI load (so a UI load's first line says what the page was given before any trader); then, for each
-- of his guilds with both figures (COMPARED at the most), the estimate against the real rate, so the next export
-- says how near the estimate comes to the truth, with the same hours in brackets (EstimateHours: told "being
-- counted" while its walk runs in the background, then told again as it ends).
local told = { entry = nil, moved = false }
local COMPARED = 5
local compared = {}
local last = { n = 0 }

-- Notes one count of the line, and that the line moved where the count did.
local function Note(name, value)
  if told[name] ~= value then
    told[name], told.moved = value, true
  end
end

local Retell
local function Tell(ask, n, S, askedMs)
  last.ask, last.n, last.S = ask, n, S
  local figures, here, own, withRate, estimates, paired, again = 0, 0, 0, 0, 0, 0, false
  for i = 1, n do
    local row = held.order[i]
    local rate, estimate, source = RateOf(GuildOf(row)), Estimate(row)
    if rate or estimate then
      figures = figures + 1
      here = here + (GROUP_OF[held.group[row]] == HERE and 1 or 0)   -- the top group: here, the scan with it
    end
    if Mine(row) then
      own = own + 1
      withRate = withRate + (rate and 1 or 0)
      if rate and estimate and source == TraderTable.MEASURED and paired < COMPARED then   -- (pairs of his scans)
        paired = paired + 1
        local text, queued = EstimateHours.Compare(row, GuildOf(row), estimate, rate)
        compared[paired], again = text, queued or again
      end
    elseif estimate then
      estimates = estimates + 1
    end
  end
  for k = paired + 1, #compared do
    compared[k] = nil
  end
  if again then
    EstimateHours.Restart(Retell)
  end
  local against = paired > 0 and table.concat(compared, ", ") or nil
  local kept = S.n > 0 and S.n - 1 or 0
  local sized = held.sized
  told.moved = told.entry ~= ask.place
  told.entry = ask.place
  Note("place", held.place)
  Note("scanning", sized[SCANNING])
  Note("here", sized[HERE])
  Note("scanned", sized[SCANNED])
  Note("never", sized[NEVER_READ])
  Note("figures", figures)
  Note("own", own)
  Note("real", withRate)
  Note("estimates", estimates)
  Note("hereFigures", here)
  Note("opened", Here.Opened())
  Note("kept", kept)
  Note("against", against)
  if told.moved then
    Log.Add("ui U08", "scans: rows in %.0f ms from the ask; %.0f row(s): scanning %.0f, here %.0f (%s), scanned before "
      .. "%.0f, never scanned %.0f; Sold/Day shows a figure on %.0f: %.0f row(s) of his guilds, %.0f of them with "
      .. "their real rate (%.0f guild(s)' sales read), %.0f other trader(s) by estimate; %.0f of the %.0f here show a "
      .. "Sold/Day; %s trader opened this UI load%s%s", Clock.Ms() - askedMs, n, sized[SCANNING], sized[HERE],
      held.place or "not known", sized[SCANNED], sized[NEVER_READ], figures, own, withRate, kept, estimates, here,
      sized[SCANNING] + sized[HERE], Here.Opened() and "a" or "no", held.there and "; the stalls of " .. held.there or "",
      against and ("; his guilds' estimate against their real rate: " .. against) or "")
  end
end

-- The line told again, with the same asks, as the walk of his guilds' sales in their hours ends.
Retell = function()
  if last.ask then
    Tell(last.ask, last.n, last.S, Clock.Ms())
  end
end

-- Every row of the Scans into held.order, unsorted: each trader read, each guild on record this week never read,
-- and each guild of his own whose sales are kept and whose trader was never read (for its sales a day). Returns
-- how many.
local function Gather(R, S, now)
  local slot, order, unread, listed = held.slot, held.order, held.unread, held.listed
  for k in pairs(slot) do
    slot[k] = nil
  end
  for k in pairs(listed) do
    listed[k] = nil
  end
  local n = 0
  for p = 1, R.n do
    local s = R.order[p]
    local trader = R.trader[s]
    slot[trader] = s
    n = n + 1
    order[n] = trader
  end
  for k = 1, Stands.Unread(now, unread) do
    if not Traders.Number(unread[k]) then
      n = n + 1
      order[n], listed[unread[k]] = -unread[k], true
    end
  end
  for position = 1, S.n do
    local guildId = S.guild[S.order[position]]
    if guildId ~= 0 and not Traders.Number(guildId) and not listed[guildId] then
      n = n + 1
      order[n] = -guildId
    end
  end
  for i = n + 1, #order do
    order[i] = nil
  end
  return n
end

function TraderRows.HereAt(now)
  local here = Here.Guild(now)
  if here == 0 then
    return nil, nil, false
  end
  local row = Traders.Number(here) or -here
  return row, PlaceOf(row, now) or Stands.Place(here, now), select(2, Stands.Place(here, now)) == true
end

-- Puts the n rows in their segments and, inside each, in the order asked; counts each segment's rows.
local function Order(ask, n, now)
  local order, sized = held.order, held.sized
  held.hereRow, held.place, held.district = TraderRows.HereAt(now)
  for k = 1, SEGMENTS do
    sized[k] = 0
  end
  local more = MORE[ask.sort]
  local id = KEYS[ask.sort] and ask.sort or "full"
  for i = 1, n do
    local row = order[i]
    local segment = Segment(row, now)
    held.group[row], sized[segment] = segment, sized[segment] + 1
    if more then
      held.key[row] = more(row)
    else
      held.key[row] = row < 0 and UnreadKey(id, -row) or KEYS[id](row)
    end
  end
  held.down = ask.order == "down"
  table.sort(order, Before)
end

-- Keeps of the n rows gathered those standing at `place` alone ("" for no place known), in their place (a district's
-- Stalls); returns how many.
local function There(n, place, now)
  local order, kept = held.order, 0
  for i = 1, n do
    if (PlaceOf(order[i], now) or "") == place then
      kept = kept + 1
      order[kept] = order[i]
    end
  end
  for i = kept + 1, n do
    order[i] = nil
  end
  return kept
end

local function Fill(R, S, ask, rows, askedMs, place)
  held.R, held.S, held.there = R, S, place
  local now = Clock.Seconds()
  local n = Gather(R, S, now)
  if place then
    n = There(n, place, now)
  end
  Order(ask, n, now)
  Tell(ask, n, S, askedMs)
  for i = 1, n do
    rows:Add(held.order[i])
  end
  if ask.cursor == "trader" and ask.given and ask.given.trader then
    rows:Land(ask.given.trader)
  end
  rows:Final()
end

-- The two readings every row is worded from, and `ready(R, S)` once, as both are made.
local function Readings2(caller, ready)
  local R, S, filled = nil, nil, false
  local function Ready()
    if R and S and not (R.pending or S.pending or filled) then
      filled = true
      ready(R, S)
    end
  end
  R = ItemReadings.Guilds(caller, Ready)
  S = GuildSales.Reading(SALES, Ready)
  return function()
    Readings.Cancel(caller)
    Readings.Cancel(SALES)
  end
end

function TraderRows.Read(caller, ask, rows, place)
  local askedMs = Clock.Ms()
  return Readings2(caller, function(R, S)
    if rows:Live() then
      Fill(R, S, ask, rows, askedMs, place)
    end
  end)
end

function TraderRows.Rows(caller, ready)
  return Readings2(caller, function(R, S)
    held.R, held.S, held.there = R, S, nil
    ready(held.order, Gather(R, S, Clock.Seconds()))
  end)
end

TraderRows.Place = PlaceOf

-- The lines of where it stands this week and stood in the weeks before.
local function Stood(guildId, lines)
  local now = Clock.Seconds()
  local place = Stands.Place(guildId, now)
  lines[#lines + 1] = "This week: " .. (place or "not known")
  for k = 1, WEEKS_SHOWN do
    local past = Stands.Ago(guildId, k, now)
    if past then
      lines[#lines + 1] = (k == 1 and "Last week: " or (Text.Whole(k) .. " weeks ago: ")) .. past
    end
  end
  return lines
end

-- One sentence of the last whole read against the one before.
local function Compared(trader)
  local n = Traders.Lines(trader)
  if n == 0 then
    return "The first scan of this store: the next one says what has gone from it since."
  end
  local _, _, before, stayed, went, lapsed, new = Traders.Line(trader, 1)
  if before == 0 then
    return "The first scan of this store: the next one says what has gone from it since."
  end
  if not TraderTable.Compares(trader, 1) then
    return "Not compared with the scan before it: that waits for a scan of the whole store."
  end
  return Text.Format("Against the scan before it: %s stayed, %s went, %s ran out, %s new.", Text.Count(stayed),
    Text.Count(went), Text.Count(lapsed), Text.Count(new))
end

-- What its Sold/Day rests on, in words, by its source (TraderWords); where it has none, what gives one.
local function Rests(trader)
  local estimate = Estimate(trader)
  local source = Column("source", trader)
  return TraderWords.Rests(trader, estimate, source ~= 0 and source or nil, RealOf(trader))
end

-- The first line names where the trader stands, save for a scan of a week before where its guild moved or is not
-- known this week (TraderWords.Before): that scan was taken where the guild may not stand now.
local function ReadLines(trader, lines)
  local now = Clock.Seconds()
  local whole, read, listings, items, sellers = Traders.Info(trader)
  local place = Traders.Place(trader)
  lines[1] = "Scanned " .. Toned(Text.Ago(now - whole), whole, now) .. (TraderWords.Before(trader, whole, now) and ", before this week's change of traders"
    or place and (" in " .. place) or "")
    .. (read > whole and ("; new listings added " .. Toned(Text.Ago(now - read), read, now)) or "")
  lines[2] = Text.Count(listings) .. " listing(s)"
  lines[3] = Text.Count(items) .. " item(s), " .. Text.Count(sellers) .. " seller(s)"
  lines[4] = ""
  local page = Resumes(trader)
  lines[5] = page and ResumeWords(page)
    or PartialAt(trader) > whole and "The scan stopped early: listings older than it reached stand as the last full scan left them. Scan Trader there reads it afresh."
    or "The scan ran to the store's last page."
  local went, lapsed = Traders.Ranged(trader)
  if went + lapsed > 0 then
    lines[#lines + 1] = "Scans stopped early since the last full scan found " .. Text.Count(went + lapsed)
      .. " listing(s) gone from the ages they reached."
  end
  if Column("own", trader) == 1 and Member((Traders.Guild(trader))) then
    lines[#lines + 1] = "A guild of yours: its sales are kept by themselves, from its own sales history; this scan is what its store had for sale."
  end
  lines[#lines + 1] = ""
  lines[#lines + 1] = Compared(trader)
  lines[#lines + 1] = Rests(trader)
  lines[#lines + 1] = ""
  lines[#lines + 1] = "View Sales shows what sold there; hold for View Listings: what the scan holds."
end

-- For a guild of his whose sales are kept, what its sales history holds (YourGuilds.Words), then the same of all his
-- guilds together where he has more than one (the reading's rows: each guild, then the one of all), then how far it
-- is, in the reader's words (HistoryReader.Status), or for one he has left that he left it, each after an empty
-- line, the last of the lines; nothing for another's.
local function History(guildId, lines)
  local S = held.S
  local slot = S and GuildSales.Slot(S, guildId)
  if slot then
    lines[#lines + 1] = ""
    lines[#lines + 1] = Words(S, slot)
    if S.n > 2 then
      lines[#lines + 1] = ""
      lines[#lines + 1] = Words(S, GuildSales.Slot(S, 0))
    end
  end
  local history = HistoryReader.Status(guildId) or slot and not Member(guildId) and LEFT_WORDS
  if history then
    lines[#lines + 1] = ""
    lines[#lines + 1] = history
  end
  return lines
end

function TraderRows.Beside(trader)
  if trader < 0 then
    return nil, Unread(-trader), NEVER .. "\n\n" .. table.concat(History(-trader, Stood(-trader, {})), "\n")
  end
  local lines = {}
  local whole = Traders.Info(trader)
  if Running(trader) then
    lines[1] = "Scanning now."
    lines[2] = whole > 0 and ("Last scanned " .. Toned(Text.Ago(Clock.Seconds() - whole), whole, Clock.Seconds())
      .. ": that scan stands until this one ends.")
      or "Never scanned before."
  elseif whole <= 0 then
    lines[1] = NEVER
    local page = Resumes(trader)
    if page then
      lines[2] = ResumeWords(page)
    end
    lines[#lines + 1] = Column("source", trader) == TraderTable.ATLEAST and Rests(trader) or nil
  else
    ReadLines(trader, lines)
  end
  lines[#lines + 1] = ""
  local guildId = Traders.Guild(trader)
  History(guildId, Stood(guildId, lines))
  return nil, NameText(trader), table.concat(lines, "\n")
end

function TraderRows.Get(trader, name)
  if name == "what" then
    return "trader"
  elseif trader < 0 then
    return name == "guild" and -trader or name == "guildName" and Unread(-trader) or nil
  elseif name == "trader" then
    return trader
  elseif name == "guild" then
    return (Traders.Guild(trader))
  elseif name == "guildName" then
    return (select(2, Traders.Guild(trader)))
  end
  return nil
end

function TraderRows.Here(guildId, now)
  local trader = Traders.Number(guildId)
  return Here.Learn(guildId, now, trader and select(2, Traders.Guild(trader)) or Unread(guildId),
    trader and PlaceOf(trader, now) or Stands.Place(guildId, now), (select(2, Stands.Place(guildId, now))))
end

function TraderRows.Group(row)
  return GROUP_OF[held.group[row]]
end

GM.TraderRows = TraderRows
