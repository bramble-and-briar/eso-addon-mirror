-- ListingAges: the listings held, by how long since their trader was last read, once a UI load as the add-on
-- settles. Its line sizes a shorter keep for an unread trader's listings than upkeep's 30 days (facts/Upkeep: a
-- trader not read for 30 days is dropped at a sweep, its listings with it):
--
--   saved D10: the listings held by how long since their trader was last read (a sweep drops a trader past 30
--          days): under 1 day 52,300 at 9 traders, 1 to 3 days 80,100 at 20, 3 to 7 days 61,000 at 18, 7 to 14
--          days 0 at 0, 14 to 30 days 0 at 0, past 30 days 0 at 0, never read 0 at 0; 193,400 in all at 47 traders
--
-- The counts are the traders' own (Traders.Info), so no listing is walked: one pass over the traders, no garbage
-- but the line. It is written only where the support log is on as the add-on settles and the game gives a pool
-- reading (a console), as the census is.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Loop = GM.Loop
local Saved = GM.Saved
local Traders = GM.Traders
local Memory = GM.Memory

local ListingAges = {}

local DAY = 86400
local EDGES = { 1, 3, 7, 14, 30 }   -- the bands' upper edges, in days; the last is upkeep's drop
local NAMES = { "under 1 day", "1 to 3 days", "3 to 7 days", "7 to 14 days", "14 to 30 days", "past 30 days" }

local function Band(age)
  for i = 1, #EDGES do
    if age < EDGES[i] * DAY then
      return i
    end
  end
  return #EDGES + 1
end

-- The line, from every trader's count and last read as of `now` (seconds).
local function Say(now)
  local listings, traders = {}, {}
  for i = 1, #NAMES + 1 do
    listings[i], traders[i] = 0, 0
  end
  local all, held = 0, 0
  for trader = 1, Traders.Count() do
    local _, read, n = Traders.Info(trader)
    if n > 0 then
      local band = read > 0 and Band(now - read) or #NAMES + 1
      listings[band], traders[band] = listings[band] + n, traders[band] + 1
      all, held = all + n, held + 1
    end
  end
  local said = {}
  for i = 1, #NAMES do
    said[i] = Text.Format("%s %s at %s", NAMES[i], Text.Count(listings[i]), Text.Count(traders[i]))
  end
  said[#NAMES + 1] = Text.Format("never read %s at %s", Text.Count(listings[#NAMES + 1]),
    Text.Count(traders[#NAMES + 1]))
  Log.Add("saved D10", "the listings held by how long since their trader was last read (a sweep drops a trader " ..
    "past %s days): %s; %s in all at %s traders", Text.Count(EDGES[#EDGES]), table.concat(said, ", "),
    Text.Count(all), Text.Count(held))
end

Loop.Settled("the listings' ages", function()
  if Log.On() and Memory.Pool() and Saved.World() then
    Say(Clock.Seconds())
  end
end)

GM.ListingAges = ListingAges
