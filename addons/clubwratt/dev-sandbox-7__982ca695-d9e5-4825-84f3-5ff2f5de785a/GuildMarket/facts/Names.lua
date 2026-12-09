-- Names: the items found by words typed into a search box.
--
--   Names.Match(words, out) -> n   fills `out` with the items whose names hold every word, in any case: the
--                                  item texts are searched block by block for the first word (Items.Seek and
--                                  Items.Hit), and each text found is held to the other words. A folded item
--                                  is left out. 0 where no word was typed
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

GM.Names = Names
