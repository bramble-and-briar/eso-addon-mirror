-- CreateListing: what the add-on adds to the game's own Create Listing screen (the specification's section 7):
-- the start price set as a listing begins, rows of figures under the game's Profit, the game's three lines
-- re-signed, and buttons in the screen's own keybind group. Nothing here lists, buys or cancels: the game's own
-- List button posts the listing.
--
-- How it is added. After the add-on's load, post-hooks through Events.Hook (SecurePostHook: the game's calls run
-- first and untouched) on the game's ZO_TradingHouse_CreateListing_Gamepad_BeginCreateListing (a listing begins:
-- its start is set) and on its class ZO_GamepadTradingHouse_CreateListing: SetListingPrice (every price shown,
-- a typed one included: the rows and the signs follow it), InitializeKeybindStripDescriptors (the screen's first
-- showing: the buttons are appended to its group, each only where the game has not taken its key),
-- FocusPriceSelector and UnfocusPriceSelector (the rows stand clear of the price selector while a price is typed)
-- and Hiding (the listing is let go). The rows are controls of the add-on's own, of the game's row template,
-- under the screen's Profit row. Where the class is not there nothing is hooked and nothing said.
--
-- Every figure is the engine's: Figures.Sell(stack, level, quality) for the two starts (Fair Price and Quick Sell,
-- for the stack), Figures.SellAt(price, stack) for the price in the box (its price for one, its wait, those ahead
-- of it, the trend), Figures.Against for it against Low, the outside figure, the guilds' average and the Fair
-- Price, Figures.Find and Figures.Seen for when the cheapest listing was seen, Figures.Level for the outside
-- figure, Sell.Bump for a shoulder's press, Sell.Step for a stick's. The mode used last is kept in Choices
-- ("sell", "quick").
--
--   rows, top to bottom, each only where it has something: Mode (off the start: against the Fair Price), Each,
--   Listed ("Low Price <each> <seen ago>"), Tsc ("TSC Price <each>"), Guild ("Guild avg <each>"), each of these
--   three against its figure ("10% over", "3% under", "level", green at or under), Wait, Ahead, Trend
--   (controls GuildMarket_Sell<name>, children DescriptorLabel and AmountLabel)
--   buttons: tertiary (to the other start), left and right shoulder (the price down or up by bumpPercent of the
--   base), where TSC Price Fetcher's own bumpers are not there; left and right stick on a stack ("-1 Each",
--   "+1 Each": the price for one to the next whole gold down or up)
local GM = GuildMarket
local Text = GM.Text
local Clock = GM.Clock
local Log = GM.Log
local Guard = GM.Guard
local Signal = GM.Signal
local Loop = GM.Loop
local Events = GM.Events
local Choices = GM.Choices
local Settings = GM.Settings
local Items = GM.Items
local Figures = GM.Figures
local Sell = GM.Sell
local Tsc = GM.Tsc

local CreateListing = {}

local TEMPLATE = "ZO_TradingHouse_CreateListing_PriceTemplate"
local ROWS = { "Mode", "Each", "Listed", "Tsc", "Guild", "Wait", "Ahead", "Trend" }
local MODES = { fair = "Fair Price", quick = "Quick Sell" }
local TIERS = { [6] = "minutes", [5] = "hours", [4] = "day", [3] = "week", [2] = "2 wk", [1] = "month" }
local RED, GOLD, GREEN = "FF4040", "FFD640", "2EC40D"
-- The rows' places (the old add-on's, console-proven): every row one pitch under the one above from the top of
-- the screen's container, the add-on's under Profit; while a price is typed, Listing Fee and those under it stand
-- TYPING_ROOM lower, clear of the selector's frame.
local ROW_TOP, ROW_PITCH, ROW_HEIGHT, TYPING_ROOM = 20, 40, 50, 30
-- TSC Price Fetcher sets its own price about 200 ms after a listing begins: a price set by anyone else within this
-- long of the beginning gives way to the start.
local TSC_SETTLE_MS = 1000

local current = { item = nil }
local made = nil
local applying = false
local appended = false

local function Paint(color, text)
  return color and ("|c" .. color .. text .. "|r") or text
end

local function Screen()
  return rawget(_G, "TRADING_HOUSE_CREATE_LISTING_GAMEPAD")
end

local function Showing()
  local scene = rawget(_G, "TRADING_HOUSE_CREATE_LISTING_GAMEPAD_SCENE")
  return scene ~= nil and scene:IsShowing()
end

