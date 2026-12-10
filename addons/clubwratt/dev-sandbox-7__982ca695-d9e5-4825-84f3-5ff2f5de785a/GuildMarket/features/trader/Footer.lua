-- TraderFooter: beside the game's own guild name in the footer of the trader's screen, a pair of a header and its
-- value, as the game's own "GUILD" and the guild's name are laid. Text only while a trader is open: the game's
-- footer is the guild bank's too.
--
--   "LAST SCAN"     "6h"     how long ago it was last read whole; "never" where it never was
-- The age is a bare span, as the Scans page's Full cell shows it (Text.Span: "now" under a minute, then "15m",
-- "6h", "3d"), from facts' own last whole read (Traders.Info). Facts note a read as it ends, so a scan under way is
-- not yet a scan made: the bar says it runs. (How long ago it was read at all is not shown here: at a trader he
-- walked up to the add-on reads the store at once, so it would always say "now". The Scans page's Updated has it.)
--
-- It is written again as the game writes the guild's name (its scene begins to show; another guild's store is
-- chosen), as a trader opens, and as a scan ends and a read ends.
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Signal = GM.Signal
local TradingHouse = GM.TradingHouse
local Traders = GM.Traders
local Stock = GM.TraderStock

local TraderFooter = {}

local SCAN = "LAST SCAN"

local function Write()
  local guildId = TradingHouse.Open()
  if not guildId then
    return Stock.Footer("", "", "")
  end
  local trader = Traders.Number(guildId)
  local whole = trader and Traders.Info(trader) or 0
  Stock.Footer(SCAN, whole > 0 and Text.Span(Clock.Seconds() - whole) or "never", "")
end

Stock.OnFooter(Write)
Signal.On("trader opened", Write)
Signal.On("trader left", Write)
Signal.On("scan ended", Write)
Signal.On("read ended", Write)

GM.TraderFooter = TraderFooter
