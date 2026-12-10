-- Rule: what a seller keeps of a sale after the listing fee and the trader's cut, read from the game each time a
-- trader opens and kept as the setting "keep" (Settings.Set), which the deal rule and Create Listing read. The
-- setting's default, for before any trader was opened, is declared by the engine. The module is a listener and
-- publishes nothing to call.
local GM = GuildMarket
local Signal = GM.Signal
local TradingHouse = GM.TradingHouse
local Dealings = GM.Dealings
local Settings = GM.Settings

local Rule = {}

Signal.On("trader opened", function()
  local keep = Dealings.Keep()
  if keep then
    Settings.Set("keep", keep)
  end
end)

GM.Rule = Rule
