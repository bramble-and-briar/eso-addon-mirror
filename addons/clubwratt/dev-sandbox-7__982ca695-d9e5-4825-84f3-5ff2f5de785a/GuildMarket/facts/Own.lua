-- Own: the listings the player himself has up for sale, by guild. They are his own activity and no market
-- evidence: nothing here prices anything, and the standing listings never hold them.
--
-- One store, two sources: the game's own list of his listings at a guild (Begin, Add, End; Post adds one he
-- posts), and a read of that guild's trader (Look, Shown, Looked: facts/Reads hands over each listing of his it
-- shows, which it keeps out of the standing listings). A listing is one record whichever sources saw it: a shown
-- one is the record that is the same listing (Listings.Match, SAME), the nearest end
-- first, each record matched once. The game's list makes a guild's list anew; a whole read of the trader that
-- began after the list was last changed makes it anew too, as what it showed (those it did not show are gone, and
-- nothing says they sold); any other read adds what it showed that the list lacks and takes nothing out. The
-- newer making wins, since each takes the place of the list before; each list keeps when and by which it was made.
-- A read tells his listings from others' by the seller's name; until some read on the account has shown one of his
-- (it is then recognised, for good), a read that shows none may only have failed to know his name, so until then
-- a whole read takes nothing out either.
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
--                                   the cursor's i-th listing; its end is kept to the minute (save audit rule B:
--                                   a list read again after a lost save rebuilds the posting minute exactly)
--   Own.At(guildId) -> seconds      when the guild's list was last made whole, from the game's list or a whole
--                                   read of its trader; 0: never, or a listing has been taken out of it since
--                                   (Own.Forget)
--   Own.Made(guildId) -> seconds    the same, and of a list that reads as not current, when it was made whole before
--                                   that: what sold earlier is not on it. 0: never made whole, or not known
--   Own.By(guildId) -> by           which made it: Own.GAME (the game's list; also a list never made whole) or
--                                   Own.SCAN (a whole read of the guild's trader)
--   Own.Look(guildId)               a read of the guild's trader begins: the listings of his it shows are gathered
--   Own.Shown(item, kind, stack, price, ends) -> true or false
--                                   the read under way showed a listing of his. Refused (false): no read under
--                                   way, a value that does not fit, more than Own.MOST
--   Own.Gone(guildId, item, kind, stack, price, ends)   one of his taken down or sold while a read of that trader is under way:
--                                   if the read showed it before, it shows it no more (of several alike, the one whose end
--                                   is nearest)
--   Own.Looked(whole, now) -> shown, new, left
--                                   the read is over: whole (it saw every listing at the trader) or not. How many
--                                   of his it showed, how many of those the list lacked, how many it took out of
--                                   the list. Writes one line in the log's `scan` area where it showed or took out
--                                   any; and, once a UI load, where a whole read showed none of his while the
--                                   guild's list holds some and no read has yet recognised one of his
--   Own.Take(guildId, item, kind, stack, price, from, to) -> kind, ends or nothing
--                                   takes one listing out of the guild's kept list: of that item, stack and price,
--                                   its end within from..to (seconds), one of that kind before one of another kind,
--                                   then the earliest end first (it sold). The list
--                                   stays as it was made, when and by which: what is left still stands. Returns the
--                                   kind of the one taken and its end; nothing where none is such
--   Own.Guilds(out) -> n            fills `out` with the guilds that have a list
--   Own.Next(item, mine) -> mine or nothing
--                                   the item's next listing after `mine` (0: its first) in any guild's list, as a
--                                   number that stands for it: its guild and its place in that guild's list. The
--                                   guilds come in the saved table's order, which holds while no new guild's list
--                                   is written; no garbage
--   Own.Mine(mine) -> guildId, item, kind, stack, price, ends
--                                   the listing that number stands for, read as Own.Read reads; nothing where its
--                                   guild's list no longer reaches its place. The cursor of Own.Open stays
--   Own.Forget(item) -> n           takes every listing of an item out (it was folded into another: its number
--                                   and its kinds are no longer its own). The lists it stood in read as not
--                                   current until the game's list is read again. Returns how many left
--   Own.Changes() -> n              a number that rises whenever a kept list changes, is made anew or reads as not
--                                   current, and as a world is opened (not saved): a reader that keeps what it made
--                                   of the lists asks it whether that still holds (features/journal/Reading)
--   Own.NotCurrent()                every kept list, of every world, reads as not current (Own.At 0) until the
--                                   game's list or a whole read makes it again: the UI load before ended with no
--                                   write after its last change (save audit rule A: a posting or a take-down since
--                                   may be missing)
--   Own.MOST                        100: the most listings one guild's list holds (the game lets a player post 30)
--
-- What is saved, at world.own: by guild id, { at = minutes since 2026, list = one text of 16-byte records, by =
-- Own.SCAN where a read of the trader made it, made = the `at` it had where it reads as not current (at 0) }: item 3 digits, kind 2, stack 2, price 5, end 4 (minutes since
-- 2026). At world.ownRecognised: true once a read of a trader has shown a listing of his (Own.Shown took one); else
-- nil. At world.ownMinutes: true once the lists are of 16-byte records; a tree an earlier build wrote (15-byte
-- records, the end 3 digits of hours) is written over in the new records as it opens, each end at its hour.
local GM = GuildMarket
local Log = GM.Log
local Digits = GM.Digits
local Saved = GM.Saved
local Listings = GM.Listings

local Own = {}

Own.MOST = 100
Own.GAME, Own.SCAN = 1, 2

local WIDTH = 16
local OLD_WIDTH = 15            -- an earlier build's record: its end 3 digits of hours
local PLACES = 128              -- a listing's number: its guild's id times this, plus its place (past Own.MOST)
local Put, Fits, Get2, Get3, Get4, Get5 = Digits.Put, Digits.Fits, Digits.Get2, Digits.Get3, Digits.Get4, Digits.Get5

local own = nil                 -- world.own
local saved = nil               -- the world, which holds ownRecognised beside own
local buf = {}
local writing, writingAt, written = nil, 0, 0     -- the guild whose list is being written, its time, its bytes
local cursor = ""
local changes = 0               -- Own.Changes
-- The read under way: its guild, that guild's kept list as the read began (a list changed since is not the one it
-- saw whole), and the listings of his it showed, by field; `met` marks the kept records a shown one matched.
local look = { guildId = nil, kept = nil, n = 0 }
local sItem, sKind, sStack, sPrice, sEnds, sNew, met = {}, {}, {}, {}, {}, {}, {}

-- An earlier build's list in the new records: each end from its hour to that hour's first minute.
local function Widened(list)
  local n = 0
  for at = 1, #list - OLD_WIDTH + 1, OLD_WIDTH do
    for b = 0, OLD_WIDTH - 4 do
      buf[n + b + 1] = string.byte(list, at + b)
    end
    n = Put(buf, n + OLD_WIDTH - 3, Get3(list, at + 12) * 60, 4)
  end
  return Digits.Text(buf, 1, n)
end

Saved.Part("own", function(world)
  return (world.own == nil or type(world.own) == "table") and (world.ownRecognised == nil or world.ownRecognised == true)
    and (world.ownMinutes == nil or world.ownMinutes == true)
end, function(world)
  world.own = world.own or {}
  if not world.ownMinutes then
    local widened = {}          -- (made whole aside, then put in place with its flag: a throw leaves the old as it was)
    for guildId, kept in pairs(world.own) do
      widened[guildId] = type(kept) == "table" and type(kept.list) == "string"
        and { at = kept.at, by = kept.by, list = Widened(kept.list) } or kept
    end
    world.own, world.ownMinutes = widened, true
  end
  own, saved = world.own, world
  writing = nil
  changes = changes + 1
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
  elseif not (type(ends) == "number" and Fits(Saved.Minutes(ends), 4)) then
    return "end", ends
  end
  return nil
end

-- Whether every value fits; where one does not, the log is told, once for each field.
local function Fit(item, kind, stack, price, ends)
  local field, value = Unfit(item, kind, stack, price, ends)
  if field then
    Log.Once("own " .. field, "facts A01", "an own listing was refused: its %s %s has no place in the record", field,
      tostring(value))
  end
  return field == nil
end

local function Write(n, item, kind, stack, price, ends)
  n = Put(buf, n, item, 3)
  n = Put(buf, n, kind, 2)
  n = Put(buf, n, stack, 2)
  n = Put(buf, n, price, 5)
  return Put(buf, n, Saved.Minutes(ends), 4)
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
    changes = changes + 1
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
  own[guildId] = { at = kept and kept.at or 0, made = kept and kept.made, by = kept and kept.by, list = list .. Digits.Text(buf, 1, n) }
  changes = changes + 1
  return true
end

function Own.Open(guildId)
  local kept = own and own[guildId]
  cursor = kept and kept.list or ""
  return #cursor / WIDTH
end

function Own.Read(i)
  local at = (i - 1) * WIDTH + 1
  return Get3(cursor, at), Get2(cursor, at + 3), Get2(cursor, at + 5), Get5(cursor, at + 7), Saved.OfMinutes(Get4(cursor, at + 12))
end

function Own.At(guildId)
  local kept = own and own[guildId]
  return kept and kept.at > 0 and Saved.OfMinutes(kept.at) or 0
end

-- The minute a kept list was last made whole, whether or not it reads as current; nil where that is not known.
local function MadeAt(kept)
  return kept.at > 0 and kept.at or kept.made
end

function Own.Made(guildId)
  local kept = own and own[guildId]
  local made = kept and MadeAt(kept)
  return made and Saved.OfMinutes(made) or 0
end

function Own.By(guildId)
  local kept = own and own[guildId]
  return kept and kept.by or Own.GAME
end

function Own.Look(guildId)
  look.guildId, look.kept, look.n = guildId, own and own[guildId], 0
end

function Own.Shown(item, kind, stack, price, ends)
  if not look.guildId or look.n >= Own.MOST or not Fit(item, kind, stack, price, ends) then
    return false
  end
  local n = look.n + 1
  look.n, sItem[n], sKind[n], sStack[n], sPrice[n], sEnds[n] = n, item, kind, stack, price, ends
  if saved and not saved.ownRecognised then
    saved.ownRecognised = true
  end
  return true
end

function Own.Gone(guildId, item, kind, stack, price, ends)
  local at, apart = nil, 0
  for s = 1, look.guildId == guildId and look.n or 0 do
    local off = math.abs(sEnds[s] - ends)
    if sItem[s] == item and sKind[s] == kind and sStack[s] == stack and sPrice[s] == price and (not at or off < apart) then
      at, apart = s, off
    end
  end
  if at then
    for k = at, look.n - 1 do
      sItem[k], sKind[k], sStack[k], sPrice[k], sEnds[k] = sItem[k + 1], sKind[k + 1], sStack[k + 1], sPrice[k + 1], sEnds[k + 1]
    end
    look.n = look.n - 1
  end
end

-- The kept record in `list` that is the same listing as shown listing s, not matched before; nothing where none is.
-- (Ends are kept to the minute here: the end sought is given in hours from the kept one's, which is then 0.)
local function Match(list, s)
  local best, bestGrade, bestApart = nil, nil, 0
  local minute, guildId = Saved.Minutes(sEnds[s]), look.guildId
  for place = 1, #list / WIDTH do
    if not met[place] then
      local at = (place - 1) * WIDTH + 1
      local grade, apart = Listings.Match(sItem[s], sKind[s], guildId, sStack[s], sPrice[s],
        (minute - Get4(list, at + 12)) / 60, nil,
        Get3(list, at), Get2(list, at + 3), guildId, Get2(list, at + 5), Get5(list, at + 7), 0, nil)
      if grade >= Listings.SAME and Listings.Better(grade, apart, bestGrade, bestApart) then
        best, bestGrade, bestApart = place, grade, apart
      end
    end
  end
  return best
end

function Own.Looked(whole, now)
  local guildId = look.guildId
  if not guildId or not own then
    return 0, 0, 0
  end
  local kept = own[guildId]
  local list = kept and kept.list or ""
  local recognised = saved.ownRecognised == true
  local anew = whole and recognised and kept == look.kept and (kept ~= nil or look.n > 0)
  local new, n = 0, 0
  for place = 1, #list / WIDTH do
    met[place] = false
  end
  for s = 1, look.n do
    local place = Match(list, s)
    sNew[s] = place == nil
    if place then
      met[place] = true
    else
      new = new + 1
    end
    if anew or sNew[s] then
      n = Write(n, sItem[s], sKind[s], sStack[s], sPrice[s], sEnds[s])
    end
  end
  local left = anew and #list / WIDTH - (look.n - new) or 0
  if anew then
    own[guildId] = { at = Saved.Minutes(now), by = Own.SCAN, list = Digits.Text(buf, 1, n) }
    changes = changes + 1
  elseif new > 0 and #list + n <= Own.MOST * WIDTH then
    own[guildId] = { at = kept and kept.at or 0, made = kept and kept.made, by = kept and kept.by, list = list .. Digits.Text(buf, 1, n) }
    changes = changes + 1
  end
  look.guildId, look.kept = nil, nil
  return look.n, new, left
end

function Own.Take(guildId, item, kind, stack, price, from, to)
  local kept = own and own[guildId]
  local list = kept and kept.list or ""
  local first, last, best, bestEnd, bestKind = Saved.Minutes(from), Saved.Minutes(to), nil, nil, false
  for at = 1, #list, WIDTH do
    local ends = Get4(list, at + 12)
    if Get3(list, at) == item and Get2(list, at + 5) == stack and Get5(list, at + 7) == price and ends >= first
        and ends <= last then
      local same = Get2(list, at + 3) == kind
      if not best or (same and not bestKind) or (same == bestKind and ends < bestEnd) then
        best, bestEnd, bestKind = at, ends, same
      end
    end
  end
  if not best then
    return nil
  end
  own[guildId] = { at = kept.at, made = kept.made, by = kept.by, list = string.sub(list, 1, best - 1) .. string.sub(list, best + WIDTH) }
  changes = changes + 1
  return Get2(list, best + 3), Saved.OfMinutes(bestEnd)
end

function Own.Guilds(out)
  local n = 0
  for guildId in pairs(own or out) do
    n = n + 1
    out[n] = guildId
  end
  return own and n or 0
end

function Own.Next(item, mine)
  local guildId, place, kept = nil, 0, nil
  if not own then
    return nil
  elseif mine > 0 then
    guildId, place = math.floor(mine / PLACES), mine % PLACES
    kept = own[guildId]
  else
    guildId, kept = next(own)
  end
  while guildId do
    local list = kept.list
    for at = place * WIDTH + 1, #list, WIDTH do
      if Get3(list, at) == item then
        return guildId * PLACES + (at - 1) / WIDTH + 1
      end
    end
    guildId, kept = next(own, guildId)
    place = 0
  end
  return nil
end

function Own.Mine(mine)
  local guildId, place = math.floor(mine / PLACES), mine % PLACES
  local kept = own and own[guildId]
  if not kept or place < 1 or place * WIDTH > #kept.list then
    return nil
  end
  local list, at = kept.list, (place - 1) * WIDTH + 1
  return guildId, Get3(list, at), Get2(list, at + 3), Get2(list, at + 5), Get5(list, at + 7),
    Saved.OfMinutes(Get4(list, at + 12))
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
      own[guildId] = { at = 0, made = MadeAt(kept), list = Digits.Text(buf, 1, n) }
      changes = changes + 1
      left = left + gone
    end
  end
  return left
end

local NONE = {}

-- (Every world's lists: the end with no write may have been in another world than the one opened now.)
function Own.NotCurrent()
  local root = Saved.Root()
  for _, world in pairs(root and type(root.worlds) == "table" and root.worlds or NONE) do
    for _, kept in pairs(type(world) == "table" and type(world.own) == "table" and world.own or NONE) do
      if type(kept) == "table" then
        kept.made = MadeAt(kept)
        kept.at = 0
      end
    end
  end
  changes = changes + 1
end

function Own.Changes()
  return changes
end

GM.Own = Own