-- The price for one as the screen writes it: whole, or cut to two decimals.
local function EachText(each)
  local whole = math.floor(each + 1e-6)
  if each - whole < 0.005 then
    return Text.Count(whole)
  end
  local cents = math.floor((each - whole) * 100 + 1e-6)
  return Text.Count(whole) .. "." .. Text.Format("%02.0f", cents)
end

-- What a start is under, in words: "3% Under Fair Price", "At Cheapest Listed", "Same As Fair Price".
local function StartWords(mode)
  if mode == "quick" and current.quick == current.fair then
    return "Same As Fair Price"
  end
  local onPrice = mode == "fair" and current.priced
  local percent = Settings.Get("listPercent")
  if percent <= 0 then
    return onPrice and "At Fair Price" or "At Cheapest Listed"
  end
  return Text.Whole(percent) .. "% Under " .. (onPrice and "Fair Price" or "Listed")
end

local function Apply(screen, price)
  applying = true
  if screen.isInitialized and Showing() then
    screen:SetListingPrice(price)
  else
    screen.listingPrice = price
  end
  applying = false
end

local function Make(screen)
  local parent = screen.listingProfitControl:GetParent()
  made = {}
  for _, name in ipairs(ROWS) do
    local control = CreateControlFromVirtual("GuildMarket_Sell" .. name, parent, TEMPLATE)
    made[name] = { control = control, left = control:GetNamedChild("DescriptorLabel"), right = control:GetNamedChild("AmountLabel") }
    control:SetHidden(true)
  end
  local above = nil
  for _, row in ipairs({ screen.listingPriceControl, screen.listingFeeControl, screen.listingHouseCutControl, screen.listingProfitControl }) do
    row:ClearAnchors()
    row:SetAnchor(TOP, above or parent, TOP, 0, above and ROW_PITCH or ROW_TOP)
    above = row
  end
  screen.listingPriceControl:SetHeight(ROW_HEIGHT)
end

local function Put(texts, name, left, right)
  texts[name] = texts[name] or {}
  texts[name][1], texts[name][2] = left, right
end

-- A price for one against a figure, from the engine's percent: "10% over", "3% under", "level"; green where it is
-- at or under the figure.
local function Against(percent)
  local whole = Text.Round(percent)
  local words = whole == 0 and "level" or (Text.Percent(math.abs(whole)) .. (whole > 0 and " over" or " under"))
  return Paint(percent <= 0 and GREEN or nil, words)
end

-- Off the start: the price against the Fair Price, "3% under Fair Price" or "At Fair Price"; "" with none.
local function AgainstFair(F)
  if F.price <= 0 then
    return ""
  end
  local whole = Text.Round(F.againstFair)
  return whole == 0 and "At Fair Price" or (Text.Percent(math.abs(whole)) .. (whole > 0 and " over" or " under") .. " Fair Price")
end

-- " 1h ago": when the cheapest listing was last seen standing; "" where the record does not hold it.
local function LowSeen(F, now)
  local i = F.lowEach > 0 and Figures.Find(F.lowKind, F.lowTrader, F.lowStack, F.lowTotal)
  return i and (" " .. Text.Ago(now - Figures.Seen(i))) or ""
end

local function Fill(texts, price)
  local now = Clock.Seconds()
  local F = Figures.Of(current.item, now)
  local seen = LowSeen(F, now)
  Figures.Sell(current.stack, current.level, current.quality)
  local _, _, _, _, _, outside, fits = Figures.Level(current.level, current.quality)
  Figures.SellAt(price, current.stack)
  local each = F.sellEach
  Figures.Against(each)
  Put(texts, "Mode", MODES[current.mode], (current.start > 0 and price == current.start) and StartWords(current.mode) or AgainstFair(F))
  Put(texts, "Each", current.stack > 1 and "Price for one" or nil, EachText(each))
  Put(texts, "Listed", F.lowEach > 0 and ("Low Price " .. Text.Gold(F.lowEach) .. seen) or nil, Against(F.againstLow))
  Put(texts, "Tsc", (outside > 0 and fits == 1) and ("TSC Price " .. Text.Gold(outside)) or nil, Against(F.againstOutside))
  Put(texts, "Guild", (F.seen > 0 and F.seenEach > 0) and ("Guild avg " .. Text.Gold(F.seenEach)) or nil, Against(F.againstGuild))
  local paced = F.tierAt > 0 and "Sells in" or nil
  Put(texts, "Wait", paced, paced and (TIERS[F.tierAt] .. " (about " .. Text.Span(F.waitAt * 3600) .. ")") or "")
  Put(texts, "Ahead", paced and "Ahead of it" or nil, F.ahead > 0 and Text.Count(F.ahead) or "none")
  local trend = F.trendKnown ~= 1 and "not known" or F.trend == 0 and "steady"
    or ((F.trend > 0 and "rising " or "falling ") .. Text.Format("%.1f", math.abs(F.trend)) .. "% a day")
  Put(texts, "Trend", paced and "Price trend" or nil, trend)
