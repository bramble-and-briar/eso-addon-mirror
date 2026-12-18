-- Text: how a number is written for the player and for the log. One writer for each kind of figure, so a figure
-- reads the same wherever it shows. And the one test of whether an account name is the player's. Nothing here asks
-- the game anything.
--
--   Text.Gold(n)        gold in three figures with K and M     867, 12.3, 1.22K, 12.5K, 125K, 1.25M, -3K
--   Text.SignedGold(n)  a profit: whole gold with its sign     +12K, -3K, 0
--   Text.Count(n)       a whole number with separators         1,234,567
--   Text.Whole(n)       a whole number of any size, plain      1234567 (what "%d" cannot write past 31 bits here)
--   Text.Percent(n)     a whole percent                        15%, -13%, 0%; "" for nothing
--   Text.Span(seconds)  a span of time, compact                now, 5m, 3h, 2d
--   Text.Long(seconds)  a span as long as a listing's, compact   0m, 5m, 3h, 13d, 2w (weeks from 14 days)
--   Text.Ago(seconds)   the same in a line of words            just now, 5m ago
--   Text.Round(n)       n rounded whole, a half away from zero (a number, the rounding of gold and percents)
--   Text.Format(format, ...)  string.format that never throws; a format that cannot be filled gives its words
--   Text.SameAccount(name, account) -> true or false
--                       whether an account name the game gives (a listing's seller, a trade's buyer or seller) is
--                       `account`, the player's as GetDisplayName gives it: compared without an "@" before either
--                       and without case (A to Z as a to z), since the game's names for one account do not always
--                       agree on either (capture/History.lua met both in the guild history). No name is no one's.
--                       Makes no text: a scan asks it of every listing
--   Text.LONGEST        1,799: the most bytes one saved text may have, counted as the saved file writes it (the
--                       rule of every store, docs/ARCHITECTURE.md section 4)
--   Text.Written(text) -> bytes
--                       the bytes the saved file writes for text: each quote and backslash two. Makes no text
--   Text.Cut(text, most) -> text
--                       text cut to at most `most` bytes at a whole character (UTF-8): a character is never split.
--                       The text itself where it is no longer
--
-- A missing or unreadable number reads as 0 (Percent: as nothing). Formats here use "%.0f" for whole numbers.
local GM = GuildMarket

local Text = {}

local floor = math.floor
local format = string.format
local byte, sub, find = string.byte, string.sub, string.find

local AT, UPPER_A, UPPER_Z, TO_LOWER = 64, 65, 90, 32     -- "@", "A", "Z", and "a" - "A"

-- The console fails the whole save, every add-on's, on one saved text of 2,000 bytes or more (the corrupt-save
-- prompt; eso-addon-dev docs/console/console-facts.md, Saved variables). Whether it counts the bytes held or the
-- bytes the file writes (a quote or a backslash as two) is not known, so a text is counted as written, the longer.
-- 201 bytes are left under 2,000 for what the console's count may hold beside the text that is not known (the
-- quotes around it, a line's end); a text of 1,794 bytes saved and loaded back on his console (D04, 2026-12-16).
Text.LONGEST = 1799

-- The same as string.format, for a line that must not be lost to its format: with no values the format is the
-- text; where the values do not fit the format, the format and the values are joined with spaces.
function Text.Format(text, ...)
  local count = select("#", ...)
  if count == 0 then
    return tostring(text)
  end
  local filled, result = pcall(format, text, ...)
  if filled then
    return result
  end
  local words = tostring(text)
  for i = 1, count do
    words = words .. " " .. tostring((select(i, ...)))
  end
  return words
end

function Text.SameAccount(name, account)
  if type(name) ~= "string" or type(account) ~= "string" then
    return false
  elseif name == account then
    return name ~= "" and name ~= "@"
  end
  local i = byte(name, 1) == AT and 1 or 0         -- (where each begins past its "@")
  local j = byte(account, 1) == AT and 1 or 0
  local n = #name - i
  if n < 1 or n ~= #account - j then
    return false
  end
  for k = 1, n do
    local a, b = byte(name, i + k), byte(account, j + k)
    if a ~= b then
      if a >= UPPER_A and a <= UPPER_Z then
        a = a + TO_LOWER
      end
      if b >= UPPER_A and b <= UPPER_Z then
        b = b + TO_LOWER
      end
      if a ~= b then
        return false
      end
    end
  end
  return true
end

