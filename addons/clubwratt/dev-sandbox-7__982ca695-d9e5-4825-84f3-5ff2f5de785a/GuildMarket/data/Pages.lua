-- Pages: a long array of numbers held as pages of 4,096, so it grows a page at a time and never copies itself
-- (one long Lua array doubles and copies as it grows, and leaves its old self as garbage).
--
--   local P = Pages.New()
--   Pages.Count(P)                  how many numbers: the highest place ever set
--   Pages.Get(P, i)                 the number at place i (0 where none was set); nothing past the end
--   Pages.Set(P, i, value)          sets place i, growing the array to reach it: only the page that holds it is made
--   Pages.PageCount(P)              how many pages: the page of the highest place ever set
--   Pages.Page(P, p) -> page, n     page p as a plain array and how many of its places are in use: a pass over
--                                   every number is a loop over the pages and a loop over each, with no call
--                                   a number. A page below the highest that was never made reads as one page of
--                                   zeros, the same for every such page and never written
--   Pages.SIZE                      4,096
--
-- Place i is at page floor((i - 1) / 4096) + 1, index (i - 1) % 4096 + 1. A page is filled with 0 when it is
-- made, so it holds no nil and never changes its size; a page is made only when a place on it is set, so one number
-- at place 40,000 makes one page, not ten (engine/Index's first making of a UI load was 1.3 MB of pages below its
-- item: tooltip-cache's report, section 1). Nothing here is saved.
local GM = GuildMarket

local Pages = {}

local floor = math.floor

Pages.SIZE = 4096

local SIZE = Pages.SIZE
local zeros = nil         -- the page every page never made reads as (Pages.Page), made at its first need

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
  local page = P[floor((i - 1) / SIZE) + 1]
  return page and page[(i - 1) % SIZE + 1] or 0
end

function Pages.Set(P, i, value)
  local p = floor((i - 1) / SIZE) + 1
  local page = P[p]
  if not page then
    page = {}
    for at = 1, SIZE do
      page[at] = 0
    end
    P[p] = page
    P.pages = p > P.pages and p or P.pages
  end
  page[(i - 1) % SIZE + 1] = value
  if i > P.n then
    P.n = i
  end
end

function Pages.Page(P, p)
  local page = P[p]
  if not page and p <= P.pages then
    if not zeros then
      zeros = {}
      for at = 1, SIZE do
        zeros[at] = 0
      end
    end
    page = zeros
  end
  if p < P.pages then
    return page, SIZE
  end
  return page, P.n - (p - 1) * SIZE
end

GM.Pages = Pages
