-- TraderPage: one page of a trader's results, copied off the game's list the moment it comes and taken into the read
-- that is open. The copy is plain values in arrays by position, reused from page to page, so the page is the
-- same page however many frames its taking is spread over.
--
--   TraderPage.Copy() -> count            copies the listings the results list holds now (TradingHouse.Listing): an
--                                   empty slot and a guild's own special item are left out. Returns how many
--   TraderPage.Take(seen, deadlineMs [, beside]) -> finished
--                                   takes the copy's listings into the open read (Reads.Take), going on from
--                                   where the last call stopped, until Clock.Ms() reaches the deadline. `seen` is
--                                   the read's table of the listings it took, by the game's id of each, each to
--                                   its place in the read (Reads.Take's number, so the read can say which id a
--                                   listing it holds has: Scan.Shown), or 0 where the read did not keep it (no item
--                                   link, his own...): every listing shown is in it, so "on a page that came" is
--                                   one question (Scan's rule for a purchase). A listing it holds is passed over, so
--                                   a listing is taken once however often its page, or a page it moved to, is read.
--                                   `beside`: the page joins none of the read's proven pages (his search's: capture/Search;
--                                   a scan's own that does not hold: capture/TakeUp.Joins): what it
--                                   takes is held as -1 - its place, shown but on no proven page, so
--                                   no such listing is a witness (Overlaps) or a purchase off a proven page (Scan); a
--                                   page that joins and shows it again holds it as on a proven one from then on
--   TraderPage.Bought(id)                 of the copy, the listing of that id not yet taken is left out: he bought it
--   TraderPage.Taken(), TraderPage.Passed()     of the copy, how many the read took and how many were passed over as seen
--   TraderPage.New()                      of those the read took, how many it had not known
--   TraderPage.Took(k) -> item, hour      of the copy, the k-th listing the read took (1 to Taken()): its item as the
--                                   read resolved its link, and the hour it ends (Saved.Hours); so a reader of the
--                                   page's listings resolves no link again (capture/ScanBar: the Shopping List's)
--   TraderPage.Overlaps(seen) -> true or false   of the copy, before any of it is taken: whether it shows a listing that was taken
--                                   off a proven page and ends strictly before the copy's first: then every listing
--                                   above the copy was shown (capture/TakeUp). A tie of end time across a page's edge,
--                                   ordered either way by a search sent anew, cannot fake it
--   TraderPage.Newest() -> ends           of the copy, when its first listing ends; nothing where it holds none
--   TraderPage.Disorder() -> n, minutes   the first listing of the copy that ends over ORDER_S after one before it, and by how
--                                   much: the page is not in the order asked, by end, latest first. Nothing where it is
--   TraderPage.Lowest(link) -> price      the lowest price for one among the copy's listings of that link; nothing
--                                   where it holds none
--   TraderPage.Me()                       the player's account name, as the game gave it when the add-on loaded
--
-- Copying and taking make no garbage of their own: what a page costs is what the read writes for its new listings.
-- What the take took is kept as two arrays of numbers by position, reused from page to page.
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Vars = GM.Vars
local TradingHouse = GM.TradingHouse
local Saved = GM.Saved
local Reads = GM.Reads

local TraderPage = {}


local pLink, pStack, pPrice, pQuality, pName, pSeller, pEnds, pId = {}, {}, {}, {}, {}, {}, {}, {}
local tItem, tHour = {}, {}     -- what the take took, by its order: the item and the end hour (Took)
local count, at, taken, passed, new = 0, 0, 0, 0, 0
local ORDER_S = 3600            -- an end is kept to the hour, and a range ends an hour above the last listing shown (facts/Reads):
                                -- within that a page out of order misleads nobody
local strayAt, strayBy = nil, 0  -- the copy's first listing out of the order asked, and by how many minutes
local me = ""

Signal.On(Vars.READY, function(_, account)
  me = account
end)

function TraderPage.Me()
  return me
end

function TraderPage.Copy()
  local now = Clock.Seconds()
  local n, least = 0, math.huge
  strayAt, strayBy = nil, 0
  for slot = 1, TradingHouse.Slots() do
    local link, stack, price, quality, name, seller, secondsLeft, id = TradingHouse.Listing(slot)
    if link then
      n = n + 1
      pLink[n], pStack[n], pPrice[n], pQuality[n], pName[n] = link, stack, price, quality, name
      local ends = now + secondsLeft
      pSeller[n], pEnds[n], pId[n] = seller, ends, id
      if ends < least then
        least = ends
      elseif ends > least + ORDER_S and not strayAt then
        strayAt, strayBy = n, (ends - least) / 60
      end
    end
  end
  for i = n + 1, count do
    pLink[i], pName[i], pSeller[i], pId[i] = nil, nil, nil, nil
  end
  count, at, taken, passed, new = n, 0, 0, 0, 0
  return n
end

function TraderPage.Newest()
  return count > 0 and pEnds[1] or nil
end

function TraderPage.Disorder()
  return strayAt, strayBy
end

function TraderPage.Overlaps(seen)
  for i = 2, count do
    local had = seen[pId[i]]
    if had and had > 0 and pEnds[i] < pEnds[1] then     -- (0: one he bought off this page marks no place, Scan's Moved)
      return true
    end
  end
  return false
end

function TraderPage.Bought(id)
  for i = at + 1, count do
    if pId[i] == id then
      pLink[i] = nil
    end
  end
end

function TraderPage.Take(seen, deadlineMs, beside)
  while at < count do
    local i = at + 1
    at = i
    local id = pId[i]
    local had = seen[id]
    if not pLink[i] then
      -- (bought since the copy was made: it stands no more)
    elseif had then
      passed = passed + 1
      if had < 0 and not beside then
        had = -1 - had
        seen[id] = had            -- (shown on a proven page now)
      end
      if had ~= 0 then
        Reads.Passed(pEnds[i])
      end
    else
      local place, item, hour, added = Reads.Take(pLink[i], pQuality[i], pName[i], pStack[i], pPrice[i], pEnds[i],
        pSeller[i])
      place = place or 0
      seen[id] = beside and -1 - place or place     -- (one the read did not keep was shown all the same: 0)
      if place > 0 then
        taken, new = taken + 1, new + (added and 1 or 0)
        tItem[taken], tHour[taken] = item, hour
      end
    end
    if deadlineMs and at < count and Clock.Ms() >= deadlineMs then
      Saved.Flush()             -- (a listing reaches the saved tree with its item on the trader's list, or the next read stores it twice)
      return false
    end
  end
  return true
end

function TraderPage.Taken()
  return taken
end

function TraderPage.New()
  return new
end

function TraderPage.Took(k)
  return tItem[k], tHour[k]
end

function TraderPage.Passed()
  return passed
end

function TraderPage.Lowest(link)
  local lowest = nil
  for i = 1, count do
    if pLink[i] == link then
      local each = pPrice[i] / pStack[i]
      if not lowest or each < lowest then
        lowest = each
      end
    end
  end
  return lowest
end

GM.TraderPage = TraderPage
