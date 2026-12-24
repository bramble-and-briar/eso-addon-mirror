-- Items: each item once. An item is a Market row; its number is its place in the list of item texts.
--
-- What a link's item is:
--   a master writ (its six fields are not all 0)          an item of its own by its whole key
--   a link whose last field is 0 and whose level is under 2   one item for its id, whatever the form (a material)
--   any other link (a gear's level, a potion's last field)    what the game answers for its id decides:
--       Items.PLAIN   one item for the id, whatever the form
--       Items.GEAR    one item for the name: every id, level, quality and trait of that name is a kind of it
--       Items.APART   an item for each key (a potion's effects, a glyph's level)
--     Facts never ask. Until the answer comes such a link is an item of its own (Items.UNKNOWN) and "item
--     unknown" (item, item id) is emitted at the step's flush; Items.Settle brings the answer. Once an id is
--     answered PLAIN or APART, and once a name is a gear name, later links of it are settled with nothing asked.
-- Each form met (an id, subtype and level; for an item by its key also the last field and the writ's fields) is
-- one of the item's kinds, numbered from 1; a kind keeps the form's quality.
--
--   Items.OfId(itemId) -> item          the item that is the id's one item (one whatever the form: a material, a
--                                       recipe); nothing where none is. Writes nothing
--   Items.Find(link) -> item, kind      for readers: the item and kind of a link, or nothing. Writes nothing
--                                       and makes no garbage. A form never met of an item that is one id
--                                       finds the item
--   Items.Resolve(link, quality, name) -> item, kind
--                                       for capture: the same, adding the item or the kind where it is new.
--                                       Nothing for what is no item link or cannot be kept; a link refused for
--                                       a field past what a record keeps (Links.over) is written once a field
--                                       in the log's `facts` area with its value. A form first met
--                                       with no name (a guild's history gives none) and met now with one is
--                                       placed as if new, with the name and quality, and the nameless item is
--                                       queued to fold into that item; from then every meeting of the form
--                                       goes to it. An empty name is never looked up as a gear name
--   Items.Settle(item, sort) -> item    the game's answer for an item not yet answered: it becomes that sort,
--                                       or is queued to be folded into the item that already is its id's or its
--                                       name's (returned). An item answered before keeps its answer
--   Items.Fold(from, into) -> true or false
--                                       queues `from` to be folded into `into`: its kinds, listings, sales, sums,
--                                       goings and the journal's records of it become `into`'s
--   Items.FoldStep(deadlineMs) -> finished
--                                       does the queued folds: one stage, or stages until Clock.Ms() reaches the
--                                       deadline. A stage adds to `into` before it takes from `from`, in one
--                                       step, and the tree is written out after each: saved between any two
--                                       stages it holds every fact once. Emits "item folded" (from, into) as a
--                                       fold ends. While held it does nothing and says finished
--   Items.Hold(on)                      a whole read of a trader holds every fold from its start to its end
--   Items.FinishFold()                  ends the fold under way, held or not (a read does so before it gathers)
--   Items.Folding()                     a fold is under way or queued
--   Items.Count()                       how many items
--   Items.Name(item)                    the name worded for the player (Items.Wording), as a new text
--   Items.Named(item)                   whether the item's text holds a name: one met only in a guild's history
--                                       holds none until it is met with one. Makes no garbage
--   Items.NameSpan(item [, text, to]) -> text, from, to
--                                       where the item's name lies as kept (to < from: none), for a reading
--                                       in place; given what it gave for item - 1, found with one find
--   Items.Wording(fn)                   how a kept name is worded for the player: fn(name) -> text. A name is
--                                       kept as the game gave it (its case, its grammar mark after "^"), which
--                                       is what a gear name is known by and what a search of names reads; the
--                                       game's own wording is handed in once, as the add-on loads. With none
--                                       handed in, a name reads as it is kept
--   Items.Sort(item)                    PLAIN, GEAR, APART, UNKNOWN or FOLDED (folded, or queued to be)
--   Items.Into(item)                    the item it was folded into (itself where it was not)
--   Items.Kinds(item) -> n              how many kinds; the cursor is the module's, good for this step
--   Items.Kind(i) -> id, subtype, level, quality
--   Items.Key(item, kind) -> id, subtype, level, last field
--   Items.Writ(item, out) -> true or false   fills `out` with a writ's six fields
--   Items.Link(item, kind)              a link of that kind, as a new text
--   Items.Seek(pattern), Items.Hit() -> item, text, nameFrom, to
--                                       a search of every item's text for a Lua pattern, one find a block of
--                                       texts and not one an item: what facts/Names matches words with
--
-- What is saved in the world:
--   items    `TextBlocks`. A text is one digit of flags (the sort the link gave it: 0 not yet answered, 1 one id,
--            3 by its key; plus 4 where a key tail follows), then the tail (its length in 1 digit, the last field
--            in 4, and for a writ its six fields in 4 each), then the name, cut at 120 bytes
--   kinds    a `Runs` store by item of 6-byte records: item id 3 digits; (subtype * 51 + level) * 7 + quality 3
--   forms    `KeyIndex` of 5-digit numbers, item * 8,100 + kind, under the link's digest (the id, or for a link
--            with a tail a hash of its key). A number whose kind is 0 marks the game's answer for the id of that
--            item's first kind: one item, or by its key
--   names    `KeyIndex` of 3-digit numbers: from the digest of a name to the item that is that gear name
--   settled  a `Runs` store by item of 4-byte records: the sort an answer or a fold gave it (1 digit) and the
--            item it folds into (3)
--   folds    the items queued to be folded, 3 digits each, in texts of at most 60; `foldAt` how many of the
--            first text are done; `fold` the fold under way: from 3 digits, into 3, and 2 for the number its
--            kinds were raised by as they moved (its records' kinds are raised by the same as they follow)
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Digits = GM.Digits
local Runs = GM.Runs
local TextBlocks = GM.TextBlocks
local KeyIndex = GM.KeyIndex
local Saved = GM.Saved
local Links = GM.Links
local Listings = GM.Listings
local Sales = GM.Sales
local Goings = GM.Goings
local Journal = GM.Journal
local BuyList = GM.BuyList
local Traders = GM.Traders

local Items = {}

local Get1, Get2, Get3, Get4, Put = Digits.Get1, Digits.Get2, Digits.Get3, Digits.Get4, Digits.Put
local floor, find, sub = math.floor, string.find, string.sub

Items.UNKNOWN, Items.PLAIN, Items.GEAR, Items.APART, Items.FOLDED = 0, 1, 2, 3, 4

local UNKNOWN, PLAIN, GEAR, APART, FOLDED = 0, 1, 2, 3, 4
local KINDS = 8100            -- a form's number in the index is item * 8,100 + kind
local NAME_MOST = 120
local MOVE_MOST = 200         -- records one stage of a fold moves
local QUEUE_TEXT = 180        -- bytes of one text of the queue
local SHORT = { block = 425 } -- the stores a link is found through have short blocks (Sellers.lua says why)

local world = nil
local wording = nil             -- how a kept name is worded for the player (Items.Wording)
local texts, kinds, forms, names, settled = nil, nil, nil, nil, nil
local held = false
local buf = {}
local asked, askedIds, askedCount = {}, {}, 0     -- items made not yet answered, to tell at the flush
local endedFrom, endedInto = nil, nil             -- a fold that ended in the stage under way
local movedTraders, oneItem, writOf = {}, {}, {}
local refused = {}

Signal.Declare("item unknown")
Signal.Declare("item folded")

local function Refuse(what)
  if not refused[what] then
    refused[what] = true
    Log.Add("saved D02", "an item was not kept: there is no room for more %s", what)
  end
  return nil
end

local function Flush()
  TextBlocks.Count(texts)
  Runs.Flush(kinds)
  KeyIndex.Flush(forms)
  KeyIndex.Flush(names)
  Runs.Flush(settled)
end

Saved.Part("items", function(w)
  if w.folds ~= nil and type(w.folds) ~= "table" or w.fold ~= nil and (type(w.fold) ~= "string" or #w.fold ~= 8) then
    return false
  end
  for _, text in pairs(w.folds or {}) do
    if type(text) ~= "string" or #text % 3 ~= 0 then
      return false
    end
  end
  return (w.items == nil or TextBlocks.Valid(w.items)) and (w.kinds == nil or Runs.Valid(w.kinds))
    and (w.forms == nil or Runs.Valid(w.forms)) and (w.names == nil or Runs.Valid(w.names))
    and (w.settled == nil or Runs.Valid(w.settled))
end, function(w)
  world = w
  texts = TextBlocks.Attach(w, "items")
  kinds = Runs.Attach(w, "kinds", 6, SHORT)
  forms = KeyIndex.Attach(w, "forms", 5, SHORT)
  names = KeyIndex.Attach(w, "names", 3, SHORT)
  settled = Runs.Attach(w, "settled", 4, SHORT)
  w.folds = w.folds or {}
  w.foldAt = type(w.foldAt) == "number" and w.foldAt or 0
  held, askedCount = false, 0
  Saved.Store("kinds", kinds)
  Saved.Store("forms", forms.runs)
  Saved.Store("names", names.runs)
  Saved.Store("settled", settled)
end, function()
  Flush()
  local count = askedCount
  askedCount = 0
  for i = 1, count do
    Signal.Emit("item unknown", asked[i], askedIds[i])
  end
  Flush()     -- (a listener may have settled an item as it heard)
end)

function Items.Count()
  return TextBlocks.Count(texts)
end

-- An item's text: where it lies, the sort its flags give, whether a key tail follows, and where its name begins.
local function Head(item)
  local text, from, to = TextBlocks.Span(texts, item)
  if not text then
    return nil
  end
  local flags = Get1(text, from)
  if flags >= 4 then
    return text, from, to, flags - 4, true, from + 2 + Get1(text, from + 1)
  end
  return text, from, to, flags, false, from + 1
end

function Items.Sort(item)
  local n = Runs.Open(settled, item)
  if n > 0 then
    local text, at = Runs.At(settled, n)
    return Get1(text, at)
  end
  local text, from = TextBlocks.Span(texts, item)
  if not text then
    return nil
  end
  local flags = Get1(text, from)
  return flags >= 4 and flags - 4 or flags
end

function Items.Into(item)
  for _ = 1, 100 do
    local n = Runs.Open(settled, item)
    if n == 0 then
      return item
    end
    local text, at = Runs.At(settled, n)
    if Get1(text, at) ~= FOLDED then
      return item
    end
    item = Get3(text, at + 1)
  end
  return item
end

-- Writes the sort an answer or a fold gives an item, in place of any it had.
local function Mark(item, sort, into)
  for i = 1, Runs.Open(settled, item) do
    Runs.Remove(settled, i)
  end
  Put(settled.rec, 0, sort, 1)
  Put(settled.rec, 1, into or 0, 3)
  Runs.Add(settled, item)
end

-- The item id of one kind of an item, and its subtype and level as one number; nothing where it has no such kind.
local function KindOf(item, kind)
  if kind < 1 or kind > Runs.Open(kinds, item) then
    return nil
  end
  local text, at = Runs.At(kinds, kind)
  return Get3(text, at), floor(Get3(text, at + 3) / 7)
end

-- The item's kind of that id, subtype and level; nothing where it has none.
local function FindKind(item, id, part)
  for kind = 1, Runs.Open(kinds, item) do
    local text, at = Runs.At(kinds, kind)
    if Get3(text, at) == id and floor(Get3(text, at + 3) / 7) == part then
      return kind
    end
  end
  return nil
end

local exactNamed = true         -- whether the item TailFits last looked at has a name

-- Whether the link last read may be this item as far as its tail goes: an item that is one id takes any; an item
-- by its key takes its own tail and no other.
local function TailFits(item)
  local text, from, to, _, hasTail, nameFrom = Head(item)
  exactNamed = to >= nameFrom
  if not Links.tail and not hasTail then
    return true
  end
  if Items.Sort(item) == PLAIN then
    return true
  end
  if not (Links.tail and hasTail) or Get4(text, from + 2) ~= Links.instance then
    return false
  end
  local length = Get1(text, from + 1)
  if not Links.isWrit then
    return length == 4
  end
  for i = 1, 6 do
    if length ~= 28 or Get4(text, from + 2 + i * 4) ~= Links.writ[i] then
      return false
    end
  end
  return true
end

-- The item and kind of the link last read, where that very form was met.
local function Exact()
  local id, part = Links.id, Links.subtype * 51 + Links.level
  for i = 1, KeyIndex.Seek(forms, Links.Digest()) do
    local number = KeyIndex.Number(forms, i)
    local item = floor(number / KINDS)
    local kind = number - item * KINDS
    if kind > 0 then
      local kindId, kindPart = KindOf(item, kind)
      if kindId == id and kindPart == part and TailFits(item) then
        return item, kind
      end
    end
  end
  return nil
end

-- Of an item id: an item that is the id's one item (not `without`), whether the game's answer said so (a marker
-- in the index), and whether the game answered that the id's items go by their keys.
local function Siblings(id, without)
  local plain, answered, apart = nil, false, false
  for i = 1, KeyIndex.Seek(forms, id) do
    local number = KeyIndex.Number(forms, i)
    local item = floor(number / KINDS)
    local kind = number - item * KINDS
    if item ~= without and KindOf(item, kind > 0 and kind or 1) == id then
      local sort = Items.Sort(item)
      if sort == PLAIN then
        if kind == 0 then
          plain, answered = item, true
        else
          plain = plain or item
        end
      elseif sort == APART and kind == 0 then
        apart = true
      end
    end
  end
  return plain, answered, apart
end

function Items.OfId(itemId)
  return (Siblings(itemId, nil))
end

function Items.Find(link)
  if not Links.Parse(link) then
    return nil
  end
  local item, kind = Exact()
  if item then
    return item, kind
  end
  local plain, answered = Siblings(Links.id, nil)
  if plain and (answered or (not Links.tail and Links.level < 2)) then
    return plain, FindKind(plain, Links.id, Links.subtype * 51 + Links.level) or 1
  end
  return nil
end

-- A new item for the link last read, of the sort given.
local function New(sort, name, quality)
  if TextBlocks.Count(texts) >= Digits.Most(3) then
    return Refuse("items")
  end
  local n = Put(buf, 0, sort + (Links.tail and 4 or 0), 1)
  if Links.tail then
    n = Put(buf, n, Links.isWrit and 28 or 4, 1)
    n = Put(buf, n, Links.instance, 4)
    if Links.isWrit then
      for i = 1, 6 do
        n = Put(buf, n, Links.writ[i], 4)
      end
    end
  end
  local item = TextBlocks.Add(texts, Digits.Text(buf, 1, n) .. name)
  Put(kinds.rec, 0, Links.id, 3)
  Put(kinds.rec, 3, (Links.subtype * 51 + Links.level) * 7 + quality, 3)
  Runs.Add(kinds, item)
  KeyIndex.Add(forms, Links.Digest(), item * KINDS + 1)
  if sort == UNKNOWN then
    askedCount = askedCount + 1
    asked[askedCount], askedIds[askedCount] = item, Links.id
  end
  return item, 1
end

-- One more kind of an item, for the link last read.
local function AddKind(item, quality)
  local n = Runs.Open(kinds, item)
  if n >= KINDS - 1 then
    return Refuse("kinds of one item")
  end
  Put(kinds.rec, 0, Links.id, 3)
  Put(kinds.rec, 3, (Links.subtype * 51 + Links.level) * 7 + quality, 3)
  Runs.Add(kinds, item)
  KeyIndex.Add(forms, Links.id, item * KINDS + n + 1)
  return item, n + 1
end

-- The item that is the gear name `name`. (A piece the game names in its raw form ("iron sword^n") is held against no other: it is put
-- into the index under its name as the player reads it (Settle), so each form of it is an item, and a price, of its own. That is
-- how every build so far has kept his gear; joining them would pool the prices of its traits, which is his to decide.)
local function Named(name)
  local length = #name
  for i = 1, KeyIndex.Seek(names, KeyIndex.OfText(name, 1)) do
    local item = KeyIndex.Number(names, i)
    local text, _, to, _, _, nameFrom = Head(item)
    if text and to - nameFrom + 1 == length and (length == 0 or find(text, name, nameFrom, true) == nameFrom)
        and Items.Sort(item) == GEAR then
      return item
    end
  end
  return nil
end

-- A name as an item's text keeps it.
local function Clean(name)
  name = type(name) == "string" and name or ""
  if #name > NAME_MOST then
    name = sub(name, 1, NAME_MOST)
  end
  if find(name, "|", 1, true) then
    name = string.gsub(name, "|", ",")
  end
  return name
end

-- The item and kind of the link last read, where no item of that very form stands (or `bare`, one met with no
-- name, is to make way): one more kind of the item its id or its name already is, or a new item.
local function Place(quality, name, bare)
  if Links.isWrit then
    return New(APART, name, quality)
  end
  local plain, answered, apart = Siblings(Links.id, bare)
  local oneId = not Links.tail and Links.level < 2      -- the link's own fields say: one id, one item
  if plain and (answered or oneId) then
    local kind = FindKind(plain, Links.id, Links.subtype * 51 + Links.level)
    if kind then
      return plain, kind
    end
    return AddKind(plain, quality)
  end
  if oneId then
    return New(PLAIN, name, quality)
  end
  if apart then
    return New(APART, name, quality)
  end
  local gear = not Links.tail and name ~= "" and Named(name)
  if gear then
    return AddKind(gear, quality)
  end
  return New(UNKNOWN, name, quality)
end

function Items.Resolve(link, quality, name)
  if not Links.Parse(link) then
    local field = Links.over
    if field then
      Log.Once("link " .. field, "facts A01", "an item was not kept: its link's %s %s has no place in a record", field,
        tostring(Links.overValue))
    end
    return nil
  end
  quality = type(quality) == "number" and quality >= 0 and quality <= 6 and floor(quality) or 0
  name = Clean(name)
  local bare, kind = Exact()
  if bare and not exactNamed and Items.Sort(bare) == FOLDED then
    -- Met with no name and now folding into its named item: it holds no listing, so what comes goes there at once.
    local into = Items.Into(bare)
    kind = FindKind(into, Links.id, Links.subtype * 51 + Links.level)
    if kind then
      return into, kind
    end
    return AddKind(into, quality)
  elseif bare and (exactNamed or name == "") then
    return bare, kind
  end
  local item
  item, kind = Place(quality, name, bare)
  if bare and item then
    Items.Fold(bare, item)
  end
  return item, kind
end

-- The name as it is kept.
local function Kept(item)
  local text, _, to, _, _, nameFrom = Head(item)
  return text and sub(text, nameFrom, to) or nil
end

function Items.Name(item)
  local name = Kept(item)
  return name and (wording and wording(name) or name)
end

function Items.Named(item)
  local text, _, to, _, _, nameFrom = Head(item)
  return text ~= nil and to >= nameFrom
end

-- Where an item's name lies as kept: in `text`, from `from` to `to` (to < from: it has none). Given what it gave for
-- item - 1 (text, to), a walk of every item in order finds each with one find. Makes no garbage.
function Items.NameSpan(item, before, beforeTo)
  local text, from, to = TextBlocks.After(texts, item, before, beforeTo)
  if text then
    return text, Get1(text, from) >= 4 and from + 2 + Get1(text, from + 1) or from + 1, to
  end
end

function Items.Wording(fn)
  wording = fn
end

function Items.Kinds(item)
  return Runs.Open(kinds, item)
end

function Items.Kind(i)
  local text, at = Runs.At(kinds, i)
  local packed = Get3(text, at + 3)
  local quality = packed % 7
  local part = (packed - quality) / 7
  local level = part % 51
  return Get3(text, at), (part - level) / 51, level, quality
end

function Items.Key(item, kind)
  if kind < 1 or kind > Runs.Open(kinds, item) then
    return nil
  end
  local id, subtype, level = Items.Kind(kind)
  local text, from, _, _, hasTail = Head(item)
  if hasTail and Items.Sort(item) ~= PLAIN then
    return id, subtype, level, Get4(text, from + 2)
  end
  return id, subtype, level, 0
end

function Items.Writ(item, out)
  local text, from, _, _, hasTail = Head(item)
  if not (text and hasTail and Get1(text, from + 1) == 28) then
    return false
  end
  for i = 1, 6 do
    out[i] = Get4(text, from + 2 + i * 4)
  end
  return true
end

function Items.Link(item, kind)
  local id, subtype, level, instance = Items.Key(item, kind)
  if not id then
    return nil
  end
  return Links.Make(id, subtype, level, instance, Items.Writ(item, writOf) and writOf or nil)
end

-- Adds an item to the queue of folds.
local function Push(item)
  local folds = world.folds
  local last = #folds
  Put(buf, 0, item, 3)
  local digits = Digits.Text(buf, 1, 3)
  if last > 0 and #folds[last] < QUEUE_TEXT then
    folds[last] = folds[last] .. digits
  else
    folds[last + 1] = digits
  end
end

-- Takes the next item off the queue of folds; nothing where it is empty.
local function Pop()
  local folds = world.folds
  local text = folds[1]
  if not text then
    return nil
  end
  local item = Get3(text, world.foldAt * 3 + 1)
  world.foldAt = world.foldAt + 1
  if world.foldAt * 3 >= #text then
    table.remove(folds, 1)
    world.foldAt = 0
  end
  return item
end

function Items.Fold(from, into)
  into = Items.Into(into)
  local sort = Items.Sort(from)
  if from == into or sort == nil or sort == FOLDED or Items.Sort(into) == nil then
    return false
  end
  Mark(from, FOLDED, into)
  Push(from)
  return true
end

function Items.Settle(item, sort)
  local now = Items.Sort(item)
  if now == FOLDED then
    return Items.Into(item)
  elseif now ~= UNKNOWN then
    return now and item or nil
  end
  local id = KindOf(item, 1)
  if sort == PLAIN then
    local plain, answered = Siblings(id, item)
    if plain then
      if not answered then
        KeyIndex.Add(forms, id, plain * KINDS)
      end
      Items.Fold(item, plain)
      return plain
    end
    Mark(item, PLAIN)
    KeyIndex.Add(forms, id, item * KINDS)
  elseif sort == GEAR then
    local name = Items.Name(item)
    local gear = name ~= "" and Named(name)
    if gear and gear ~= item then
      Items.Fold(item, gear)
      return gear
    end
    Mark(item, GEAR)
    if name ~= "" then
      KeyIndex.Add(names, KeyIndex.OfText(name, 1), item)
    end
  elseif sort == APART then
    Mark(item, APART)
    KeyIndex.Add(forms, id, item * KINDS)
  end
  return item
end

-- A fold's first stage: the kinds of `from` become kinds of `into`, and its links find them. Returns the number
-- each of from's kinds is raised by; nothing where they do not fit. An item of one kind (every item not yet
-- answered is) takes the kind `into` already has of that id, subtype and level; otherwise the kinds are added
-- after those of `into`, in their order. Each kind is taken out of `from` as it moves, so the kind under way is
-- always from's first record.
local function MoveKinds(from, into)
  local n = Runs.Open(kinds, from)
  local raise = Runs.Open(kinds, into)
  if raise + n > KINDS - 1 then
    return Refuse("kinds of one item")
  end
  local text, at, _, _, hasTail = Head(from)
  local isWrit = Items.Writ(from, writOf)
  for kind = 1, n do
    Runs.Open(kinds, from)
    local record, place = Runs.At(kinds, 1)
    local id, packed = Get3(record, place), Get3(record, place + 3)
    local part = floor(packed / 7)
    local held = n == 1 and FindKind(into, id, part)
    if hasTail then
      KeyIndex.Drop(forms, Links.DigestOf(id, floor(part / 51), part % 51, Get4(text, at + 2), isWrit and writOf or nil),
        from * KINDS, from * KINDS + KINDS - 1)
    end
    KeyIndex.Drop(forms, id, from * KINDS, from * KINDS + KINDS - 1)     -- (every number of the item under the digest)
    if held then
      raise = held - 1
    else
      Put(kinds.rec, 0, id, 3)
      Put(kinds.rec, 3, packed, 3)
      Runs.Add(kinds, into)
      KeyIndex.Add(forms, id, into * KINDS + raise + kind)
    end
    Runs.Open(kinds, from)
    Runs.Remove(kinds, 1)
  end
  return raise
end

-- A fold's middle stages: up to MOVE_MOST records of one store. Returns whether any moved.
local function MoveRecords(from, into, raise)
  local moved = Listings.Move(from, into, raise, MOVE_MOST, movedTraders)
  if moved > 0 then
    oneItem[1] = into
    for i = 1, moved do
      Traders.AddItems(movedTraders[i], oneItem, 1)
      movedTraders[i] = nil
    end
    return true
  end
  return Sales.Move(from, into, raise, MOVE_MOST) > 0 or Sales.MoveSums(from, into, raise, MOVE_MOST) > 0
    or Goings.Move(from, into, raise, MOVE_MOST) > 0 or Journal.Move(from, into, raise, MOVE_MOST) > 0
end

-- Takes the item out from under a name's digest in the index of names.
local function Unname(item, name)
  KeyIndex.Drop(names, KeyIndex.OfText(name, 1), item, item)
end

-- One stage of the folds: begins the next one queued by moving its kinds, or moves the next records of the one
-- under way, or ends it. Returns whether there was anything to do.
local function Stage()
  local fold = world.fold
  if not fold then
    local from = Pop()
    if not from then
      return false
    end
    local into = Items.Into(from)
    local raise = MoveKinds(from, into)
    if raise then
      local n = Put(buf, Put(buf, Put(buf, 0, from, 3), into, 3), raise, 2)
      world.fold = Digits.Text(buf, 1, n)
      BuyList.Move(from, into, raise)     -- (with its kinds: a purchase of its listing is of the joined item from here on)
    else
      Mark(from, APART)     -- (no room for its kinds there: it stays an item of its own)
    end
    return true
  end
  local from, into, raise = Get3(fold, 1), Get3(fold, 4), Get2(fold, 7)
  if not MoveRecords(from, into, raise) then
    Unname(from, Kept(from))
    Unname(from, Items.Name(from))
    BuyList.Move(from, into, raise)       -- (a fold an earlier build began moved none)
    world.fold = nil
    endedFrom, endedInto = from, into
    Saved.Touch(into)
  end
  return true
end

-- One stage, written out, and its fold's end told.
local function Advance()
  local did = Stage()
  Saved.Flush()
  if endedFrom then
    local from, into = endedFrom, endedInto
    endedFrom, endedInto = nil, nil
    Signal.Emit("item folded", from, into)
  end
  return did
end

function Items.FoldStep(deadlineMs)
  if held then
    return true
  end
  repeat
    if not Advance() then
      return true
    end
  until not deadlineMs or Clock.Ms() >= deadlineMs
  return false
end

function Items.FinishFold()
  while world.fold do
    Advance()
  end
end

function Items.Hold(on)
  held = on and true or false
end

function Items.Folding()
  return world.fold ~= nil or world.folds[1] ~= nil
end

-- A search of every item's text, for facts/Names: Seek begins one for a Lua pattern; Hit gives the next item
-- whose text holds it, with the text and where its name lies, and nothing when the search has ended.
function Items.Seek(pattern)
  TextBlocks.Seek(texts, pattern)
end

function Items.Hit()
  local item, text, from, to = TextBlocks.Hit(texts)
  if not item then
    return nil
  end
  return item, text, Get1(text, from) >= 4 and from + 2 + Get1(text, from + 1) or from + 1, to
end

GM.Items = Items
