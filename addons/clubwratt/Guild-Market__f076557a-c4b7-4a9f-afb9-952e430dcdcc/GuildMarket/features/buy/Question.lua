-- BuyQuestion: the words of the buy question and of the alert as a purchase lands, from the facts of one listing.
-- Laid out after the game's own purchase confirmation at a guild trader (tradinghouse_dialogs_gamepad.lua:3-59,
-- en_client.lua SI_GAMEPAD_TRADING_HOUSE_CONFIRM_BUY_*): its title "Purchase", the item's icon and name in its
-- quality's colour with the stack after it as the game writes a stack ("Dreugh Wax (200)",
-- SI_TOOLTIP_ITEM_NAME_WITH_QUANTITY), the price in white with the gold icon (SI_GAMEPAD_TRADING_HOUSE_ITEM_AMOUNT,
-- the icon of ZO_Currency_GetGamepadFormattedCurrencyIcon: currency.lua:460), and its buttons "Buy" and "Cancel"
-- (SI_TRADING_HOUSE_PURCHASE_ITEM_DIALOG_CONFIRM, _CANCEL). Then the add-on's own lines: the price each, the Fair
-- Price and the profit in the Market's words, the seller and the trader, and his gold after the purchase.
--
--   BuyQuestion.TITLE, BuyQuestion.YES, BuyQuestion.NO   "Purchase", "Buy", "Cancel"
--   BuyQuestion.Text(q) -> text      q: { name (worded: Items.Name), quality, icon (a texture or nil), stack, price
--                                    (the whole stack), fair (for one; nil not known), margin, percent (nil where
--                                    not known), seller, guild (the trader's guild name), gold (his, before) }
--   BuyQuestion.Bought(q) -> text    the alert as it lands: "Bought Dreugh Wax (200) for 12,000 gold from @Seller at
--                                    Trader Guild."
local GM = GuildMarket
local Text = GM.Text
local Colours = GM.Colours

local BuyQuestion = {}

BuyQuestion.TITLE, BuyQuestion.YES, BuyQuestion.NO = "Purchase", "Buy", "Cancel"

local GOLD_ICON = "|t24:24:EsoUI/Art/currency/gamepad/gp_gold.dds|t"   -- (en_client.lua:4149's gamepad gold icon)
local ICON_SIZE = 48            -- the game's full-size list icon (ZO_GAMEPAD_DEFAULT_LIST_ENTRY_ICON_FULL_SIZE_DIMENSION)
local WHITE = "|cFFFFFF"

-- The name with its stack after it, as the game writes a stack.
local function Name(q)
  return tostring(q.name) .. (q.stack > 1 and (" (" .. Text.Count(q.stack) .. ")") or "")
end

local function Amount(gold)
  return WHITE .. Text.Count(gold) .. "|r " .. GOLD_ICON
end

local function Label(word)
  return Colours.Dim(word) .. " "
end

function BuyQuestion.Text(q)
  local head = Colours.Quality(Name(q), q.quality)
  if q.icon then
    head = Text.Format("|t%s:%s:%s|t %s", ICON_SIZE, ICON_SIZE, q.icon, head)
  end
  local price = Label("Price") .. Amount(q.price)
  if q.stack > 1 then
    price = price .. "  " .. Text.Gold(q.price / q.stack) .. " each"
  end
  local worth = Label("Fair Price") .. "not known"
  if q.fair and q.fair > 0 then
    worth = Label("Fair Price") .. Text.Gold(q.fair) .. " each"
    if q.margin then
      worth = worth .. "  " .. Label("Profit") .. Colours.Profit(Text.SignedGold(q.margin) .. " (" .. Text.Percent(q.percent)
        .. ")", q.margin, Colours.MADE)
    end
  end
  local after = q.gold - q.price
  local gold = after >= 0 and Label("Your gold after") .. Amount(after)
    or Colours.Danger("Not enough gold: you have " .. Text.Count(q.gold))
  return head .. "\n\n" .. price .. "\n" .. worth .. "\n" .. Label("From") .. tostring(q.seller) .. " at "
    .. tostring(q.guild) .. "\n" .. gold
end

function BuyQuestion.Bought(q)
  return "Bought " .. Name(q) .. " for " .. Text.Count(q.price) .. " gold from " .. tostring(q.seller)
    .. " at " .. tostring(q.guild) .. "."
end

GM.BuyQuestion = BuyQuestion
