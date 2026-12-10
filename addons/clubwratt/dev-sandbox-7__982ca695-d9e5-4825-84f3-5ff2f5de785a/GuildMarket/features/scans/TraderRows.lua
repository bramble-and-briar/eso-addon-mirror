-- TraderRows: the rows of the Scans. A row is a trader's number in facts/Traders, or, for a guild on record this
-- week whose trader has no number (Stands.Unread: never read) and for a guild of his own never read, the guild's
-- id below 0: named as Smart Trader names the guild, else by the trader it hired, else by where it stands. Its cells are worded from
-- the trader's record (Traders.Info, Traders.Place, Traders.Partial), from the columns of the engine's reading of
-- the traders (ItemReadings.Guilds: traffic, own, district), from TraderTable.Busy, from the guilds' own sales a
-- day (GuildSales' salesDay) and from Scan.Resumes, never from a listing.
--
--   TraderRows.Read(caller, ask, rows) -> cancel
--                        reads the traders and the guilds' sales and hands the rows to the table in four segments:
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
--   TraderRows.Cell(id)  the cell function of a column: name, listings, where, items, sellers, full (how long
--                        ago the last whole scan ended, "never" where none: no other word), updated, soldPerDay (what
--                        the trader sells a day: "~<traffic>", the estimate from whole scans of this
--                        trader week more than 2 hours apart (TraderTable.Traffic), for every trader with one, his
--                        own guilds' included; his own guild's real rate a day beside it in parentheses, or alone
--                        where it has no estimate (YourGuilds.Sold); the whole in the deal colour where the trader
--                        is busy)
--   TraderRows.Beside(row) -> nil, title, text      the words beside the cursor's row
--   TraderRows.Get(row, name)      the names of a trader row: what, trader, guild, guildName
--   TraderRows.Here(guildId, now)  the guild whose trader he opened, and when: where it stands is "here". Kept
--                        in his choices (Choices, screen "scans", name "here": "<guild id> <seconds>") across UI
--                        loads, and let go at the first reading after a weekly change of traders has passed since
--                        (Stands.Began), since the guild may stand elsewhere then. One log line an opening, which
--                        also says where the game says he stands as he opens it (game/Place: the subzone, the map,
--                        the location, the zone) and whether that is the district of the trader's place: its city
--                        (the place's words before ", ") is the subzone or the location, and Smart Trader's map of
--                        the trader is the map. Read for the line only: nothing kept, no rule reads it. True
--                        where the guild of "here" is another than it was
--                        "Here" is where he last opened a trader, not where his character stands now
local GM = GuildMarket
local Log = GM.Log
local Text = GM.Text
local Clock = GM.Clock
local Traders = GM.Traders
local Stands = GM.Stands
local SmartTrader = GM.SmartTrader
local Place = GM.Place
local TraderTable = GM.TraderTable
local GuildSales = GM.GuildSales
local ItemReadings = GM.ItemReadings
local Readings = GM.Readings
local Scan = GM.Scan
local Signal = GM.Signal
local Choices = GM.Choices
local Sold = GM.YourGuilds.Sold
local EstimateHours = GM.EstimateHours

local TraderRows = {}

local GREEN, ORANGE, RED, GREY, DEAL = "2EC40D", "FFA040", "FF4040", "999999", "FFD640"
local SALES = "scans: the guilds' sales"
local NEVER = "Never scanned whole: no scan of this trader is kept."
local FRESH_S, TODAY_S, OLDER_S = 6 * 3600, 86400, 3 * 86400
local WEEKS_SHOWN = 4

-- held.here is the guild of "here" (0 none; nil until his choices are read, at the first need of a UI load) and
-- held.hereAt when he opened its trader; held.opened whether he has opened a trader this UI load; held.scanning the
-- guild whose scan has begun and not ended, its read's end included.
local held = { R = nil, S = nil, slot = {}, order = {}, key = {}, group = {}, down = false, here = nil, hereAt = 0,
  opened = false, scanning = nil,
  unread = {}, listed = {}, place = nil, district = false, hereRow = nil, sized = { 0, 0, 0, 0 } }
local HERE_SCREEN, HERE_NAME = "scans", "here"
local HERE_LINE = "scans: here: he opened the trader of %s (guild %.0f), which stands %s%s; kept across UI loads "
  .. "until the next weekly change; the game says he stands in %s | %s | %s (zone %s): %s%s"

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

-- The colour of a whole read's age: fresh green, today white, older orange, old red, never grey.
local function Tone(whole, now)
  if whole <= 0 then
    return GREY
  end
  local age = now - whole
  return age < FRESH_S and GREEN or age < TODAY_S and nil or age < OLDER_S and ORANGE or RED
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

-- The page a stopped scan of the trader would be taken up from, the game's (first 0); nothing where none.
local function Resumes(trader)
  return Scan.Resumes((Traders.Guild(trader)))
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
  if Column("own", trader) == 1 then
    name = name .. " (yours)"
  end
  return name
end

-- A guild never read: on record this week, or a guild of his own.
local function Unread(guildId)
  return Unnamed(guildId, Stands.Place(guildId, Clock.Seconds()))
end

-- A guild's sales a day by its own history: kept only for his own guilds whose history was read (GuildSales holds
-- no other), so a figure here is his guild's real rate.
local function RateOf(guildId)
  local slot = held.S and GuildSales.Slot(held.S, guildId)
  return slot and held.S.salesDay[slot] or nil
end

-- The guild of a row: a trader's, or the guild of a row never read (its id below 0).
local function GuildOf(row)
  if row < 0 then
    return -row
  end
  return (Traders.Guild(row))
end

-- The trader's traffic, the estimate from whole reads more than 2 hours apart; nothing where it has none.
local function Estimate(row)
  local traffic = row > 0 and Column("traffic", row) or nil
  return traffic and traffic >= 0 and traffic or nil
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
  return Paint(Tone((Traders.Info(trader)), Clock.Seconds()), NameText(trader))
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
  return Paint(Tone(whole, now), whole > 0 and Text.Span(now - whole) or "never")
end

function CELLS.updated(trader)
  local _, read = Traders.Info(trader)
  if read <= 0 then
    return ""
  end
  return Text.Span(Clock.Seconds() - read)
end

-- A row's Sold/Day, worded as Your Guilds words its Sales/Day (YourGuilds.Sold: "~E (R)", "~E" or "R"); nothing
-- where neither figure is known. In the deal colour where the trader is busy, as before: TraderTable.Busy, from the
-- trader's traffic.
function CELLS.soldPerDay(row)
  local text = Sold(Estimate(row), RateOf(GuildOf(row)))
  if not text then
    return ""
  end
  return Paint(row > 0 and TraderTable.Busy(row) and DEAL or nil, text)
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
    return id == "name" and Paint(GREY, Unread(-row)) or id == "where" and (Stands.Place(-row, Clock.Seconds()) or "")
      or id == "full" and Paint(GREY, "never") or ""
  end
end

-- The figure Sold/Day orders by: his guild's real rate where it has one (the figure known for certain), though its
-- estimate shows beside it; else the estimate.
local function SoldKey(row)
  return RateOf(GuildOf(row)) or Estimate(row) or -1
end

-- What each sort orders by, a number or a text; a trader with nothing to show is put last.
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
    local rate, estimate = RateOf(GuildOf(row)), Estimate(row)
    if rate or estimate then
      figures = figures + 1
      here = here + (GROUP_OF[held.group[row]] == HERE and 1 or 0)   -- the top group: here, the scan with it
    end
    if Mine(row) then
      own = own + 1
      withRate = withRate + (rate and 1 or 0)
      if rate and estimate and paired < COMPARED then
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
  Note("opened", held.opened)
  Note("kept", kept)
  Note("against", against)
  if told.moved then
    Log.Add("ui", "scans: rows in %.0f ms from the ask; %.0f row(s): scanning %.0f, here %.0f (%s), scanned before "
      .. "%.0f, never scanned %.0f; Sold/Day shows a figure on %.0f: %.0f row(s) of his guilds, %.0f of them with "
      .. "their real rate (%.0f guild(s)' sales read), %.0f other trader(s) by estimate; %.0f of the %.0f here show a "
      .. "Sold/Day; %s trader opened this UI load%s", Clock.Ms() - askedMs, n, sized[SCANNING], sized[HERE],
      held.place or "not known", sized[SCANNED], sized[NEVER_READ], figures, own, withRate, kept, estimates, here,
      sized[SCANNING] + sized[HERE], held.opened and "a" or "no", against and ("; his guilds' estimate against their real rate: " .. against) or "")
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

-- The guild of "here": read from his choices at the first need of a UI load, let go once a weekly change of
-- traders has passed since he opened its trader. 0 for none.
local function HereGuild(now)
  if held.here == nil then
    local kept = Choices.Get(HERE_SCREEN, HERE_NAME, nil)
    local guildId, at = nil, nil
    if type(kept) == "string" then
      guildId, at = string.match(kept, "^([0-9]+) ([0-9]+)$")
    end
    held.here, held.hereAt = tonumber(guildId) or 0, tonumber(at) or 0
  end
  local began = held.here ~= 0 and Stands.Began(now)
  if began and held.hereAt < began then
    held.here, held.hereAt = 0, 0
    Choices.Set(HERE_SCREEN, HERE_NAME, nil)
  end
  return held.here
end

-- Puts the n rows in their segments and, inside each, in the order asked; counts each segment's rows.
local function Order(ask, n, now)
  local order, sized = held.order, held.sized
  local here = HereGuild(now)
  held.hereRow = here ~= 0 and (Traders.Number(here) or -here) or nil
  held.place = here ~= 0 and (PlaceOf(held.hereRow, now) or Stands.Place(here, now)) or nil
  held.district = here ~= 0 and select(2, Stands.Place(here, now)) == true
  for k = 1, SEGMENTS do
    sized[k] = 0
  end
  local id = KEYS[ask.sort] and ask.sort or "full"
  for i = 1, n do
    local row = order[i]
    local segment = Segment(row, now)
    held.group[row], sized[segment] = segment, sized[segment] + 1
    held.key[row] = row < 0 and UnreadKey(id, -row) or KEYS[id](row)
  end
  held.down = ask.order == "down"
  table.sort(order, Before)
end

local function Fill(R, S, ask, rows, askedMs)
  held.R, held.S = R, S
  local now = Clock.Seconds()
  local n = Gather(R, S, now)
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

function TraderRows.Read(caller, ask, rows)
  local R, S, filled, askedMs = nil, nil, false, Clock.Ms()
  local function Ready()
    if R and S and not (R.pending or S.pending or filled) and rows:Live() then
      filled = true
      Fill(R, S, ask, rows, askedMs)
    end
  end
  R = ItemReadings.Guilds(caller, Ready)
  S = GuildSales.Reading(SALES, Ready)
  return function()
    Readings.Cancel(caller)
    Readings.Cancel(SALES)
  end
end

-- The lines of where it stands this week and stood in the weeks before.
local function Stood(guildId, lines)
  local now = Clock.Seconds()
  local place = Stands.Place(guildId, now)
  lines[#lines + 1] = "This week: " .. (place or "not known")
  for k = 1, WEEKS_SHOWN do
    local past = Stands.Past(guildId, k)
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

-- What its Sold/Day estimate rests on, in words; where it has none, what gives one, so "not enough yet" reads
-- apart from a fault. Nothing for his guild whose real rate is read: its Sold/Day is that rate.
local function Rests(trader)
  local estimate = Estimate(trader)
  if not estimate then
    return not RateOf(GuildOf(trader)) and "One more full scan, over 2 hours after the last, gives an estimate of "
      .. "what it sells a day." or nil
  end
  local hours, pairs = TraderTable.Basis(trader)
  if not hours then
    return "About " .. Text.Gold(estimate) .. " of its listings sell a day."
  end
  local basis = pairs == 1 and "two full scans about %s hours apart" or "its full scans over %s hours"
  return Text.Format("About %s of its listings sell a day: an estimate from " .. basis .. ".", Text.Gold(estimate),
    Text.Whole(hours))
end

-- The first line names where the trader stands only for a scan of this trader week: a scan of a week before was
-- taken where the guild may not stand now.
local function ReadLines(trader, lines)
  local now = Clock.Seconds()
  local whole, read, listings, items, sellers = Traders.Info(trader)
  local began = Stands.Began(now)
  local place = Traders.Place(trader)
  lines[1] = "Scanned " .. Text.Ago(now - whole) .. (began and whole < began and ", before this week's change of traders"
    or place and (" in " .. place) or "")
    .. (read > whole and ("; new listings added " .. Text.Ago(now - read)) or "")
  lines[2] = Text.Count(listings) .. " listing(s)"
  lines[3] = Text.Count(items) .. " item(s), " .. Text.Count(sellers) .. " seller(s)"
  lines[4] = ""
  local page = Resumes(trader)
  lines[5] = page and ("The scan stopped early. At this trader, Resume Scan takes it up at page " .. Text.Whole(page + 1) .. ".")
    or PartialAt(trader) > whole and "The scan stopped early: the rest of the store is not in it. Scan Trader there reads it afresh."
    or "The scan ran to the store's last page."
  if Column("own", trader) == 1 then
    lines[#lines + 1] = "A guild of yours: its sales are in the ledger by themselves; this scan is what its store had for sale."
  end
  lines[#lines + 1] = ""
  lines[#lines + 1] = Compared(trader)
  lines[#lines + 1] = Rests(trader)
  lines[#lines + 1] = ""
  lines[#lines + 1] = "View Listings shows what the scan holds."
end

function TraderRows.Beside(trader)
  if trader < 0 then
    return nil, Unread(-trader), NEVER .. "\n\n" .. table.concat(Stood(-trader, {}), "\n")
  end
  local lines = {}
  local whole = Traders.Info(trader)
  if Running(trader) then
    lines[1] = "Scanning now."
    lines[2] = whole > 0 and ("Last scanned " .. Text.Ago(Clock.Seconds() - whole) .. ": that scan stands until this one ends.")
      or "Never scanned before."
  elseif whole <= 0 then
    lines[1] = NEVER
  else
    ReadLines(trader, lines)
  end
  lines[#lines + 1] = ""
  Stood((Traders.Guild(trader)), lines)
  return nil, NameText(trader), table.concat(lines, "\n")
end

function TraderRows.Get(trader, name)
  if name == "what" then
    return "trader"
  elseif trader < 0 then
    return name == "guild" and -trader or nil
  elseif name == "trader" then
    return trader
  elseif name == "guild" then
    return (Traders.Guild(trader))
  elseif name == "guildName" then
    return (select(2, Traders.Guild(trader)))
  end
  return nil
end

-- A name of the game's as the line writes it: "none" where the game gave none, "" written as two quotes.
local function Said(name)
  return name == nil and "none" or name == "" and '""' or name
end

-- Whether the game's names agree with the district of the place, worded for the opening's line, and a word that
-- ends that wording ("" where none does).
local function Agree(guildId, place, district, subzone, map, location)
  local _, city, _, _, stood = SmartTrader.Stand(guildId)
  if not (district and city and stood) then
    return "Smart Trader names none", ""
  elseif not map or map == "" or not (subzone and subzone ~= "" or location and location ~= "") then
    return "not comparable: the game names no map, or neither a subzone nor a location", ""
  end
  local named, mapped = Place.Same(subzone, place) or Place.Same(location, place), Place.Same(map, stood)
  if named and mapped then
    return "the same district", ""
  end
  return mapped and "another: neither the subzone nor the location is the place's city"
    or named and "another: the map is not Smart Trader's "
    or "another: neither the subzone nor the location is the place's city, and the map is not Smart Trader's ",
    mapped and "" or stood
end

function TraderRows.Here(guildId, now)
  local moved = held.here ~= guildId
  held.here, held.hereAt, held.opened = guildId, now, true
  Choices.Set(HERE_SCREEN, HERE_NAME, Text.Format("%.0f %.0f", guildId, now))
  local trader = Traders.Number(guildId)
  local place = trader and PlaceOf(trader, now) or Stands.Place(guildId, now)
  local district = select(2, Stands.Place(guildId, now))
  local subzone, map, location, zone = Place.Names()
  local agree, word = Agree(guildId, place, place and district, subzone, map, location)
  Log.Add("ui", HERE_LINE, trader and select(2, Traders.Guild(trader)) or Unread(guildId), guildId,
    place or "where it is not known", place and not district and " (district not known)" or "", Said(subzone),
    Said(map), Said(location), Said(zone), agree, word)
  return moved
end

function TraderRows.Group(row)
  return GROUP_OF[held.group[row]]
end

GM.TraderRows = TraderRows
