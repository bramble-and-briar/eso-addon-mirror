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
--                                   `how` outside 1 to 9. Kept beside them for the sale model's checks, read by no
--                                   rule (Goings.Signs): `seller` the seller's number (facts/Sellers; 0 or nothing:
--                                   none known), `band` and `cheaper` what stood at the other traders as it went
--                                   (facts/Beside; nothing: not kept), `ended` true where a guild's sale ended it
--                                   (the proof is then Saved.Sold): its own verdict waits for its trader's next
--                                   whole read (Goings.Judge)
--   Goings.Open(item) -> n          how many goings; the cursor is the module's, good for this step
--   Goings.Read(i) -> kind, trader, stack, price, when, how, left, window, clear
--   Goings.Signs(i) -> seller, band, cheaper, ended, verdict
--                                   what the cursor's i-th going keeps beside: its seller's number (0: none known),
--                                   its band (1 to 5, facts/Beside; 0: not kept), how many copies stood cheaper
--                                   elsewhere (held at 89), whether a guild's sale ended it, and for one that did its
--                                   verdict (0: not yet judged; else FREE, UNDERCUT, RELISTED or BOTH). Nothing for
--                                   a going written by a build before (the first form, below): nothing of it kept
--   Goings.Judge(item, trader, verdict) -> judged
--                                   each going of the item at `trader` that a guild's sale ended and that is not yet
--                                   judged gets verdict(kind, stack, price, seller) -> FREE, UNDERCUT, RELISTED or
--                                   BOTH as its own; the item's goings keep their order (each from the first so judged
--                                   is written again in turn). How many were judged. Tells no item touched: no rule
--                                   reads a verdict
--   Goings.Version(item)            rises whenever the item's goings change
--   Goings.Move(from, into, raise, most) -> moved, left
--                                   a fold's part: moves up to `most` of one item's goings to another, kinds
--                                   raised by `raise`, adding before removing, in this one step
--   Goings.Retain(now)              sets what merges shed: a going over 30 days old at `now` (the window in
--                                   which the rule counts a going as a sale); nil: nothing
--   Goings.Store(), Goings.Before() the Runs store of each form, for Forget (upkeep merges both through Saved.Stores)
--   How a listing went, one of five, numbered as the old add-on numbered them: Goings.BOUGHT 1 (the player bought
--   it), Goings.FREE 2 (not shown, no cheaper one of its kind left at its own trader, not relisted),
--   Goings.UNDERCUT 3 (a cheaper one of its kind stayed at its own trader), Goings.RELISTED 4 (its seller put the
--   kind up anew), Goings.BOTH 5 (undercut and relisted). Goings.SEARCH 4 is added to the last four where a
--   search of the one item found it gone, not a read of the trader.
--
-- What is saved, in two `Runs` stores by item, read as one (an item's goings of the first form, then those of the
-- second):
--   goings    the first form, which builds before this one wrote: 19-byte records of kind 2 digits, trader 2, stack
--             2, price 5, when 3 (hours since 2026), how times 729 plus the hours left 2, window 2 (hours), clear 1.
--             Nothing is written to it any more but a fold's moves within it, and it is never written anew: each
--             going stands as it was saved until upkeep's retention sheds it at 30 days, so the store empties itself
--             and no step rewrites the goings a player has
--   goings2   the second form, every going written now: those 19 bytes, then the seller 3 digits, the band plus 6
--             times its finding 1 (0: a read found it gone, or he bought it; 1: a guild's sale ended it, not yet
--             judged; 2 to 5: ended so, and judged FREE to BOTH), the cheaper copies 1. 24 bytes
local GM = GuildMarket
local Digits = GM.Digits
local Runs = GM.Runs
local Saved = GM.Saved

local Goings = {}

local Get1, Get2, Get3, Get5, Put = Digits.Get1, Digits.Get2, Digits.Get3, Digits.Get5, Digits.Put
local floor = math.floor
local EPOCH = Saved.EPOCH

Goings.BOUGHT, Goings.FREE, Goings.UNDERCUT, Goings.RELISTED, Goings.BOTH, Goings.SEARCH = 1, 2, 3, 4, 5, 4

local WIDTH_BEFORE, WIDTH = 19, 24
local LEFT_SPAN = 729         -- hours left take 0 to 728 beside how it went
local BANDS = 6               -- a band (0 not kept, 1 to 5: facts/Beside) beside its finding in one digit
local KEPT_HOURS = 30 * 24

local B, R = nil, nil         -- the stores of the first form and of the second
local nBefore = 0             -- of the item open, how many goings of the first form (they come first)
local cutoff = 0

local function Keep(text, at)
  return Get3(text, at + 11) >= cutoff
end

Saved.Part("goings", function(world)
  return (world.goings == nil or Runs.Valid(world.goings)) and (world.goings2 == nil or Runs.Valid(world.goings2))
end, function(world)
  B = Runs.Attach(world, "goings", WIDTH_BEFORE)
  R = Runs.Attach(world, "goings2", WIDTH)
  Saved.Store("goingsBefore", B)
  Saved.Store("goings", R)
end, function()
  Runs.Flush(B)
  Runs.Flush(R)
end)

