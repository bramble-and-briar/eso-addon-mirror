-- Digits: whole numbers as fixed-width base-90 text, one byte a digit, the first digit the largest.
--
-- Every packed record of the saved tree is made of these. A digit is one of the 90 bytes from 35 to 126 without
-- the backslash (92) and the bar (124), so a packed text is saved as it is, with nothing to escape.
--
--   Digits.Most(width)                  the largest number `width` digits hold: 89, 8,099, 728,999, 65,609,999,
--                                       5,904,899,999, 531,440,999,999 for widths 1 to 6
--   Digits.Fits(value, width)           value is a whole number from 0 to Most(width)
--   Digits.Put(buf, n, value, width)    writes the digits as bytes into buf[n + 1 .. n + width] and returns
--                                       n + width; a value that does not fit is an error, never wrapped
--   Digits.Text(buf, from, to)          the text of the bytes buf[from .. to]
--   Digits.Get(text, at, width)         the number whose first digit is the byte at `at`
--   Digits.Get1 .. Digits.Get5(text, at), Digits.Get9   the same for one width, a little faster (nine digits hold every
--                                       whole number under 2^53, and some past it, which are not exact)
--   Digits.VALUE                        a byte's value as a digit, by its code: for a reader of a whole record in one call
--                                       of string.byte, where a call a field costs too much. Read, never written
--   Digits.Same(a, i, b, j, n)          the n bytes of text a from i equal the n bytes of text b from j
--   Digits.Sum(text, at, n)             one number made of the n bytes from `at`: equal bytes give equal numbers
--
-- A writer fills a buffer (a plain array of byte codes, reused from one record to the next) and makes one text
-- of it; a reader reads the digits where they lie with string.byte. So reading makes no garbage, and writing
-- makes only the text that is kept.
local GM = GuildMarket

local Digits = {}

local byte, char, floor = string.byte, string.char, math.floor
local concat = table.concat

-- How many values one call may carry on the console is 200; a text is made of pieces of this many bytes.
local PIECE = 150

local CODE, VALUE = {}, {}    -- a digit's byte code by its value; a byte's value by its code (a stray byte is 0)
do
  local value = 0
  for code = 35, 126 do
    if code ~= 92 and code ~= 124 then
      CODE[value], VALUE[code] = code, value
      value = value + 1
    end
  end
  for code = 0, 255 do
    VALUE[code] = VALUE[code] or 0
  end
end

Digits.VALUE = VALUE

local MOST = { 89, 8099, 728999, 65609999, 5904899999, 531440999999 }

function Digits.Most(width)
  return MOST[width]
end

function Digits.Fits(value, width)
  return type(value) == "number" and value >= 0 and value <= MOST[width] and value == floor(value)
end

function Digits.Put(buf, n, value, width)
  if not Digits.Fits(value, width) then
    error("Digits.Put: " .. tostring(value) .. " does not fit " .. tostring(width) .. " digit(s)", 2)
  end
  for place = n + width, n + 1, -1 do
    local rest = floor(value / 90)
    buf[place] = CODE[value - rest * 90]
    value = rest
  end
  return n + width
end

local pieces = {}   -- reused by Text for a span too long for one call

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

function Digits.Get1(text, at)
  return VALUE[byte(text, at)]
end

function Digits.Get2(text, at)
  local a, b = byte(text, at, at + 1)
  return VALUE[a] * 90 + VALUE[b]
end

function Digits.Get3(text, at)
  local a, b, c = byte(text, at, at + 2)
  return (VALUE[a] * 90 + VALUE[b]) * 90 + VALUE[c]
end

function Digits.Get4(text, at)
  local a, b, c, d = byte(text, at, at + 3)
  return ((VALUE[a] * 90 + VALUE[b]) * 90 + VALUE[c]) * 90 + VALUE[d]
end

function Digits.Get5(text, at)
  local a, b, c, d, e = byte(text, at, at + 4)
  return (((VALUE[a] * 90 + VALUE[b]) * 90 + VALUE[c]) * 90 + VALUE[d]) * 90 + VALUE[e]
end

function Digits.Get9(text, at)
  local a, b, c, d, e, f, g, h, i = byte(text, at, at + 8)
  return ((((((((VALUE[a] * 90 + VALUE[b]) * 90 + VALUE[c]) * 90 + VALUE[d]) * 90 + VALUE[e]) * 90 + VALUE[f]) * 90
    + VALUE[g]) * 90 + VALUE[h]) * 90 + VALUE[i])
end

function Digits.Get(text, at, width)
  local value = 0
  for place = at, at + width - 1 do
    value = value * 90 + VALUE[byte(text, place)]
  end
  return value
end

function Digits.Same(a, i, b, j, n)
  for k = 0, n - 1 do
    if byte(a, i + k) ~= byte(b, j + k) then
      return false
    end
  end
  return true
end

function Digits.Sum(text, at, n)
  local sum = 0
  for place = at, at + n - 1 do
    sum = (sum * 131 + byte(text, place)) % 4294967291
  end
  return sum
end

GM.Digits = Digits
