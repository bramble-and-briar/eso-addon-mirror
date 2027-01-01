-- BuyList: the Buy List of the megaserver: listings the player put aside to buy later, as many as he puts on. No
-- capture fills it: the Buy List's feature does, and reads it.
--
-- THE RULE of when an entry leaves the list: he bought its listing (Bought), he took it off (Off, Remove), or its
-- listing is proven gone; never because more were put on, nor because a read did not happen to show it. What proves it:
--   its end passed, or 30 days went by since it was put on where no end is kept (Over): a listing runs 30 days at most
--   the trader's own search of the item, read whole, does not show it (the round: features/buylist/BuyRound)
--   the trader was read whole since it was put on, and every listing it could be is another entry's (Off alone asks)
-- So the list grows with what he marks and shrinks with what stands.
--
-- An entry is one listing he put on: its item, kind, trader's guild id, stack and price of the stack, its end (the
-- hour, as facts/Listings keeps it) and its seller's name where they were known as it was put on, and its ordinal:
-- which of the listings alike in all of that it was put on from (1 the first in the facts' order). Listings alike in
-- everything the facts keep of them (a seller's batch put up in one go) cannot be told apart by anyone, the game
-- included: four of them put on are four entries, and the ordinal is what lets the row he pressed carry the mark.
--
--   BuyList.Add(item, kind, name, guildId, guildName, price, stack, at [, ends, seller, ordinal]) -> place, or false
--                        puts a listing on the list, newest first: the item and kind it is of, the item's name, the
--                        trader's guild id (as the game gives it) and name, the price of the whole stack, the stack,
--                        when it was put on (seconds), and where known its end (seconds), its seller's name and its
--                        ordinal among its alike (nil: 1). Alike listings put on are each an entry. A name is cut at
--                        120 bytes, a guild's at 60, a seller's at SELLER_MOST. Refused (false, nothing added): an
--                        item outside 0 to 728,999, a kind or a stack outside 0 to 8,099, a guild id or a price
--                        outside 0 to 5,904,899,999, a time outside 2026 to 2150, an ordinal outside 1 to 4,049; a
--                        refusal is written once a field in the log's `facts` area with its value
--   BuyList.Marked(item, kind, guildId, stack, price, ends, seller, rank) -> place or nothing
--                        THE one answer to "is this row's listing on the list", for every page that marks a row,
--                        the toggle and the Market's rows: the row's listing as the facts hold it (its end in
--                        seconds, its seller's number in facts/Sellers, 0 for none) and its rank among the listings
--                        standing alike to it in all of that (1 the first in the facts' order; nil: 1). The group's
--                        entries are those whose listing it is by Listings.Match (SAME), their end the row's own; and
--                        after them, on the ranks they leave free, those whose end is an hour off where no listing
--                        nearer to it stands: one listing's end may come back an hour apart (forgotten and read
--                        again), and an entry marks one row, never the listings of two ends. Rank r is held by the first entry (newest first) of ordinal r; the ranks no
--                        ordinal claims are held, lowest first, by the entries no rank seated (ordinal above the
--                        listings standing, or a rank claimed before), newest first. So a group shows as many marks as
--                        entries, never more than the listings standing, each where he put it while they all stand.
--                        An entry set aside (Off) marks the row of its rank at its very end, and no other
--   BuyList.Spare(place) -> true or false    whether every listing that could be the entry's is another entry's: of four
--                        alike on the list and one standing, three are spare. The entries of the same item, kind, trader,
--                        stack and price take one listing each of those that are the same (Listings.Match): first those
--                        of its very end, then those an hour off, then the entries that know no end or no seller. One
--                        with no other of those five values is never spare, and the item's listings are not walked
--   BuyList.Off(item, kind, guildId, stack, price, ends, seller, rank) -> let go
--                        takes off the entry Marked gives for that row, the group settled first: each entry seated
--                        has its rank written as its ordinal, so that no other row of the group changes. Those
--                        seated nowhere (more entries than listings standing, or come from an end an hour off) would
--                        take the rank let go and the row keep its mark: one whose listing is proven gone is let go
--                        (how many is returned); any other stays on the list, set aside: on the next rank past those
--                        standing, or on its own at its own end
--   BuyList.Over(place, now) -> true or false    whether the end of the entry's listing has passed (the rule above):
--                        the kept end and the half hour it is rounded by, or, with none kept, 30 days from when it was
--                        put on
--   BuyList.Move(from, into, raise)   an item was folded into another (Items.Fold): its entries are that one's, their kinds
--                        raised as its kinds were
--   BuyList.InHand() -> key      the entry in hand; nothing where none is
--   BuyList.Hand(key)    the entry the Buy List's round has in hand (BuyList.Key; nil: none), which a purchase of
--                        its five values takes off (Bought)
--   BuyList.Bought(item, kind, guildId, stack, price, ends, seller) -> place or nothing
--                        the entry a purchase of that listing takes off (seller by name as the trader gave it; ends
--                        in seconds), by Listings.Match and rank (FIT): the entry in
--                        hand where the purchase is its listing (SAME); another whose listing it is, one that keeps a
--                        seller; the entry in hand where the purchase is MOVED or ALIKE to it (the name or end the
--                        trader gives is not proven the one kept: the round bought it for that entry); one that
--                        keeps no seller and whose listing it is. One that knows its end before one that does not;
--                        of equals the nearest end, then the newest.
--                        Last the entry in hand where the purchase is CHEAPER (the round found its listing gone and
--                        bought that for it: features/handoff's seek.cheaper)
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
-- known), the guild name's length 1, the guild's name, the seller's, the item's. An ordinal
-- over 4,049 (ASIDE) is of an entry set aside: ASIDE and the one rank it may mark. A text that is no entry is let go
-- as the tree opens, and it alone (one log line).
local GM = GuildMarket
local Clock = GM.Clock
local Log = GM.Log
local Digits = GM.Digits
local Saved = GM.Saved
local Listings = GM.Listings
local Sellers = GM.Sellers
local Traders = GM.Traders

local BuyList = {}

local sub, gsub, find, byte = string.sub, string.gsub, string.find, string.byte
local Get2, Get3, Get4, Get5, Get1, Put = Digits.Get2, Digits.Get3, Digits.Get4, Digits.Get5, Digits.Get1, Digits.Put

local HEAD = 22                -- the bytes of the first form before the guild's name
local FORM2 = 33               -- "!": the first byte of the second form, below every digit (35 to 126)
local HEAD2 = 29               -- the bytes of the second form before the guild's name
local NAME_MOST, GUILD_MOST = 120, 60
local SELLER_MOST = Digits.Most(1)   -- the most bytes of a seller's name its one-digit length can say
local ASIDE = 4049             -- an ordinal over it: an entry set aside on the rank past it (a guild member lists 30 at most)
local RUN_S = 30 * 86400       -- a listing runs 30 days from when it was put up
local ROUNDED_S = 1800         -- an end is kept to the nearest hour: the listing may stand half an hour longer
local MINUTE_S = 60            -- when an entry was put on is kept to the minute begun

local list = nil
local hand = nil               -- the text of the entry the round has in hand (BuyList.Hand)
local buf = {}
local seat, taken = {}, {}     -- of the group last seated: by place, the rank held (0 none); by rank, true
local changes = 0              -- rises as the list changes in any way
local places = { item = nil, at = -1, n = 0 }    -- the places of the item last asked for, newest first, as of `at` (changes)
local stands = {}              -- of the five values last asked of (Spare): by place, whether a listing is that entry's
local fit = { at = -1, n = 0, hour = {}, seller = {}, given = {} }   -- and the listings standing there, what they were read on
local seated = { at = -1 }     -- the group last seated, and what it was seated on: a page asks its rows one after another
local sellerOf = {}            -- by an entry's text: its seller's number (0 not known, -1 never met by the facts)
local sellersMet = -1          -- Sellers.Count() as sellerOf was begun

-- Whether a saved text is an entry, of either form.
local function IsEntry(text)
  return type(text) == "string" and #text >= (byte(text, 1) == FORM2 and HEAD2 or HEAD) and #text < GM.Text.LONGEST
end

Saved.Part("buyList", function()
  return true
end, function(w)
  local held = type(w.buyList) == "table" and w.buyList or {}
  local places, others = {}, w.buyList ~= nil and held ~= w.buyList and 1 or 0
  for k, text in pairs(held) do
    if type(k) == "number" and IsEntry(text) then
      places[#places + 1] = k
    else
      others = others + 1
    end
  end
  if others > 0 or #places ~= #held then
    table.sort(places)
    for i = 1, #places do
      places[i] = held[places[i]]
    end
    Log.Add("saved D01", "the Buy List: %s of what was saved is no entry and is let go; it holds %s", others, #places)
    held = places
  end
  w.buyList = held
  list, changes = held, changes + 1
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

-- A listing held against an entry's own (Listings.Match): `who` the entry's seller, as `seller` names the listing's,
-- nil where the entry keeps none; an end it does not know is not asked for.
local function Against(text, who, item, kind, guildId, stack, price, hour, seller)
  local o, its = Form(text), Hour(text)
  return Listings.Match(Get3(text, 1 + o), Get2(text, 4 + o), Get5(text, 6 + o), Get2(text, 16 + o), Get5(text, 11 + o),
    its > 0 and its or nil, who, item, kind, guildId, stack, price, hour, seller)
end

-- The seller's number of a listing of the trader `sellers` were opened of (Sellers.Open), by its place there; 0: none.
local function Number(place, sellers)
  return place > 0 and place <= sellers and Sellers.At(place) or 0
end

-- How many listings stand equal to the row's in all of these at the trader (the facts' Listings, as Figures counts
-- them): the ranks a view counts are among those of the very hour.
local function Standing(item, kind, trader, stack, price, hour, seller, now)
  local n, sellers = 0, Sellers.Open(trader)
  for i = 1, Listings.Open(item) do
    local k, t, s, p, ends, place = Listings.Read(i)
    if Listings.Stands(ends, now) then
      local grade, apart = Listings.Match(item, kind, trader, stack, price, hour, seller,
        item, k, t, s, p, Saved.Hours(ends), Number(place, sellers))
      if grade == Listings.SAME and apart == 0 then
        n = n + 1
      end
    end
  end
  return n
end

-- The hour and seller of the one standing listing an entry is of: the nearest end of those that are the same
-- (Listings.Match), so an entry whose listing came back an hour off is of one group and marks no second row. And how
-- many of those stand.
local function Nearest(text, who, item, kind, guildId, trader, stack, price, now)
  local best, bestGrade, bestApart, by, n = nil, nil, 0, 0, 0
  local sellers = Sellers.Open(trader)
  for i = 1, Listings.Open(item) do
    local k, t, s, p, ends, place = Listings.Read(i)
    if t == trader and Listings.Stands(ends, now) then
      local seller = Number(place, sellers)
      local grade, apart = Against(text, who, item, k, guildId, s, p, Saved.Hours(ends), seller)
      n = n + (grade >= Listings.SAME and 1 or 0)
      if grade >= Listings.SAME and Listings.Better(grade, apart, bestGrade, bestApart) then
        best, bestGrade, bestApart, by = Saved.Hours(ends), grade, apart, seller
      end
    end
  end
  return best, by, n
end

-- What an entry is to the group of a row: its own (0: its end is the row's, or it knows none), come to it (COME: the
-- group's listings are an hour from its end and the nearest that stand; never one set aside), or none of it (nil).
local COME = -1
local near = { hour = nil, who = nil, at = nil, by = 0 }   -- the last Nearest of this seating (Seats): a batch's entries share it
local OFF = -2                 -- (an entry Off takes off the list)
local LOOSE = -3               -- one of its own that keeps no end or no seller: it may be another group's, and is seated after those that do

local function Of(text, item, kind, guildId, trader, stack, price, hour, seller, now)
  local who = SellerOf(text)
  who = who ~= 0 and who or nil
  local grade, apart = Against(text, who, item, kind, guildId, stack, price, hour, seller)
  if grade < Listings.SAME then
    return nil
  elseif apart == 0 then
    return who and Hour(text) > 0 and 0 or LOOSE
  elseif Ordinal(text) > ASIDE then
    return nil
  end
  if near.hour ~= Hour(text) or near.who ~= who then
    near.hour, near.who = Hour(text), who
    near.at, near.by = Nearest(text, who, item, kind, guildId, trader, stack, price, now)
  end
  return near.at == hour and near.by == seller and COME or nil
end

-- The places that hold the item, newest first (places[1] to places[n]): one walk of the list for each item, until the
-- list changes.
local function Places(item)
  if places.item ~= item or places.at ~= changes then
    local n = 0
    for place = 1, #list do
      local text = At(place)
      if Get3(text, 1 + Form(text)) == item then
        n = n + 1
        places[n] = place
      end
    end
    places.item, places.at, places.n = item, changes, n
  end
  return places.n
end

-- Seats the entries that wait under `mark`: each first on its own ordinal where that rank stands and is free, the
-- rest (but those set aside) on the free ranks, lowest first, in the list's order.
local function Settle(mark, alike)
  for i = 1, places.n do
    local place = places[i]
    local k = seat[place] == mark and Ordinal(At(place))
    k = k and k > ASIDE and k - ASIDE or k
    if k and k <= alike and not taken[k] then
      seat[place], taken[k] = k, true
    end
  end
  local free = 1
  for i = 1, places.n do
    local place = places[i]
    if seat[place] == mark and Ordinal(At(place)) <= ASIDE then
      while free <= alike and taken[free] do
        free = free + 1
      end
      if free <= alike then
        seat[place], taken[free] = free, true
      end
    end
  end
end

-- Whether the group last seated is this one, on the facts, the list and the minute of now. Else it is noted as the one.
local function Same(item, kind, guildId, stack, price, hour, seller, minute)
  local g, version, sellers = seated, Listings.Version(item), Sellers.Count()
  if g.at == changes and g.item == item and g.kind == kind and g.guildId == guildId and g.stack == stack and g.price == price
      and g.hour == hour and g.seller == seller and g.minute == minute and g.version == version and g.sellers == sellers then
    return true
  end
  g.at, g.item, g.kind, g.guildId, g.stack, g.price = changes, item, kind, guildId, stack, price
  g.hour, g.seller, g.minute, g.version, g.sellers, g.alike = hour, seller, minute, version, sellers, 0
  return false
end

-- Seats the group's entries (seat[place]): its own first, then those come to it from an end an hour off; 0 or LOOSE for
-- one of its own seated nowhere, COME for one that came and found no rank free, nothing for one not of the group. How many stand.
local function Seats(item, kind, guildId, stack, price, ends, seller)
  local trader = Traders.Number(guildId)
  local now = Clock.Seconds()
  local hour = trader and ends and Saved.Hours(ends) or -1
  seller = seller or 0
  if Same(item, kind, guildId, stack, price, hour, seller, Saved.Minutes(now)) then
    return seated.alike
  end
  for k in pairs(seat) do
    seat[k] = nil
  end
  for k in pairs(taken) do
    taken[k] = nil
  end
  if hour < 0 then
    return 0
  end
  near.hour = nil
  -- (a row of a group the list holds nothing of is asked at every drawing of its name: it reads the list alone, and
  -- the item's listings are walked only for a group with an entry)
  local held = false
  for i = 1, Places(item) do
    local place = places[i]
    seat[place] = Of(At(place), item, kind, guildId, trader, stack, price, hour, seller, now)
    held = held or seat[place] ~= nil
  end
  if not held then
    return 0
  end
  local alike = Standing(item, kind, trader, stack, price, hour, seller, now)
  Settle(0, alike)
  Settle(LOOSE, alike)
  Settle(COME, alike)
  seated.alike = alike
  return alike
end

function BuyList.Marked(item, kind, guildId, stack, price, ends, seller, rank)
  Seats(item, kind, guildId, stack, price, ends, seller)
  rank = rank or 1
  for i = 1, Places(item) do
    if seat[places[i]] == rank then
      return places[i]
    end
  end
  return nil
end

-- Gives each entry of the item that waits (stands[place] false) and is of these five values a listing of its own among
-- `fit`'s, the nearest end of those that are the same (Listings.Match), at most `most` hours apart; those that know no end
-- or no seller only where `loose`.
local function Give(item, kind, guildId, stack, price, loose, most)
  for i = 1, places.n do
    local place = places[i]
    local text = At(place)
    local who = SellerOf(text)
    if stands[place] == false and loose == (who == 0 or Hour(text) == 0) then
      local best, bestGrade, bestApart = nil, nil, 0
      for k = 1, fit.n do
        if not fit.given[k] then
          local grade, apart = Against(text, who ~= 0 and who or nil, item, kind, guildId, stack, price, fit.hour[k], fit.seller[k])
          if grade >= Listings.SAME and apart <= most and Listings.Better(grade, apart, bestGrade, bestApart) then
            best, bestGrade, bestApart = k, grade, apart
            if apart == 0 then
              break                    -- (none is nearer)
            end
          end
        end
      end
      if best then
        fit.given[best], stands[place] = true, true
      end
    end
  end
end

-- Whether fit holds these five values on the facts, the list and the minute of now. Else it is noted as theirs.
local function Fitted(item, kind, guildId, stack, price, minute)
  local f, version, sellers = fit, Listings.Version(item), Sellers.Count()
  if f.at == changes and f.item == item and f.kind == kind and f.guildId == guildId and f.stack == stack and f.price == price
      and f.minute == minute and f.version == version and f.sellers == sellers then
    return true
  end
  f.at, f.item, f.kind, f.guildId, f.stack, f.price = changes, item, kind, guildId, stack, price
  f.minute, f.version, f.sellers, f.n = minute, version, sellers, 0
  return false
end

function BuyList.Spare(place)
  local text = At(place)
  if Places(Get3(text, 1 + Form(text))) == 1 then
    return false                     -- (the one entry of its item: most are)
  end
  local item, kind, guildId, price, stack = BuyList.Read(place)
  local trader, now = Traders.Number(guildId), Clock.Seconds()
  if not trader then
    return false
  elseif Fitted(item, kind, guildId, stack, price, Saved.Minutes(now)) then
    return stands[place] == false
  end
  for k in pairs(stands) do
    stands[k] = nil
  end
  local alike = 0
  for i = 1, Places(item) do
    local _, k, g, p, s = BuyList.Read(places[i])
    if k == kind and g == guildId and p == price and s == stack then
      alike = alike + 1
      stands[places[i]] = false
    end
  end
  if alike == 1 then
    stands[place] = nil
    return false
  end
  local sellers = Sellers.Open(trader)
  for i = 1, Listings.Open(item) do
    local k, t, s, p, ends, by = Listings.Read(i)
    if k == kind and t == trader and s == stack and p == price and Listings.Stands(ends, now) then
      fit.n = fit.n + 1
      fit.hour[fit.n], fit.seller[fit.n], fit.given[fit.n] = Saved.Hours(ends), Number(by, sellers), false
    end
  end
  Give(item, kind, guildId, stack, price, false, 0)
  Give(item, kind, guildId, stack, price, false, math.huge)
  Give(item, kind, guildId, stack, price, true, math.huge)
  return stands[place] == false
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

function BuyList.Move(from, into, raise)
  for index = 1, list and #list or 0 do
    local text = list[index]
    local o = Form(text)
    if Get3(text, 1 + o) == from then
      Put(buf, Put(buf, 0, into, 3), Get2(text, 4 + o) + raise, 2)
      list[index] = sub(text, 1, o) .. Digits.Text(buf, 1, 5) .. sub(text, 6 + o)
      changes = changes + 1
      hand = hand == text and list[index] or hand
    end
  end
end

function BuyList.Hand(key)
  hand = key
end

function BuyList.InHand()
  return hand
end

-- The ranks of an entry for a purchase, highest first (0: it is not the one); an entry that knows its end ranks one
-- above its like that does not.
local FIT = { hand = 6, seller = 4, handAlike = 3, unnamed = 1, handDearer = 0.5 }

-- An entry's rank by the grade of the listing bought against it. The entry in hand is taken off for less than the
-- same listing, since the round bought for it.
local function Rank(text, grade)
  if grade >= Listings.SAME then
    return text == hand and FIT.hand or (SellerText(text) and FIT.seller or FIT.unnamed) + (Hour(text) > 0 and 1 or 0)
  elseif text ~= hand or grade == 0 then
    return 0
  end
  return grade >= Listings.ALIKE and FIT.handAlike or FIT.handDearer
end

function BuyList.Bought(item, kind, guildId, stack, price, ends, seller)
  local hour = ends and Saved.Hours(ends) or 0
  local best, most, least = nil, 0, 0
  for place = 1, #list do
    local text = At(place)
    local grade, apart = Against(text, SellerText(text), item, kind, guildId, stack, price, hour, seller)
    local rank = Rank(text, grade)
    if rank > most or (best and rank == most and apart < least) then
      best, most, least = place, rank, apart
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
    changes = changes + 1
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
  elseif not Digits.Fits(ordinal, 2) or ordinal < 1 or ordinal > ASIDE then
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
  changes = changes + 1
  Saved.Touch(item)
  return 1
end

function BuyList.Over(place, now)
  local ends = BuyList.Ends(place)
  if ends then
    return not Listings.Stands(ends + ROUNDED_S, now)
  end
  local at = select(7, BuyList.Read(place))
  return not Listings.Stands(at + MINUTE_S + RUN_S, now)
end

-- The entry at a place written again with another ordinal, in the second form, all else kept.
local function Reseat(place, ordinal)
  local index = #list - place + 1
  local text = list[index]
  local o = Form(text)
  local from, guild, seller = Names(text)
  changes = changes + 1
  list[index] = Text(Get3(text, 1 + o), Get2(text, 4 + o), Get5(text, 6 + o), Get5(text, 11 + o), Get2(text, 16 + o),
    Get4(text, 18 + o), Hour(text), ordinal, sub(text, from, from + guild - 1), SellerText(text) or "",
    sub(text, from + guild + seller))
end

-- Whether the listing of an entry a group of `alike` listings seated nowhere is proven gone: the trader was read whole
-- since it was put on, and the listings it could be are that group's alone, each another entry's.
local function ProvenGone(place, item, trader, alike)
  local text = At(place)
  local _, kind, guildId, price, stack, _, at = BuyList.Read(place)
  if Traders.Info(trader) < at + MINUTE_S then
    return false
  end
  for rank = 1, alike do
    if not taken[rank] then       -- (a listing no entry holds, where entries were set aside: it may be this one's)
      return false
    end
  end
  local who = SellerOf(text)
  local _, _, n = Nearest(text, who ~= 0 and who or nil, item, kind, guildId, trader, stack, price, Clock.Seconds())
  return n <= alike
end

function BuyList.Off(item, kind, guildId, stack, price, ends, seller, rank)
  local alike = Seats(item, kind, guildId, stack, price, ends, seller)
  local trader = Traders.Number(guildId)
  rank = rank or 1
  local let, past = 0, alike
  for place = 1, #list do
    local held = seat[place]
    if held == rank then
      seat[place] = OFF
    elseif (held == 0 or held == LOOSE or held == COME) and ProvenGone(place, item, trader, alike) then
      seat[place], let = OFF, let + 1
    elseif held == 0 or held == LOOSE then
      past = past + 1
      Reseat(place, ASIDE + past)
    elseif held == COME then
      Reseat(place, ASIDE + Ordinal(At(place)))
    elseif held and held ~= Ordinal(At(place)) then
      Reseat(place, held)
    end
  end
  for place = #list, 1, -1 do       -- (the oldest first: a place taken off moves none of those still to go)
    if seat[place] == OFF then
      BuyList.Remove(place)
    end
  end
  return let
end

GM.BuyList = BuyList