function Text.Written(text)
  local n, at = #text, find(text, "[\"\\]")
  while at do
    n, at = n + 1, find(text, "[\"\\]", at + 1)
  end
  return n
end

-- The cut goes before the character that the byte past `most` belongs to: back over UTF-8's continuation bytes
-- (128 to 191) to the byte that begins it.
function Text.Cut(text, most)
  if #text <= most then
    return text
  end
  local at = most + 1
  while at > 1 and byte(text, at) >= 128 and byte(text, at) < 192 do
    at = at - 1
  end
  return sub(text, 1, at - 1)
end

function Text.Round(n)
  if n < 0 then
    local whole = floor(-n + 0.5)
    return whole == 0 and 0 or -whole
  end
  return floor(n + 0.5)
end

function Text.Whole(n)
  return format("%.0f", floor((tonumber(n) or 0) + 0.5))
end

-- The digits of Whole, a comma before each group of three counted from the right.
function Text.Count(n)
  local digits = Text.Whole(n)
  local sign = ""
  if string.sub(digits, 1, 1) == "-" then
    sign, digits = "-", string.sub(digits, 2)
  end
  if string.find(digits, "[^0-9]") then
    return sign .. digits
  end
  local first = (#digits - 1) % 3 + 1
  local out = string.sub(digits, 1, first)
  for at = first + 1, #digits, 3 do
    out = out .. "," .. string.sub(digits, at, at + 2)
  end
  return sign .. out
end

-- Gold from 1,000: three significant figures of thousands (K) or millions (M). The size is rounded to the step
-- of its last figure shown, a half up; a figure that rounds up to a thousand thousands is written in millions.
local function LargeGold(size)
  local unit, letter = 1000, "K"
  if size >= 1000000 then
    unit, letter = 1000000, "M"
  end
  local value = size / unit
  local decimals = value < 10 and 2 or value < 100 and 1 or 0
  local step = unit / 10 ^ decimals
  local steps = floor(size / step + 0.5)
  if steps * step >= 1000 * unit and unit < 1000000 then
    unit, letter, decimals = 1000000, "M", 2
  end
  return format("%." .. decimals .. "f", steps * step / unit) .. letter
end

-- Under 1,000 gold is written whole from 100 and where it is whole, else with one decimal. Trailing zeros of a
-- decimal are dropped (1.20K is 1.2K, 50.0K is 50K). The sign is the figure's own, and a figure that rounds to
-- nothing reads "0" with no sign.
function Text.Gold(n)
  n = tonumber(n) or 0
  local size = math.abs(n)
  local text
  if size >= 999.5 then
    text = LargeGold(size)
  elseif size >= 99.95 or size == floor(size) then
    text = format("%.0f", floor(size + 0.5))
  else
    text = format("%.1f", floor(size * 10 + 0.5) / 10)
  end
  text = string.gsub(text, "(%.[0-9]-)0+(%a?)$", "%1%2")
  text = string.gsub(text, "%.(%a?)$", "%1")
  if text == "0" then
    return "0"
  end
  return (n < 0 and "-" or "") .. text
end

function Text.SignedGold(n)
  local whole = Text.Round(tonumber(n) or 0)
  local text = Text.Gold(whole)
  if whole > 0 and text ~= "0" then
    return "+" .. text
  end
  return text
end

function Text.Percent(n)
  n = tonumber(n)
  if not n then
    return ""
  end
  return Text.Count(Text.Round(n)) .. "%"
end

-- Under a minute "now"; minutes to an hour; hours to two days; then days. Each is cut down to a whole.
function Text.Span(seconds)
  seconds = math.max(0, tonumber(seconds) or 0)
  if seconds < 60 then
    return "now"
  elseif seconds < 3600 then
    return format("%.0fm", floor(seconds / 60))
  elseif seconds < 2 * 86400 then
    return format("%.0fh", floor(seconds / 3600))
  end
  return format("%.0fd", floor(seconds / 86400))
end

function Text.Long(seconds)
  seconds = math.max(0, tonumber(seconds) or 0)
  if seconds < 60 then
    return "0m"
  elseif seconds >= 14 * 86400 then
    return format("%.0fw", floor(seconds / (7 * 86400)))
  end
  return Text.Span(seconds)
end

function Text.Ago(seconds)
  local span = Text.Span(seconds)
  if span == "now" then
    return "just now"
  end
  return span .. " ago"
end

GM.Text = Text
