-- Order: the rows a table holds, put in order by a text: the order of a column sorted by its text (Views.Declare,
-- sorts = "text"). It works only on the arrays handed to it and keeps nothing.
--
--   Order.Sort(list, keys, n, down, places, scratch)   puts list[1..n] in order by keys[1..n], each key the text of
--                         the row in the same place, and keys with them: by plain bytes, A first, or Z first where
--                         down; rows of the same text keep the order they had. places and scratch are tables the
--                         caller keeps for the purpose, emptied of what this leaves in them
--   Order.At(keys, n, key, down)   where a row of that text comes among keys[1..n]: after every row of the same text
local GM = GuildMarket

local Order = {}

local sortKeys, sortDown = nil, false

local function Before(a, b)
  local ka, kb = sortKeys[a], sortKeys[b]
  if ka ~= kb then
    if sortDown then
      return ka > kb
    end
    return ka < kb
  end
  return a < b
end

function Order.Sort(list, keys, n, down, places, scratch)
  for i = 1, n do
    places[i] = i
  end
  for i = #places, n + 1, -1 do
    places[i] = nil
  end
  sortKeys, sortDown = keys, down
  table.sort(places, Before)
  sortKeys = nil
  for i = 1, n do
    scratch[i] = list[places[i]]
  end
  for i = 1, n do
    list[i], scratch[i] = scratch[i], keys[places[i]]
  end
  for i = 1, n do
    keys[i], scratch[i] = scratch[i], nil
  end
end

function Order.At(keys, n, key, down)
  local lo, hi = 1, n + 1
  while lo < hi do
    local mid = math.floor((lo + hi) / 2)
    if keys[mid] ~= key and (keys[mid] > key) ~= down then
      hi = mid
    else
      lo = mid + 1
    end
  end
  return lo
end

GM.Order = Order
