-- Listed (capture/Own.lua): the player's own listings, kept from the game as the game has them. The account's
-- listings in a guild are read when the game has fetched its list of them itself (the Listings tab; a listing
-- cancelled), never asked for: a request of the add-on's own locks the trader's Search. A listing he posts is
-- added as the game says the posting went through, with one line in the log's `capture` area: "a posting caught:
-- <name> x<units> for <price> at guild <id>", or why it was not. The store is facts/Own, which the Create Listing and Listings
-- screens read (Own.Open, Own.Read, Own.At). Its other source is a read of a guild's trader (facts/Reads hands it
-- the listings of his it shows), which tells neither signal below.
--
--   "own listings read" (guildId, count)     the guild's list was written anew from the game's
--   "own listing posted" (guildId, item, kind, stack, price)
--                                            a listing he posted was added to the guild's list
--   "own listing sold" (guildId, item, kind, stack, price)
--                                            a listing of his left his list as his sale of it was read from the
--                                            guild's history or from its mail (capture/Journal's "trade kept",
--                                            told anew once a sale):
--                                            the listing of that item, units and price that was up at the sale,
--                                            the earliest of several alike, with one line in the `capture` area.
--                                            Only a sale later than the list was last made whole: a list the game
--                                            handed over after a sale no longer holds what it sold, so that sale
--                                            would take an alike listing still up. Until this was heard, a listing
--                                            sold stood on his list, and on its item's Listings, until the game's
--                                            own list of the guild was read again
--   "own listing cancelled" (guildId, item, kind, stack, price, ends)
--                                            a listing he took down at the trader is gone: told as the game says so,
--                                            with one line in the `capture` area ("a cancel caught: ..."); the
--                                            game's list, shorter by it, comes in the same answer and is his list
--   Listed.RUN_S                             30 days: how long a listing runs from its posting
--   Listed.Left(mine) -> n                   a guild's list that holds listings, of a guild mine(guildId) says he
--                                            is no longer in, is made anew with none, as the game's list would be:
--                                            leaving a guild cancels his listings there and mails their items back
--                                            (ZeniMax support article 9418), so none is sold and none still
--                                            stands. One line a guild, and "own listings read" told; n listings went
--
-- An item folded into another takes its listings out of the lists (Own.Forget): they come back, under the item
-- they now are, with the game's next list.
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Log = GM.Log
local Signal = GM.Signal
local Dealings = GM.Dealings
local Saved = GM.Saved
local Items = GM.Items
local Own = GM.Own
local Journal = GM.Journal
local Loop = GM.Loop

local Listed = {}

Listed.RUN_S = 30 * 86400

Signal.Declare("own listings read")
Signal.Declare("own listing posted")
Signal.Declare("own listing cancelled")
Signal.Declare("own listing sold")

Signal.On("own listings came", function(guildId, count)
  local now = Clock.Seconds()
  local kept = 0
  Own.Begin(guildId, now)
  for i = 1, count do
    local link, stack, price, secondsLeft, quality, name = Dealings.OwnListing(i)
    local item, kind = nil, nil
    if link then
      item, kind = Items.Resolve(link, quality, name)
    end
    if item and Own.Add(item, kind, stack, price, now + secondsLeft) then
      kept = kept + 1
    end
  end
  Own.End()
  Saved.Flush()
  Log.Add("capture C07", "own listings at guild %s: %s read off the game's list of %s", guildId, kept, count)
  Signal.Emit("own listings read", guildId, kept)
end)

-- One line a posting the game answered: caught (and kept), or why not.
Signal.On("listing posted", function(guildId, link, stack, price, quality, name)
  local item, kind = Items.Resolve(link, quality, name)
  if item and Own.Post(guildId, item, kind, stack, price, Clock.Seconds() + Listed.RUN_S) then
    Saved.Flush()
    Log.Add("capture C07", "a posting caught: %s x%s for %s at guild %s (the game's answer to his post)", Items.Name(item)
      or name, stack, Text.Count(price), guildId)
    Signal.Emit("own listing posted", guildId, item, kind, stack, price)
  else
    Log.Add("capture C07", "a posting went through and %s: not caught", item and "his list of that guild is full"
      or "its item could not be kept")
  end
end)

Signal.On("listing cancelled", function(guildId, link, stack, price, secondsLeft, quality, name)
  local item, kind = Items.Resolve(link, quality, name)
  if not item then
    Log.Add("capture C07", "a cancel went through and its item could not be kept: not caught")
    return
  end
  Log.Add("capture C07", "a cancel caught: %s x%s for %s at guild %s (the game's answer to his cancel)", Items.Name(item)
    or name, stack, Text.Count(price), guildId)
  local ends = Clock.Seconds() + secondsLeft
  Own.Gone(guildId, item, kind, stack, price, ends)
  Signal.Emit("own listing cancelled", guildId, item, kind, stack, price, ends)
end)

-- How far before its posting a listing's end less the run may read: an end an earlier build kept to the hour.
local END_MARGIN_S = 3600
-- A list made in the sale's own minute may be from before or after it (its time is kept to the minute): no listing
-- is taken on that sale.
local MINUTE_S = 60

local function Kept(sort, guildId, item, kind, units, price, time, eventId, anew)
  if sort ~= Journal.SOLD or not anew or Own.Made(guildId) + MINUTE_S > time then
    return
  end
  local ends
  kind, ends = Own.Take(guildId, item, kind, units, price, time, time + Listed.RUN_S + END_MARGIN_S)
  if kind then
    Own.Gone(guildId, item, kind, units, price, ends)
    Log.Add("capture C07", "a sale of his caught: %s x%s for %s at guild %s (%s): the listing leaves his list",
      Items.Name(item) or "an item", units, Text.Count(price), guildId, eventId == 0 and "its mail" or "the guild's history")
    Signal.Emit("own listing sold", guildId, item, kind, units, price)
  end
end

-- Heard from the add-on's load: capture/Journal, which declares "trade kept", loads after this file.
Signal.On(Loop.LOADED, function()
  Signal.On("trade kept", Kept)
end)

local guilds = {}

function Listed.Left(mine)
  local gone = 0
  for g = 1, Own.Guilds(guilds) do
    local guildId = guilds[g]
    local n = Own.Open(guildId)
    if n > 0 and not mine(guildId) then
      Own.Begin(guildId, Clock.Seconds())
      Own.End()
      gone = gone + n
      Log.Add("capture C11", "own listings at guild %s: %s dropped, as he is no longer in the guild", guildId, n)
      Signal.Emit("own listings read", guildId, 0)
    end
  end
  if gone > 0 then
    Saved.Flush()
  end
  return gone
end

Signal.On("item folded", function(from)
  if Own.Forget(from) > 0 then
    Saved.Flush()
  end
end)

GM.Listed = Listed
