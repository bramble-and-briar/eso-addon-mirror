-- BuyList: the Buy List of the megaserver: listings the player put aside to buy later, at most 50, the oldest let
-- go past that. No capture fills it: the Buy List's feature does, and reads it.
--
--   BuyList.MOST         50
--   BuyList.Add(item, kind, name, guildId, guildName, price, stack, at) -> place, or false
--                        puts a listing on the list, newest first: the item and kind it is of, the item's name, the
--                        trader's guild id (as the game gives it) and name, the price of the whole stack, the stack
--                        and when it was put on (seconds). The same listing (item, kind, guild, stack and price) is
--                        on the list once: its place is returned and nothing added. A name is cut at 120 bytes, a
--                        guild's at 60. Refused (false, nothing added): an item outside 0 to 728,999, a kind or a
--                        stack outside 0 to 8,099, a guild id or a price outside 0 to 5,904,899,999, a time outside
--                        2026 to 2150; a refusal is written once a field in the log's `facts` area with its value
--   BuyList.Remove(place)
--   BuyList.Count()
--   BuyList.Read(place) -> item, kind, guildId, price, stack, each, at       1 is the newest; each = price / stack.
--                        No garbage
--   BuyList.Name(place), BuyList.Guild(place)   the item's name and the guild's, as new texts (to be shown)
--   BuyList.Find(item, kind, guildId, stack, price) -> place or nothing
--   BuyList.OfItem(item, from) -> place          the first place at or after `from` that holds the item; nothing
--   BuyList.AtTrader(guildId, from) -> place     the same for a trader
-- Every change touches its item (Saved.Touch): "item touched" comes at the flush.
--
-- What is saved, at world.buyList: a list of texts, one a listing, the oldest first: item 3 digits, kind 2, guild id
-- 5, price 5, stack 2, the minute it was put on 4 (Saved.Minutes), the guild name's length 1, the guild's name, the
-- item's name. A list of another shape is let go as the tree opens (one log line).
local GM = GuildMarket
local Log = GM.Log
local Digits = GM.Digits
local Saved = GM.Saved

local BuyList = {}

BuyList.MOST = 50

local sub, gsub, find = string.sub, string.gsub, string.find
local Get2, Get3, Get4, Get5, Get1, Put = Digits.Get2, Digits.Get3, Digits.Get4, Digits.Get5, Digits.Get1, Digits.Put

local HEAD = 22                -- the bytes before the guild's name
local NAME_MOST, GUILD_MOST = 120, 60

local list = nil
local buf = {}

Saved.Part("buyList", function()
  return true
end, function(w)
  local held = w.buyList
  local sound = type(held) == "table"
  for _, text in pairs(sound and held or {}) do
    sound = sound and type(text) == "string" and #text >= HEAD and #text < Digits.LONGEST
  end
  if held ~= nil and not sound then
    Log.Add("saved", "the Buy List had another shape and is let go")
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

function BuyList.Count()
  return #list
end

function BuyList.Read(place)
  local text = At(place)
  if not text then
    return nil
  end
  local price, stack = Get5(text, 11), Get2(text, 16)
  return Get3(text, 1), Get2(text, 4), Get5(text, 6), price, stack, stack > 0 and price / stack or 0,
    Saved.OfMinutes(Get4(text, 18))
end

function BuyList.Guild(place)
  local text = At(place)
  return text and sub(text, HEAD + 1, HEAD + Get1(text, HEAD)) or nil
end

function BuyList.Name(place)
  local text = At(place)
  return text and sub(text, HEAD + 1 + Get1(text, HEAD)) or nil
end

function BuyList.Find(item, kind, guildId, stack, price)
  for place = 1, #list do
    local text = At(place)
    if Get3(text, 1) == item and Get2(text, 4) == kind and Get5(text, 6) == guildId and Get2(text, 16) == stack
        and Get5(text, 11) == price then
      return place
    end
  end
  return nil
end

function BuyList.OfItem(item, from)
  for place = from or 1, #list do
    if Get3(At(place), 1) == item then
      return place
    end
  end
  return nil
end

function BuyList.AtTrader(guildId, from)
  for place = from or 1, #list do
    if Get5(At(place), 6) == guildId then
      return place
    end
  end
  return nil
end

function BuyList.Remove(place)
  local index = #list - place + 1
  local text = list[index]
  if text then
    Saved.Touch(Get3(text, 1))
    table.remove(list, index)
  end
end

-- The first field whose value has no place in a listing's text, and that value; nothing where every one fits.
local function Unfit(item, kind, guildId, price, stack, minutes)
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
  end
  return nil
end

function BuyList.Add(item, kind, name, guildId, guildName, price, stack, at)
  local minutes = Saved.Minutes(at)
  local field, value = Unfit(item, kind, guildId, price, stack, minutes)
  if field then
    Log.Once("buy list " .. field, "facts", "the Buy List refused a listing: its %s %s has no place in the record", field,
      tostring(value))
    return false
  end
  local held = BuyList.Find(item, kind, guildId, stack, price)
  if held then
    return held
  end
  local guild = Clean(guildName, GUILD_MOST)
  local n = Put(buf, 0, item, 3)
  n = Put(buf, n, kind, 2)
  n = Put(buf, n, guildId, 5)
  n = Put(buf, n, price, 5)
  n = Put(buf, n, stack, 2)
  n = Put(buf, n, minutes, 4)
  n = Put(buf, n, #guild, 1)
  list[#list + 1] = Digits.Text(buf, 1, n) .. guild .. Clean(name, NAME_MOST)
  Saved.Touch(item)
  while #list > BuyList.MOST do
    Saved.Touch(Get3(list[1], 1))
    table.remove(list, 1)
  end
  return 1
end

GM.BuyList = BuyList
