-- IndexRecords: one record an item, live and saved: the numbers by which the Market is ordered and filtered without
-- pricing every item at each look. A record only chooses which items a reading prices, and in what order: no figure on a
-- screen comes from it (engine/Readings makes each row with Figures.Of). So it may be a little old, and it says for
-- itself how old: the hour it was made, the recipe it was made by, when its first listing ends, and whether a fact of the
-- item moved since. engine/Index alone judges by that when to make it anew (Index.Due); this file alone packs, holds and
-- saves it, so what is known of an item is written, saved, read back and compared together.
--
-- THE RECORD: three whole numbers under 2^53, in `Pages` by item; 0, 0, 0 for one never made. From the lowest field up:
--   n1   flags 256: MADE, MOVED (a fact of the item moved since), QUEUED (engine/Index's queue holds it), UNSAVED (the
--        saved record is older), NEAR (a deal, or one were its price at its own next mark up: Deal), FAST, SCALP, HAS (a
--        listing stands) . category 16 (its slot, base/Categories) . the hour made 1,024 (since 2026, modulo) . the count
--        of listings 4,096 . the Sells sort 8,192 (tier x 1,024 + a deal's return) . the class of its facts 16 (what its
--        making costs: IndexRate.Class) . 1 where the game was never asked its category (BARE_AT, the highest field)
--   n2   when the listing that stands for the item was put up 2^17 (hours since 2026) . the first end 2^17 (hours) . the
--        price for one 4,096 (0.7% a step) . the recipe's number 128
--   n3   the trader of that listing 8,192 (0 none) . where a trader's Browse tab files the item 512 . its margin 8,192 .
--        its return 2,048 . the confidence 128
-- Times are kept, never ages, so no field moves with the clock. When the listing was last seen is not kept: it is looked
-- up by its trader and its put-up (Seen), as the row itself is, so a trader read again moves no record.
-- A code never orders two items against their figures: equal figures have equal codes, a greater one no lesser code.
--
-- THE RECIPE is what every record is made by beside its own facts, in words (engine/Index says them): the saved form, the
-- pricing code, the settings, the outside table's line of copies, the sale rates. Each new one has the next number, and a record keeps the
-- number it was made by, so one of another recipe is known as such and still orders meanwhile. Numbers run out at 127:
-- then every record goes, and they begin again.
--
--   Records.Of(F) -> n1, n2, n3       the record a making's figures give under the recipe standing
--   Records.Put(item, F)              keeps it; the item's facts stand from now on as it says
--   Records.Moved(item) -> true       the item's facts moved: marked here and in the saved tree, in this same step. True
--                                     where a record that spoke for them no longer does
--   Records.Proof(item) -> made, moved, recipe, hours, ends     what a record says of itself: `hours` the hour made
--                                     (since 2026, modulo Records.HOURS), `ends` the first end in seconds, nil with none
--   Records.Class(item) -> class or nil   the class of its facts at its last making
--   Records.Queue(item, on) -> true   sets or clears QUEUED; true where that changed it
--   Records.Recipe(words) -> true     the recipe standing is this one; true where it is another than before
--   Records.Standing() -> number      the number of the recipe standing
--   Records.Stand(trader [, to])      the standing a trader's items were last marked at, set where `to` is given
--                                     (engine/IndexReach's number, saved with the records)
--   Records.AnyStand() -> true or false   whether any trader has one
--   Records.Pages() -> P1, P2, P3     the arrays, to read;  Records.Get(item) -> n1, n2, n3
--   Records.SORTS[sort] = { page, div, mod, flip, ... }     where the code of each of the eight sorts lies
--                                     (floor(n<page> / div) % mod; page 0: Seen); flip: a greater code is a lesser figure
--   Records.Code(sort, n1, n2, n3)    that code;  Records.Exact(spec, code): items of that code have one figure
--   Records.Bit(n1, flag), Records.Category(n1)
--   Records.Filed(item, n3)           the filing as Figures' `filed` gives it (one past the field's room is worked out)
--   Records.Seen(n2, n3) -> minutes since 2026 the listing was last seen (facts/Still, as Figures' seenAt)
--   Records.LastRead() -> at, before  for a pass over many: by trader, the minute its last whole read ended, and the
--                                     hour before which a listing was put up for that read to be the last that showed it
--                                     (no later scan's range reached it); any other is asked of Seen
--   Records.Read(deadlineMs) -> done  reads the saved records back, a text a piece; an item made in this UI load keeps its
--                                     own. Nothing is read back before the Market's first need
--   Records.Write() -> records, texts, all    as the UI goes: the records made since they were last saved; `all` where
--                                     every one was written
--   Records.Reset()                   as at a UI load with nothing kept (for the tests)
--   the setting keepMarket            false: nothing is saved, and a saved copy is let go
--
-- WHAT IS SAVED, at world.index: { form, recipe, words, blocks, later, moved, stands }
--   blocks   texts of PER items each in the items' order, an item's three numbers in WIDTH digits
--   later    texts of up to MORE entries, an item's number and its record, made since the blocks were written; a later
--            entry stands over an earlier. Once they are more than a LATER_SHARE of the items, all are written into blocks
--   moved    [k] = a whole number whose bit b - 1 marks item (k - 1) x BITS + b: its facts moved since its saved record
--   stands   [trader] = Records.Stand's number
-- The game may write the tree between any two steps. It is true at each: a fact and its item's mark move in one step, a
-- mark goes only once the record made from the facts is written, and a forget lets every record go in the step that
-- empties a store ("facts forgotten"). A tree of another form, or a damaged one, is let go whole as it opens, and every
-- item is made anew behind the rows.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Digits = GM.Digits
local Pages = GM.Pages
local Saved = GM.Saved
local Settings = GM.Settings
local Answers = GM.Answers
local Items = GM.Items
local Traders = GM.Traders
local Reads = GM.Reads
local Still = GM.Still
local In = GM.Evidence.In
local Chance = GM.Chance
local Figures = GM.Figures
local Forget = GM.Forget
local IndexRate = GM.IndexRate

local Records = {}

Records.FORM = 3                -- raised whenever a field of the record moves or changes its scale
Records.NEAR, Records.FAST, Records.SCALP, Records.HAS = 16, 32, 64, 128
Records.HOURS = 1024

local MADE, MOVED, QUEUED, UNSAVED = 1, 2, 4, 8
local CATEGORY_AT, MADE_AT, COUNT_AT, SALES_AT, COST_AT, BARE_AT = 2 ^ 8, 2 ^ 12, 2 ^ 22, 2 ^ 34, 2 ^ 47, 2 ^ 51
local ENDS_AT, LO_AT, RECIPE_AT = 2 ^ 17, 2 ^ 34, 2 ^ 46
local FILED_AT, MARGIN_AT, RETURN_AT, CONF_AT = 2 ^ 13, 2 ^ 22, 2 ^ 35, 2 ^ 46
local HOURS, MINUTES, TRADERS, FILINGS, RECIPES = 2 ^ 17, 2 ^ 22, 2 ^ 13, 2 ^ 9, 127
local NOWHERE, PAST = FILINGS - 1, FILINGS - 2      -- filed nowhere; a filing the field has no room for
Records.BARE_AT, Records.RECIPE_AT, Records.PUTS, Records.TRADERS = BARE_AT, RECIPE_AT, HOURS, TRADERS   -- (for a pass)

-- Beside where a code lies: `unit` is the size of the part that is a scale (the whole code, or a deal's return
-- under the Sells tier), `center` where a signed scale has its zero, `exactTo` how far from it the scale is the
-- figure itself.
Records.SORTS = {
  conf = { page = 3, div = CONF_AT, mod = 128, flip = false, unit = 128, center = 0, exactTo = 128 },
  count = { page = 1, div = COUNT_AT, mod = 4096, flip = false, unit = 4096, center = 0, exactTo = 4095 },
  age = { page = 2, div = 1, mod = HOURS, flip = true, unit = HOURS, center = 0, exactTo = HOURS },
  lo = { page = 2, div = LO_AT, mod = 4096, flip = false, unit = 4096, center = 0, exactTo = 0 },
  margin = { page = 3, div = MARGIN_AT, mod = 8192, flip = false, unit = 8192, center = 4096, exactTo = 1024 },
  ["return"] = { page = 3, div = RETURN_AT, mod = 2048, flip = false, unit = 2048, center = 1024, exactTo = 512 },
  sales = { page = 1, div = SALES_AT, mod = 8192, flip = false, unit = 1024, center = 0, exactTo = 512 },
  seen = { page = 0, div = 1, mod = MINUTES, flip = false, unit = MINUTES, center = 0, exactTo = MINUTES },
}

local WIDTH, PER, MORE = 27, 66, 59         -- 1,782 and 59 x 30 = 1,770 bytes a text (Text.LONGEST 1,799)
local LATER_SHARE = 0.25
local BITS = 30                             -- a mark's whole number stays under 2^31
local SPLIT = 90 ^ 4                        -- a number under 2^53 is five digits over this and four under it

local floor, ceil, log = math.floor, math.ceil, math.log
local SLOT, EPOCH = GM.Categories.SLOT, Saved.EPOCH
local Put, Get3, Get4, Get5 = Digits.Put, Digits.Get3, Digits.Get4, Digits.Get5

local P1, P2, P3 = Pages.New(), Pages.New(), Pages.New()
local read, readAt = true, 1                -- whether the saved records are read back, and the next text to read
local rewrite = false                       -- the next writing is of every record: the tree has let go what stands here
local buf = {}

local function New()
  return { form = Records.FORM, recipe = 0, words = "", blocks = {}, later = {}, moved = {}, stands = {} }
end
local world, kept = nil, New()              -- the world open; world.index, or its like held here while none is saved

Settings.Default("keepMarket", true)

-- ---------------------------------------------------------------- the record

function Records.Pages()
  return P1, P2, P3
end

function Records.Get(item)
  return Pages.Get(P1, item) or 0, Pages.Get(P2, item) or 0, Pages.Get(P3, item) or 0
end

function Records.Bit(n1, flag)
  return n1 % (flag * 2) >= flag
end

function Records.Category(n1)
  return floor(n1 / CATEGORY_AT) % 16
end

function Records.Filed(item, n3)
  local filed = floor(n3 / FILED_AT) % FILINGS
  return filed == NOWHERE and Answers.NOWHERE or filed == PAST and select(2, Figures.Place(item)) or filed
end

function Records.Seen(n2, n3)
  local trader = n3 % TRADERS
  if trader == 0 or trader > Traders.Count() then
    return 0
  end
  local minutes = floor((Still.SeenAt(trader, EPOCH + n2 % HOURS * 3600, Reads.Began()) - EPOCH) / 60)
  return minutes > 0 and minutes or 0
end

local wholeAt, before = {}, {}
function Records.LastRead()
  for t = 1, Traders.Count() do
    local ended = Traders.Info(t)
    local hour = (ended - EPOCH + 1800) / 3600       -- (a put-up is known to half an hour: facts/Still)
    for p = 1, Traders.Partials(t) do
      local _, since = Traders.Partial(t, p)
      hour = (since > 0 and (since - EPOCH) / 3600 < hour) and (since - EPOCH) / 3600 or hour
    end
    wholeAt[t], before[t] = floor((ended - EPOCH) / 60), hour
  end
  return wholeAt, before
end

function Records.Code(sort, n1, n2, n3)
  local spec = Records.SORTS[sort]
  if spec.page == 0 then
    return Records.Seen(n2, n3)
  end
  return floor((spec.page == 1 and n1 or spec.page == 2 and n2 or n3) / spec.div) % spec.mod
end

function Records.Exact(spec, code)
  local part = code % spec.unit
  if spec.center > 0 then
    part = part >= spec.center and part - spec.center or spec.center - 1 - part
  end
  return part < spec.exactTo
end

-- A whole number from 0 to `most` that rises with x: x itself under `exact`, then steps of a log scale.
local function Scale(x, exact, steps, most)
  if x < exact then
    return x > 0 and floor(x) or 0
  end
  local code = exact + floor(log(x / exact) * steps)
  return code < most and code or most
end

local function Signed(x, exact, steps, half)
  if x >= 0 then
    return half + Scale(x, exact, steps, half - 1)
  end
  return half - 1 - Scale(-x, exact, steps, half - 1)
end

local function Clamp(x, most)
  x = floor(x)
  return x < 0 and 0 or x > most and most or x
end

local function Filing(filed)
  return filed == Answers.NOWHERE and NOWHERE or filed >= PAST and PAST or filed
end

function Records.Of(F)
  local has = F.has == 1
  local percent = (F.deal == 1 and F.percent > 0) and F.percent or 0
  local facts = F.count + F.known + F.goings + (Chance.Measured(In) and Chance.Visits() or 0)
  local n1 = MADE + F.near * Records.NEAR + F.fast * Records.FAST + F.scalp * Records.SCALP + (has and Records.HAS or 0)
    + (SLOT[F.category] or 0) * CATEGORY_AT + floor((F.now - EPOCH) / 3600) % Records.HOURS * MADE_AT
    + Clamp(F.count, 4095) * COUNT_AT + (F.tier * 1024 + Scale(percent, 512, 64, 1023)) * SALES_AT
    + IndexRate.Class(facts) * COST_AT + (F.bare == 1 and BARE_AT or 0)
  local n2 = kept.recipe * RECIPE_AT
  local n3 = Filing(F.filed) * FILED_AT + Clamp(F.conf, 127) * CONF_AT
  if not has then
    return n1, n2, n3 + Signed(0, 1024, 190, 4096) * MARGIN_AT + Signed(0, 512, 64, 1024) * RETURN_AT
  end
  return n1, n2 + Clamp((F.put - EPOCH) / 3600, HOURS - 1) + Clamp((F.soonest - EPOCH) / 3600, HOURS - 1) * ENDS_AT
    + Clamp(log(1 + F.repEach * 100) * 150, 4095) * LO_AT, n3 + (F.repTrader < TRADERS and F.repTrader or 0)
    + Signed(F.margin, 1024, 190, 4096) * MARGIN_AT + Signed(F.percent, 512, 64, 1024) * RETURN_AT
end

-- The three arrays reach the same item, so a pass finds each page of one in all.
local function Set(item, n1, n2, n3)
  Pages.Set(P1, item, n1)
  Pages.Set(P2, item, n2)
  Pages.Set(P3, item, n3)
end

function Records.Put(item, F)
  local n1, n2, n3 = Records.Of(F)
  local w1, w2, w3 = Records.Get(item)
  local same = w1 % QUEUED == MADE and w1 % 16 < UNSAVED and w1 - w1 % 16 == n1 - MADE and w2 == n2 and w3 == n3
  Set(item, n1 + (w1 % UNSAVED >= QUEUED and QUEUED or 0) + (same and 0 or UNSAVED), n2, n3)
end

function Records.Queue(item, on)
  local n1, n2, n3 = Records.Get(item)
  if (n1 % UNSAVED >= QUEUED) == on then
    return false
  end
  Set(item, n1 + (on and QUEUED or -QUEUED), n2, n3)
  return true
end

function Records.Proof(item)
  local n1, n2 = Pages.Get(P1, item) or 0, Pages.Get(P2, item) or 0
  return n1 % 2 == MADE, n1 % QUEUED >= MOVED, floor(n2 / RECIPE_AT), floor(n1 / MADE_AT) % Records.HOURS,
    n1 % 256 >= Records.HAS and EPOCH + floor(n2 / ENDS_AT) % HOURS * 3600 or nil
end

function Records.Class(item)
  local n1 = Pages.Get(P1, item) or 0
  return n1 % 2 == MADE and floor(n1 / COST_AT) % 16 or nil
end

-- ---------------------------------------------------------------- the saved copy

local function On()
  return Settings.Get("keepMarket") == true
end

-- Every record goes, here and in the tree: what they were made from is gone, or no number tells them apart.
local function LetGo()
  P1, P2, P3 = Pages.New(), Pages.New(), Pages.New()
  read, readAt = true, 1
  kept.blocks, kept.later, kept.moved, kept.stands = {}, {}, {}, {}
end

local function Marked(item)
  return floor((kept.moved[ceil(item / BITS)] or 0) / 2 ^ ((item - 1) % BITS)) % 2 == 1
end

local function Mark(item, on)
  if Marked(item) ~= on then
    local k, bit = ceil(item / BITS), 2 ^ ((item - 1) % BITS)
    local marks = (kept.moved[k] or 0) + (on and bit or -bit)
    kept.moved[k] = marks > 0 and marks or nil
  end
end

function Records.Moved(item)
  Mark(item, true)
  local n1 = Pages.Get(P1, item) or 0
  if n1 % QUEUED ~= MADE then
    return false
  end
  Pages.Set(P1, item, n1 + MOVED)
  return true
end

function Records.Recipe(words)
  if words == kept.words then
    return false
  end
  if kept.recipe == RECIPES then
    LetGo()
    kept.recipe = 0
  end
  kept.recipe, kept.words = kept.recipe + 1, words
  return true
end

function Records.Standing()
  return kept.recipe
end

function Records.Stand(trader, to)
  if to then
    kept.stands[trader] = to
  end
  return kept.stands[trader]
end

function Records.AnyStand()
  return next(kept.stands) ~= nil
end

local function Counts(n, most)
  return type(n) == "number" and n >= 0 and n <= most and n == floor(n)
end

-- Whether every value of `list` is a text of whole records of `size` bytes (a number up to `most` where no size is given).
local function All(list, size, most)
  if type(list) ~= "table" then
    return false
  end
  for k, value in pairs(list) do
    if type(k) ~= "number" or size and not (type(value) == "string" and #value > 0 and #value % size == 0)
        or most and not Counts(value, most) then
      return false
    end
  end
  return true
end

local function Sound(copy)
  return type(copy) == "table" and copy.form == Records.FORM and Counts(copy.recipe, RECIPES) and type(copy.words) == "string"
    and All(copy.blocks, WIDTH) and All(copy.later, WIDTH + 3)
    and All(copy.moved, nil, 2 ^ BITS - 1) and All(copy.stands, nil, 255)
end

Saved.Part("index", function()
  return true
end, function(w)
  world, kept = w, New()
  LetGo()
  rewrite = false
  if w.index ~= nil and not Sound(w.index) then
    Log.Add("saved D01", "the Market's order kept from before had another form and is let go: every item is priced anew behind the rows")
    w.index = nil
  end
  kept = On() and w.index or New()
  w.index = On() and kept or nil
  read = false
end)

-- Switched off, the saved copy goes at once and what stands here stays; switched on, all of it is saved as the UI goes.
Signal.On(Settings.CHANGED, function(name)
  if name == "keepMarket" and world then
    if not On() then
      kept.blocks, kept.later, rewrite = {}, {}, true
    end
    world.index = On() and kept or nil
  end
end)

Signal.On(Forget.EMPTIED, LetGo)

local function Number(text, at)
  return Get5(text, at) * SPLIT + Get4(text, at + 5)
end

-- One saved record, where the item is not made in this UI load and no later entry of it was taken already.
local taken, marked = 0, 0
local function Take(item, text, at)
  local was = Pages.Get(P1, item) or 0
  local n1 = Number(text, at)
  if item >= 1 and item <= Items.Count() and was % 2 == 0 and n1 % 2 == MADE and n1 < 2 ^ 53 then
    local moved = Marked(item)
    Set(item, n1 - n1 % 16 + MADE + was % 16 + (moved and MOVED or 0), Number(text, at + 9) % 2 ^ 53, Number(text, at + 18) % 2 ^ 53)
    taken, marked = taken + 1, marked + (moved and 1 or 0)
  end
end

function Records.Read(deadlineMs)
  if read then
    return true
  end
  if readAt == 1 then
    taken, marked = 0, 0
  end
  local later, blocks = #kept.later, ceil(Items.Count() / PER)
  while readAt <= later + blocks do
    if readAt <= later then
      local text = kept.later[later + 1 - readAt]
      for at = #text - WIDTH - 2, 1, -WIDTH - 3 do
        Take(Get3(text, at), text, at + 3)
      end
    else
      local block = readAt - later
      local text = kept.blocks[block] or ""
      for at = 1, #text, WIDTH do
        Take((block - 1) * PER + (at - 1) / WIDTH + 1, text, at)
      end
    end
    readAt = readAt + 1
    if Clock.Ms() >= deadlineMs then
      break
    end
  end
  read = readAt > later + blocks
  if read and taken > 0 then
    Log.Add("engine N02", "index: the records saved before this UI load are read back: %.0f of %.0f item(s), %.0f of them of facts "
      .. "that moved since; %.0f text(s) of later ones beside %.0f block(s)", taken, Items.Count(), marked, later, #kept.blocks)
  end
  return read
end

local function PutRecord(n, item)
  local n1, n2, n3 = Records.Get(item)
  n1 = n1 % 2 == MADE and n1 - n1 % 16 + MADE or 0
  for k = 1, 3 do
    local value = k == 1 and n1 or k == 2 and n2 or n3
    local over = floor(value / SPLIT)
    n = Put(buf, Put(buf, n, over, 5), value - over * SPLIT, 4)
  end
  return n
end

-- The records of the items `takes` names, `most` a text, each behind its item's number where `numbered`: a list of texts.
local function Texts(takes, most, numbered)
  local texts, n, count = {}, 0, 0
  for item = 1, Items.Count() do
    if takes(item) then
      n, count = PutRecord(numbered and Put(buf, n, item, 3) or n, item), count + 1
      if count == most then
        texts[#texts + 1], n, count = Digits.Text(buf, 1, n), 0, 0
      end
    end
  end
  if count > 0 then
    texts[#texts + 1] = Digits.Text(buf, 1, n)
  end
  return texts
end

local function Every()
  return true
end

local function Unsaved(item)
  return (Pages.Get(P1, item) or 0) % 16 >= UNSAVED
end

function Records.Write()
  local records = 0
  for item = 1, Pages.Count(P1) do
    records = records + (Unsaved(item) and 1 or 0)
  end
  if not world or not On() or records == 0 and not rewrite then
    return 0, 0, false
  end
  if #kept.later * MORE + records > Items.Count() * LATER_SHARE then
    Records.Read(math.huge)            -- (a UI load without the Market: what lies beside the blocks may not grow for ever)
  end
  -- (The texts are made aside first: a throw on the way leaves the tree as it was, its marks too.)
  local all = read and (rewrite or #kept.later * MORE + records > Items.Count() * LATER_SHARE)
  local texts = Texts(all and Every or Unsaved, all and PER or MORE, not all)
  if all then
    kept.blocks, kept.later, rewrite = texts, {}, false
  else
    for i = 1, #texts do
      kept.later[#kept.later + 1] = texts[i]
    end
  end
  for item = 1, Pages.Count(P1) do
    local n1 = Pages.Get(P1, item) or 0
    if n1 % 16 >= UNSAVED then
      Pages.Set(P1, item, n1 - UNSAVED)
      if n1 % QUEUED == MADE then
        Mark(item, false)
      end
    end
  end
  return records, #texts, all
end

function Records.Reset()
  LetGo()
  rewrite = false
end

GM.IndexRecords = Records
