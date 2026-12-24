-- DryRun: his own saved data put into the narrower records nothing writes yet, and read back, before the first of them is
-- written: his console holds the only copy there is, and a record misread would look like a plausible price.
--
-- The question its lines answer: does every vanished listing he has come back from the 14-byte form as it was, and how many
-- would have to stay in the wide one, and why? (Round 2, C1: the writer of world.goings3 waits for an export whose lines say 0
-- unequal.) And, for a narrower listing should it ever be needed, what of his would not fit its 12 bytes.
--
--   facts A05: the 14-byte form of a vanished listing, tried on every one stored: 85,211 tried, 0 unequal; 12 would stay in
--          the wide form (kind 3, stack 0, price 9, window 0, hour 0, how 0); the highest kind 41, stack 200, price 71,000,000,
--          window 340 h; 2,663 of them through a text; 43,607 of 43,607 items looked at, in 4,900 steps of 5,102 ms, the longest
--          2 ms; by the ledger the store holds 85,211, with 0 changes while the pass ran; 1,204 of the first form are not tried
--   facts A05: the 14-byte form of a vanished listing, tried on those written in this UI load: 1,204 tried, 0 unequal; ...
--   facts A06: a listing in 12 bytes (no such form is built): 261,623 stored, of which 310 would not fit (kind 300, stack 0, price
--          10, end 0); the highest kind 212, stack 200, price 99,000,000
--
-- The ledger's figure (facts/Ledger) is a count apart from the reading that finds an item's goings: where the pass came to its end
-- and the two are further apart than the changes meanwhile explain, "THEY DIFFER": goings stand that the add-on does not read.
-- "Unequal": the going went into the 14 bytes and came back with another field; the first such is written out, all ten fields
-- as they were. "Would stay in the wide form": it does not fit, and is counted by the first thing that does not (facts/Narrow).
-- "Through a text": put into 14 bytes of text and read from them, as a store does; the others by the numbers alone, which makes
-- no garbage. Every going written goes through a text.
--
-- It runs where the support log is on as the add-on settles, once a UI load, as a BACKGROUND job. While any other job is there it
-- takes one small piece a frame and leaves the rest of the frame's share to that one (a merge begun after it would wait behind
-- it: work/Work gives a rank's jobs their steps in the order they came); alone it goes on to its deadline. The world
-- left before its end (a loading screen too) writes what it came to so far. Nothing of the tree is changed.
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Text = GM.Text
local Signal = GM.Signal
local Work = GM.Work
local Loop = GM.Loop
local Memory = GM.Memory
local Digits = GM.Digits
local Saved = GM.Saved
local Narrow = GM.Narrow
local Ledger = GM.Ledger
local Listings = GM.Listings
local Goings = GM.Goings
local Items = GM.Items

local DryRun = {}

local PRICE_MOST = Digits.Most(4)
local LISTING = { "kind", "stack", "price", "end" }

local job, told = nil, 0             -- the pass; how many written goings the last line told of

-- The counts by cause, as text.
local function Causes(wide, causes)
  local said, all = {}, 0
  for i = 1, #causes do
    said[i] = causes[i] .. " " .. Text.Count(wide[causes[i]])
    all = all + wide[causes[i]]
  end
  return all, table.concat(said, ", ")
end

local function Tried(C, which, how)
  local wide, by = Causes(C.wide, Narrow.CAUSES)
  local first = C.first and Text.Format("; the first unequal: kind %s, trader %s, stack %s, price %s, hour %s, how %s, hours left %s, window %s, clear %s, ended by a sale %s",
    unpack(C.first)) or ""
  Log.Add("facts A05", "the 14-byte form of a vanished listing, tried on %s: %s tried, %s unequal; %s would stay in the wide form (%s); "
    .. "the highest kind %s, stack %s, price %s, window %s h; %s of them through a text%s%s", which, Text.Count(C.tried),
    Text.Count(C.unequal), Text.Count(wide), by, Text.Count(C.most.kind), Text.Count(C.most.stack), Text.Count(C.most.price),
    Text.Count(C.most.window), Text.Count(C.texts), how, first)
