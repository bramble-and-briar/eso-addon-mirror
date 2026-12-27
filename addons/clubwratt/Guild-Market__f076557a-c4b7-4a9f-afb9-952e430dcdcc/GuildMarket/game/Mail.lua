-- Mail: the one place the add-on reads his mail. It reads the headers the game holds and nothing more: it asks the
-- game for no mail, opens none and takes nothing from one. A sale's mail, as his console showed it (console-facts,
-- Guild trader, 2026-12-18): a system mail from the guild store with no item and the gold of the price less the
-- store's cut; it names no listing, item or guild unopened.
--
--   "mail came"              told as the inbox the game holds changes (its EVENT_MAIL_INBOX_UPDATE)
--   Mail.Sales(gold, time) -> n   fills gold[i] and time[i] (when it came: seconds) for each mail of a sale the game
--                            holds: a system mail, not from customer service, not returned, with gold, no item and
--                            nothing to pay; in the game's order, at most MOST
--   Mail.Brings(price) -> gold   what a sale at `price` puts in its mail: the price less the store's cut, as the game
--                            works it out (GetTradingHousePostPriceInfo); nil where the game does not say
--   Mail.MOST                200
local GM = GuildMarket
local Clock = GM.Clock
local Signal = GM.Signal
local Events = GM.Events

local Mail = {}

Mail.MOST = 200
local WALK_MOST = 1000            -- mails walked at the most, whatever the game answers
Signal.Declare("mail came")

function Mail.Sales(gold, time)
  local now, n, walked = Clock.Seconds(), 0, 0
  local ok, mailId = pcall(GetNextMailId, nil)
  while ok and mailId and n < Mail.MOST and walked < WALK_MOST do
    walked = walked + 1
    local _, _, _, _, _, system, cs, returned, items, money, cod, _, age = GetMailItemInfo(mailId)
    if system and not cs and not returned and (items or 0) == 0 and (money or 0) > 0 and (cod or 0) == 0 then
      n = n + 1
      gold[n], time[n] = money, now - (age or 0)
    end
    ok, mailId = pcall(GetNextMailId, mailId)
  end
  return n
end

function Mail.Brings(price)
  local ok, _, cut = pcall(GetTradingHousePostPriceInfo, price)
  return ok and type(cut) == "number" and price - cut or nil
end

Events.On(EVENT_MAIL_INBOX_UPDATE, "mail came", function()
  Signal.Emit("mail came")
end)

GM.Mail = Mail
