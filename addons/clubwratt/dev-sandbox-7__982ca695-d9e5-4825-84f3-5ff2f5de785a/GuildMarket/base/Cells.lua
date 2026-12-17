-- Cells: the words of a listing's and an item's facts as every page's cell shows them, one function a fact, so a
-- fact reads the same, in one form and one colour, on the item pages, the card, the Market and its list rows, a
-- guild's Listings, his trades, Create Listing and the tooltip (pages-bar-design 3.1). Below the features, since one
-- feature never uses another's module: each takes plain values and knows no fact (a caller hands in what the facts
-- say, such as whether a listing is likely still there: facts/Still). Each makes the one text it returns and nothing
-- else; the colours are Colours'.
--
--   Cells.Level(level)               a gear level's word: "Level 50", "CP 160"; "" for none (nil, 0) or a rank not
--                                    answered yet (a subtype standing in: RANK_MOST and over)
--   Cells.Age(put, now)              how long a listing has been up, compact, in the colour of its age band
--                                    (Colours.Up: green under a day, orange from a week, red from two); "" where
--                                    its put-up is not known (0)
--   Cells.Price(each, stack, price)  "600 (1,000) / 1.2K": for one, the stack where more than one, the Fair Price
--                                    after " / " where there is one; with no listing (each 0) a dim "-" before it
--   Cells.Profit(total, margin, price)   "1.2K +12K": what the stack costs, then the margin signed, in the deal gold
--                                    above 0, dim below; the cost alone with no Fair Price; "" with no listing
--   Cells.Percent(percent, deal, price)  "31%", in the deal gold for a deal (deal 1); "" with no Fair Price
--   Cells.Seen(at, now, fresh)       how long since a listing was last seen standing, compact, in the colour of
--                                    that age as the Scans colour a read's (Colours.Seen: green under 6 hours,
--                                    orange under 3 days, red from 3 days); faded where it is more likely gone than
--                                    not (`fresh` false: Still.There), as the Relevant filter hides it; "" for 0
--   Cells.Ago(at, now, fresh)        the same in a line of words ("3h ago", "just now"), in the same colour: the
--                                    card's and Create Listing's "seen ... ago", a listing's "Scanned ... ago"
--   Cells.Tier(tier)                 the Sells word of a tier (engine/rule/Pace: 6 under an hour ... 1 beyond two
--                                    weeks): "minutes", "hours", "day", "week", "2 wk", "month"; "" for 0
--   Cells.Sells(tier)                the Sells cell: that word in the deal gold at a day or faster
local GM = GuildMarket
local Text = GM.Text
local Colours = GM.Colours

local Cells = {}

local TIERS = { [0] = "", "month", "2 wk", "week", "day", "hours", "minutes" }
local DAY_TIER = 4
local RANK_MOST = 1160          -- a rank at or past this is a subtype standing in until the game's answer comes

function Cells.Level(level)
  if not level or level <= 0 or level >= RANK_MOST then
    return ""
  elseif level > 1000 then
    return "CP " .. Text.Whole(level - 1000)
  end
  return "Level " .. Text.Whole(level)
end

function Cells.Age(put, now)
  if put <= 0 then
    return ""
  end
  return Colours.Up(Text.Span(now - put), now - put)
end

function Cells.Price(each, stack, price)
  if each <= 0 then                       -- no listing stands (a Shopping List row): the Fair Price alone
    return Colours.Dim("-") .. (price > 0 and " / " .. Text.Gold(price) or "")
  end
  local text = Text.Gold(each)
  if stack > 1 then
    text = text .. " (" .. Text.Count(stack) .. ")"
  end
  if price > 0 then
    return text .. " / " .. Text.Gold(price)
  end
  return text
end

function Cells.Profit(total, margin, price)
  if total <= 0 then                      -- no listing stands: nothing to buy
    return ""
  elseif price <= 0 then
    return Text.Gold(total)
  end
  return Text.Gold(total) .. " " .. Colours.Signed(Text.SignedGold(margin))
end

function Cells.Percent(percent, deal, price)
  if price <= 0 then
    return ""
  end
  return Colours.Deal(Text.Percent(percent), deal == 1)
end

function Cells.Seen(at, now, fresh)
  if at <= 0 then
    return ""
  end
  return Colours.Seen(Text.Span(now - at), now - at, not fresh)
end

function Cells.Ago(at, now, fresh)
  if at <= 0 then
    return ""
  end
  return Colours.Seen(Text.Ago(now - at), now - at, not fresh)
end

function Cells.Tier(tier)
  return TIERS[tier] or ""
end

function Cells.Sells(tier)
  return Colours.Deal(TIERS[tier] or "", tier >= DAY_TIER)
end

GM.Cells = Cells
