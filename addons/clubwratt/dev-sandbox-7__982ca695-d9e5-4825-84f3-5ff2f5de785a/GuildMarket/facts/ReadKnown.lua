-- ReadKnown: what the read open (facts/Reads) knows, shared with its end (facts/ReadEnd): the read's plain values
-- and the known set, each listing by its place. Nothing of it is saved.
--
--   ReadKnown.r                 the read's plain values (facts/Reads sets them as a read begins; its header and
--                               facts/ReadEnd's say what each means)
--   ReadKnown.item, .kind, .stack, .price, .hour, .seller, .state, .next
--                               the known set, by place: each listing's item, kind, stack, price, end (hours),
--                               seller's place at the trader and state, and the next known listing of its item.
--                               r.before is how many listings were known as the read began (the first places),
--                               r.counted how many of those its line counts
--   ReadKnown.first, .listed, .placeOf, .sellerAt, .toGather, .newItems
--                               by item, its first known listing; the items in the trader's list; by a seller's
--                               number, its place at the trader; by a place, its seller's number; the items to gather (at a whole read's end, its
--                               standing items); the items the page under way added
--   ReadKnown.UNSEEN, STAYED, NEW, PAIRED, TAKEN, LAPSED, SHOWN_BEFORE, DUE
--                               a known listing's states (facts/Reads' header says how each comes; DUE: inside the
--                               scope of a read ending, not shown, to be told apart by its end's steps)
--   ReadKnown.Know(item, kind, stack, price, hour, seller, state) -> place    adds one to the known set
--   ReadKnown.Like(item, kind, stack, price, seller, state, hour, slack) -> place or nothing
--                               the known listing of those facts in that state whose end is nearest `hour` and
--                               within `slack` hours of it
--   ReadKnown.Empty(t)          empties a table in place
--   ReadKnown.counted, .went, .lapsed   by age band (1 to 5, Traders.AgeBand), the read's own counted before, went
--                               and lapsed, each changed where its count is (r.counted, r.went, r.lapsed)
--   ReadKnown.Band(counts, i, by)   adds `by` to the band of known listing i in `counts`: its age as the line's
--                               window opened (r.ageFrom, Reads.Begin), from its end less the 30 days it runs
--   ReadKnown.Zero(counts)      every band to 0
local GM = GuildMarket
local Saved = GM.Saved
local Traders = GM.Traders

local ReadKnown = {}

ReadKnown.UNSEEN, ReadKnown.STAYED, ReadKnown.NEW, ReadKnown.PAIRED, ReadKnown.TAKEN, ReadKnown.LAPSED,
  ReadKnown.SHOWN_BEFORE, ReadKnown.DUE = 0, 1, 2, 3, 4, 5, 6, 7

-- The read that is open: `r` holds its plain values, the arrays below what it knows.
local r = { open = false, kept = false, number = 0 }     -- kept: ended not whole, it may be opened again (Reads.Again)
local kItem, kKind, kStack, kPrice, kHour, kSeller, kState, kNext = {}, {}, {}, {}, {}, {}, {}, {}
local first = {}

ReadKnown.r = r
ReadKnown.item, ReadKnown.kind, ReadKnown.stack, ReadKnown.price, ReadKnown.hour = kItem, kKind, kStack, kPrice, kHour
ReadKnown.seller, ReadKnown.state, ReadKnown.next = kSeller, kState, kNext
ReadKnown.first, ReadKnown.listed, ReadKnown.placeOf, ReadKnown.toGather, ReadKnown.newItems = first, {}, {}, {}, {}
ReadKnown.sellerAt = {}
ReadKnown.counted, ReadKnown.went, ReadKnown.lapsed = { 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0 }, { 0, 0, 0, 0, 0 }

local RUN_S = 30 * 86400              -- a listing runs 30 days from when it was put up

function ReadKnown.Band(counts, i, by)
  local b = Traders.AgeBand(r.ageFrom - (Saved.OfHours(kHour[i]) - RUN_S))
  counts[b] = counts[b] + by
end

function ReadKnown.Zero(counts)
  for b = 1, 5 do
    counts[b] = 0
  end
end

function ReadKnown.Empty(t)
  for k in pairs(t) do
    t[k] = nil
  end
end

function ReadKnown.Know(item, kind, stack, price, hour, seller, state)
  local n = r.known + 1
  r.known = n
  kItem[n], kKind[n], kStack[n], kPrice[n], kHour[n], kSeller[n], kState[n] = item, kind, stack, price, hour, seller, state
  kNext[n] = first[item]
  first[item] = n
  return n
end

function ReadKnown.Like(item, kind, stack, price, seller, state, hour, slack)
  local best, bestApart = nil, slack + 1
  local i = first[item]
  while i do
    if kState[i] == state and kKind[i] == kind and kStack[i] == stack and kPrice[i] == price and kSeller[i] == seller then
      local apart = kHour[i] - hour
      if apart < 0 then
        apart = -apart
      end
      if apart < bestApart then
        best, bestApart = i, apart
      end
    end
    i = kNext[i]
  end
  return best
end

GM.ReadKnown = ReadKnown
