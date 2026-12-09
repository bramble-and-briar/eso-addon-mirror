-- TradesReading: the reading of the Trades tab, a job of steps over the journal (facts/Journal). It reads the
-- player's trades newest day first into a Matching holder, his standing listings (facts/Own), matches them
-- (Matching), keeps the rows the ticks, the When choice and the words name, puts them in the order asked and hands
-- them over, and hands the When choice its count: "<rows shown> of <rows the ticks and words keep at any time>". A row is a slot of the holder: a number. With the first sort (When, newest first) and no tick that
-- needs the matching to tell a row (Sales without Flips, or Flips without Sales), the rows are handed over as they
-- are read, so the first screen stands within the first steps; their State, Profit and % cells stay blank until
-- the matching is done, and are worded again then. Nothing is kept from one reading to the next: each has its
-- own holder, let go when the next ask or the screen's hiding cancels it.
--
--   TradesReading.Start(ask, rows) -> cancel      the view's read (ui/Views.lua): ask.sort, ask.order,
--                                   ask.filters (purchases, sales, flips: ticks; when: a SPANS id), ask.words
--   TradesReading.Current() -> M    the holder of the reading on show (Matching's arrays, M.now the clock it
--                                   read at, M.done true once the matching is done), nil with none
--   TradesReading.Has(M, slot)      true where the row has a cost: a flip, or a purchase some units of which
--                                   are resold
--   TradesReading.Percent(M, slot) -> percent or nil   a plain sale's 100; else the return (Deal.Return) of its
--                                   profit on its cost where it has one
--   TradesReading.FairNow(M, slot) -> gold        the item's Fair Price for one now (Figures.Of, the kind's
--                                   level), asked once an item and kind a reading; 0 none
--   TradesReading.GuildName(M, guildId) -> text   the guild's name: the trader's as the facts keep it, else
--                                   the game's for one of his guilds; "" none. Once a guild a reading
--   TradesReading.Wanted(filters) -> purchases, sales, flips   the kinds the ticks keep; none ticked: all
--   TradesReading.SPANS            seconds of each When option by its id ("any": nil)
--   TradesReading.ROOM_MB          the room asked of Room before a reading begins; refused, none begins
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Work = GM.Work
local Room = GM.Room
local Settings = GM.Settings
local Items = GM.Items
local Names = GM.Names
local Journal = GM.Journal
local Own = GM.Own
local Traders = GM.Traders
local GuildHistory = GM.GuildHistory
local Evidence = GM.Evidence
local Figures = GM.Figures
local Deal = GM.Deal
local Matching = GM.Matching

local TradesReading = {}

TradesReading.ROOM_MB = 4
TradesReading.SPANS = { day = 86400, days3 = 3 * 86400, days7 = 7 * 86400, days30 = 30 * 86400 }

local BOUGHT = Matching.BOUGHT
local STATE = Matching.STATE
local PLAIN, FLIPPED = STATE.SOLD, STATE.FLIPPED
local PLAIN_PERCENT = 100
local NONE = -2 ^ 52
local KINDS = 8100
local CHECK = 32
local min, sort, lower = math.min, table.sort, string.lower

local current = nil
local scratch = {}               -- Names.Match's answer and the names sorted for a rank, emptied in place
local names = {}
local sortKey, sortDown, sortTime = nil, true, nil

function TradesReading.Current()
  return current
end

function TradesReading.Wanted(filters)
  local purchases, sales, flips = filters.purchases == true, filters.sales == true, filters.flips == true
  if not (purchases or sales or flips) then
    return true, true, true
  end
  return purchases, sales, flips
end

function TradesReading.Has(M, slot)
  if M.sort[slot] == BOUGHT then
    return M.left[slot] < M.units[slot]
  end
  return M.covered[slot] > 0
end

function TradesReading.Percent(M, slot)
  if M.state[slot] == PLAIN then
    return PLAIN_PERCENT
  end
  if TradesReading.Has(M, slot) then
    return Deal.Return(M.profit[slot], M.cost[slot])
  end
  return nil
end

function TradesReading.FairNow(M, slot)
  local item, kind = M.item[slot], M.kind[slot]
  local key = item * KINDS + kind
  local fair = M.fairNow[key]
  if fair == nil then
    local F = Figures.Of(item, M.now)
    fair = kind > 0 and Figures.Level(Figures.Kind(kind)) or F.price
    M.fairNow[key] = fair
  end
  return fair
end

