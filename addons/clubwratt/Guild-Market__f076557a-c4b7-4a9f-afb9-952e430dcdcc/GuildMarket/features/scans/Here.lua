-- Here: the district he stands in, which the Scans call "here" (TraderRows: the traders of its place stand first),
-- one fact with one owner. Two witnesses speak to it, and the later holds it:
--   - a trader he opens at its stall (Here.Learn, through TraderRows.Here): its place, or, where its place names no
--     district, that trader alone;
--   - the game's names for where he stands (game/Place), read as he arrives (Loop.ARRIVED: a UI load, the end of a
--     loading screen) and as he walks into another zone or subzone (EVENT_ZONE_CHANGED): the place of this week's
--     traders that Place.Stands, the one rule, says they name (Stands.Where). It speaks only where they name such a
--     place and it is another than the place of the guild of here: in the wilds, a house, a dungeon or a city with no
--     trader on record this week here stays as it was, and where the game agrees with the trader he opened, that
--     trader holds it.
-- Either way here is kept as a guild, with when it was learned, in his choices (Choices, screen "scans", name
-- "here": "<guild id> <seconds>") across UI loads, and let go at the first need after a weekly change of traders
-- has passed since (Stands.Began), since the guild may stand elsewhere then.
-- As he moves: five of the game's answers read and compared with the places kept byte by byte, no text made; where
-- here moves, Here.MOVED, on which the Scans, if on show, are read again.
--
--   Here.Guild(now) -> guild id, 0 for none   read from his choices at the first need of a UI load
--   Here.Learn(guildId, now) -> moved
--                         he opened the guild's trader: kept. True where the guild of "here" is another than it was
--   Here.MOVED           "here moved": the game's names moved here
local GM = GuildMarket
local Text = GM.Text
local Clock = GM.Clock
local Signal = GM.Signal
local Events = GM.Events
local Loop = GM.Loop
local Saved = GM.Saved
local Stands = GM.Stands
local Place = GM.Place
local Choices = GM.Choices

local Here = {}

Here.MOVED = "here moved"
Signal.Declare(Here.MOVED)

-- held.guild is the guild of "here" (0 none; nil until his choices are read, at the first need of a UI load) and
-- held.at when it was learned. heard: the game's names
-- as last read, for Fit during one walk of the places, then let go.
local held = { guild = nil, at = 0 }
local heard = { subzone = nil, map = nil, location = nil, own = nil }
local SCREEN, NAME = "scans", "here"

function Here.Guild(now)
  if held.guild == nil then
    local kept = Choices.Get(SCREEN, NAME, nil)
    local guildId, at = nil, nil
    if type(kept) == "string" then
      guildId, at = string.match(kept, "^([0-9]+) ([0-9]+)$")
    end
    held.guild, held.at = tonumber(guildId) or 0, tonumber(at) or 0
  end
  local began = held.guild ~= 0 and Stands.Began(now)
  if began and held.at < began then
    held.guild, held.at = 0, 0
    Choices.Set(SCREEN, NAME, nil)
  end
  return held.guild
end

local function Keep(guildId, now)
  held.guild, held.at = guildId, now
  Choices.Set(SCREEN, NAME, Text.Format("%.0f %.0f", guildId, now))
end

function Here.Learn(guildId, now)
  local moved = held.guild ~= guildId
  Keep(guildId, now)
  return moved
end

-- Whether a kept place is where the game's names, as last read, say he stands (Stands.Where's fit): one function,
-- made once, for every walk.
local function Fit(words)
  return Place.Stands(words, heard.subzone, heard.map, heard.location, heard.own)
end

-- The game's witness: he arrived or walked into another place; the game's names are read
-- and here moves where they name another place of this week's traders. Nothing where no saved tree is open (the
-- facts hold no stands then).
local function Heard()
  if not (Loop.Loaded() and Saved.World()) then
    return
  end
  local now = Clock.Seconds()
  local was = Here.Guild(now)
  local subzone, map, location, _, own = Place.Names()
  heard.subzone, heard.map, heard.location, heard.own = subzone, map, location, own
  local guildId, words = Stands.Where(now, Fit)
  heard.subzone, heard.map, heard.location, heard.own = nil, nil, nil, nil
  local before = was ~= 0 and Stands.Place(was, now) or nil
  if not guildId or words == before then
    return
  end
  Keep(guildId, now)
  Signal.Emit(Here.MOVED)
end

Signal.On(Loop.ARRIVED, Heard)
Events.On(EVENT_ZONE_CHANGED, "here: he walked", Heard)

GM.Here = Here
