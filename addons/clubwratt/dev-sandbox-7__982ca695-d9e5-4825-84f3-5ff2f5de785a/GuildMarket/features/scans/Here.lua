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
-- here moves, one log line (ui U19) and Here.MOVED, on which the Scans, if on show, are read again.
--
--   Here.Guild(now) -> guild id, 0 for none   read from his choices at the first need of a UI load
--   Here.Opened() -> true or false            whether he has opened a trader this UI load
--   Here.Learn(guildId, now, name, place, district) -> moved
--                         he opened the guild's trader (named `name`, standing at `place`, `district` whether the
--                         place names his district: Stands.Place): kept, and one log line, which also says where the
--                         game says he stands as he opens it (game/Place: the subzone, the map, the location, the
--                         zone, whether the world map is set to his place) and whether those names are the place's
--                         district by the one rule that says so (Place.Stands). True where the guild of "here" is
--                         another than it was
--   Here.MOVED           "here moved": the game's names moved here
local GM = GuildMarket
local Log = GM.Log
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
-- held.at when it was learned; held.opened whether he has opened a trader this UI load. heard: the game's names
-- as last read, for Fit during one walk of the places, then let go.
local held = { guild = nil, at = 0, opened = false }
local heard = { subzone = nil, map = nil, location = nil, own = nil }
local SCREEN, NAME = "scans", "here"
local LINE = "scans: here: he opened the trader of %s (guild %.0f), which stands %s%s; kept across UI loads "
  .. "until the next weekly change; the game says he stands in %s | %s | %s (zone %s; %s): %s"
local MOVED = "scans: here: %s the game says he stands in %s | %s | %s (zone %s; %s): here is now %s (guild %.0f), "
  .. "was %s"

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

function Here.Opened()
  return held.opened
end

-- A name of the game's as the line writes it: "none" where the game gave none, "" written as two quotes.
local function Said(name)
  return name == nil and "none" or name == "" and '""' or name
end

-- Whether the world map is set to his place, worded for the line.
local function Map(own)
  return own == true and "the world map set to his place" or own == false and "the world map set elsewhere"
    or "the world map not known"
end

-- Whether the game's names are the district of the place (Place.Stands), worded for the opening's line.
local function Agree(place, district, subzone, map, location, own)
  if not district then
    return "Smart Trader names none"
  elseif not (subzone and subzone ~= "" or map and map ~= "" or location and location ~= "") then
    return "not comparable: the game names nothing"
  end
  return Place.Stands(place, subzone, map, location, own) and "the same district"
    or "another: the game's names are not its city"
end

local function Keep(guildId, now)
  held.guild, held.at = guildId, now
  Choices.Set(SCREEN, NAME, Text.Format("%.0f %.0f", guildId, now))
end

function Here.Learn(guildId, now, name, place, district)
  local moved = held.guild ~= guildId
  held.opened = true
  Keep(guildId, now)
  local subzone, map, location, zone, own = Place.Names()
  Log.Add("ui U08", LINE, name, guildId, place or "where it is not known", place and not district and " (district not known)"
    or "", Said(subzone), Said(map), Said(location), Said(zone), Map(own),
    Agree(place, place and district, subzone, map, location, own))
  return moved
end

-- Whether a kept place is where the game's names, as last read, say he stands (Stands.Where's fit): one function,
-- made once, for every walk.
local function Fit(words)
  return Place.Stands(words, heard.subzone, heard.map, heard.location, heard.own)
end

-- The game's witness: he arrived or walked into another place (`how`, the log's words); the game's names are read
-- and here moves where they name another place of this week's traders. Nothing where no saved tree is open (the
-- facts hold no stands then).
local function Heard(how)
  if not (Loop.Loaded() and Saved.World()) then
    return
  end
  local now = Clock.Seconds()
  local was = Here.Guild(now)
  local subzone, map, location, zone, own = Place.Names()
  heard.subzone, heard.map, heard.location, heard.own = subzone, map, location, own
  local guildId, words = Stands.Where(now, Fit)
  heard.subzone, heard.map, heard.location, heard.own = nil, nil, nil, nil
  local before = was ~= 0 and Stands.Place(was, now) or nil
  if not guildId or words == before then
    return
  end
  Keep(guildId, now)
  Log.Add("ui U19", MOVED, how, Said(subzone), Said(map), Said(location), Said(zone), Map(own), words, guildId,
    before or (was ~= 0 and Text.Format("the trader of guild %.0f, its place not known", was)) or "none")
  Signal.Emit(Here.MOVED)
end

Signal.On(Loop.ARRIVED, function() Heard("as he arrived,") end)
Events.On(EVENT_ZONE_CHANGED, "here: he walked", function() Heard("as he walked into another place,") end)

GM.Here = Here
