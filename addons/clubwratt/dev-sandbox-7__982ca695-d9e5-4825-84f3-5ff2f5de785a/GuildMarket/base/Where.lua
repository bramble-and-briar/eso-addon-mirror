-- Where: the block that ends every tooltip about a listing, saying where the listing can be bought. Under the game's
-- divider line, each on its own line:
--   the zone its guild's trader stands in this week          "Deshaan"
--   the district: the city, village or landmark in the zone  "Mournhold"
--   the guild's name                                         "Blue Guild"
-- A place kept as one name alone gives that one line before the guild. A place not known this week gives the
-- guild's name and, dim, UNKNOWN: last week's place is never shown, since a guild's trader moves at every weekly
-- change (the facts keep it; they hand none over once the week it was noted for has ended).
--
--   Where.Add(add, page, guild, place)
--        add    a tooltip's add(text, divided) (game/Tooltips.Lines): the block's lines, the first asking for the
--               divider above it
--        page   the page the tooltip is on, as the log names it ("market", "buy list", "trader listings")
--        guild  the guild's name; nil or "" where it is not known (no line)
--        place  where the guild's trader stands this week as the facts keep it (facts/Stands.Place): "District,
--               Zone" as capture's Placing.Words writes it, or one name; nil where it is not known
--   Parts(place), local -> zone, district  that text read back: the zone after its last ", " and the district
--               before it; the one name as the zone, and no district
--
-- The first block on each page in a UI load writes one line under "ui": the page, which of the zone, the district
-- and the guild were known, and whether the divider was drawn. What a laying costs: the zone and the district cut
-- from the kept text, two short strings; every other line is a text already held. Kept between layings: the pages
-- already written in the log, one entry each.
local GM = GuildMarket
local Log = GM.Log
local Colours = GM.Colours

local Where = {}

local UNKNOWN = Colours.Dim("Place this week not known")

local find, sub = string.find, string.sub

local logged = {}               -- by page: true once its first block was written in the log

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

local function Known(value)
  return value and "known" or "not known"
end

function Where.Add(add, page, guild, place)
  local zone, district
  if place and place ~= "" then
    zone, district = Parts(place)
  end
  if guild == "" then
    guild = nil
  end
  local first = zone or guild or UNKNOWN
  local drawn = add(first, true)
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
  if not logged[page] then
    logged[page] = true
    Log.Add("ui U01", "where: first on %s: zone %s, district %s, guild %s; divider %s", page, Known(zone), Known(district),
      Known(guild), drawn and "drawn" or "not drawn")
  end
end

GM.Where = Where