function Goings.Store()
  return R
end

function Goings.Before()
  return B
end

-- Copies the first 19 bytes of a record into the record to add, kinds raised by `raise`.
local function Copy(rec, text, at, raise)
  Put(rec, 0, Get2(text, at) + raise, 2)
  for k = 3, WIDTH_BEFORE do
    rec[k] = string.byte(text, at + k - 1)
  end
end

local function Write(item, kind, trader, stack, price, hour, howAndLeft, window, clear, seller, signs, cheaper)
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
  Saved.Touch(item)
end

-- A count held inside 0 to `most`, whole.
local function Held(value, most)
  value = floor(value)
  if value < 0 then
    return 0
  end
  return value < most and value or most
end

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
  seller = seller and Digits.Fits(seller, 3) and seller or 0
  band = band and band >= 1 and band < BANDS and band or 0
  Write(item, kind, trader, stack, price, Held(Saved.Hours(when), Digits.Most(3)),
    how * LEFT_SPAN + Held(left, LEFT_SPAN - 1), Held(window, Digits.Most(2)), Held(clear, 9), seller,
    band + (ended and BANDS or 0), band > 0 and Held(cheaper or 0, Digits.Most(1)) or 0)
  return true
end

function Goings.Open(item)
  nBefore = Runs.Open(B, item)
  return nBefore + Runs.Open(R, item)
end

local function At(i)
  if i <= nBefore then
    return Runs.At(B, i)
  end
  return Runs.At(R, i - nBefore)
end

function Goings.Read(i)
  local text, at = At(i)
  local howAndLeft = Get2(text, at + 14)
  local how = floor(howAndLeft / LEFT_SPAN)
  return Get2(text, at), Get2(text, at + 2), Get2(text, at + 4), Get5(text, at + 6), EPOCH + Get3(text, at + 11) * 3600,
    how, howAndLeft - how * LEFT_SPAN, Get2(text, at + 16), Get1(text, at + 18)
end

function Goings.Signs(i)
  if i <= nBefore then
    return nil
  end
  local text, at = Runs.At(R, i - nBefore)
  local signs = Get1(text, at + 22)
  local found = floor(signs / BANDS)
  return Get3(text, at + 19), signs - found * BANDS, Get1(text, at + 23), found > 0, found > 0 and (found == 1 and 0 or found) or nil
end

-- Whether the record at `at` is of `trader`, ended by a sale and not yet judged.
local function Waits(text, at, trader)
  return Get2(text, at + 2) == trader and floor(Get1(text, at + 22) / BANDS) == 1
end

function Goings.Judge(item, trader, verdict)
  local n = Runs.Open(R, item)
  local from = nil
  for i = n, 1, -1 do
    local text, at = Runs.At(R, i)
    from = Waits(text, at, trader) and i or from
  end
  local judged, rec = 0, R.rec
  for i = from or n + 1, n do
    local text, at = Runs.At(R, i)
    Copy(rec, text, at, 0)
    for k = WIDTH_BEFORE + 1, WIDTH do
      rec[k] = string.byte(text, at + k - 1)
    end
    if Waits(text, at, trader) then
      Put(rec, 22, Get1(text, at + 22) % BANDS + BANDS * verdict(Get2(text, at), Get2(text, at + 4), Get5(text, at + 6),
        Get3(text, at + 19)), 1)
      judged = judged + 1
    end
    Runs.Add(R, item)
    Runs.Remove(R, i)
  end
  return judged
end

function Goings.Version(item)
  return Runs.Version(B, item) + Runs.Version(R, item)
end

-- Moves up to `most` of the key's records in store S to `into`, as Goings.Move. Returns moved, left.
local function MoveIn(S, from, into, raise, most)
  local n = Runs.Open(S, from)
  local moved = n < most and n or most
  for i = 1, moved do
    local text, at = Runs.At(S, i)
    Copy(S.rec, text, at, raise)
    for k = WIDTH_BEFORE + 1, S.w do
      S.rec[k] = string.byte(text, at + k - 1)
    end
    Runs.Add(S, into)
    Saved.Touch(into)
    Runs.Remove(S, i)
  end
  return moved, n - moved
end

function Goings.Move(from, into, raise, most)
  local moved, left = MoveIn(B, from, into, raise, most)
  if moved < most then
    local more
    more, left = MoveIn(R, from, into, raise, most - moved)
    moved = moved + more
  else
    left = left + Runs.Open(R, from)
  end
  if moved > 0 then
    Saved.Touch(from)
  end
  return moved, left
end

function Goings.Retain(now)
  if now then
    cutoff = Saved.Hours(now) - KEPT_HOURS
  end
  B.keep = now and Keep or nil
  R.keep = now and Keep or nil
end

GM.Goings = Goings
