-- TableShelf: a table's store of rows and the list it keeps aside, for ui/Table.lua. A store is { list, keys, count }: the
-- table itself is one (the rows on show), its back another (the rows being gathered) and its shelf a third (the list
-- on show, kept while another view stands: tbl:Keep, tbl:Return). Stores trade places; no row is copied.
--
--   TableShelf.Clear(s)               a store's rows go
--   TableShelf.Let(tbl)               the rows on show and the back's go as their place is left, and the room of lists of
--                                     thousands with them
--   TableShelf.Keep(tbl) -> true      the list on show, with its cursor (the header's too) and window, trades places with the shelf's
--   TableShelf.Return(tbl)            the shelf's list is put back on show, with its cursor and window
local GM = GuildMarket

local TableShelf = {}

function TableShelf.Clear(s)
  s.most = math.max(s.most or 0, s.count)
  for i = 1, s.count do
    s.list[i] = nil
  end
  if s.keys then
    for i = 1, s.count do
      s.keys[i] = nil
    end
  end
  s.count = 0
end

-- (s.most, the most rows a store has held: a list is let go whose room is more than a page of a few hundred rows fills again.)
local KEPT_ROWS = 512

function TableShelf.Let(tbl)
  local back = tbl.back
  TableShelf.Clear(tbl)
  TableShelf.Clear(back)
  if tbl.most > KEPT_ROWS or back.most > KEPT_ROWS then      -- (the two trade lists: either may have the room)
    tbl.list, tbl.keys, back.list, back.keys, tbl.most, back.most = {}, tbl.keys and {}, {}, back.keys and {}, 0, 0
    tbl.order, tbl.scratch = {}, {}                          -- (what a sort by text put them in order with)
  end
end

local function Trade(tbl, shelf)
  tbl.list, shelf.list, tbl.keys, shelf.keys = shelf.list, tbl.list, shelf.keys, tbl.keys
  tbl.count, shelf.count = shelf.count, tbl.count
end

function TableShelf.Keep(tbl)
  local shelf = tbl.shelf
  shelf.cursor, shelf.top, shelf.onHeaders, shelf.headerAt = tbl.cursor, tbl.top, tbl.onHeaders, tbl.headerAt
  Trade(tbl, shelf)
  return true
end

function TableShelf.Return(tbl)
  local shelf = tbl.shelf
  TableShelf.Clear(tbl)
  Trade(tbl, shelf)
  tbl.cursor, tbl.top, tbl.onHeaders, tbl.headerAt = shelf.cursor, shelf.top, shelf.onHeaders, shelf.headerAt
end

GM.TableShelf = TableShelf
