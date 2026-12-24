-- TraderMarks: which listings of the trader's own results page are deals, by the engine's record, and their marks
-- on the rows: the gold outline, the margin and return after the name, both prices in the deal colour.
--
-- One verdict. A listing of the page is judged by the function every surface reads: Figures.Of for its item, the
-- listing found in that record (Listings.Match among those of its kind, the trader, its stack and its price: ALIKE is
-- enough, since those terms alone make a verdict, and the nearest is taken), and of it the
-- margin, the return and the rule's verdict as Figures.Listing gives them. The gold outline is the record's frame
-- (Figures' `frame`, the deal's stricter gate), which the record gives for the listing that stands for its item
-- (`rep`) alone: that listing's row is outlined where the frame is 1, and no other row is. Nothing is worked out
-- here. A listing
-- the facts do not hold (the player's own, a guild's special item, a page no read took in) has no record and no
-- mark.
--
-- When. A page is judged as a job of small steps (a page of a hundred is a hundred items' figures), started:
--   as the read that takes a page in says the page is written ("scan page", "search read") or ended ("read
--     ended"). "page came" lets go what was known of the page before, and where no read's word follows within
--     UNREAD_MS (capture passes a page over while it is busy with the one before) the page is judged as it is
--   as "item touched" names an item of the page while no read is open (a sale read from a guild's history, a
--     purchase booked)
--   as the add-on's screen goes from over the trader ("screen hiding") and as a scan ends ("scan ended"), where
--     a page came or changed meanwhile: under the screen nothing of the results is in sight, and a scan's pages
--     pass at one every few seconds with a hundred items' figures each, so neither is judged while it lasts. As the
--     screen goes the page waits STAY_MS first: mostly he is leaving the trader, and "trader left" then calls it off.
--     Judged at once, each leaving priced items of a page he never saw (console.log 137225 to 137327: +6.5 MB of the
--     pool over four traders, the arrays of an item with thousands of facts among them)
-- Nothing is judged where the game's trader screen is not as expected (TraderStock not attached).
-- As the job ends "trader page judged" (deals) is told, the rows in sight are set up again by the game and marked
-- as each passes Stock's row hook, and the results' buttons ask their names again. A row is worded there, when it
-- comes into sight, from the numbers kept by slot; a row whose listing is not the one judged in its slot (a page
-- that came this frame) gets no mark.
--
--   Marks.Deals() -> n            the deals on the page in hand, as last judged
--   Marks.Of(slot) -> margin, percent, deal   the record's figures for the listing in a slot (deal true or false);
--                                 nothing where the slot was not judged or the facts hold no such listing
--   Marks.Next(slot) -> slot      the next deal down the page after `slot` (from the top with none), round
--   Marks.Best() -> slot, margin  the deal that leaves the most
--   Marks.JUDGED                  "trader page judged"
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Colours = GM.Colours
local Signal = GM.Signal
local Work = GM.Work
local Events = GM.Events
local TradingHouse = GM.TradingHouse
local Items = GM.Items
local Listings = GM.Listings
local Saved = GM.Saved
local Sellers = GM.Sellers
local Traders = GM.Traders
local Reads = GM.Reads
local Scan = GM.Scan
local Figures = GM.Figures
local Stock = GM.TraderStock

local Marks = {}

Marks.JUDGED = "trader page judged"

Signal.Declare(Marks.JUDGED)

-- The page as last judged, by slot: the listing judged there (its link, stack and price) and the record's figures.
local sLink, sStack, sPrice, sMargin, sPercent, sDeal, sFrame = {}, {}, {}, {}, {}, {}, {}
local slots, deals = 0, 0
local onPage = {}               -- the items of the page, by item number
local stale = false             -- a page came or changed while the add-on's screen was over the trader
local job = nil
local later = nil               -- what calls off the judging that waits (for a read's word, or for the screen to go)

local UNREAD_MS = 1000
local STAY_MS = 700             -- the screen gone this long and the trader still open: he looks at its results

local function Clear()
  for slot = 1, slots do
    sLink[slot], sDeal[slot] = nil, nil
  end
  for item in pairs(onPage) do
    onPage[item] = nil
  end
  slots, deals = 0, 0
end

-- The place in the item's record of the listing the page shows. Where one alone is of its terms it is that one; the
-- seller's name is looked up only where there are more.
local function Held(item, kind, trader, stack, price, ends, seller)
  local at = Figures.Find(kind, trader, stack, price)
  local other = at and Figures.Find(kind, trader, stack, price, at + 1)
  if not other then
    return at
  end
  local hour, who = Saved.Hours(ends), Sellers.Find(seller) or 0
  local best, bestGrade, bestApart = nil, nil, 0
  while at do
    local itsKind, itsTrader, itsStack, itsPrice, _, itsEnds, place = Figures.Listing(at)
    local grade, apart = Listings.Match(item, kind, trader, stack, price, hour, who,
      item, itsKind, itsTrader, itsStack, itsPrice, Saved.Hours(itsEnds), Sellers.Of(trader, place))
    if grade >= Listings.ALIKE and Listings.Better(grade, apart, bestGrade, bestApart) then
      best, bestGrade, bestApart = at, grade, apart
    end
    at, other = other, other and Figures.Find(kind, trader, stack, price, other + 1)
  end
  return best
end

-- One slot: its listing noted, and the record's verdict where the facts hold it. False where the deadline came before
-- its item's figures were made: the slot is then judged again.
local function Judge(slot, trader, now, deadlineMs)
  local link, stack, price, _, _, seller, secondsLeft = TradingHouse.Listing(slot)
  sLink[slot], sStack[slot], sPrice[slot], sDeal[slot] = link, stack, price, nil
  local item, kind = nil, nil
  if link then
    item, kind = Items.Find(link)
  end
  if not item or not kind or not trader then
    return true
  end
  onPage[item] = true
  local F = Figures.Of(item, now, deadlineMs)
  if not F then
    return false
  end
  local at = Held(item, kind, trader, stack, price, now + secondsLeft, seller)
  if at then
    local _, _, _, _, _, _, _, margin, percent, deal = Figures.Listing(at)
    sMargin[slot], sPercent[slot], sDeal[slot] = margin, percent, deal
    sFrame[slot] = at == F.rep and F.frame == 1
    if deal == 1 then
      deals = deals + 1
    end
  end
  return true
end

local function Step(self, deadlineMs)
  local now = Clock.Seconds()
  while self.at < self.slots do
    self.midway = not Judge(self.at + 1, self.trader, now, deadlineMs)
    self.at = self.at + (self.midway and 0 or 1)
    if self.midway or Clock.Ms() >= deadlineMs then
      return false
    end
  end
  return true
end

local function Done(self, reason)
  if job == self then
    job = nil
  end
  if reason ~= "done" then
    return
  end
  Signal.Emit(Marks.JUDGED, deals)
  Stock.Redraw()
  Stock.Refresh()
end

local function NotLater()
  if later then
    later()
    later = nil
  end
end

-- Judges the page the results list holds, from its first slot; a judging under way is let go.
local function Start()
  NotLater()
  if job then
    Work.Cancel(job)
  end
  local guildId = TradingHouse.Open()
  if not guildId or not Stock.Attach() then
    return Clear()
  end
  if Stock.Covered() or Scan.Running() then
    stale = true
    return
  end
  Clear()
  stale = false
  slots = TradingHouse.Slots()
  job = Work.Add({ name = "trader: the page judged", rank = Work.SCREEN, step = Step, done = Done, at = 0, slots = slots,
    trader = Traders.Number(guildId) })
end

local function Later(ms)
  NotLater()
  later = Events.Later("trader: the page judged later", ms, Start)
end

Signal.On("page came", function()
  if job then
    Work.Cancel(job)
  end
  Clear()
  if Stock.Covered() or Scan.Running() then
    stale = true
  else
    Later(UNREAD_MS)
  end
end)

Signal.On("scan page", Start)
Signal.On("search read", Start)
Signal.On("read ended", Start)

Signal.On("item touched", function(item)
  if onPage[item] and not job and not Reads.Open() then
    Start()
  end
end)

local function Due(ms)
  if stale then
    Later(ms)
  end
end

Signal.On("screen hiding", function() Due(STAY_MS) end)
Signal.On("scan ended", function() Due(0) end)

Signal.On("trader left", function()
  NotLater()
  if job then
    Work.Cancel(job)
  end
  Clear()
  stale = false
end)

Stock.Rows(function(control, slot, link, stack, price)
  -- (the row's listing is the one judged in its slot: what the hook gives of it, its item by its link)
  local deal = sDeal[slot] == 1
    and Listings.Match(sLink[slot], 0, 0, sStack[slot], sPrice[slot], nil, nil, link, 0, 0, stack, price) == Listings.SAME
  Stock.Frame(control, deal and sFrame[slot])
  if deal then
    Stock.Mark(control, Colours.DEAL .. Text.SignedGold(sMargin[slot]) .. " " .. Text.Percent(sPercent[slot]) .. Colours.OFF)
  end
end)

function Marks.Deals()
  return deals
end

function Marks.Of(slot)
  if sDeal[slot] == nil then
    return nil
  end
  return sMargin[slot], sPercent[slot], sDeal[slot] == 1
end

function Marks.Next(slot)
  local from = slot or 0
  for step = 1, slots do
    local at = (from + step - 1) % slots + 1
    if sDeal[at] == 1 then
      return at
    end
  end
  return nil
end

function Marks.Best()
  local best = nil
  for slot = 1, slots do
    if sDeal[slot] == 1 and (not best or sMargin[slot] > sMargin[best]) then
      best = slot
    end
  end
  if best then
    return best, sMargin[best]
  end
  return nil
end

GM.TraderMarks = Marks
