-- Rule: what a seller keeps of a sale after the listing fee and the trader's cut, read from the game each time a
-- trader opens and kept as the setting "keep" (Settings.Set), which the deal rule and Create Listing read. The
-- setting's default, for before any trader was opened, is declared by the engine.
--
--   Rule.Keep() -> share       the share read at the trader open now (0 to 1); nothing where none is open or the
--                              game gives none
local GM = GuildMarket
local Signal = GM.Signal
local TradingHouse = GM.TradingHouse
local Settings = GM.Settings

local Rule = {}

function Rule.Keep()
  return TradingHouse.Open() and TradingHouse.Keep() or nil
end

Signal.On("trader opened", function()
  local keep = TradingHouse.Keep()
  if keep then
    Settings.Set("keep", keep)
  end
end)

GM.Rule = Rule
