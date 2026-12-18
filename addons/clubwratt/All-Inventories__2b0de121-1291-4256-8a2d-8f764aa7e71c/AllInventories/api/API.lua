-- API: the one way in for the tooltip, the screen and other add-ons (design section 9). Numbers are returned
-- directly, places come through a stateless iterator and listings into the caller's own table, so a call costs the
-- caller nothing; nothing hands out a stored table. An item handle and a place handle are valid for the session.
--
--   AllInventories.API                      raised when a signature changes, or a function is added (2: TabUp and
--                                           StepAside, the screen's own, src/ui/Screen.lua's head, for an add-on
--                                           whose screen sits over the tab)
--   AllInventories.KIND.<NAME>              the kinds of place, by name: BAG, WORN, BANK, STORAGE, VAULT, CHARACTER,
--                                           HOUSE, LISTED, and CRAFT_BAG (answered live, no place): PlaceInfo's kind,
--                                           CountByKind's; a screen's source filter is a set of these
--   AllInventories.FLAG.<NAME>              ItemClass's flags, by name, values that add: ID_ONLY, BOUND, STOLEN, LONG,
--                                           BRACKETS; flag f is set where math.floor(flags / f) % 2 == 1
-- Before the session is attached (the first EVENT_PLAYER_ACTIVATED) every call answers as for an account that holds
-- nothing: nil, 0, an iterator that ends at once, Ready() false.
--   AllInventories.UseGame(adapter)         the game's functions this interface asks: adapter.CraftBagCount(itemId)
--                                           (GetSlotStackSize(BAG_VIRTUAL, itemId)) and adapter.ItemLinkName(link)
--                                           (GetItemLinkName); set by the game adapter, or by a test
--   AllInventories.Ready()                  false until the arrival pass has ended
--   AllInventories.Generation()             a number that rises with every change
--   AllInventories.Find(itemLink)           item handle, or nil when held nowhere but perhaps the Craft Bag;
--                                           makes nothing and asks the game nothing
--   AllInventories.FindById(itemId)         first item handle of that id
--   AllInventories.Total(item)              copies held, the Craft Bag aside; 0 for an item since emptied
--   AllInventories.CountByKind(item, kind)  copies in places of that kind (KIND); the Craft Bag asks the game
--   AllInventories.CraftBag(itemId)         the game's live count
--   for place, count in AllInventories.Places(item) do ... end
--   AllInventories.PlaceInfo(place)         kind, ownerId (character, house, guild or bag id), worn (true for a
--                                           character's worn gear, the played one's or another's)
--   AllInventories.NextPlace(place) -> place | nil   the walk of the places: nil gives the first, nil follows the
--                                           last; a place's contents are found by kind through the items' places
--   AllInventories.NumItems(); AllInventories.ItemAt(i)   every item numbered this session; ItemAt may give an
--                                           item whose total is 0 (emptied everywhere since)
--   AllInventories.ItemLink(item)           the game's link as captured, or rebuilt exactly when compact
--   AllInventories.ItemName(item)           the game's name for it (asked each call: keeping it is the caller's)
--   AllInventories.ItemClass(item)          item id, item type, equip type, flags (FLAG)
--   AllInventories.Listings(guildId, into)  into[5k-4 .. 5k] = item, count, price, expires, seen for listing k;
--                                           returns n, the number of listings: the first 5n entries are theirs
--   AllInventories.Currency(characterId, currencyType)
--   AllInventories.RegisterForChange(name, fn)   fn() at most once a frame, after a frame with a change
local AI = AllInventories
local Store, Items, Postings, Record, Kinds, Jobs = AI.Store, AI.Items, AI.Postings, AI.Record, AI.Kinds, AI.Jobs

AI.API = 2

AI.KIND = { BAG = Kinds.BAG, WORN = Kinds.WORN, BANK = Kinds.BANK, STORAGE = Kinds.STORAGE, VAULT = Kinds.VAULT,
  CHARACTER = Kinds.CHARACTER, HOUSE = Kinds.HOUSE, LISTED = Kinds.LISTED, CRAFT_BAG = Kinds.CRAFT_BAG }
AI.FLAG = { ID_ONLY = Record.ID_ONLY, BOUND = Record.BOUND, STOLEN = Record.STOLEN, LONG = Record.LONG,
  BRACKETS = Record.BRACKETS }

local game = nil

function AI.UseGame(adapter)
  game = adapter
end

AI.Ready = Store.Ready
AI.Generation = Store.Generation
AI.Find = Items.Find
AI.FindById = Items.FindById
AI.Total = Postings.Total
AI.NumItems = Items.Count
AI.ItemLink = Items.Link
AI.NextPlace = Store.NextPlace
AI.Currency = Store.Currency

function AI.PlaceInfo(place)
  local kind, owner = Store.Info(place)
  return kind, owner, Store.SavedKind(place) == Kinds.WORN
end

function AI.ItemAt(i)
  return i
end

function AI.CraftBag(itemId)
  return game.CraftBagCount(itemId)
end

function AI.CountByKind(item, kind)
  if kind == Kinds.CRAFT_BAG then
    return game.CraftBagCount(Record.Field(Items.A(item), Record.ID))
  end
  local k, sum = Postings.Head(item), 0
  while k ~= 0 do
    if Store.Info(Postings.Place(k)) == kind then
      sum = sum + Postings.Count(k)
    end
    k = Postings.After(k)
  end
  return sum
end

-- The posting after the one at `prev` (the first when prev is nil): its place and count.
local function NextPlace(item, prev)
  local k = Postings.Head(item)
  if prev then
    while k ~= 0 and Postings.Place(k) ~= prev do
      k = Postings.After(k)
    end
    if k ~= 0 then
      k = Postings.After(k)
    end
  end
  if k ~= 0 then
    return Postings.Place(k), Postings.Count(k)
  end
end

function AI.Places(item)
  return NextPlace, item, nil
end

function AI.ItemName(item)
  return game.ItemLinkName(Items.Link(item))
end

function AI.ItemClass(item)
  local a, b = Items.A(item), Items.B(item)
  return Record.Field(a, Record.ID), Record.Field(b, Record.ITEM_TYPE), Record.Field(b, Record.EQUIP_TYPE),
    Record.Field(b, Record.FLAGS)
end

function AI.Listings(guildId, into)
  local p = Store.Place(Kinds.LISTED, guildId)
  local n = p and Store.NumListings(p) or 0
  for k = 1, n do
    local at = 5 * k - 4
    into[at] = Store.ListingItem(p, k)
    into[at + 1], into[at + 2], into[at + 3], into[at + 4] = Store.Listing(p, k)
  end
  return n
end

local listeners, names, notified = {}, {}, -1

function AI.RegisterForChange(name, fn)
  for i = 1, #names do
    if names[i] == name then
      listeners[i] = fn
      return
    end
  end
  names[#names + 1], listeners[#listeners + 1] = name, fn
end

Jobs.AfterFrame(function()
  local now = Store.Generation()
  if now == notified then
    return
  end
  notified = now
  for i = 1, #listeners do
    local ok, err = pcall(listeners[i])
    if not ok and AI.Log then
      AI.Log("change listener %s threw %s", names[i], tostring(err))
    end
  end
end)
