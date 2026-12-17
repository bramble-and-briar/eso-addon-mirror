-- ItemWords: how the item pages and the card word what only they show, so a figure reads the same on each. The
-- facts every page shows (Age, Price, Profit, %, Seen, Sells, a gear's level) are worded by base/Cells, one function
-- a fact. Each function makes the one text it returns and nothing else; a cell calls them as its row comes into sight.
--
--   ItemWords.Name(item, level)      the item's name, for gear with its level's word (Cells.Level) in brackets after it
--   ItemWords.Against(each, price)   a price for one against the Fair Price, a signed whole percent: "+12%" in the
--                                    deals' gold above it, "-8%" grey below, "0%"; "" where there is no Fair Price
--   ItemWords.Mark(conf)             " <check mark><figure>", painted by its band; "" for 0
--   ItemWords.Fair(price, conf)      "Fair Price: <gold> <mark>"; nil where there is no Fair Price
--   ItemWords.Guild(trader)          the trader's guild's name; "" where the trader is not known
--   ItemWords.GuildCell(trader)      that name as a cell shows it: in the busy colour where the trader is busy
--                                    (Colours.Busy by TraderTable.Busy, as the Scans' Sold/Day)
--   ItemWords.Yours(name)            a guild's name marked his own: "<name> (yours)"; "Yours" for no name
--   ItemWords.Read(at, scanned, ends, now)  the words beside a listing of his own on when his list was made:
--                                    "Your Listings at this guild read 2h ago, 12d left", or for one a scan of the
--                                    trader made, "Your listings at this guild seen by a scan 2h ago, 12d left";
--                                    "Your Listings at this guild not read yet, 12d left" for 0; the age in the
--                                    colour of how long ago it was read (Cells.Ago, as his listing's Seen)
-- Every colour is chosen by Colours, the one rule of an item row's look on every page.
local GM = GuildMarket
local Text = GM.Text
local Colours = GM.Colours
local Items = GM.Items
local Traders = GM.Traders
local Cells = GM.Cells
local TraderTable = GM.TraderTable

local ItemWords = {}

local CHECK = "|t32:32:EsoUI/Art/Miscellaneous/check_icon_32.dds:inheritcolor|t"

function ItemWords.Name(item, level)
  local name = Items.Name(item) or ""
  if Items.Sort(item) == Items.GEAR then
    local word = Cells.Level(level)
    if word ~= "" then
      return name .. " (" .. word .. ")"
    end
  end
  return name
end

function ItemWords.Against(each, price)
  if price <= 0 then
    return ""
  end
  local percent = Text.Round(100 * (each - price) / price)
  local text = Text.Percent(percent)
  return Colours.Signed(percent > 0 and "+" .. text or text)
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

function ItemWords.GuildCell(trader)
  return Colours.Busy(ItemWords.Guild(trader), trader ~= nil and trader >= 1 and TraderTable.Busy(trader) == true)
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
    return "Your listings at this guild seen by a scan " .. Cells.Ago(at, now, true) .. ", " .. left
  end
  return "Your Listings at this guild read " .. Cells.Ago(at, now, true) .. ", " .. left
end

GM.ItemWords = ItemWords
