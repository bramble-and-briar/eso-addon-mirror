-- Scans: the Scans tab (the specification's section 2). A row is a trader (TraderRows); a press opens the trader's
-- Listings (Nav's press on the place `scans`); the action `yourGuilds` opens Your Guilds.
--
--   view   "scans"       columns name, listings, where, items, sellers, full, updated, soldPerDay; first sorted by
--                        Full, newest first; no filters. Its reading reads no listing. The rows: every trader on
--                        record, and every guild on record this week whose trader was never read, in three groups
--                        with a line between two (TraderRows.Read), the sort inside each
--   action "yourGuilds"  secondary, "Your Guilds", rowless: Shell.Open("guilds")
--
-- The Scans open on their first row however he comes to them, as every place does (ui/Shell.lua); Back from a
-- trader's Listings returns to the trader pressed. While the Scans or Your Guilds is on show, a scan's beginning, each of its pages, its end, a trader opened, a
-- guild's history read and his guilds' sums made whole anew (GuildSales.MADE) ask the reading again, so the trader
-- being scanned stays first, its cells follow the scan, and his guilds' sales a day show as soon as they are read.
-- Asked again, the reading copies his guilds' kept sums (GuildSales) and walks no item. Once the add-on has
-- settled the sums are made in the background (GuildSales.Prepare), so the first showing finds them made.
--
-- "Here" (TraderRows.Here) is learned as a store opens at a guild trader's stall he walked up to, by the place
-- TradingHouse.Where reads: a guild store opened from a banker says nothing of where he stands, and leaves it as it was.
local GM = GuildMarket
local Signal = GM.Signal
local Loop = GM.Loop
local GuildSales = GM.GuildSales
local Views = GM.Views
local Actions = GM.Actions
local Shell = GM.Shell
local History = GM.History
local Clock = GM.Clock
local TraderRows = GM.TraderRows
local TradingHouse = GM.TradingHouse

local Scans = {}

local CALLER = "scans"

local function Column(id, header, first, kind, about)
  return { id = id, header = header, sorts = true, first = first, kind = kind, cell = TraderRows.Cell(id),
    about = about }
end

Views.Declare({
  name = "scans",
  columns = {
    Column("name", "Trader", "up", "name",
      "The guild that holds this trader, \"(yours)\" after one of your own. Its colour says how long ago its store was scanned whole: green within 6 hours, white today, orange within 3 days, red older, grey never."),
    Column("listings", "Listings", "down", "figure",
      "How many listings its store held at its last full scan."),
    Column("where", "Where", "up", "words",
      "Where the trader stands this week."),
    Column("items", "Items", "down", "figure",
      "How many different items its store held at its last full scan."),
    Column("sellers", "Sellers", "down", "figure",
      "How many different sellers had listings there at its last full scan."),
    Column("full", "Full", "down", "figure",
      "How long ago its whole store was last scanned, every page to the end; \"never\" if it never has been."),
    Column("updated", "Updated", "down", "figure",
      "How long ago new listings were last read there, by a full scan or one that stopped early."),
    Column("soldPerDay", "Sold/Day", "down", "figure",
      "About how many listings sell there a day. \"~\" marks an estimate from two full scans of this trader week more than 2 hours apart; on your own guild, its real figure from its sales history follows in parentheses, or stands alone where there is no estimate yet. Gold where the trader is busy."),
  },
  sort = { column = "full", order = "down" },
  read = function(ask, rows) return TraderRows.Read(CALLER, ask, rows) end,
  group = function(row) return TraderRows.Group(row) end,
  empty = "No trader matches.",
  beside = function(row) return TraderRows.Beside(row) end,
  get = function(row, name) return TraderRows.Get(row, name) end,
})

Actions.Declare({ id = "yourGuilds", label = "Your Guilds", button = "secondary", rowless = true,
  run = function() Shell.Open("guilds") end })

local function AgainAt(cursor)
  local place = Shell.Place()
  if place and (place.view == "scans" or place.view == "guilds") then
    Shell.Again(cursor)
  end
end

local function Again()
  AgainAt(nil)
end

Signal.On("scan began", Again)
Signal.On("scan page", Again)
Signal.On("scan ended", Again)
Signal.On(History.READ, Again)
Signal.On(GuildSales.MADE, Again)
Signal.On(Loop.SETTLED, GuildSales.Prepare)
-- Where "here" moves, the Scans show their top with the cursor on the first row, as a table opened anew (James:
-- "I think it should just open like a regular table where the first item is selected"); else it holds still.
Signal.On("trader opened", function(guildId)
  local moved = TradingHouse.Where() == TradingHouse.STALL and TraderRows.Here(guildId, Clock.Seconds())
  AgainAt(moved and "top" or nil)
end)

GM.Scans = Scans
