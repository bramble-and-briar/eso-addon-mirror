-- TraderRows: the rows of the Scans. A row is a trader's number in facts/Traders, or, for a guild on record this
-- week whose trader has no number (Stands.Unread: never read), the guild's id below 0. Its cells are worded from
-- the trader's record (Traders.Info, Traders.Place, Traders.Partial), from the columns of the engine's reading of
-- the traders (ItemReadings.Guilds: traffic, own, district), from TraderTable.Busy, from the guilds' own sales a
-- day (GuildSales' salesDay) and from Scan.Resumes, never from a listing.
--
--   TraderRows.Read(caller, ask, rows) -> cancel
--                        reads the traders and the guilds' sales and hands the rows to the table in the order
--                        asked (ask.sort is a column id below, ask.order "up" or "down"). Above the sort: the
--                        trader being scanned, then the traders of the district he last opened a trader in, those
--                        never read whole first, then the longest since. With ask.cursor "trader" the cursor lands
--                        on ask.given.trader
--   TraderRows.Cell(id)  the cell function of a column: name, listings, where, items, sellers, full, updated,
--                        soldPerDay ("~<traffic>", his own guild's real rate a day in brackets after it, the whole
--                        in the deal colour where the trader is busy)
--   TraderRows.Beside(row) -> nil, title, text      the words beside the cursor's row
--   TraderRows.Get(row, name)      the names of a trader row: what, trader, guild, guildName
--   TraderRows.Here(guildId)       the guild whose trader he opened last: its district is "here"
local GM = GuildMarket
local Text = GM.Text
local Clock = GM.Clock
local Traders = GM.Traders
local Stands = GM.Stands
local TraderTable = GM.TraderTable
local GuildSales = GM.GuildSales
local ItemReadings = GM.ItemReadings
local Readings = GM.Readings
local Scan = GM.Scan

local TraderRows = {}

local GREEN, ORANGE, RED, GREY, DEAL = "2EC40D", "FFA040", "FF4040", "999999", "FFD640"
local SALES = "scans: the guilds' sales"
local NEVER = "Never scanned whole: no scan of this trader is kept."
local FRESH_S, TODAY_S, OLDER_S = 6 * 3600, 86400, 3 * 86400
local WEEKS_SHOWN = 4

local held = { R = nil, S = nil, slot = {}, order = {}, key = {}, group = {}, down = false, here = 0, unread = {} }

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

local function Running(trader)
  local guildId = Scan.Running()
  return guildId ~= nil and Traders.Number(guildId) == trader
end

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

local function NameText(trader)
  local _, name = Traders.Guild(trader)
  if name == nil or name == "" then
    local place = Traders.Place(trader)
    name = place and ("Trader in " .. place) or "Trader, place not known"
  end
  if Column("own", trader) == 1 then
    name = name .. " (yours)"
  end
  return name
end

-- A guild on record this week never read, named by where it stands.
local function Unnamed(guildId)
  local place = Stands.Place(guildId, Clock.Seconds())
  return place and ("Trader in " .. place) or "Trader, place not known"
end

-- His own guild's sales a day by its own history; nothing where its sales are not kept.
local function OwnRate(trader)
  local slot = held.S and Column("own", trader) == 1 and GuildSales.Slot(held.S, (Traders.Guild(trader)))
  return slot and held.S.salesDay[slot] or nil
end

local CELLS = {}

function CELLS.name(trader)
  return Paint(Tone((Traders.Info(trader)), Clock.Seconds()), NameText(trader))
end

local function Counted(trader, k)
  local whole = Traders.Info(trader)
  if whole <= 0 then
    return ""
  end
  return Text.Count((select(k, Traders.Info(trader))))
end

function CELLS.listings(trader) return Counted(trader, 3) end
function CELLS.items(trader) return Counted(trader, 4) end
function CELLS.sellers(trader) return Counted(trader, 5) end

function CELLS.where(trader)
  return Traders.Place(trader) or ""
end

function CELLS.full(trader)
  local whole = Traders.Info(trader)
  local now = Clock.Seconds()
  local word = Running(trader) and "scanning" or whole > 0 and (Resumes(trader) and "resume"
    or PartialAt(trader) > whole and "stopped") or nil
  local text
  if whole <= 0 then
    text = word == "scanning" and word or "never"
  else
    text = Text.Span(now - whole) .. (word and (", " .. word) or "")
  end
  return Paint(Tone(whole, now), text)
end

function CELLS.updated(trader)
  local _, read = Traders.Info(trader)
  if read <= 0 then
    return ""
  end
  return Text.Span(Clock.Seconds() - read)
end

function CELLS.soldPerDay(trader)
  local traffic = Column("traffic", trader)
  if not traffic or traffic < 0 then
    return ""
  end
  local rate = OwnRate(trader)
  return Paint(TraderTable.Busy(trader) and DEAL or nil, "~" .. Text.Gold(traffic) .. (rate and (" (" .. Text.Gold(rate) .. ")") or ""))
end

function TraderRows.Cell(id)
  local cell = CELLS[id]
  return function(row)
    if row > 0 then
      return cell(row)
    end
    return id == "name" and Paint(GREY, Unnamed(-row)) or id == "where" and (Stands.Place(-row, Clock.Seconds()) or "")
      or id == "full" and Paint(GREY, "never") or ""
  end
end

-- What each sort orders by, a number or a text; a trader with nothing to show is put last.
local KEYS = {
  name = function(trader) return (NameText(trader)) end,
  listings = function(trader) local whole, _, n = Traders.Info(trader) return whole > 0 and n or -1 end,
  items = function(trader) local whole, _, _, n = Traders.Info(trader) return whole > 0 and n or -1 end,
  sellers = function(trader) local whole, _, _, _, n = Traders.Info(trader) return whole > 0 and n or -1 end,
  where = function(trader) return Traders.Place(trader) or "" end,
  full = function(trader) return (Traders.Info(trader)) end,
  updated = function(trader) return (select(2, Traders.Info(trader))) end,
  soldPerDay = function(trader) return Column("traffic", trader) or -1 end,
}

-- The keys of a guild never read: its name and place as worded, never read, and nothing else.
local function UnreadKey(id, guildId)
  if id == "name" then
    return Unnamed(guildId)
  elseif id == "where" then
    return Stands.Place(guildId, Clock.Seconds()) or ""
  end
  return (id == "full" or id == "updated") and 0 or -1
end

-- Blank last whichever way: an empty text, or a number under 0.
local function Blank(key)
  return key == "" or (type(key) == "number" and key < 0)
end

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
    if held.down and ga ~= 2 then
      return ka > kb
    end
    return ka < kb
  end
  return a < b
end

-- The group above the sort: 1 the trader being scanned, 2 those of the district he is in, 3 the rest. In group 2
-- the key is the whole read's time, the never read first.
local function Group(trader)
  if trader < 0 then
    return 3
  elseif Running(trader) then
    return 1
  end
  local district = Column("district", trader)
  if held.here > 0 and district and district > 0 and district == Column("district", held.here) then
    return 2
  end
  return 3
end

local function Fill(R, S, ask, rows)
  local slot, order, unread = held.slot, held.order, held.unread
  for k in pairs(slot) do
    slot[k] = nil
  end
  held.R, held.S = R, S
  local n = 0
  for p = 1, R.n do
    local s = R.order[p]
    local trader = R.trader[s]
    slot[trader] = s
    n = n + 1
    order[n] = trader
  end
  for k = 1, Stands.Unread(Clock.Seconds(), unread) do
    if not Traders.Number(unread[k]) then
      n = n + 1
      order[n] = -unread[k]
    end
  end
  for i = n + 1, #order do
    order[i] = nil
  end
  local id = KEYS[ask.sort] and ask.sort or "full"
  for i = 1, n do
    local row = order[i]
    held.group[row] = Group(row)
    held.key[row] = row < 0 and UnreadKey(id, -row) or held.group[row] == 2 and (Traders.Info(row)) or KEYS[id](row)
  end
  held.down = ask.order == "down"
  table.sort(order, Before)
  for i = 1, n do
    rows:Add(order[i])
  end
  if ask.cursor == "trader" and ask.given and ask.given.trader then
    rows:Land(ask.given.trader)
  end
  rows:Final()
end

function TraderRows.Read(caller, ask, rows)
  local R, S, filled = nil, nil, false
  local function Ready()
    if R and S and not (R.pending or S.pending or filled) and rows:Live() then
      filled = true
      Fill(R, S, ask, rows)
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
  local _, _, before, stayed, went, lapsed, new, flags = Traders.Line(trader, 1)
  if before == 0 then
    return "The first scan of this store: the next one says what has gone from it since."
  end
  if flags % 2 == 1 then
    return "Not compared with the scan before it: that waits for a scan of the whole store."
  end
  return Text.Format("Against the scan before it: %s stayed, %s went, %s ran out, %s new.", Text.Count(stayed),
    Text.Count(went), Text.Count(lapsed), Text.Count(new))
end

local function ReadLines(trader, lines)
  local now = Clock.Seconds()
  local whole, read, listings, items, sellers = Traders.Info(trader)
  local place = Traders.Place(trader)
  lines[1] = "Scanned " .. Text.Ago(now - whole) .. (place and (" in " .. place) or "")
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
  local traffic = Column("traffic", trader)
  if traffic and traffic >= 0 then
    lines[#lines + 1] = "About " .. Text.Gold(traffic) .. " of its listings sell a day."
  end
  lines[#lines + 1] = ""
  lines[#lines + 1] = "View Listings shows what the scan holds."
end

function TraderRows.Beside(trader)
  if trader < 0 then
    return nil, Unnamed(-trader), NEVER .. "\n\n" .. table.concat(Stood(-trader, {}), "\n")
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

function TraderRows.Here(guildId)
  held.here = Traders.Number(guildId) or 0
end

GM.TraderRows = TraderRows
