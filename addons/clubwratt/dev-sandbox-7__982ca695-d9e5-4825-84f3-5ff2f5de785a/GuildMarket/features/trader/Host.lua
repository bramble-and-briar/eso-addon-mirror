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
-- The tooltip beside the screen. The trader's results lay out or clear the same tooltip whenever a page comes;
-- after the game's call the cover asks for the screen's own again, which is laid out here from the view's
-- `beside` for the row under the cursor, as the screen's page lays it.
local GM = GuildMarket
local Log = GM.Log
local Signal = GM.Signal
local TradingHouse = GM.TradingHouse
local Tooltips = GM.Tooltips
local Scan = GM.Scan
local Views = GM.Views
local Shell = GM.Shell
local Stock = GM.TraderStock

local TraderHost = {}

TraderHost.NAME = "trader"
TraderHost.SCENE = "gamepad_trading_house"

local inside = false            -- the add-on's screen is up inside the trader's scene

local function Again()
  local place, row = Shell.Place(), Shell.Row()
  local view = place and Views.Get(place.view)
  if not view or row == nil or not view.beside then
    return Tooltips.Clear()
  end
  local link, title, text = view.beside(row, place)
  if link then
    Tooltips.Beside(link)
  elseif title then
    Tooltips.Words(title, text)
  else
    Tooltips.Clear()
  end
end

Shell.Host(TraderHost.NAME, { scene = TraderHost.SCENE, cover = function(take)
  Stock.Cover(take, Again)
  inside = true
end })

Signal.On("trader opened", function(_, guildName)
  if not Stock.Attach() then
    Log.Add("trader", "the game's trader screen is not as expected at %s: no marks, no buttons, no Market inside it", guildName)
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
