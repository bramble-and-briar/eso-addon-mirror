-- ItemWords: how the item pages and the card word the figures they are handed, so a figure reads the same on each.
-- Each function makes the one text it returns and nothing else; a cell calls them as its row comes into sight.
--
--   ItemWords.Level(level)           a gear level's word: "Level 50", "CP 160"; "" for none or one not answered yet
--   ItemWords.Name(item, level)      the item's name, for gear with its level's word in brackets after it
--   ItemWords.Price(each, stack, price)    "600 (100) / 1.2K": for one, the stack where more than one, the Fair
--                                    Price after " / " where there is one
--   ItemWords.Profit(total, margin, price) "1.2K +12K": what the stack costs, then the margin signed, in the deals'
--                                    gold above 0, grey below; the cost alone where there is no Fair Price
--   ItemWords.Percent(percent, deal, price)  "31%", in the deals' gold for a deal; "" where there is no Fair Price
--   ItemWords.Seen(at, now)          how long since, compact; green within half an hour, grey past a day; "" for 0
--   ItemWords.Against(each, price)   a price for one against the Fair Price, a signed whole percent: "+12%" in the
--                                    deals' gold above it, "-8%" grey below, "0%"; "" where there is no Fair Price
--   ItemWords.Tier(tier)             the Sells word: "minutes", "hours", "day", "week", "2 wk", "month"; "" for 0
--   ItemWords.Sells(tier)            that word in the deals' gold at a day or faster
--   ItemWords.Mark(conf)             " <check mark><figure>", painted by its band; "" for 0
--   ItemWords.Fair(price, conf)      "Fair Price: <gold> <mark>"; nil where there is no Fair Price
--   ItemWords.Guild(trader)          the trader's guild's name; "" where the trader is not known
--   ItemWords.Yours(name)            a guild's name marked his own: "<name> (yours)"; "Yours" for no name
--   ItemWords.Read(at, scanned, ends, now)  the words beside a listing of his own on when his list was made:
--                                    "Your Listings at this guild read 2h ago, 12d left", or for one a scan of the
--                                    trader made, "Your listings at this guild seen by a scan 2h ago, 12d left";
--                                    "Your Listings at this guild not read yet, 12d left" for 0
-- Every colour is chosen by Colours, the one rule of an item row's look on every page.
local GM = GuildMarket
local Text = GM.Text
local Colours = GM.Colours
local Items = GM.Items
local Traders = GM.Traders

local ItemWords = {}

local CHECK = "|t32:32:EsoUI/Art/Miscellaneous/check_icon_32.dds:inheritcolor|t"
local TIERS = { "month", "2 wk", "week", "day", "hours", "minutes" }
local DAY_TIER = 4
local RANK_MOST = 1160          -- a rank at or past this is a subtype standing in until the game's answer comes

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
  return Text.Gold(total) .. " " .. Colours.Signed(Text.SignedGold(margin))
end

function ItemWords.Percent(percent, deal, price)
  if price <= 0 then
    return ""
  end
  return Colours.Deal(Text.Percent(percent), deal == 1)
end

function ItemWords.Seen(at, now)
  if at <= 0 then
    return ""
  end
  return Colours.Seen(Text.Span(now - at), now - at)
end

function ItemWords.Against(each, price)
  if price <= 0 then
    return ""
  end
  local percent = Text.Round(100 * (each - price) / price)
  local text = Text.Percent(percent)
  return Colours.Signed(percent > 0 and "+" .. text or text)
end

function ItemWords.Tier(tier)
  return TIERS[tier] or ""
end

function ItemWords.Sells(tier)
  return Colours.Deal(TIERS[tier] or "", tier >= DAY_TIER)
end

function ItemWords.Mark(conf)
  if conf <= 0 then
    return ""
  end
  return " " .. Colours.Conf(CHECK .. Text.Whole(conf), conf)
end

function ItemWords.Fair(price, conf)
  if price <= 0 then
    return nil
  end
  return "Fair Price: " .. Colours.Gold(Text.Gold(price)) .. ItemWords.Mark(conf)
end

function ItemWords.Guild(trader)
  if not trader or trader < 1 or trader > Traders.Count() then
    return ""
  end
  local _, name = Traders.Guild(trader)
  return name or ""
end

function ItemWords.Yours(name)
  if name == "" then
    return "Yours"
  end
  return name .. " (yours)"
end

function ItemWords.Read(at, scanned, ends, now)
  local left = Text.Span(ends - now) .. " left"
  if at <= 0 then
    return "Your Listings at this guild not read yet, " .. left
  elseif scanned then
    return "Your listings at this guild seen by a scan " .. Text.Ago(now - at) .. ", " .. left
  end
  return "Your Listings at this guild read " .. Text.Ago(now - at) .. ", " .. left
end

GM.ItemWords = ItemWords
