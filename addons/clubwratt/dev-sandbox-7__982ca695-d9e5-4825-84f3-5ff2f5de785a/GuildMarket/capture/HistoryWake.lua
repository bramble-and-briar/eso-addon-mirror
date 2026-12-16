-- HistoryWake: one line of the log that the next export answers open questions of his guilds' sales history with
-- (rule R8). It changes nothing.
--
--   As the console wakes from rest (the game's EVENT_RESUME_FROM_SUSPEND, which its own console code hears,
--   zo_playerconsoleinforequestmanager.lua:27): what the add-on believed (the reader's words, HistoryReader.Status)
--   and what the game says then (each guild's sales up to date or not, against the days read held whole or not).
--       capture: history: the console woke from rest: the add-on believed: <words>; the game says:
--       <guild> up to date yes, whole yes, ...
local GM = GuildMarket
local Log = GM.Log
local Events = GM.Events
local GuildHistory = GM.GuildHistory
local HistoryHeld = GM.HistoryHeld
local HistoryReader = GM.HistoryReader

local HistoryWake = {}

local guilds = {}       -- scratch: the guild list

local function YesNo(yes)
  return yes and "yes" or "no"
end

-- Each guild: up to date by the game's word, and whole by the days read.
local function GameSays()
  local said = nil
  for k = 1, GuildHistory.Guilds(guilds) do
    local guildId = guilds[k]
    said = (said and said .. ", " or "") .. string.format("%s up to date %s, whole %s", GuildHistory.Name(guildId) or "",
      YesNo(GuildHistory.UpToDate(guildId)), YesNo(HistoryHeld.Whole(guildId)))
  end
  return said or "he is in no guild"
end

Events.On(EVENT_RESUME_FROM_SUSPEND, "history: woke from rest", function()
  Log.Add("capture C04", "history: the console woke from rest: the add-on believed: %s; the game says: %s",
    HistoryReader.Status() or "he is in no guild", GameSays())
end)

GM.HistoryWake = HistoryWake
