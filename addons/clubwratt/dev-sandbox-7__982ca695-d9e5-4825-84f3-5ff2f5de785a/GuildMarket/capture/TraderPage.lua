-- TraderPage: one page of a trader's results, copied off the game's list the moment it comes and taken into the read
-- that is open. The copy is plain values in arrays by position, reused from page to page, so the page is the
-- same page however many frames its taking is spread over.
--
--   TraderPage.Copy() -> count            copies the listings the results list holds now (TradingHouse.Listing): an
--                                   empty slot and a guild's own special item are left out. Returns how many
--   TraderPage.Take(seen, deadlineMs) -> finished
--                                   takes the copy's listings into the open read (Reads.Take), going on from
--                                   where the last call stopped, until Clock.Ms() reaches the deadline. `seen` is
--                                   the read's table of the listings it took, by the game's id of each, each to
--                                   its place in the read (Reads.Take's number, so the read can say which id a
--                                   listing it holds has: Scan.Shown), or 0 where the read did not keep it (no item
--                                   link, his own...): every listing shown is in it, so "on a page that came" is
--                                   one question (Scan's rule for a purchase). A listing it holds is passed over, so
--                                   a listing is taken once however often its page, or a page it moved to, is read
--   TraderPage.Taken(), TraderPage.Passed()     of the copy, how many the read took and how many were passed over as seen
--   TraderPage.Older()                    of those passed over, how many end strictly before the copy's first listing:
--                                   a take-up's anchor (Scan), which a tie of end time across a page's edge, ordered
--                                   either way by a search sent anew, cannot fake
--   TraderPage.Lowest(link) -> price      the lowest price for one among the copy's listings of that link; nothing
--                                   where it holds none
--   TraderPage.Me()                       the player's account name, as the game gave it when the add-on loaded
--
-- Copying and taking make no garbage of their own: what a page costs is what the read writes for its new listings.
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Vars = GM.Vars
local TradingHouse = GM.TradingHouse
local Reads = GM.Reads

local TraderPage = {}

local CHECK_EVERY = 8          -- listings taken between two looks at the clock

local pLink, pStack, pPrice, pQuality, pName, pSeller, pEnds, pId = {}, {}, {}, {}, {}, {}, {}, {}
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

function TraderPage.Take(seen, deadlineMs)
  while at < count do
    local i = at + 1
    at = i
    local id = pId[i]
    if seen[id] then
      passed = passed + 1
      if pEnds[i] < pEnds[1] then
        older = older + 1
      end
    else
      local place = Reads.Take(pLink[i], pQuality[i], pName[i], pStack[i], pPrice[i], pEnds[i], pSeller[i])
      seen[id] = place or 0       -- (one the read did not keep was shown all the same: 0)
      if place then
        taken = taken + 1
      end
    end
    if i % CHECK_EVERY == 0 and deadlineMs and at < count and Clock.Ms() >= deadlineMs then
      return false
    end
  end
  return true
end

function TraderPage.Taken()
  return taken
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
