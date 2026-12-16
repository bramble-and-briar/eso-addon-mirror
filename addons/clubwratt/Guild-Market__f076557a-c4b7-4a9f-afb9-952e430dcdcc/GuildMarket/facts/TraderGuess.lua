-- TraderGuess: medians by town of what the traders measured, over the entries added since the set was cleared: a
-- trader's guess (the median of its town's measured traffic a listing, times its own listings) and the turnover of
-- a trader with none of its own. A town is a district as the traders' table numbers them this week (its first
-- trader's number); 0 is a trader standing alone or whose place is not known, which speaks for every town only.
--
--   TraderGuess.New() -> set      a set of entries; made once as a file loads, then cleared and refilled at each
--                                 making, so a making makes no table
--   TraderGuess.Clear(set)        lets every entry go
--   TraderGuess.Add(set, town, value)   one entry
--   TraderGuess.Make(set)         works the medians out: call once the entries are in
--   TraderGuess.Town(set, town) -> median, entries   of that town's entries; nothing where it has none (or 0)
--   TraderGuess.All(set) -> median, entries          of every entry, every town; nothing where none
local GM = GuildMarket

local TraderGuess = {}

local sort = table.sort

function TraderGuess.New()
  local set = { town = {}, value = {}, order = {}, values = {}, n = 0, mid = {}, entries = {}, made = {}, gen = 0,
    all = nil }
  local town, value = set.town, set.value
  set.before = function(a, b)
    if town[a] ~= town[b] then
      return town[a] < town[b]
    end
    return value[a] < value[b]
  end
  set.of = function(list, i)
    return value[list[i]]
  end
  return set
end

-- (A town's median stands where made[town] is the set's generation: nothing is let go, so no key is made anew.)
function TraderGuess.Clear(set)
  set.n, set.all, set.gen = 0, nil, set.gen + 1
end

function TraderGuess.Add(set, town, value)
  local n = set.n + 1
  set.n, set.town[n], set.value[n] = n, town, value
end

-- The median of list[from..to], sorted.
local function Median(list, from, to, at)
  local n = to - from + 1
  if n % 2 == 1 then
    return at(list, from + (n - 1) / 2)
  end
  return (at(list, from + n / 2 - 1) + at(list, from + n / 2)) / 2
end

local function Plain(list, i) return list[i] end

function TraderGuess.Make(set)
  local n, order, values, town, value = set.n, set.order, set.values, set.town, set.value
  for i = 1, n do
    order[i], values[i] = i, value[i]
  end
  for i = n + 1, #order do
    order[i], values[i] = nil, nil
  end
  sort(order, set.before)
  sort(values)
  set.all = n > 0 and Median(values, 1, n, Plain) or nil
  local i = 1
  while i <= n do
    local d, j = town[order[i]], i
    while j < n and town[order[j + 1]] == d do
      j = j + 1
    end
    if d > 0 then
      set.mid[d], set.entries[d], set.made[d] = Median(order, i, j, set.of), j - i + 1, set.gen
    end
    i = j + 1
  end
end

function TraderGuess.Town(set, town)
  if town and town > 0 and set.made[town] == set.gen then
    return set.mid[town], set.entries[town]
  end
  return nil
end

function TraderGuess.All(set)
  return set.all, set.n
end

GM.TraderGuess = TraderGuess
