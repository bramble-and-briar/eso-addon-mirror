-- Goings: the listings that went, by item. A going keeps the facts of how it went and no verdict, so any rule
-- can weigh it again.
--
--   Goings.Add(proof, item, kind, trader, stack, price, when, how, left, window, clear) -> true or false
--                                   writes one going. `proof` must be the proof of a whole read (Saved.Whole),
--                                   or for a going that was bought the proof of the purchase (Saved.Purchase):
--                                   with anything else nothing is written and false is returned. `when` is the
--                                   time it was found gone (kept to the hour); `how` is one of the values
--                                   below; `left` the hours the listing still had to run (held at 728);
--                                   `window` the hours since the listing was last seen (held at 8,099); `clear`
--                                   0 to 9 says how clear it was of cheaper copies elsewhere as it went (Reads
--                                   works it out; 9: none stood cheaper). Refused: a stack outside 1 to 8,099,
--                                   a price outside 0 to 5,904,899,999, a kind or trader outside 1 to 8,099, a
--                                   `how` outside 1 to 9
--   Goings.Open(item) -> n          how many goings; the cursor is the module's, good for this step
--   Goings.Read(i) -> kind, trader, stack, price, when, how, left, window, clear
--   Goings.Version(item)            rises whenever the item's goings change
--   Goings.Move(from, into, raise, most) -> moved, left
--                                   a fold's part: moves up to `most` of one item's goings to another, kinds
--                                   raised by `raise`, adding before removing, in this one step
--   Goings.Retain(now)              sets what merges shed: a going over 30 days old at `now` (the window in
--                                   which the rule counts a going as a sale); nil: nothing
--   Goings.Store()                  the Runs store, for Forget (upkeep merges it through Saved.Stores)
--   How a listing went, one of five, numbered as the old add-on numbered them: Goings.BOUGHT 1 (the player bought
--   it), Goings.FREE 2 (not shown, no cheaper one of its kind left at its own trader, not relisted),
--   Goings.UNDERCUT 3 (a cheaper one of its kind stayed at its own trader), Goings.RELISTED 4 (its seller put the
--   kind up anew), Goings.BOTH 5 (undercut and relisted). Goings.SEARCH 4 is added to the last four where a
--   search of the one item found it gone, not a read of the trader.
--
-- What is saved, at world.goings: a `Runs` store by item of 19-byte records: kind 2 digits, trader 2, stack 2,
-- price 5, when 3 (hours since 2026), how times 729 plus the hours left 2, window 2 (hours), clear 1.
local GM = GuildMarket
local Digits = GM.Digits
local Runs = GM.Runs
local Saved = GM.Saved

local Goings = {}

local Get1, Get2, Get3, Get5, Put = Digits.Get1, Digits.Get2, Digits.Get3, Digits.Get5, Digits.Put
local floor = math.floor
local EPOCH = Saved.EPOCH

Goings.BOUGHT, Goings.FREE, Goings.UNDERCUT, Goings.RELISTED, Goings.BOTH, Goings.SEARCH = 1, 2, 3, 4, 5, 4

local WIDTH = 19
local LEFT_SPAN = 729         -- hours left take 0 to 728 beside how it went
local KEPT_HOURS = 30 * 24

local R = nil
local cutoff = 0

local function Keep(text, at)
  return Get3(text, at + 11) >= cutoff
end

Saved.Part("goings", function(world)
  return world.goings == nil or Runs.Valid(world.goings)
end, function(world)
  R = Runs.Attach(world, "goings", WIDTH)
  Saved.Store("goings", R)
end, function()
  Runs.Flush(R)
end)

function Goings.Store()
  return R
end

local function Write(item, kind, trader, stack, price, hour, howAndLeft, window, clear)
  local rec = R.rec
  Put(rec, 0, kind, 2)
  Put(rec, 2, trader, 2)
  Put(rec, 4, stack, 2)
  Put(rec, 6, price, 5)
  Put(rec, 11, hour, 3)
  Put(rec, 14, howAndLeft, 2)
  Put(rec, 16, window, 2)
  Put(rec, 18, clear, 1)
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

function Goings.Add(proof, item, kind, trader, stack, price, when, how, left, window, clear)
  if how == Goings.BOUGHT then
    if not Saved.IsPurchase(proof) then
      return false
    end
  elseif not Saved.IsWhole(proof) then
    return false
  end
  if not (Digits.Fits(stack, 2) and stack >= 1 and Digits.Fits(price, 5) and Digits.Fits(kind, 2) and kind >= 1
      and Digits.Fits(trader, 2) and trader >= 1 and Digits.Fits(how, 1) and how >= 1 and how <= 9) then
    return false
  end
  Write(item, kind, trader, stack, price, Held(Saved.Hours(when), Digits.Most(3)),
    how * LEFT_SPAN + Held(left, LEFT_SPAN - 1), Held(window, Digits.Most(2)), Held(clear, 9))
  return true
end

function Goings.Open(item)
  return Runs.Open(R, item)
end

function Goings.Read(i)
  local text, at = Runs.At(R, i)
  local howAndLeft = Get2(text, at + 14)
  local how = floor(howAndLeft / LEFT_SPAN)
  return Get2(text, at), Get2(text, at + 2), Get2(text, at + 4), Get5(text, at + 6), EPOCH + Get3(text, at + 11) * 3600,
    how, howAndLeft - how * LEFT_SPAN, Get2(text, at + 16), Get1(text, at + 18)
end

function Goings.Version(item)
  return Runs.Version(R, item)
end

function Goings.Move(from, into, raise, most)
  local n = Runs.Open(R, from)
  local moved = n < most and n or most
  for i = 1, moved do
    local text, at = Runs.At(R, i)
    Write(into, Get2(text, at) + raise, Get2(text, at + 2), Get2(text, at + 4), Get5(text, at + 6),
      Get3(text, at + 11), Get2(text, at + 14), Get2(text, at + 16), Get1(text, at + 18))
    Runs.Remove(R, i)
  end
  if moved > 0 then
    Saved.Touch(from)
  end
  return moved, n - moved
end

function Goings.Retain(now)
  if now then
    cutoff = Saved.Hours(now) - KEPT_HOURS
    R.keep = Keep
  else
    R.keep = nil
  end
end

GM.Goings = Goings
