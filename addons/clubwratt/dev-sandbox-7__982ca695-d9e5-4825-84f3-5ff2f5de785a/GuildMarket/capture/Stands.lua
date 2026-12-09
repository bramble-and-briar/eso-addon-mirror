-- Placing: where each trader stands, from Smart Trader (game/SmartTrader) into the facts (Stands) and onto each
-- trader (Traders.SetPlace), where the traders' table reads it: two traders are near when their places are the
-- same.
--
--   Placing.Words(city, zone) -> text    a place as it is kept and compared: "City, Zone", or the one known
--
-- As the add-on loads, every trader is given this week's place kept in Stands, or none; where Smart Trader is
-- absent every trader has none (a place of an earlier week is never this week's). From "settled" on, and after
-- each change Smart Trader tells of, a BACKGROUND job walks its guilds in one step and notes each stand of this
-- week; then every trader is given its place again. A trader read for the first time gets its place as its read
-- ends ("read ended").
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Work = GM.Work
local Loop = GM.Loop
local SmartTrader = GM.SmartTrader
local Saved = GM.Saved
local Traders = GM.Traders
local Stands = GM.Stands

local Placing = {}

local present, settled = false, false
local gathering = nil

function Placing.Words(city, zone)
  if city and zone and city ~= zone then
    return city .. ", " .. zone
  end
  return city or zone or nil
end

local function PlaceOf(guildId, now)
  return present and Stands.Place(guildId, now) or nil
end

-- Every trader's place, as the facts have it now.
local function Apply()
  local now = Clock.Seconds()
  for trader = 1, Traders.Count() do
    Traders.SetPlace(trader, PlaceOf((Traders.Guild(trader)), now))
  end
end

local function Gather()
  local id = SmartTrader.Next(nil)
  while id do
    local known, city, zone, untilTime = SmartTrader.Stand(id)
    local words = known and Placing.Words(city or nil, zone or nil)
    if words then
      Stands.Note(id, words, untilTime)
    end
    id = SmartTrader.Next(id)
  end
  Apply()
  Saved.Flush()
  return true
end

local function Done()
  gathering = nil
end

local function Start()
  if present and settled and not gathering then
    gathering = Work.Add({ name = "stands", rank = Work.BACKGROUND, step = Gather, done = Done })
  end
end

Signal.On(Loop.LOADED, function()
  present = SmartTrader.Present()
  if present then
    SmartTrader.OnChange(Start)
  end
  if Saved.World() then
    Apply()
    Saved.Flush()
  end
end)

Signal.On(Loop.SETTLED, function()
  settled = true
  Start()
end)

Signal.On("read ended", function(guildId)
  local trader = Traders.Number(guildId)
  if trader then
    Traders.SetPlace(trader, PlaceOf(guildId, Clock.Seconds()))
  end
end)

GM.Placing = Placing
