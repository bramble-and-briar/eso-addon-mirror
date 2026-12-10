-- Place: where the game says the player stands, in the game's own names, read when asked and kept nowhere.
--
--   Place.Names() -> subzone, map, location, zone
--                        GetPlayerActiveSubzoneName(), GetMapName(), GetPlayerLocationName() and
--                        GetPlayerActiveZoneName(), each the game's raw text (its marks, such as "^N", kept; "" where
--                        the game names nothing), nil where the function is absent, throws or gives no text. The
--                        four are public in the game's documentation, so reading their names never throws.
--                        GetPlayerLocationName is the map the player stands in (the game's gamepad screens show it
--                        as his place); GetMapName is the map the world map is set to, his own unless he chose
--                        another there since it was last shown. Nothing here sets the map
--   Place.Same(name, word) -> true or false
--                        whether the game's name names word, as the game's formatting shows a name (zo_strformat,
--                        through the engine's LocalizeString): each read up to its first "^" (the marks of gender
--                        and number that follow it are left out) or its first "," (so that a place kept as "City,
--                        Zone" is read as its city), case ignored (the English map title is "<<t:1>>", title case).
--                        False where the name is nil or "". Compared byte by byte: no text is made
local GM = GuildMarket

local Place = {}

local byte, find = string.byte, string.find

local function Name(name)
  local asked, text = pcall(_G[name])
  return asked and type(text) == "string" and text or nil
end

function Place.Names()
  return Name("GetPlayerActiveSubzoneName"), Name("GetMapName"), Name("GetPlayerLocationName"),
    Name("GetPlayerActiveZoneName")
end

local function Length(text)
  return (find(text, "[,^]") or #text + 1) - 1
end

function Place.Same(name, word)
  local size = name and Length(name) or 0
  if size == 0 or size ~= Length(word) then
    return false
  end
  for i = 1, size do
    local a, b = byte(name, i), byte(word, i)
    if a ~= b and (a >= 97 and a <= 122 and a - 32 or a) ~= (b >= 97 and b <= 122 and b - 32 or b) then
      return false
    end
  end
  return true
end

GM.Place = Place
