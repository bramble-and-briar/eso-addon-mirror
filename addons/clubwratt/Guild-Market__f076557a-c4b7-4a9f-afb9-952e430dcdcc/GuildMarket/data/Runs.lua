-- Runs: for each key (an item's number, or a trader's) its run of fixed-width records.
--
--   local R = Runs.Attach(parent, field, width [, options])
--                               reads the store saved at parent[field] (made empty where there is none) whose
--                               records are `width` bytes; options.block and options.recent set the sizes below
--   R.rec                       the record to add: a buffer of `width` byte codes the caller fills with Digits.Put
--   Runs.Add(R, key)            adds R.rec to the key's run
--   Runs.Open(R, key) -> n      how many records the key has; the cursor is the store's, good for this step
--   Runs.At(R, i) -> text, at   the text and the place in it of the cursor's i-th record, to read with Digits
--   Runs.Remove(R, i)           takes the cursor's i-th record out of its run
--   Runs.Take(R, key)           takes the record R.rec holds out of the key's run, with no cursor: its caller has read
--                               it there and the key's version has not moved since
--   Runs.Settle(R, key)         writes out what is gathered of the key since the last flush, as opening it does: with it a
--                               run changed by Runs.Take is saved in the texts it would have been by a cursor
--   Runs.Flush(R)               writes what Add and Remove gathered into the saved tree; a caller ends its step
--                               with it (Open does it too where the key it opens has something gathered, and
--                               so does a gathering of one block's worth)
--   Runs.Waits(R) -> true or false   whether what is gathered may wait for the next flush: written then, it makes the very
--                               texts it would make now (it is under a small text's bytes with the one it joins), so a
--                               caller with more to do in the same step puts the flush off and no text is made twice. (Of a
--                               step that both adds and removes, the texts may come in another order: the same records)
--   Runs.Version(R, key)        a number that rises whenever the key's run changes (not saved). While it stands a cursor
--                               opened anew has the same records in the same places, whatever a merge moved between
--   Runs.Waiting(R)             how many adds and removals wait for a merge; it falls as a merge folds them
--   Runs.Bare(R)                the store holds nothing: no block, and nothing waits
--   Runs.Count(R) -> n          how many records the store holds, by the headers of its blocks and the entries that wait (each
--                               removal taken for one record): every block is looked at, so it is for a tree's opening
--   Runs.Net(R) -> n            the adds that wait less the removals
--   R.tally                     what a ledger of the store is kept by (facts/Ledger, which reads it and sets it back):
--                               `moved` (anything of it is new), `added` and `taken` (the calls of Add and Remove, so one lost on
--                               its way to the saved tree is missed by the next merge's count),
--                               `shed` (records a merge left out for keep), `missed` (removals a merge folded that found no
--                               record), and `ended`, as a merge has ended: the `records` it left in the base, counted off
--                               its blocks, and `idle`, removals still waiting of records that keep refused meanwhile
--   R.bytes                     the bytes of the base's texts, kept as merges change them: with R.entries, what tells a ledger
--                               whether another build wrote the store
--   Runs.Merging(R)             a merge (data/RunsMerge) is under way
--   Runs.Valid(saved)           the saved part has a store's shape
--   R.keep = function(text, at, key) -> true or false
--                               set by the store's owner: a merge leaves out a record it refuses, in the runs
--                               it writes anew (a sweep: in every run). It only answers: it may be asked again of a
--                               record, and a merge let go leaves in what it refused
--   R.shed = function(text, at, key)   called for each record refused, in the step that takes it out of the saved tree;
--                               not for one that a removal written while the merge ran had taken from the readers
--   R.folded = function(R, last, isSweep)   called as a merge has put a stretch of the base into the saved tree, in that same
--                               step, after its R.shed calls. `last`: the merge has ended with it.
--                               `isSweep`: keep was asked of every record the store held as the merge began
--
-- What is saved, at parent[field]:
--   base    blocks of text in key order. A block is runs one after another: a header of 4 bytes (the key in 3
--           digits, how many records follow in 1) and that many records. A run of over 89 records, or one that
--           crosses into the next block, repeats its header.
--   recent  blocks of text in the order written. A block is one mark byte ("+" adds, "-" removals) and
--           entries of 3 + width bytes: the key, then the record (for a removal: the record to take out).
--
-- A write appends to `recent`: one block for a page of records, not a block rewritten for each. A read joins the
-- key's run in the base (found by binary search over each block's first key, held as numbers) with its recent
-- adds, and takes out one equal record for each removal. Two tables of numbers, made again at load by one walk of
-- `recent`, say where each key's recent entries are: `head[key]` is its newest entry and `prev[entry]` the one
-- before; an entry's number gives its block and place by arithmetic.
--
-- The merge that folds `recent` into the base is data/RunsMerge.lua. While it runs, the blocks it takes stand first in
-- `recent`, in key order, and R.sorted lists them (their adds and their removals, each block by its first key), so a read
-- finds a key's entries there by search; the two tables hold only what was written after them. As a stretch is folded
-- its blocks leave the front of `recent`: R.gone is how many have, so block b lies at recent[b - R.gone] and a block's
-- number, which the entries' numbers and the cursor rest on, never changes while a merge runs.
-- No text written is longer than its block's size, and none reaches 1,800 bytes.
local GM = GuildMarket
local Digits = GM.Digits

local Runs = {}

local byte, floor = string.byte, math.floor
local Get1, Get3, Put, TextOf, Same, Sum = Digits.Get1, Digits.Get3, Digits.Put, Digits.Text, Digits.Same, Digits.Sum

-- The most bytes of a base block. Smaller blocks cost more texts in the saved file and were measured to save next
-- to nothing: on the owner world (tools/alloc and tools/saved, 2026-12-09) a large trader's rescan and its merges
-- made 7.6 MB at 1,700 bytes, 7.5 at 850 and 7.4 at 425, while the saved tree grew from 4.38 MB to 4.51 and 4.74.
local BLOCK_BYTES = 1700
-- The most bytes of a recent block a write begins. A small write is joined to the last block while that is
-- under JOIN_BYTES: joining makes the block anew, so a long block is left as it is and a new one begun.
local RECENT_BYTES = 1000
local JOIN_BYTES = 128

local KEY, HEAD, RUN_MOST = 3, 4, 89
Runs.KEY, Runs.HEAD, Runs.RUN_MOST = KEY, HEAD, RUN_MOST
local ADDS, REMOVALS = 43, 45       -- the mark bytes "+" and "-"
local STRIKE_WALK = 256             -- removals times records up to which each removal walks the records
-- Past that the removals are put at places by a few of their bytes, and each record asks its own bytes' place: so many
-- places (primes, so that every byte counts), four for each removal until the last. The six bytes are a listing's price
-- and end, a going's price, time and hours left: of a heavy item's records few share them.
local PLACES = { 61, 251, 1021, 4093 }
local MARK_AT, MARK = 8, 6

local function LoadBase(R)
  local base, first, n, bytes = R.s.base, {}, 0, 0
  while base[n + 1] do
    n = n + 1
    first[n], bytes = Get3(base[n], 1), bytes + #base[n]
  end
  R.first, R.nb, R.bytes = first, n, bytes
end

-- Notes `count` entries of block `block`, after the `have` it holds already, under their keys.
local function Index(R, block, have, keys, from, count)
  local head, prev = R.head, R.prev
  local entry = (block - 1) * R.cap + have
  for i = from, from + count - 1 do
    entry = entry + 1
    local key = keys[i]
    local before = head[key]
    if before then                    -- (a place set to nothing is still a place: most keys have one entry)
      prev[entry] = before
    end
    head[key] = entry
  end
end

-- Walks `recent` into the two tables, but for its first `sorted` blocks (a merge's: R.sorted finds their entries).
-- (R.unsound: the two tables are not what `recent` holds. Set while they are made or added to, so that memory refused in the
-- middle of it, which leaves them half made, has them made anew before they are read again: Sound.)
local function LoadRecent(R, sorted)
  local head, prev, isRem = R.head, R.prev, R.isRem
  R.unsound = true
  for k in pairs(head) do
    head[k] = nil
  end
  for k in pairs(prev) do
    prev[k] = nil
  end
  local recent, stride, cap = R.s.recent, R.stride, R.cap
  local n, entries = 0, 0
  while n < sorted do
    n = n + 1
    entries = entries + (#recent[n] - 1) / stride
  end
  while recent[n + 1] do
    n = n + 1
    local text = recent[n]
    isRem[n] = byte(text, 1) == REMOVALS
    local entry = (n - 1) * cap
    for at = 2, #text, stride do
      entry = entry + 1
      local key = Get3(text, at)
      local before = head[key]
      if before then
        prev[entry] = before
      end
      head[key] = entry
    end
    entries = entries + (#text - 1) / stride
  end
  R.rc, R.entries, R.gone, R.unsound = n, entries, 0, false
end

-- The tables made anew where a refusal left them half made: a merge under way is let go with them. (New ones: Lua itself, refused
-- as a table grows, may leave in it places no key reaches, which clearing passes by and a later growth brings back.)
local function Sound(R)
  if R.unsound then
    R.head, R.prev = {}, {}
    R.merge, R.sorted, R.sealed, R.cn, R.ckey = nil, nil, 0, 0, nil
    LoadRecent(R, 0)
  end
end

local SHORTEST = { base = HEAD, recent = 1 + KEY }     -- the fewest bytes a block of each part can have

function Runs.Valid(saved)
  if type(saved) ~= "table" or type(saved.base) ~= "table" or type(saved.recent) ~= "table" then
    return false
  end
  for name, least in pairs(SHORTEST) do
    for _, text in pairs(saved[name]) do
      if type(text) ~= "string" or #text < least then
        return false
      end
    end
  end
  return true
end

function Runs.Attach(parent, field, width, options)
  if not Runs.Valid(parent[field]) then
    parent[field] = { base = {}, recent = {} }
  end
  local stride = KEY + width
  local cap = floor((GM.Text.LONGEST - 1) / stride)
  local fresh = floor(((options and options.recent or RECENT_BYTES) - 1) / stride)
  local R = {
    parent = parent, field = field, s = parent[field], w = width, stride = stride,
    block = math.max(HEAD + width, options and options.block or BLOCK_BYTES),
    cap = cap,                                    -- entries a recent block can hold: an entry's number counts by it
    fresh = math.max(1, math.min(cap, fresh)),    -- entries a recent block is given
    head = {}, prev = {}, isRem = {}, ver = {},
    rec = {},
    aBuf = {}, aKeys = {}, aN = 0,                -- adds gathered: bytes from aBuf[2], their keys, how many
    rBuf = {}, rKeys = {}, rN = 0,                -- removals gathered, the same way
    cSrc = {}, cAt = {}, cn = 0, ckey = nil,      -- the cursor: each record's block (base: +, recent: -) and place
    xSrc = {}, xAt = {},                          -- the removals met while a cursor is made
    places = {}, after = {},                      -- Strike's: the removal at each place, and the next one there
    told = 0,                                     -- how many gathered entries Runs.Waits has let wait
    unsound = false, done = 0, doing = nil, lentAt = nil, lent = nil,     -- (memory refused in the middle: LoadRecent, Write)
    sealed = 0,                                   -- recent blocks a merge under way will take: none is added to
    gone = 0,                                     -- of those, how many it has folded (they left the front of `recent`)
    sorted = nil,                                 -- and where the others' entries are, by key (data/RunsMerge)
    merge = nil, headBuf = {},
    emptied = 0,                                  -- how often the whole store was let go: a part of every version
    tally = { moved = false, added = 0, taken = 0, shed = 0, missed = 0, ended = nil },
  }
  LoadBase(R)
  LoadRecent(R, 0)
  return R
end

-- Writes `m` gathered entries to `recent`: into the last block while it has room, then into new blocks.
-- (Refused memory, it goes on at the next flush from the entries whose text already stands in `recent`: R.done, of the adds
-- or the removals as R.doing says.)
local function Write(R, mark, buf, keys, m)
  local recent, stride, fresh, gone = R.s.recent, R.stride, R.fresh, R.gone
  local done, last = R.done, R.rc
  local counted = done                -- (those stand in `recent` already, so its count holds them)
  if R.lentAt then
    buf[R.lentAt], R.lentAt = R.lent, nil
  end
  R.unsound, R.doing = true, mark
  if done == 0 and last > R.sealed then
    local text = recent[last - gone]
    local have = (#text - 1) / stride
    if byte(text, 1) == mark and #text < JOIN_BYTES and have < fresh then
      local take = math.min(m, fresh - have)
      recent[last - gone] = text .. TextOf(buf, 2, 1 + take * stride)
      R.done = take
      Index(R, last, have, keys, 1, take)
      done = take
    end
  end
  while done < m do
    local take = math.min(m - done, fresh)
    local from = 1 + done * stride      -- the place before this block's first entry lends itself to the mark
    R.lent, R.lentAt = buf[from], from
    buf[from] = mark
    last = last + 1
    recent[last - gone] = TextOf(buf, from, from + take * stride)
    buf[from], R.lentAt = R.lent, nil
    R.done = done + take
    R.isRem[last] = mark == REMOVALS
    Index(R, last, 0, keys, done + 1, take)
    done = done + take
  end
  R.rc, R.entries, R.done, R.doing, R.unsound = last, R.entries + m - counted, 0, nil, false
end

function Runs.Flush(R)
  Sound(R)
  if R.doing == REMOVALS then          -- (refused in the middle: they are ended before an add gathered since is written)
    Write(R, REMOVALS, R.rBuf, R.rKeys, R.rN)
    R.rN = 0
  end
  if R.aN > 0 then
    Write(R, ADDS, R.aBuf, R.aKeys, R.aN)
    R.aN = 0
  end
  if R.rN > 0 then
    Write(R, REMOVALS, R.rBuf, R.rKeys, R.rN)
    R.rN = 0
  end
  R.told = 0
end

function Runs.Waits(R)
  local m = R.aN + R.rN
  if m == 0 then
    return true
  elseif R.aN > 0 and R.rN > 0 then
    return false                      -- (adds are written before removals: later ones would come before these)
  end
  local size, have, last = 1, 0, R.rc
  if last > R.sealed then
    local text = R.s.recent[last - R.gone]
    if byte(text, 1) == (R.aN > 0 and ADDS or REMOVALS) and #text < JOIN_BYTES then
      size, have = #text, (#text - 1) / R.stride
    end
  end
  if size + m * R.stride >= JOIN_BYTES or have + m >= R.fresh then
    return false
  end
  R.told = m
  return true
end

function Runs.Add(R, key)
  local n, buf, rec = R.aN, R.aBuf, R.rec
  local at = Put(buf, 1 + n * R.stride, key, KEY)
  for k = 1, R.w do
    buf[at + k] = rec[k]
  end
  R.aKeys[n + 1] = key
  R.ver[key] = (R.ver[key] or 0) + 1       -- (all that may ask for memory comes before the count: refused, nothing is gathered)
  R.aN = n + 1
  local tally = R.tally
  tally.moved, tally.added = true, tally.added + 1
  if R.aN >= R.cap then
    Runs.Flush(R)
  end
end

function Runs.Version(R, key) return R.emptied + (R.ver[key] or 0) end

function Runs.Waiting(R) return R.entries + R.aN + R.rN end

-- How many records a base block holds, by its headers.
local function Records(text, w)
  local n, p, len = 0, 1, #text
  while p <= len do
    local count = Get1(text, p + 3)
    n, p = n + count, p + HEAD + count * w
  end
  return n
end

function Runs.Net(R)
  local n, recent = 0, R.s.recent
  for b = 1, R.rc - R.gone do
    local entries = (#recent[b] - 1) / R.stride
    n = byte(recent[b], 1) == REMOVALS and n - entries or n + entries
  end
  return n
end

function Runs.Count(R)
  local n = Runs.Net(R)
  for b = 1, R.nb do
    n = n + Records(R.s.base[b], R.w)
  end
  return n
end

function Runs.Bare(R) return R.nb == 0 and Runs.Waiting(R) == 0 end

function Runs.Merging(R) return R.merge ~= nil end

-- Where the key's run begins in the base: its block and the place of its first header; nothing where it has none.
local function Locate(R, key)
  local first = R.first
  local lo, hi, j = 1, R.nb, 0      -- j: the last block whose first key is under the key
  while lo <= hi do
    local mid = floor((lo + hi) / 2)
    if first[mid] < key then
      j = mid
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  if j > 0 then
    local text, w = R.s.base[j], R.w
    local p, len = 1, #text
    while p <= len do
      local k = Get3(text, p)
      if k == key then
        return j, p
      elseif k > key then
        return nil
      end
      p = p + HEAD + Get1(text, p + 3) * w
    end
  end
  if first[j + 1] == key then
    return j + 1, 1
  end
  return nil
end

-- Adds the key's base records, from its first header at block b place p, to the cursor after its n-th.
-- Returns the new count and where the run ends: the block and place of what follows it.
local function TakeBase(R, key, b, p, n)
  local base, first, w, nb = R.s.base, R.first, R.w, R.nb
  local cSrc, cAt = R.cSrc, R.cAt
  local text = base[b]
  local len = #text
  while true do
    if p > len then
      b, p = b + 1, 1
      if b > nb or first[b] ~= key then
        break
      end
      text = base[b]
      len = #text
    end
    if Get3(text, p) ~= key then
      break
    end
    local count = Get1(text, p + 3)
    p = p + HEAD
    for _ = 1, count do
      n = n + 1
      cSrc[n], cAt[n] = b, p
      p = p + w
    end
  end
  return n, b, p
end

-- Adds the key's entries in a merge's sorted blocks of one mark (`list`: R.sorted.adds or .removals) to the places
-- `src` and `at`, after their n-th: each block's number times `sign`, and the record's place. Returns the new count.
local function TakeSorted(R, list, key, src, at, n, sign)
  local recent, gone, stride, blocks, first = R.s.recent, R.gone, R.stride, list.blocks, list.first
  local lo, hi, j = list.from, list.n, list.from     -- j: the last block whose first key is under the key
  while lo <= hi do
    local mid = floor((lo + hi) / 2)
    if first[mid] < key then
      j = mid
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  for i = j, list.n do
    if first[i] > key then
      break
    end
    local b = blocks[i]
    local text, from = recent[b - gone], 0           -- from: its entries that are under the key
    if first[i] < key then
      lo, hi = 1, (#text - 1) / stride - 1
      while lo <= hi do
        local mid = floor((lo + hi) / 2)
        if Get3(text, 2 + mid * stride) < key then
          lo = mid + 1
        else
          hi = mid - 1
        end
      end
      from = lo
    end
    for p = 2 + from * stride, #text, stride do
      if Get3(text, p) ~= key then
        return n
      end
      n = n + 1
      src[n], at[n] = sign * b, p + KEY
    end
  end
  return n
end

-- Adds the key's recent adds (of those outside a merge's sorted blocks, the ones numbered up to `limit`, where one is
-- given) to the cursor in the order written, and notes its removals. Returns the new count and how many removals.
local function TakeRecent(R, key, n, limit)
  local prev, isRem, cap, stride = R.prev, R.isRem, R.cap, R.stride
  local cSrc, cAt, xSrc, xAt = R.cSrc, R.cAt, R.xSrc, R.xAt
  local x = 0
  if R.sorted then
    n = TakeSorted(R, R.sorted.adds, key, cSrc, cAt, n, -1)
    x = TakeSorted(R, R.sorted.removals, key, xSrc, xAt, x, 1)
  end
  local entry, from = R.head[key], n + 1
  while entry do
    if not limit or entry <= limit then
      local b = floor((entry - 1) / cap) + 1
      local at = 2 + ((entry - 1) % cap) * stride + KEY
      if isRem[b] then
        x = x + 1
        xSrc[x], xAt[x] = b, at
      else
        n = n + 1
        cSrc[n], cAt[n] = -b, at
      end
    end
    entry = prev[entry]
  end
  local to = n      -- the chain runs newest first: turn the adds round
  while from < to do
    cSrc[from], cSrc[to] = cSrc[to], cSrc[from]
    cAt[from], cAt[to] = cAt[to], cAt[from]
    from, to = from + 1, to - 1
  end
  return n, x
end

-- The cursor's records that are left once those marked (block 0) are taken out, moved up. Returns how many.
local function Close(R, n)
  local cSrc, cAt = R.cSrc, R.cAt
  local kept = 0
  for i = 1, n do
    if cSrc[i] ~= 0 then
      kept = kept + 1
      cSrc[kept], cAt[kept] = cSrc[i], cAt[i]
    end
  end
  return kept
end

-- Marks out of the cursor's n records the first that equals each of the x removals noted: many of them. The removals stand
-- at places by their marks, and one walk of the records asks each one's place for a removal its bytes equal, and ends with
-- the last removal.
local function StrikeMany(R, n, x)
  local base, recent, w, gone = R.s.base, R.s.recent, R.w, R.gone
  local cSrc, cAt, xSrc, xAt = R.cSrc, R.cAt, R.xSrc, R.xAt
  local places, after, cap = R.places, R.after, PLACES[1]
  for k = 2, #PLACES do
    cap = cap < x * 4 and PLACES[k] or cap
  end
  local long, from = w >= MARK, w >= MARK_AT + MARK and MARK_AT or w - MARK
  for p = #places + 1, cap do
    places[p] = 0
  end
  for j = #after + 1, x do            -- (made before a place is filled: refused memory between, the places would keep removals)
    after[j] = 0
  end
  for j = x, 1, -1 do
    local out, at = recent[xSrc[j] - gone], xAt[j]
    local p = (long and Sum(out, at + from, MARK) or Sum(out, at, w)) % cap + 1
    after[j], places[p] = places[p], j
  end
  local left = x
  for i = 1, n do
    local src, at = cSrc[i], cAt[i]
    local text = src > 0 and base[src] or recent[-src - gone]
    local p
    if long then                      -- (Sum's own arithmetic, with no call: every record passes here)
      local a, b, c, d, e, f = byte(text, at + from, at + from + 5)
      p = (((((a * 131 + b) * 131 + c) * 131 + d) * 131 + e) % 4294967291 * 131 + f) % 4294967291 % cap + 1
    else
      p = Sum(text, at, w) % cap + 1
    end
    local j, before = places[p], 0
    while j ~= 0 do
      if Same(text, at, recent[xSrc[j] - gone], xAt[j], w) then
        if before == 0 then
          places[p] = after[j]
        else
          after[before] = after[j]
        end
        cSrc[i], left = 0, left - 1
        break
      end
      before, j = j, after[j]
    end
    if left == 0 then
      break
    end
  end
  for p = 1, left > 0 and cap or 0 do
    places[p] = 0
  end
end

-- Takes out of the cursor's n records one equal record for each of the x removals noted, the first that equals it.
-- Returns the new count. Few of them: each removal walks the records.
local function Strike(R, n, x)
  if x * n > STRIKE_WALK then
    StrikeMany(R, n, x)
    return Close(R, n)
  end
  local base, recent, w, gone = R.s.base, R.s.recent, R.w, R.gone
  local cSrc, cAt, xSrc, xAt = R.cSrc, R.cAt, R.xSrc, R.xAt
  for j = 1, x do
    local out, outAt = recent[xSrc[j] - gone], xAt[j]
    for i = 1, n do
      local src = cSrc[i]
      if src ~= 0 and Same(src > 0 and base[src] or recent[-src - gone], cAt[i], out, outAt, w) then
        cSrc[i] = 0
        break
      end
    end
  end
  return Close(R, n)
end

-- Whether an add or a removal of the key is gathered and not yet written, past the first `told`.
local function Gathered(R, key, told)
  local keys = R.aKeys
  for i = told + 1, R.aN do
    if keys[i] == key then
      return true
    end
  end
  keys = R.rKeys
  for i = told + 1, R.rN do
    if keys[i] == key then
      return true
    end
  end
  return false
end

function Runs.Open(R, key)
  Sound(R)
  if (R.aN > 0 or R.rN > 0) and Gathered(R, key, 0) then
    Runs.Flush(R)
  end
  local n = 0
  local b, p = Locate(R, key)
  if b then
    n = TakeBase(R, key, b, p, 0)
  end
  local x
  n, x = TakeRecent(R, key, n, nil)
  if x > 0 then
    n = Strike(R, n, x)
  end
  R.cn, R.ckey = n, key
  return n
end

function Runs.At(R, i)
  local src = R.cSrc[i]
  if src > 0 then
    return R.s.base[src], R.cAt[i]
  end
  return R.s.recent[-src - R.gone], R.cAt[i]
end

-- Counts a removal of the key among those gathered, its bytes put into place by its caller. All that may ask for memory comes
-- before the count: refused, nothing is gathered (a removal counted without its bytes would be written with an earlier one's).
local function Removing(R, key)
  local n, tally = R.rN + 1, R.tally
  R.ver[key] = (R.ver[key] or 0) + 1
  R.rKeys[n] = key
  R.rN = n
  tally.moved, tally.taken = true, tally.taken + 1
  if n >= R.cap then
    Runs.Flush(R)
  end
end

function Runs.Remove(R, i)
  local key = R.ckey
  if not key or i < 1 or i > R.cn then
    error("Runs.Remove: no such record under the cursor", 2)
  end
  local text, from = Runs.At(R, i)
  local buf, at = R.rBuf, Put(R.rBuf, 1 + R.rN * R.stride, key, KEY)
  for k = 1, R.w do
    buf[at + k] = byte(text, from + k - 1)
  end
  Removing(R, key)
end

function Runs.Settle(R, key)
  if Gathered(R, key, R.told) and not Runs.Waits(R) then
    Runs.Flush(R)
  end
end

function Runs.Take(R, key)
  local buf, rec, at = R.rBuf, R.rec, Put(R.rBuf, 1 + R.rN * R.stride, key, KEY)
  for k = 1, R.w do
    buf[at + k] = rec[k]
  end
  Removing(R, key)
end

-- The reader's parts the merge in data/RunsMerge.lua writes runs with.
Runs.LoadRecent, Runs.TakeBase, Runs.TakeRecent, Runs.Strike, Runs.Records = LoadRecent, TakeBase, TakeRecent, Strike, Records
Runs.Sound = Sound

GM.Runs = Runs
