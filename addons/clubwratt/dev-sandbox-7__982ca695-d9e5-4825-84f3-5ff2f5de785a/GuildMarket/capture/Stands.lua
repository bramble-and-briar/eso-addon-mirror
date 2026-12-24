-- Placing: where each trader stands, from Smart Trader (game/SmartTrader) into the facts (Stands) and onto each
-- trader (Traders.SetPlace), where the traders' table reads it: two traders are near when their places are the
-- same.
--
--   Placing.Words(city, zone, map) -> text, district
--                        a place as it is kept and compared: "City, Zone", or the one known; district true where
--                        the words name his district. Two traders share a district where Smart Trader gives both
--                        the same city (or landmark) on the same map. A map whose name extends the city's is a
--                        district of its own and is named by it, so a trader in a city's outlaws' refuge, which
--                        Smart Trader gives the city's name, stands in "Daggerfall Outlaws Refuge, Glenumbra" and
--                        not among the city's traders in "Daggerfall, Glenumbra". With no city (a trader of the wild
--                        learnt at its kiosk: the zone alone), or no map (no pin of Smart Trader's agrees), the
--                        words name no district
--
-- As the add-on loads, every trader is given this week's place kept in Stands, or none; where Smart Trader is
-- absent every trader has none (a place of an earlier week is never this week's). From "settled" on, and after
-- each change Smart Trader tells of, a BACKGROUND job "stands" of pieces under the runner's rule: the walk of its
-- guilds in one piece (its order may change between frames: game/SmartTrader), their ids kept in one list; then
-- each stand of this week noted, NOTE_PIECE guilds a piece; then every trader given its place again,
-- PLACE_PIECE traders a piece, and the facts saved. A change told while it runs begins it again as it ends. A
-- change that names a guild (his kiosk's) notes that guild's stand and places its trader at once, as the change
-- is told. Each stand noted notes too, for later, the trader the guild hired and its member count (facts/Stalls).
-- A trader read for the first time gets its place as its read ends ("read ended"), and the table, which the facts make at
-- that very signal and before this file hears it, is due anew with it. As the job ends the
-- traders' table is due to be made anew at its next reading (TraderTable.Stale): after a weekly change its first
-- making knew no stand of the new week, and a guild that kept its place shows its figures again without a scan.
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Work = GM.Work
local Loop = GM.Loop
local SmartTrader = GM.SmartTrader
local Saved = GM.Saved
local Traders = GM.Traders
local Stands = GM.Stands
local Stalls = GM.Stalls
local TraderTable = GM.TraderTable

local Placing = {}

local present, settled = false, false
local gathering, again = nil, false
local NOTE_PIECE, PLACE_PIECE = 2, 4      -- (a note or a place looks through the stands kept: it grows with them)
local WALK, NOTE, PLACE = 1, 2, 3
local ids, idCount, phase, at = {}, 0, WALK, 1      -- the guilds of the walk (emptied as the job ends), and where it is
local walked = 0                                    -- how many guilds the last walk met

function Placing.Words(city, zone, map)
  local district = city ~= nil and map ~= nil
  if district and #map > #city + 1 and string.upper(string.sub(map, 1, #city + 1)) == string.upper(city) .. " " then
    city = map
  end
  if city and zone and city ~= zone then
    return city .. ", " .. zone, district
  end
  return city or zone or nil, district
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

-- One guild's stand of this week noted, as Smart Trader gives it.
local function Note(id)
  local known, city, zone, untilTime, map = SmartTrader.Stand(id)
  local words, district = Placing.Words(city or nil, zone or nil, map or nil)
  if known and words then
    Stands.Note(id, words, untilTime, district)
    local _, members, hired = SmartTrader.Guild(id)
    Stalls.Note(id, hired, members, untilTime)        -- (kept for later: the stall's trader and the guild's size)
  end
end

-- One piece of the job: the walk, a few guilds' stands noted, or a few traders placed. True when it is done.
local function Piece()
  if phase == WALK then
    local id = SmartTrader.Next(nil)
    while id do
      idCount = idCount + 1
      ids[idCount] = id
      id = SmartTrader.Next(id)
    end
    phase = NOTE
  elseif phase == NOTE then
    for k = at, math.min(at + NOTE_PIECE - 1, idCount) do
      Note(ids[k])
    end
    at = at + NOTE_PIECE
    if at > idCount then
      phase, at = PLACE, 1
    end
  else
    local now, last = Clock.Seconds(), math.min(at + PLACE_PIECE - 1, Traders.Count())
    for trader = at, last do
      Traders.SetPlace(trader, PlaceOf((Traders.Guild(trader)), now))
    end
    at = last + 1
    if at > Traders.Count() then
      TraderTable.Stale()
      Saved.Flush()
      return true
    end
  end
  return false
end

-- The size of the next piece, in guilds or traders: the walk goes over every guild, as many as the last held.
local function Weigh()
  return phase == WALK and math.max(walked, Traders.Count(), 1) or phase == NOTE and NOTE_PIECE or PLACE_PIECE
end

local Start

local function Done()
  for k = 1, idCount do
    ids[k] = nil
  end
  walked, gathering, idCount, phase, at = idCount, nil, 0, WALK, 1
  if again then
    again = false
    Start()
  end
end

-- A change told by Smart Trader (reason, guildId), or the settling: the guild it names first, then the job.
function Start(_, guildId)
  if present and settled and guildId then
    Note(guildId)
    local trader = Traders.Number(guildId)
    if trader then
      Traders.SetPlace(trader, PlaceOf(guildId, Clock.Seconds()))
    end
  end
  if present and settled and not gathering then
    gathering = Work.Add({ name = "stands", rank = Work.BACKGROUND, each = Piece, weigh = Weigh, done = Done })
  elseif gathering then
    again = true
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

Loop.Settled("stands", function()
  settled = true
  Start()
end)

Signal.On("read ended", function(guildId)
  local trader = Traders.Number(guildId)
  local place = trader and PlaceOf(guildId, Clock.Seconds())
  if trader and place ~= Traders.Place(trader) then
    Traders.SetPlace(trader, place)
    TraderTable.Stale()
  end
end)

GM.Placing = Placing
