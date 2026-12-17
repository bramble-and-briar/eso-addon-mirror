-- Districts: the Scans by place. The view `districts` has a row a place where a trader stands this week, the
-- traders there taken together; a press opens the place's Stalls (the view `stalls`, features/scans/Scans: the Scans'
-- own rows of that place, TraderRows), whose Stall and Sell Rate cells are worded here. James, 2026-12-16: "strip
-- out the L3 (your guilds view) and change that view on pressing L3 into this district view ... a conglomerate for
-- the whole district, and then, if you click into it, it shows specific stall information rather than guild
-- information ... more of an index by location and stall".
--
-- A district row is its place's words ("" for the traders whose place is not known), so the row under the cursor is
-- the same district however the next reading meets the places. Its figures fold the Scans' rows of that place
-- (TraderRows.Rows), so each is those rows' own: Traders how many stand there, Listings and Sellers summed
-- over those scanned whole, Updated the newest read of any, Sold/Day the figures their Sold/Day order by summed and
-- marked by its least sure part ("+" at least, where a part is at least or has none; "?" where a part is a guess;
-- "~" where every part is measured or his guild's real rate), Sell Rate the district's (facts/SellRate). The traders
-- whose place is not known are one row, with no rate. His district stands first, a line under it, as the Scans'
-- "here" does.
--
--   Districts.Read(caller, ask, rows) -> cancel    the view's reading: ask.sort a column's id, ask.order
--   Districts.Cell(id)             a district column's cell: district, traders, listings, sellers, updated,
--                                  soldPerDay, sellRate
--   Districts.Group(row)           1 his district (TraderRows.HereAt: the Scans' "here"), 2 any other
--   Districts.Beside(row) -> nil, title, text
--   Districts.Get(row, name)       what: "district"; place: its words, "" for the row of no place known
--   Districts.Stall(row) -> text   a trader row's Stall cell: the trader its guild hired this week (facts/Stalls),
--                                  "not known" in grey where none is kept
--   Districts.Rate(row) -> text    a trader row's Sell Rate cell: the stall's (SellRate.Stall) once another guild's
--                                  hours are in it; until then its holder's own, the figure its Sold/Day orders by
--                                  over its listings, with the Sold/Day's mark (his guild's real rate: none); ""
--                                  where neither
--   Districts.StallBeside(row) -> nil, title, text   the words beside a row of the Stalls: the stall and what its
--                                  rate rests on, then the Scans' words of its holder
local GM = GuildMarket
local Colours = GM.Colours
local Log = GM.Log
local Text = GM.Text
local Clock = GM.Clock
local Traders = GM.Traders
local Stalls = GM.Stalls
local TraderTable = GM.TraderTable
local SellRate = GM.SellRate
local TraderRows = GM.TraderRows
local Marked = GM.YourGuilds.Marked
local Sold = GM.YourGuilds.Sold

local Districts = {}

local GREY = Colours.DIM
local MEASURED, ATLEAST, GUESSED = TraderTable.MEASURED, TraderTable.ATLEAST, TraderTable.GUESSED
local UNKNOWN = "Place not known"

-- By district, numbered as the reading met them: its words ("" not known), the rows there, those scanned whole,
-- their listings and sellers, the newest read, the Sold summed and how many parts it has of each kind, the rate and
-- its entries. `at`: by words (a row), the district's number. `here`: his district's number, nil for none.
local held = { n = 0, words = {}, traders = {}, whole = {}, listings = {}, sellers = {}, read = {}, sold = {},
  sure = {}, least = {}, guessed = {}, rate = {}, entries = {}, at = {}, order = {}, key = {}, down = false, here = nil }

local told = {}                 -- what the log's line of the Districts last said

local function Paint(color, text)
  return color and "|c" .. color .. text .. "|r" or text
end

-- A sell rate in words: a percent a day to a tenth ("6.4%": of 100 listings, about 6 sell a day).
local function Percent(rate)
  return Text.Format("%.1f%%", 100 * rate)
end

-- A row of the Stalls: its guild, and its stall's rate with what it rests on, or its own as its Sold/Day is marked.
local function GuildOf(row)
  return row < 0 and -row or (Traders.Guild(row))
end

local function RateOf(row)
  if row < 0 then
    return nil
  end
  local rate, hours, guilds, others = SellRate.Stall(row, Clock.Seconds())
  if rate and others then
    return rate, MEASURED, hours, guilds
  end
  local figure, source, real = TraderRows.Sold(row)
  return SellRate.Of(figure, row), not real and source or nil       -- (his guild's real rate carries no mark)
end

function Districts.Stall(row)
  return Stalls.Hired(GuildOf(row), Clock.Seconds()) or Paint(GREY, "not known")
end

function Districts.Rate(row)
  local rate, source = RateOf(row)
  return rate and Paint(source == GUESSED and GREY or nil, source and Marked(Percent(rate), source) or Percent(rate)) or ""
end

TraderRows.Key("stall", function(row) return Stalls.Hired(GuildOf(row), Clock.Seconds()) or "" end)
TraderRows.Key("sellRate", function(row) return RateOf(row) or -1 end)

function Districts.StallBeside(row)
  local _, title, text = TraderRows.Beside(row)
  local now = Clock.Seconds()
  local hired = Stalls.Hired(GuildOf(row), now)
  local rate, source, hours, guilds = RateOf(row)
  local lines = { hired and ("The stall of " .. hired .. ", held this week by " .. title .. ".")
    or "Which stall " .. title .. " holds this week is not known: Smart Trader names no trader it hired." }
  if guilds then
    lines[2] = Text.Format("About %s of the listings at this stall sell a day: over %s hours of full scans under %s "
      .. "guilds that held it in the last 28 days.", Percent(rate), Text.Whole(hours), Text.Count(guilds))
  elseif rate then
    lines[2] = Text.Format("About %s of its listings sell a day%s. Only this guild has been scanned at this stall, so "
      .. "the rate may be the guild's as much as the stall's; it becomes the stall's own as other guilds hold it.",
      Percent(rate), source == GUESSED and ", a guess from its district" or source == ATLEAST and " at the least" or "")
  end
  return nil, hired or title, table.concat(lines, "\n") .. "\n\n" .. text
end

-- One row of the Scans folded into its district.
local function Fold(row, now)
  local words = TraderRows.Place(row, now) or ""
  local d = held.at[words]
  if not d then
    d = held.n + 1
    held.n, held.at[words], held.words[d] = d, d, words
    held.traders[d], held.whole[d], held.listings[d], held.sellers[d], held.read[d] = 0, 0, 0, 0, 0
    held.sold[d], held.sure[d], held.least[d], held.guessed[d], held.rate[d], held.entries[d] = 0, 0, 0, 0, nil, nil
  end
  held.traders[d] = held.traders[d] + 1
  if row > 0 then
    local whole, read, listings, _, sellers = Traders.Info(row)
    if whole > 0 then
      held.whole[d], held.listings[d], held.sellers[d] = held.whole[d] + 1, held.listings[d] + listings,
        held.sellers[d] + sellers
    end
    held.read[d] = read > held.read[d] and read or held.read[d]
    if words ~= "" and not held.rate[d] then
      held.rate[d], held.entries[d] = SellRate.District(row, now)
    end
  end
  local figure, source, real = TraderRows.Sold(row)
  if figure then
    held.sold[d] = held.sold[d] + figure
  end
  if figure and (real or source == MEASURED) then
    held.sure[d] = held.sure[d] + 1
  elseif figure and source == GUESSED then
    held.guessed[d] = held.guessed[d] + 1
  else
    held.least[d] = held.least[d] + 1
  end
end

-- Where the summed Sold came from: its least sure part's.
local function SourceOf(d)
  return held.least[d] > 0 and ATLEAST or held.guessed[d] > 0 and GUESSED or MEASURED
end

-- Whether any part of the district's Sold is a figure: none, and it shows nothing.
local function Figured(d)
  return held.sure[d] + held.guessed[d] > 0 or held.sold[d] > 0
end

local CELLS = {
  district = function(d) return held.words[d] ~= "" and held.words[d] or Paint(GREY, UNKNOWN) end,
  traders = function(d) return Text.Count(held.traders[d]) end,
  listings = function(d) return held.whole[d] > 0 and Text.Count(held.listings[d]) or "" end,
  sellers = function(d) return held.whole[d] > 0 and Text.Count(held.sellers[d]) or "" end,
  updated = function(d) return TraderRows.Aged(held.read[d], Clock.Seconds()) end,
  soldPerDay = function(d)
    local source = SourceOf(d)
    return Figured(d) and Paint(source == GUESSED and GREY or nil, Sold(held.sold[d], nil, source)) or ""
  end,
  sellRate = function(d) return held.rate[d] and Marked(Percent(held.rate[d]), MEASURED) or "" end,
}

-- A row's cell: its district's, "" for a row the last reading did not meet.
function Districts.Cell(id)
  local cell = CELLS[id]
  return function(row)
    local d = held.at[row]
    return d and cell(d) or ""
  end
end

-- What each sort orders by; nothing to show is "" or under 0, put last whichever way.
local KEYS = {
  district = function(d) return held.words[d] end,
  traders = function(d) return held.traders[d] end,
  listings = function(d) return held.whole[d] > 0 and held.listings[d] or -1 end,
  sellers = function(d) return held.whole[d] > 0 and held.sellers[d] or -1 end,
  updated = function(d) return held.read[d] > 0 and held.read[d] or -1 end,
  soldPerDay = function(d) return Figured(d) and held.sold[d] or -1 end,
  sellRate = function(d) return held.rate[d] or -1 end,
}

local function Blank(key)
  return key == "" or (type(key) == "number" and key < 0)
end

-- His district first, then the sort's key, a blank last whichever way, then the order met.
local function Before(a, b)
  if (a == held.here) ~= (b == held.here) then
    return a == held.here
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

local function Fill(order, n, ask, rows, askedMs)
  local now = Clock.Seconds()
  for words in pairs(held.at) do
    held.at[words] = nil
  end
  held.n = 0
  for i = 1, n do
    Fold(order[i], now)
  end
  local _, place, district = TraderRows.HereAt(now)
  held.here = district and held.at[place] or nil
  local key, rated = KEYS[ask.sort] or KEYS.sellRate, 0
  for d = 1, held.n do
    held.order[d], held.key[d] = d, key(d)
    rated = rated + (held.rate[d] and 1 or 0)
  end
  for d = held.n + 1, #held.order do
    held.order[d] = nil
  end
  held.down = ask.order == "down"
  table.sort(held.order, Before)
  -- One line an opening, and one more whenever its counts move (the page is read again at each page of a scan).
  local here = held.here and held.words[held.here] or "not known"
  if told.entry ~= ask.place or told.n ~= held.n or told.rows ~= n or told.rated ~= rated or told.here ~= here then
    told.entry, told.n, told.rows, told.rated, told.here = ask.place, held.n, n, rated, here
    Log.Add("ui U08", "scans: districts in %.0f ms from the ask: %.0f district(s) of %.0f row(s), %.0f with a sell rate; "
      .. "his district %s", Clock.Ms() - askedMs, held.n, n, rated, here)
  end
  for i = 1, held.n do
    rows:Add(held.words[held.order[i]])
  end
  rows:Final()
end

function Districts.Read(caller, ask, rows)
  local askedMs = Clock.Ms()
  return TraderRows.Rows(caller, function(order, n)
    if rows:Live() then
      Fill(order, n, ask, rows, askedMs)
    end
  end)
end

function Districts.Group(row)
  return held.at[row] == held.here and 1 or 2
end

function Districts.Beside(words)
  local d = held.at[words]
  if not d then
    return nil
  end
  local lines = { Text.Format("%s trader(s) stand here this week on record; %s scanned whole.",
    Text.Count(held.traders[d]), Text.Count(held.whole[d])) }
  if Figured(d) then
    lines[2] = Text.Format("Together they sell %s%s listings a day: %s by full scans or your guild's own sales, %s by "
      .. "a guess from the district, %s with no figure or a least one.", SourceOf(d) == ATLEAST and "at least " or "about ",
      Text.Gold(held.sold[d]), Text.Count(held.sure[d]), Text.Count(held.guessed[d]), Text.Count(held.least[d]))
  end
  if words == "" then
    lines[#lines + 1] = "Where these traders stand this week is not known, so they are no district and have no sell rate."
  elseif held.rate[d] then
    lines[#lines + 1] = Text.Format("Sell rate: about %s of a store's listings here sell a day, the middle of %s "
      .. "measurement(s) of stores that stood here in the last 28 days. A guild that stood here would sell about that "
      .. "share of its own listings a day.", Percent(held.rate[d]), Text.Count(held.entries[d]))
  else
    lines[#lines + 1] = "No store here is measured yet: two full scans of a trader here this week, over 2 hours apart, give the district its sell rate."
  end
  lines[#lines + 1] = ""
  lines[#lines + 1] = "View Stalls shows each stall here and the guild that holds it."
  return nil, words ~= "" and words or UNKNOWN, table.concat(lines, "\n")
end

function Districts.Get(row, name)
  if name == "what" then
    return "district"
  end
  return name == "place" and row or nil
end

GM.Districts = Districts
