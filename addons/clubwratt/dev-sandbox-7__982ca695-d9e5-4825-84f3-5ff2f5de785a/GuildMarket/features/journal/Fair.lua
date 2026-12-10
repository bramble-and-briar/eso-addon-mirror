-- FairKept: the Fair Price kept beside a purchase or a listing at the moment it is kept. On "trade kept"
-- (capture/Journal's Trades.KEPT) for a purchase made, or a listing put up, within Trades.MATCH_S of now, the Fair
-- Price for one of the kind's level, as Figures.Of gives it now, is set on the record with Trades.SetFair. A
-- purchase first read from the guild history later, a listing first met on a list, and an own sale keep none:
-- today's price is not that moment's.
-- An item with no Fair Price keeps none.
--
--   FairKept.Heard(sort, guildId, item, kind, units, price, time, eventId)   the listener, subscribed as this
--                                   file loads (capture/Journal, loaded before features, declares the signal)
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Journal = GM.Journal
local Trades = GM.Trades
local Figures = GM.Figures

local FairKept = {}

local abs = math.abs

function FairKept.Heard(sort, guildId, item, kind, units, price, time, eventId)
  local now = Clock.Seconds()
  if sort == Journal.SOLD or abs(now - time) > Trades.MATCH_S then
    return
  end
  Figures.Of(item, now)
  local fair = Figures.Level(Figures.Kind(kind))
  if fair > 0 then
    Trades.SetFair(sort, guildId, item, units, price, time, eventId, fair)
  end
end

Signal.On(Trades.KEPT, FairKept.Heard)

GM.FairKept = FairKept
