-- Where: the block that ends every tooltip about a listing, saying where the listing can be bought. Under the game's
-- divider line, each on its own line:
--   the zone its guild's trader stands in this week          "Deshaan"
--   the district: the city, village or landmark in the zone  "Mournhold"
--   the guild's name                                         "Blue Guild"
-- A place kept as one name alone gives that one line before the guild. A place not known this week gives the
-- guild's name and, dim, UNKNOWN: last week's place is never shown, since a guild's trader moves at every weekly
-- change (the facts keep it; they hand none over once the week it was noted for has ended).
--
--   Where.Add(add, guild, place)
--        add    a tooltip's add(text, divided) (game/Tooltips.Lines): the block's lines, the first asking for the
--               divider above it
--        guild  the guild's name; nil or "" where it is not known (no line)
--        place  where the guild's trader stands this week as the facts keep it (facts/Stands.Place): "District,
--               Zone" as capture's Placing.Words writes it, or one name; nil where it is not known
--   Parts(place), local -> zone, district  that text read back: the zone after its last ", " and the district
--               before it; the one name as the zone, and no district
--
-- What a laying costs: the zone and the district cut from the kept text, two short strings; every other line is a text
-- already held. Nothing is kept between layings.
local GM = GuildMarket
local Colours = GM.Colours

local Where = {}

local UNKNOWN = Colours.Dim("Place this week not known")

local find, sub = string.find, string.sub

local function Parts(place)
  local at, last = 0, 0
  repeat
    last = at
    at = find(place, ", ", at + 1, true)
  until not at
  if last == 0 then
    return place, nil
  end
  return sub(place, last + 2), sub(place, 1, last - 1)
end

function Where.Add(add, guild, place)
  local zone, district
  if place and place ~= "" then
    zone, district = Parts(place)
  end
  if guild == "" then
    guild = nil
  end
  local first = zone or guild or UNKNOWN
  add(first, true)
  if zone then
    if district then
      add(district)
    end
    if guild then
      add(guild)
    end
  elseif guild then
    add(UNKNOWN)
  end
end

GM.Where = Where
