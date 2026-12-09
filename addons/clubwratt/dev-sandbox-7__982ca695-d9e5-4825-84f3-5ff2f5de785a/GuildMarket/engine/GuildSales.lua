-- GuildSales: the player's guilds' sales added up by guild over every item kept (the Your Guilds page), and with
-- them each guild's real rate: what its own history shows sold a day.
--
--   GuildSales.Reading(caller, changed) -> R
--       a job of rank SCREEN, cancelled by the caller's next reading (Readings.Begin), that fills one `Rows`
--       holder kept for the caller (engine/Rows.lua states the holder and the taker). A row a guild whose sales
--       are kept (Sales.Guilds, in that order), then one row for all of them together (guild 0), the last.
--       No guild kept, no row. Columns, by slot:
--         guild                 the guild's id (0: all of them)
--         sales, gold           the sales (records, whatever their quantities: a day's sum counts its sales) and
--                               their gold, in the days counted (the setting daysCounted, as Figures counts an
--                               item's `sales`: a day's sum by the middle of its day)
--         days                  the days counted
--         salesDay, goldDay     those a day: sales / days, gold / days
--         salesKept, goldKept   every sale kept of the guild (28 days at the most) and their gold
--   GuildSales.Slot(R, guildId) -> slot or nothing    the guild's row in the holder (0: the row for all)
--
-- The guild's real rate a day, set beside a trader's traffic on the Scans (\"~12 (15)\"), is `salesDay`.
-- The reading walks every item's sales once, CHUNK items between two looks at the clock; one clock stands for
-- the whole of it. Its sums are held in the holder's own arrays, so nothing is made a step once warm.
local GM = GuildMarket
local Clock = GM.Clock
local Work = GM.Work
local Settings = GM.Settings
local Items = GM.Items
local Sales = GM.Sales
local Rows = GM.Rows
local Readings = GM.Readings

local GuildSales = {}

local DAY = 86400
local CHUNK = 64
local COLUMNS = { "guild", "sales", "gold", "days", "salesDay", "goldDay", "salesKept", "goldKept" }

local held = {}          -- caller -> its reading's state

local function Add(M, guildId, sales, gold, counted)
  local slot = M.slotOf[guildId]
  if not slot then
    return
  end
  local R = M.R
  R.salesKept[slot], R.goldKept[slot] = R.salesKept[slot] + sales, R.goldKept[slot] + gold
  if counted then
    R.sales[slot], R.gold[slot] = R.sales[slot] + sales, R.gold[slot] + gold
  end
end

local function Item(M, item)
  local since = M.since
  for i = 1, Sales.Open(item) do
    local _, guildId, quantity, price, time = Sales.Read(i)
    if quantity > 0 then
      Add(M, guildId, 1, price, time >= since)
    end
  end
  for i = 1, Sales.OpenSums(item) do
    local _, guildId, sales, units, gold, day = Sales.ReadSum(i)
    if units > 0 then
      Add(M, guildId, sales, gold, day + DAY / 2 >= since)
    end
  end
end

-- The last row: every guild's together; then each row's figures a day.
local function Finish(M)
  local R = M.R
  local all = M.all
  for position = 1, R.n - 1 do
    local slot = R.order[position]
    R.sales[all], R.gold[all] = R.sales[all] + R.sales[slot], R.gold[all] + R.gold[slot]
    R.salesKept[all], R.goldKept[all] = R.salesKept[all] + R.salesKept[slot], R.goldKept[all] + R.goldKept[slot]
  end
  for position = 1, R.n do
    local slot = R.order[position]
    R.salesDay[slot], R.goldDay[slot] = R.sales[slot] / M.days, R.gold[slot] / M.days
  end
end

local function Step(job, deadline)
  local M = job.reading
  local last = Items.Count()
  while M.at <= last do
    local to = M.at + CHUNK - 1 < last and M.at + CHUNK - 1 or last
    for item = M.at, to do
      Item(M, item)
    end
    M.at = to + 1
    if Clock.Ms() >= deadline and M.at <= last then
      return false
    end
  end
  if M.R.n > 0 then
    Finish(M)
  end
  Rows.Done(M.R)
  return true
end

local function NewRow(M, guildId)
  local R = M.R
  local slot = Rows.Slot(R)
  R.guild[slot], R.days[slot], R.sort[slot], R.tie[slot] = guildId, M.days, slot, slot
  R.sales[slot], R.gold[slot], R.salesKept[slot], R.goldKept[slot], R.salesDay[slot], R.goldDay[slot] = 0, 0, 0, 0, 0, 0
  Rows.Append(R, slot)
  return slot
end

function GuildSales.Reading(caller, changed)
  local M = held[caller]
  if not M then
    M = { R = Rows.New(COLUMNS), ids = {}, slotOf = {} }
    M.job = { name = "reading: the guilds' sales", rank = Work.SCREEN, step = Step, reading = M }
    M.R.job = M.job
    held[caller] = M
  end
  for guildId in pairs(M.slotOf) do
    M.slotOf[guildId] = nil
  end
  local now = Clock.Seconds()
  M.days = Settings.Get("daysCounted")
  M.since, M.at, M.all = now - M.days * DAY, 1, nil
  Rows.Clear(M.R, false, changed)
  local guilds = Sales.Guilds(M.ids)
  for g = 1, guilds do
    M.slotOf[M.ids[g]] = NewRow(M, M.ids[g])
  end
  if guilds > 0 then
    M.all = NewRow(M, 0)
  end
  Readings.Begin(caller, M.job)
  return M.R
end

function GuildSales.Slot(R, guildId)
  for position = 1, R.n do
    local slot = R.order[position]
    if R.guild[slot] == guildId then
      return slot
    end
  end
  return nil
end

GM.GuildSales = GuildSales
