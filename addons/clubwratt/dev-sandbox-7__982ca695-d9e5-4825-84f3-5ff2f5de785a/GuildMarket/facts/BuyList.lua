-- BuyList: the Buy List of the megaserver: listings the player put aside to buy later, at most 50, the oldest let
-- go past that. No capture fills it: the Buy List's feature does, and reads it.
--
-- An entry is one listing he put on: its item, kind, trader's guild id, stack and price of the stack, its end (the
-- hour, as facts/Listings keeps it) and its seller's name where they were known as it was put on, and its ordinal:
-- which of the listings alike in all of that it was put on from (1 the first in the facts' order). Listings alike in
-- everything the facts keep of them (a seller's batch put up in one go) cannot be told apart by anyone, the game
-- included: four of them put on are four entries, and the ordinal is what lets the row he pressed carry the mark.
--
--   BuyList.MOST         50
--   BuyList.Add(item, kind, name, guildId, guildName, price, stack, at [, ends, seller, ordinal]) -> place, or false
--                        puts a listing on the list, newest first: the item and kind it is of, the item's name, the
--                        trader's guild id (as the game gives it) and name, the price of the whole stack, the stack,
--                        when it was put on (seconds), and where known its end (seconds), its seller's name and its
--                        ordinal among its alike (nil: 1). Alike listings put on are each an entry. A name is cut at
--                        120 bytes, a guild's at 60, a seller's at SELLER_MOST. Refused (false, nothing added): an
--                        item outside 0 to 728,999, a kind or a stack outside 0 to 8,099, a guild id or a price
--                        outside 0 to 5,904,899,999, a time outside 2026 to 2150, an ordinal outside 1 to 8,099; a
--                        refusal is written once a field in the log's `facts` area with its value
--   BuyList.Marked(item, kind, guildId, stack, price, ends, seller, rank) -> place or nothing
--                        THE one answer to "is this row's listing on the list", for every page that marks a row,
--                        the toggle and the Market's rows: the row's listing as the facts hold it (its end in
--                        seconds, its seller's number in facts/Sellers, 0 for none) and its rank among the listings
--                        standing alike to it in all of that (1 the first in the facts' order; nil: 1). The group's
--                        entries are those of its five values whose end and seller are the row's where the entry
--                        knows them. Rank r is held by the first entry (newest first) of ordinal r; the ranks no
--                        ordinal claims are held, lowest first, by the entries no rank seated (ordinal above the
--                        listings standing, or a rank claimed before), newest first. So a group shows as many marks as
--                        entries, never more than the listings standing, each where he put it while they all stand
--   BuyList.Off(item, kind, guildId, stack, price, ends, seller, rank) -> let go
--                        takes off the entry Marked gives for that row, the group settled first: each entry seated
--                        has its rank written as its ordinal, and those seated nowhere (more entries than listings
--                        standing) are let go (how many is returned), so that no other row of the group changes
--   BuyList.Hand(key)    the entry the Buy List's round has in hand (BuyList.Key; nil: none), which a purchase of
--                        its five values takes off (Bought)
--   BuyList.Bought(item, kind, guildId, stack, price, ends, seller) -> place or nothing
--                        the entry a purchase of that listing takes off (seller by name as the trader gave it; ends
--                        in seconds), of those of its five values, by rank (FIT), the newest first among equals: the
--                        entry in hand where it fits (its end within END_APART_H hours and its seller the same, where
--                        it keeps them); one whose seller is the purchase's and fits; the entry in hand that does not
--                        fit (the name or end the trader gives is not proven the one kept: the round bought it for
--                        that entry); one that keeps no seller and fits. One that knows its end before one that
--                        does not. Where none is of the five values, the entry in hand of its item, kind, guild
--                        and stack priced above the purchase (the round found its listing gone and bought a cheaper
--                        one for it: features/handoff's seek.cheaper)
--   BuyList.Remove(place)
--   BuyList.Count()
--   BuyList.Read(place) -> item, kind, guildId, price, stack, each, at       1 is the newest; each = price / stack.
--                        No garbage
--   BuyList.Ends(place) -> seconds or nothing     its end, where it was known as it was put on. No garbage
--   BuyList.SellerNumber(place) -> seller        its seller's number in facts/Sellers: 0 where not known, -1 where
--                        the facts never met the name. No garbage once the name was looked up
--   BuyList.Name(place), BuyList.Guild(place), BuyList.Seller(place)   the item's name, the guild's, the seller's
--                        (nothing where not known), as new texts (to be shown, or sought)
--   BuyList.Key(place) -> key; BuyList.Seek(key) -> place or nothing   an entry found again after the list changed
--   BuyList.OfItem(item, from) -> place          the first place at or after `from` that holds the item; nothing
--   BuyList.AtTrader(guildId, from) -> place     the same for a trader
-- Every change touches its item (Saved.Touch): "item touched" comes at the flush.
--
-- What is saved, at world.buyList: a list of texts, one an entry, the oldest first, of two forms read side by side.
-- The first, 1.0.15's, read in place and never rewritten at login (its end and seller not known, ordinal 1): item 3
-- digits, kind 2, guild id 5, price 5, stack 2, the minute it was put on 4 (Saved.Minutes), the guild name's length
-- 1, the guild's name, the item's name. The second, every entry put on now: the byte "!" (FORM2; no digit is it),
-- those 21 bytes of digits, the end 3 (Saved.Hours; 0 not known), the ordinal 2, the seller name's length 1 (0 not
-- known), the guild name's length 1, the guild's name, the seller's, the item's. A list of another shape is let go
-- as the tree opens (one log line).
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Digits = GM.Digits
local Saved = GM.Saved
local Listings = GM.Listings
local Sellers = GM.Sellers
local Traders = GM.Traders

local BuyList = {}

BuyList.MOST = 50

local sub, gsub, find, byte = string.sub, string.gsub, string.find, string.byte
local Get2, Get3, Get4, Get5, Get1, Put = Digits.Get2, Digits.Get3, Digits.Get4, Digits.Get5, Digits.Get1, Digits.Put

local HEAD = 22                -- the bytes of the first form before the guild's name
local FORM2 = 33               -- "!": the first byte of the second form, below every digit (35 to 126)
local HEAD2 = 29               -- the bytes of the second form before the guild's name
local NAME_MOST, GUILD_MOST = 120, 60
local SELLER_MOST = Digits.Most(1)   -- the most bytes of a seller's name its one-digit length can say
-- A listing's end is kept to the nearest hour, and a purchase's answer gives the seconds left: one listing may stand
-- an hour apart in the two (the reach of Listings.Seek).
local END_APART_H = 1

local list = nil
local hand = nil               -- the text of the entry the round has in hand (BuyList.Hand)
local buf = {}
local seat, taken = {}, {}     -- scratch of a group's seating: by place, the rank held (0 none); by rank, true
local sellerOf = {}            -- by an entry's text: its seller's number (0 not known, -1 never met by the facts)
local sellersMet = -1          -- Sellers.Count() as sellerOf was begun

Saved.Part("buyList", function()
  return true
end, function(w)
  local held = w.buyList
  local sound = type(held) == "table"
  for _, text in pairs(sound and held or {}) do
    sound = sound and type(text) == "string" and #text >= HEAD and #text < GM.Text.LONGEST
  end
  if held ~= nil and not sound then
    Log.Add("saved D01", "the Buy List had another shape and is let go")
  end
  w.buyList = sound and held or {}
  list = w.buyList
end)

local function Clean(text, most)
  text = type(text) == "string" and sub(text, 1, most) or ""
  if find(text, "|", 1, true) then
    text = gsub(text, "|", ",")
  end
  return text
end

-- The text of a place (1 the newest).
local function At(place)
  return list[#list - place + 1]
end

-- 1 for a text of the second form, 0 for the first: the offset of its digits.
local function Form(text)
  return byte(text, 1) == FORM2 and 1 or 0
end

-- Where a text's names begin, and the lengths of its guild's name and its seller's (0 for the first form).
local function Names(text)
  if Form(text) == 1 then
    return HEAD2 + 1, Get1(text, HEAD2), Get1(text, HEAD2 - 1)
  end
  return HEAD + 1, Get1(text, HEAD), 0
end

local function Hour(text)
  return Form(text) == 1 and Get3(text, HEAD + 1) or 0
end

local function Ordinal(text)
  return Form(text) == 1 and Get2(text, HEAD + 4) or 1
end

local function SellerText(text)
  local from, guild, seller = Names(text)
  return seller > 0 and sub(text, from + guild, from + guild - 1 + seller) or nil
end

-- The seller's number of an entry: 0 where it is not known, -1 where the facts never met the name.
local function SellerOf(text)
  if Form(text) == 0 or Get1(text, HEAD2 - 1) == 0 then
    return 0
  end
  local met = Sellers.Count()
  if met ~= sellersMet then
    for k in pairs(sellerOf) do
      sellerOf[k] = nil
    end
    sellersMet = met
  end
  local n = sellerOf[text]
  if not n then
    n = Sellers.Find(SellerText(text)) or -1
    sellerOf[text] = n
  end
  return n
end

local function Same(text, item, kind, guildId, stack, price)
  local o = Form(text)
  return Get3(text, 1 + o) == item and Get2(text, 4 + o) == kind and Get5(text, 6 + o) == guildId
    and Get2(text, 16 + o) == stack and Get5(text, 11 + o) == price
end

-- Whether an entry is of the group of listings alike in all of these (its end and seller where it knows them).
local function Of(text, item, kind, guildId, stack, price, hour, seller)
  if not Same(text, item, kind, guildId, stack, price) then
    return false
  end
  local h, s = Hour(text), SellerOf(text)
  return (h == 0 or h == hour) and (s == 0 or s == seller)
end

-- How many listings stand alike in all of these at the trader (the facts' Listings, as Figures counts them).
local function Standing(item, kind, trader, stack, price, hour, seller, now)
  local n = 0
  local sellers = Sellers.Open(trader)
  for i = 1, Listings.Open(item) do
    local k, t, s, p, ends, place = Listings.Read(i)
    if k == kind and t == trader and s == stack and p == price and Listings.Stands(ends, now) and Saved.Hours(ends) == hour
        and ((place > 0 and place <= sellers) and Sellers.At(place) or 0) == seller then
      n = n + 1
    end
  end
  return n
end

-- Seats the group's entries (seat[place]): each first on its own ordinal where that rank stands and is free, the
-- rest on the free ranks, lowest first, in the list's order; 0 for one seated nowhere. How many stand.
local function Seats(item, kind, guildId, stack, price, ends, seller)
  for k in pairs(seat) do
    seat[k] = nil
  end
  for k in pairs(taken) do
    taken[k] = nil
  end
  local trader = Traders.Number(guildId)
  if not trader or not ends then
    return 0
  end
  local hour = Saved.Hours(ends)
  seller = seller or 0
  -- (a row of a group the list holds nothing of is asked at every drawing of its name: it reads the list alone, and
  -- the item's listings are counted only for a group with an entry)
  local held = false
  for place = 1, #list do
    held = held or Of(At(place), item, kind, guildId, stack, price, hour, seller)
  end
  if not held then
    return 0
  end
  local alike = Standing(item, kind, trader, stack, price, hour, seller, Clock.Seconds())
  for place = 1, #list do
    local text = At(place)
    if Of(text, item, kind, guildId, stack, price, hour, seller) then
      local k = Ordinal(text)
      if k <= alike and not taken[k] then
        seat[place], taken[k] = k, true
      else
        seat[place] = 0
      end
    end
  end
  local free = 1
  for place = 1, #list do
    if seat[place] == 0 then
      while free <= alike and taken[free] do
        free = free + 1
      end
      if free <= alike then
        seat[place], taken[free] = free, true
      end
    end
  end
  return alike
end

function BuyList.Marked(item, kind, guildId, stack, price, ends, seller, rank)
  Seats(item, kind, guildId, stack, price, ends, seller)
  rank = rank or 1
  for place = 1, #list do
    if seat[place] == rank then
      return place
    end
  end
  return nil
end

function BuyList.Count()
  return #list
end

function BuyList.Read(place)
  local text = At(place)
  if not text then
    return nil
  end
  local o = Form(text)
  local price, stack = Get5(text, 11 + o), Get2(text, 16 + o)
  return Get3(text, 1 + o), Get2(text, 4 + o), Get5(text, 6 + o), price, stack, stack > 0 and price / stack or 0,
    Saved.OfMinutes(Get4(text, 18 + o))
end

function BuyList.Ends(place)
  local text = At(place)
  local hour = text and Hour(text) or 0
  return hour > 0 and Saved.OfHours(hour) or nil
end

function BuyList.SellerNumber(place)
  local text = At(place)
  return text and SellerOf(text) or 0
end

function BuyList.Guild(place)
  local text = At(place)
  if not text then
    return nil
  end
  local from, guild = Names(text)
  return sub(text, from, from + guild - 1)
end

function BuyList.Seller(place)
  local text = At(place)
  return text and SellerText(text) or nil
end

function BuyList.Name(place)
  local text = At(place)
  if not text then
    return nil
  end
  local from, guild, seller = Names(text)
  return sub(text, from + guild + seller)
end

function BuyList.Key(place)
  return At(place)
end

function BuyList.Seek(key)
  for place = 1, #list do
    if At(place) == key then
      return place
    end
  end
  return nil
end

function BuyList.OfItem(item, from)
  for place = from or 1, #list do
    local text = At(place)
    if Get3(text, 1 + Form(text)) == item then
      return place
    end
  end
  return nil
end

function BuyList.AtTrader(guildId, from)
  for place = from or 1, #list do
    local text = At(place)
    if Get5(text, 6 + Form(text)) == guildId then
      return place
    end
  end
  return nil
end

function BuyList.Hand(key)
  hand = key
end

-- The ranks of an entry alike in the five values to a purchase, highest first (0: it is not the one); an entry
-- that knows its end ranks one above its like that does not.
local FIT = { hand = 6, seller = 4, handAlike = 3, unnamed = 1, handDearer = 0.5 }

local function Fit(text, hour, seller)
  local h, s = Hour(text), SellerText(text)
  local fits = (h == 0 or math.abs(h - hour) <= END_APART_H) and (not s or s == seller)
  local known = h > 0 and 1 or 0
  if fits and text == hand then
    return FIT.hand
  elseif fits and s then
    return FIT.seller + known
  elseif text == hand then
    return FIT.handAlike
  end
  return fits and FIT.unnamed + known or 0
end

-- Whether the text is the entry in hand, of the item, kind, guild and stack, priced above the purchase.
local function Dearer(text, item, kind, guildId, stack, price)
  local kept = Get5(text, 11 + Form(text))
  return text == hand and kept > price and Same(text, item, kind, guildId, stack, kept)
end

function BuyList.Bought(item, kind, guildId, stack, price, ends, seller)
  local hour = ends and Saved.Hours(ends) or 0
  local best, most = nil, 0
  for place = 1, #list do
    local text = At(place)
    local rank = 0
    if Same(text, item, kind, guildId, stack, price) then
      rank = Fit(text, hour, seller)
    elseif Dearer(text, item, kind, guildId, stack, price) then
      rank = FIT.handDearer
    end
    if rank > most then
      best, most = place, rank
    end
  end
  return best
end

function BuyList.Remove(place)
  local index = #list - place + 1
  local text = list[index]
  if text then
    Saved.Touch(Get3(text, 1 + Form(text)))
    table.remove(list, index)
  end
end

-- The first field whose value has no place in a listing's text, and that value; nothing where every one fits.
local function Unfit(item, kind, guildId, price, stack, minutes, hour, ordinal)
  if not Digits.Fits(item, 3) then
    return "item", item
  elseif not Digits.Fits(kind, 2) then
    return "kind", kind
  elseif not Digits.Fits(guildId, 5) then
    return "guild id", guildId
  elseif not Digits.Fits(price, 5) then
    return "price", price
  elseif not Digits.Fits(stack, 2) then
    return "stack", stack
  elseif not Digits.Fits(minutes, 4) then
    return "minute", minutes
  elseif not Digits.Fits(hour, 3) then
    return "end", hour
  elseif not Digits.Fits(ordinal, 2) or ordinal < 1 then
    return "ordinal", ordinal
  end
  return nil
end

-- One entry's text of the second form.
local function Text(item, kind, guildId, price, stack, minutes, hour, ordinal, guild, seller, name)
  buf[1] = FORM2
  local n = Put(buf, 1, item, 3)
  n = Put(buf, n, kind, 2)
  n = Put(buf, n, guildId, 5)
  n = Put(buf, n, price, 5)
  n = Put(buf, n, stack, 2)
  n = Put(buf, n, minutes, 4)
  n = Put(buf, n, hour, 3)
  n = Put(buf, n, ordinal, 2)
  n = Put(buf, n, #seller, 1)
  n = Put(buf, n, #guild, 1)
  return Digits.Text(buf, 1, n) .. guild .. seller .. name
end

function BuyList.Add(item, kind, name, guildId, guildName, price, stack, at, ends, seller, ordinal)
  local minutes = Saved.Minutes(at)
  local hour = ends and Saved.Hours(ends) or 0
  ordinal = ordinal or 1
  local field, value = Unfit(item, kind, guildId, price, stack, minutes, hour, ordinal)
  if field then
    Log.Once("buy list " .. field, "facts A01", "the Buy List refused a listing: its %s %s has no place in the record", field,
      tostring(value))
    return false
  end
  list[#list + 1] = Text(item, kind, guildId, price, stack, minutes, hour, ordinal, Clean(guildName, GUILD_MOST),
    Clean(seller, SELLER_MOST), Clean(name, NAME_MOST))
  Saved.Touch(item)
  while #list > BuyList.MOST do
    Saved.Touch(Get3(list[1], 1 + Form(list[1])))
    table.remove(list, 1)
  end
  return 1
end

-- The entry at a place written again with another ordinal, in the second form, all else kept.
local function Reseat(place, ordinal)
  local index = #list - place + 1
  local text = list[index]
  local o = Form(text)
  local from, guild, seller = Names(text)
  list[index] = Text(Get3(text, 1 + o), Get2(text, 4 + o), Get5(text, 6 + o), Get5(text, 11 + o), Get2(text, 16 + o),
    Get4(text, 18 + o), Hour(text), ordinal, sub(text, from, from + guild - 1), SellerText(text) or "",
    sub(text, from + guild + seller))
end

function BuyList.Off(item, kind, guildId, stack, price, ends, seller, rank)
  Seats(item, kind, guildId, stack, price, ends, seller)
  rank = rank or 1
  local off, let = nil, 0
  for place = 1, #list do
    local held = seat[place]
    if held == rank then
      off = place
    elseif held == 0 then
      let = let + 1
    elseif held and held ~= Ordinal(At(place)) then
      Reseat(place, held)
    end
  end
  for place = #list, 1, -1 do       -- (the oldest first: a place taken off moves none of those still to go)
    if place == off or seat[place] == 0 then
      BuyList.Remove(place)
    end
  end
  return let
end

GM.BuyList = BuyList
