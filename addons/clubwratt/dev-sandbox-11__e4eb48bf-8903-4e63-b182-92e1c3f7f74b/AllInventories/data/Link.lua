-- Link: an item link's bytes, read where they lie. No normalised copy of a link is ever made: the game draws bound,
-- condition and charges from the link itself (design-review F6), so a captured link is kept as the game gave it.
--
-- A link is `|H<style>:item:<f1>:<f2>:...:<f21>|h<text>|h`; the prefix is 9 bytes, so field 1, the item id, begins
-- at byte 10 (design section 3). Fields 18 to 20 (bound, stolen, charges or condition) change over one copy's life
-- and are no part of an item's identity; neither is the style digit.
--
--   Link.Id(link) -> itemId | nil         the id, read arithmetically; nil for a link of another kind than item
--   Link.Parse(link) -> id, subtype, level, bound, stolen, style, compact
--        bound and stolen are 0 or 1 (fields 18, 19 not 0); compact is true when the numbers rebuild the link
--        exactly: fields 4 to 17, 20 and 21 are 0, 18 and 19 are 0 or 1, the style is 0 or 1, the text is empty
--   Link.Same(x, y) -> true|false         the same item: every field equal but 18 to 20
--   Link.SameAsCompact(link, subtype, level) -> true|false   the same item as a compact record of the link's id
--   Link.Rebuild(id, subtype, level, bound, stolen, style) -> link   a compact record's link, byte for byte
local AI = AllInventories
local Record = AI.Record

local Link = {}

local byte = string.byte

local BAR, COLON, ZERO, NINE, H = 124, 58, 48, 57, 104
local FIELDS = 21              -- numeric fields after `item:` in every link the console gave (air-links.txt)
local FIRST_SKIPPED, LAST_SKIPPED = 18, 20
local MOST_ID, MOST_SUBTYPE, MOST_LEVEL = Record.MOST[Record.ID], Record.MOST[Record.SUBTYPE], Record.MOST[Record.LEVEL]

function Link.Id(link)
  local c4, i, t, e, m, c9 = byte(link, 4, 9)
  if c4 ~= COLON or i ~= 105 or t ~= 116 or e ~= 101 or m ~= 109 or c9 ~= COLON then
    return nil
  end
  local id, pos = 0, 10
  local c = byte(link, pos)
  while c and c >= ZERO and c <= NINE do
    id = id * 10 + c - ZERO
    pos = pos + 1
    c = byte(link, pos)
  end
  return id
end

-- One field read from `pos`: its value, the byte that ended it, where that byte is, and whether the field is
-- written the one way a number rebuilds it (digits only, no leading zero).
local function ReadField(link, pos)
  local value, first, digits, plain = 0, nil, 0, true
  local c = byte(link, pos)
  while c and c ~= COLON and c ~= BAR do
    if c >= ZERO and c <= NINE then
      value = value * 10 + c - ZERO
      digits = digits + 1
      first = first or c
    else
      plain = false
    end
    pos = pos + 1
    c = byte(link, pos)
  end
  return value, c, pos, plain and digits > 0 and (digits == 1 or first ~= ZERO)
end

function Link.Parse(link)
  local style = (byte(link, 3) or 0) - ZERO
  local compact = style == 0 or style == 1
  local id, subtype, level, bound, stolen = 0, 0, 0, 0, 0
  local pos, field, ender = 10, 0, nil
  repeat
    local value, plain
    value, ender, pos, plain = ReadField(link, pos)
    field = field + 1
    compact = compact and plain
    if field == 1 then
      id = value
    elseif field == 2 then
      subtype = value
    elseif field == 3 then
      level = value
    elseif field == 18 or field == 19 then
      compact = compact and value <= 1
      if field == 18 then bound = value > 0 and 1 or 0 else stolen = value > 0 and 1 or 0 end
    elseif value ~= 0 then
      compact = false
    end
    pos = pos + 1
  until ender ~= COLON
  local a, b, c, d = byte(link, pos - 1, pos + 2)
  compact = compact and field == FIELDS and a == BAR and b == H and c == BAR and d == H and pos + 2 == #link
    and id <= MOST_ID and subtype <= MOST_SUBTYPE and level <= MOST_LEVEL
  return id, subtype, level, bound, stolen, style, compact
end

-- Steps from `pos` to the byte that ends its field.
local function FieldEnd(link, pos)
  local c = byte(link, pos)
  while c and c ~= COLON and c ~= BAR do
    pos = pos + 1
    c = byte(link, pos)
  end
  return pos, c
end

function Link.Same(x, y)
  local i, j, field = 10, 10, 1
  while true do
    local cx, cy
    if field >= FIRST_SKIPPED and field <= LAST_SKIPPED then
      i, cx = FieldEnd(x, i)
      j, cy = FieldEnd(y, j)
    else
      cx, cy = byte(x, i), byte(y, j)
      while cx == cy and cx and cx ~= COLON and cx ~= BAR do
        i, j = i + 1, j + 1
        cx, cy = byte(x, i), byte(y, j)
      end
      if cx ~= cy then
        return false
      end
    end
    if cx ~= COLON or cy ~= COLON then
      return cx == cy
    end
    i, j, field = i + 1, j + 1, field + 1
  end
end

function Link.SameAsCompact(link, subtype, level)
  local pos, field, ender = 10, 0, nil
  repeat
    local value
    value, ender, pos = ReadField(link, pos)
    field = field + 1
    if field == 2 then
      if value ~= subtype then return false end
    elseif field == 3 then
      if value ~= level then return false end
    elseif field > 3 and (field < FIRST_SKIPPED or field > LAST_SKIPPED) and value ~= 0 then
      return false
    end
    pos = pos + 1
  until ender ~= COLON
  return field == FIELDS
end

local MIDDLE = string.rep(":0", FIRST_SKIPPED - 4) .. ":"

function Link.Rebuild(id, subtype, level, bound, stolen, style)
  return "|H" .. style .. ":item:" .. id .. ":" .. subtype .. ":" .. level .. MIDDLE .. bound .. ":" .. stolen
    .. ":0:0|h|h"
end

AI.Link = Link