end

-- The item's listings from the from-th on: the one to go on from, or nothing.
local function Listed(L, item, from, deadline)
  local n = Listings.Open(item)
  for i = from, n do
    local kind, _, stack, price, ends = Listings.Read(i)
    local code, cause = Narrow.Terms(kind, stack)
    cause = cause or price > PRICE_MOST and "price" or not Narrow.Fits(Saved.Hours(ends), L.hour) and "end" or nil
    L.n = L.n + 1
    if not code or cause then
      L.wide[cause] = L.wide[cause] + 1
    end
    local most = L.most
    most.kind, most.stack = kind > most.kind and kind or most.kind, stack > most.stack and stack or most.stack
    most.price = price > most.price and price or most.price
    if i < n and Clock.Ms() >= deadline then
      return i + 1
    end
  end
  return nil
end

-- What the ledger has of the store, beside what the pass read of it.
local function Beside(run)
  local held, changes = Ledger.Of("goings"), Ledger.Changes("goings") - run.changes
  if not held then
    return "; no ledger of the store"
  end
  local off = run.item > Items.Count() and math.abs(held - run.goings.tried) > changes
  return Text.Format("; by the ledger the store holds %s, with %s changes while the pass ran%s; %s of the first form are not tried",
    Text.Count(held), Text.Count(changes), off and ": THEY DIFFER" or "", Text.Count(Ledger.Of("goingsBefore") or 0))
end

local function Say(run)
  Tried(run.goings, "every one stored", Text.Format("; %s of %s items looked at, in %s steps of %.0f ms, the longest %.0f ms%s",
    Text.Count(run.item - 1), Text.Count(Items.Count()), Text.Count(run.steps), run.ms, run.longest, Beside(run)))
  local L = run.listings
  local wide, by = Causes(L.wide, LISTING)
  Log.Add("facts A06", "a listing in 12 bytes (no such form is built): %s stored, of which %s would not fit (%s); the highest kind %s, "
    .. "stack %s, price %s", Text.Count(L.n), Text.Count(wide), by, Text.Count(L.most.kind), Text.Count(L.most.stack), Text.Count(L.most.price))
end

-- One item's goings, then its listings, as far as the deadline lets it.
local function Piece(run, deadline)
  if not run.listing then
    run.from = Goings.DryItem(run.goings, run.item, run.from, deadline) or 1
    run.listing = run.from == 1
    return
  end
  run.from = Listed(run.listings, run.item, run.from, deadline) or 1
  if run.from == 1 then
    run.item, run.listing = run.item + 1, false
  end
end

local function Step(run, deadline)
  local began = Clock.Ms()
  repeat
    Piece(run, deadline)
  until run.item > Items.Count() or Work.Count() > 1 or Clock.Ms() >= deadline
  local took = Clock.Ms() - began
  run.ms, run.steps, run.longest = run.ms + took, run.steps + 1, took > run.longest and took or run.longest
  if run.item <= Items.Count() then
    return false
  end
  Say(run)
  run.said = true
  return true
end

local function Settled()
  if job or not Saved.World() or not Log.On() or Items.Count() == 0 then
    return
  end
  job = { name = "the narrow form's dry run", rank = Work.BACKGROUND, step = Step, item = 1, from = 1, listing = false, goings = Narrow.Counts(),
    listings = { n = 0, hour = Saved.Hours(Clock.Seconds()), wide = { kind = 0, stack = 0, price = 0, ["end"] = 0 },
      most = { kind = 0, stack = 0, price = 0 } },
    ms = 0, steps = 0, longest = 0, changes = Ledger.Changes("goings") }
  Work.Add(job)
end

local function Goes()
  if not Log.On() or not Saved.World() then
    return
  end
  if job and not job.said and job.steps > 0 then
    Say(job)
  end
  if Goings.Dry().tried > told then
    told = Goings.Dry().tried
    Tried(Goings.Dry(), "those written in this UI load", "")
  end
end

if Memory.Pool() then
  Loop.Settled("the narrow form's dry run", Settled)
  Signal.On(Loop.GOES, Goes)
end

GM.DryRun = DryRun
