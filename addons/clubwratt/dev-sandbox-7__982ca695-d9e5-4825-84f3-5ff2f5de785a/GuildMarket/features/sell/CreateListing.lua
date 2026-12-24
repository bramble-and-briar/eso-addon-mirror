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
-- FocusPriceSelector and UnfocusPriceSelector (the rows stand clear of the price dial while it is open) and Hiding
-- (the listing is let go). The rows are controls of the add-on's own, of the game's row template, under the
-- screen's Profit row; where each piece of the page stands is ListingLayout's. Where the class is not there nothing
-- is hooked and nothing said.
--
-- Every figure is the engine's: Selling.Make for the item's (the two starts, Fair Price and Quick Sell, for the
-- stack; the cheapest listing and when it was seen; the outside figure; the guilds' average; the trend),
-- Selling.At(price, stack) for the price in the box (its price for one, its wait, those ahead of it, and it against
-- the others), Sell.Bump for a shoulder's press, Sell.Step for a stick's. What he paid is Journal.LastBought's: his
-- newest purchase of the item and kind, its price for one, for every unit listed (bought 5 for 500 and listing 3:
-- 300 paid). The mode used last is kept in Choices ("sell", "quick").
--
-- THE ITEM IS MADE ONCE, and every price he sets is answered from that (engine/Selling). An item whose making fits a
-- screen's share of a frame is made as the listing begins. A heavier one takes up to a fifth of a second of the
-- console's, so a job makes it, a share of each frame (THE WAIT):
--   as a listing begins     the box holds no price, 0, which the game itself lists nothing at (its List button shows only
--                           at a price it takes), its four figures and the Mode row read "..."; the start comes as the
--                           item is made, a third of a second on. So nothing is listed at the game's own suggestion
--                           because the start was not there yet. A price he types meanwhile is his and stands, the
--                           start then only named; one another add-on sets gives way. With no start to give, or a
--                           making that threw, the box takes the price it had
--   at a price, later       where the figures held are no longer those of now (Selling.Stands: another minute, a fact of
--                           the item) the rows answer from them at once and are written again once the job has made
--                           the item anew
--
-- Quick Sell beats the listing that competes for his buyer, nearest first: the engine is told the trader of the
-- store he lists into (TradingHouse.Open's guild), so a listing there or in its district counts (Sell.Beat).
--
--   rows, top to bottom, each only where it has something: Mode (at the start, what it is under; Quick Sell's
--   says where it comes from: "Beats 825 At Evening Star", the listing it beat for one and its guild, or that it
--   fell back to the Fair Price's start, "No Listing To Beat" or "None Under Fair Price" where the listing to
--   beat stands at or over it; off the start: against the Fair Price), Each,
--   Flip ("Flip, bought <each> (<paid for the stack>)": the game's Profit at the price shown less what he paid,
--   in Colours.Signed; only where he bought the item), Listed ("Low Price <each> <seen ago>"), Tsc ("TSC Price
--   <each>"), Guild ("Guild avg <each>"), each of these three against its figure ("10% over", "3% under", "level",
--   green at or under), Wait, Ahead, Trend (controls GuildMarket_Sell<name>, children DescriptorLabel and
--   AmountLabel)
--   log, area sell: a listing's beginning (its start, and with Quick Sell where it comes from, as the Mode row,
--   and where that listing stands: "(his trader)", "(its district)", "(elsewhere)");
--   the buttons added; once a listing, the page as the game laid it out
--   (ListingLayout.Page) a frame after it shows, and the dial (ListingLayout.DialText) a frame after it first opens
--   buttons: tertiary (to the other start), left and right shoulder (the price down or up by bumpPercent of the
--   base), where TSC Price Fetcher's own bumpers are not there; left and right stick on a stack ("-1 Each",
--   "+1 Each": the price for one to the next whole gold down or up); quaternary, Square held, "View Listings"
--   with an item on the screen: the item's Listings, as Square held is on the Sell tab under it, by the item
--   feature's action Actions.Get("listingsOf"), inside this screen's scene (the shell's host "createListing", whose
--   cover is ListingLayout.Cover): no scene changes, so Back from the page gives the screen back as he left it,
--   the item, the stack and the price he set (nothing begins a listing again: sell P02 is not written). James,
--   2026-12-16: "holding square is unused. If the user were to accidentally just click the square button,
--   there's still a confirmation that has to happen anyway". Square pressed stays the game's List: a press and
--   a hold of one button are two keybinds of the game's (UI_SHORTCUT_SECONDARY, UI_SHORTCUT_QUATERNARY:
--   ingame/globals/bindings.xml:585-596), the game's own screens put both on one strip
--   (tradinghouse_browseresults_gamepad.lua:373-389: Preview pressed, Search From Item held), and on the console
--   a hold fires the held keybind and not the pressed one (Triangle's, eso-console-debugging, 2026-12-05);
--   quinary, Triangle held, "Market" with an item on the screen: the Market on that item, as Triangle held is on
--   the Sell tab under it, by the lookup's action Actions.Get("marketOf"), inside this screen's scene as well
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
local Readings = GM.Readings
local Work = GM.Work
local Selling = GM.Selling
local Sell = GM.Sell
local Tsc = GM.Tsc
local Colours = GM.Colours
local Cells = GM.Cells
local Journal = GM.Journal
local ListingLayout = GM.ListingLayout
local Traders = GM.Traders
local TradingHouse = GM.TradingHouse
local Actions = GM.Actions
local Shell = GM.Shell
local Still = GM.Still

local CreateListing = {}

local HOST = "createListing"    -- the game's Create Listing scene as a host of the shell's (Shell.Host)
local SCENE = "gamepad_trading_house_create_listing"
local LISTINGS = "listingsOf"   -- the item feature's action: Square held on an item of the game's screens
local MARKET = "marketOf"       -- the lookup's action: Triangle held on an item of the game's screens

local TEMPLATE = "ZO_TradingHouse_CreateListing_PriceTemplate"
local ROWS = { "Mode", "Each", "Flip", "Listed", "Tsc", "Guild", "Wait", "Ahead", "Trend" }
local GAME_ROWS = { "Total Price", "Listing Fee", "House Cut", "Profit" }
local MODES = { fair = "Fair Price", quick = "Quick Sell" }
-- A cost in red (James: "Listing fee should be a negative red number, house cut should be a negative red number");
-- a price at or under a figure in green.
local RED, GREEN = "FF4040", "2EC40D"
local PLAIN = "FFFFFF"          -- (over the red the game writes a price of 0 in)
-- TSC Price Fetcher sets its own price about 200 ms after a listing begins: a price set by anyone else within this
-- long of the beginning gives way to the start.
local TSC_SETTLE_MS = 1000

local WAITING = "..."

-- The listing under way: the item, kind, stack and trader its figures are of; `waits` while its first are being made, and
-- then `given`, the price it had, and `own`, that he has typed one since.
local current = { item = nil }
local made = nil
-- The page's rows as last shown, top to bottom, for the log's line of the page: names and controls.
local names, controls = {}, {}
local measure = nil         -- the undo of the page's line to come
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

-- Where Quick Sell's start comes from, from the engine's figures just made: "beats" (a listing, current.beat for
-- one, at the guild current.beatGuild), "none" (no listing to beat) or "over" (the listing to beat stands at or
-- over the fair base, so the start is the Fair Price's).
local NEAR = { [2] = " (his trader)", [1] = " (its district)", [0] = " (elsewhere)" }

local function QuickSource(H)
  current.beat, current.beatGuild, current.beatNear = H.sellBeat, "", H.sellBeatNear
  if H.sellBeat <= 0 then
    current.source = "none"
    return
  end
  current.source = (H.sellBeat < H.sellFair or H.price <= 0) and "beats" or "over"
  if H.beatTrader > 0 then
    current.beatGuild = select(2, Traders.Guild(H.beatTrader)) or ""
  end
end

-- Quick Sell's source in words, the screen's ("Beats 825 At Evening Star") or the log's ("beats 825 at Evening
-- Star").
local function SourceWords(screen)
  if current.source == "beats" then
    local guild = current.beatGuild ~= "" and ((screen and " At " or " at ") .. current.beatGuild) or ""
    return screen and ("Beats " .. Text.Gold(current.beat) .. guild)
      or ("beats " .. Text.Whole(current.beat) .. guild .. NEAR[current.beatNear])
  elseif current.source == "over" then
    return screen and "None Under Fair Price" or "none under the Fair Price"
  end
  return screen and "No Listing To Beat" or "no listing to beat"
end

-- What a start is under, in words: "3% Under Fair Price", "At Cheapest Listed"; Quick Sell's, where it comes from.
local function StartWords(mode)
  if mode == "quick" then
    return SourceWords(true)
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
  local all = {}
  for _, name in ipairs(ROWS) do
    -- (one made before a throw is there already: `made` stands only once every row does)
    local control = rawget(_G, "GuildMarket_Sell" .. name) or CreateControlFromVirtual("GuildMarket_Sell" .. name, parent, TEMPLATE)
    control:SetHidden(true)
    all[name] = { control = control, left = control:GetNamedChild("DescriptorLabel"), right = control:GetNamedChild("AmountLabel") }
    ListingLayout.Row(control)
  end
  ListingLayout.Game(screen)
  made = all
end

-- The rows away: those of the figures before, should the making of the next throw.
local function Away()
  for _, name in ipairs(made and ROWS or {}) do
    made[name].control:SetHidden(true)
  end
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
local function AgainstFair(H)
  if H.price <= 0 then
    return ""
  end
  local whole = Text.Round(H.againstFair)
  return whole == 0 and "At Fair Price" or (Text.Percent(math.abs(whole)) .. (whole > 0 and " over" or " under") .. " Fair Price")
end

-- " 1h ago": when the cheapest listing was last seen standing, in the colour of that age (Cells.Ago).
local function LowSeen(H, now)
  return " " .. Cells.Ago(H.lowSeen, now, Still.There(H.lowPut, H.lowSeen, now))
end

-- What he paid for the units listed and the flip at the game's Profit: "Flip, bought 120 (360)", "+240".
local function Flip(texts, profit)
  if not current.paidEach then
    Put(texts, "Flip", nil, "")
    return
  end
  local paid = math.floor(current.paidEach * current.stack + 0.5)
  Put(texts, "Flip", "Flip, bought " .. Text.Gold(current.paidEach) .. (current.stack > 1 and (" (" .. Text.Gold(paid) .. ")") or ""),
    Colours.Signed(Text.SignedGold(profit - paid)))
end

local function Fill(texts, price, profit)
  if current.waits then
    Put(texts, "Mode", MODES[current.mode], WAITING)
    return
  end
  local H = Selling.At(price, current.stack)
  Put(texts, "Mode", MODES[current.mode], (current.start > 0 and price == current.start) and StartWords(current.mode) or AgainstFair(H))
  Put(texts, "Each", current.stack > 1 and "Price for one" or nil, EachText(H.each))
  Flip(texts, profit)
  Put(texts, "Listed", H.lowEach > 0 and ("Low Price " .. Text.Gold(H.lowEach) .. LowSeen(H, Clock.Seconds())) or nil, Against(H.againstLow))
  Put(texts, "Tsc", (H.outside > 0 and H.outsideFits == 1) and ("TSC Price " .. Text.Gold(H.outside)) or nil, Against(H.againstOutside))
  Put(texts, "Guild", (H.seen > 0 and H.seenEach > 0) and ("Guild avg " .. Text.Gold(H.seenEach)) or nil, Against(H.againstGuild))
  local paced = H.tierAt > 0 and "Sells in" or nil
  Put(texts, "Wait", paced, paced and (Cells.Tier(H.tierAt) .. " (about " .. Text.Span(H.waitAt * 3600) .. ")") or "")
  Put(texts, "Ahead", paced and "Ahead of it" or nil, H.ahead > 0 and Text.Count(H.ahead) or "none")
  local trend = H.trendKnown ~= 1 and "not known" or H.trend == 0 and "steady"
    or ((H.trend > 0 and "rising " or "falling ") .. Text.Format("%.1f", math.abs(H.trend)) .. "% a day")
  Put(texts, "Trend", paced and "Price trend" or nil, trend)
end

local texts = {}

local function Rows(screen, price)
  if current.item and not current.waits and not Selling.Holds() then
    current.item = nil          -- (its making threw: the screen is the game's own, with no other item's figures on it)
  end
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
    Fill(texts, price, tonumber(screen.profit) or 0)
  end
  for i = #names, 1, -1 do
    names[i], controls[i] = nil, nil
  end
  for i, name in ipairs(GAME_ROWS) do
    names[i] = name
  end
  controls[1], controls[2], controls[3], controls[4] = screen.listingPriceControl, screen.listingFeeControl,
    screen.listingHouseCutControl, screen.listingProfitControl
  for _, name in ipairs(ROWS) do
    local row, text = made[name], texts[name]
    row.control:SetHidden(text[1] == nil)
    if text[1] then
      row.left:SetText(text[1])
      row.right:SetText(text[2])
      names[#names + 1], controls[#controls + 1] = name, row.control
    end
  end
  ListingLayout.Under(screen, controls, #GAME_ROWS + 1)
end

-- The log's line of the page as the game laid it out, once a listing, a frame after its rows are first shown.
local function MeasurePage()
  measure = nil
  local screen = Screen()
  if screen and made and Showing() then
    Log.Add("sell P01", "%s", ListingLayout.Page(screen, names, controls))
  end
end

-- The game's Listing Fee and House Cut as red costs, its Profit as every profit is coloured (Colours.Signed); a
-- price the game refuses keeps its own; the price waited for says so on all four.
local function Sign(screen, price)
  if current.waits and price <= 0 then
    screen.listingPriceAmountLabel:SetText(Paint(PLAIN, WAITING))
    screen.listingFeeAmountLabel:SetText(Paint(PLAIN, WAITING))
    screen.listingHouseCutAmountLabel:SetText(Paint(PLAIN, WAITING))
    screen.listingProfitAmountLabel:SetText(Paint(PLAIN, WAITING))
    return
  end
  if screen.validPrice == false or type(screen.listingFee) ~= "number" then
    return
  end
  local function Cost(label, amount)
    local text = Text.SignedGold(-amount)
    label:SetText(amount > 0 and Paint(RED, text) or text)
  end
  Cost(screen.listingFeeAmountLabel, screen.listingFee)
  Cost(screen.listingHouseCutAmountLabel, screen.tradingHouseCut or 0)
  screen.listingProfitAmountLabel:SetText(Colours.Signed(Text.SignedGold(screen.profit or 0)))
end

-- The rows and the buttons again at the price the screen shows.
local function Again(screen)
  if screen.isInitialized and Showing() then
    Rows(screen, tonumber(screen.currentPrice) or 0)
    KEYBIND_STRIP:UpdateKeybindButtonGroup(screen.keybindStripDescriptor)
  end
end

-- The box given the price it waited for. With the price dial open the price is the one he comes back to as he leaves the
-- dial, and the dial, where he has not turned it yet, starts from it.
local function Give(screen, price)
  if not screen.settingPrice then
    Apply(screen, price)
    return
  end
  screen.listingPrice = price
  if screen.priceSelector:GetValue() <= 0 then
    applying = true
    screen.priceSelector:SetValue(price)
    applying = false
  end
  Again(screen)
end

-- The item's figures are made for the first time: the starts, and the box takes his.
local function Started(H, waited)
  QuickSource(H)
  current.fair, current.quick, current.priced = H.sellFairTotal, H.sellQuickTotal, H.price > 0
  current.fairEach, current.quickEach = H.sellFairTotal / current.stack, H.sellQuickTotal / current.stack
  current.base = H.sellFair > 0 and H.sellFair or H.sellQuick
  current.start = current[current.mode]
  local units, total = Journal.LastBought(current.item, current.kind)
  current.paidEach = units and total / units or nil
  local mode = current.start <= 0 and "no start" or current.mode == "quick" and (MODES.quick .. ", " .. SourceWords(false))
    or MODES[current.mode]
  Log.Add("sell P02", "a listing of %s x%s begins at %s (%s; the game's price %s; %s%s)", Items.Name(current.item),
    Text.Whole(current.stack), Text.Whole(current.start), mode, Text.Whole(current.given),
    units and ("bought " .. Text.Whole(units) .. " for " .. Text.Whole(total)) or "never bought",
    waited and ("; its figures came " .. Text.Whole(Clock.Ms() - current.began) .. " ms on"
      .. (current.own and ", his own price before them" or "")) or "")
end

-- THE WAIT (above) is over: the item is made (H), or its making threw (nil).
local function Ended(H)
  local screen, waited = Screen(), current.waits
  if not (screen and current.item) then
    return
  end
  current.waits = false         -- (first: over, whatever throws after it)
  if H and waited then
    Guard.Call("sell: the start", Started, H, true)
  end
  if not waited then
    Again(screen)               -- (made anew: the same price against the figures of now)
    return
  elseif not H then
    current.item = nil          -- (no figure of it: the screen is the game's own)
  end
  if current.own then
    Again(screen)
  else
    Give(screen, H and current.start > 0 and current.start or current.given)
    SCREEN_NARRATION_MANAGER:QueueCustomEntry("tradingHouseCreateListing")     -- (as the game does once a price is set)
  end
end

-- The link of the item on the screen, as the game holds it (its SetupListing); nil with none.
local function Listed()
  local screen = Screen()
  local link = screen and screen.itemBag and screen.itemIndex and GetItemLink(screen.itemBag, screen.itemIndex) or nil
  return link ~= "" and link or nil
end

-- The item joined with another since the listing began (a fold: it has no kind of its own any more): it is that one.
local function Follow()
  if current.item and Items.Kinds(current.item) == 0 then
    local item, kind = Items.Find(Listed() or "")
    if item then
      current.item, current.kind = item, kind
    end
  end
end

local job = { name = "the figures of a listing he makes", rank = Work.SCREEN, now = 0, H = nil }

function job.step(_, deadline)
  Follow()
  job.H = Selling.Make(current.item, current.kind, current.stack, current.trader, job.now, deadline)
  job.midway = job.H == nil
  return not job.midway
end

function job.done(_, reason)
  if reason ~= "cancelled" then
    Ended(reason == "done" and job.H or nil)
  end
end

-- The item's figures made for now: at once where that fits a frame (or no job would get a step), H; else by the job.
local function Figured()
  Follow()
  local now = Clock.Seconds()
  if not Readings.Long(current.item) or Work.Rests(Work.SCREEN) then
    return Selling.Make(current.item, current.kind, current.stack, current.trader, now)
  end
  if not (job.life and not job.life.ended) then
    job.now = now
    Work.Add(job)
  end
  return nil
end

local function Begin(selectedData, bag, index)
  local screen = Screen()
  Work.Cancel(job)
  current.item, current.paidEach, current.measured, current.dialed, current.waits = nil, nil, false, false, false
  if not screen then
    return
  end
  local item, kind = Items.Find(GetItemLink(bag, index))
  if not item then
    if screen.isInitialized and Showing() then
      Rows(screen, tonumber(screen.listingPrice) or 0)
    end
    return
  end
  local guildId = TradingHouse.Open()
  current.item, current.kind, current.stack = item, kind, selectedData and tonumber(selectedData.stackCount) or 1
  current.trader = guildId and Traders.Number(guildId) or 0
  current.given, current.own, current.began, current.replaced = tonumber(screen.listingPrice) or 0, false, Clock.Ms(), false
  current.mode = Choices.Get("sell", "quick", false) and "quick" or "fair"
  current.fair, current.quick, current.base, current.start = 0, 0, 0, 0
  local H = Figured()
  if not H then
    current.waits = true
    Apply(screen, 0)
    return
  end
  Started(H, false)
  if current.start > 0 then
    Apply(screen, current.start)
  elseif screen.isInitialized and Showing() then
    Rows(screen, current.given)
  end
end

-- A price set while the item's first figures are made: true where it does not stand. His own does, the one the dial held as
-- he took it, and so does any after it; another add-on's gives way, and the box takes the highest it had where there is no
-- start (a button of theirs steps from the 0 in the box, so its price may be a few gold).
local function GivesWay(screen, price, preview)
  if preview or applying or price <= 0 then
    return false
  elseif screen.settingPrice and price == screen.priceSelector:GetValue() then
    current.own, current.replaced = true, current.replaced or price ~= current.start
    return false
  elseif not current.waits or current.own then
    return false
  end
  current.given = price > current.given and price or current.given
  Apply(screen, 0)
  if screen.settingPrice then
    applying = true
    screen:ValidatePriceSelectorValue(screen.priceSelector:GetValue())     -- (the dial's own figures again)
    applying = false
  end
  return true
end

local function Price(screen, price, preview)
  if screen ~= Screen() or type(price) ~= "number" or GivesWay(screen, price, preview) then
    return
  end
  if current.item and not preview and not applying and current.start > 0 and price ~= current.start
      and not current.replaced and Tsc.State() ~= "absent" and Clock.Ms() - current.began <= TSC_SETTLE_MS then
    current.replaced = true
    Log.Add("sell P02", "a price of %s set within a second of the beginning gives way to the start %s", Text.Whole(price),
      Text.Whole(current.start))
    Apply(screen, current.start)
    return
  end
  if current.item and not current.waits and not Selling.Stands(Clock.Seconds()) then
    Away()
    Figured()
  end
  Sign(screen, price)
  Rows(screen, price)
  if made and not current.measured and not current.waits and not preview and Showing() then
    current.measured = true
    measure = Events.Later("sell: the page measured", 0, MeasurePage)
  end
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
  return current.item ~= nil and not current.waits and current.stack > 1
end

local function CanBump()
  return current.item ~= nil and current.base > 0
end

-- A held button's press on the item on the screen: the action run by its id, inside this screen's scene.
local function Open(action)
  return function()
    local link = Listed()
    if link then
      Actions.Get(action).run(link, { name = "Create Listing", host = HOST })
    end
  end
end

local function Append(screen)
  local group = screen.keybindStripDescriptor
  if appended or type(group) ~= "table" then
    return
  end
  appended = true
  local function BumpName(sign)       -- (by the setting as it is when the strip is drawn, as Bump goes by it)
    return function() return sign .. Text.Whole(Settings.Get("bumpPercent")) .. "%" end
  end
  local buttons = {
    { name = OtherName, keybind = "UI_SHORTCUT_TERTIARY", visible = function() return current.item ~= nil and (current.fair > 0 or current.quick > 0) end,
      callback = Guard.Wrap("sell: the other start", ToOther) },
    { name = "-1 Each", keybind = "UI_SHORTCUT_LEFT_STICK", visible = CanStep,
      callback = Guard.Wrap("sell: a gold less for one", function() Step(-1) end) },
    { name = "+1 Each", keybind = "UI_SHORTCUT_RIGHT_STICK", visible = CanStep,
      callback = Guard.Wrap("sell: a gold more for one", function() Step(1) end) },
    { name = "View Listings", keybind = "UI_SHORTCUT_QUATERNARY", visible = function() return Listed() ~= nil end,
      callback = Guard.Wrap("sell: View Listings", Open(LISTINGS)) },
    { name = "Market", keybind = "UI_SHORTCUT_QUINARY", visible = function() return Listed() ~= nil end,
      callback = Guard.Wrap("sell: Market", Open(MARKET)) },
  }
  -- The shoulders only where TSC Price Fetcher's own bumpers are not: its group holds both, and a second button on
  -- a key pushes the first off the strip (zo_keybindstrip.lua:322-344) whether it is shown or not.
  if rawget(_G, "TSCPriceFetcher_BumpUp") == nil then
    buttons[#buttons + 1] = { name = BumpName("-"), keybind = "UI_SHORTCUT_LEFT_SHOULDER", visible = CanBump,
      callback = Guard.Wrap("sell: a price down", function() Bump(-1) end) }
    buttons[#buttons + 1] = { name = BumpName("+"), keybind = "UI_SHORTCUT_RIGHT_SHOULDER", visible = CanBump,
      callback = Guard.Wrap("sell: a price up", function() Bump(1) end) }
  end
  local taken = {}
  for _, descriptor in ipairs(group) do
    taken[descriptor.keybind or ""] = true
  end
  for _, descriptor in ipairs(buttons) do
    if not taken[descriptor.keybind] then
      group[#group + 1] = descriptor
    end
  end
end

-- The rows under the price stand under the dial's frame while it is open; the log's line of the dial a frame
-- after it first opens on a listing.
local function Room(screen, typing)
  if not made then
    return
  end
  ListingLayout.Dial(screen, typing)
  if typing and not current.dialed then
    current.dialed = true
    Events.Later("sell: the dial measured", 0, function()
      if screen.settingPrice then
        Log.Add("sell P01", "%s", ListingLayout.DialText(screen))
      end
    end)
  end
end

local function Hide()
  Work.Cancel(job)
  current.item, current.waits = nil, false
  if measure then
    measure()
    measure = nil
  end
end

-- The game's Create Listing scene as a place the add-on's screen may sit inside: a scene shown over it would end the
-- trader's visit, as over the trader's own (features/trader/Host).
Shell.Host(HOST, { scene = SCENE, cover = ListingLayout.Cover, first = true })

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
  Events.Hook(class, "Hiding", "sell: the screen hides", Hide)
  local screen = Screen()
  if screen and screen.isInitialized then
    Append(screen)
  end
end)

GM.CreateListing = CreateListing
