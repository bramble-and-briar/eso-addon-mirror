-- Names: the items found by words typed into a search box.
--
--   Names.Match(words, out) -> n   fills `out` with the items whose names hold every word, in any case: the
--                                  item texts are searched block by block for the first word (Items.Seek and
--                                  Items.Hit), and each text found is held to the other words. A folded item
--                                  is left out. 0 where no word was typed
--   Names.Patterns(words, into) -> n   fills `into` with the words' patterns, as Match holds a name to them: once
--                                  for words held to many items one at a time (Holds)
--   Names.Holds(patterns, n, item)   whether the item's name, read in place, holds every one of the n patterns
--                                  (Patterns), as Match would find it; a folded item, or one with no name, never.
--                                  No garbage
local GM = GuildMarket
local Items = GM.Items

local Names = {}

local find, sub = string.find, string.sub
local patterns = {}

-- A word as a pattern that finds it in any case.
local function Pattern(word)
  local parts = {}
  for at = 1, #word do
    local c = sub(word, at, at)
    if find(c, "%a") then
      parts[at] = "[" .. string.lower(c) .. string.upper(c) .. "]"
    elseif c == "|" then
      parts[at] = ","
    elseif find(c, "%w") or string.byte(c) >= 128 then
      parts[at] = c
    else
      parts[at] = "%" .. c
    end
  end
  return table.concat(parts)
end

-- Where the name he reads ends: before the marks of grammar the game keeps after it ("iron ore^m").
local function Read(text, from, to)
  local mark = find(text, "^", from, true)
  return mark and mark <= to and mark - 1 or to
end

function Names.Match(words, out)
  local n = 0
  for word in string.gmatch(words, "%S+") do
    n = n + 1
    patterns[n] = Pattern(word)
  end
  if n == 0 then
    return 0
  end
  local count = 0
  Items.Seek(patterns[1])
  while true do
    local item, text, nameFrom, to = Items.Hit()
    if not item then
      break
    end
    local all = true
    to = Read(text, nameFrom, to)
    for w = 1, n do
      local _, z = find(text, patterns[w], nameFrom)
      if not z or z > to then
        all = false
        break
      end
    end
    if all and Items.Sort(item) ~= Items.FOLDED then
      count = count + 1
      out[count] = item
    end
  end
  return count
end

function Names.Patterns(words, into)
  local n = 0
  for word in string.gmatch(words, "%S+") do
    n = n + 1
    into[n] = Pattern(word)
  end
  for i = #into, n + 1, -1 do
    into[i] = nil
  end
  return n
end

function Names.Holds(patterns, n, item)
  if Items.Sort(item) == Items.FOLDED then
    return false
  end
  local text, from, to = Items.NameSpan(item)
  if not text or to < from then
    return false
  end
  to = Read(text, from, to)
  for w = 1, n do
    local _, z = find(text, patterns[w], from)
    if not z or z > to then
      return false
    end
  end
  return true
end

GM.Names = Names
