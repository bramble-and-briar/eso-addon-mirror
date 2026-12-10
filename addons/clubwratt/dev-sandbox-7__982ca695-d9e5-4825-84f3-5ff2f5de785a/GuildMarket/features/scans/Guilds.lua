-- YourGuilds: Your Guilds (the specification's section 2), opened by `yourGuilds` on the Scans. A row is one of
-- the player's guilds whose sales are kept, and a last row "All your guilds" for all of them: a slot of the
-- engine's reading of the guilds' sales (GuildSales.Reading), whose figures the cells word. The action
-- `traderScans` goes back to the Scans.
--
--   view   "guilds"       columns name ("Guild"), sales7, gold7, salesDay, goldDay, salesKept, goldKept; first
--                         sorted by Sales 7D, most first, the line for all his guilds last whichever the sort; no
--                         filters. The words beside a row say its figures in a sentence, and how far the guild's
--                         sales history is (HistoryReader.Status: of all his guilds on the line for all)
--   action "traderScans"  secondary, "Trader Scans", rowless: Shell.Back()
--   YourGuilds.Sold(estimate, rate) -> text or nil   a sales a day in words: "~E (R)" where both are known, "~E"
--                         or "R" where one is; the Scans' Sold/Day is worded by it too
--   get(row, name)        guild, guildName, trader (the guild's trader where one was read); nothing for the line
--                         for all
local GM = GuildMarket
local Text = GM.Text
local Traders = GM.Traders
local GuildHistory = GM.GuildHistory
local GuildSales = GM.GuildSales
local TraderTable = GM.TraderTable
local HistoryReader = GM.HistoryReader
local Readings = GM.Readings
local Views = GM.Views
local Actions = GM.Actions
local Shell = GM.Shell

local YourGuilds = {}

local CALLER = "guilds"
local ALL = "All your guilds"
local WORDS = "%s: %s listing(s) sold in the last %s for %s gold, about %s a day and %s gold a day.\n"
  .. "In all the ledger keeps: %s sold for %s gold.\n"
  .. "What your own guilds' traders sold, your own sales among them. No price, rate or deal is read from this page."

local held = { R = nil, order = {}, key = nil, down = true }

local function Name(slot)
  local guildId = held.R.guild[slot]
  if guildId == 0 then
    return ALL
  end
  local trader = Traders.Number(guildId)
  local name = trader and select(2, Traders.Guild(trader))
  if name == nil or name == "" then
    name = GuildHistory.Name(guildId)
  end
  return (name ~= nil and name ~= "") and name or Text.Whole(guildId)
end

local function Figure(id, write)
  return function(slot) return write(held.R[id][slot]) end
end

-- An estimate in words, marked "~" (James: "keep the tilde for the estimates"), the same for every trader.
local function Estimated(estimate)
  return "~" .. Text.Gold(estimate)
end

-- What a trader sells a day in words, here and in the Scans' Sold/Day: the estimate, then his guild's real rate in
-- parentheses where both are known (James, 2026-12-09 20:47: "the tilde with the approximate amount and then
-- parentheses around the real number that we know"; it reverses his "just say the concrete number, no parentheses
-- or anything" of earlier that day); the one known alone; nil where neither. Made at each wording: the words of
-- each figure and, with both, the one text of the two; nothing is kept.
function YourGuilds.Sold(estimate, rate)
  if estimate and rate then
    return Estimated(estimate) .. " (" .. Text.Gold(rate) .. ")"
  end
  return estimate and Estimated(estimate) or rate and Text.Gold(rate) or nil
end

-- Sales/Day: the estimate of the guild's trader where it has one (TraderTable.Traffic, the Scans' traffic), then the
-- real rate in parentheses; the real rate alone otherwise, the line for all among them.
local function SalesDay(slot)
  local R = held.R
  local trader = R.guild[slot] ~= 0 and Traders.Number(R.guild[slot])
  return YourGuilds.Sold(trader and TraderTable.Traffic(trader) or nil, R.salesDay[slot])
end

local CELLS = { name = Name, sales7 = Figure("sales", Text.Count), gold7 = Figure("gold", Text.Gold),
  salesDay = SalesDay, goldDay = Figure("goldDay", Text.Gold),
  salesKept = Figure("salesKept", Text.Count), goldKept = Figure("goldKept", Text.Gold) }
local KEYS = { sales7 = "sales", gold7 = "gold", salesDay = "salesDay", goldDay = "goldDay", salesKept = "salesKept",
  goldKept = "goldKept" }

local function Before(a, b)
  local ka, kb
  if held.key then
    ka, kb = held.R[held.key][a], held.R[held.key][b]
  else
    ka, kb = Name(a), Name(b)
  end
  if ka ~= kb then
    if held.down then
      return ka > kb
    end
    return ka < kb
  end
  return a < b
end

local function Fill(R, ask, rows)
  local order, n, all = held.order, 0, nil
  for p = 1, R.n do
    local slot = R.order[p]
    if R.guild[slot] == 0 then
      all = slot
    else
      n = n + 1
      order[n] = slot
    end
  end
  for i = n + 1, #order do
    order[i] = nil
  end
  held.key, held.down = KEYS[ask.sort or "sales7"], ask.order ~= "up"
  table.sort(order, Before)
  for i = 1, n do
    rows:Add(order[i])
  end
  if all then
    rows:Add(all)
  end
  rows:Final()
end

local function Read(ask, rows)
  held.R = GuildSales.Reading(CALLER, function(R)
    if not R.pending and rows:Live() then
      Fill(R, ask, rows)
    end
  end)
  return function()
    Readings.Cancel(CALLER)
  end
end

local function Column(id, header, first, kind, about)
  return { id = id, header = header, sorts = true, first = first, kind = kind, cell = CELLS[id],
    about = about }
end

local function Has(row)
  return held.R ~= nil and type(row) == "number" and row >= 1 and row <= held.R.slots
end

Views.Declare({
  name = "guilds",
  columns = {
    Column("name", "Guild", "up", "name",
      "One of your guilds; the last row adds them all up."),
    Column("sales7", "Sales 7D", "down", "figure",
      "How many sales the guild's store made in the last 7 days, from its sales history."),
    Column("gold7", "Gold 7D", "down", "figure",
      "The gold those 7 days of sales brought in."),
    Column("salesDay", "Sales/Day", "down", "figure",
      "Sales a day, over the days its history covers, up to seven; where its trader was scanned twice, the Scans' estimate (\"~\") comes first and this figure follows in parentheses."),
    Column("goldDay", "Gold/Day", "down", "figure",
      "Gold a day, over the same days."),
    Column("salesKept", "Sales Kept", "down", "figure",
      "Every sale of the guild the add-on keeps, however old."),
    Column("goldKept", "Gold Kept", "down", "figure",
      "The gold of every sale it keeps."),
  },
  sort = { column = "sales7", order = "down" },
  read = Read,
  empty = "No sale of your guilds is kept.",
  beside = function(row)
    if not Has(row) then return nil end
    local R = held.R
    local history = HistoryReader.Status(R.guild[row] ~= 0 and R.guild[row] or nil)
    return nil, Name(row), Text.Format(WORDS, Name(row), Text.Count(R.sales[row]), Text.Span(R.days[row] * 86400),
      Text.Gold(R.gold[row]), Text.Gold(R.salesDay[row]), Text.Gold(R.goldDay[row]), Text.Count(R.salesKept[row]),
      Text.Gold(R.goldKept[row])) .. (history and "\n" .. history or "")
  end,
  get = function(row, name)
    if not Has(row) or held.R.guild[row] == 0 then return nil end
    local guildId = held.R.guild[row]
    if name == "guild" then return guildId
    elseif name == "guildName" then return Name(row)
    elseif name == "trader" then return Traders.Number(guildId)
    end
    return nil
  end,
})

Actions.Declare({ id = "traderScans", label = "Trader Scans", button = "secondary", rowless = true,
  run = function() Shell.Back() end })

GM.YourGuilds = YourGuilds
