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
--                               what is held ready: it runs inside the frame that draws the tooltip. Where better
--                               ones are on their way it returns true, and asks Renew once it has them
--   Tooltips.Awaited()          the link of the item whose tooltip, in sight, has lines that wait (fn returned true); nil
--                               with none: another item's was laid since, it was cleared, or it is out of sight
--   Tooltips.Renew(fn) -> true or false   the lines that waited are laid anew in that tooltip where they stand, as
--                               fn(itemLink, add, name, stack) gives them, by the rule of Lines; once a tooltip. The
--                               game lays nothing again (RENEWING, below). False where nothing waited in sight, or
--                               the lines are those that stand: then nothing is touched
--   Tooltips.Selected(label, kind, fn)   a screen that lays its entry's tooltip in the tooltip of type kind
--                               (GAMEPAD_LEFT_TOOLTIP): fn() -> bag, slot of the entry that tooltip is of while the
--                               screen is on show, nothing else. Its word on its own tooltip outranks the game's
--   Tooltips.Held()             the link of the item whose gamepad tooltip is in sight now (the item under the
--                               cursor of a screen of the game's); nil with none
--   Tooltips.Hear(label, fn)    fn() whenever an item tooltip was laid out or a tooltip that held an item was
--                               cleared, so a button that follows Held can ask again. Returns what stops it
--   Tooltips.Beside(itemLink, stack)   the game's own tooltip of that item, to the right of the screen (the add-on's
--                               lines come with it, through the hook below): the card. stack, where over one, is
--                               the count of the row's listing, sale or record, written in the title as the game
--                               writes a listing's ("Rosin (200)": LayoutItemWithStackCountSimple, as the trader's
--                               own listings do, tradinghouse_listings_gamepad.lua:51), so the lines price it. Laid
--                               out again for the same item it keeps its scroll; another item's begins at its top
--   Tooltips.Count(name)        the count at the end of a title's name ("Rosin (200)" -> 200); 1 with none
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
-- A title's count. Where the slot's stack differs from the count the game wrote, the title is made to say the
-- stack (James, 2026-12-18: "If I'm hovering an item, it's a stack of 200, but I happen to have 631 in my
-- inventory. The header title of those tooltips should also say (200) ... that should be a universal thing"): the
-- label the game laid the title in (AddItemTitle adds it to the tooltip from its label pool, zo_tooltip.lua:838-846,
-- :930-933, the text zo_strformat(SI_TOOLTIP_ITEM_NAME, name), itemtooltips.lua:28-33) is found among the pool's
-- active labels by that text and given the name worded with the stack as LayoutItemWithStackCount words it
-- (:1868-1871), the stack left out where it is one; the screen narration's copy of it likewise
-- (zo_tooltip.lua:815-823). Done after the game's call, by the same post-hook: a pre-hook or a wrapper would run
-- the game's layout inside the add-on's closure, and what it builds there is untrusted for good (skill
-- eso-console-debugging, console-facts: closures born on an add-on stack). The label keeps the place the game gave
-- it, so a title that would take another line keeps the game's count. Where the title keeps it (that, or a label not
-- found: logged once a UI load, "ui U23") the lines still price the slot and say which stack (features/tooltip).
-- The features are handed the name the title shows.
--
-- RENEWING. A layout of the game's costs the pool about 0.16 MB, throws the scroll and asks for a tooltip that a
-- screen of the game's laid, which only that screen can lay again. So the section the lines stand in is emptied and
-- filled again (its own Reset and AddLine, the labels back from their pool), all in one frame. The game places what it
-- lays by a distance from the tooltip's top (control.offsetY, zo_tooltip.lua:716-729), so where the section grew or
-- shrank by a line the parts under it move by as much, and the tooltip's height with them (its scroll follows the
-- height by itself: resizeToFitDescendents, zo_scrolltooltip_gamepad.xml:9). The screen narration's rows are the
-- section's own table, which Reset replaces (:575), so the tooltip's row is handed the new one. The section is ours
-- only while the tooltip's pool counts it as in use: hidden with its scene a tooltip is emptied with no clear
-- (:1224-1232).
--
-- How the item in sight is known: the same hook keeps the link by tooltip, a second one on ZO_Tooltip:ClearLines
-- (the game clears a tooltip before every layout and as it takes it off) forgets it, and Held asks the game's
-- tooltips which of them has its fragment showing. One text a tooltip is all that is held.
local GM = GuildMarket
local Parts = GM.Parts
local Signal = GM.Signal
local Guard = GM.Guard
local Events = GM.Events
local Log = GM.Log