end

local texts = {}

local function Rows(screen, price)
  if not made then
    if not current.item then
      return
    end
    Make(screen)
  end
  for _, name in ipairs(ROWS) do
    Put(texts, name, nil, "")
  end
  if current.item then
    Fill(texts, price)
  end
  local above = screen.listingProfitControl
  for _, name in ipairs(ROWS) do
    local row, text = made[name], texts[name]
    row.control:SetHidden(text[1] == nil)
    if text[1] then
      row.left:SetText(text[1])
      row.right:SetText(text[2])
      row.control:ClearAnchors()
      row.control:SetAnchor(TOP, above, TOP, 0, ROW_PITCH)
      above = row.control
    end
  end
end

-- The game's Listing Fee and House Cut as costs, its Profit as a gain; a price the game refuses keeps its own.
local function Sign(screen)
  if screen.validPrice == false or type(screen.listingFee) ~= "number" then
    return
  end
  local function Signed(label, amount)
    local text = Text.SignedGold(amount)
    label:SetText(amount < 0 and Paint(RED, text) or amount > 0 and Paint(GOLD, text) or text)
  end
  Signed(screen.listingFeeAmountLabel, -screen.listingFee)
  Signed(screen.listingHouseCutAmountLabel, -(screen.tradingHouseCut or 0))
  Signed(screen.listingProfitAmountLabel, screen.profit or 0)
end

local function Begin(selectedData, bag, index)
  local screen = Screen()
  current.item = nil
  if not screen then
    return
  end
  local stack = selectedData and tonumber(selectedData.stackCount) or 1
  local item, kind = Items.Find(GetItemLink(bag, index))
  if item then
    local F = Figures.Of(item, Clock.Seconds())
    local level, quality = Figures.Kind(kind)
    Figures.Sell(stack, level, quality)
    current.item, current.stack, current.level, current.quality = item, stack, level, quality
    current.fair, current.quick, current.priced = F.sellFairTotal, F.sellQuickTotal, F.price > 0
    current.base = F.sellFair > 0 and F.sellFair or F.sellQuick
    Figures.SellAt(current.fair, stack)
    current.fairEach = F.sellEach
    Figures.SellAt(current.quick, stack)
    current.quickEach = F.sellEach
    current.mode = Choices.Get("sell", "quick", false) and "quick" or "fair"
    current.start = current[current.mode]
    current.began, current.replaced = Clock.Ms(), false
    Log.Add("sell", "a listing of %s x%s begins at %s (%s; the game's price %s)", Items.Name(item), Text.Whole(stack),
      Text.Whole(current.start), current.start > 0 and MODES[current.mode] or "no start", Text.Whole(screen.listingPrice or 0))
  end
  if item and current.start > 0 then
    Apply(screen, current.start)
  elseif screen.isInitialized and Showing() then
    Rows(screen, tonumber(screen.listingPrice) or 0)
  end
end

local function Price(screen, price, preview)
  if screen ~= Screen() or type(price) ~= "number" then
    return
  end
  if current.item and not preview and not applying and current.start > 0 and price ~= current.start
      and not current.replaced and Tsc.State() ~= "absent" and Clock.Ms() - current.began <= TSC_SETTLE_MS then
    current.replaced = true
    Log.Add("sell", "a price of %s set within a second of the beginning gives way to the start %s", Text.Whole(price),
      Text.Whole(current.start))
    Apply(screen, current.start)
    return
  end
  Sign(screen)
  Rows(screen, price)
end

local function ToOther()
  local screen = Screen()
  if not (screen and current.item) then
    return
  end
  local other = current.mode == "quick" and "fair" or "quick"
  if current[other] > 0 then
    current.mode, current.start = other, current[other]
    Choices.Set("sell", "quick", other == "quick")
  end
  current.replaced = true
  Apply(screen, current.start)
  KEYBIND_STRIP:UpdateKeybindButtonGroup(screen.keybindStripDescriptor)
end

