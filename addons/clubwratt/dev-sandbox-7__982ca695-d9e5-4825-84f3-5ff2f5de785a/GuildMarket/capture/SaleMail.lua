-- SaleMail: a sale of his booked from its mail, ahead of the guild's history (James, 2026-12-18: "show for pending
-- and waiting for a fill to happen ... after I had some completed listings that I got from my mailbox, it took a
-- while for that page to update"). A sale's mail names no listing, only the gold (game/Mail), so it is a sale of the
-- one listing of his lists (facts/Own) whose sale brings that gold (Mail.Brings), up before the mail came and not
-- ended by then. His console's three sale mails each fit exactly one listing (console.log 114416-114588). Several
-- alike listings (one guild, item, units and price) are one fit; listings of two such kinds are none, since the mail
-- does not say which (one item's two kinds are two). The k-th mail of one fit within Trades.MATCH_S of the others is its k-th sale there
-- (Trades.FromMail). A mail older than one of his lists books nothing: the listing it is of may be gone from that list, and
-- the guild's history tells it. Two alike listings sold minutes apart are two sales, and a mail read again books nothing.
-- The sale is booked as the journal's own (capture/Journal), so the listing leaves his list as a history's sale
-- does (capture/Own) and the Trades page shows it, Pending until the history's sale fills it in.
--
-- At each "mail came", one line in the log's `capture` area for each mail booked and each that two or more kinds of
-- listing fit: "a sale of his from its mail: <name> x<units> for <price> at guild <id>, <age> ago", "a sale's mail of
-- <gold>: <n> of his listings fit it: none booked". Nothing for a mail no listing fits (most: older sales, whose
-- listings left his lists already) or one booked before.
local GM = GuildMarket
local Clock = GM.Clock
local Text = GM.Text
local Log = GM.Log
local Signal = GM.Signal
local Saved = GM.Saved
local Items = GM.Items
local Own = GM.Own
local Mail = GM.Mail
local Trades = GM.Trades
local Listed = GM.Listed

local SaleMail = {}

