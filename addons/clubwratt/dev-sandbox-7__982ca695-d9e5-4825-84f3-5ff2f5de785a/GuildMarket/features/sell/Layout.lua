-- ListingLayout: where every piece of the game's Create Listing screen stands once the add-on's rows are under it,
-- and the two log lines that measure it on the console.
--
-- The game lays its page out for four rows (tradinghouse_createlisting_gamepad.xml:29-67): Total Price 150 under
-- the top and 110 high with its figure 30 under its top, Listing Fee 35 under it, House Cut on Listing Fee, the bar
-- 60 under House Cut's top in a gap of 35 over Profit, and the price dial 182 under the top, its frame 60 above and
-- below it (gamepadtemplates.xml:343-348). Under Profit that leaves no room for the add-on's rows in the panel's
-- 625, so every row stands one row high, one under the other from the top, and each piece the game hung on its own
-- places is hung on the rows instead:
--   rows       Total Price as high as the price dial that takes its place while open (the game's 50, its row
--              template's height too: :3-13), which holds its figure (ZoFontGamepad36, 49 high on the console);
--              Listing Fee, House Cut, Profit and the add-on's shown rows each ROW_HEIGHT high; each anchored to the
--              foot of the one above (as the game hangs House Cut on Listing Fee, :53), Profit BAR_GAP under House
--              Cut (the game's own gap, :63)
--   the price  its figure in the middle of its row at the right, as the template's figures are (:9-10); its words
--              keep the game's anchors to the figure (:40-43)
--   the bar    in the middle of the gap between House Cut and Profit
--   the dial   over Total Price, whose place it takes while open (FocusPriceSelector hides the row and shows the
--              dial: tradinghouse_createlisting_gamepad.lua:233-236); its frame FRAME_OUT round it, just clear of
--              its digits' arrows; the rows under it stand under the frame while it is open
--
--   ListingLayout.Game(screen)             once, as the add-on's rows are first made: the game's pieces as above
--   ListingLayout.Row(control)             an add-on row made of the game's template: one row high
--   ListingLayout.Under(screen, controls, from)   controls[from] on: the add-on's shown rows, in order,
--                                          under Profit
--   ListingLayout.Dial(screen, open)       the rows under Total Price under the dial's frame while it is open
--   ListingLayout.Page(screen, names, controls) -> text    the log's line of the page as the game laid it out:
--                                          each row's top and height, the price's figure and words, the bar, and
--                                          what overlaps ("none" where nothing does), from the panel's top
--   ListingLayout.DialText(screen) -> text the log's line of the dial as the game laid it out: its frame's size
--                                          and place against Total Price and the row under it
--   ListingLayout.Cover(take)              the cover of the host of Create Listing (features/sell/CreateListing),
--                                          of the shared pieces (ui/Cover): the screen out of sight and out of the
--                                          strip's way while the add-on's screen sits inside its scene: its control
--                                          and the first quadrant's backdrop hidden (the scene's fragments:
--                                          gamepadingamescenes.lua:449-457), the item's tooltip on the left cleared
--                                          (its Showing laid it: tradinghouse_createlisting_gamepad.lua:220), every
--                                          group of buttons taken off the strip (the screen's own with the add-on's
--                                          in it, and another add-on's, TSC Price Fetcher's shoulders and triggers).
--                                          The strip and the tooltip are given back only while the scene still
--                                          shows (as it hides, the game's own Hiding takes them off), the controls
--                                          always. Nothing of the listing is
--                                          touched: the item, the stack and the price stay the game's screen's own
local GM = GuildMarket
local Text = GM.Text
local Cover = GM.Cover

local ListingLayout = {}

-- 40: the old add-on's pitch, read on the console with all fourteen of its rows (its figures in ZoFontGamepad34
-- in the middle of each row). Total Price's 50, 3 + 9 rows and the bar's gap end at 20 + 50 + 12 x 40 + 35 = 585 of
-- the panel's 625, and 20 lower while the dial is open.
local ROW_HEIGHT = 40
local BAR_GAP = 35
-- The dial's digits are 50 high with their arrows 3 + 16 beyond them (currencyselector_gamepad.xml:23-38), centred
-- on the dial's 50: the frame stands one past the arrows.
local FRAME_OUT = 20

local function Frame(screen)
  return screen.priceSelectorControl:GetNamedChild("Highlight")
end

function ListingLayout.Row(control)
  control:SetHeight(ROW_HEIGHT)
end

function ListingLayout.Game(screen)
  local price, fee, cut, profit = screen.listingPriceControl, screen.listingFeeControl, screen.listingHouseCutControl,
    screen.listingProfitControl
  local panel, dial = price:GetParent(), screen.priceSelectorControl
  -- Total Price takes the dial's place and height: its top puts the dial's frame at the panel's top.
  price:ClearAnchors()
  price:SetAnchor(TOP, panel, TOP, 0, FRAME_OUT)
  price:SetHeight(dial:GetHeight())
  screen.listingPriceAmountLabel:ClearAnchors()
  screen.listingPriceAmountLabel:SetAnchor(RIGHT, price, RIGHT, 0, 0)
  dial:ClearAnchors()
  dial:SetAnchor(CENTER, price, CENTER, 0, 0)
  local frame = Frame(screen)
  frame:ClearAnchors()
  frame:SetAnchor(TOPLEFT, dial, TOPLEFT, 0, -FRAME_OUT)
  frame:SetAnchor(BOTTOMRIGHT, dial, BOTTOMRIGHT, 0, FRAME_OUT)
  for _, row in ipairs({ fee, cut, profit }) do
    row:SetHeight(ROW_HEIGHT)
  end
  ListingLayout.Dial(screen, false)
  cut:ClearAnchors()
  cut:SetAnchor(TOP, fee, BOTTOM, 0, 0)
  profit:ClearAnchors()
  profit:SetAnchor(TOP, cut, BOTTOM, 0, BAR_GAP)
  local bar = panel:GetNamedChild("Rail")
  bar:ClearAnchors()
  bar:SetAnchor(CENTER, cut, BOTTOM, 0, BAR_GAP / 2)
end

function ListingLayout.Under(screen, controls, from)
  local above = screen.listingProfitControl
  for i = from, #controls do
    controls[i]:ClearAnchors()
    controls[i]:SetAnchor(TOP, above, BOTTOM, 0, 0)
    above = controls[i]
  end
end

function ListingLayout.Dial(screen, open)
  local fee = screen.listingFeeControl
  fee:ClearAnchors()
  fee:SetAnchor(TOP, open and Frame(screen) or screen.listingPriceControl, BOTTOM, 0, 0)
end

-- A control's top and height from the panel's top, as the game laid it out: "25+40".
local function Down(control, top)
  return Text.Format("%.0f+%.0f", control:GetTop() - top, control:GetBottom() - control:GetTop())
end

-- A control's rectangle from the panel's top left: "300,27 90x36".
local function Box(control, left, top)
  return Text.Format("%.0f,%.0f %.0fx%.0f", control:GetLeft() - left, control:GetTop() - top,
    control:GetRight() - control:GetLeft(), control:GetBottom() - control:GetTop())
end

-- What overlaps, each as "<lower> on <upper>": the rows in order, the price's figure and words on Listing Fee, the
-- bar off the gap between House Cut and Profit, the last row past the panel's foot.
local function Overlaps(screen, names, controls, panel)
  local found = {}
  for i = 2, #controls do
    if controls[i]:GetTop() < controls[i - 1]:GetBottom() - 0.5 then
      found[#found + 1] = names[i] .. " on " .. names[i - 1]
    end
  end
  local feeTop = screen.listingFeeControl:GetTop()
  if screen.listingPriceAmountLabel:GetBottom() > feeTop + 0.5 then
    found[#found + 1] = "the price's figure on Listing Fee"
  end
  if screen.listingPriceControl:GetNamedChild("DescriptorLabel"):GetBottom() > feeTop + 0.5 then
    found[#found + 1] = "the price's words on Listing Fee"
  end
  local bar = panel:GetNamedChild("Rail")
  if bar:GetTop() < screen.listingHouseCutControl:GetBottom() - 0.5 or bar:GetBottom() > screen.listingProfitControl:GetTop() + 0.5 then
    found[#found + 1] = "the bar off the gap"
  end
  if controls[#controls]:GetBottom() > panel:GetBottom() + 0.5 then
    found[#found + 1] = names[#names] .. " past the foot"
  end
  return #found > 0 and table.concat(found, ", ") or "none"
end

function ListingLayout.Page(screen, names, controls)
  local panel = screen.listingPriceControl:GetParent()
  local left, top = panel:GetLeft(), panel:GetTop()
  local parts = {}
  for i, control in ipairs(controls) do
    parts[i] = names[i] .. " " .. Down(control, top)
  end
  parts[1] = parts[1] .. " (figure " .. Box(screen.listingPriceAmountLabel, left, top) .. ", words "
    .. Box(screen.listingPriceControl:GetNamedChild("DescriptorLabel"), left, top) .. ")"
  return Text.Format("the page laid out, from the panel's top (%.0f high): %s; the bar %s; overlaps: %s",
    panel:GetBottom() - top, table.concat(parts, ", "), Down(panel:GetNamedChild("Rail"), top),
    Overlaps(screen, names, controls, panel))
end

function ListingLayout.DialText(screen)
  local top = screen.listingPriceControl:GetParent():GetTop()
  local frame = Frame(screen)
  return Text.Format("the price dial opened: its frame %.0fx%.0f at %s, the dial %s, Total Price %s, Listing Fee %s",
    frame:GetRight() - frame:GetLeft(), frame:GetBottom() - frame:GetTop(), Down(frame, top),
    Down(screen.priceSelectorControl, top), Down(screen.listingPriceControl, top), Down(screen.listingFeeControl, top))
end

function ListingLayout.Cover(take)
  local screen = rawget(_G, "TRADING_HOUSE_CREATE_LISTING_GAMEPAD")
  local scene = rawget(_G, "TRADING_HOUSE_CREATE_LISTING_GAMEPAD_SCENE")
  Cover.Strip(take, scene)
  Cover.Hide(take, screen.control)
  Cover.Hide(take, rawget(_G, "ZO_SharedGamepadNavQuadrant_1_Background"))
  Cover.Tooltip(take, scene, function()
    GAMEPAD_TOOLTIPS:LayoutBagItem(GAMEPAD_LEFT_TOOLTIP, screen.itemBag, screen.itemIndex)
  end)
end

GM.ListingLayout = ListingLayout
