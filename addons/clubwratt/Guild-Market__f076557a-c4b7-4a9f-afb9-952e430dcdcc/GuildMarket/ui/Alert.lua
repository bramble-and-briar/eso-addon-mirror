-- Alert: the one way the add-on puts a message on the screen (the game's ZO_Alert), with its line in the log.
-- Every feature's message goes through it, so what a message looks like is decided here once: the words alone, no
-- "Guild Market: " before them (James, 2026-12-12: "We're making a seamless experience not a debugging addon").
-- A message is for a press of his that did not happen, or for something he must do; never for progress or an end
-- the bar or a button already shows.
--
--   Alert.Tell(area, text)   one line "<area> <CODE>: told: <text>" in the log (area the caller's literal "<area>
--                            <CODE>", tools/logs.json; none where area is nil), and the message
--                            on the screen where the game has ZO_Alert (read with rawget: a test world may lack it)
local GM = GuildMarket
local Log = GM.Log

local Alert = {}

function Alert.Tell(area, text)
  if area then
    Log.Add(area, "told: %s", text)
  end
  local alert = rawget(_G, "ZO_Alert")
  if type(alert) == "function" then
    alert(UI_ALERT_CATEGORY_ALERT, nil, text)
  end
end

GM.Alert = Alert
