-- Dump: the market data as it stands, written to the log in plain numbers for /gm export data (features/probe/Export):
-- every trader, thirty items picked by rule and the items James named with every fact of each and the figures they
-- make today, and totals over every item. It names no saved structure, so it stays readable after the saved forms
-- change: a line is its code and `name=value` fields, or `name=value` fields then records of plain numbers, each
-- record ended by ";" and its fields in the order the X00 line of its code names. Sellers are numbers (Sellers'),
-- never names. Times are minutes before the dump's clock (`at` of X01) unless a name says otherwise.
--
--   Dump.Start(now, lines, bytes, done) -> true or false
--                              begins the dump as a job of frame slices (rank SCREEN: he waits for it); `lines` and
--                              `bytes` those of the export written before it (the scan probe's records), counted
--                              in with its own; done(lines, bytes) as its last line is written, with every line of
--                              the export counted. False where one runs, or the support
--                              log is off (nothing would be written)
--   Dump.BYTES_MOST            the most bytes the export's lines take in the buffer (prefix and newline counted),
--                              the probe's records with them: the line that would pass it and every line after are
--                              left out, and the end's line says how many of each code (lines:records). Set so the
--                              cap of 20 chunks holds on his console with packing on (Logger.Fresh sees to it):
--                              the library packs for 300 ms of its clock and sends the rest as it is, about
--                              5.8 KB a chunk (LibConsoleLoggerWebExport.lua PACK_TIME_BUDGET_MS). His console
--                              packed five exports of 194 to 248 KB whole (10 to 13 chunks each, console.log,
--                              2026-12), so 180 KB of the dump's numbers is about 12 chunks there; at 13 times
--                              the Mac's speed, where the packer reaches about 124 KB, it is 18 or 19
--                              (tools/lua/pack.lua)
--   Dump.NAMED                 the item ids James named: Mudcrab Chitin (77591)
--
-- The items, by rule: the ten with the most sales seen in 28 days; ten around the median of the items with any
-- sale (nearest the median count first); ten with exactly one sale, those with the most standing listings first;
-- every tie to the lower item number; an item picked once, by the first rule that picks it. The named items are
-- written first and picked by no rule; the picked are written the one-sale items first and the most sold last.
-- It reads every store once, holds a count an item for the pick and nothing of a store besides, and asks the game
-- nothing (names and links are the facts' own text).
local GM = GuildMarket
local Log = GM.Log
local Clock = GM.Clock
local Work = GM.Work
local Saved = GM.Saved
local Items = GM.Items
local Listings = GM.Listings
local Sales = GM.Sales
local Goings = GM.Goings
local Sellers = GM.Sellers
local Traders = GM.Traders
local TraderTable = GM.TraderTable
local Stands = GM.Stands
local Stalls = GM.Stalls
local Outside = GM.Outside
local Evidence = GM.Evidence
local Figures = GM.Figures
local Price = GM.Price

local Dump = {}

Dump.NAMED = { 77591 }

Dump.BYTES_MOST = 180 * 1024

local PICKS = 10
local DAYS28 = 28 * 86400
local RUN_S = 30 * 86400
local LINE_MOST = 1600          -- a line's records stop here (the library keeps a line of at most 1,900 bytes)
local UNITS = { 1, 2, 5, 10, 20, 50, 100, 200 }
local HOURS = { 1, 3, 6, 12, 24, 48, 72, 168, 336, 720 }

local floor, abs, format, concat = math.floor, math.abs, string.format, table.concat
local In, Out = Evidence.In, Evidence.Out

local d = nil                   -- the dump under way
local parts, size = {}, 0       -- the line being made

-- A number in plain decimals: whole as it is, else to five places with no trailing zero.
local function N(x)
  if x == floor(x) and abs(x) < 1e15 then
    return format("%.0f", x)
  end
  return (string.gsub(format("%.5f", x), "%.?0+$", ""))
end

local function Ago(t)
  return N(floor((d.now - t) / 60 + 0.5))
end

-- Every line goes through here, so the end can say how many and how long they were, and what was left out. A line
-- costs its text and what the buffer and the export put round it ("[GuildMarket] dump X09: ", the newline). Once a
-- line would pass BYTES_MOST, it and every line after it are left out (the end's line aside): the export holds the
-- most valued part, in the order written. Returns whether it was written.
local function Line(code, text, always)
  local cost = #text + 25
  if not always and (d.full or d.bytes + cost > Dump.BYTES_MOST) then
    d.full = true
    d.dropped[code] = (d.dropped[code] or 0) + 1
    return false
  end
  d.lines, d.bytes = d.lines + 1, d.bytes + cost
  if code == "X01" then Log.Add("dump X01", "%s", text)
  elseif code == "X02" then Log.Add("dump X02", "%s", text)
  elseif code == "X03" then Log.Add("dump X03", "%s", text)
  elseif code == "X04" then Log.Add("dump X04", "%s", text)
  elseif code == "X05" then Log.Add("dump X05", "%s", text)
  elseif code == "X06" then Log.Add("dump X06", "%s", text)
  elseif code == "X07" then Log.Add("dump X07", "%s", text)
  elseif code == "X08" then Log.Add("dump X08", "%s", text)
  elseif code == "X09" then Log.Add("dump X09", "%s", text)
  elseif code == "X10" then Log.Add("dump X10", "%s", text)
  elseif code == "X11" then Log.Add("dump X11", "%s", text)
  elseif code == "X12" then Log.Add("dump X12", "%s", text)
  elseif code == "X13" then Log.Add("dump X13", "%s", text)
  elseif code == "X00" then Log.Add("dump X00", "%s", text)
  end
  return true
end

-- A line of records, or those records counted as left out.
local function Flush()
  if not Line(d.code, concat(parts, "", 1, d.recs + 1)) then
    d.lost[d.code] = (d.lost[d.code] or 0) + d.recs
  end
end

-- Records of one code, as many to a line as fit: Begin, then Rec for each, then End.
local function Begin(code, head)
  d.code, d.head = code, head
  parts[1], size = head, #head
  d.recs = 0
end

local function Rec(...)
  local n = select("#", ...)
  local text = " "
  for k = 1, n do
    text = text .. N((select(k, ...))) .. (k < n and " " or ";")
  end
  if size + #text > LINE_MOST and d.recs > 0 then
    Flush()
    parts[1], size, d.recs = d.head, #d.head, 0
  end
  d.recs = d.recs + 1
  parts[d.recs + 1], size = text, size + #text
end

local function End()
  if d.recs > 0 then
    Flush()
  end
  for k = 1, #parts do
    parts[k] = nil
  end
  d.recs = 0
end

-- ------------------------------------------------------------------ the head: what each code's records hold

local FIELDS = {
  "X03 trader lines: at window before stayed went lapsed new flags likely",
  "X04 trader partials: at since shown (since: minutes before the dump of the oldest put-up shown, -1 none)",
  "X09 sales: time kind units gold guild own count weight group (guild: X05 g; count: 1, or a day's sum's sales)",
  "X10 goings: kind trader stack gold when how left window clear chance weight group (left, window: hours)",
  "X11 listings: kind trader stack gold ends seen seller weight group margin deal (ends: minutes after the dump)",
  "X12 histogram: upper count (upper -1: above the last)",
}

local function Head()
  Line("X01", "began at=" .. N(Saved.Minutes(d.now)) .. " clock=" .. N(d.now) .. " items=" .. N(Items.Count())
    .. " traders=" .. N(Traders.Count()) .. " sellers=" .. N(Sellers.Count()) .. " before=" .. N(d.lines))
  for k = 1, #FIELDS do
    Line("X00", FIELDS[k])
  end
end

-- ------------------------------------------------------------------ the traders

local places = {}               -- a place's text to its number, for the dump

local function PlaceOf(text)
  if not text then
    return 0
  end
  if not places[text] then
    d.placeCount = d.placeCount + 1
    places[text] = d.placeCount
    Line("X05", "p=" .. d.placeCount .. " place=" .. text)
  end
  return places[text]
end

-- The ranges' tally since its last full scan and its span: went,lapsed,likely,from,at (minutes ago; -1 none).
local function Ranged(t)
  local went, lapsed, likely, from, at = Traders.Ranged(t)
  return went .. "," .. lapsed .. "," .. likely .. "," .. (from and Ago(from) or "-1") .. "," .. (at and Ago(at) or "-1")
end

local function Trader(t)
  local guildId, name = Traders.Guild(t)
  local whole, read, listings, items, sellers, shed = Traders.Info(t)
  TraderTable.Watch(t)
  local rank, turn, place, watch3, watch28, own = TraderTable.Arrays()
  local sold, scale = TraderTable.Sold(t)
  local here, last = Stands.Place(guildId, d.now), Stands.Past(guildId, 1)
  local hired, members = Stalls.Of(guildId, 0)
  Line("X02", "t=" .. t .. " id=" .. N(guildId) .. " whole=" .. (whole > 0 and Ago(whole) or "-1") .. " read="
    .. (read > 0 and Ago(read) or "-1") .. " listings=" .. listings .. " items=" .. items .. " sellers=" .. sellers
    .. " shed=" .. shed .. " traffic=" .. N(TraderTable.Traffic(t) or -1) .. " turn=" .. N(turn[t] or -1) .. " rank="
    .. N(rank[t] or -1) .. " sold=" .. N(sold or -1) .. " source=" .. N(TraderTable.Source(t) or 0) .. " members=" .. N(members or -1) .. " hired=" .. (hired and hired:gsub("%s", "_") or "-") .. " scale="
    .. N(scale or -1) .. " busy="
    .. (TraderTable.Busy(t) and 1 or 0) .. " own=" .. N(own[t] or 0) .. " district=" .. N(place[t] or 0) .. " watch3="
    .. N(watch3[t] or 0) .. " watch28=" .. N(watch28[t] or 0) .. " ranged=" .. Ranged(t) .. " here=" .. PlaceOf(here)
    .. " last=" .. PlaceOf(last)
    .. " name=" .. tostring(name))
  Begin("X03", "t=" .. t)
  for i = 1, Traders.Lines(t) do
    local at, window, before, stayed, went, lapsed, new, flags, likely = Traders.Line(t, i)
    Rec(floor((d.now - at) / 60 + 0.5), window, before, stayed, went, lapsed, new, flags, likely)
  end
  End()
  Begin("X04", "t=" .. t)
  for i = 1, Traders.Partials(t) do
    local at, since, shown = Traders.Partial(t, i)
    Rec(floor((d.now - at) / 60 + 0.5), since > 0 and floor((d.now - since) / 60 + 0.5) or -1, shown)
  end
  End()
end

-- ------------------------------------------------------------------ the walk of every item: counts, totals, picks

local function Bin(bins, value)
  for k = 1, #bins do
    if value <= bins[k] then
      return k
    end
  end
  return #bins + 1
end

local function Count(name, bins, value)
  local h = d.hist[name]
  if not h then
    h = { bins = bins }
    for k = 1, #bins + 1 do
      h[k] = 0
    end
    d.hist[name] = h
    d.histNames[#d.histNames + 1] = name
  end
  local k = Bin(bins, value)
  h[k] = h[k] + 1
end

-- When a listing ending at `ends` at trader t was last seen standing (Still.SeenAt, as every page reads it, the read
-- open aside).
local function SeenAt(t, ends)
  return GM.Still.SeenAt(t, ends - RUN_S, 0, 0)
end

-- One pick list: keeps the PICKS best by better(a, b), among items offered.
local function Offer(list, item, better, most)
  local n = #list
  if n == most and not better(item, list[n]) then
    return
  end
  local at = n < most and n + 1 or n
  while at > 1 and better(item, list[at - 1]) do
    list[at] = list[at - 1]
    at = at - 1
  end
  list[at] = item
end

local function MoreSales(a, b)
  return d.sold[a] > d.sold[b] or (d.sold[a] == d.sold[b] and a < b)
end

local function MoreListed(a, b)
  return d.listed[a] > d.listed[b] or (d.listed[a] == d.listed[b] and a < b)
end

local function NearMedian(a, b)
  local da, db = abs(d.sold[a] - d.median), abs(d.sold[b] - d.median)
  return da < db or (da == db and a < b)
end


local GOING_AGE, GOING_WINDOW = {}, {}
for how = 1, 9 do
  GOING_AGE[how], GOING_WINDOW[how] = "going age h, how " .. how, "going window h, how " .. how
end

local function WalkSales(item)
  local sold, since = 0, d.now - DAYS28
  for i = 1, Sales.Open(item) do
    local _, _, quantity, _, time = Sales.Read(i)
    if quantity > 0 then
      d.count.sales = d.count.sales + 1
      Count("sale units", UNITS, quantity)
      sold = sold + (time >= since and 1 or 0)
    end
  end
  for i = 1, Sales.OpenSums(item) do
    local _, _, sales, _, _, day = Sales.ReadSum(i)
    d.count.sums = d.count.sums + 1
    sold = sold + (day + 43200 >= since and sales or 0)
  end
  return sold
end

local function WalkListings(item)
  local listed = 0
  for i = 1, Listings.Open(item) do
    local _, t, stack, _, ends = Listings.Read(i)
    if Listings.Stands(ends, d.now) and stack > 0 then
      listed = listed + 1
      Count("listing stack", UNITS, stack)
      Count("listing age h", HOURS, (d.now - ends + RUN_S) / 3600)
      Count("listing since seen h", HOURS, (d.now - SeenAt(t, ends)) / 3600)
    end
  end
  d.count.listings = d.count.listings + listed
  for i = 1, Goings.Open(item) do
    local _, _, stack, _, _, how, left, window = Goings.Read(i)
    if stack > 0 and GOING_AGE[how] then
      d.count.goings = d.count.goings + 1
      Count(GOING_AGE[how], HOURS, 720 - left)
      Count(GOING_WINDOW[how], HOURS, window)
    end
  end
  return listed
end

local function Walk(item)
  local sold = WalkSales(item)
  local listed = WalkListings(item)
  d.count.kinds = d.count.kinds + Items.Kinds(item)
  d.sold[item], d.listed[item] = sold, listed
  if sold > 0 then
    d.with = d.with + 1
    d.bySold[sold] = (d.bySold[sold] or 0) + 1
    Offer(d.top, item, MoreSales, PICKS)
  end
  if sold == 1 then
    Offer(d.one, item, MoreListed, 3 * PICKS)
  end
end

-- The median count of the items with any sale: the lower middle one, in rising order.
local function Median()
  local want, seen, c = math.ceil(d.with / 2), 0, 0
  while seen < want do
    c = c + 1
    seen = seen + (d.bySold[c] or 0)
  end
  d.median = c
end

-- The picks, each once, by the first rule that picks it (most sold, round the median, one sale), in the order
-- written: the named items first (so the ceiling never cuts them), then the items of one sale, those round the
-- median, and the most sold last. An item of few sales costs a few hundred bytes and one of the most sold tens of
-- thousands, so the ceiling cuts the last of the most sold and leaves the other twenty whole.
local function Choose()
  local picked, out = {}, d.picks
  local function Take(list, why)
    local taken, n = {}, 0
    for k = 1, #list do
      if n < PICKS and not picked[list[k]] then
        picked[list[k]], n = true, n + 1
        taken[n] = { item = list[k], why = why, rank = n }
      end
    end
    return taken
  end
  for k = 1, #Dump.NAMED do
    local item = Items.OfId(Dump.NAMED[k])
    out[#out + 1] = { item = item, why = "named", rank = k, id = Dump.NAMED[k] }
    if item then
      picked[item] = true
    end
  end
  local top = Take(d.top, "top")
  local mid = Take(d.mid, "median")
  local one = Take(d.one, "one")
  for _, list in ipairs({ one, mid, top }) do
    for k = 1, #list do
      out[#out + 1] = list[k]
    end
  end
end

-- ------------------------------------------------------------------ an item picked: its facts and figures

local guilds = {}               -- a guild id to its number, for the dump

local function GuildOf(guildId)
  if not guilds[guildId] then
    d.guildCount = d.guildCount + 1
    guilds[guildId] = d.guildCount
    Line("X05", "g=" .. d.guildCount .. " id=" .. N(guildId))
  end
  return guilds[guildId]
end

local GROUP = { "level", "quality", "price", "conf", "how", "bound", "voices", "spread", "markLow", "markHigh",
  "weightListings", "weightSeen", "weightGuessed", "weightOutside", "outside", "outsideFits", "from", "weightAt",
  "lowWeight", "rate", "proven", "sold", "wait", "tier", "days", "offer", "known", "seen", "seenEach", "fast" }
local ITEM = { "level", "quality", "price", "conf", "how", "rate", "wait", "tier", "sold", "days", "known", "seen",
  "seenEach", "fast", "offer", "outside", "outsideFits", "count", "units", "total", "traders", "lowEach", "rep",
  "repEach", "repStack", "repTrader", "margin", "percent", "floor", "deal", "why", "frame", "scalp", "listings",
  "sales", "goings", "gone", "groups" }

local function Figured(item, F)
  local fields = { "i=" .. item .. " g=0 head=" .. N(Out.group) }
  for k = 1, #ITEM do
    fields[#fields + 1] = ITEM[k] .. "=" .. N(F[ITEM[k]] or 0)
  end
  local byUnits, bound = Price.ByUnits(In, Out)
  fields[#fields + 1] = "byUnits=" .. N(byUnits or 0) .. " byUnitsBound=" .. N(bound or 0)
  Line("X08", concat(fields, " "))
  for g = 1, Out.groups do
    fields = { "i=" .. item .. " g=" .. g }
    for k = 1, #GROUP do
      fields[#fields + 1] = GROUP[k] .. "=" .. N(Out.by[GROUP[k]][g] or 0)
    end
    Line("X08", concat(fields, " "))
  end
end

local function Records(item)
  Begin("X09", "i=" .. item)
  local k = 0
  for i = 1, Sales.Open(item) do
    local kind, guildId, quantity, price, time, own = Sales.Read(i)
    if quantity > 0 then
      k = k + 1
      Rec(floor((d.now - time) / 60 + 0.5), kind, quantity, price, GuildOf(guildId), own and 1 or 0, 1,
        Out.saleWeight[k], Out.saleGroup[k])
    end
  end
  for i = 1, Sales.OpenSums(item) do
    local kind, guildId, sales, units, gold, day = Sales.ReadSum(i)
    if units > 0 then
      k = k + 1
      Rec(floor((d.now - day - 43200) / 60 + 0.5), kind, units, gold, GuildOf(guildId), 0, sales, Out.saleWeight[k],
        Out.saleGroup[k])
    end
  end
  End()
  Begin("X10", "i=" .. item)
  k = 0
  for i = 1, Goings.Open(item) do
    local kind, trader, stack, price, when, how, left, window, clear = Goings.Read(i)
    if stack > 0 then
      k = k + 1
      Rec(kind, trader, stack, price, floor((d.now - when) / 60 + 0.5), how, left, window, clear, Out.goingChance[k],
        Out.goingWeight[k], Out.goingGroup[k])
    end
  end
  End()
  Begin("X11", "i=" .. item)
  for i = 1, In.listings do
    local kind, trader, stack, total, _, ends, place, margin, _, deal, _, weight = Figures.Listing(i)
    local seller = place > 0 and place <= Sellers.Open(trader) and Sellers.At(place) or 0
    Rec(kind, trader, stack, total, floor((ends - d.now) / 60), floor((d.now - Figures.Seen(i)) / 60 + 0.5), seller,
      weight, Out.listingGroup[i], margin, deal)
  end
  End()
end

local function Item(pick)
  local item = pick.item
  if not item then
    Line("X06", "i=0 id=" .. N(pick.id) .. " pick=" .. pick.why .. " rank=" .. pick.rank .. " none=1")
    return
  end
  local F = Figures.Of(item, d.now)
  local cut = d.full
  local kinds = Items.Kinds(item)
  Line("X06", "i=" .. item .. " id=" .. N(kinds > 0 and Items.Kind(1) or 0) .. " pick=" .. pick.why .. " rank="
    .. pick.rank .. " sold28=" .. N(d.sold[item] or 0) .. " sort=" .. N(Items.Sort(item)) .. " kinds=" .. kinds
    .. " cut=" .. (cut and 1 or 0) .. " name=" .. Items.Name(item))
  for k = 1, kinds do
    local level, quality = Figures.Kind(k)
    Items.Kinds(item)
    local id, subtype, lvl, q = Items.Kind(k)
    Line("X07", "i=" .. item .. " k=" .. k .. " id=" .. N(id) .. " sub=" .. subtype .. " lvl=" .. lvl .. " q=" .. q
      .. " level=" .. N(level) .. " quality=" .. N(quality) .. " link=" .. Items.Link(item, k))
  end
  Figured(item, F)
  if not cut then
    Records(item)
  end
end

-- ------------------------------------------------------------------ the tail

local function Stats()
  for k = 1, #d.histNames do
    local name = d.histNames[k]
    local h = d.hist[name]
    Begin("X12", "h=" .. string.gsub(name, " ", "_"))
    for b = 1, #h.bins + 1 do
      Rec(h.bins[b] or -1, h[b])
    end
    End()
  end
  local c = d.count
  Line("X13", "items=" .. Items.Count() .. " kinds=" .. c.kinds .. " listings=" .. c.listings .. " sales=" .. c.sales
    .. " sums=" .. c.sums .. " goings=" .. c.goings .. " traders=" .. Traders.Count() .. " sellers=" .. Sellers.Count()
    .. " tsc=" .. N((Outside.Copy()) or 0) .. " withSales=" .. d.with .. " median=" .. d.median)
end

-- The end: every line of the export counted, and what the ceiling left out (lines by code; records by code).
local function Tail()
  local lost = {}
  for _, code in ipairs({ "X02", "X03", "X04", "X05", "X06", "X07", "X08", "X09", "X10", "X11", "X12", "X13" }) do
    if d.dropped[code] or d.lost[code] then
      lost[#lost + 1] = code .. ":" .. (d.dropped[code] or 0) .. ":" .. (d.lost[code] or 0)
    end
  end
  Line("X01", "ended lines=" .. (d.lines + 1) .. " bytes=" .. d.bytes .. " most=" .. Dump.BYTES_MOST .. " dropped="
    .. (#lost > 0 and concat(lost, ",") or "none") .. " ms=" .. N(Clock.Ms() - d.began), true)
end

-- ------------------------------------------------------------------ the job

-- The order written is the order of value, since the ceiling leaves out the last: the totals, the named items'
-- accounts, the traders, then the picked items, the lightest accounts first (Choose).
local PHASES = { "head", "walk", "mid", "stats", "named", "traders", "picks", "tail" }

local function Last(phase)
  if phase == "traders" then
    return Traders.Count()
  elseif phase == "named" then
    return #Dump.NAMED
  elseif phase == "picks" then
    return #d.picks
  end
  return Items.Count()
end

local function Unit()
  local phase = PHASES[d.phase]
  if phase == "head" or phase == "stats" then
    if phase == "head" then
      Head()
    else
      Stats()
    end
    d.phase, d.at = d.phase + 1, 1
    return false
  elseif phase == "tail" then
    Tail()
    return true
  end
  if d.at > Last(phase) then
    if phase == "walk" then
      Median()
    elseif phase == "mid" then
      Choose()
    end
    d.phase = d.phase + 1
    d.at = PHASES[d.phase] == "picks" and #Dump.NAMED + 1 or 1     -- (Choose put the named items first)
    return false
  end
  if phase == "traders" then
    Trader(d.at)
  elseif phase == "walk" then
    Walk(d.at)
  elseif phase == "mid" then
    if d.sold[d.at] > 0 then
      Offer(d.mid, d.at, NearMedian, 3 * PICKS)
    end
  else
    Item(d.picks[d.at])
  end
  d.at = d.at + 1
  return false
end

local function Step(job, deadlineMs)
  repeat
    if Unit() then
      return true
    end
  until Clock.Ms() >= deadlineMs
  return false
end

local function Done(job, reason)
  local done, lines, bytes = d.done, d.lines, d.bytes
  d = nil
  for k in pairs(places) do
    places[k] = nil
  end
  for k in pairs(guilds) do
    guilds[k] = nil
  end
  if reason == "done" then
    done(lines, bytes)
  end
end

function Dump.Start(now, lines, bytes, done)
  if d or not Log.On() then
    return false
  end
  d = { now = now, done = done, lines = lines or 0, bytes = bytes or 0, phase = 1, at = 1, began = Clock.Ms(),
    placeCount = 0, guildCount = 0, hist = {}, histNames = {}, sold = {}, listed = {}, bySold = {}, with = 0,
    median = 0, top = {}, mid = {}, one = {}, dropped = {}, lost = {}, full = false, picks = {}, recs = 0,
    count = { kinds = 0, listings = 0, sales = 0, sums = 0, goings = 0 } }
  Work.Add({ name = "probe: the market data", rank = Work.SCREEN, step = Step, done = Done,
    label = "Writing market data for the export" })
  return true
end

GM.Dump = Dump