local function OtherName()
  if not current.item then
    return ""
  end
  local other = current.mode == "quick" and "fair" or "quick"
  if current[other] > 0 then
    return MODES[other] .. " " .. Text.Gold(current[other .. "Each"])
  end
  return StartWords(current.mode)
end

local function Bump(direction)
  local screen = Screen()
  if not (screen and current.item and current.base > 0) then
    return
  end
  current.replaced = true
  Apply(screen, Sell.Bump(tonumber(screen.listingPrice) or 0, current.stack, direction, current.base, Settings.Get("bumpPercent")))
end

local function Step(direction)
  local screen = Screen()
  if not (screen and current.item) then
    return
  end
  current.replaced = true
  Apply(screen, Sell.Step(tonumber(screen.listingPrice) or 0, current.stack, direction))
end

local function CanStep()
  return current.item ~= nil and current.stack > 1
end

local function CanBump()
  return current.item ~= nil and current.base > 0
end

local function Append(screen)
  local group = screen.keybindStripDescriptor
  if appended or type(group) ~= "table" then
    return
  end
  appended = true
  local bump = Text.Whole(Settings.Get("bumpPercent"))
  local buttons = {
    { name = OtherName, keybind = "UI_SHORTCUT_TERTIARY", visible = function() return current.item ~= nil and (current.fair > 0 or current.quick > 0) end,
      callback = Guard.Wrap("sell: the other start", ToOther) },
    { name = "-1 Each", keybind = "UI_SHORTCUT_LEFT_STICK", visible = CanStep,
      callback = Guard.Wrap("sell: a gold less for one", function() Step(-1) end) },
    { name = "+1 Each", keybind = "UI_SHORTCUT_RIGHT_STICK", visible = CanStep,
      callback = Guard.Wrap("sell: a gold more for one", function() Step(1) end) },
  }
  -- The shoulders only where TSC Price Fetcher's own bumpers are not: its group holds both, and a second button on
  -- a key pushes the first off the strip (zo_keybindstrip.lua:322-344) whether it is shown or not.
  if rawget(_G, "TSCPriceFetcher_BumpUp") == nil then
    buttons[#buttons + 1] = { name = "-" .. bump .. "%", keybind = "UI_SHORTCUT_LEFT_SHOULDER", visible = CanBump,
      callback = Guard.Wrap("sell: a price down", function() Bump(-1) end) }
    buttons[#buttons + 1] = { name = "+" .. bump .. "%", keybind = "UI_SHORTCUT_RIGHT_SHOULDER", visible = CanBump,
      callback = Guard.Wrap("sell: a price up", function() Bump(1) end) }
  end
  local taken = {}
  for _, descriptor in ipairs(group) do
    taken[descriptor.keybind or ""] = true
  end
  local skipped = 0
  for _, descriptor in ipairs(buttons) do
    if taken[descriptor.keybind] then
      skipped = skipped + 1
    else
      group[#group + 1] = descriptor
    end
  end
  Log.Add("sell", "the Create Listing screen's buttons were added: %s of %s (the game holds the keys of the rest)",
    Text.Whole(#buttons - skipped), Text.Whole(#buttons))
end

local function Room(screen, typing)
  if made then
    screen.listingFeeControl:ClearAnchors()
    screen.listingFeeControl:SetAnchor(TOP, screen.listingPriceControl, TOP, 0, ROW_PITCH + (typing and TYPING_ROOM or 0))
  end
end

Signal.On(Loop.LOADED, function()
  local class = rawget(_G, "ZO_GamepadTradingHouse_CreateListing")
  if type(class) ~= "table" or type(rawget(_G, "ZO_TradingHouse_CreateListing_Gamepad_BeginCreateListing")) ~= "function" then
    return
  end
  Events.Hook(_G, "ZO_TradingHouse_CreateListing_Gamepad_BeginCreateListing", "sell: a listing begins", Begin)
  Events.Hook(class, "SetListingPrice", "sell: a price shown", Price)
  Events.Hook(class, "InitializeKeybindStripDescriptors", "sell: the screen's buttons", Append)
  Events.Hook(class, "FocusPriceSelector", "sell: a price typed", function(screen) Room(screen, true) end)
  Events.Hook(class, "UnfocusPriceSelector", "sell: a price taken", function(screen) Room(screen, false) end)
  Events.Hook(class, "Hiding", "sell: the screen hides", function() current.item = nil end)
  local screen = Screen()
  if screen and screen.isInitialized then
    Append(screen)
  end
end)

GM.CreateListing = CreateListing
