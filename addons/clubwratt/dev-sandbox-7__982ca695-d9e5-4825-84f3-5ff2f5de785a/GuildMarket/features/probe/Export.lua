-- Export: /gm export data. It empties the log's buffer (every add-on's lines: the session's own go with an ordinary
-- /gm export first), raises the buffer's line cap so nothing written next is dropped, writes the market data dump,
-- and starts the export; where the export starts, the cap goes back to his. He is told once, as it begins, what he
-- must do: close the browser each time it opens. Nothing is written where the support log is off (Log.On).
--
-- The export's lines in order: "dump X01: export ..." (its head), then the dump from its "dump X01: began" to its
-- "dump X01: ended lines=... bytes=...", whose figures count every line of the export from the first, so the
-- receiver can tell it arrived whole (tools/field).
local GM = GuildMarket
local Log = GM.Log
local Clock = GM.Clock
local Logger = GM.Logger
local Alert = GM.Alert
local Saved = GM.Saved
local Dump = GM.Dump

local DataExport = {}

local cap = nil                 -- the line cap he had, while a dump runs

local function Sent(lines, bytes)
  local ok, why = Logger.Send(cap)
  cap = nil
  if not ok then
    Log.Add("dump X01", "the export did not start: %s; /gm export sends what was written", tostring(why))
    Alert.Tell(nil, "The export did not start (" .. tostring(why) .. "). Type /gm export to send it.")
  end
end

local function Run()
  if not Log.On() or cap then
    return
  end
  cap = Logger.Fresh()
  if not cap then
    Alert.Tell(nil, "The Console Logger here cannot empty its log, so the data was not exported.")
    return
  end
  local now = Clock.Seconds()
  local head = "export at=" .. Saved.Minutes(now)
  Log.Add("dump X01", "%s", head)
  if not Dump.Start(now, 1, #head + 45, Sent) then
    Logger.Send(cap)
    cap = nil
    return
  end
  Alert.Tell(nil, "Exporting your market data: close the browser each time it opens, until it says done")
end

Logger.Data(Run)

GM.DataExport = DataExport
