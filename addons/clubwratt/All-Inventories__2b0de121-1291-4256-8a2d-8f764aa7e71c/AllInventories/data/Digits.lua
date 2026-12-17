-- Digits: whole numbers as fixed-width base-90 text, one byte a digit, the first digit the largest; read in place.
--
--   Digits.LONGEST                      1,799: the most bytes one saved text may have (the console fails a save
--                                       holding a text of about 2,000; guild-market/src/data/Digits.lua:15-17)
--   Digits.Most(width)                  the largest number `width` digits hold: 89, 8,099, 728,999, 65,609,999
--   Digits.WidthFor(most)               the fewest digits that hold `most`
--   Digits.Put(buf, n, value, width)    writes the digits as byte codes into buf[n + 1 .. n + width], returns
--                                       n + width; a value that does not fit is an error, never wrapped
--   Digits.Text(buf, from, to)          one text of the bytes buf[from .. to]
--   Digits.Get(text, at, width)         the number whose first digit is the byte at `at`; makes nothing
--   Digits.Reader(width) -> fn          fn(text, at), the same for one width, a call with no loop
--
-- A digit is one of the 90 bytes from 35 to 126 without the backslash (92) and the bar (124), so a packed text is
-- saved with nothing to escape. The scheme is Guild Market's (src/data/Digits.lua), proven on the console.
local AI = AllInventories

local Digits = {}

local byte, char, floor, concat, unpack = string.byte, string.char, math.floor, table.concat, unpack

Digits.LONGEST = 1799

-- How many values one call may carry on the console is 200 (guild-market docs/ARCHITECTURE.md); a text is made of
-- pieces of this many bytes.
local PIECE = 150

local CODE, VALUE = {}, {}
do
  local value = 0
  for code = 35, 126 do
    if code ~= 92 and code ~= 124 then
      CODE[value], VALUE[code] = code, value
      value = value + 1
    end
  end
end

local MOST = { 89, 8099, 728999, 65609999 }

function Digits.Most(width)
  return MOST[width]
end

function Digits.WidthFor(most)
  for width = 1, #MOST do
    if MOST[width] >= most then
      return width
    end
  end
  error("Digits.WidthFor: " .. tostring(most) .. " needs more than " .. #MOST .. " digits", 2)
end

function Digits.Put(buf, n, value, width)
  if value < 0 or value > MOST[width] or value ~= floor(value) then
    error("Digits.Put: " .. tostring(value) .. " does not fit " .. width .. " digit(s)", 2)
  end
  for place = n + width, n + 1, -1 do
    local rest = floor(value / 90)
    buf[place] = CODE[value - rest * 90]
    value = rest
  end
  return n + width
end

local pieces = {}

function Digits.Text(buf, from, to)
  if to < from then
    return ""
  end
  if to - from < PIECE then
    return char(unpack(buf, from, to))
  end
  local count = 0
  for at = from, to, PIECE do
    local last = at + PIECE - 1
    if last > to then
      last = to
    end
    count = count + 1
    pieces[count] = char(unpack(buf, at, last))
  end
  local text = concat(pieces, "", 1, count)
  for i = 1, count do
    pieces[i] = nil
  end
  return text
end

function Digits.Get(text, at, width)
  local value = 0
  for place = at, at + width - 1 do
    value = value * 90 + VALUE[byte(text, place)]
  end
  return value
end

local READERS = {
  function(text, at)
    return VALUE[byte(text, at)]
  end,
  function(text, at)
    local x, y = byte(text, at, at + 1)
    return VALUE[x] * 90 + VALUE[y]
  end,
  function(text, at)
    local x, y, z = byte(text, at, at + 2)
    return (VALUE[x] * 90 + VALUE[y]) * 90 + VALUE[z]
  end,
  function(text, at)
    local x, y, z, w = byte(text, at, at + 3)
    return ((VALUE[x] * 90 + VALUE[y]) * 90 + VALUE[z]) * 90 + VALUE[w]
  end,
}

function Digits.Reader(width)
  return READERS[width]
end

AI.Digits = Digits
