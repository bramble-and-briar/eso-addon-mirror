-- ItemWords: how the item pages and the card word the figures they are handed, so a figure reads the same on each.
-- Each function makes the one text it returns and nothing else; a cell calls them as its row comes into sight.
--
--   ItemWords.GOLD, OFF, DEAL, DIM, GREEN   the colours (TSC Price Fetcher's gold, the deals' gold, grey, green)
--   ItemWords.Level(level)           a gear level's word: "Level 50", "CP 160"; "" for none or one not answered yet
--   ItemWords.Name(item, level)      the item's name, for gear with its level's word in brackets after it
--   ItemWords.Price(each, stack, price)    "600 (100) / 1.2K": for one, the stack where more than one, the Fair
--                                    Price after " / " where there is one
--   ItemWords.Profit(total, margin, price) "1.2K +12K": what the stack costs, then the margin signed, in the deals'
--                                    gold above 0, grey below; the cost alone where there is no Fair Price
--   ItemWords.Percent(percent, deal, price)  "31%", in the deals' gold for a deal; "" where there is no Fair Price
--   ItemWords.Seen(at, now)          how long since, compact; green within half an hour, grey past a day; "" for 0
--   ItemWords.Tier(tier)             the Sells word: "minutes", "hours", "day", "week", "2 wk", "month"; "" for 0
--   ItemWords.Sells(tier)            that word in the deals' gold at a day or faster
--   ItemWords.Mark(conf)             " <check mark><figure>", painted by its band; "" for 0
--   ItemWords.Fair(price, conf)      "Fair Price: <gold> <mark>"; nil where there is no Fair Price
--   ItemWords.Guild(trader)          the trader's guild's name; "" where the trader is not known
local GM = GuildMarket
local Text = GM.Text
local Items = GM.Items
local Traders = GM.Traders

local ItemWords = {}

local GOLD, OFF, DEAL, DIM, GREEN = "|cDBC14D", "|r", "|cFFD640", "|c999999", "|c2EC40D"
ItemWords.GOLD, ItemWords.OFF, ItemWords.DEAL, ItemWords.DIM, ItemWords.GREEN = GOLD, OFF, DEAL, DIM, GREEN

local CHECK = "|t32:32:EsoUI/Art/Miscellaneous/check_icon_32.dds:inheritcolor|t"
local BANDS = { { 40, GREEN }, { 70, "|c3B91FF" }, { 90, "|cA12EF7" } }
local TIERS = { "month", "2 wk", "week", "day", "hours", "minutes" }
local DAY_TIER = 4
local RANK_MOST = 1160          -- a rank at or past this is a subtype standing in until the game's answer comes
local FRESH_S, STALE_S = 30 * 60, 24 * 3600

function ItemWords.Level(level)
  if level <= 0 or level >= RANK_MOST then
    return ""
  elseif level > 1000 then
    return "CP " .. Text.Whole(level - 1000)
  end
  return "Level " .. Text.Whole(level)
end

function ItemWords.Name(item, level)
  local name = Items.Name(item) or ""
  if Items.Sort(item) == Items.GEAR then
    local word = ItemWords.Level(level or 0)
    if word ~= "" then
      return name .. " (" .. word .. ")"
    end
  end
  return name
end

function ItemWords.Price(each, stack, price)
  local text = Text.Gold(each)
  if stack > 1 then
    text = text .. " (" .. Text.Whole(stack) .. ")"
  end
  if price > 0 then
    return text .. " / " .. Text.Gold(price)
  end
  return text
end

function ItemWords.Profit(total, margin, price)
  if price <= 0 then
    return Text.Gold(total)
  end
  local signed = Text.SignedGold(margin)
  if signed ~= "0" and margin > 0 then
    signed = DEAL .. signed .. OFF
  elseif signed ~= "0" and margin < 0 then
    signed = DIM .. signed .. OFF
  end
  return Text.Gold(total) .. " " .. signed
end

function ItemWords.Percent(percent, deal, price)
  if price <= 0 then
    return ""
  end
  if deal == 1 then
    return DEAL .. Text.Percent(percent) .. OFF
  end
  return Text.Percent(percent)
end

function ItemWords.Seen(at, now)
  if at <= 0 then
    return ""
  end
  local span = Text.Span(now - at)
  if now - at <= FRESH_S then
    return GREEN .. span .. OFF
  elseif now - at > STALE_S then
    return DIM .. span .. OFF
  end
  return span
end

function ItemWords.Tier(tier)
  return TIERS[tier] or ""
end

function ItemWords.Sells(tier)
  local word = TIERS[tier] or ""
  if tier >= DAY_TIER then
    return DEAL .. word .. OFF
  end
  return word
end

function ItemWords.Mark(conf)
  if conf <= 0 then
    return ""
  end
  local mark = CHECK .. Text.Whole(conf)
  for i = #BANDS, 1, -1 do
    if conf >= BANDS[i][1] then
      return " " .. BANDS[i][2] .. mark .. OFF
    end
  end
  return " " .. mark
end

function ItemWords.Fair(price, conf)
  if price <= 0 then
    return nil
  end
  return "Fair Price: " .. GOLD .. Text.Gold(price) .. OFF .. ItemWords.Mark(conf)
end

function ItemWords.Guild(trader)
  if not trader or trader < 1 or trader > Traders.Count() then
    return ""
  end
  local _, name = Traders.Guild(trader)
  return name or ""
end

GM.ItemWords = ItemWords
