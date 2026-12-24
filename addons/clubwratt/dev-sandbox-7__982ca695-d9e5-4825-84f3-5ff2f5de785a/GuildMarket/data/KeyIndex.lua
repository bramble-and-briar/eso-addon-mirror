-- KeyIndex: from a key to the numbers kept under it, with no table of keys held in memory.
--
-- A key (a link's fields, a name) is turned into its digest, a number from 0 to 728,999, and the index keeps
-- numbers under digests. Two keys can share a digest, so the caller looks at each number found and tests whether
-- it is the one it wants.
--
--   local K = KeyIndex.Attach(parent, field, width [, options])
--                                   reads the index saved at parent[field]; its numbers are `width` digits
--   KeyIndex.Add(K, digest, number) keeps a number under a digest
--   KeyIndex.Seek(K, digest) -> n   how many numbers the digest has; the cursor is the index's, good for this step
--   KeyIndex.Number(K, i)           the cursor's i-th number
--   KeyIndex.Drop(K, digest, from, to)  takes out every number of the digest from `from` to `to`; moves the cursor
--   KeyIndex.Shared(runs, b, tally) -> true, or false past the last
--                                   one block of an index's merged entries (`runs`: K.runs) counted into `tally`: `digests`, `numbers`, and
--                                   `most`, the numbers under the digest that holds most. What waits for a merge is not in it
--   KeyIndex.Flush(K)               writes what Add and Remove gathered into the saved tree
--   K.runs                          the store underneath, for whoever runs its merges
--   KeyIndex.DIGESTS                729,000: how many digests there are
--   KeyIndex.Mix(h, n)              a running hash h (begin with 0) with one more whole number taken in
--   KeyIndex.OfText(text, from [, to])  the digest of a text's bytes from `from` to `to` (to its end with no `to`)
--   KeyIndex.Digest(h)              the digest of a running hash
--
-- What is saved, at parent[field]: a `Runs` store whose key is the digest and whose record is the number. So an
-- entry is the number's digits under a header of 4 bytes a digest, a new entry is appended and merged like any
-- record (no block is rewritten for each), and a lookup is a binary search over the blocks' first digests.
local GM = GuildMarket
local Digits = GM.Digits
local Runs = GM.Runs

local KeyIndex = {}

local byte = string.byte

KeyIndex.DIGESTS = 729000

local DIGESTS = KeyIndex.DIGESTS
local PRIME = 2147483647    -- a running hash stays under it, so each step's product is a whole number a double holds

function KeyIndex.Attach(parent, field, width, options)
  return { runs = Runs.Attach(parent, field, width, options), width = width }
end

function KeyIndex.Add(K, digest, number)
  local R = K.runs
  Digits.Put(R.rec, 0, number, K.width)
  Runs.Add(R, digest)
end

function KeyIndex.Seek(K, digest)
  return Runs.Open(K.runs, digest)
end

function KeyIndex.Number(K, i)
  local text, at = Runs.At(K.runs, i)
  return Digits.Get(text, at, K.width)
end

function KeyIndex.Drop(K, digest, from, to)
  for i = 1, KeyIndex.Seek(K, digest) do
    local number = KeyIndex.Number(K, i)
    if number >= from and number <= to then
      Runs.Remove(K.runs, i)
    end
  end
end

function KeyIndex.Shared(runs, b, tally)
  local text = runs.s.base[b]
  local at = 1
  while text and at <= #text do
    local digest, count = Digits.Get3(text, at), Digits.Get1(text, at + Runs.KEY)
    if digest ~= tally.digest then
      tally.digest, tally.digests, tally.under = digest, (tally.digests or 0) + 1, 0
    end
    tally.numbers, tally.under = (tally.numbers or 0) + count, tally.under + count
    tally.most = math.max(tally.most or 0, tally.under)
    at = at + Runs.HEAD + count * runs.w
  end
  return text ~= nil
end

function KeyIndex.Flush(K)
  Runs.Flush(K.runs)
end

function KeyIndex.Mix(h, n)
  return (h * 65599 + n % PRIME + 1) % PRIME
end

function KeyIndex.Digest(h)
  return h % DIGESTS
end

function KeyIndex.OfText(text, from, to)
  local h = 0
  for at = from, to or #text do
    h = (h * 65599 + byte(text, at)) % PRIME
  end
  return h % DIGESTS
end

GM.KeyIndex = KeyIndex