local find, byte = string.find, string.byte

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
-- The tooltip whose lines wait (Renew): it, the section they stand in, what it was laid for, every line of the section
-- (text, whether a divider is above it), and which of them the feature's are: `from` to `to`. tooltip nil: none.
local waits = { tooltip = nil, section = nil, label = nil, link = nil, name = nil, stack = nil, from = 0, to = 0,
  n = 0, texts = {}, divided = {} }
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
  if waits.tooltip == tooltip then
    waits.tooltip, waits.section = nil, nil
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

-- The count at the end of a title's name, " (200)"; 1 where there is none. Read in place: the digits, with the
-- separators a language may put among them, between the last " (" and the closing bracket.
local function Count(name)
  if type(name) ~= "string" or byte(name, -1) ~= 41 then
    return 1
  end
  local at, last = 0, nil
  repeat
    last = at
    at = find(name, " (", at + 1, true)
  until not at
  if last == 0 then
    return 1
  end
  local n = 0
  for i = last + 2, #name - 1 do
    local b = byte(name, i)
    if b >= 48 and b <= 57 then
      n = n * 10 + b - 48
    elseif b ~= 44 and b ~= 46 and b ~= 39 and b ~= 32 then
      return 1
    end
  end
  return n > 1 and n or 1
end

-- The label the game just laid the title in (AddItemTitle: the tooltip's own line, of the text `shows`), or nil.
local function TitleLabel(tooltip, shows)
  local pool = tooltip.labelPool
  local active = type(pool) == "table" and type(pool.GetActiveObjects) == "function" and pool:GetActiveObjects()
  if type(active) ~= "table" then
    return nil
  end
  for _, label in pairs(active) do
    if label:GetText() == shows then
      return label
    end
  end
  return nil
end

-- The title the game just laid says the slot's stack instead of the count it wrote (the header's "A title's
-- count"). Returns the name it now shows, or nil where it was left as the game laid it.
local function Retitle(tooltip, itemLink, name, stack)
  local shows = zo_strformat(SI_TOOLTIP_ITEM_NAME, name or GetItemLinkName(itemLink))
  local label = TitleLabel(tooltip, shows)
  if not label then
    Log.Once("tooltips title unfound", "ui U23", "tooltips: a title's label was not found; the price lines say which stack")
    return nil
  end
  local base = GetItemLinkName(itemLink)
  local renamed = stack > 1 and zo_strformat(SI_TOOLTIP_ITEM_NAME_WITH_QUANTITY, base, stack) or base
  local text = zo_strformat(SI_TOOLTIP_ITEM_NAME, renamed)
  local _, high = label:GetTextDimensions()
  label:SetText(text)
  local _, now = label:GetTextDimensions()
  if now > high then
    label:SetText(shows)
    Log.Once("tooltips title long", "ui U23", "tooltips: a title kept the game's count: the slot's took another line")
    return nil
  end
  local rows = tooltip.narrationText
  for r = 1, type(rows) == "table" and #rows or 0 do
    local row = rows[r]
    for c = 1, type(row) == "table" and #row or 0 do
      if row[c] == shows then
        row[c] = text
      end
    end
  end
  Log.Once("tooltips title", "ui U23", "tooltips: a title says the stack hovered (%s), not the bag's count (%s)", stack,
    Count(name))
  return renamed
end

-- The lines gathered (1 to count) into the section.
local function Fill(tooltip, section)
  local style, texture = tooltip:GetStyle("bodyDescription"), Divider()
  for i = 1, count do
    if divided[i] then
      section:AddTexture(texture, tooltip:GetStyle("dividerLine"))
    end
    section:AddLine(lines[i], style)
  end
end

-- What waits takes a copy of the lines gathered: the section's, all of them.
local function Copy()
  for i = 1, count > waits.n and count or waits.n do
    waits.texts[i], waits.divided[i] = i <= count and lines[i] or nil, i <= count and divided[i] or nil
  end
  waits.n = count
end

local function OnItemTitle(tooltip, itemLink, name)
  heldBy[tooltip] = itemLink
  Tell()
  count = 0
  local stack = Stack(tooltip, itemLink)
  if stack and stack ~= Count(name) then
    name = Retitle(tooltip, itemLink, name, stack) or name
  end
  local from, to, label = 0, 0, nil
  for i = 1, #features do
    local before = count
    local ran, isWaiting = Guard.Call(features[i].label, features[i].fn, itemLink, Add, name, stack)
    if not ran then
      count = before
    elseif isWaiting == true and count > before then
      from, to, label = before + 1, count, features[i].label
    end
  end
  if count == 0 then
    return
  end
  local section = tooltip:AcquireSection(tooltip:GetStyle("bodySection"))
  Fill(tooltip, section)
  tooltip:AddSection(section)
  if label then
    waits.tooltip, waits.section, waits.label, waits.from, waits.to = tooltip, section, label, from, to
    waits.link, waits.name, waits.stack = itemLink, name, stack
    Copy()
  end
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

-- The first of the game's tooltips in sight that holds an item (`only`: that one, where it is); nil with none.
local function InSight(only)
  for i = 1, #TYPES do
    local kind = rawget(_G, TYPES[i])
    local container = kind and GAMEPAD_TOOLTIPS:GetTooltipContainer(kind)
    local tooltip = container and container.tip and container.tip.tooltip
    if tooltip and heldBy[tooltip] and (not only or tooltip == only)
        and GAMEPAD_TOOLTIPS:GetTooltipFragment(kind):IsShowing() then
      return tooltip
    end
  end
  return nil
end

function Tooltips.Held()
  local tooltip = InSight(nil)
  return tooltip and heldBy[tooltip]
end

function Tooltips.Awaited()
  return waits.tooltip and InSight(waits.tooltip) and waits.link or nil
end

-- Whether the section is still one of the tooltip's own.
local function Stands(tooltip, section)
  for _, each in pairs(tooltip.sectionPool:GetActiveObjects()) do
    if each == section then
      return true
    end
  end
  return false
end

-- The parts laid under the section moved down by `by`, and the tooltip grown by as much.
local function Shift(tooltip, section, by)
  local root, contents = tooltip.layoutRootAnchor, tooltip.contentsControl
  for i = 1, contents:GetNumChildren() do
    local part = contents:GetChild(i)
    if part ~= section and part.offsetY and part.offsetY > section.offsetY then
      part.offsetY = part.offsetY + by
      part:ClearAnchors()
      part:SetAnchor(root, nil, root, part.offsetX, part.offsetY)
    end
  end
  tooltip.primaryCursor = tooltip.primaryCursor + by
  tooltip:AddToPrimaryDimension(by)
end

-- The section filled anew with the lines gathered, in its place (RENEWING, above).
local function Refill(tooltip, section)
  local high, narrated = section:GetPrimaryDimension(), section:GetNarrationText()
  section:Reset()
  Fill(tooltip, section)
  local by = section:GetPrimaryDimension() - high
  if by ~= 0 then
    Shift(tooltip, section, by)
  end
  local rows = tooltip.narrationText
  for r = 1, #rows do
    for c = 1, #rows[r] do
      rows[r][c] = rows[r][c] == narrated and section:GetNarrationText() or rows[r][c]
    end
  end
end

-- The waiting feature's lines gathered anew among the section's others. False where fn threw, or they are those that stand.
local function Gather(fn)
  count = 0
  for i = 1, waits.from - 1 do
    Add(waits.texts[i], waits.divided[i])
  end
  if not Guard.Call(waits.label, fn, waits.link, Add, waits.name, waits.stack) then
    return false
  end
  for i = waits.to + 1, waits.n do
    Add(waits.texts[i], waits.divided[i])
  end
  local same = count == waits.n
  for i = 1, same and count or 0 do
    same = same and lines[i] == waits.texts[i]
  end
  return not same
end

function Tooltips.Renew(fn)
  local tooltip, section = waits.tooltip, waits.section
  if not Tooltips.Awaited() then
    return false
  end
  waits.tooltip, waits.section = nil, nil
  if not Stands(tooltip, section) or not Gather(fn) then
    return false
  end
  Refill(tooltip, section)
  return true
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

function Tooltips.Beside(itemLink, stack)
  GAMEPAD_TOOLTIPS:SetTooltipResetScrollOnClear(GAMEPAD_RIGHT_TOOLTIP, false)
  if stack and stack > 1 then
    GAMEPAD_TOOLTIPS:LayoutItemWithStackCountSimple(GAMEPAD_RIGHT_TOOLTIP, itemLink, stack)
  else
    GAMEPAD_TOOLTIPS:LayoutItem(GAMEPAD_RIGHT_TOOLTIP, itemLink)
  end
  Laid(itemLink)
end

Tooltips.Count = Count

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
