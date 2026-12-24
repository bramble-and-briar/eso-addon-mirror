-- Goings: the listings that went, by item. A going keeps the facts of how it went and no verdict, so any rule
-- can weigh it again.
--
--   Goings.Add(proof, item, kind, trader, stack, price, when, how, left, window, clear [, seller, band, cheaper, ended])
--                                   -> true or false
--                                   writes one going. `proof` must be the proof of a whole read (Saved.Whole), of a
--                                   range read newest first (Saved.Covered) or of a guild's sale (Saved.Sold), or
--                                   for a going that was bought the proof of the purchase (Saved.Purchase):
--                                   with anything else nothing is written and false is returned. `when` is the
--                                   time it was found gone (kept to the hour); `how` is one of the values
--                                   below; `left` the hours the listing still had to run (held at 728);
--                                   `window` the hours since the listing was last seen (held at 8,099); `clear`
--                                   0 to 9 says how clear it was of cheaper copies elsewhere as it went (Reads
--                                   works it out; 9: none stood cheaper). Refused: a stack outside 1 to 8,099,
--                                   a price outside 0 to 5,904,899,999, a kind or trader outside 1 to 8,099, a
--                                   `how` outside 1 to 9. `ended` true where a guild's sale ended it (the proof is then
--                                   Saved.Sold). Kept beside them in the second form and read by nothing: `seller` the
--                                   seller's number (facts/Sellers; 0 or nothing: none known), `band` and `cheaper` what
--                                   stood at the other traders as it went (facts/Beside; nothing: not kept)
--   Goings.Open(item) -> n          how many goings; the cursor is the module's, good for this step
--   Goings.Read(i) -> kind, trader, stack, price, when, how, left, window, clear
--   Goings.Ended(i) -> true, false or nothing
--                                   whether a guild's sale ended the cursor's i-th going; nothing where that is not
--                                   known (the first form, below, never said how a going was found). The sale rates
--                                   count a going only where the answer is false (engine/SaleRates)
--   Goings.Version(item)            rises whenever the item's goings change
--   Goings.Move(from, into, raise, most) -> moved, left
--                                   a fold's part: moves up to `most` of one item's goings to another, kinds
--                                   raised by `raise`, adding before removing, in this one step
--   Goings.Retain(now)              sets what merges shed: a going over 30 days old at `now` (the window in
--                                   which the rule counts a going as a sale); nil: nothing. Upkeep asks it of the store
--                                   whose merge it begins, by what each brings to Saved.Store
--   Goings.Stores() -> list         the Runs store of each form, oldest form first, for whoever lets all of them go
--                                   (facts/Forget)
--   Goings.Dry() -> counts          what the goings written since the add-on loaded came to in the narrow form
--                                   (Narrow.Counts), counted while the support log is on
--   Goings.DryItem(counts, item, from, deadlineMs) -> next or nothing
--                                   the same of the item's goings in the second form as they lie in the tree, from the
--                                   from-th on: the one to go on from where Clock.Ms() reached the deadline first, else
--                                   nothing
--   How a listing went, one of five, numbered as the old add-on numbered them: Goings.BOUGHT 1 (the player bought
--   it), Goings.FREE 2 (not shown, no cheaper one of its kind left at its own trader, not relisted),
--   Goings.UNDERCUT 3 (a cheaper one of its kind stayed at its own trader), Goings.RELISTED 4 (its seller put the
--   kind up anew), Goings.BOTH 5 (undercut and relisted). Goings.SEARCH 4 is added to the last four where a
--   search of the one item found it gone, not a read of the trader.
--
-- What is saved: three `Runs` stores by item, one a form (FORMS), read as one: an item's goings of the first, then those of
-- the second, then those of the third. Nobody but this file knows how many there are. A going stays in the form it was
-- written in until upkeep's retention sheds it at 30 days, so a form nothing writes any more empties itself, and no step
-- rewrites the goings a player has. A form is taken out by its line in FORMS and its key (docs/ARCHITECTURE.md, the forms
-- on their way out).
--   goings    the first form, which builds up to 1.0.13 wrote: 19-byte records of kind 2 digits, trader 2, stack
--             2, price 5, when 3 (hours since 2026), how times 729 plus the hours left 2, window 2 (hours), clear 1.
--             Nothing is written to it any more but a fold's moves within it
--   goings2   the second form, every going written now: those 19 bytes, then the seller 3 digits, the band plus 6
--             times its finding 1 (0: a read found it gone, or he bought it; 1: a guild's sale ended it; 2 to 5: the
--             same, with a verdict builds up to 1.0.99 wrote and nothing read), the cheaper copies 1. 24 bytes
--   goings3   the third form, 14 bytes (facts/Narrow): READ by this build and not written, but for a fold's moves within
--             it. Goings.NARROW true turns its writer on: the next release does, once an export shows that every going he
--             has comes back from it as it was (THE DRY RUN, below). A going that does not fit it is then written whole in
--             the second form, with the seller, the band and the cheaper copies 0
--   narrow    { goings3 = hour }: the hour the two digits of each hour in goings3 are read beside (Narrow.Hour), written with
--             the first record of an empty store. It moves only as a sweep of that store ends, to the sweep's own hour, and
--             only where every hour the sweep kept, and every one written meanwhile, may be kept beside the new one
--
-- THE DRY RUN. His saved data is the only copy there is, and nothing on his console would show a going misread: it looks
-- like a plausible price. So before the narrow form is written, each going written in the second is also put into the
-- narrow one and read back (Narrow.Try), and held to what it was; nothing of it is saved. features/diag/DryRun does the same
-- to all that is stored, once a UI load, and writes both counts (facts A05).
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Digits = GM.Digits
local Runs = GM.Runs
local Saved = GM.Saved
local Narrow = GM.Narrow

