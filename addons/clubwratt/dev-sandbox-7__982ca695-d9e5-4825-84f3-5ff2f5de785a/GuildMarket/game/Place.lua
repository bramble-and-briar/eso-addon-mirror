-- Place: where the game says the player stands, in the game's own names, read when asked and kept nowhere; and the
-- one rule that says whether a kept place is where those names say he stands.
--
--   Place.Names() -> subzone, map, location, zone, own
--                        GetPlayerActiveSubzoneName(), GetMapName(), GetPlayerLocationName() and
--                        GetPlayerActiveZoneName(), each the game's raw text (its marks, such as "^N", kept; "" where
--                        the game names nothing), nil where the function is absent, throws or gives no text; and own,
--                        DoesCurrentMapMatchMapForPlayerLocation(): true where the world map is set to the map of
--                        where he stands, false where it is set to another, nil where the function is absent or
--                        throws. The five are public in the game's documentation. GetPlayerLocationName is the map
--                        the player stands in (the game's gamepad screens show it as his place); GetMapName is the
--                        map the world map is set to, which the game sets to his own as the world map shows and
--                        each second while it shows, unless he chose another there (worldmap.lua:1442-1450,
--                        1651-1661), and leaves as it was once the map is hidden: so it names his place only where
--                        own is true. Nothing here sets the map
--   Place.Stands(words, subzone, map, location, own) -> size or nil
--                        whether the kept place `words` ("City, Zone": Stands' words of a district) is where the
--                        game's names say he stands: the map names its city, read only where own is true (a map he
--                        chose on the world map names another place); or the subzone or the location is its city or
--                        a spot inside it named after it, the city and a space first ("Mournhold Wayshrine",
--                        "Wayrest Palace District": names in his exports as he opened traders). Each name is read up
--                        to its first "^" (the marks of gender and number that follow it are left out, as the
--                        game's formatting zo_strformat shows a name) or ",", the city up to its first ","; case
--                        ignored (the English map title is "<<t:1>>", title case). The city's length where they
--                        do, so that the longest of several kept places wins ("Mournhold Outlaws Refuge" over
--                        "Mournhold"); nil where none does. Compared byte by byte: no text is made
local GM = GuildMarket

local Place = {}

local byte, find = string.byte, string.find
local SPACE = 32                             -- the byte between a city's name and a spot named after it
local LOWER_A, LOWER_Z, CASE = 97, 122, 32   -- the ASCII lower-case letters, and their distance from the upper

local function Name(name)
  local asked, text = pcall(_G[name])
  return asked and type(text) == "string" and text or nil
end

local function Own()
  local asked, own = pcall(_G.DoesCurrentMapMatchMapForPlayerLocation)
  if asked and type(own) == "boolean" then
    return own
  end
  return nil
end

function Place.Names()
  return Name("GetPlayerActiveSubzoneName"), Name("GetMapName"), Name("GetPlayerLocationName"),
    Name("GetPlayerActiveZoneName"), Own()
end

local function Length(text)
  return (find(text, "[,^]") or #text + 1) - 1
end

local function Upper(b)
  return b >= LOWER_A and b <= LOWER_Z and b - CASE or b
end

-- Whether the game's name is the city's first `size` bytes, or, where `spot`, begins with them and a space.
local function Names(name, city, size, spot)
  local whole = name and Length(name) or 0
  if whole < size or whole > size and not (spot and byte(name, size + 1) == SPACE) then
    return false
  end
  for i = 1, size do
    local a, b = byte(name, i), byte(city, i)
    if a ~= b and Upper(a) ~= Upper(b) then
      return false
    end
  end
  return true
end

function Place.Stands(words, subzone, map, location, own)
  local size = Length(words)
  if size == 0 then
    return nil
  end
  if own == true and Names(map, words, size, false) or Names(subzone, words, size, true)
    or Names(location, words, size, true) then
    return size
  end
  return nil
end

GM.Place = Place
