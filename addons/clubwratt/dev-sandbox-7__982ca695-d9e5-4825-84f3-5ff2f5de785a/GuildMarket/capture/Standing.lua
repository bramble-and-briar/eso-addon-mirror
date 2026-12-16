-- Standing: where his guilds' sales history and TSC Price Fetcher's prices stand, in a player's words, and what he
-- can do next: the Scans' two status lines and /gm status say them, and nothing else words them. The sales history's words are the history reader's own, the ones the bar shows while sales are read.
--
--   Standing.Sales()    the sales history: HistoryReader.Status() (how many of his guilds are fully scanned), or
--                       that he is in no guild
--   Standing.Prices()   TSC's prices, from three facts: a scan of TSC's table under way (Copying.Walking), the
--                       one kept and when it was taken (Outside.Copy), and whether TSC is loaded (Tsc.State).
--                       Their age wherever a scan is kept, orange from a week (OLD_S) and "2w" and red from two
--                       (VERY_OLD_S); then helper words in exactly three cases, the first that holds (James,
--                       2026-12-12: "it should show the age: 8d eg in orange if older than a week and 2w in red if
--                       older than two weeks, those are when it should show. Else if never scanned, else its still
--                       enabled and the scan is done, it can be disabled"): the scan a week old or more, how to scan
--                       again (with TSC on a reload scans anew, capture's Copying); none scanned, how to scan; TSC
--                       on and the scan done, that TSC can now be turned off to free add-on memory (the Scans' band
--                       shows the memory itself). Otherwise, TSC off and a scan under a week old, the age alone.
--                       Each case's words fit the band's line, in the band's one shape: a label, a colon, the
--                       value, no period, and short helper words in parentheses after (James, 2026-12-12: "TSC
--                       scanned: 19h ago" / "Use that format, no period. Put concise helper text in parenthesis
--                       after if warranted"): "TSC scanned: 8d ago (reload to scan again)". A player reads
--                       "scan", never "copy" (James, 2026-12-11: "Use "scan" not "copy" terminology when it
--                       comes to TSC stuff I dont want it to come across as stealinf but rather enhancing")
--   Standing.MOVED      "standing moved": a fact of Prices moved (a scan of TSC's table began or ended, or a new
--                       one was kept). That scan is a job of the scheduler, which the bar shows as it begins and
--                       ends, so the two facts are looked at as the bar changes ("work shown"); a look makes no
--                       table and no text, and the signal is told only where one moved
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Colours = GM.Colours
local Signal = GM.Signal
local Tsc = GM.Tsc
local Outside = GM.Outside
local Copying = GM.Copying
local HistoryReader = GM.HistoryReader

local Standing = {}

Standing.MOVED = "standing moved"
Signal.Declare(Standing.MOVED)

local NAME = "TSC Price Fetcher"
local OLD_S, VERY_OLD_S = 7 * 86400, 14 * 86400

function Standing.Sales()
  return HistoryReader.Status() or "Guild sales: none (you are in no guild)"
end

local LABEL = "TSC scanned: "

function Standing.Prices()
  if Copying.Walking() then
    return LABEL .. "scanning now"
  end
  local on = Tsc.State() ~= "absent"
  local items, _, at = Outside.Copy()
  if not items then
    return LABEL .. (on and "never (it scans while " .. NAME .. " is on)" or "never (turn on " .. NAME .. " and reload)")
  end
  local age = Clock.Seconds() - at
  local scanned = LABEL .. (age >= VERY_OLD_S and Colours.Danger(Text.Long(age) .. " ago")
    or age >= OLD_S and Colours.Warning(Text.Ago(age)) or Text.Ago(age))
  if age >= OLD_S then
    return scanned .. (on and " (reload to scan again)" or " (turn on " .. NAME .. " and reload to scan again)")
  elseif on then
    return scanned .. " (" .. NAME .. " can now be turned off)"
  end
  return scanned
end

local walking, kept = false, nil

Signal.On("work shown", function()
  local now = Copying.Walking()
  local _, _, at = Outside.Copy()
  if now ~= walking or at ~= kept then
    walking, kept = now, at
    Signal.Emit(Standing.MOVED)
  end
end)

GM.Standing = Standing