local Goings = {}

local Get1, Get2, Get3, Get5, Put = Digits.Get1, Digits.Get2, Digits.Get3, Digits.Get5, Digits.Put
local floor, byte = math.floor, string.byte
local EPOCH = Saved.EPOCH

Goings.BOUGHT, Goings.FREE, Goings.UNDERCUT, Goings.RELISTED, Goings.BOTH, Goings.SEARCH = 1, 2, 3, 4, 5, 4
-- Whether a going is written in the third form. The tests turn it on; a release does by this line alone.
Goings.NARROW = false

local LEFT_SPAN = 729         -- hours left take 0 to 728 beside how it went
local BANDS = 6               -- a band (0 not kept, 1 to 5: facts/Beside) beside its finding in one digit
local KEPT_HOURS = 30 * 24
local TEXT_EVERY = 32         -- of the stored goings tried, one in this many goes through a text (DryItem)

local SECOND, THIRD = 2, 3    -- the places in FORMS of the form written now and of the narrow one
local FORMS                   -- (below: what each form is)
local cutoff = 0              -- what a merge of any form sheds under, in hours

local world, anchor = nil, nil     -- the world open; world.narrow.goings3
-- While a sweep of goings3 runs: its own hour, and the least and the greatest hour it kept or a writer added since.
local sweepHour, least, greatest = nil, nil, nil

-- An hour that stands in goings3 as its sweep ends.
local function Stays(hour)
  least = (not least or hour < least) and hour or least
  greatest = (not greatest or hour > greatest) and hour or greatest
end

-- A stretch of goings3 is folded. As a sweep ends the anchor comes up to it, where every hour that stays can be read beside
-- the new one: one a clock set wrong wrote far ahead keeps the anchor where it is until it is shed.
local function Swept(_, last, isSweep)
  if not last then
    return
  end
  if isSweep and sweepHour and least and Narrow.Fits(least, sweepHour) and Narrow.Fits(greatest, sweepHour) then
    anchor = sweepHour
    world.narrow.goings3 = anchor
  end
  sweepHour = nil
end

local function KeepWhole(text, at)
  return Get3(text, at + 11) >= cutoff
end

local function KeepNarrow(text, at)
  local hour = Narrow.Hour(Get2(text, at + 8), anchor)
  if hour < cutoff then
    return false
  end
  Stays(hour)
  return true
end

local function ReadWhole(text, at)
  local howAndLeft = Get2(text, at + 14)
  local how = floor(howAndLeft / LEFT_SPAN)
  return Get2(text, at), Get2(text, at + 2), Get2(text, at + 4), Get5(text, at + 6), EPOCH + Get3(text, at + 11) * 3600,
    how, howAndLeft - how * LEFT_SPAN, Get2(text, at + 16), Get1(text, at + 18)
end

local function ReadNarrow(text, at)
  local kind, trader, stack, price, hour, how, left, window, clear = Narrow.Read(text, at, anchor)
  return kind, trader, stack, price, EPOCH + hour * 3600, how, left, window, clear
end

local function WriteWhole(item, kind, trader, stack, price, hour, howAndLeft, window, clear, seller, signs, cheaper)
  local R = FORMS[SECOND].runs
  local rec = R.rec
  Put(rec, 0, kind, 2)
  Put(rec, 2, trader, 2)
  Put(rec, 4, stack, 2)
  Put(rec, 6, price, 5)
  Put(rec, 11, hour, 3)
  Put(rec, 14, howAndLeft, 2)
  Put(rec, 16, window, 2)
  Put(rec, 18, clear, 1)
  Put(rec, 19, seller, 3)
  Put(rec, 22, signs, 1)
  Put(rec, 23, cheaper, 1)
  Runs.Add(R, item)
