-- IndexKept: the copy of the index's numbers kept in the saved tree, so that after a UI load the Market stands in
-- the order of the prices worked out before it, at once, instead of filling as 30,000 items are priced again
-- (James, 2026-12-10: "wondering if we can store a cached copy, optionally, of the last prices before the reload
-- UI").
--
-- A reading orders by the numbers read back and makes every row it shows anew with Figures.Of, so no figure shown
-- comes from the copy. The numbers are taken back as trusted (Index.Take) where the copy was written by a UI load
-- whose index was settled (Index.Settled: a round of its sweep ended under the versions standing), under the stamp
-- standing (the code the numbers are made by, IndexCode, and the outside table held), less than SWEEP_H hours ago,
-- and no setting moved
-- since the UI load began; an item whose facts moved since the copy was written is taken as a hint (past EARLY_MOST
-- such, every item is), and a trader read since, or whose own figures moved since, or whose digest (its rank,
-- turnover, district, own flag and open window) differs from the one written, has its items marked as its move in a
-- UI load would (Index.Mark). The sweep then makes anew only what it would have made had the UI not loaded. Any
-- other copy is a hint, every number of it made anew by the sweep.
--
-- The trust is written beside the blocks (`trust`, `at`, `traders`) as the UI goes once the index is whole and
-- settled. What moves after that, in this UI load or a later one that writes no copy (Index.Hear), is marked in the
-- tree at once, so the tree the game saves next never pairs a trust with facts it was not written from: an item
-- whose facts moved goes on the list `moved`, a trader read or moved on `reads` (whole numbers, each once), and a
-- move no item or trader names (a setting the figures read, the outside table) lets the trust go, as do more than
-- EARLY_MOST items moved; `lost` then keeps why, for the next UI load's line. One line (N05) says as the UI goes what
-- was written and why, one (N02) what was taken back and why.
--
--   IndexKept.Read(deadlineMs) -> finished
--                        reads the copy back into the index, a block a piece, until Clock.Ms() reaches the
--                        deadline. True, at once, where nothing is left to read back (or nothing is kept); a call
--                        that read a block returns false, so its caller's own work begins in a later step. The
--                        Market's reading calls it before its first pass, so the first reading of a UI load
--                        finds the numbers and a UI load in which he never trades reads nothing
--   IndexKept.Write()    as the UI goes (features/wiring, at "ui goes"): writes the blocks that changed, in that
--                        one call. Nothing where the index is not whole (below)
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
-- finds every price as it was within the hour writes nothing (the hour made is kept: an item made in another hour
-- rewrites its block), and a UI load in which he never trades writes nothing. It is not
-- written while he plays: a trader's scan touches items of nearly every block, and a block written is 1.8 KB
-- made anew, the old text let go, and as much again in the pieces it is made of, strings of the sizes the
-- console's pool gives back least; as the UI goes for a reload that garbage goes with the UI. The UI goes at a
-- zone change and a logout too: a zone change after trading pays the same one frame at its loading screen, and
-- there the strings made stay in the pool until the next reload (one write's worth: the next reuses their room).
--
-- What it costs, measured on the owner's world (19,035 items; the Mac with the JIT off, the console some 13 times
-- the times; nothing here is measured on the console; read back in 202 ms on it, console.log 104770):
--   kept      27 bytes an item in the saved tree, held in memory for the whole UI load and written by the game
--             with the rest at every menu's close: 0.5 MB, 0.8 MB at 30,000 items
--   read      13 to 16 ms (ten runs by two measurers, medians 13.2 and 13.8): at 30,000 items some 0.3 s of
--             the console's time, about 25 of the first reading's steps at a menu's 12 ms. The first rows then
--             stand 48 ms after the ask and the 300th 101 ms, where pricing every item anew took 1.2 s
--   written   every block (the first writing, or the UI going half a day after the last): 36.5 ms and 1.1 MB of
--             strings made, 3.9 KB a block of which 1.8 KB is kept, beside the old text let go. At 30,000 items
--             some 0.75 s of the console's time and 1.8 MB, in the one frame as the UI goes. 120 of 289 blocks
--             two hours after the last writing (15 ms), 284 ten hours after, none where no figure moved (measured
--             before the hour made was kept: a day's round now rewrites every block it remade)
--
-- What is saved, at world.index: { form, blocks, trust, at, traders, moved, reads, lost }. `form` is Index.KEPT;
-- `trust` the stamp the blocks were written settled under (Stamp), `at` when, in whole seconds, and `traders` texts
-- of each trader's Digest as they were written, in five digits, TRADERS a text (all three missing: the copy is a
-- hint); `moved` and `reads` the items and traders that moved since, `lost` why a trust was let go. blocks[b] is one text of the items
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
local Traders = GM.Traders
local Outside = GM.Outside
local TraderTable = GM.TraderTable
local Index = GM.Index
local IndexCode = GM.IndexCode

local IndexKept = {}

local WIDTH = 27              -- the digits of an item: three numbers of nine
local PER = 66                -- items a block: 1,782 bytes, under the 1,799 a saved text may have (Text.LONGEST)
local SPLIT = 90 ^ 4          -- a number under 2^53 is two that Digits holds: under 90^5 over this, under 90^4 the rest
local TRADERS = 350           -- traders' digests a text: 1,750 bytes
local DIGEST = 90 ^ 5         -- a digest is a whole number under this: five digits
local EARLY_MOST = 2048       -- items named before the copy is read back that are noted one by one; past it none is
                              -- trusted (a scan's whole store before the Market opens)

local floor, ceil = math.floor, math.ceil
local Put, Get4, Get5 = Digits.Put, Digits.Get4, Digits.Get5

Settings.Default("keepMarket", true)

local world = nil
local kept = nil              -- world.index, where a copy is held
local read, readAt = false, 1 -- whether the copy was read back in this UI load, and the next block to read
local whole = false           -- a round of the sweep has ended in this UI load: the index holds every item
local changed, changedCount = {}, 0     -- [block] = true: the blocks to write
local trust, trustAt, trustTraders, lostAt = nil, nil, nil, nil  -- the copy's trust as the tree opened, or why none
-- The items and traders that moved since the trust was written (each once; `over` past EARLY_MOST items), for the
-- reading back and for the tree; whether the copy is still to be read back; whether it is trusted, why not, and how
-- many numbers were taken of each kind; and the line said of a trust written this UI load let go after.
local moved, movedCount, reads, over = {}, 0, {}, false
local expecting, trusted, why, taken, hints, toldLost, refused = false, false, nil, 0, 0, true, 0
local lodged, stale = 0, 0                             -- of those taken: noted under a trader gone from, kept marked
local settingsAt, tableAt = -1, 0                      -- the settings' version as the tree opened
local buf = {}

local function On()
  return Settings.Get("keepMarket") == true
end

local function Forget()
  moved, movedCount, reads, over = {}, 0, {}, false
end

-- The trust in the tree is let go, and why kept for the next UI load's line.
local function Lose(reason)
  if kept and kept.trust then
    kept.trust, kept.at, kept.traders, kept.moved, kept.reads, kept.lost = nil, nil, nil, nil, nil, reason
    if not toldLost then
      toldLost = true
      Log.Add("engine N05", "index: the trust written with the copy of the Market's numbers is let go: %s", reason)
    end
  end
end

-- One number on a list of the tree's, each once (`seen`); false where the list is past `most`.
local function Mark(list, seen, n, count, most)
  if seen[n] then
    return count
  end
  if count >= most then
    return false
  end
  seen[n] = true
  if kept and kept.trust then
    local held = type(kept[list]) == "table" and kept[list] or {}
    held[#held + 1] = n
    kept[list] = held
  end
  return count + 1
end

-- What the index tells (Index.Hear): a making changed what is kept of an item (its block is to be written), or the
-- facts of an item, a trader or every item moved (marked in the tree, as the reading back reads them).
local function Note(item, also)
  if item and not also then
    local block = floor((item - 1) / PER) + 1
    if not changed[block] then
      changed[block], changedCount = true, changedCount + 1
    end
  elseif not (expecting or kept and kept.trust) or over then
    return
  elseif item then
    local count = Mark("moved", moved, item, movedCount, EARLY_MOST)
    over = count == false
    movedCount = count or movedCount
    if over then
      Lose(string.format("the facts of more than %.0f items moved after it was written", EARLY_MOST))
    end
  elseif also then
    Mark("reads", reads, also, 0, math.huge)
  else
    Lose("a setting the prices read or the outside table moved after it was written")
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
  kept, expecting = nil, false
end

local function Sound(copy)
  return type(copy) == "table" and copy.form == Index.KEPT and type(copy.blocks) == "table"
end

Saved.Part("index", function()
  return true
end, function(w)
  world, kept = w, nil
  read, readAt = false, 1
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
  trust, trustAt, trustTraders, lostAt = kept and kept.trust, kept and kept.at, kept and kept.traders, kept and kept.lost
  Forget()
  local list = type(trust) == "string" and kept.moved
  for i = 1, type(list) == "table" and #list or 0 do
    moved[list[i]], movedCount = true, movedCount + 1
  end
  list = type(trust) == "string" and kept.reads
  for i = 1, type(list) == "table" and #list or 0 do
    reads[list[i]] = true
  end
  over = movedCount > EARLY_MOST
  expecting, trusted, why, taken, hints, toldLost, refused = type(trust) == "string", false, nil, 0, 0, true, 0
  lodged, stale = 0, 0
  settingsAt = Index.FigureSettings()
  Heed()
end)

local function Number(text, at)
  return Get5(text, at) * SPLIT + Get4(text, at + 5)
end

-- What the trust rests on beyond the facts: the form, the code the numbers are made by (IndexCode,
-- settled by tools/manifest: not the add-on's version, so a release that changes no price keeps the copy), the outside table held.
local function Stamp()
  local _, _, at = Outside.Copy()
  return string.format("%.0f %s %.0f", Index.KEPT, IndexCode.DIGEST, at or 0)
end

-- A whole number under DIGEST that moves with what a making reads of the trader and a move of its own figures makes
-- its items anew for: its rank (in twentieths), turnover, district, own flag and open window.
local function Digest(trader)
  local rank, turn, place, _, _, own = TraderTable.Arrays()
  local from, at = TraderTable.Open(trader)
  local t = turn[trader]
  local h = (rank[trader] and floor(rank[trader] * 20 + 0.5) or 21) * 2 + (own[trader] == 1 and 1 or 0)
  h = ((t and t > 0 and floor(math.log(t) * 2 ^ 20 + 0.5) or -1) * 47 + h) * 4099 + (place[trader] or 0)
  return (h % DIGEST * 7919 + floor(from or 0) % 1000003 * 131 + floor(at or 0) % 1000003) % DIGEST
end

-- The digest a trader had as the copy was written; nil where none was kept.
local function KeptDigest(trader)
  local text = trustTraders[ceil(trader / TRADERS)]
  local at = (trader - 1) % TRADERS * 5 + 1
  if type(text) ~= "string" or #text < at + 4 then
    return nil
  end
  return Get5(text, at)
end

-- Why the copy is a hint as its reading back begins; nothing where it is trusted (the traders' table then looked at,
-- so that Took can tell a trader that moved while it was read).
local function Doubt(now)
  if type(trust) ~= "string" or type(trustAt) ~= "number" or type(trustTraders) ~= "table" then
    return type(lostAt) == "string" and ("its trust was let go: " .. lostAt)
      or "the copy was written by an index not settled, or a fact moved after"
  elseif trust ~= Stamp() then
    return "the copy was written under other pricing code or another outside table (" .. trust .. ")"
  elseif trustAt > now or now - trustAt >= Index.SWEEP_H * 3600 then
    return string.format("the copy was written %.1f h ago", (now - trustAt) / 3600)
  elseif over then
    return string.format("the facts of more than %.0f items moved since it was written", EARLY_MOST)
  elseif Index.FigureSettings() ~= settingsAt then
    return "a setting moved before it was read back"
  end
  TraderTable.At(now)         -- (its first making in this UI load is no move: the digests say what moved)
  Index.Trust()
  tableAt = TraderTable.Version()
  return nil
end

-- The copy is read back: the traders read or moved since it was written, whose digest differs or that moved while
-- it was read have their items marked, and one line says what was taken.
local function Took()
  local marked = 0
  for trader = 1, trusted and Traders.Count() or 0 do
    local was = KeptDigest(trader)
    if reads[trader] or was and was ~= Digest(trader) or TraderTable.Moved(trader) > tableAt then
      Index.Mark(trader)                   -- (moved while the copy was read back, a block a step, too)
      marked = marked + 1
    end
  end
  if taken + hints > 0 then
    Log.Add("engine N02", "index: the numbers of %.0f item(s) kept from before this UI load were read back: %.0f taken as " ..
      "made, %.0f to be made anew%s; the items of %.0f trader(s) read or moved since marked; %.0f item(s) whose facts " ..
      "moved since it was written taken as hints; %.0f kept marked (stale as it was written) taken as hints; %.0f with " ..
      "a going at a trader that no longer lists it taken as made, noted under those traders from their facts",
      taken + hints, taken, hints, why and (" (" .. why .. ")") or "", marked, refused, stale, lodged)
  end
  expecting = false
end

-- One block's items handed to the index; returns how many it held.
local function Give(block, text, count)
  local item = (block - 1) * PER
  for at = 1, #text, WIDTH do
    item = item + 1
    if item > count then
      break
    end
    local k1 = Number(text, at)
    local as, noted = Index.Take(item, k1, Number(text, at + 9), Number(text, at + 18), trusted and not moved[item])
    if as ~= nil then
      taken, hints = taken + (as and 1 or 0), hints + (as and 0 or 1)
      refused = refused + (trusted and moved[item] and 1 or 0)
      stale = stale + (trusted and not moved[item] and not as and 1 or 0)
      lodged = lodged + (noted and 1 or 0)
    end
  end
end

function IndexKept.Read(deadlineMs)
  if read then
    return true
  end
  Heed()
  if kept and not On() then
    LetGo()
  end
  local count = Items.Count()
  local last = kept and ceil(count / PER) or 0
  if readAt == 1 and last > 0 then
    why = Doubt(Clock.Seconds())
    trusted = why == nil
    if why then
      toldLost = true                     -- (a hint now; kept so is a hint at the next UI load too)
      Lose(why)
    end
  end
  while readAt <= last do
    local text = kept.blocks[readAt]
    if type(text) == "string" and #text % WIDTH == 0 then
      Give(readAt, text, count)
    end
    readAt = readAt + 1
    if readAt <= last and Clock.Ms() >= deadlineMs then
      return false
    end
  end
  read = true
  Took()
  return last == 0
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

-- What the copy in the tree holds as the UI goes, in words, for N05.
local function Holds()
  if kept.trust then
    return string.format("it holds the trust written before, %.0f item(s) and %.0f trader(s) moved since",
      type(kept.moved) == "table" and #kept.moved or 0, type(kept.reads) == "table" and #kept.reads or 0)
  end
  return "it holds no trust (" .. tostring(kept.lost or "none was written") .. ")"
end

function IndexKept.Write()
  if not world then
    return
  end
  if not On() then
    LetGo()
    Log.Add("engine N05", "index: as the UI goes, no copy of the Market's numbers is kept (Keep prices across reloads off)")
    return
  end
  if not whole then
    if kept then
      Log.Add("engine N05", "index: as the UI goes, the copy of the Market's numbers is left as it was: no round of " ..
        "the index's sweep ended in this UI load; %s", Holds())
    end
    return
  end
  Index.Check()                     -- (a move of a trader's figures not yet looked at marks its items before the blocks)
  local blocks = ceil(Items.Count() / PER)
  if not kept then
    -- Nothing is held: every block there is an item for is written.
    kept = { form = Index.KEPT, blocks = {} }
    world.index = kept
    for item = 1, Items.Count(), PER do
      Note(item)
    end
  end
  local written = changedCount
  for block = 1, blocks do
    if changed[block] then
      changed[block] = nil
      Block(block)
    end
  end
  changedCount = 0
  local settled = Index.Settled()
  kept.trust, kept.at, kept.traders, kept.moved, kept.reads = nil, nil, nil, nil, nil
  kept.lost = not settled and ("the index was not settled as the UI went: a setting the prices read or the outside " ..
    "table moved after its last round began") or nil
  Forget()
  toldLost = not settled
  if settled then
    local traders = {}
    for first = 1, Traders.Count(), TRADERS do
      local n = 0
      for trader = first, math.min(first + TRADERS - 1, Traders.Count()) do
        n = Put(buf, n, Digest(trader), 5)
      end
      traders[#traders + 1] = Digits.Text(buf, 1, n)
    end
    kept.trust, kept.at, kept.traders = Stamp(), floor(Clock.Seconds()), traders
  end
  Log.Add("engine N05", "index: as the UI goes, the copy of the Market's numbers is written: %.0f block(s) of %.0f anew; " ..
    "%s", written, blocks, settled and "trusted: the next UI load takes its numbers as made" or ("not trusted (" ..
    kept.lost .. "): the next UI load makes every kept item anew"))
end

-- Switched off, the copy is let go at once (no making need follow: no figure reads the setting).
Signal.On(Settings.CHANGED, function(name)
  if name == "keepMarket" and world then
    Heed()
    if not On() then
      LetGo()
    end
  end
end)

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
