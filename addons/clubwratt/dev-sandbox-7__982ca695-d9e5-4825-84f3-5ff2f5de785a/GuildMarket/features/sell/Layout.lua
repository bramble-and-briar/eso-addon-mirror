-- ListingLayout: where every piece of the game's Create Listing screen stands once the add-on's rows are under it.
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
