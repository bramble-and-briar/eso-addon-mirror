-- Links: an item link's own fields, read where they lie.
--
-- An item link is "|H<style>:item:<field 1>:<field 2>: ... |h<name>|h", 21 fields in full. What an item is rests
-- on these: field 1 the item id, field 2 the subtype (it carries the quality and the champion rank), field 3
-- the level, fields 7 to 12 what a master writ asks for (0 for every other item), and field 21, where a potion
-- or a poison keeps its effects. The enchantment, the style and the rest are left out.
--
--   Links.Parse(link) -> true or false
--                               reads the link into the fields below. False (the fields then mean nothing): the
--                               text is no item link, or a field read is negative or past what a record
--                               keeps (id 728,999; subtype 2,039; level 50; the others 65,609,999)
--   Links.over, Links.overValue the name of the field that was past what a record keeps at the last Parse ("item
--                               id", "subtype", "level", "writ field", "last field") and its value; nothing
--                               where Parse refused none for that
--   Links.id, Links.subtype, Links.level
--   Links.instance              field 21; 0 where the link has fewer fields
--   Links.writ                  a list of the six writ fields
--   Links.isWrit                any of the six is not 0
--   Links.tail                  the instance is not 0 or it is a writ: the link's key tells it apart beyond its
--                               id, subtype and level
--   Links.Digest()              the digest of the link last read, for the index of forms: the id itself where
--                               there is no tail, else a hash of every field read
--   Links.DigestOf(id, subtype, level, instance, writ)
--                               the same for fields handed in (`writ`: a list of six, or nothing)
--   Links.Make(id, subtype, level, instance [, writ]) -> link
--                               a link of those fields, the others 0
--
-- Parse walks the bytes once and makes no garbage; its answer is the module's own fields, good until the next call.
local GM = GuildMarket
local KeyIndex = GM.KeyIndex

local Links = {}

local byte = string.byte

local ID_MOST, SUBTYPE_MOST, LEVEL_MOST, WIDE_MOST = 728999, 2039, 50, 65609999
local COLON, BAR, MINUS, ZERO, NINE = 58, 124, 45, 48, 57
local FIELDS = 21

Links.id, Links.subtype, Links.level, Links.instance = 0, 0, 0, 0
Links.writ = { 0, 0, 0, 0, 0, 0 }
Links.isWrit, Links.tail = false, false
Links.over, Links.overValue = nil, nil

-- The number that begins at `at`: its value (nothing where no digit stands there, or it is negative) and the place
-- of the byte after it.
local function Number(link, at)
  local c = byte(link, at)
  local negative = c == MINUS
  if negative then
    at = at + 1
    c = byte(link, at)
  end
  if not c or c < ZERO or c > NINE then
    return nil, at
  end
  local value = 0
  while c and c >= ZERO and c <= NINE do
    value = value * 10 + (c - ZERO)
    at = at + 1
    c = byte(link, at)
  end
  if negative then
    return nil, at
  end
  return value, at
end

-- Whether a field's value is one a record keeps; one past `most` is noted as Links.over.
local function Within(value, most, name)
  if value ~= nil and value > most then
    Links.over, Links.overValue = name, value
  end
  return value ~= nil and value <= most
end

-- Keeps field `n` of the link where it is one of those read. Returns false where it cannot be kept.
local function Take(n, value)
  if n == 1 then
    Links.id = value
    return Within(value, ID_MOST, "item id")
  elseif n == 2 then
    Links.subtype = value
    return Within(value, SUBTYPE_MOST, "subtype")
  elseif n == 3 then
    Links.level = value
    return Within(value, LEVEL_MOST, "level")
  elseif n >= 7 and n <= 12 then
    Links.writ[n - 6] = value
    return Within(value, WIDE_MOST, "writ field")
  elseif n == FIELDS then
    Links.instance = value
    return Within(value, WIDE_MOST, "last field")
  end
  return true
end

function Links.Parse(link)
  Links.over, Links.overValue = nil, nil
  if type(link) ~= "string" then
    return false
  end
  local h1, h2, _, c1, i1, i2, i3, i4, c2 = byte(link, 1, 9)
  if h1 ~= BAR or h2 ~= 72 or c1 ~= COLON or i1 ~= 105 or i2 ~= 116 or i3 ~= 101 or i4 ~= 109 or c2 ~= COLON then
    return false
  end
  local writ = Links.writ
  Links.subtype, Links.level, Links.instance = 0, 0, 0
  writ[1], writ[2], writ[3], writ[4], writ[5], writ[6] = 0, 0, 0, 0, 0, 0
  local at, n = 10, 0
  while true do
    local value
    value, at = Number(link, at)
    n = n + 1
    if not Take(n, value) then
      return false
    end
    local c = byte(link, at)
    if c == BAR then
      break
    elseif c ~= COLON then
      return false
    end
    at = at + 1
  end
  Links.isWrit = writ[1] + writ[2] + writ[3] + writ[4] + writ[5] + writ[6] > 0
  Links.tail = Links.instance ~= 0 or Links.isWrit
  return true
end

function Links.DigestOf(id, subtype, level, instance, writ)
  if instance == 0 and not writ then
    return id
  end
  local Mix = KeyIndex.Mix
  local h = Mix(Mix(Mix(Mix(0, id), subtype), level), instance)
  if writ then
    for i = 1, 6 do
      h = Mix(h, writ[i])
    end
  end
  return KeyIndex.Digest(h)
end

function Links.Digest()
  return Links.DigestOf(Links.id, Links.subtype, Links.level, Links.instance, Links.isWrit and Links.writ or nil)
end

function Links.Make(id, subtype, level, instance, writ)
  local fields = { id, subtype, level, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, instance or 0 }
  if writ then
    for i = 1, 6 do
      fields[6 + i] = writ[i]
    end
  end
  for i = 1, FIELDS do
    fields[i] = string.format("%.0f", fields[i])
  end
  return "|H1:item:" .. table.concat(fields, ":") .. "|h|h"
end

GM.Links = Links
