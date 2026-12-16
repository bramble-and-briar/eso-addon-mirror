-- Pages: a long array of numbers held as pages of 4,096, so it grows a page at a time and never copies itself
-- (one long Lua array doubles and copies as it grows, and leaves its old self as garbage).
--
--   local P = Pages.New()
--   Pages.Count(P)                  how many numbers: the highest place ever set
--   Pages.Get(P, i)                 the number at place i (0 where none was set); nothing past the end
--   Pages.Set(P, i, value)          sets place i, growing the array to reach it
--   Pages.PageCount(P)              how many pages
--   Pages.Page(P, p) -> page, n     page p as a plain array and how many of its places are in use: a pass over
--                                   every number is a loop over the pages and a loop over each, with no call
--                                   a number
--   Pages.SIZE                      4,096
--
-- Place i is at page floor((i - 1) / 4096) + 1, index (i - 1) % 4096 + 1. A page is filled with 0 when it is
-- made, so it holds no nil and never changes its size. Nothing here is saved.
local GM = GuildMarket

local Pages = {}

local floor = math.floor

Pages.SIZE = 4096

local SIZE = Pages.SIZE

function Pages.New()
  return { n = 0, pages = 0 }
end

function Pages.Count(P)
  return P.n
end

function Pages.PageCount(P)
  return P.pages
end

function Pages.Get(P, i)
  if i < 1 or i > P.n then
    return nil
  end
  return P[floor((i - 1) / SIZE) + 1][(i - 1) % SIZE + 1]
end

function Pages.Set(P, i, value)
  local p = floor((i - 1) / SIZE) + 1
  while P.pages < p do
    local page = {}
    for at = 1, SIZE do
      page[at] = 0
    end
    P.pages = P.pages + 1
    P[P.pages] = page
  end
  P[p][(i - 1) % SIZE + 1] = value
  if i > P.n then
    P.n = i
  end
end

function Pages.Page(P, p)
  if p < P.pages then
    return P[p], SIZE
  end
  return P[p], P.n - (p - 1) * SIZE
end

GM.Pages = Pages
