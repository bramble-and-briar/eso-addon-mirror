-- TraderFooter: beside the game's own guild name in the footer of the trader's screen, when this trader was last
-- scanned. Text only while a trader is open: the game's footer is the guild bank's too.
--
--   the header   "LAST SCANNED"
--   the value    "3h ago"                          how long ago it was last read whole
--                "3h ago, new listings 5m ago"     and a read since that was not whole (a search's page, a scan
--                                                  stopped short)
--                "5m ago, stopped early"           never read whole: how long ago it was last read at all
--                "never"                           never read
--                and ", scanning now" after any of them while a scan of it runs
-- The two times are facts' own (Traders.Info: the last whole read, the last read of any kind), worded by
-- Text.Ago. Facts note a read as it ends, so a scan under way is not yet a scan made.
--
-- It is written again as the game writes the guild's name (its scene begins to show; another guild's store is
-- chosen), as a trader opens, and as a scan begins or ends and a read ends.
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Signal = GM.Signal
local TradingHouse = GM.TradingHouse
local Traders = GM.Traders
local Scan = GM.Scan
local Stock = GM.TraderStock

local TraderFooter = {}

local HEADER = "LAST SCANNED"

local function Value(guildId, now)
  local trader = Traders.Number(guildId)
  local whole, read = 0, 0
  if trader then
    whole, read = Traders.Info(trader)
  end
  local text = "never"
  if whole > 0 then
    text = Text.Ago(now - whole)
    if read > whole then
      text = text .. ", new listings " .. Text.Ago(now - read)
    end
  elseif read > 0 then
    text = Text.Ago(now - read) .. ", stopped early"
  end
  if Scan.Running() == guildId then
    text = text .. ", scanning now"
  end
  return text
end

local function Write()
  local guildId = TradingHouse.Open()
  if not guildId then
    return Stock.Footer("", "", "")
  end
  Stock.Footer(HEADER, Value(guildId, Clock.Seconds()), "")
end

Stock.OnFooter(Write)
Signal.On("trader opened", Write)
Signal.On("trader left", Write)
Signal.On("scan began", Write)
Signal.On("scan ended", Write)
Signal.On("read ended", Write)
Signal.On("search read", Write)

GM.TraderFooter = TraderFooter