end

-- Writes the going in the third form, where it fits it. An empty store takes the going's own hour for its anchor.
local function WriteNarrow(item, ...)
  local R = FORMS[THIRD].runs
  local hour = select(5, ...)
  if Runs.Bare(R) then
    anchor = hour
  end
  if not Narrow.Put(R.rec, anchor, ...) then
    return false
  end
  world.narrow = world.narrow or {}
  world.narrow.goings3 = anchor
  Stays(hour)
  Runs.Add(R, item)
  return true
end

-- A fold's move of one record into the store it is in, its kind raised.
local function MoveWhole(R, into, text, at, raise)
  for k = 1, R.w do
    R.rec[k] = byte(text, at + k - 1)
  end
  Put(R.rec, 0, Get2(text, at) + raise, 2)
  Runs.Add(R, into)
end

-- The same of the third form: raised past the kinds its stack has room for, the going goes whole into the second.
local function MoveNarrow(R, into, text, at, raise)
  local kind, trader, stack, price, hour, how, left, window, clear, ended = Narrow.Read(text, at, anchor)
  local code = Narrow.Terms(kind + raise, stack)
  if not code then
    WriteWhole(into, kind + raise, trader, stack, price, hour, how * LEFT_SPAN + left, window, clear, 0, ended and BANDS or 0, 0)
    return
  end
  for k = 1, R.w do
    R.rec[k] = byte(text, at + k - 1)
  end
  Put(R.rec, 2, code, 2)
  Stays(hour)
  Runs.Add(R, into)
end

-- The forms, oldest first: the key each is saved under, the name upkeep and the log know its store by, its bytes a record, and
-- its reader, its retention, its fold's move and what it says of a sale's ending. `runs` is its store; `before`, of the item
-- open, how many goings the forms before it have.
FORMS = {
  { field = "goings", name = "goingsBefore", width = 19, Read = ReadWhole, Keep = KeepWhole, Move = MoveWhole,
    Ended = function() return nil end },
  { field = "goings2", name = "goings", width = 24, Read = ReadWhole, Keep = KeepWhole, Move = MoveWhole,
    Ended = function(text, at) return Get1(text, at + 22) >= BANDS end },
  { field = "goings3", name = "goingsNarrow", width = Narrow.GOING, Read = ReadNarrow, Keep = KeepNarrow, Move = MoveNarrow,
    Ended = function(text, at) return select(10, Narrow.Read(text, at, anchor)) end },
}

-- What the merge of one form's store sheds, set as it begins (nil: nothing).
local function RetainForm(form, now)
  cutoff = now and Saved.Hours(now) - KEPT_HOURS or cutoff
  form.runs.keep = now and form.Keep or nil
  if form == FORMS[THIRD] then
    sweepHour, least, greatest = now and Saved.Hours(now) or nil, nil, nil
  end
end

Saved.Part("goings", function(w)
  for f = 1, #FORMS do
    if w[FORMS[f].field] ~= nil and not Runs.Valid(w[FORMS[f].field]) then
      return false
    end
  end
  -- (a narrow record means nothing without its anchor: no writer leaves one so)
  local narrow, third = w.narrow, w.goings3
  return (narrow == nil or type(narrow) == "table") and (third == nil or next(third.base) == nil and next(third.recent) == nil
    or narrow ~= nil and type(narrow.goings3) == "number")
end, function(w)
  world, anchor = w, w.narrow and w.narrow.goings3 or 0
  sweepHour, least, greatest = nil, nil, nil
  for f = 1, #FORMS do
    local form = FORMS[f]
    form.runs = Runs.Attach(w, form.field, form.width)
    Saved.Store(form.name, form.runs, function(now) RetainForm(form, now) end)
  end
  FORMS[THIRD].runs.folded = Swept
end, function()
  for f = 1, #FORMS do
    Runs.Flush(FORMS[f].runs)
  end
end, function()
  for f = 1, #FORMS do
    if not Runs.Waits(FORMS[f].runs) then
      return false
    end
  end
  return true
end)

function Goings.Stores()
  local list = {}
  for f = 1, #FORMS do
    list[f] = FORMS[f].runs
  end
  return list
end

-- A count held inside 0 to `most`, whole.
local function Held(value, most)
  value = floor(value)
  if value < 0 then
    return 0
  end
  return value < most and value or most
end

