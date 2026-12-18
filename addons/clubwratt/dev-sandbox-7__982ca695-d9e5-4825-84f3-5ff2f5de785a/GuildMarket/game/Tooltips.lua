-- Tooltips: the game's gamepad item tooltips. Two uses: lines of the add-on's on every item tooltip the game
-- lays out, and the tooltip beside the screen for the row under the cursor.
--
--   Tooltips.Lines(label, fn)   registers a feature's lines: fn(itemLink, add, name, stack) is called for each
--                               item tooltip the game lays out, and add(text, divided) adds one line under the
--                               game's own; divided true draws the game's divider line above it, and add then
--                               returns whether it is drawn (false where the game gives no divider's texture).
--                               name is the title's name as the game handed it, "Rosin (200)" where it gave a count
--                               (the game's SI_TOOLTIP_ITEM_NAME_WITH_QUANTITY), nil where the game handed none.
--                               stack is the count in the bag slot the tooltip is of, where that slot is known
--                               (below); nil else. Returns what takes the feature's lines away. fn answers from
--                               what is held ready: it runs inside the frame that draws the tooltip
--   Tooltips.Selected(label, kind, fn)   a screen that lays its entry's tooltip in the tooltip of type kind
--                               (GAMEPAD_LEFT_TOOLTIP): fn() -> bag, slot of the entry that tooltip is of while the
--                               screen is on show, nothing else. Its word on its own tooltip outranks the game's
--   Tooltips.Held()             the link of the item whose gamepad tooltip is in sight now (the item under the
--                               cursor of a screen of the game's); nil with none
--   Tooltips.Hear(label, fn)    fn() whenever an item tooltip was laid out or a tooltip that held an item was
--                               cleared, so a button that follows Held can ask again. Returns what stops it
--   Tooltips.Beside(itemLink)   the game's own tooltip of that item, to the right of the screen (the add-on's
--                               lines come with it, through the hook below): the card. Laid out again for the
--                               same item it keeps its scroll; another item's begins at its top (below)
--   Tooltips.Words(title, text) a title and words there instead: the card of a thing that is no item (a trader, a
--                               guild, a column's header). Laid again under the same title, its words moved or
--                               not, it keeps its scroll as an item's does; another title's begins at its top
--   Tooltips.Clear()            nothing there
--
-- The card's scroll (the right stick scrolls a long card). The game throws a tooltip's scroll back to the top at
-- every clear and every layout of it, unless told not to (zo_scrolltooltip_gamepad.lua:130-137, through
-- zo_tooltip_gamepad.lua:31 and :162), and its own screens that lay one card again and again tell it so
-- (SetTooltipResetScrollOnClear(type, false): collectionsbook_gamepad.lua:287, zo_voicechatchannels_gamepad.lua:266)
-- and send a new item to the top themselves (ResetScrollTooltipToTop: gamepadinventory.lua:1447). So from the
-- add-on's first card to Tooltips.Clear the right tooltip keeps its scroll through clears and layouts: the
-- trader's results, which clear and lay that tooltip as each page of a scan comes (features/trader/Stock), and the
-- add-on's card laid again over them, leave it where he scrolled it; a card of another thing (another item, words
-- under another title) begins at the top: one rule, Laid, for both kinds of card. Clear gives the game its default
-- back.
--   Tooltips.Rest(label, lay) -> moved, stop   the tooltip beside a cursor, laid only once the cursor rests:
--                               moved(a, b) as the cursor comes to what a and b name (a row, a header, any two
--                               values); lay(a, b) is called once it has stood REST_MS on them, and never again
--                               for the same a and b laid last; stop() calls a wait off and forgets what was laid.
--                               Laying a game tooltip costs the pool about 0.16 MB that comes back only later
--                               (skill eso-addon-memory), and a cursor run down a list laid one a row (the 0.1.11
--                               export: the door "the table's cursor", +12 MB in 20 minutes); this lays one a
--                               rest. One timer, made once: a move makes nothing. Any screen with a cursor beside
--                               a tooltip calls it (ui/Page.lua; the trader's results can, from Stock.lua)
--
-- How the lines get there: every gamepad item tooltip writes its title through ZO_Tooltip:AddItemTitle. One
-- SecurePostHook on that method of the class runs after the game's call (Events.Hook, guarded): it first
-- gathers every feature's lines, a feature that throws losing its own, and only then acquires one section, adds
-- the lines and hands the section to the tooltip; so a throw never leaves a section acquired and not added. A
-- tooltip takes its methods from the class when it is first used, so one the game used before the add-on loaded
-- carries no lines until the UI loads again: nothing of the game's is wrapped to reach it. A divider is drawn as the
-- game's gamepad tooltips divide their parts: the texture ZO_GAMEPAD_HEADER_DIVIDER_TEXTURE added to the section in
-- the style "dividerLine" (esoui publicallingames/tooltip/itemtooltips.lua:657, ingame/tooltip/championtooltips.lua:104;
-- the style common/tooltip/tooltipstyles.lua:1401, the texture common/globals/commontextures.lua:1).
--
-- Which bag slot a tooltip is of. The count in the title is not the slot's: the game's LayoutBagItem writes there
-- the item's count in the whole of a bag (GetItemLinkInventoryCount of the backpack, the bank or the craft bag, the
-- backpack's for any other bag: publicallingames/tooltip/itemtooltips.lua:1882-1904, :1848-1874), so two stacks of
-- one item, or a stack on Create Listing, read as all of it. Two words say which slot, the first that holds the
-- title's link (GetItemLink) taken, its stack GetItemInfo's (where over 0: the count the game's own lists show for
-- every bag, the craft bag's included, sharedinventory.lua:748, :788); with neither, the title's count:
--   a screen's own   the entry its tooltip of that type is of, from a screen that registered with Selected (the
--                    Inventory's, the banks': features/lookup). It goes first: the Inventory hands every layout one
--                    extraData table (gamepadinventory.lua:27-30, :1454) that the game leaves as it was for a craft
--                    bag row, so the game's word there is the backpack slot hovered before
--   the game's       LayoutBagItem hands the slot in extraData (bagId, slotIndex: :1917-1923) to the item's layout,
--                    which lays the top section with it before the title (AddTopSection then AddItemTitle,
--                    :860-862 and every layout but vendor trash's, :936-943); a SecurePostHook on AddTopSection keeps
--                    it for that tooltip until its title, and a clear forgets it. It names no slot of the guild bank,
--                    the buyback, a companion's worn items and the craft bag (:1917)
-- Two questions to the game a tooltip of a slot as a rule (four at most), none where no slot is named, and no
-- table. A craft bag row's slot holds all of the item, the count its title gives.
--
-- How the item in sight is known: the same hook keeps the link by tooltip, a second one on ZO_Tooltip:ClearLines
-- (the game clears a tooltip before every layout and as it takes it off) forgets it, and Held asks the game's
-- tooltips which of them has its fragment showing. One text a tooltip is all that is held.
local GM = GuildMarket
local Parts = GM.Parts
local Signal = GM.Signal
local Guard = GM.Guard
local Events = GM.Events

local REST_MS = 200             -- the rest that lays a tooltip: under a glance, over a held D-pad's repeat

local Tooltips = {}

local features = {}             -- { label, fn } in the order registered
local lines, divided, count = {}, {}, 0   -- the lines gathered for the tooltip being laid out; a divider above

local TYPES = { "GAMEPAD_LEFT_TOOLTIP", "GAMEPAD_RIGHT_TOOLTIP", "GAMEPAD_QUAD3_TOOLTIP", "GAMEPAD_QUAD1_TOOLTIP",
  "GAMEPAD_QUAD_2_3_TOOLTIP", "GAMEPAD_MOVABLE_TOOLTIP" }
local heldBy = setmetatable({}, { __mode = "k" })   -- a tooltip -> the item link it was last laid out for
local hearers = {}              -- { label, fn }
local lastLaid = nil            -- what the add-on's card last laid is of (an item's link, words' title): laid again
                                -- of the same, it keeps its scroll
local slotTip, slotBag, slotIndex = nil, nil, nil   -- the tooltip whose top section the game named a slot to, and it
local selections = {}           -- { label, kind, fn } in the order registered (Selected)

local function Tell()
  for i = 1, #hearers do
    Guard.Call(hearers[i].label, hearers[i].fn)
  end
end

local function OnClear(tooltip)
  if slotTip == tooltip then
    slotTip = nil
  end
  if heldBy[tooltip] then
    heldBy[tooltip] = nil
    Tell()
  end
end

local function Divider()
  local texture = rawget(_G, "ZO_GAMEPAD_HEADER_DIVIDER_TEXTURE")
  return type(texture) == "string" and texture or nil
end

local function Add(text, above)
  if type(text) ~= "string" or text == "" then
    return false
  end
  count = count + 1
  lines[count], divided[count] = text, above == true and Divider() ~= nil
  return divided[count]
end

local function OnTopSection(tooltip, _, _, _, extraData)
  if type(extraData) == "table" and extraData.bagId ~= nil and extraData.slotIndex ~= nil then
    slotTip, slotBag, slotIndex = tooltip, extraData.bagId, extraData.slotIndex
  elseif slotTip == tooltip then
    slotTip = nil
  end
end

-- The slot's stack where the slot holds the link; nil else.
local function InSlot(bag, slot, itemLink)
  if bag ~= nil and slot ~= nil and GetItemLink(bag, slot) == itemLink then
    local _, stack = GetItemInfo(bag, slot)
    return stack > 0 and stack or nil
  end
  return nil
end

-- The stack in the bag slot this tooltip is of (the header's "Which bag slot"), or nil.
local function Stack(tooltip, itemLink)
  for i = 1, #selections do
    local each = selections[i]
    local container = GAMEPAD_TOOLTIPS:GetTooltipContainer(each.kind)
    if container and container.tip and container.tip.tooltip == tooltip then
      local ok, bag, slot = Guard.Call(each.label, each.fn)
      local stack = ok and InSlot(bag, slot, itemLink)
      if stack then
        return stack
      end
    end
  end
  return slotTip == tooltip and InSlot(slotBag, slotIndex, itemLink) or nil
end

local function OnItemTitle(tooltip, itemLink, name)
  heldBy[tooltip] = itemLink
  Tell()
  count = 0
  local stack = Stack(tooltip, itemLink)
  for i = 1, #features do
    local before = count
    if not Guard.Call(features[i].label, features[i].fn, itemLink, Add, name, stack) then
      count = before
    end
  end
  if count == 0 then
    return
  end
  local style, texture = tooltip:GetStyle("bodyDescription"), Divider()
  local section = tooltip:AcquireSection(tooltip:GetStyle("bodySection"))
  for i = 1, count do
    if divided[i] then
      section:AddTexture(texture, tooltip:GetStyle("dividerLine"))
    end
    section:AddLine(lines[i], style)
    lines[i] = nil
  end
  tooltip:AddSection(section)
end

function Tooltips.Lines(label, fn)
  local feature = { label = "tooltip lines, " .. label, fn = fn }
  features[#features + 1] = feature
  return function()
    for i = #features, 1, -1 do
      if features[i] == feature then
        table.remove(features, i)
      end
    end
  end
end

function Tooltips.Selected(label, kind, fn)
  selections[#selections + 1] = { label = "a screen's entry, " .. label, kind = kind, fn = fn }
end

function Tooltips.Held()
  for i = 1, #TYPES do
    local kind = rawget(_G, TYPES[i])
    local container = kind and GAMEPAD_TOOLTIPS:GetTooltipContainer(kind)
    local tooltip = container and container.tip and container.tip.tooltip
    local link = tooltip and heldBy[tooltip]
    if link and GAMEPAD_TOOLTIPS:GetTooltipFragment(kind):IsShowing() then
      return link
    end
  end
  return nil
end

function Tooltips.Hear(label, fn)
  local hearer = { label = "a tooltip's change, " .. label, fn = fn }
  hearers[#hearers + 1] = hearer
  return function()
    for i = #hearers, 1, -1 do
      if hearers[i] == hearer then
        table.remove(hearers, i)
      end
    end
  end
end

-- The card just laid is of `what`: another thing than the card before it begins at its top.
local function Laid(what)
  if lastLaid ~= what then
    GAMEPAD_TOOLTIPS:ResetScrollTooltipToTop(GAMEPAD_RIGHT_TOOLTIP)
  end
  lastLaid = what
end

function Tooltips.Beside(itemLink)
  GAMEPAD_TOOLTIPS:SetTooltipResetScrollOnClear(GAMEPAD_RIGHT_TOOLTIP, false)
  GAMEPAD_TOOLTIPS:LayoutItem(GAMEPAD_RIGHT_TOOLTIP, itemLink)
  Laid(itemLink)
end

function Tooltips.Words(title, text)
  GAMEPAD_TOOLTIPS:SetTooltipResetScrollOnClear(GAMEPAD_RIGHT_TOOLTIP, false)
  GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(GAMEPAD_RIGHT_TOOLTIP, title, text or "")
  Laid(title)
end

function Tooltips.Clear()
  lastLaid = nil
  GAMEPAD_TOOLTIPS:SetTooltipResetScrollOnClear(GAMEPAD_RIGHT_TOOLTIP, true)
  GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_RIGHT_TOOLTIP)
end

function Tooltips.Rest(label, lay)
  local wantA, wantB, laidA, laidB, laid = nil, nil, nil, nil, false
  local start, stop = Events.Timer(label .. ", rested", function()
    laidA, laidB, laid = wantA, wantB, true
    lay(wantA, wantB)
  end)
  local function Moved(a, b)
    wantA, wantB = a, b
    if laid and a == laidA and b == laidB then
      stop()
    else
      start(REST_MS)
    end
  end
  local function Stop()
    stop()
    wantA, wantB, laidA, laidB, laid = nil, nil, nil, nil, false
  end
  return Moved, Stop
end

-- Placed as the parts are decided at the load (game/Parts). A tooltip made from the class between the add-on's files
-- and its load event (another add-on's, as its own files or load event run) took the class's methods before these
-- hooks and carries no lines, as one the game made before the add-on's files ran; the game's own gamepad tooltips
-- are made at their first use (zo_tooltip_gamepad.lua, GetAndInitializeTooltipContainerTip), after the arrival.
Signal.On(Parts.DECIDED, function()
  if Parts.tooltips then
    Events.Hook(ZO_Tooltip, "AddTopSection", "a tooltip's slot", OnTopSection)
    Events.Hook(ZO_Tooltip, "AddItemTitle", "the add-on's tooltip lines", OnItemTitle)
    Events.Hook(ZO_Tooltip, "ClearLines", "a tooltip cleared", OnClear)
  end
end)

GM.Tooltips = Tooltips
