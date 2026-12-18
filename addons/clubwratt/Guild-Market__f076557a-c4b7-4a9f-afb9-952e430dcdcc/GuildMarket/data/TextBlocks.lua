-- TextBlocks: a list of texts of any length (item names, seller names), each known by its number, its place in
-- the list.
--
--   local B = TextBlocks.Attach(parent, field [, options])
--                                   reads the list saved at parent[field] (made empty where there is none)
--   TextBlocks.Count(B)             how many texts
--   TextBlocks.Add(B, text) -> number
--                                   adds a text at the end. A text is cut at 600 bytes, at a whole character,
--                                   and a bar in it is kept as a comma, since the bar ends a text in a block
--   TextBlocks.Span(B, number) -> text, from, to
--                                   where the text lies: the saved text that holds it and its first and last
--                                   byte there (to < from for an empty text); nothing for a number not held
--   TextBlocks.After(B, number, text, to) -> text, from, to
--                                   as Span, where `text` and `to` are what Span or After gave for number - 1:
--                                   a walk of every text in order, one find a text
--   TextBlocks.Text(B, number)      the text itself, made as a new text: for showing or saving, not for a test
--   TextBlocks.Is(B, number, text [, skip])
--                                   the text, after its first `skip` bytes, equals `text`: compared in place
--   TextBlocks.Seek(B, pattern)     begins a search of every text for a Lua pattern (which must not match a bar)
--   TextBlocks.Hit(B) -> number, text, from, to, hitFrom, hitTo
--                                   the next text that holds the pattern, as Span gives it, and where the
--                                   pattern lies; nothing when the search has ended. One find a block, not one
--                                   a text
--   TextBlocks.Valid(saved)         the saved part has a list's shape
--
-- What is saved, at parent[field]: `n`, how many texts, and `blocks`. Block b holds texts (b - 1) * 32 + 1 to
-- b * 32, so a text's block is found by arithmetic and the text by walking the bars before it. A full block is
-- one text, each of its texts ended by a bar; where that would pass 1,700 bytes as the saved file writes them
-- (Text.Written: a quote or a backslash in a name counts two) it is a list of such texts instead. The last block,
-- while it fills, is a list with one entry a text, so adding a text rewrites nothing.
local GM = GuildMarket
local Text = GM.Text

local TextBlocks = {}

local find, sub, floor, concat = string.find, string.sub, math.floor, table.concat

local PER = 32            -- texts a block
local BLOCK_BYTES = 1700  -- the most bytes of one saved text, as written (under Text.LONGEST)
local TEXT_MOST = 600     -- the most bytes of one text
local SEP = "|"

function TextBlocks.Valid(saved)
  if type(saved) ~= "table" or type(saved.blocks) ~= "table" or type(saved.n) ~= "number" then
    return false
  end
  for _, block in pairs(saved.blocks) do
    if type(block) == "table" then
      for _, part in pairs(block) do
        if type(part) ~= "string" then
          return false
        end
      end
    elseif type(block) ~= "string" then
      return false
    end
  end
  return true
end

function TextBlocks.Attach(parent, field, options)
  if not TextBlocks.Valid(parent[field]) then
    parent[field] = { blocks = {}, n = 0 }
  end
  return {
    s = parent[field],
    per = options and options.per or PER,
    limit = options and options.block or BLOCK_BYTES,
    -- A search under way: its pattern, the block and the part of it reached, where the next find begins, and
    -- the text that place lies in (where it starts and its number).
    pattern = nil, sb = 1, sc = 1, sp = 1, st = 1, sk = 1,
  }
end

function TextBlocks.Count(B)
  return B.s.n
end

-- A full block's texts as one saved text, or as several where one would pass the limit.
local function Seal(open, per, limit)
  local parts, count, from, size = nil, 0, 1, 0
  for i = 1, per do
    local length = Text.Written(open[i]) + 1
    if size + length > limit and i > from then
      parts = parts or {}
      count = count + 1
      parts[count] = concat(open, SEP, from, i - 1) .. SEP
      from, size = i, 0
    end
    size = size + length
  end
  local last = concat(open, SEP, from, per) .. SEP
  if not parts then
    return last
  end
  parts[count + 1] = last
  return parts
end