local MINUTE_S = 60                     -- (when a list was made is kept to the minute)
local gold, time, guilds = {}, {}, {}
-- The sale mails of the walk before, and those of earlier walks of this UI load that are held no more (he took their gold): a
-- sale one of them told of is kept, and is not the sale of a mail that came since.
local before = { n = 0, gold = {}, time = {} }
local gone = { n = 0, gold = {}, time = {} }
local AGE_S = 2                         -- (a mail's time is made of its age: a second or two either way)
local brings = {}                       -- Mail.Brings by price, for one walk
-- The first listing that fits a mail: its guild, item, kind, units and price; `fits` how many listings fit, `kinds`
-- whether they are of more than one kind.
local fit = { guild = 0, item = 0, kind = 0, units = 0, price = 0, fits = 0, kinds = false }

local function Brings(price)
  local b = brings[price]
  if b == nil then
    b = Mail.Brings(price) or false
    brings[price] = b
  end
  return b
end

-- Whether a sale at that price brings the gold sought (`money` below).
local money = 0

local function Pays(price)
  return Brings(price) == money
end

-- The listings that fit a sale's mail of `money` that came at `came`: how many, and whether of one kind.
local function Fit(came)
  fit.fits, fit.kinds = 0, false
  local run = Listed.RUN_S
  for g = 1, Own.Guilds(guilds) do
    local guildId = guilds[g]
    for i = 1, Own.Open(guildId) do
      local item, kind, stack, price, ends = Own.Read(i)
      item = Items.Into(item)
      if Brings(price) == money and ends - run <= came and ends >= came then
        if fit.fits == 0 then
          fit.guild, fit.item, fit.kind, fit.units, fit.price = guildId, item, kind, stack, price
        elseif fit.guild ~= guildId or fit.item ~= item or fit.kind ~= kind or fit.units ~= stack or fit.price ~= price then
          fit.kinds = true
        end
        fit.fits = fit.fits + 1
      end
    end
  end
  return fit.fits, fit.kinds
end

-- Whether one of his lists was made anew since the mail came: what it told of may have left that list already, and a listing
-- still up that brings the same gold is then no proof of a sale. (Own.Made: also a list that reads as not current since.)
local function Since(came)
  for g = 1, Own.Guilds(guilds) do
    if Own.Made(guilds[g]) + MINUTE_S > came then
      return true
    end
  end
  return false
end

-- How many of the walk's mails before the m-th are of the same gold within `within` seconds of it, by the minute, plus one.
local function Ordinal(n, m, within)
  local k = 1
  for j = 1, n do
    if j ~= m and gold[j] == gold[m] and math.abs(time[j] - time[j] % 60 - (time[m] - time[m] % 60)) <= within
        and (time[j] < time[m] or time[j] == time[m] and j > m) then
      k = k + 1
    end
  end
  for j = 1, gone.n do
    if gone.gold[j] == gold[m] and gone.time[j] <= time[m]
        and time[m] - time[m] % 60 - (gone.time[j] - gone.time[j] % 60) <= within then
      k = k + 1
    end
  end
  return k
end

-- Whether one of the list's mails, not taken before, is of that gold and time; it is taken.
local function Among(list, n, itsGold, itsTime)
  for j = 1, n do
    if list.gold[j] == itsGold and math.abs(list.time[j] - itsTime) <= AGE_S then
      list.gold[j] = false
      return true
    end
  end
  return false
end

-- The walk's n mails held to those of the walk before: those held no more are noted as gone, and one there again is not.
local function Gone(n)
  local now = { gold = {}, time = time }
  for m = 1, n do
    now.gold[m] = gold[m]
    if Among(gone, gone.n, gold[m], time[m]) then
      local kept = 0
      for j = 1, gone.n do
        if gone.gold[j] then
          kept = kept + 1
          gone.gold[kept], gone.time[kept] = gone.gold[j], gone.time[j]
        end
      end
      gone.n = kept
    end
  end
  for j = 1, before.n do
    if not Among(now, n, before.gold[j], before.time[j]) then
      gone.n = gone.n + 1
      gone.gold[gone.n], gone.time[gone.n] = before.gold[j], before.time[j]
    end
  end
  for m = 1, n do
    before.gold[m], before.time[m] = gold[m], time[m]
  end
  before.n = n
end

local order = {}                        -- a walk's mails, the oldest first

local function Older(a, b)
  return time[a] < time[b] or time[a] == time[b] and a > b
end

local function Came()
  local n = Mail.Sales(gold, time)
  local now, booked = Clock.Seconds(), 0
  Gone(n)
  for k in pairs(brings) do
    brings[k] = nil
  end
  -- (the oldest first, so that of two alike the first sold is the first booked)
  for m = 1, n do
    order[m] = m
  end
  for m = n + 1, #order do
    order[m] = nil
  end
  table.sort(order, Older)
  for at = 1, n do
    local m = order[at]
    money = gold[m]
    local fits, kinds = Fit(time[m])
    local k = fits > 0 and Ordinal(n, m, Trades.MATCH_S) or 0
    -- (as many sales of that gold are kept as mails came of it: it is one of those, whatever still fits it. Or one of its very
    -- minute is: a sale booked from a mail has the mail's. An earlier mail of that gold may stand unbooked beside it)
    local known = fits > 0 and (Trades.SoldFor(time[m], Pays) >= k or Trades.SoldFor(time[m], Pays, 0) >= Ordinal(n, m, 0))
    if fits > 0 and not kinds and not known and not Since(time[m]) then
      local kept = Trades.FromMail(fit.guild, fit.item, fit.kind, fit.units, fit.price, time[m], k)
      if kept == "written" then
        booked = booked + 1
        Log.Add("capture C12", "a sale of his from its mail: %s x%s for %s at guild %s, %s ago", Items.Name(fit.item)
          or "an item", fit.units, Text.Count(fit.price), fit.guild, Text.Span(now - time[m]))
      end
    elseif kinds and not known then
      Log.Once("sale mail " .. tostring(time[m]) .. " " .. tostring(gold[m]), "capture C12",
        "a sale's mail of %s: %s of his listings fit it: none booked", Text.Count(gold[m]), fits)
    end
  end
  if booked > 0 then
    Saved.Flush()
  end
end

Signal.On("mail came", Came)

GM.SaleMail = SaleMail
