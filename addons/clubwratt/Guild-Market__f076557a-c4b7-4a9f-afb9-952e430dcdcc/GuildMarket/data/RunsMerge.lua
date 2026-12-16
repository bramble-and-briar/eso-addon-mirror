-- RunsMerge: the merge of a Runs store (data/Runs.lua): its recent part folded into its base, in steps.
--
--   RunsMerge.Begin(R [, sweep [, owner]])  begins folding the recent part into the base; a sweep writes every
--                               block anew; `owner`: who began it, for Drop
--   RunsMerge.Step(R [, deadlineMs]) -> finished
--                               one block's work, or work until Clock.Ms() reaches the deadline
--   RunsMerge.Whole(R [, sweep])  a whole merge at once
--   RunsMerge.Drop(R, owner) -> dropped   lets a merge under way go where `owner` began it: the saved tree is as it
--                               was before it began. A merge another began is left to it
--   RunsMerge.Cost(R) -> bytes    the most a merge of R makes: every text of the store written anew (a sweep writes
--                               every block), each byte made twice: cut from its old text (Span, CloseRaw), then
--                               joined into its new block (CloseBlock)
--
-- A merge builds the new base aside: a block no changed key falls in is shared with the old base as it is, the
-- others are written anew, each once. At its end the store's saved table is replaced in one assignment by one
-- that holds the new base and the recent blocks written since the merge began. Until then the saved tree holds
-- the old base and all of `recent`, so it is whole at every step, and a merge cut short is simply not done.
-- R.keep and R.swapped, set by the store's owner, are read here (data/Runs.lua says what each does).
-- Everything a merge makes aside hangs from R.merge alone (its keys, its pieces, its new blocks), so the swap or a
-- drop lets all of it go at once: nothing of it is kept on R from one merge to the next.
local GM = GuildMarket
local Digits = GM.Digits
local Clock = GM.Clock
local Runs = GM.Runs

local RunsMerge = {}

local sub, floor, concat, sort, char = string.sub, math.floor, table.concat, table.sort, string.char
local Get1, Get3, Put = Digits.Get1, Digits.Get3, Digits.Put
local KEY, HEAD, RUN_MOST = Runs.KEY, Runs.HEAD, Runs.RUN_MOST
local LoadRecent, TakeBase, TakeRecent, Strike = Runs.LoadRecent, Runs.TakeBase, Runs.TakeRecent, Runs.Strike
local TAIL_KEYS = 32                -- keys past the base's last that one step of a merge writes
local COPIES = 2                    -- each byte a merge writes is made twice: cut, then joined (RunsMerge.Cost)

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
    bi = 1, bp = 1,                               -- the old block the merge has reached, and the place in it
    limit = R.rc * R.cap, upto = R.rc,            -- the recent entries and blocks this merge takes
    sweep = sweep and true or false, owner = owner,
    blocks = {}, firsts = {}, count = 0,          -- the new base
    -- shed: the keys whose runs it wrote without a record that keep refused
    shed = {}, pieces = {}, np = 0, bytes = 0,
  }
end

function RunsMerge.Step(R, deadlineMs)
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

function RunsMerge.Drop(R, owner)
  if not R.merge or R.merge.owner ~= owner then
    return false
  end
  R.merge, R.sealed, R.cn, R.ckey = nil, 0, 0, nil
  return true
end

function RunsMerge.Cost(R)
  local base, recent, bytes = R.s.base, R.s.recent, 0
  for b = 1, R.nb do
    bytes = bytes + #base[b]
  end
  for b = 1, R.rc do
    bytes = bytes + #recent[b]
  end
  return bytes * COPIES
end

function RunsMerge.Whole(R, sweep)
  RunsMerge.Begin(R, sweep)
  repeat until RunsMerge.Step(R)
end

GM.RunsMerge = RunsMerge