function TextBlocks.Add(B, text)
  text = Text.Cut(text, TEXT_MOST)
  if find(text, SEP, 1, true) then
    text = string.gsub(text, "|", ",")
  end
  local s, per = B.s, B.per
  local n = s.n
  local b, k = floor(n / per) + 1, n % per
  local open = s.blocks[b]
  if k == 0 then
    open = {}
    s.blocks[b] = open
  end
  open[k + 1] = text
  s.n = n + 1
  if k + 1 == per then
    s.blocks[b] = Seal(open, per, B.limit)
  end
  return n + 1
end

function TextBlocks.Span(B, number)
  local s, per = B.s, B.per
  local n = s.n
  if number < 1 or number > n then
    return nil
  end
  local b, k = floor((number - 1) / per) + 1, (number - 1) % per
  local block = s.blocks[b]
  if type(block) == "string" then
    local p = 1
    for _ = 1, k do
      p = find(block, SEP, p, true) + 1
    end
    return block, p, find(block, SEP, p, true) - 1
  end
  if n % per ~= 0 and b == floor(n / per) + 1 then
    local text = block[k + 1]
    return text, 1, #text
  end
  local c, p = 1, 1
  local part = block[1]
  while part do
    local e = find(part, SEP, p, true)
    if not e then
      c, p = c + 1, 1
      part = block[c]
    elseif k == 0 then
      return part, p, e - 1
    else
      k, p = k - 1, e + 1
    end
  end
  return nil
end

-- Where text `number` lies, given where text number - 1 ended (`text`, `to`, as Span gave them): within one saved
-- text, the next begins past the bar, so a walk of every text in order finds each with one find.
function TextBlocks.After(B, number, text, to)
  if text and (number - 1) % B.per > 0 and to + 2 <= #text then
    return text, to + 2, find(text, SEP, to + 2, true) - 1
  end
  return TextBlocks.Span(B, number)
end

function TextBlocks.Text(B, number)
  local text, from, to = TextBlocks.Span(B, number)
  if not text then
    return nil
  end
  return sub(text, from, to)
end

function TextBlocks.Is(B, number, text, skip)
  local held, from, to = TextBlocks.Span(B, number)
  if not held then
    return false
  end
  from = from + (skip or 0)
  local length = #text
  if to - from + 1 ~= length then
    return false
  end
  return length == 0 or find(held, text, from, true) == from
end

function TextBlocks.Seek(B, pattern)
  B.pattern, B.sb, B.sc, B.sp, B.st, B.sk = pattern, 1, 1, 1, 1, 1
end

-- The search moves on to the next block.
local function NextBlock(B, b)
  B.sb, B.sc, B.sp, B.st, B.sk = b + 1, 1, 1, 1, b * B.per + 1
end

-- A hit at `a` to `z` in a sealed part: the pointer walks to the text the hit lies in, and the search goes on
-- after that text. Returns the text's number and span where the whole hit lies inside it.
local function Place(B, part, a, z)
  local st, sk = B.st, B.sk
  local e = find(part, SEP, st, true)
  while e < a do
    st, sk = e + 1, sk + 1
    e = find(part, SEP, st, true)
  end
  B.st, B.sk, B.sp = e + 1, sk + 1, e + 1
  if z < e then
    return sk, st, e - 1
  end
  return nil
end

-- The search leaves one part of a block that is a list of parts: the texts left in it are counted past.
local function NextPart(B, part)
  local st, sk = B.st, B.sk
  local e = find(part, SEP, st, true)
  while e do
    st, sk = e + 1, sk + 1
    e = find(part, SEP, st, true)
  end
  B.sc, B.sp, B.st, B.sk = B.sc + 1, 1, 1, sk
end

function TextBlocks.Hit(B)
  local s, per, pattern = B.s, B.per, B.pattern
  local openBlock = s.n % per ~= 0 and floor(s.n / per) + 1 or 0
  while true do
    local b = B.sb
    local block = s.blocks[b]
    if not block then
      return nil
    end
    local sealed = type(block) == "string"
    local part = sealed and block or block[B.sc]
    if not part then
      NextBlock(B, b)
    elseif b == openBlock then
      local number = (b - 1) * per + B.sc
      B.sc = B.sc + 1
      local a, z = find(part, pattern)
      if a then
        return number, part, 1, #part, a, z
      end
    else
      local a, z = find(part, pattern, B.sp)
      if a then
        local number, from, to = Place(B, part, a, z)
        if number then
          return number, part, from, to, a, z
        end
      elseif sealed then
        NextBlock(B, b)
      else
        NextPart(B, part)
      end
    end
  end
end

GM.TextBlocks = TextBlocks
