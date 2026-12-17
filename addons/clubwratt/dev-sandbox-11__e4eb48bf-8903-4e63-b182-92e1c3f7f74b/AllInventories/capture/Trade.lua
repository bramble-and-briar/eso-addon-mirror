-- Trade: the account's own listings at the guild traders (design section 5, "Listings"; spike-sources A5), as the
-- old add-on and Guild Market learned them on the console: a listing posted is read off the game's own calls
-- (post-hooks on SetPendingItemPost and RequestPostItemOnTradingHouse) and counted when the game answers
-- POST_PENDING with success; the game's own list is read only once the game fetched it (LISTINGS_PENDING) or
-- shortened it by a cancel (CANCEL_SALE_PENDING), and replaces the guild's listings whole; a listing expires at the
-- time read plus the time remaining (30 days from its posting), checked at each arrival; a guild left drops its
-- listings. The add-on never asks the trader for anything: a request of its own locks the trader's Search.
-- A listing sold stays counted until the guild's listings are read again or it expires, or until the guild's sales
-- history shows it sold where LibSalesHistory is installed (Sold).
--
--   Trade.Start()            the handlers registered; the hooks are placed as the first trader opens
--   Trade.ExpireStep(state)  a job's step: listings past their expiry removed (state.expired counts them)
local AI = AllInventories
local Store, Link, Kinds = AI.Store, AI.Link, AI.Kinds
local Bags, Trader, Guilds = AI.Bags, AI.Trader, AI.Guilds
local Live = AI.Live

local Trade = {}

-- A guild store listing lasts 30 days (BetterCharacterOverviewScanActions.lua:897-898).
Trade.LISTING_SECONDS = 30 * 24 * 60 * 60

local hooked = false
local noted = {}          -- the item made pending a post, as the game's confirmation opened
local posting = {}        -- the posting sent, until the game answers it
local cancelled = {}      -- the listing a cancel was sent for, read off the game's list as it was sent

-- The slot's item into record: false where the slot reads empty.
local function Note(record, bag, slot)
  local link = Bags.Link(bag, slot)
  if link == "" then
    return false
  end
  record.link = link
  record.itemType, record.equipType, record.idOnly = Bags.Class(bag, slot)
  return true
end

local function OnPending(bag, slot)
  noted.slot = nil
  if Note(noted, bag, slot) then
    noted.bag, noted.slot = bag, slot
  end
end

-- What was posted is read off the slot as it is sent, or, where the slot reads empty then, as the item was made
-- pending (guild-market src/game/Dealings.lua:217-237).
local function OnPost(bag, slot, quantity, price)
  posting.live, posting.count, posting.price, posting.guildId = true, quantity, price, Trader.Guild()
  if not Note(posting, bag, slot) then
    if noted.slot == slot and noted.bag == bag then
      posting.link, posting.itemType, posting.equipType, posting.idOnly = noted.link, noted.itemType,
        noted.equipType, noted.idOnly
    else
      posting.link = nil
    end
  end
  noted.slot = nil
end

local function OnCancel(index)
  local link, stack = Trader.Listing(index)
  cancelled.live, cancelled.id, cancelled.count = true, Link.Id(link) or 0, stack or 0
end

-- The game's list, current now, replaces the guild's listings.
local function Read()
  local guildId = Trader.Guild()
  if not guildId then
    return nil
  end
  local p = Store.Guild(guildId)
  local was = Store.NumListings(p)
  for k = was, 1, -1 do
    Store.RemoveListing(p, k)
  end
  local now, n = Trader.Now(), Trader.NumListings()
  for i = 1, n do
    local link, stack, price, secondsLeft = Trader.Listing(i)
    if link ~= "" and stack and stack > 0 then
      local itemType, equipType, idOnly = Live.LinkClass(link)
      Store.AddListing(p, link, itemType, equipType, idOnly, stack, price, now + secondsLeft, now)
    end
  end
  return guildId, Store.NumListings(p), was
end

local function Posted(ok)
  if ok and posting.live and posting.link and posting.guildId then
    local now = Trader.Now()
    Store.AddListing(Store.Guild(posting.guildId), posting.link, posting.itemType, posting.equipType,
      posting.idOnly, posting.count, posting.price, now + Trade.LISTING_SECONDS, now)
    AI.Log("listing posted: guild %d, item %d x%d at %d", posting.guildId, Link.Id(posting.link), posting.count,
      posting.price)
  elseif ok then
    AI.Log("listing posted and not counted: %s", posting.live and "the item sent could not be read"
      or "no posting was seen sent")
  end
  posting.live = false
end

local function Answered(what, ok)
  if what == Trader.POSTED then
    return Posted(ok)
  end
  local wasCancel = what == Trader.CANCELLED
  if ok then
    local guildId, n, was = Read()
    if not guildId then
      AI.Log("listings not read: the trader names no guild")
    elseif wasCancel then
      AI.Log("listing cancelled: guild %d, item %d x%d; the game's list now %d (was %d)", guildId,
        cancelled.live and cancelled.id or 0, cancelled.live and cancelled.count or 0, n, was)
    else
      AI.Log("listings fetched: guild %d, %d listings (%d known before)", guildId, n, was)
    end
  end
  if wasCancel then
    cancelled.live = false
  end
end

local function Opened()
  if not hooked then
    hooked = true
    Trader.Hook(OnPending, OnPost, OnCancel)
    AI.Log("trader: post-hooks placed on the game's posting and cancelling")
  end
end

local function Closed()
  posting.live, noted.slot, cancelled.live = false, nil, false
end

local function Left(guildId)
  local p = Store.Place(Kinds.LISTED, guildId)
  if p then
    Store.DropPlace(p)
    AI.Log("dropped: listed %d, the guild left", guildId)
  end
end

function Trade.ExpireStep(state)
  local now, expired, p = Trader.Now(), 0, Store.NextPlace()
  while p do
    if Store.Info(p) == Kinds.LISTED then
      for k = Store.NumListings(p), 1, -1 do
        local _, _, expires = Store.Listing(p, k)
        if expires <= now then
          Store.RemoveListing(p, k)
          expired = expired + 1
        end
      end
    end
    p = Store.NextPlace(p)
  end
  state.expired = expired
  return true
end

function Trade.Start()
  Trader.OnOpen(Opened)
  Trader.OnClose(Closed)
  Trader.OnAnswer(Answered)
  Guilds.OnLeft(Left)
end

AI.Trade = Trade
