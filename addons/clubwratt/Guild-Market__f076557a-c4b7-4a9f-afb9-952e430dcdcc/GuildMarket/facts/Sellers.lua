-- Sellers: the sellers' names, each once for the world, and each trader's sellers by place.
--
-- A listing names its seller by a place of two digits among its trader's sellers; the trader's list holds each
-- seller's number, and the name is kept once however many traders the seller lists at.
--
--   Sellers.Number(name) -> seller  the name's number, added where it is new; 0 for no name
--   Sellers.Find(name) -> seller    the name's number, or nothing where it was never met; writes nothing
--   Sellers.Name(seller)            the name, as a new text
--   Sellers.Count()                 how many names
--   Sellers.Open(trader) -> n       how many sellers the trader has; the cursor is the module's, good for this step
--   Sellers.At(i) -> seller         the seller at place i
--   Sellers.Of(trader, place) -> seller   the seller at a place among the trader's sellers, as a listing names it;
--                                   0 for none (place 0, or a place the trader does not have)
--   Sellers.Append(trader, seller)  gives the seller the trader's next place: the caller, who has read the
--                                   trader's sellers, counts the places and keeps under 8,099
--   Sellers.Drop(trader)            a trader no longer read loses its sellers' places (the names stay)
--   Sellers.Store()                 the Runs store, for the tests' merges (upkeep takes it from Saved.Stores)
--
-- What is saved in the world:
--   sellers        `TextBlocks`: the names; a seller's number is its place there
--   sellerIndex    `KeyIndex` of 3-digit numbers: from the digest of a name's bytes to the seller's number
--   traderSellers  a `Runs` store by trader of 3-byte records, the seller's number; the place is the record's
--                  position in the run
local GM = GuildMarket
local Digits = GM.Digits
local Runs = GM.Runs
local TextBlocks = GM.TextBlocks
local KeyIndex = GM.KeyIndex
local Saved = GM.Saved

local Sellers = {}

local NAME_MOST = 120
-- A lookup walks the headers of one block to its key, and an index's runs are a record or two long: a block of
-- 1,700 bytes holds about 190 of them. Short blocks make the walk short. Measured on the owner world, this Mac,
-- 2026-12-09: Items.Find of a link took 22 microseconds at 1,700 bytes, 12 at 425 and 11 at 255, and the saved
-- tree grew by 31 KB at 425 and 56 KB at 255.
local SHORT = { block = 425 }

local names, index, places = nil, nil, nil

Saved.Part("sellers", function(world)
  return (world.sellers == nil or TextBlocks.Valid(world.sellers))
    and (world.sellerIndex == nil or Runs.Valid(world.sellerIndex))
    and (world.traderSellers == nil or Runs.Valid(world.traderSellers))
end, function(world)
  names = TextBlocks.Attach(world, "sellers")
  index = KeyIndex.Attach(world, "sellerIndex", 3, SHORT)
  places = Runs.Attach(world, "traderSellers", 3)
  Saved.Store("sellerIndex", index.runs)
  Saved.Store("traderSellers", places)
end, function()
  KeyIndex.Flush(index)
  Runs.Flush(places)
end)

function Sellers.Store()
  return places
end

function Sellers.Count()
  return TextBlocks.Count(names)
end

function Sellers.Find(name)
  for i = 1, KeyIndex.Seek(index, KeyIndex.OfText(name, 1)) do
    local seller = KeyIndex.Number(index, i)
    if TextBlocks.Is(names, seller, name) then
      return seller
    end
  end
  return nil
end

function Sellers.Number(name)
  if type(name) ~= "string" or name == "" then
    return 0
  end
  if #name > NAME_MOST then
    name = string.sub(name, 1, NAME_MOST)
  end
  if string.find(name, "|", 1, true) then
    name = string.gsub(name, "|", ",")
  end
  local seller = Sellers.Find(name)
  if seller then
    return seller
  end
  if TextBlocks.Count(names) >= Digits.Most(3) then
    return 0
  end
  seller = TextBlocks.Add(names, name)
  KeyIndex.Add(index, KeyIndex.OfText(name, 1), seller)
  return seller
end

function Sellers.Name(seller)
  return TextBlocks.Text(names, seller)
end

function Sellers.Open(trader)
  return Runs.Open(places, trader)
end

function Sellers.At(i)
  local text, at = Runs.At(places, i)
  return Digits.Get3(text, at)
end

function Sellers.Of(trader, place)
  if place > 0 and place <= Runs.Open(places, trader) then
    return Sellers.At(place)
  end
  return 0
end

function Sellers.Append(trader, seller)
  Digits.Put(places.rec, 0, seller, 3)
  Runs.Add(places, trader)
end

function Sellers.Drop(trader)
  for place = 1, Runs.Open(places, trader) do
    Runs.Remove(places, place)
  end
end

GM.Sellers = Sellers
