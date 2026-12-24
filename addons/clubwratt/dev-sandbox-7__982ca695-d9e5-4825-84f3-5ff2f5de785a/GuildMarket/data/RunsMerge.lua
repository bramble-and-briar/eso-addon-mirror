-- RunsMerge: the merge of a Runs store (data/Runs.lua): its recent part folded into its base, in steps, in place.
--
--   RunsMerge.Begin(R [, sweep [, owner]])  begins folding the recent part into the base; a sweep asks the store's keep
--                               of every record; `owner`: who began it, for Drop
--   RunsMerge.Step(R [, deadlineMs]) -> finished
--                               one block's work, or work until Clock.Ms() reaches the deadline
--   RunsMerge.Whole(R [, sweep])  a whole merge at once
--   RunsMerge.Drop(R, owner) -> dropped   ends a merge under way short where `owner` began it: what it folded stays
--                               folded, the rest waits for a later one. A merge another began is left to it
--   RunsMerge.Empty(R)          lets every record of the store go, in this one step (a forget), a merge under way too
--   RunsMerge.Cost(R) -> bytes  the text a merge of R makes in all: each byte of a block twice, cut from its old text
--                               (Span, CloseRaw) and joined into its new block (CloseBlock); each byte that waits twice
--                               more, as it is put in key order
--   RunsMerge.Made() -> bytes   the text merges have made since the add-on loaded: whoever steps one gives the collector
--                               its turn by it (capture/Upkeep)
--
-- A merge goes by stretches of the base, some STRETCH blocks each, in key order, so that no more than one stretch
-- stands beside what the store holds, and the blocks it replaced can be collected while it goes on.
--   1. It puts what waits in key order: `recent` written anew beside the old (Gather), no block holding entries of two
--      stretches, then put in its place in one step (Sorted). The records are the same, in another order.
--   2. For each stretch it writes the new blocks aside (StepBlock: a block no changed key falls in is kept as it is, the
--      others are written anew). Then, in one step (Commit), they take the old ones' place in the base, and the blocks of
--      `recent` that hold the stretch's entries, which stand first in it, leave.
--
-- THE SAVED TREE IS WHOLE AT EVERY STEP, and needs no word of how far a merge has come. The game writes it between two
-- steps; at each such moment a record waits in `recent` or stands in the base, never in both and never in neither, since
-- the one step that puts it in the base takes it out of `recent`. So a tree saved in the middle of a merge is an ordinary
-- store with fewer records waiting, of the same form: this build reads it, and so does any build before it, and a UI load
-- simply finds the rest waiting. A stretch ends only where the next block's first key begins there (StretchEnd), so a run
-- is never half folded.
-- R.keep, R.shed and R.folded, set by the store's owner, are read here (data/Runs.lua says what each does), and R.tally is
-- told what a merge folded, shed and left in the base, counted off the blocks as they are saved (facts/Ledger).
-- Everything a merge makes aside hangs from R.merge alone (its keys, its pieces, its stretch's blocks) but the lists of the
-- sorted blocks, R.sorted, which a read uses; its end or a drop lets all of it go at once.
local GM = GuildMarket
local Digits = GM.Digits
local Clock = GM.Clock
local Runs = GM.Runs

local RunsMerge = {}

local sub, byte, floor, concat, sort, char = string.sub, string.byte, math.floor, table.concat, table.sort, string.char
local Get1, Get3, Put, TextOf = Digits.Get1, Digits.Get3, Digits.Put, Digits.Text
local KEY, HEAD, RUN_MOST = Runs.KEY, Runs.HEAD, Runs.RUN_MOST
local LoadRecent, TakeBase, TakeRecent = Runs.LoadRecent, Runs.TakeBase, Runs.TakeRecent
local Strike, Records = Runs.Strike, Runs.Records
local Same = Digits.Same
local KEYS_A_PIECE = 32             -- keys put in order, or written past a stretch's last block, between two looks at the clock
local COPIES, SORTED_COPIES = 2, 4  -- how often a merge makes each byte of the base, and each that waits (RunsMerge.Cost)
-- The old blocks of a stretch: 32 hold some 54 KB of text, 1% of his listings, which is what stands beside the store at the
-- most. Fewer cost more: the list of blocks is closed up at each stretch's end, and each begins its own blocks of `recent`.
local STRETCH = 32
local STRETCH_ENTRIES = 512         -- past the base's last key: the waiting entries after which a stretch ends
local PAST = math.huge              -- the bound of the last stretch: a key past every key
local ADDS, REMOVALS = 43, 45       -- the marks of a block of `recent` (data/Runs)

local made = 0                      -- RunsMerge.Made

-- The merge's writer. M.pieces holds the texts of the block under way and M.bytes their length; M.hp is the
-- place among them of the header still open (its count is known when it closes), M.hkey and M.hcount its key
-- and count; M.rawText, M.rawFrom and M.rawTo are a span of an old block to be copied as it is, grown while the
-- next run copied follows it and cut out as one text when something else comes.

local function CloseRaw(M)
  if M.rawText then
    M.np = M.np + 1
    M.pieces[M.np] = sub(M.rawText, M.rawFrom, M.rawTo)
    made = made + M.rawTo - M.rawFrom + 1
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

-- A new block of the stretch holds `n` records: what the merge's count is made of (R.tally), off the block as it is saved.
local function Held(M, n)
  M.held, M.lastHeld = M.held + n, n
end

local function CloseBlock(R, M)
  CloseRaw(M)
  CloseHeader(R, M)
  if M.bytes > 0 then
    local pieces = M.pieces
    M.count = M.count + 1
    M.blocks[M.count] = concat(pieces, "", 1, M.np)
    M.firsts[M.count] = M.firstKey
    Held(M, Records(M.blocks[M.count], R.w))
    made = made + M.bytes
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
      made = made + room * w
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

-- Of the cursor's n records those the store's keep takes, moved up; the others are noted for the commit. Returns how
-- many it takes.
local function Keep(R, M, key, n)
  local keep, base, recent, gone, cSrc, cAt = R.keep, R.s.base, R.s.recent, R.gone, R.cSrc, R.cAt
  local kept = 0
  for i = 1, n do
    local src, at = cSrc[i], cAt[i]
    local text = src > 0 and base[src] or recent[-src - gone]
    if keep(text, at, key) then
      kept = kept + 1
      cSrc[kept], cAt[kept] = src, at
    else
      M.refused = M.refused + 1
      M.rText[M.refused], M.rAt[M.refused], M.rKey[M.refused] = text, at, key
    end
  end
  return kept
end

-- Writes the key's whole run as the merge leaves it: its base records (from block b place p, where it has any)
-- and its recent adds, without those removed and those the store's keep refuses. Returns where the key's base run ends.
local function EmitKey(R, M, key, b, p)
  local had, x, endB, endP = 0, 0, nil, nil
  if b then
    had, endB, endP = TakeBase(R, key, b, p, 0)
  end
  local n
  n, x = TakeRecent(R, key, had, 0)         -- (0: of those written since the merge began, none)
  if x > 0 then
    local before = n
    n = Strike(R, n, x)
    M.missed = M.missed + x - (before - n)
  end
  if R.keep then
    n = Keep(R, M, key, n)
  end
  local base, recent, gone, w = R.s.base, R.s.recent, R.gone, R.w
  local cSrc, cAt = R.cSrc, R.cAt
  local spanText, spanAt, spanN = nil, 0, 0
  for i = 1, n do
    local src, at = cSrc[i], cAt[i]
    local text = src > 0 and base[src] or recent[-src - gone]
    if text == spanText and at == spanAt + spanN * w then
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

-- Where the key's run at place p of old block b ends, where it lies whole in the block and keep takes every record of it;
-- nothing else.
local function Stands(R, b, text, key, p)
  local keep, w, len = R.keep, R.w, #text
  repeat
    local count = Get1(text, p + 3)
    p = p + HEAD
    for _ = 1, count do
      if not keep(text, p, key) then
        return nil
      end
      p = p + w
    end
  until p > len or Get3(text, p) ~= key
  if p > len and R.first[b + 1] == key then
    return nil
  end
  return p - 1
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
    local stands = all and nextKey ~= key and Stands(R, b, text, key, p)
    if stands and Raw(R, M, key, text, p, stands) then
      p = stands + 1
    elseif nextKey == key or all then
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
      Held(M, Records(text, R.w))
      M.bi = b + 1
      return
    end
  end
  Rewrite(R, M, b, text)
end

-- The base block the stretch that begins at block b ends before: STRETCH on, and there only where that block's first key
-- begins with it, since a run is folded whole.
local function StretchEnd(R, b)
  local base, first = R.s.base, R.first
  b = b + STRETCH
  while b <= R.nb and LastKey(base[b - 1], R.w) == first[b] do
    b = b + 1
  end
  return b
end

-- One mark's entries on their way into key order: the bytes gathered for the block under way, and the list of the
-- blocks written, which a read searches (R.sorted): each one's number and first key; `from`, the first not yet folded.
local function Side(mark)
  return { mark = mark, buf = {}, count = 0, key = 0, list = { blocks = {}, first = {}, n = 0, from = 1 } }
end

local function CloseSide(R, M, side)
  if side.count > 0 then
    local size, list = 1 + side.count * R.stride, side.list
    side.buf[1] = side.mark
    M.texts = M.texts + 1
    M.recent[M.texts] = TextOf(side.buf, 1, size)
    made = made + size * 2
    list.n = list.n + 1
    list.blocks[list.n], list.first[list.n] = M.texts, side.key
    side.count = 0
  end
end

-- One entry of the key, its record at `at` of `text`, into its side's block.
local function Sort(R, M, side, key, text, at)
  local buf = side.buf
  local to = Put(buf, 1 + side.count * R.stride, key, KEY)
  for k = 1, R.w do
    buf[to + k] = byte(text, at + k - 1)
  end
  side.key = side.count == 0 and key or side.key
  side.count = side.count + 1
  M.waiting = M.waiting + 1
  if side.count >= R.fresh then
    CloseSide(R, M, side)
  end
end

-- The stretch under way ends before `bound`: its entries' blocks are closed, so the next one's are its own.
local function EndStretch(R, M, bound)
  CloseSide(R, M, M.adds)
  CloseSide(R, M, M.removals)
  M.stretches = M.stretches + 1
  M.bounds[M.stretches], M.uptos[M.stretches] = bound, M.texts
  M.waiting = 0
end

-- What waits stands in key order: it takes its place in the saved tree, with what was written meanwhile after it.
local function Sorted(R, M)
  local old, recent, n = R.s.recent, M.recent, M.texts
  R.unsound = true
  for b = M.upto + 1, R.rc do
    n = n + 1
    recent[n] = old[b]
  end
  R.s.recent = recent
  R.sorted, R.sealed = { adds = M.adds.list, removals = M.removals.list }, M.texts
  LoadRecent(R, M.texts)
  M.recent, M.adds, M.removals, M.sorting, M.ki = nil, nil, nil, false, 1
end

-- The next keys' entries put in order, up to a stretch's end or KEYS_A_PIECE keys.
local function Gather(R, M)
  local recent, cSrc, cAt, xSrc, xAt = R.s.recent, R.cSrc, R.cAt, R.xSrc, R.xAt
  local bound = R.first[M.ends] or PAST
  R.cn, R.ckey = 0, nil                 -- (TakeRecent writes over the cursor's places)
  for _ = 1, KEYS_A_PIECE do
    local key = M.keys[M.ki]
    if not key or key >= bound then
      EndStretch(R, M, bound)
      if bound == PAST then
        Sorted(R, M)
      else
        M.ends = StretchEnd(R, M.ends)
      end
      return
    elseif M.waiting >= STRETCH_ENTRIES and key > M.lastKey then
      EndStretch(R, M, key)
    end
    local n, x = TakeRecent(R, key, 0, M.limit)
    for i = 1, n do
      Sort(R, M, M.adds, key, recent[-cSrc[i]], cAt[i])
    end
    for i = 1, x do
      Sort(R, M, M.removals, key, recent[xSrc[i]], xAt[i])
    end
    M.ki = M.ki + 1
  end
end

-- A list of n places in which `old` places from `from` on give way to the first `new` of `put`: first the places past
-- its end (Grow), then the others (Splice). Only a place past the end can ask for memory, and none before it has been
-- touched then, nor the first past it but as the last: a refusal leaves what is read of the list as it was (and Drop takes
-- away what it left past the end).
local function Grow(list, n, from, old, put, new)
  local by = new - old
  for i = n + by, n + 1, -1 do
    list[i] = i < from + new and put[i - from + 1] or list[i - by]
  end
end

local function Splice(list, n, from, old, put, new)
  local by = new - old
  if by > 0 then
    for i = n, from + new, -1 do
      list[i] = list[i - by]
    end
  elseif by < 0 then
    for i = from + new, n + by do
      list[i] = list[i - by]
    end
    for i = n + by + 1, n do
      list[i] = nil
    end
  end
  for i = 1, new do
    list[from + i - 1] = put[i]
    put[i] = nil
  end
end

-- The first `count` blocks of `recent` leave: their entries are folded.
local function Leave(R, count)
  local recent, left = R.s.recent, R.rc - R.gone - count
  for b = 1, count do
    R.entries = R.entries - (#recent[b] - 1) / R.stride
  end
  for b = 1, left do
    recent[b] = recent[b + count]
  end
  for b = left + 1, left + count do
    recent[b] = nil
  end
  R.gone = R.gone + count
  for _, list in pairs(R.sorted) do
    while list.from <= list.n and list.blocks[list.from] <= R.gone do
      list.from = list.from + 1
    end
  end
end

-- Whether a removal of the key written since the merge began takes out this record, which the merge refuses: a reader has
-- it no more, and its owner has heard. Each removal takes one (`used`: those that did).
local function Removed(R, used, key, text, at)
  local entry = R.head[key]
  while entry do
    local b = floor((entry - 1) / R.cap) + 1
    if R.isRem[b] and not used[entry]
        and Same(R.s.recent[b - R.gone], 2 + ((entry - 1) % R.cap) * R.stride + KEY, text, at, R.w) then
      used[entry] = true
      return true
    end
    entry = R.prev[entry]
  end
  return false
end

-- The records the stretch leaves out go now: their keys' versions rise, and the store's owner is told of each.
local function Shed(R, M)
  local used, was = {}, nil
  for i = 1, M.refused do
    local text, at, key = M.rText[i], M.rAt[i], M.rKey[i]
    if Removed(R, used, key, text, at) then
      M.idle = M.idle + 1
    else
      M.shed = M.shed + 1
      if key ~= was then
        R.ver[key], was = (R.ver[key] or 0) + 1, key
      end
      if R.shed then
        R.shed(text, at, key)
      end
    end
    M.rText[i] = nil
  end
  M.refused = 0
end

-- The stretch's one step into the saved tree: its new blocks for its old ones, and its entries out of `recent`. Returns
-- whether the merge has ended with it.
local function Commit(R, M)
  CloseBlock(R, M)
  local base, first, nb = R.s.base, R.first, R.nb
  local from, old, new, last = M.from, M.bi - M.from, M.count, M.stretch == M.stretches
  local small, bytes = new > 0 and #M.blocks[new] < R.block / 2, R.bytes
  for b = from, from + old - 1 do
    bytes = bytes - #base[b]
  end
  for b = 1, new do
    bytes = bytes + #M.blocks[b]
  end
  Shed(R, M)
  Grow(first, nb, from, old, M.firsts, new)
  Grow(base, nb, from, old, M.blocks, new)      -- (from here to the last entry out nothing asks for memory or calls out)
  Splice(first, nb, from, old, M.firsts, new)
  Splice(base, nb, from, old, M.blocks, new)
  R.nb, R.bytes = nb + new - old, bytes
  Leave(R, M.uptos[M.stretch] - R.gone)
  R.cn, R.ckey = 0, nil
  M.from = from + new - (small and 1 or 0)      -- (a last block left small is the next stretch's first, to be filled up)
  M.bi, M.count, M.stretch = M.from, 0, M.stretch + 1
  M.records = M.records + M.held - (small and not last and M.lastHeld or 0)
  local tally = R.tally
  -- (told here and not as they were met: a commit refused memory sheds nothing, and its merge is let go)
  tally.moved, tally.missed, tally.shed = true, tally.missed + M.missed, tally.shed + M.shed
  M.missed, M.shed, M.held = 0, 0, 0
  if last then
    tally.ended = { records = M.records, idle = M.idle }
    R.merge, R.sorted, R.sealed = nil, nil, 0
    LoadRecent(R, 0)
  end
  if R.folded then
    R.folded(R, last, M.sweep)
  end
  return last
end

-- One piece of the stretch under way: a block, the keys past its last block, or its commit. Returns whether the merge
-- has ended.
local function Fold(R, M)
  local bound = M.bounds[M.stretch]
  if M.bi <= R.nb and R.first[M.bi] < bound then
    StepBlock(R, M)
  elseif M.ki <= M.nk and M.keys[M.ki] < bound then
    for _ = 1, KEYS_A_PIECE do
      local key = M.keys[M.ki]
      if not key or key >= bound then
        break
      end
      EmitKey(R, M, key)
      M.ki = M.ki + 1
    end
  else
    return Commit(R, M)
  end
  return false
end

function RunsMerge.Begin(R, sweep, owner)
  if R.merge then
    return
  end
  Runs.Flush(R)
  local keys, nk = {}, 0
  for key in pairs(R.head) do
    nk = nk + 1
    keys[nk] = key
  end
  if nk == 0 and not (sweep and R.nb > 0) then
    return
  end
  sort(keys)
  R.sealed = R.rc
  R.merge = {
    keys = keys, nk = nk, ki = 1,                 -- the keys with recent entries, in rising order; the next one
    limit = R.rc * R.cap, upto = R.rc,            -- the recent entries and blocks this merge takes
    sweep = sweep and true or false, owner = owner,
    -- putting what waits in key order: the texts written, the two sides' blocks under way, the entries in the stretch, the
    -- base block it ends before, the base's last key
    sorting = true, recent = {}, texts = 0, adds = Side(ADDS), removals = Side(REMOVALS), waiting = 0,
    ends = StretchEnd(R, 1), lastKey = R.nb > 0 and LastKey(R.s.base[R.nb], R.w) or 0,
    -- each stretch's bound (the first key not in it) and its last block of `recent`; how many; the one under way
    bounds = {}, uptos = {}, stretches = 0, stretch = 1,
    from = 1, bi = 1, bp = 1,                     -- its first old block, the block the merge has reached, the place in it
    blocks = {}, firsts = {}, count = 0,          -- its new blocks
    refused = 0, rText = {}, rAt = {}, rKey = {}, -- the records keep refused in it: where each lies, and its key
    -- for the store's tally: the records in the base's blocks so far, in the stretch's and in the last of them; removals that
    -- found no record in the stretch, and records it sheds; and those removals waiting of a record keep refused
    records = 0, held = 0, lastHeld = 0, missed = 0, shed = 0, idle = 0,
    pieces = {}, np = 0, bytes = 0,
  }
end

function RunsMerge.Step(R, deadlineMs)
  Runs.Sound(R)
  local M = R.merge
  if not M then
    return true
  end
  repeat
    if M.sorting then
      Gather(R, M)
    elseif Fold(R, M) then
      return true
    end
  until not deadlineMs or Clock.Ms() >= deadlineMs
  return false
end

-- No place past the list's n-th: a commit refused memory in Grow may have left some, with none before them. The base would
-- grow up to them later, and a UI load then read them as its last blocks, their records a second time.
local function Trim(list, n)
  for i in pairs(list) do
    if i > n then
      list[i] = nil
    end
  end
end

function RunsMerge.Drop(R, owner)
  if not R.merge then
    Trim(R.first, R.nb)               -- (let go already, by a refusal: Runs' Sound)
    Trim(R.s.base, R.nb)
  end
  if not R.merge or R.merge.owner ~= owner then
    return false
  end
  Trim(R.first, R.nb)
  Trim(R.s.base, R.nb)
  R.merge, R.sealed, R.cn, R.ckey = nil, 0, 0, nil
  if R.sorted then
    R.sorted = nil
    LoadRecent(R, 0)
  end
  return true
end

function RunsMerge.Empty(R)
  local s, first = { base = {}, recent = {} }, {}
  local tally = { moved = false, added = 0, taken = 0, shed = 0, missed = 0, ended = nil }
  R.s, R.unsound, R.done, R.doing, R.lentAt = s, true, 0, nil, nil
  R.parent[R.field] = s
  R.first, R.nb, R.bytes, R.aN, R.rN = first, 0, 0, 0, 0
  R.merge, R.sorted, R.sealed, R.cn, R.ckey = nil, nil, 0, 0, nil
  R.emptied, R.tally = R.emptied + 1, tally
  LoadRecent(R, 0)
end

function RunsMerge.Cost(R)
  local base, recent, blocks, waiting = R.s.base, R.s.recent, 0, 0
  for b = 1, R.nb do
    blocks = blocks + #base[b]
  end
  for b = 1, R.rc - R.gone do
    waiting = waiting + #recent[b]
  end
  return blocks * COPIES + waiting * SORTED_COPIES
end

function RunsMerge.Made()
  return made
end

function RunsMerge.Whole(R, sweep)
  RunsMerge.Begin(R, sweep)
  repeat until RunsMerge.Step(R)
end

GM.RunsMerge = RunsMerge
