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
--   Runs.Flush(R)               writes what Add and Remove gathered into the saved tree; a caller ends its step
--                               with it (Open does it too where the key it opens has something gathered, and
--                               so does a gathering of one block's worth)
--   Runs.Version(R, key)        a number that rises whenever the key's run changes (not saved)
--   Runs.Waiting(R)             how many adds and removals wait for a merge
--   Runs.MergeBegin(R [, sweep])  begins folding the recent part into the base; a sweep writes every block anew
--   Runs.MergeStep(R [, deadlineMs]) -> finished
--                               one block's work, or work until Clock.Ms() reaches the deadline
--   Runs.Merge(R [, sweep])     a whole merge at once
--   Runs.Merging(R)             a merge is under way
--   Runs.Valid(saved)           the saved part has a store's shape
--   R.keep = function(text, at, key) -> true or false
--                               set by the store's owner: a merge leaves out a record it refuses, in the runs
--                               it writes anew (a sweep: in every run)
--   R.swapped = function(R)     called once as a merge ends, in the same step as its swap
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
-- A merge builds the new base aside: a block no changed key falls in is shared with the old base as it is, the
-- others are written anew, each once. At its end the store's saved table is replaced in one assignment by one
-- that holds the new base and the recent blocks written since the merge began. Until then the saved tree holds
-- the old base and all of `recent`, so it is whole at every step, and a merge cut short is simply not done.
-- No text written is longer than its block's size, and none reaches 1,800 bytes.
local GM = GuildMarket
local Digits = GM.Digits
local Clock = GM.Clock

local Runs = {}

local byte, sub, floor, concat, sort, char = string.byte, string.sub, math.floor, table.concat, table.sort, string.char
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
local ADDS, REMOVALS = 43, 45       -- the mark bytes "+" and "-"
local TAIL_KEYS = 32                -- keys past the base's last that one step of a merge writes
local STRIKE_WALK = 256             -- removals times records up to which each removal walks the records

local function LoadBase(R)
  local base, first, n = R.s.base, {}, 0
  while base[n + 1] do
    n = n + 1
    first[n] = Get3(base[n], 1)
  end
  R.first, R.nb = first, n
end

-- Notes `count` entries of block `block`, after the `have` it holds already, under their keys.
local function Index(R, block, have, keys, from, count)
  local head, prev = R.head, R.prev
  local entry = (block - 1) * R.cap + have
  for i = from, from + count - 1 do
    entry = entry + 1
    local key = keys[i]
    prev[entry] = head[key]
    head[key] = entry
  end
end

local function LoadRecent(R)
  local head, prev, isRem = R.head, R.prev, R.isRem
  for k in pairs(head) do
    head[k] = nil
  end
  for k in pairs(prev) do
    prev[k] = nil
  end
  local recent, stride, cap = R.s.recent, R.stride, R.cap
  local n, entries = 0, 0
  while recent[n + 1] do
    n = n + 1
    local text = recent[n]
    isRem[n] = byte(text, 1) == REMOVALS
    local entry = (n - 1) * cap
    for at = 2, #text, stride do
      entry = entry + 1
      local key = Get3(text, at)
      prev[entry] = head[key]
      head[key] = entry
    end
    entries = entries + (#text - 1) / stride
  end
  R.rc, R.entries = n, entries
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
  local cap = floor((Digits.LONGEST - 1) / stride)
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
    sums = {}, slots = { 0, 0, 0, 0, 0, 0, 0, 0 }, slotCap = 8,   -- Strike's table of places
    sealed = 0,                                   -- recent blocks a merge under way will take: none is added to
    merge = nil, keys = {}, pieces = {}, headBuf = {},
  }
  LoadBase(R)
  LoadRecent(R)
  return R
end

-- Writes `m` gathered entries to `recent`: into the last block while it has room, then into new blocks.
local function Write(R, mark, buf, keys, m)
  local recent, stride, fresh = R.s.recent, R.stride, R.fresh
  local done, last = 0, R.rc
  if last > R.sealed then
    local text = recent[last]
    local have = (#text - 1) / stride
    if byte(text, 1) == mark and #text < JOIN_BYTES and have < fresh then
      local take = math.min(m, fresh - have)
      recent[last] = text .. TextOf(buf, 2, 1 + take * stride)
      Index(R, last, have, keys, 1, take)
      done = take
    end
  end
  while done < m do
    local take = math.min(m - done, fresh)
    local from = 1 + done * stride      -- the place before this block's first entry lends itself to the mark
    local lent = buf[from]
    buf[from] = mark
    last = last + 1
    recent[last] = TextOf(buf, from, from + take * stride)
    buf[from] = lent
    R.isRem[last] = mark == REMOVALS
    Index(R, last, 0, keys, done + 1, take)
    done = done + take
  end
  R.rc, R.entries = last, R.entries + m
end

function Runs.Flush(R)
  if R.aN > 0 then
    Write(R, ADDS, R.aBuf, R.aKeys, R.aN)
    R.aN = 0
  end
  if R.rN > 0 then
    Write(R, REMOVALS, R.rBuf, R.rKeys, R.rN)
    R.rN = 0
  end
end

function Runs.Add(R, key)
  local n, buf, rec = R.aN, R.aBuf, R.rec
  local at = Put(buf, 1 + n * R.stride, key, KEY)
  for k = 1, R.w do
    buf[at + k] = rec[k]
  end
  R.aKeys[n + 1] = key
  R.aN = n + 1
  R.ver[key] = (R.ver[key] or 0) + 1
  if R.aN >= R.cap then
    Runs.Flush(R)
  end
end

function Runs.Version(R, key) return R.ver[key] or 0 end

function Runs.Waiting(R) return R.entries + R.aN + R.rN end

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

-- Adds the key's recent adds (those numbered up to `limit`, where one is given) to the cursor in the order
-- written, and notes its removals. Returns the new count and how many removals.
local function TakeRecent(R, key, n, limit)
  local prev, isRem, cap, stride = R.prev, R.isRem, R.cap, R.stride
  local cSrc, cAt, xSrc, xAt = R.cSrc, R.cAt, R.xSrc, R.xAt
  local entry, from, x = R.head[key], n + 1, 0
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

-- A sum's own place among `cap` places: the top bits of the sum times a large odd number, so that sums close to
-- one another land apart.
local function Home(sum, cap)
  return floor((sum * 1296085) % 4294967296 / (4294967296 / cap)) + 1
end

-- Takes out of the cursor's n records one equal record for each of the x removals noted. Returns the new count.
-- Few of them: each removal walks the records. Many: each record's bytes are summed to a number and the record
-- put at that number's place in a table of places (the next free one where it is taken), so a removal goes
-- straight to the records whose bytes sum as its own do. The table is an array of numbers that only grows.
local function Strike(R, n, x)
  local base, recent, w = R.s.base, R.s.recent, R.w
  local cSrc, cAt, xSrc, xAt, sums, slots = R.cSrc, R.cAt, R.xSrc, R.xAt, R.sums, R.slots
  local many = x * n > STRIKE_WALK
  local cap = R.slotCap
  if many then
    while cap < n * 2 do
      for p = cap + 1, cap * 2 do
        slots[p] = 0
      end
      cap = cap * 2
    end
    R.slotCap = cap
    for i = 1, n do
      local src = cSrc[i]
      local sum = Sum(src > 0 and base[src] or recent[-src], cAt[i], w)
      local p = Home(sum, cap)
      while slots[p] ~= 0 do
        p = p % cap + 1
      end
      slots[p], sums[i] = i, sum
    end
  end
  for j = 1, x do
    local gone, goneAt = recent[xSrc[j]], xAt[j]
    local sum = many and Sum(gone, goneAt, w)
    local p = many and Home(sum, cap) or 1
    local i = many and slots[p] or 1
    while i ~= 0 and i <= n do
      local src = cSrc[i]
      if src ~= 0 and (not many or sums[i] == sum) and Same(src > 0 and base[src] or recent[-src], cAt[i], gone, goneAt, w) then
        cSrc[i] = 0
        break
      end
      if many then
        p = p % cap + 1
        i = slots[p]
      else
        i = i + 1
      end
    end
  end
  if many then
    for i = 1, n do
      local p = Home(sums[i], cap)
      while slots[p] ~= 0 do
        slots[p] = 0
        p = p % cap + 1
      end
    end
  end
  return Close(R, n)
end

-- Whether an add or a removal of the key is gathered and not yet written.
local function Gathered(R, key)
  local keys = R.aKeys
  for i = 1, R.aN do
    if keys[i] == key then
      return true
    end
  end
  keys = R.rKeys
  for i = 1, R.rN do
    if keys[i] == key then
      return true
    end
  end
  return false
end

function Runs.Open(R, key)
  if (R.aN > 0 or R.rN > 0) and Gathered(R, key) then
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
  return R.s.recent[-src], R.cAt[i]
end

function Runs.Remove(R, i)
  local key = R.ckey
  if not key or i < 1 or i > R.cn then
    error("Runs.Remove: no such record under the cursor", 2)
  end
  local text, from = Runs.At(R, i)
  local n, buf = R.rN, R.rBuf
  local at = Put(buf, 1 + n * R.stride, key, KEY)
  for k = 1, R.w do
    buf[at + k] = byte(text, from + k - 1)
  end
  R.rKeys[n + 1] = key
  R.rN = n + 1
  R.ver[key] = (R.ver[key] or 0) + 1
  if R.rN >= R.cap then
    Runs.Flush(R)
  end
end

-- The merge's writer. M.pieces holds the texts of the block under way and M.bytes their length; M.hp is the
-- place among them of the header still open (its count is known when it closes), M.hkey and M.hcount its key
-- and count; M.rawText, M.rawFrom and M.rawTo are a span of an old block to be copied as it is, grown while the
-- next run copied follows it and cut out as one text when something else comes.

local function CloseRaw(M)
  if M.rawText then
    M.np = M.np + 1
    M.pieces[M.np] = sub(M.rawText, M.rawFrom, M.rawTo)
    M.rawText = nil
  end
end

local function CloseHeader(R, M)
  if M.hp then
    local buf = R.headBuf
    Put(buf, 0, M.hkey, KEY)
    Put(buf, KEY, M.hcount, 1)
    M.pieces[M.hp] = char(buf[1], buf[2], buf[3], buf[4])
    M.hp = nil
  end
end

local function CloseBlock(R, M)
  CloseRaw(M)
  CloseHeader(R, M)
  if M.bytes > 0 then
    local pieces = M.pieces
    M.count = M.count + 1
    M.blocks[M.count] = concat(pieces, "", 1, M.np)
    M.firsts[M.count] = M.firstKey
    for i = 1, M.np do
      pieces[i] = nil
    end
    M.np, M.bytes, M.firstKey = 0, 0, nil
  end
end

-- Writes `count` records of `key` that lie one after another in `text` from `at`.
local function Span(R, M, key, text, at, count)
  local w, block = R.w, R.block
  while count > 0 do
    if not M.hp or M.hkey ~= key then
      CloseRaw(M)
      CloseHeader(R, M)
      if M.bytes + HEAD + w > block then
        CloseBlock(R, M)
      end
      M.np = M.np + 1
      M.pieces[M.np] = ""
      M.hp, M.hkey, M.hcount = M.np, key, 0
      M.bytes = M.bytes + HEAD
      M.firstKey = M.firstKey or key
    end
    local room = math.min(RUN_MOST - M.hcount, floor((block - M.bytes) / w), count)
    if room <= 0 then
      CloseHeader(R, M)
    else
      M.np = M.np + 1
      M.pieces[M.np] = sub(text, at, at + room * w - 1)
      M.bytes = M.bytes + room * w
      M.hcount = M.hcount + room
      at = at + room * w
      count = count - room
    end
  end
end

-- Copies a whole run of an old block, header and all, where it fits the block under way. Returns whether it did.
local function Raw(R, M, key, text, from, to)
  local size = to - from + 1
  if M.bytes + size > R.block then
    return false
  end
  CloseHeader(R, M)
  if M.rawText == text and M.rawTo + 1 == from then
    M.rawTo = to
  else
    CloseRaw(M)
    M.rawText, M.rawFrom, M.rawTo = text, from, to
  end
  M.bytes = M.bytes + size
  M.firstKey = M.firstKey or key
  return true
end

-- Writes the key's whole run as the merge leaves it: its base records (from block b place p, where it has any)
-- and its recent adds, without those removed and those the store's keep refuses. Returns where the key's base
-- run ends.
local function EmitKey(R, M, key, b, p)
  local n, x, endB, endP = 0, 0, nil, nil
  if b then
    n, endB, endP = TakeBase(R, key, b, p, 0)
  end
  n, x = TakeRecent(R, key, n, M.limit)
  if x > 0 then
    n = Strike(R, n, x)
  end
  local keep, base, recent, w = R.keep, R.s.base, R.s.recent, R.w
  local cSrc, cAt = R.cSrc, R.cAt
  local spanText, spanAt, spanN, shed = nil, 0, 0, false
  for i = 1, n do
    local src, at = cSrc[i], cAt[i]
    local text = src > 0 and base[src] or recent[-src]
    if keep and not keep(text, at, key) then
      shed = true
    elseif text == spanText and at == spanAt + spanN * w then
      spanN = spanN + 1
    else
      if spanN > 0 then
        Span(R, M, key, spanText, spanAt, spanN)
      end
      spanText, spanAt, spanN = text, at, 1
    end
  end
  if spanN > 0 then
    Span(R, M, key, spanText, spanAt, spanN)
  end
  if shed then
    M.shed[#M.shed + 1] = key     -- its version rises at the swap, when a reader first sees the run without them
  end
  R.cn, R.ckey = 0, nil
  return endB, endP
end

local function LastKey(text, w)
  local p, len, key = 1, #text, 0
  while p <= len do
    key = Get3(text, p)
    p = p + HEAD + Get1(text, p + 3) * w
  end
  return key
end

-- Writes old block b anew from the place the merge has reached in it.
local function Rewrite(R, M, b, text)
  local w, keys = R.w, M.keys
  local p, len = M.bp, #text
  local all = M.sweep and R.keep ~= nil
  while p <= len do
    local key = Get3(text, p)
    local nextKey = keys[M.ki]
    while nextKey and nextKey < key do
      EmitKey(R, M, nextKey)
      M.ki = M.ki + 1
      nextKey = keys[M.ki]
    end
    if nextKey == key or all then
      if nextKey == key then
        M.ki = M.ki + 1
      end
      local endB, endP = EmitKey(R, M, key, b, p)
      if endB ~= b then
        M.bi, M.bp = endB, endP
        return
      end
      p = endP
    else
      local count = Get1(text, p + 3)
      local last = p + HEAD + count * w - 1
      if not Raw(R, M, key, text, p, last) then
        Span(R, M, key, text, p + HEAD, count)
      end
      p = last + 1
    end
  end
  M.bi, M.bp = b + 1, 1
end

-- One old block: shared as it is where no changed key falls in it, else written anew.
local function StepBlock(R, M)
  local b = M.bi
  local text, first, keys = R.s.base[b], R.first, M.keys
  if M.bp == 1 then
    local nextKey = keys[M.ki]
    while nextKey and nextKey < first[b] do
      EmitKey(R, M, nextKey)
      M.ki = M.ki + 1
      nextKey = keys[M.ki]
    end
    local after = first[b + 1]
    if not M.sweep and (nextKey == nil or (after and nextKey > after) or nextKey > LastKey(text, R.w)) then
      CloseBlock(R, M)
      M.count = M.count + 1
      M.blocks[M.count], M.firsts[M.count] = text, first[b]
      M.bi = b + 1
      return
    end
  end
  Rewrite(R, M, b, text)
end

-- The swap: the saved store becomes the new base and the recent blocks written since the merge began.
local function Finish(R, M)
  CloseBlock(R, M)
  local old, recent, n = R.s.recent, {}, 0
  for b = M.upto + 1, R.rc do
    n = n + 1
    recent[n] = old[b]
  end
  local s = { base = M.blocks, recent = recent }
  R.parent[R.field] = s
  R.s, R.first, R.nb = s, M.firsts, M.count
  LoadRecent(R)
  R.sealed, R.merge, R.cn, R.ckey = 0, nil, 0, nil
  for i = 1, #M.shed do
    R.ver[M.shed[i]] = (R.ver[M.shed[i]] or 0) + 1
  end
  if R.swapped then
    R.swapped(R)
  end
end

function Runs.MergeBegin(R, sweep)
  if R.merge then
    return
  end
  Runs.Flush(R)
  local keys, nk = R.keys, 0
  for key in pairs(R.head) do
    nk = nk + 1
    keys[nk] = key
  end
  local stale = nk + 1
  while keys[stale] do
    keys[stale] = nil
    stale = stale + 1
  end
  if nk == 0 and not (sweep and R.nb > 0) then
    return
  end
  sort(keys)
  R.sealed = R.rc
  R.merge = {
    keys = keys, nk = nk, ki = 1,                 -- the keys with recent entries, in rising order; the next one
    bi = 1, bp = 1,                               -- the old block the merge has reached, and the place in it
    limit = R.rc * R.cap, upto = R.rc,            -- the recent entries and blocks this merge takes
    sweep = sweep and true or false,
    blocks = {}, firsts = {}, count = 0,          -- the new base
    -- shed: the keys whose runs it wrote without a record that keep refused
    shed = {}, pieces = R.pieces, np = 0, bytes = 0,
  }
end

function Runs.MergeStep(R, deadlineMs)
  local M = R.merge
  if not M then
    return true
  end
  repeat
    if M.bi <= R.nb then
      StepBlock(R, M)
    elseif M.ki <= M.nk then
      for _ = M.ki, math.min(M.nk, M.ki + TAIL_KEYS - 1) do
        EmitKey(R, M, M.keys[M.ki])
        M.ki = M.ki + 1
      end
    else
      Finish(R, M)
      return true
    end
  until not deadlineMs or Clock.Ms() >= deadlineMs
  return false
end

function Runs.Merge(R, sweep)
  Runs.MergeBegin(R, sweep)
  repeat until Runs.MergeStep(R)
end

GM.Runs = Runs
