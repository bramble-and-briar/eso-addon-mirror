-- FairKept: the Fair Price kept beside a purchase or a listing at the moment it is kept. On "trade kept"
-- (capture/Journal's Trades.KEPT) for a purchase made, or a listing put up, within Trades.MATCH_S of now, the Fair
-- Price for one of the kind's level, as Figures.Of gives it now, is set on the record with Trades.SetFair. A
-- purchase first read from the guild history later, a listing first met on a list, and an own sale keep none:
-- today's price is not that moment's.
-- An item with no Fair Price keeps none.
-- An item too heavy to price in one frame (Readings.Long) is made by a job's steps, at the clock the trade was kept at,
-- and its Fair Price set some tenths of a second after the trade; what still waits as the UI goes is made then.
--
--   FairKept.Heard(sort, guildId, item, kind, units, price, time, eventId)   the listener, subscribed as this
--                                   file loads (capture/Journal, loaded before features, declares the signal)
local GM = GuildMarket
local Clock = GM.Clock
local Work = GM.Work
local Loop = GM.Loop
local Items = GM.Items
local Readings = GM.Readings
local Signal = GM.Signal
local Journal = GM.Journal
local Trades = GM.Trades
local Figures = GM.Figures

local FairKept = {}

local abs = math.abs

local waiting = {}              -- the trades whose item is still to be made, the oldest first

-- The item's figures are made: the trade takes the Fair Price of its kind's level. (`folded`: its kind's number is not known.)
local function Set(sort, guildId, item, kind, units, price, time, eventId, folded)
  local fair = Figures.Level(Figures.Kind(kind))
  if fair > 0 then
    Trades.SetFair(sort, guildId, item, units, price, time, eventId, fair, not folded and kind or nil)
  end
end

-- The oldest waiting trade's, by a deadline or whole: false where that came first. (Its item may be folded since.)
local function Next(deadlineMs)
  local t = waiting[1]
  if not t then
    return true                 -- (the UI went, and every one was made then; the UI stayed, and with it the job)
  end
  local item = Items.Into(t.item)
  if not Figures.Of(item, t.now, deadlineMs) then
    return false
  end
  table.remove(waiting, 1)
  Set(t.sort, t.guildId, item, item == t.item and t.kind or 1, t.units, t.price, t.time, t.eventId,
    item ~= t.item)
  return true
end

-- (Where memory is short the work of that rank rests, till the UI goes at the worst: it is a screen's work then.)
local job = { name = "the Fair Price kept beside a trade", rank = Work.FRESH }

function job.step(_, deadlineMs)
  job.midway = not Next(deadlineMs)
  return waiting[1] == nil
end

function job.done(_, reason)
  if reason == "failed" then
    waiting = {}                -- (its trades keep none; the next one kept is not held by them)
  end
end

Signal.On(Loop.GOES, function()
  while waiting[1] do
    Next(nil)
  end
end)

function FairKept.Heard(sort, guildId, item, kind, units, price, time, eventId)
  local now = Clock.Seconds()
  if sort == Journal.SOLD or abs(now - time) > Trades.MATCH_S then
    return
  end
  if not Readings.Long(item) then
    Figures.Of(item, now)
    Set(sort, guildId, item, kind, units, price, time, eventId)
    return
  end
  waiting[#waiting + 1] = { sort = sort, guildId = guildId, item = item, kind = kind, units = units, price = price, time = time,
    eventId = eventId, now = now }
  if not job.life or job.life.ended then
    job.rank = Work.Rests(Work.FRESH) and Work.SCREEN or Work.FRESH
    Work.Add(job)
  end
end

Signal.On(Trades.KEPT, FairKept.Heard)

GM.FairKept = FairKept
