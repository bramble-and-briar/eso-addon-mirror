-- Wiring: what joins the parts where one says a thing and another does it, and neither knows the other. Each
-- line below hears a signal by its name and calls the module that owns the doing; nothing is worked out here.
--
--   "read history pressed" (the settings page's Read Now), "read history typed" (/gm read)
--                               History.Wake for each of the player's guilds, and HistoryReader.Fetch: what the game
--                               holds unread is read now, a guild set aside is asked again, and one line says
--                               what the reader does (HistoryReader.Fetch's words)
--   "outside page pressed" (the settings page's Latest Version)
--                               Web.Open of TSC Price Fetcher 2's public page; where the game opens none, one
--                               alert says where the page is
--   "forget scans pressed", "forget sales pressed" (each Forget pressed twice)
--                               Housekeeping.Forget of the scans or of the sales; one alert says it was done, or
--                               why the facts refused it
--   "add-on loaded", and the game's events of a guild joined or left
--                               TraderTable.Own for each of the player's guilds, and no longer for one left
--   as this file loads          Items.Wording(ItemInfo.Title): an item's name is kept as the game gives it and
--                               worded for the player as the game's own tooltips word it
local GM = GuildMarket
local Log = GM.Log
local Signal = GM.Signal
local Loop = GM.Loop
local Events = GM.Events
local Web = GM.Web
local GuildHistory = GM.GuildHistory
local ItemInfo = GM.ItemInfo
local TraderTable = GM.TraderTable
local Items = GM.Items
local Forget = GM.Forget
local History = GM.History
local HistoryReader = GM.HistoryReader
local Housekeeping = GM.Housekeeping

local Wiring = {}

Items.Wording(ItemInfo.Title)

local PREFIX = "Guild Market: "
local TSC_PAGE = "https://mods.bethesda.net/en/elderscrollsonline/details/2a88cc14-8e8c-4b73-9605-2e1d7c764e23"
-- What each Forget button's signal lets go, and the words that say so.
local FORGETS = {
  ["forget scans pressed"] = { what = Forget.SCANS, done = "every trader scan forgotten." },
  ["forget sales pressed"] = { what = Forget.SALES, done = "every sale forgotten." },
}

local guilds, own = {}, {}

local function Alert(text)
  local alert = rawget(_G, "ZO_Alert")
  if type(alert) == "function" then
    alert(UI_ALERT_CATEGORY_ALERT, nil, PREFIX .. text)
  end
end

local function ReadHistory()
  local n = GuildHistory.Guilds(guilds)
  for k = 1, n do
    History.Wake(guilds[k])
  end
  Log.Add("capture", "history: asked for now, %s guild(s) woken; %s", n, HistoryReader.Fetch())
end

local function OutsidePage()
  local asked = Web.Open(TSC_PAGE)
  Log.Add("outside", "TSC's page: %s", asked and "the game was asked to open it" or "this client opens no web page")
  if not asked then
    Alert("this client cannot open a web page. TSC Price Fetcher 2's page: mods.bethesda.net, search TSC Price Fetcher.")
  end
end

local function Forgetting(forget)
  local begun, why = Housekeeping.Forget(forget.what)
  Log.Add("facts", "forget: %s %s", forget.what, begun and "begun" or ("refused: " .. tostring(why)))
  Alert(begun and forget.done or ("nothing was forgotten: " .. tostring(why) .. "."))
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

Signal.On(Loop.LOADED, function()
  Signal.On("read history pressed", ReadHistory)
  Signal.On("read history typed", ReadHistory)
  Signal.On("outside page pressed", OutsidePage)
  for signal, forget in pairs(FORGETS) do
    Signal.On(signal, function() Forgetting(forget) end)
  end
  OwnGuilds()
end)

Events.On(EVENT_GUILD_SELF_JOINED_GUILD, "wiring: a guild joined", OwnGuilds)
Events.On(EVENT_GUILD_SELF_LEFT_GUILD, "wiring: a guild left", OwnGuilds)

GM.Wiring = Wiring
