-- TraderWords: the words beside a trader's row of the Scans on what its Sold/Day rests on, by where the figure came
-- from (TraderTable.Source), and what gives one where it has none, so "not enough yet" reads apart from a fault and
-- each kind of figure says what it is: measured by his full scans ("~"), at least what his scans stopped early found
-- ("+"), a guess from its town ("?"), or none shown.
--
--   TraderWords.Rests(trader, estimate, source, rate) -> text or nil
--                        estimate: its Sold/Day as shown (nil where none); source: TraderTable.Source's; rate: his
--                        guild's real rate where it has one. Nil only for his guild with a rate and no estimate
--   TraderWords.Before(trader, whole, now) -> true or false
--                        whether its last full scan (`whole`) is to be said to be of before this week's change of
--                        traders: it is, and its guild moved or where it stands is not known (a guild that kept its
--                        place keeps its scans: James, "Guilds that stayed in the same district should keep their
--                        numbers")
local GM = GuildMarket
local Text = GM.Text
local Traders = GM.Traders
local Stands = GM.Stands
local TraderTable = GM.TraderTable
local TraderOpen = GM.TraderOpen

local TraderWords = {}

local MEASURED, ATLEAST, GUESSED, RANKED = TraderTable.MEASURED, TraderTable.ATLEAST, TraderTable.GUESSED,
  TraderTable.RANKED

function TraderWords.Before(trader, whole, now)
  local began = Stands.Began(now)
  return began ~= nil and whole > 0 and whole < began and not TraderTable.Kept(trader)
end

-- What gives the trader a figure of its own.
local function Next(trader, whole, now)
  if whole <= 0 then
    return "A full scan gives the store's size, and a guess from its town."
  end
  return TraderWords.Before(trader, whole, now)
    and "Two full scans this week, over 2 hours apart, give its own estimate of what it sells a day."
    or "One more full scan, over 2 hours after the last, gives its own estimate of what it sells a day."
end

local function Measured(trader, estimate, now)
  local hours, pairs = TraderTable.Basis(trader)
  local raised = TraderTable.Raised(trader)
  local newest = Traders.Line(trader, 1)
  local basis = pairs == 1 and "two full scans about %s hours apart" or "its full scans over %s hours"
  return Text.Format("About %s of its listings sell a day: an estimate from " .. basis .. ", the newest %s ago%s.",
    Text.Gold(estimate), Text.Whole(hours), Text.Span(now - newest),
    raised and ", with what scans stopped early found gone since" or "")
end

-- The figure that lost to the one shown, on the same footing (its district's scale), in words; "" where none.
local function Other(trader, words)
  local figure, scale = TraderTable.Other(trader), select(2, TraderTable.Sold(trader))
  return figure and Text.Format(words, Text.Gold(figure * (scale or 1))) or ""
end

local function AtLeast(trader, estimate, whole, now)
  local _, from, at = TraderOpen.Of(trader)      -- (the figure's own span: Open's is its watch hours')
  return Text.Format("At least %s of its listings sell a day: what scans stopped early found gone in %s hours since "
    .. "its %s, counted one for one; they reach only its newest listings.%s %s", Text.Gold(estimate),
    Text.Whole((at - from) / 3600), whole > 0 and "last full scan" or "first scan",
    Other(trader, " A guess from its town, under it, is %s a day."), Next(trader, whole, now))
end

local function Guessed(trader, estimate, whole, now)
  local _, entries = TraderTable.Town(trader)
  local _, _, listings = Traders.Info(trader)
  return Text.Format("A guess, about %s a day: the median of what %s measured trader(s) of %s sell a listing, times "
    .. "its %s listings; it may be twice off.%s %s", Text.Gold(estimate), Text.Count(entries or 0),
    Traders.Place(trader) or "its town", Text.Count(listings),
    Other(trader, " Scans stopped early found at least %s a day, under it."), Next(trader, whole, now))
end

local function Ranked(trader, whole, now)
  local _, _, listings = Traders.Info(trader)
  local place = Stands.Place((Traders.Guild(trader)), now)
  local why = place and Text.Format("No other trader of %s is measured yet", place)
    or "Where it stands this week is not known, so there is no town to guess from"
  return Text.Format("%s: prices take it as busy as its %s listings make it among every town's traders. %s", why,
    Text.Count(listings), place and "Two full scans of any trader there, over 2 hours apart, give every trader "
    .. "there a guess." or Next(trader, whole, now))
end

function TraderWords.Rests(trader, estimate, source, rate)
  local now = GM.Clock.Seconds()
  local whole = Traders.Info(trader)
  if source == MEASURED and estimate then
    return Measured(trader, estimate, now)
  elseif source == ATLEAST and estimate then
    return AtLeast(trader, estimate, whole, now)
  elseif source == GUESSED and estimate then
    return Guessed(trader, estimate, whole, now)
  elseif rate then
    return nil
  elseif source == RANKED then
    return Ranked(trader, whole, now)
  end
  return Next(trader, whole, now)
end

GM.TraderWords = TraderWords
