-- Wiring: what joins the parts where one says a thing and another does it, and neither knows the other. Each
-- line below hears a signal by its name and calls the module that owns the doing; nothing is worked out here.
--
--   "read history pressed" (the settings page's Read Now), "read history typed" (/gm read)
--                               History.Wake for each of the player's guilds: what the game holds unread is read
--                               now, and one line says how far his guilds' history is (HistoryReader.Status)
--   "forget scans pressed", "forget sales pressed" (each Forget pressed twice)
--                               Housekeeping.Forget of the scans or of the sales; one alert says it was done, or
--                               why the facts refused it. The sales' begun: HistoryHeld.Forgot (the days read
--                               claim no sale of the time before)
--   "add-on loaded", and the game's events of a guild joined or left
--                               TraderTable.Own for each of the player's guilds, and no longer for one left; on a
--                               guild joined or left, a second later, HistoryHeld.Keep (the days read of a guild
--                               left go), Listed.Left (his listings in a guild left go: leaving cancelled them) and
--                               what Read Now does (a guild joined is read at once); once the arrival has settled,
--                               Listed.Left too, for a guild he left while the add-on was not running
--   History.READ (a pass of a guild's history read ended)
--                               TraderTable.SalesRead: where its sales took listings out of a trader's tally, the
--                               traders' table is made, so the figure reading the tally moves with it, once a pass
--   "ui goes"                   IndexKept.Write: the Market's order is kept in the saved data the game writes next
--   as this file loads          Items.Wording(ItemInfo.Title): an item's name is kept as the game gives it and
--                               worded for the player as the game's own tooltips word it; ShoppingList.Keyed: how
--                               an entry of the Shopping List add-on's is known as an item (the facts' Items.Find,
--                               an item folded into another being none, and Items.Count), for every feature that
--                               reads the list
--   "item folded"               ShoppingList.Forget: the adapter's last walk of the list is let go
--   as this file loads          GuildSales.Covers(HistoryHeld.Covers): the guilds' sales read by the hour count
--                               for a district's scale only in hours their days read hold whole
local GM = GuildMarket
local Log = GM.Log
local Signal = GM.Signal
local Loop = GM.Loop
local Events = GM.Events
local GuildHistory = GM.GuildHistory
local ItemInfo = GM.ItemInfo
local TraderTable = GM.TraderTable
local GuildSales = GM.GuildSales
local Items = GM.Items
local Forget = GM.Forget
local IndexKept = GM.IndexKept
local History = GM.History
local HistoryReader = GM.HistoryReader
local HistoryHeld = GM.HistoryHeld
local Listed = GM.Listed
local Housekeeping = GM.Housekeeping
local ShoppingList = GM.ShoppingList
local Alert = GM.Alert

local Wiring = {}

Items.Wording(ItemInfo.Title)

-- The item a Shopping List entry's link is of, where the facts hold one that is a row.
local function ListItem(link)
  local item = Items.Find(link)
  if item and Items.Sort(item) ~= Items.FOLDED then
    return item
  end
  return nil
end

ShoppingList.Keyed(ListItem, Items.Count)
Signal.On("item folded", ShoppingList.Forget)

-- What each Forget button's signal lets go. Its work says so on the bar as it runs ("Forgetting trader scans"):
-- a message only where nothing was forgotten.
-- Why nothing was forgotten (facts/Forget's words), as he reads it.
local NOT_FORGOTTEN = { forgetting = "Nothing was forgotten: a forget is already running.",
  ["a read is open"] = "Nothing was forgotten: a trader's page is being read. Try again in a moment." }
local FORGETS = {
  ["forget scans pressed"] = { what = Forget.SCANS },
  ["forget sales pressed"] = { what = Forget.SALES },
}

local guilds, own = {}, {}

local function ReadHistory(why)
  local n = GuildHistory.Guilds(guilds)
  for k = 1, n do
    History.Wake(guilds[k])
  end
  Log.Add("capture C04", "history: %s, %s guild(s) woken; %s", why or "asked for now", n,
    HistoryReader.Status() or "he is in no guild")
end

local function Forgetting(forget)
  local begun, why = Housekeeping.Forget(forget.what)
  if begun and forget.what == Forget.SALES then
    HistoryHeld.Forgot()               -- (the days read keep what was read, but claim no sale of the time before)
  end
  Log.Add("facts A03", "forget: %s %s", forget.what, begun and "begun" or ("refused: " .. tostring(why)))
  if not begun then
    Alert.Tell(nil, NOT_FORGOTTEN[why] or "Nothing was forgotten.")
  end
end

-- Names each of the player's guilds to the traders' table, and takes back one he is no longer in.
local function OwnGuilds()
  for guildId in pairs(own) do
    own[guildId] = false
  end
  for k = 1, GuildHistory.Guilds(guilds) do
    own[guilds[k]] = true
  end
  for guildId, isOwn in pairs(own) do
    TraderTable.Own(guildId, isOwn)
    if not isOwn then
      own[guildId] = nil
    end
  end
end

-- His guilds changed (a guild joined or left): the traders' table is told at once; a second later, as the game's
-- guild list settles, the days read of a guild he is in no more go (the reader's own rule at a UI load,
-- HistoryHeld.Keep), and the history is read and the reader begun as Read Now does: a guild joined is read and asked
-- without waiting for its first sale or a UI load; a guild left has its request let go at the reader's next choice.
local function Mine(guildId)
  return own[guildId] == true
end

local function GuildsChanged()
  OwnGuilds()
  Events.Later("wiring: his guilds changed", 1000, function()
    OwnGuilds()
    if next(own) then
      HistoryHeld.Keep(Mine)
      Listed.Left(Mine)
    end
    ReadHistory("his guilds changed")
  end)
end

Signal.On(Loop.LOADED, function()
  Signal.On("read history pressed", function() ReadHistory() end)
  Signal.On("read history typed", function() ReadHistory() end)
  for signal, forget in pairs(FORGETS) do
    Signal.On(signal, function() Forgetting(forget) end)
  end
  OwnGuilds()
end)

-- (his guilds are read again as the arrival settles, as the history reader reads them for its own Keep: none read
-- leaves every list as it is)
Loop.Settled("wiring: his listings in a guild left", function()
  OwnGuilds()
  if next(own) then
    Listed.Left(Mine)
  end
end)

Signal.On(Loop.GOES, IndexKept.Write)
Signal.On(History.READ, function()
  TraderTable.SalesRead(GM.Clock.Seconds())
end)

GuildSales.Covers(HistoryHeld.Covers)

Events.On(EVENT_GUILD_SELF_JOINED_GUILD, "wiring: a guild joined", GuildsChanged)
Events.On(EVENT_GUILD_SELF_LEFT_GUILD, "wiring: a guild left", GuildsChanged)

GM.Wiring = Wiring
