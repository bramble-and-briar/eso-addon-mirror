-- TableSections: how a table's rows fall into sections, for ui/Table.lua (the triggers' jump, the cursor passing a
-- heading) and ui/TableDraw.lua (a heading's words, a group's line). A view divides its rows one of two ways
-- (Views.Declare's marks):
--   heading(row, place)   a heading row's words: a row the reading hands over like any other, drawn as its words
--                         across the row, passed over by the cursor; its section is the rows under it
--   group(row, place)     the group a row belongs to (any value, nil for none): where it differs from the group of
--                         the row above, a line is drawn along the top of the row and a new section begins at it.
--                         No row is added and the cursor passes over nothing
-- A section begins at a row that is no heading and has a heading just above it, or a line, and at the table's
-- first row where that is no heading.
--
--   TableSections.Heading(tbl, row)     the heading's words of a row; nil for a row that is none
--   TableSections.Rest(tbl, at, dir)    the first place at or past `at`, going `dir`, whose row is no heading; 0
--   TableSections.Line(tbl, at)         whether a line is drawn along the top of the row at `at`
--   TableSections.Next(tbl, from, dir)  the first row of the section the triggers go to from the place `from` (0
--                                       for the headers): down, the next section's; up, its own section's or,
--                                       already there, the one before's. 0 for none
--   TableSections.Told(tbl)             one line for the export where the table's groups stand otherwise than when
--                                       last told: the rows of each group and the rows the lines sit above
local GM = GuildMarket
local Guard = GM.Guard
local Log = GM.Log

local TableSections = {}

function TableSections.Heading(tbl, row)
  if not tbl.headingOf or row == nil then
    return nil
  end
  local ran, text = Guard.Call("a heading of the table", tbl.headingOf, row, tbl.place)
  return ran and text or nil
end

local Heading = TableSections.Heading

function TableSections.Rest(tbl, at, dir)
  while at >= 1 and at <= tbl.count do
    if not Heading(tbl, tbl.list[at]) then
      return at
    end
    at = at + dir
  end
  return 0
end

local function Group(tbl, row)
  local ran, group = Guard.Call("a group of the table", tbl.groupOf, row, tbl.place)
  return ran and group or nil
end

function TableSections.Line(tbl, at)
  return tbl.groupOf ~= nil and at > 1 and at <= tbl.count and Group(tbl, tbl.list[at]) ~= Group(tbl, tbl.list[at - 1])
end

-- Whether a section begins at the place `at`.
local function Begins(tbl, at)
  local row = tbl.list[at]
  if Heading(tbl, row) then
    return false
  end
  return at == 1 or Heading(tbl, tbl.list[at - 1]) ~= nil or TableSections.Line(tbl, at)
end

function TableSections.Next(tbl, from, dir)
  if dir > 0 then
    for at = from + 1, tbl.count do
      if Begins(tbl, at) then
        return at
      end
    end
    return 0
  end
  local own = 0
  for at = math.min(from, tbl.count), 1, -1 do
    if Begins(tbl, at) then
      own = at
      break
    end
  end
  if own > 0 and own < from then
    return own
  end
  for at = own - 1, 1, -1 do
    if Begins(tbl, at) then
      return at
    end
  end
  return 0
end

function TableSections.Told(tbl)
  if not tbl.groupOf then
    return
  end
  local said, first = "", 1
  for at = 2, tbl.count + 1 do
    if at > tbl.count or TableSections.Line(tbl, at) then
      said = said .. (said == "" and "" or ", a line, ") .. string.format("rows %.0f to %.0f", first, at - 1)
      first = at
    end
  end
  if said ~= tbl.groupsTold then
    tbl.groupsTold = said
    Log.Add("ui U12", "the table at %s laid its %.0f rows in groups: %s", tostring(tbl.place and tbl.place.name), tbl.count,
      said == "" and "none" or said)
  end
end

GM.TableSections = TableSections
