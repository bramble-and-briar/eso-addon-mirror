-- Passes: a rule's work over an item's facts as a list of passes, so that the making of an item with thousands of facts
-- can be left between two pieces and gone on with in the next frame (engine/Figures), and runs whole for any other.
--
-- A pass is one of
--   { over = NAME, run = fn }   fn(In, Out, from, to) takes the facts `from` to `to` of the In[NAME] there are ("listings",
--                               "sales", "goings"): each once, in order, in as many calls as it takes
--   { step = fn }               fn(In, Out, budget, first) does about `budget` facts' worth of work and returns true once
--                               the pass is over; `first` true at its first call, where it begins anew whatever an
--                               item let go half way left behind
-- What a pass sums it keeps in locals of its rule's file, so its figures do not hang on where it was cut.
--
--   Passes.PIECE                the facts a piece takes: some 0.05 ms on the Mac, under a millisecond on the console
--   Passes.Whole(list, In, Out)     every pass to its end
--   Passes.Begin(list)          the list is begun
--   Passes.Piece(In, Out) -> true or false     a piece of the list begun; true once its last pass is over
local GM = GuildMarket

local Passes = {}

Passes.PIECE = 64

local huge = math.huge
local PIECE = Passes.PIECE

function Passes.Whole(list, In, Out)
  for p = 1, #list do
    local pass = list[p]
    if pass.run then
      pass.run(In, Out, 1, In[pass.over])
    else
      local first = true
      while not pass.step(In, Out, huge, first) do
        first = false
      end
    end
  end
end

local under, at, done = nil, 1, 0          -- the list, its pass, and the facts of it taken (-1: not begun)

function Passes.Begin(list)
  under, at, done = list, 1, -1
end

function Passes.Piece(In, Out)
  local pass = under[at]
  local over
  if pass.run then
    local n, from = In[pass.over], (done > 0 and done or 0) + 1
    local to = from + PIECE - 1 < n and from + PIECE - 1 or n
    pass.run(In, Out, from, to)
    done, over = to, to >= n
  else
    over, done = pass.step(In, Out, PIECE, done < 0), 0
  end
  if over then
    at, done = at + 1, -1
  end
  return under[at] == nil
end

GM.Passes = Passes
