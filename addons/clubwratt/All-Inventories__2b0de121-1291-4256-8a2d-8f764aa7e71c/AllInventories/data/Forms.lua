-- Forms: one place's saved table in its two forms (design section 5), how to read either, and how a frozen
-- form is built aside so that it can be swapped in with one assignment.
--
--   live    { kind, owner, n, a = {}, b = {}, c = {}, l = {} }  by slot (1..n, empty slots absent): the record's
--           numbers A and B, its count, and its link when long (Record)
--   listed  the live form by listing, plus price = {}, expires = {}, seen = {} (a guild's own listings)
--   frozen  { kind, owner, blocks = { text, ... }, links = { link, ... } }: records of Record.WIDTH bytes in texts
--           of at most Digits.LONGEST bytes, and the long records' links in record order
--
--   Forms.NewLive(kind, owner) -> t;  Forms.NewListed(kind, owner) -> t
--   Forms.IsFrozen(t) -> true|false
--   Forms.ReadBegin(cursor);  Forms.ReadNext(t, cursor) -> slot, a, b, count, link | nil when read whole
--        cursor is the reader's own table, reused; for a frozen place `slot` is the record's number
--   Forms.BuildBegin(builder);  Forms.BuildPut(builder, a, b, count, link);  Forms.BuildEnd(builder, kind, owner)
--        -> t: a frozen form built in the builder's own buffer (one table, reused while it is there: its owner
--        lets builder.buf go at its job's end); makes one text a block, one table for the blocks and one for the links
local AI = AllInventories
local Record, Digits = AI.Record, AI.Digits

local Forms = {}

local Get, Has, LONG, WIDTH = Record.Get, Record.Has, Record.LONG, Record.WIDTH

function Forms.NewLive(kind, owner)
  return { kind = kind, owner = owner, n = 0, a = {}, b = {}, c = {}, l = {} }
end

function Forms.NewListed(kind, owner)
  return { kind = kind, owner = owner, n = 0, a = {}, b = {}, c = {}, l = {}, price = {}, expires = {}, seen = {} }
end

function Forms.IsFrozen(t)
  return t.blocks ~= nil
end

function Forms.ReadBegin(cursor)
  cursor.slot, cursor.block, cursor.at, cursor.link = 0, 1, 1, 0
end

local function ReadFrozen(t, cursor)
  local blocks = t.blocks
  local text = blocks[cursor.block]
  while text and cursor.at > #text do
    cursor.block, cursor.at = cursor.block + 1, 1
    text = blocks[cursor.block]
  end
  if not text then
    return nil
  end
  local a, b, count = Get(text, cursor.at)
  cursor.at, cursor.slot = cursor.at + WIDTH, cursor.slot + 1
  local link
  if Has(b, LONG) then
    cursor.link = cursor.link + 1
    link = t.links[cursor.link]
  end
  return cursor.slot, a, b, count, link
end

function Forms.ReadNext(t, cursor)
  if t.blocks then
    return ReadFrozen(t, cursor)
  end
  local a = t.a
  local slot = cursor.slot + 1
  while slot <= t.n and not a[slot] do
    slot = slot + 1
  end
  cursor.slot = slot
  if slot > t.n then
    return nil
  end
  return slot, a[slot], t.b[slot], t.c[slot], t.l[slot]
end

function Forms.BuildBegin(builder)
  builder.buf = builder.buf or {}
  builder.n, builder.blocks, builder.links = 0, {}, {}
end

local function Flush(builder)
  local blocks = builder.blocks
  blocks[#blocks + 1] = Digits.Text(builder.buf, 1, builder.n)
  builder.n = 0
end

function Forms.BuildPut(builder, a, b, count, link)
  if builder.n + WIDTH > Digits.LONGEST then
    Flush(builder)
  end
  builder.n = Record.Put(builder.buf, builder.n, a, b, count)
  if link then
    local links = builder.links
    links[#links + 1] = link
  end
end

function Forms.BuildEnd(builder, kind, owner)
  if builder.n > 0 then
    Flush(builder)
  end
  local t = { kind = kind, owner = owner, blocks = builder.blocks, links = builder.links }
  builder.blocks, builder.links = nil, nil
  return t
end

AI.Forms = Forms
