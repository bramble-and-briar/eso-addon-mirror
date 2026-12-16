-- MarketByName: the order by name for the Market's rows that are no reading's (the Buy List's and the Shopping
-- List's, which hand the table their rows in the list's order otherwise). A row is ordered by the name it shows, as
-- the Market's reading orders its own (engine/NameOrder: case-blind, a name with no letters after every name, either
-- way); of one name the lesser level first, then the row the list holds first.
--
--   ByName.Sort(rows, n, down, nameOf, levelOf)
--                         sorts rows[1..n] in place, Z to A where `down`: nameOf(row) the name the row shows,
--                         levelOf(row) its level. Each is asked once a row
local GM = GuildMarket
local NameOrder = GM.NameOrder

local ByName = {}

local names, levels, places = {}, {}, {}   -- by row, for one sort
local down = false

local function Before(a, b)
  local na, nb = names[a], names[b]
  if (na == "") ~= (nb == "") then
    return nb == ""
  end
  local c = NameOrder.Texts(na, 1, #na, nb, 1, #nb)
  if c ~= 0 then
    return (c > 0) == down
  elseif levels[a] ~= levels[b] then
    return levels[a] < levels[b]
  end
  return places[a] < places[b]
end

function ByName.Sort(rows, n, isDown, nameOf, levelOf)
  for row in pairs(places) do
    names[row], levels[row], places[row] = nil, nil, nil
  end
  for i = 1, n do
    local row = rows[i]
    names[row], levels[row], places[row] = nameOf(row) or "", levelOf(row) or 0, i
  end
  down = isDown
  table.sort(rows, Before)
end

GM.MarketByName = ByName
