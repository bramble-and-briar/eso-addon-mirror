-- SaleMail: a sale of his booked from its mail, ahead of the guild's history (James, 2026-12-18: "show for pending
-- and waiting for a fill to happen ... after I had some completed listings that I got from my mailbox, it took a
-- while for that page to update"). A sale's mail names no listing, only the gold (game/Mail), so it is a sale of the
-- one listing of his lists (facts/Own) whose sale brings that gold (Mail.Brings), up before the mail came and not
-- ended by then. His console's three sale mails each fit exactly one listing (console.log 114416-114588). Several
-- alike listings (one guild, item, units and price) are one fit; listings of two such kinds are none, since the mail
-- does not say which. The k-th mail of one fit within Trades.MATCH_S of the others is its k-th sale there
-- (Trades.FromMail): two alike listings sold minutes apart are two sales, and a mail read again books nothing.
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

local gold, time, guilds = {}, {}, {}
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

-- The listings that fit a sale's mail of `money` that came at `came`: how many, and whether of one kind.
local function Fit(money, came)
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
        elseif fit.guild ~= guildId or fit.item ~= item or fit.units ~= stack or fit.price ~= price then
          fit.kinds = true
        end
        fit.fits = fit.fits + 1
      end
    end
  end
  return fit.fits, fit.kinds
end

-- How many of the walk's mails before the m-th are of the same gold within Trades.MATCH_S of it, plus one.
local function Ordinal(n, m)
  local k = 1
  for j = 1, n do
    if j ~= m and gold[j] == gold[m] and math.abs(time[j] - time[m]) <= Trades.MATCH_S
        and (time[j] < time[m] or time[j] == time[m] and j > m) then
      k = k + 1
    end
  end
  return k
end

local function Came()
  local n = Mail.Sales(gold, time)
  local now, booked = Clock.Seconds(), 0
  for k in pairs(brings) do
    brings[k] = nil
  end
  for m = 1, n do
    local fits, kinds = Fit(gold[m], time[m])
    if fits > 0 and not kinds then
      local kept = Trades.FromMail(fit.guild, fit.item, fit.kind, fit.units, fit.price, time[m], Ordinal(n, m))
      if kept == "written" then
        booked = booked + 1
        Log.Add("capture C12", "a sale of his from its mail: %s x%s for %s at guild %s, %s ago", Items.Name(fit.item)
          or "an item", fit.units, Text.Count(fit.price), fit.guild, Text.Span(now - time[m]))
      end
    elseif kinds then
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
