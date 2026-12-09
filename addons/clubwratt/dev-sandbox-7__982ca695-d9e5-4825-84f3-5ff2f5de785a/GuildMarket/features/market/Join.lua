-- MarketJoin: the join of a reading of the engine's to the rows of the screen's table. The engine tells which
-- positions of its order hold other rows than before (engine/Rows.lua); the table takes rows one at a time, added
-- at the end, placed at a position or taken away (ui/Views.lua). The join keeps the list of rows it handed the
-- table, in order, and at each telling hands over only what differs: a row that came late is placed, a row that
-- moved is placed again, a row that fell off the end is taken away, and a row that stands where it stood is not
-- touched. A row newly handed over is also said changed, since the table words a row it still shows of the ask
-- before only when told to. A row is the item's number; its columns are read through its slot in the reading's holder.
--
--   Join.New() -> J               the join of one place
--   Join.Take(J, rows, R, from, to)   the taker's work: R's positions from..to hold other rows than at the
--                                 telling before. rows is the table's handle
--   Join.Swap(J, rows, R)         R is another holder, read whole for the same ask: the table's rows become its
--                                 order, and every row that stands is said changed (its figures are R's now)
--   Join.Slot(J, item)            the slot of an item's row in the holder last taken; nil where it has no row
--   Join.Count(J)                 how many rows stand
--   Join.Reset(J)                 forgets every row: the table was emptied for a new ask
--   Join.Clear(J, rows)           takes every row off the table and forgets them: the same ask is read again
--
-- Nothing here makes a table once warm: the list, the slots and the marks are kept and used again.
local GM = GuildMarket

local Join = {}

function Join.New()
  -- mine: the rows handed over, in order. slotOf: an item's slot. mark: by item, the telling that last saw it
  -- standing (nil: it has no row).
  return { mine = {}, count = 0, slotOf = {}, mark = {}, telling = 0 }
end

function Join.Slot(J, item)
  return J.slotOf[item]
end

function Join.Count(J)
  return J.count
end

function Join.Reset(J)
  local mine, slotOf, mark = J.mine, J.slotOf, J.mark
  for position = 1, J.count do
    local item = mine[position]
    slotOf[item], mark[item], mine[position] = nil, nil, nil
  end
  J.count = 0
end

function Join.Clear(J, rows)
  for position = J.count, 1, -1 do
    rows:Remove(J.mine[position])
  end
  Join.Reset(J)
end

-- The rows that stood at `from` and after and stand no more are taken away; the rest close up.
local function Drop(J, rows, from, telling)
  local mine, slotOf, mark = J.mine, J.slotOf, J.mark
  local write = from
  for position = from, J.count do
    local item = mine[position]
    if mark[item] == telling then
      mine[write] = item
      write = write + 1
    else
      rows:Remove(item)
      slotOf[item], mark[item] = nil, nil
    end
  end
  for position = write, J.count do
    mine[position] = nil
  end
  J.count = write - 1
end

function Join.Take(J, rows, R, from, to)
  local mine, slotOf, mark, order, items = J.mine, J.slotOf, J.mark, R.order, R.item
  local n = R.n
  if from > to and from > n then
    return
  end
  J.telling = J.telling + 1
  local telling = J.telling
  for position = from, n do
    local slot = order[position]
    local item = items[slot]
    slotOf[item] = slot
    if mark[item] then
      mark[item] = telling
    end
  end
  Drop(J, rows, from, telling)
  for position = from, n do
    local item = items[order[position]]
    if mine[position] ~= item then
      local came = not mark[item]
      if came then
        mark[item] = telling
        J.count = J.count + 1
      else
        -- It stands further down: taken from there.
        local at = position + 1
        while mine[at] ~= item do
          at = at + 1
        end
        table.remove(mine, at)
      end
      table.insert(mine, position, item)
      if position == J.count then
        rows:Add(item)
      else
        rows:Place(item, position)
      end
      if came then
        -- The table may still show this item's row of the ask before: its words are made anew.
        rows:Changed(item)
      end
    end
  end
end

function Join.Swap(J, rows, R)
  -- Every row is looked at again: the slots of the holder before mean nothing in this one.
  local slotOf = J.slotOf
  for position = 1, J.count do
    slotOf[J.mine[position]] = nil
  end
  Join.Take(J, rows, R, 1, R.n)
  for position = 1, J.count do
    rows:Changed(J.mine[position])
  end
end

GM.MarketJoin = Join
