-- Record: "this many of this item, here", as numbers. One table of fields drives both forms a record takes:
--   live    three numbers a slot, each under 2^31 so the saved-variable writer's handling of large numbers never
--           matters (design-review D1): A = (id, subtype), B = (level, item type, equip type, flags), and the count
--   frozen  fixed-width base-90 text, every field in the table's order, read in place (Digits)
-- A field's `most` sets both its radix in the live number and its digits in the frozen text, so a field widened
-- here is widened in both.
--
--   Record.ID, SUBTYPE, LEVEL, ITEM_TYPE, EQUIP_TYPE, FLAGS, COUNT   field numbers, in the table's order
--   Record.MOST[f]                       the largest value field f holds
--   Record.WIDTH                         bytes of one frozen record
--   Record.ID_ONLY, BOUND, STOLEN, LONG, BRACKETS                   the flags (values to add)
--   Record.Outside(id, subtype, level, itemType, equipType) -> name, value, most | nil   the first of these fields
--                                        outside its width, for a caller to skip the record (A and B refuse it)
--   Record.A(id, subtype) -> a           Record.B(level, itemType, equipType, flags) -> b
--   Record.Field(x, f) -> value          field f of a live number (A for id and subtype, B for the rest)
--   Record.Has(b, flag) -> true|false
--   Record.Put(buf, n, a, b, count) -> n + WIDTH      the frozen record written as digits into buf
--   Record.Get(text, at) -> a, b, count               the frozen record at byte `at`, read in place
local AI = AllInventories
local Digits = AI.Digits

local Record = {}

local floor = math.floor

-- Each field: the largest value it holds, with the source of that bound, and the live number it sits in.
local FIELDS = {
  -- 3 base-90 digits, under 2^20: the highest id seen is 227,372 (air-links.txt; design-review F2 asks 20 bits)
  { name = "id", most = 728999, number = 1 },
  -- 10 bits: the highest seen is 431 (design-review F2)
  { name = "subtype", most = 1023, number = 1 },
  -- 6 bits: levels run to 50, champion ranks sit in the subtype (design-review F2)
  { name = "level", most = 63, number = 2 },
  -- one digit: ITEMTYPE_MAX_VALUE is 76 (tradinghousecategories_shared.lua:1468)
  { name = "itemType", most = 89, number = 2 },
  -- EQUIP_TYPE_MAX_VALUE is 15 (tradinghousecategories_shared.lua:1470)
  { name = "equipType", most = 15, number = 2 },
  -- the five flags below
  { name = "flags", most = 31, number = 2 },
  -- 3 digits: a bank of 960 slots of 200 holds 192,000 of one item (sizes.lua's maximum)
  { name = "count", most = 728999, number = 3 },
}

Record.ID, Record.SUBTYPE, Record.LEVEL, Record.ITEM_TYPE, Record.EQUIP_TYPE, Record.FLAGS, Record.COUNT =
  1, 2, 3, 4, 5, 6, 7

-- id-only: one item per item id (design section 3); bound and stolen: link fields 18 and 19; long: the record keeps
-- its link; brackets: the link's style digit is 1 (`|H1:`), which the console's links carry in both forms
-- (console.log: 1,224 `|H0:item:` against 28 `|H1:item:`)
Record.ID_ONLY, Record.BOUND, Record.STOLEN, Record.LONG, Record.BRACKETS = 1, 2, 4, 8, 16

local MOST, RADIX, DIV, DIGITS, OFFSET, NUMBER, READ = {}, {}, {}, {}, {}, {}, {}
do
  local width = 0
  for f = 1, #FIELDS do
    MOST[f], RADIX[f], NUMBER[f] = FIELDS[f].most, FIELDS[f].most + 1, FIELDS[f].number
    DIGITS[f], OFFSET[f] = Digits.WidthFor(MOST[f]), width
    READ[f] = Digits.Reader(DIGITS[f])
    width = width + DIGITS[f]
  end
  Record.WIDTH = width
  local below = { 1, 1, 1 }
  for f = #FIELDS, 1, -1 do
    DIV[f] = below[NUMBER[f]]
    below[NUMBER[f]] = below[NUMBER[f]] * RADIX[f]
  end
  for number = 1, 3 do
    assert(below[number] <= 2 ^ 31, "Record: live number " .. number .. " exceeds 2^31")
  end
end
Record.MOST = MOST

local function Fit(value, f)
  if value < 0 or value > MOST[f] or value ~= floor(value) then
    error("Record: " .. FIELDS[f].name .. " " .. tostring(value) .. " is outside 0.." .. MOST[f], 3)
  end
  return value * DIV[f]
end

function Record.Outside(...)
  for f = 1, 5 do
    local value = select(f, ...)
    if value < 0 or value > MOST[f] or value ~= floor(value) then
      return FIELDS[f].name, value, MOST[f]
    end
  end
end

function Record.A(id, subtype)
  return Fit(id, 1) + Fit(subtype, 2)
end

function Record.B(level, itemType, equipType, flags)
  return Fit(level, 3) + Fit(itemType, 4) + Fit(equipType, 5) + Fit(flags, 6)
end

function Record.Field(x, f)
  return floor(x / DIV[f]) % RADIX[f]
end

function Record.Has(b, flag)
  return floor(floor(b / DIV[6]) % RADIX[6] / flag) % 2 == 1
end

function Record.Put(buf, n, a, b, count)
  local put = Digits.Put
  for f = 1, #FIELDS do
    local number = NUMBER[f]
    if number == 3 then
      n = put(buf, n, count, DIGITS[f])
    else
      n = put(buf, n, floor((number == 1 and a or b) / DIV[f]) % RADIX[f], DIGITS[f])
    end
  end
  return n
end

local FIELD_COUNT = #FIELDS

function Record.Get(text, at)
  local a, b, count = 0, 0, 0
  for f = 1, FIELD_COUNT do
    local value = READ[f](text, at + OFFSET[f])
    local number = NUMBER[f]
    if number == 1 then
      a = a + value * DIV[f]
    elseif number == 2 then
      b = b + value * DIV[f]
    else
      count = value
    end
  end
  return a, b, count
end

AI.Record = Record
