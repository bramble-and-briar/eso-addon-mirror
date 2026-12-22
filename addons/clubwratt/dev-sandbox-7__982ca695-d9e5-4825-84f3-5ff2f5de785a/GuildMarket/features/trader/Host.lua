-- TraderHost: the guild trader's own scene as a place the add-on's screen may sit inside. It declares the host
-- "trader" to the shell (the scene "gamepad_trading_house"; the cover is TraderStock's), places the feature's
-- hooks and buttons on the game's trader screen as the first trader opens, and ends a scan when the screen is
-- taken off a trader that is still open.
--
--   TraderHost.NAME    "trader": Shell.Home("trader"), Shell.Open(place, given, { host = "trader" })
--   TraderHost.SCENE   "gamepad_trading_house"
--
-- Back at the trader. The shell's Back on the first place inside a host takes the screen off (no scene changes)
-- and runs the cover's undos: the trader's own screen is whole. A scan running or held under the screen is then
-- stopped where it stands (Scan.Stop("stopped")): what it read is kept, and the trader's results stay on the
-- page it was reading. The same holds when another feature takes the screen off (Shell.Close).
--
-- The tooltip beside the screen. The trader's results lay out or clear the same tooltip; under the cover a page
-- that comes no longer makes them (their selection is unheard: TraderStock), and where the game still calls it the
-- cover asks the shell, after the game's call, to lay again what the screen's page last laid there, a header's
-- sentence as much as a row's tooltip (Shell.Beside).
local GM = GuildMarket
local Log = GM.Log
local Signal = GM.Signal
local TradingHouse = GM.TradingHouse
local Scan = GM.Scan
local Shell = GM.Shell
local Stock = GM.TraderStock

local TraderHost = {}

TraderHost.NAME = "trader"
TraderHost.SCENE = "gamepad_trading_house"

local inside = false            -- the add-on's screen is up inside the trader's scene

-- (first: a trader's screen is given back before the game's own listeners hear its scene hiding)
Shell.Host(TraderHost.NAME, { scene = TraderHost.SCENE, first = true, cover = function(take)
  Stock.Cover(take, Shell.Beside)
  inside = true
end })

Signal.On("trader opened", function(_, guildName)
  if not Stock.Attach() then
    Log.Add("trader T05", "the game's trader screen is not as expected at %s: no marks, no buttons, no Market inside it", guildName)
  end
end)

Signal.On("screen hiding", function()
  if not inside then
    return
  end
  inside = false
  if TradingHouse.Open() and Scan.Running() then
    Scan.Stop("stopped")
  end
end)

GM.TraderHost = TraderHost