function TradesReading.GuildName(M, guildId)
  local name = M.guildName[guildId]
  if name == nil then
    local trader = Traders.Number(guildId)
    if trader then
      local _, said = Traders.Guild(trader)
      name = said
    end
    name = name or GuildHistory.Name(guildId) or ""
    M.guildName[guildId] = name
  end
  return name
end

local function Within(job, M, slot)
  return not job.since or M.time[slot] >= job.since
end

-- Whether a row is kept by what is known before the matching: its time (unless `anyTime`), its item's words, its
-- sort.
local function Keeps(job, M, slot, anyTime)
  if not anyTime and not Within(job, M, slot) then
    return false
  end
  if job.words and not job.words[M.item[slot]] then
    return false
  end
  if M.sort[slot] == BOUGHT then
    return job.purchases
  end
  return job.sales or job.flips
end

local function Passes(job, M, slot, anyTime)
  if not Keeps(job, M, slot, anyTime) then
    return false
  end
  if M.sort[slot] == BOUGHT then
    return true
  end
  if M.state[slot] == FLIPPED then
    return job.flips
  end
  return job.sales
end

local function ReadJournal(job, deadline)
  local M, rows = job.M, job.rows
  while job.day >= job.lastDay do
    local n = Journal.Open(job.day)
    local i = job.i
    while i <= n do
      local sort, guildId, item, kind, units, price, time, _, fair = Journal.Read(i)
      local into = Items.Into(item)
      local slot = Matching.Add(M, sort, guildId, into, into == item and kind or 0, units, price, time, fair)
      if job.early and Keeps(job, M, slot) then
        rows:Add(slot)
      end
      i = i + 1
      if i % CHECK == 0 and Clock.Ms() >= deadline then
        job.i = i
        return false
      end
    end
    job.day, job.i = job.day - 1, 1
    job.progress = 0.5 * (job.newest - job.day) / (job.newest - job.lastDay + 1)
  end
  return true
end

local function ReadListings(job)
  local M = job.M
  local guilds = scratch
  for g = 1, Own.Guilds(guilds) do
    for i = 1, Own.Open(guilds[g]) do
      local item, _, stack, _, ends = Own.Read(i)
      if ends >= M.now then
        Matching.List(M, Items.Into(item), stack, ends - Evidence.LISTING_S)
      end
    end
  end
  return true
end

local function MatchAll(job, deadline)
  if not Matching.Step(job.M, job.keep, nil, deadline) then
    return false
  end
  job.M.done = true
  job.progress = 0.75
  return true
end

-- Name or guild order as a rank by number: the names lowered, sorted once a reading.
local function ByName(a, b)
  local x, y = names[a], names[b]
  if x ~= y then
    return x < y
  end
  return a < b
end

local function Ranks(job)
  if job.sort ~= "name" and job.sort ~= "guild" then
    return true
  end
  local M, list, n = job.M, scratch, 0
  for k in pairs(names) do
    names[k] = nil
  end
  if job.sort == "name" then
    for i = 1, M.itemCount do
      local item = M.items[i]
      n = n + 1
      list[n], names[item] = item, lower(Items.Name(item) or "")
    end
  else
    for slot = 1, M.n do
      local guildId = M.guild[slot]
      if names[guildId] == nil then
        n = n + 1
        list[n], names[guildId] = guildId, lower(TradesReading.GuildName(M, guildId))
      end
    end
  end
  for i = n + 1, #list do
    list[i] = nil
  end
  sort(list, ByName)
  job.rank = {}
  for i = 1, n do
    job.rank[list[i]] = i
  end
  return true
end

local function Key(job, M, slot)
  local by = job.sort
  if by == "when" then
    return M.time[slot]
  elseif by == "name" then
    return job.rank[M.item[slot]]
  elseif by == "guild" then
    return job.rank[M.guild[slot]]
  elseif by == "state" then
    return M.state[slot]
  elseif by == "price" then
    return M.price[slot] / M.units[slot]
  elseif by == "profit" then
    if M.state[slot] == PLAIN then
      return M.net[slot]
    end
    return TradesReading.Has(M, slot) and M.profit[slot] or NONE
  end
  return TradesReading.Percent(M, slot) or NONE
end

local function Filter(job, deadline)
  if job.early then
    return true
  end
  local M = job.M
  local slot = job.at
  while slot <= M.n do
    if Passes(job, M, slot, true) then
      job.all = job.all + 1
      if Within(job, M, slot) then
        job.m = job.m + 1
        job.order[job.m] = slot
        job.key[slot] = Key(job, M, slot)
      end
    end
    slot = slot + 1
    if slot % CHECK == 0 and Clock.Ms() >= deadline then
      job.at = slot
      return false
    end
  end
  job.at = 1
  return true
