-- Narrow: a fact in fewer digits: its kind and stack in two, an hour in two, a going whole in 14 bytes. Numbers in,
-- numbers out: nothing is read from the tree or kept here but what is handed in.
--
--   Narrow.Terms(kind, stack) -> code; or nothing, "kind" or "stack"
--                               the kind and the stack as one number of two digits: a kind of 1 to 35 with a stack of 1 to
--                               200 is (kind - 1) x 200 + stack, 1 to 7,000; a kind of 36 to 1,099 with a stack of 1 is
--                               7,000 + kind. Any other pair has none, and which of the two is past its room is said (a
--                               stacked good of a 36th kind: the kind). 0 and 7,001 to 7,035 stand for nothing
--   Narrow.Goods(code) -> kind, stack   back again
--   Narrow.Hour(two, anchor) -> hour   the hour that two digits (an hour modulo 8,100) stand for beside `anchor`: the one
--                               within 4,050 of it. So what a record says follows from the saved tree alone, whatever the
--                               clock says and however long the player was away; the anchor is saved beside the store
--   Narrow.Fits(hour, anchor)   whether a writer may keep the hour beside that anchor: within Narrow.FAR (3,000) of it
--
--   Narrow.GOING                14, the bytes of a going:
--       trader 2 . the terms 2 . the price of the stack 4 . the hour it was found gone 2 (modulo 8,100) .
--       how it went x 729 + the hours it had left 2 . its clear digit x 810 + its window in hours 2
--     how: 1 to 9 as facts/Goings numbers them; 10, a going that went free and was ended by its guild's sale
--   Narrow.Put(rec, anchor, kind, trader, stack, price, hour, how, left, window, clear, ended) -> true; or nothing and
--                               what does not fit
--                               writes a going's 14 bytes into rec. What does not fit is one of these: a pair with
--                               no terms (kind, stack), a price past 65,609,999, a window past 809, an hour that may not
--                               be kept, ended by a sale otherwise than free (how). Nothing is rounded or held at a limit
--                               to make it fit
--   Narrow.Read(text, at, anchor) -> kind, trader, stack, price, hour, how, left, window, clear, ended
--                               the going whose 14 bytes begin at `at`
local GM = GuildMarket
local Digits = GM.Digits

local Narrow = {}

local Get2, Get4, Put = Digits.Get2, Digits.Get4, Digits.Put
local floor, abs = math.floor, math.abs

Narrow.GOING, Narrow.FAR = 14, 3000

local STACKED, STACKS = 35, 200             -- the kinds that may be stacked, and the most of a stack
local SINGLES = STACKED * STACKS            -- added to the kind of a single piece
local SINGLE_MOST = Digits.Most(2) - SINGLES
local PRICE_MOST, TURN = Digits.Most(4), Digits.Most(2) + 1
local LEFTS, WINDOWS = 729, 810             -- the hours left take 0 to 728 beside how it went; a window 0 to 809
local FREE, SOLD = 2, 10                    -- Goings.FREE; the way of going that is FREE and ended by a sale

function Narrow.Terms(kind, stack)
  if kind <= STACKED and stack <= STACKS then
    return (kind - 1) * STACKS + stack
  elseif stack == 1 and kind <= SINGLE_MOST then
    return SINGLES + kind
  end
  return nil, kind <= STACKED and "stack" or "kind"
end

function Narrow.Goods(code)
  if code > SINGLES then
    return code - SINGLES, 1
  end
  local before = floor((code - 1) / STACKS)
  return before + 1, code - before * STACKS
end

function Narrow.Hour(two, anchor)
  local from = anchor - TURN / 2
  return from + (two - from) % TURN
end

function Narrow.Fits(hour, anchor)
  return abs(hour - anchor) <= Narrow.FAR
end

-- A going as the six numbers of its record; or nothing and what does not fit.
local function Numbers(anchor, kind, trader, stack, price, hour, how, left, window, clear, ended)
  local code, why = Narrow.Terms(kind, stack)
  if not code then
    return nil, why
  elseif price > PRICE_MOST then
    return nil, "price"
  elseif window >= WINDOWS then
    return nil, "window"
  elseif not Narrow.Fits(hour, anchor) then
    return nil, "hour"
  elseif ended and how ~= FREE then
    return nil, "how"
  end
  return trader, code, price, hour % TURN, (ended and SOLD or how) * LEFTS + left, clear * WINDOWS + window
end

-- And back again.
local function Fields(anchor, trader, code, price, two, howAndLeft, clearAndWindow)
  local kind, stack = Narrow.Goods(code)
  local how, clear = floor(howAndLeft / LEFTS), floor(clearAndWindow / WINDOWS)
  return kind, trader, stack, price, Narrow.Hour(two, anchor), how == SOLD and FREE or how, howAndLeft - how * LEFTS,
    clearAndWindow - clear * WINDOWS, clear, how == SOLD
end

function Narrow.Put(rec, anchor, ...)
  local trader, code, price, two, howAndLeft, clearAndWindow = Numbers(anchor, ...)
  if not trader then
    return nil, code
  end
  Put(rec, 0, trader, 2)
  Put(rec, 2, code, 2)
  Put(rec, 4, price, 4)
  Put(rec, 8, two, 2)
  Put(rec, 10, howAndLeft, 2)
  Put(rec, 12, clearAndWindow, 2)
  return true
end

function Narrow.Read(text, at, anchor)
  return Fields(anchor, Get2(text, at), Get2(text, at + 2), Get4(text, at + 4), Get2(text, at + 8),
    Get2(text, at + 10), Get2(text, at + 12))
end

GM.Narrow = Narrow
