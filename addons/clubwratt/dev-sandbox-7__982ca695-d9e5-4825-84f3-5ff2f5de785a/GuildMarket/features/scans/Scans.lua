-- Scans: the Scans tab (the specification's section 2). A row is a trader (TraderRows); a press opens the trader's
-- Listings (Nav's press on the place `scans`); the action `yourGuilds` opens Your Guilds.
--
--   view   "scans"       columns name, listings, where, items, sellers, full, updated, soldPerDay; first sorted by
--                        Full, newest first; no filters. Its reading reads no listing. The rows: every trader on
--                        record, and every guild on record this week whose trader was never read
--   action "yourGuilds"  secondary, "Your Guilds", rowless: Shell.Open("guilds")
--
-- While the Scans or Your Guilds is on show, a scan's beginning, each of its pages, its end and a trader opened
-- ask the reading again, so the trader being scanned stays first and its cells follow the scan.
local GM = GuildMarket
local Signal = GM.Signal
local Views = GM.Views
local Actions = GM.Actions
local Shell = GM.Shell
local TraderRows = GM.TraderRows

local Scans = {}

local CALLER = "scans"

local function Column(id, header, width, first, align)
  return { id = id, header = header, width = width, sorts = true, first = first, align = align, cell = TraderRows.Cell(id) }
end

Views.Declare({
  name = "scans",
  columns = {
    Column("name", "Trader", 232, "up", "left"),
    Column("listings", "Listings", 88, "down"),
    Column("where", "Where", 188, "up", "left"),
    Column("items", "Items", 63, "down"),
    Column("sellers", "Sellers", 81, "down"),
    Column("full", "Full", 135, "down"),
    Column("updated", "Updated", 100, "down"),
    Column("soldPerDay", "Sold/Day", 88, "down"),
  },
  sort = { column = "full", order = "down" },
  read = function(ask, rows) return TraderRows.Read(CALLER, ask, rows) end,
  empty = "No trader matches.",
  beside = function(row) return TraderRows.Beside(row) end,
  get = function(row, name) return TraderRows.Get(row, name) end,
})

Actions.Declare({ id = "yourGuilds", label = "Your Guilds", button = "secondary", rowless = true,
  run = function() Shell.Open("guilds") end })

local function Again()
  local place = Shell.Place()
  if place and (place.view == "scans" or place.view == "guilds") then
    Shell.Again()
  end
end

Signal.On("scan began", Again)
Signal.On("scan page", Again)
Signal.On("scan ended", Again)
Signal.On("trader opened", function(guildId)
  TraderRows.Here(guildId)
  Again()
end)

GM.Scans = Scans