end

local function Before(x, y)
  local kx, ky = sortKey[x], sortKey[y]
  if kx ~= ky then
    if kx == NONE then return false end
    if ky == NONE then return true end
    if sortDown then return kx > ky end
    return kx < ky
  end
  local tx, ty = sortTime[x], sortTime[y]
  if tx ~= ty then
    return tx > ty
  end
  return x < y
end

-- A merge sort that stops at its deadline and goes on where it stopped: runs of `width` merged in pairs.
local function SortStep(job, deadline)
  if job.early or job.sort == "when" and job.down then
    return true
  end
  sortKey, sortDown, sortTime = job.key, job.down, job.M.time
  local m = job.m
  while job.width < m do
    local width, a, b = job.width, job.order, job.spare
    while job.lo <= m do
      local lo = job.lo
      local mid, hi = min(lo + width - 1, m), min(lo + 2 * width - 1, m)
      local i, j, k = job.mi, job.mj, job.mk
      if k == 0 then
        i, j, k = lo, mid + 1, lo
      end
      while k <= hi do
        if i <= mid and (j > hi or not Before(a[j], a[i])) then
          b[k], i = a[i], i + 1
        else
          b[k], j = a[j], j + 1
        end
        k = k + 1
        if k % 64 == 0 and Clock.Ms() >= deadline then
          job.mi, job.mj, job.mk = i, j, k
          return false
        end
      end
      job.mi, job.mj, job.mk = 0, 0, 0
      job.lo = lo + 2 * width
    end
    job.order, job.spare = b, a
    job.width, job.lo = width * 2, 1
  end
  return true
end

-- Hands the rows over in order; with the rows handed as read, words those in sight again instead.
local function Hand(job, deadline)
  local rows, M = job.rows, job.M
  local at = job.at
  local last = job.early and M.n or job.m
  while at <= last do
    if not job.early then
      rows:Add(job.order[at])
    elseif Keeps(job, M, at, true) then
      job.all = job.all + 1
      if Within(job, M, at) then
        job.m = job.m + 1
        rows:Changed(at)
      end
    end
    at = at + 1
    if at % CHECK == 0 and Clock.Ms() >= deadline then
      job.at = at
      return false
    end
  end
  rows:Counted("when", Text.Count(job.m) .. " of " .. Text.Count(job.all))
  rows:Final()
  job.progress = 1
  return true
end

local PHASES = { ReadJournal, ReadListings, MatchAll, Ranks, Filter, SortStep, Hand }

local function Step(job, deadline)
  if not job.rows:Live() then
    return true
  end
  while true do
    if not PHASES[job.phase](job, deadline) then
      return false
    end
    job.phase = job.phase + 1
    if job.phase > #PHASES then
      return true
    end
    if Clock.Ms() >= deadline then
      return false
    end
  end
end

local function Words(text)
  if text == nil or text == "" then
    return nil
  end
  local set, list = {}, scratch
  local n = Names.Match(text, list)
  for i = 1, n do
    set[Items.Into(list[i])] = true
  end
  return set
end

function TradesReading.Start(ask, rows)
  local newest = Journal.Newest()
  if not newest or not Room.For(TradesReading.ROOM_MB) then
    rows:Final()
    return nil
  end
  local M = Matching.New()
  M.now, M.fairNow, M.guildName, M.done = Clock.Seconds(), {}, {}, false
  current = M
  local filters = ask.filters or {}
  local span = TradesReading.SPANS[filters.when]
  local job = { name = "trades reading", label = "Trades", rank = Work.SCREEN, step = Step, progress = 0,
    M = M, rows = rows, keep = Settings.Get("keep"), sort = ask.sort or "when", down = ask.order ~= "up",
    since = span and M.now - span or nil, words = Words(ask.words), phase = 1,
    newest = newest, day = newest, lastDay = newest - Journal.DAYS - 1, i = 1, at = 1,
    m = 0, all = 0, order = {}, spare = {}, key = {}, width = 1, lo = 1, mi = 0, mj = 0, mk = 0 }
  job.purchases, job.sales, job.flips = TradesReading.Wanted(filters)
  job.early = job.sort == "when" and job.down and job.sales == job.flips
  Work.Add(job)
  return function()
    Work.Cancel(job)
    if current == M then
      current = nil
    end
  end
end

GM.TradesReading = TradesReading
