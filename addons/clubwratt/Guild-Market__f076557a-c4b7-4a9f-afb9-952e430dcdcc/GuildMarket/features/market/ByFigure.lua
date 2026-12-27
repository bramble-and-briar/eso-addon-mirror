-- MarketByFigure: the order by a column's figure for the Market's rows that are no reading's (the Buy List's and
-- the Shopping List's), as the Market's reading orders its own by that column: the greater figure first where
-- `down`, the lesser first else. A row with no figure for the column (its listing no longer stands, or the item has
-- no figures) comes after every row with one, either way; of one figure, the row the list holds first.
--
--   ByFigure.Sort(rows, n, down, valueOf)
--                         sorts rows[1..n] in place: valueOf(row) the row's figure, nil where it has none. Each is
--                         asked once a row
local GM = GuildMarket

local ByFigure = {}

local values, places = {}, {}   -- by row, for one sort
local down = false

local function Before(a, b)
  local va, vb = values[a], values[b]
  if (va == false) ~= (vb == false) then
    return vb == false
  elseif va ~= vb then
    if down then
      return va > vb
    end
    return va < vb
  end
  return places[a] < places[b]
end

function ByFigure.Sort(rows, n, isDown, valueOf)
  for row in pairs(places) do
    values[row], places[row] = nil, nil
  end
  for i = 1, n do
    local row = rows[i]
    local value = valueOf(row)
    if value == nil then
      value = false
    end
    values[row], places[row] = value, i
  end
  down = isDown
  table.sort(rows, Before)
end

GM.MarketByFigure = ByFigure
