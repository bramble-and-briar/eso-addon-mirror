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
--                                   `beside`: the page is read beside the read's own pages (capture/TakeUp): what it
--                                   takes is held as -1 - its place, shown but not on a page of the read's own, so
--                                   no such listing is an anchor (Older) or a purchase off a page read (Scan); a
--                                   page of the read's own that shows it again holds it as its own from then on
--   TraderPage.Taken(), TraderPage.Passed()     of the copy, how many the read took and how many were passed over as seen
--   TraderPage.Took(k) -> item, hour      of the copy, the k-th listing the read took (1 to Taken()): its item as the
--                                   read resolved its link, and the hour it ends (Saved.Hours); so a reader of the
--                                   page's listings resolves no link again (capture/ScanBar: the Shopping List's)
--   TraderPage.Older()                    of those passed over, how many end strictly before the copy's first listing:
--                                   a take-up's anchor (Scan), which a tie of end time across a page's edge, ordered
--                                   either way by a search sent anew, cannot fake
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
local Reads = GM.Reads

local TraderPage = {}


local pLink, pStack, pPrice, pQuality, pName, pSeller, pEnds, pId = {}, {}, {}, {}, {}, {}, {}, {}
local tItem, tHour = {}, {}     -- what the take took, by its order: the item and the end hour (Took)
local count, at, taken, passed, older = 0, 0, 0, 0, 0
local me = ""

Signal.On(Vars.READY, function(_, account)
  me = account
end)

function TraderPage.Me()
  return me
end

function TraderPage.Copy()
  local now = Clock.Seconds()
  local n = 0
  for slot = 1, TradingHouse.Slots() do
    local link, stack, price, quality, name, seller, secondsLeft, id = TradingHouse.Listing(slot)
    if link then
      n = n + 1
      pLink[n], pStack[n], pPrice[n], pQuality[n], pName[n] = link, stack, price, quality, name
      pSeller[n], pEnds[n], pId[n] = seller, now + secondsLeft, id
    end
  end
  for i = n + 1, count do
    pLink[i], pName[i], pSeller[i], pId[i] = nil, nil, nil, nil
  end
  count, at, taken, passed, older = n, 0, 0, 0, 0
  return n
end

function TraderPage.Take(seen, deadlineMs, beside)
  while at < count do
    local i = at + 1
    at = i
    local id = pId[i]
    local had = seen[id]
    if had then
      passed = passed + 1
      if had >= 0 and pEnds[i] < pEnds[1] then
        older = older + 1
      elseif had < 0 and not beside then
        seen[id] = -1 - had       -- (shown on a page of the read's own now)
      end
    else
      local place, item, hour = Reads.Take(pLink[i], pQuality[i], pName[i], pStack[i], pPrice[i], pEnds[i],
        pSeller[i])
      place = place or 0
      seen[id] = beside and -1 - place or place     -- (one the read did not keep was shown all the same: 0)
      if place > 0 then
        taken = taken + 1
        tItem[taken], tHour[taken] = item, hour
      end
    end
    if deadlineMs and at < count and Clock.Ms() >= deadlineMs then
      return false
    end
  end
  return true
end

function TraderPage.Taken()
  return taken
end

function TraderPage.Took(k)
  return tItem[k], tHour[k]
end

function TraderPage.Passed()
  return passed
end

function TraderPage.Older()
  return older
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
