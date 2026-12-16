-- IndexKept: the copy of the index's numbers kept in the saved tree, so that after a UI load the Market stands in
-- the order of the prices worked out before it, at once, instead of filling as 30,000 items are priced again
-- (James, 2026-12-10: "wondering if we can store a cached copy, optionally, of the last prices before the reload
-- UI").
--
-- What is kept is a hint and nothing else. Numbers read back are stale from the start (Index.Take): a reading
-- orders by them, makes every row it shows anew with Figures.Of, and the index's sweep makes every item anew behind
-- it, as it does after any UI load. So a copy that is old, or of facts that changed since, costs a row its place
-- until the sweep has passed, and can show no wrong figure; nothing has to be proven of the copy but its form.
--
--   IndexKept.Read(deadlineMs) -> finished
--                        reads the copy back into the index, a block a piece, until Clock.Ms() reaches the
--                        deadline. True, at once, where nothing is left to read back (or nothing is kept); a call
--                        that read a block returns false, so its caller's own work begins in a later step. The
--                        Market's reading calls it before its first pass, so the first reading of a UI load
--                        finds the numbers and a UI load in which he never trades reads nothing
--   IndexKept.Write()    as the UI goes (features/wiring, at "ui goes"): writes the blocks that changed, in that
--                        one call, and says so in one line. Nothing where the index is not whole (below)
--   the setting keepMarket   true: the copy is kept. false: nothing is read or written, and a copy held is let
--                        go as the tree opens, at the next reading, when the index next settles or as the UI
--                        goes. The index's makings are heard only while it is true, as it stood when the tree
--                        opened, at the first reading and at the index's last settling
--
-- When it is written, and why then. A block is written from the index's numbers as they stand, so the index has
-- to be whole first: a round of its sweep has ended in this UI load ("index settled" with swept), which made
-- every item anew. Before that the index holds what the copy gave it, or only the few items priced one by one
-- (a tooltip's) in a UI load that never read the copy back, and a block written from those few would let the
-- others' kept numbers go. From then on the blocks holding an item whose kept numbers a making changed are marked
-- (Index.Hear) and written as the UI goes, so the copy is the Market as it stood at the reload, a round that
-- finds every price as it was writes nothing, and a UI load in which he never trades writes nothing. It is not
-- written while he plays: a trader's scan touches items of nearly every block, and a block written is 1.8 KB
-- made anew, the old text let go, and as much again in the pieces it is made of, strings of the sizes the
-- console's pool gives back least; as the UI goes for a reload that garbage goes with the UI. The UI goes at a
-- zone change and a logout too: a zone change after trading pays the same one frame at its loading screen, and
-- there the strings made stay in the pool until the next reload (one write's worth: the next reuses their room).
--
-- What it costs, measured on the owner's world (19,035 items; the Mac with the JIT off, the console some 13 times
-- the times; nothing here is measured on the console but what the two lines will say):
--   kept      27 bytes an item in the saved tree, held in memory for the whole UI load and written by the game
--             with the rest at every menu's close: 0.5 MB, 0.8 MB at 30,000 items
--   read      13 to 16 ms (ten runs by two measurers, medians 13.2 and 13.8): at 30,000 items some 0.3 s of
--             the console's time, about 25 of the first reading's steps at a menu's 12 ms. The first rows then
--             stand 48 ms after the ask and the 300th 101 ms, where pricing every item anew took 1.2 s
--   written   every block (the first writing, or the UI going half a day after the last): 36.5 ms and 1.1 MB of
--             strings made, 3.9 KB a block of which 1.8 KB is kept, beside the old text let go. At 30,000 items
--             some 0.75 s of the console's time and 1.8 MB, in the one frame as the UI goes. 120 of 289 blocks
--             two hours after the last writing (15 ms), 284 ten hours after, none where no figure moved
--
-- What is saved, at world.index: { form, blocks }. `form` is Index.KEPT. blocks[b] is one text of the items
-- (b - 1) x PER + 1 to b x PER, an item's three kept numbers in 27 digits (each number as what is over 90^4 in
-- five digits, then the rest in four); a block never written is missing, and the last is as long as the items
-- there were. A copy of another form or shape is let go as the tree opens (one log line): it is made again.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Signal = GM.Signal
local Digits = GM.Digits
local Saved = GM.Saved
local Settings = GM.Settings
local Items = GM.Items
local Index = GM.Index

local IndexKept = {}

local WIDTH = 27              -- the digits of an item: three numbers of nine
local PER = 66                -- items a block: 1,782 bytes, under the 1,799 a saved text may have (Digits.LONGEST)
local SPLIT = 90 ^ 4          -- a number under 2^53 is two that Digits holds: under 90^5 over this, under 90^4 the rest

local floor, ceil = math.floor, math.ceil
local Put, Get4, Get5 = Digits.Put, Digits.Get4, Digits.Get5

Settings.Default("keepMarket", true)

local world = nil
local kept = nil              -- world.index, where a copy is held
local read, readAt = false, 1 -- whether the copy was read back in this UI load, and the next block to read
local readItems, readMs, readSteps = 0, 0, 0
local whole = false           -- a round of the sweep has ended in this UI load: the index holds every item
local changed, changedCount = {}, 0     -- [block] = true: the blocks to write
local buf = {}

local function On()
  return Settings.Get("keepMarket") == true
end

-- A making changed what is kept of an item's numbers: its block is to be written.
local function Note(item)
  local block = floor((item - 1) / PER) + 1
  if not changed[block] then
    changed[block], changedCount = true, changedCount + 1
  end
end

-- The index's makings are heard while the copy is kept, and cost nothing while it is not.
local function Heed()
  Index.Hear(On() and Note or nil)
end

local function LetGo()
  if world then
    world.index = nil
  end
  kept = nil
end

local function Sound(copy)
  return type(copy) == "table" and copy.form == Index.KEPT and type(copy.blocks) == "table"
end

Saved.Part("index", function()
  return true
end, function(w)
  world, kept = w, nil
  read, readAt, readItems, readMs, readSteps = false, 1, 0, 0, 0
  for block in pairs(changed) do
    changed[block] = nil
  end
  changedCount, whole = 0, false
  if w.index ~= nil and not Sound(w.index) then
    Log.Add("saved D01", "the Market's order kept from before had another form and is let go: it is kept again")
    w.index = nil
  end
  kept = w.index
  if kept and not On() then
    LetGo()
  end
  Heed()
end)

local function Number(text, at)
  return Get5(text, at) * SPLIT + Get4(text, at + 5)
end

-- One block's items handed to the index; returns how many it held.
local function Give(block, text, count)
  local item, held = (block - 1) * PER, 0
  for at = 1, #text, WIDTH do
    item = item + 1
    if item > count then
      break
    end
    Index.Take(item, Number(text, at), Number(text, at + 9), Number(text, at + 18))
    held = held + 1
  end
  return held
end

function IndexKept.Read(deadlineMs)
  if read then
    return true
  end
  Heed()
  if kept and not On() then
    LetGo()
  end
  local began = Clock.Ms()
  local count = Items.Count()
  local last = kept and ceil(count / PER) or 0
  readSteps = readSteps + 1
  while readAt <= last do
    local text = kept.blocks[readAt]
    if type(text) == "string" and #text % WIDTH == 0 then
      readItems = readItems + Give(readAt, text, count)
    end
    readAt = readAt + 1
    if readAt <= last and Clock.Ms() >= deadlineMs then
      readMs = readMs + Clock.Ms() - began
      return false
    end
  end
  read = true
  if last == 0 then
    return true
  end
  Log.Add("engine N02", "index: the numbers of %.0f item(s) of %.0f, kept from before this UI load, were read back in " ..
    "%.0f ms over %.0f step(s) of the first reading; the sweep makes each anew", readItems, count,
    readMs + Clock.Ms() - began, readSteps)
  return false
end

local function PutNumber(n, value)
  local over = floor(value / SPLIT)
  n = Put(buf, n, over, 5)
  return Put(buf, n, value - over * SPLIT, 4)
end

local function Block(block)
  local first = (block - 1) * PER + 1
  local last = first + PER - 1
  last = last < Items.Count() and last or Items.Count()
  local n = 0
  for item = first, last do
    local k1, k2, k3 = Index.Kept(item)
    n = PutNumber(PutNumber(PutNumber(n, k1), k2), k3)
  end
  kept.blocks[block] = Digits.Text(buf, 1, n)
end

function IndexKept.Write()
  if not world then
    return
  end
  if not On() then
    LetGo()
    return
  end
  if not whole then
    return
  end
  local began, blocks = Clock.Ms(), ceil(Items.Count() / PER)
  if not kept then
    -- Nothing is held: every block there is an item for is written.
    kept = { form = Index.KEPT, blocks = {} }
    world.index = kept
    for item = 1, Items.Count(), PER do
      Note(item)
    end
  end
  local wrote = changedCount
  for block = 1, blocks do
    if changed[block] then
      changed[block] = nil
      Block(block)
    end
  end
  changedCount = 0
  if wrote > 0 then
    Log.Add("engine N02", "index: %.0f block(s) of %.0f of the items' numbers written as the UI went, to be kept across " ..
      "a UI load, in %.0f ms", wrote, blocks, Clock.Ms() - began)
  end
end

Signal.On("index settled", function(swept)
  if not world then
    return
  end
  Heed()
  if not On() then
    LetGo()
  end
  whole = whole or swept == true
end)

GM.IndexKept = IndexKept
