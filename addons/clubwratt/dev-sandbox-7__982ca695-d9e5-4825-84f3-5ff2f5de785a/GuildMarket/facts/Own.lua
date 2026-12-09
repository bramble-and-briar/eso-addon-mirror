-- Own: the listings the player himself has up for sale, by guild. They are his own activity and no market
-- evidence: nothing here prices anything, and the standing listings never hold them.
--
--   Own.Begin(guildId, now)         begins a guild's list anew, as the game's own list of it was read at `now`
--   Own.Add(item, kind, stack, price, ends) -> true or false
--                                   one listing of the list being written: the item and its kind, the stack, the
--                                   price for the whole stack, when it ends (seconds). Refused (false): no list
--                                   begun, a value that does not fit its digits (written once a field in the
--                                   log's `facts` area with its value), more than Own.MOST listings
--   Own.End()                       the list written takes the place of the guild's kept one, in one assignment
--   Own.Post(guildId, item, kind, stack, price, ends) -> true or false
--                                   one listing he has just posted is added to the guild's kept list
--   Own.Open(guildId) -> n          how many listings the guild's list holds; the cursor is the module's
--   Own.Read(i) -> item, kind, stack, price, ends
--                                   the cursor's i-th listing; its end is kept to the nearest hour
--   Own.At(guildId) -> seconds      when the guild's list was last written whole from the game's; 0: never, or a
--                                   listing has been taken out of it since (Own.Forget)
--   Own.Guilds(out) -> n            fills `out` with the guilds that have a list
--   Own.Forget(item) -> n           takes every listing of an item out (it was folded into another: its number
--                                   and its kinds are no longer its own). The lists it stood in read as not
--                                   current until the game's list is read again. Returns how many left
--   Own.MOST                        100: the most listings one guild's list holds (the game lets a player post 30)
--
-- What is saved, at world.own: by guild id, { at = minutes since 2026, list = one text of 15-byte records }: item
-- 3 digits, kind 2, stack 2, price 5, end 3 (hours since 2026).
local GM = GuildMarket
local Log = GM.Log
local Digits = GM.Digits
local Saved = GM.Saved

local Own = {}

Own.MOST = 100

local WIDTH = 15
local Put, Fits, Get2, Get3, Get5 = Digits.Put, Digits.Fits, Digits.Get2, Digits.Get3, Digits.Get5

local own = nil                 -- world.own
local buf = {}
local writing, writingAt, written = nil, 0, 0     -- the guild whose list is being written, its time, its bytes
local cursor = ""

Saved.Part("own", function(world)
  return world.own == nil or type(world.own) == "table"
end, function(world)
  world.own = world.own or {}
  own = world.own
  writing = nil
end)

-- The first field whose value has no place in a record, and that value; nothing where every one fits.
local function Unfit(item, kind, stack, price, ends)
  if not (Fits(item, 3) and item >= 1) then
    return "item", item
  elseif not Fits(kind, 2) then
    return "kind", kind
  elseif not (Fits(stack, 2) and stack >= 1) then
    return "stack", stack
  elseif not Fits(price, 5) then
    return "price", price
  elseif not (type(ends) == "number" and Fits(Saved.Hours(ends), 3)) then
    return "end", ends
  end
  return nil
end

-- Whether every value fits; where one does not, the log is told, once for each field.
local function Fit(item, kind, stack, price, ends)
  local field, value = Unfit(item, kind, stack, price, ends)
  if field then
    Log.Once("own " .. field, "facts", "an own listing was refused: its %s %s has no place in the record", field,
      tostring(value))
  end
  return field == nil
end

local function Write(n, item, kind, stack, price, ends)
  n = Put(buf, n, item, 3)
  n = Put(buf, n, kind, 2)
  n = Put(buf, n, stack, 2)
  n = Put(buf, n, price, 5)
  return Put(buf, n, Saved.Hours(ends), 3)
end

function Own.Begin(guildId, now)
  writing, writingAt, written = guildId, now, 0
end

function Own.Add(item, kind, stack, price, ends)
  if not writing or written >= Own.MOST * WIDTH or not Fit(item, kind, stack, price, ends) then
    return false
  end
  written = Write(written, item, kind, stack, price, ends)
  return true
end

function Own.End()
  if own and writing then
    own[writing] = { at = Saved.Minutes(writingAt), list = Digits.Text(buf, 1, written) }
  end
  writing = nil
end

function Own.Post(guildId, item, kind, stack, price, ends)
  local kept = own and own[guildId]
  local list = kept and kept.list or ""
  if not own or #list >= Own.MOST * WIDTH or not Fit(item, kind, stack, price, ends) then
    return false
  end
  local n = Write(0, item, kind, stack, price, ends)
  own[guildId] = { at = kept and kept.at or 0, list = list .. Digits.Text(buf, 1, n) }
  return true
end

function Own.Open(guildId)
  local kept = own and own[guildId]
  cursor = kept and kept.list or ""
  return #cursor / WIDTH
end

function Own.Read(i)
  local at = (i - 1) * WIDTH + 1
  return Get3(cursor, at), Get2(cursor, at + 3), Get2(cursor, at + 5), Get5(cursor, at + 7), Saved.OfHours(Get3(cursor, at + 12))
end

function Own.At(guildId)
  local kept = own and own[guildId]
  return kept and kept.at > 0 and Saved.OfMinutes(kept.at) or 0
end

function Own.Guilds(out)
  local n = 0
  for guildId in pairs(own or out) do
    n = n + 1
    out[n] = guildId
  end
  return own and n or 0
end

function Own.Forget(item)
  local left = 0
  for guildId, kept in pairs(own or buf) do
    local list, n, gone = kept.list, 0, 0
    for at = 1, #list, WIDTH do
      if Get3(list, at) == item then
        gone = gone + 1
      else
        for b = 0, WIDTH - 1 do
          buf[n + b + 1] = string.byte(list, at + b)
        end
        n = n + WIDTH
      end
    end
    if gone > 0 then
      own[guildId] = { at = 0, list = Digits.Text(buf, 1, n) }
      left = left + gone
    end
  end
  return left
end

GM.Own = Own
