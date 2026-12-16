-- Items: each item once, numbered for the session, and the one place that decides whether two records are the same
-- item (design section 3). Nothing here is saved.
--
--   dense, by item number:   A[n], B[n]       the record numbers the item was first met with (Record)
--   sparse:                  link[n]          the link, for a long item only
--                            nextOfId[n]      the next item sharing n's id, for an item that has one
--   firstOfId[itemId]        the first item of that id: the one hash
--
--   Items.Reset()
--   Items.Of(a, b, link) -> n        the item of a record (link: the record's link when long, else nil); numbered
--                                    here when new. A new long item keeps the link it was given and makes nothing.
--   Items.Find(link) -> n | nil      a reader's way in: writes nothing, makes nothing; nil when no item of the id
--   Items.FindById(itemId) -> n | nil
--   Items.Count() -> numbered items (an item emptied everywhere keeps its number: design section 6)
--   Items.A(n), Items.B(n) -> numbers;  Items.LongLink(n) -> link | nil
--   Items.Link(n) -> link            the link as captured, or rebuilt exactly when compact (one string)
--
-- Identity: an id-only item is one item per id; any other is one item per link compared with fields 18 to 20
-- skipped (Link.Same), a compact record standing for the link its numbers rebuild.
local AI = AllInventories
local Record, Link = AI.Record, AI.Link

local Items = {}

local Field, Has = Record.Field, Record.Has
local ID, SUBTYPE, LEVEL, FLAGS = Record.ID, Record.SUBTYPE, Record.LEVEL, Record.FLAGS
local ID_ONLY, BOUND, STOLEN, BRACKETS = Record.ID_ONLY, Record.BOUND, Record.STOLEN, Record.BRACKETS
local Same, SameAsCompact = Link.Same, Link.SameAsCompact

local A, B, link, nextOfId, firstOfId, count = {}, {}, {}, {}, {}, 0

function Items.Reset()
  A, B, link, nextOfId, firstOfId, count = {}, {}, {}, {}, {}, 0
end

-- Item n is the item of the record (a, b, recordLink), which shares n's id.
local function Matches(n, a, b, recordLink)
  local bn = B[n]
  if Has(bn, ID_ONLY) or Has(b, ID_ONLY) then
    return true
  end
  local own = link[n]
  if own and recordLink then
    return Same(own, recordLink)
  elseif own then
    return SameAsCompact(own, Field(a, SUBTYPE), Field(b, LEVEL))
  elseif recordLink then
    return SameAsCompact(recordLink, Field(A[n], SUBTYPE), Field(bn, LEVEL))
  end
  return Field(a, SUBTYPE) == Field(A[n], SUBTYPE) and Field(b, LEVEL) == Field(bn, LEVEL)
end

function Items.Of(a, b, recordLink)
  local id = Field(a, ID)
  local first = firstOfId[id]
  local n = first
  while n do
    if Matches(n, a, b, recordLink) then
      return n
    end
    n = nextOfId[n]
  end
  count = count + 1
  A[count], B[count], link[count], nextOfId[count] = a, b, recordLink, first
  firstOfId[id] = count
  return count
end

-- A probe is a link alone: no record numbers (0, 0: not id-only by itself), so Matches compares it as a record's
-- link, by the one identity rule.
function Items.Find(probe)
  local id = Link.Id(probe)
  local n = id and firstOfId[id]
  while n do
    if Matches(n, 0, 0, probe) then
      return n
    end
    n = nextOfId[n]
  end
  return nil
end

function Items.FindById(itemId)
  return firstOfId[itemId]
end

function Items.Count()
  return count
end

function Items.A(n)
  return A[n]
end

function Items.B(n)
  return B[n]
end

function Items.LongLink(n)
  return link[n]
end

function Items.Link(n)
  local own = link[n]
  if own then
    return own
  end
  local a, b = A[n], B[n]
  return Link.Rebuild(Field(a, ID), Field(a, SUBTYPE), Field(b, LEVEL), Has(b, BOUND) and 1 or 0,
    Has(b, STOLEN) and 1 or 0, Has(b, BRACKETS) and 1 or 0)
end

-- For the instruments of design section 11 (what is held at rest): every table this module holds.
function Items.Held(into)
  into.itemA, into.itemB, into.itemLink, into.nextOfId, into.firstOfId = A, B, link, nextOfId, firstOfId
end

AI.Items = Items