-- The dry run's: its counts, and its anchor: the hour of the first going written, as an empty store of the third form takes it,
-- or the clock's where the stored are tried first. (Not the first stored one's: a clock once wrong would put all the others out
-- of its reach, and none unequal would be said of goings that were never put in and read back.)
local dry, dryAnchor = Narrow.Counts(), nil

function Goings.Add(proof, item, kind, trader, stack, price, when, how, left, window, clear, seller, band, cheaper, ended)
  if how == Goings.BOUGHT then
    if not Saved.IsPurchase(proof) then
      return false
    end
  elseif not (Saved.IsWhole(proof) or Saved.IsCovered(proof) or Saved.IsSale(proof)) then
    return false
  end
  if not (Digits.Fits(stack, 2) and stack >= 1 and Digits.Fits(price, 5) and Digits.Fits(kind, 2) and kind >= 1
      and Digits.Fits(trader, 2) and trader >= 1 and Digits.Fits(how, 1) and how >= 1 and how <= 9) then
    return false
  end
  local hour, isEnded = Held(Saved.Hours(when), Digits.Most(3)), ended and true or false
  left, window, clear = Held(left, LEFT_SPAN - 1), Held(window, Digits.Most(2)), Held(clear, 9)
  if Goings.NARROW then
    if not WriteNarrow(item, kind, trader, stack, price, hour, how, left, window, clear, isEnded) then
      WriteWhole(item, kind, trader, stack, price, hour, how * LEFT_SPAN + left, window, clear, 0, isEnded and BANDS or 0, 0)
    end
  else
    seller = seller and Digits.Fits(seller, 3) and seller or 0
    band = band and band >= 1 and band < BANDS and band or 0
    WriteWhole(item, kind, trader, stack, price, hour, how * LEFT_SPAN + left, window, clear, seller,
      band + (isEnded and BANDS or 0), band > 0 and Held(cheaper or 0, Digits.Most(1)) or 0)
    if Log.On() then
      dryAnchor = dryAnchor or hour
      Narrow.Try(dry, dryAnchor, true, kind, trader, stack, price, hour, how, left, window, clear, isEnded)
    end
  end
  Saved.Touch(item)
  return true
end

function Goings.Open(item)
  local n = 0
  for f = 1, #FORMS do
    local form = FORMS[f]
    form.before = n
    n = n + Runs.Open(form.runs, item)
  end
  return n
end

-- The form the cursor's i-th going is of, with its record's text and place.
local function At(i)
  local f = #FORMS
  while i <= FORMS[f].before do
    f = f - 1
  end
  local form = FORMS[f]
  return form, Runs.At(form.runs, i - form.before)
end

function Goings.Read(i)
  local form, text, at = At(i)
  return form.Read(text, at)
end

function Goings.Ended(i)
  local form, text, at = At(i)
  return form.Ended(text, at)
end

function Goings.Version(item)
  local version = 0
  for f = 1, #FORMS do
    version = version + Runs.Version(FORMS[f].runs, item)
  end
  return version
end

function Goings.Move(from, into, raise, most)
  local moved, left = 0, 0
  for f = 1, #FORMS do
    local form = FORMS[f]
    local n = Runs.Open(form.runs, from)
    local take = n < most - moved and n or most - moved
    for i = 1, take do
      local text, at = Runs.At(form.runs, i)
      form.Move(form.runs, into, text, at, raise)
      Runs.Remove(form.runs, i)
    end
    moved, left = moved + take, left + n - take
  end
  if moved > 0 then
    Saved.Touch(into)
    Saved.Touch(from)
  end
  return moved, left
end

function Goings.Retain(now)
  for f = 1, #FORMS do
    RetainForm(FORMS[f], now)
  end
end

function Goings.Dry()
  return dry
end

function Goings.DryItem(counts, item, from, deadlineMs)
  local form = FORMS[SECOND]
  local n = Runs.Open(form.runs, item)
  for i = from, n do
    local text, at = Runs.At(form.runs, i)
    local hour, howAndLeft = Get3(text, at + 11), Get2(text, at + 14)
    local how = floor(howAndLeft / LEFT_SPAN)
    dryAnchor = dryAnchor or Saved.Hours(Clock.Seconds())
    Narrow.Try(counts, dryAnchor, counts.tried % TEXT_EVERY == 0, Get2(text, at), Get2(text, at + 2), Get2(text, at + 4),
      Get5(text, at + 6), hour, how, howAndLeft - how * LEFT_SPAN, Get2(text, at + 16), Get1(text, at + 18), form.Ended(text, at))
    if i < n and Clock.Ms() >= deadlineMs then
      return i + 1
    end
  end
  return nil
end

GM.Goings = Goings
