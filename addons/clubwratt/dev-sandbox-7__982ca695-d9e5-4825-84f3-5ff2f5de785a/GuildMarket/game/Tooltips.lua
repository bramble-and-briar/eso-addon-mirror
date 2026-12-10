-- Tooltips: the game's gamepad item tooltips. Two uses: lines of the add-on's on every item tooltip the game
-- lays out, and the tooltip beside the screen for the row under the cursor.
--
--   Tooltips.Lines(label, fn)   registers a feature's lines: fn(itemLink, add, name) is called for each item
--                               tooltip the game lays out, and add(text, divided) adds one line under the game's
--                               own; divided true draws the game's divider line above it, and add then returns
--                               whether it is drawn (false where the game gives no divider's texture).
--                               name is the title's name as the game handed it, "Rosin (200)" where the tooltip
--                               is of a stack (the game's SI_TOOLTIP_ITEM_NAME_WITH_QUANTITY), nil where the game
--                               handed none. Returns
--                               what takes the feature's lines away. fn answers from what is held ready: it
--                               runs inside the frame that draws the tooltip
--   Tooltips.Held()             the link of the item whose gamepad tooltip is in sight now (the item under the
--                               cursor of a screen of the game's); nil with none
--   Tooltips.Hear(label, fn)    fn() whenever an item tooltip was laid out or a tooltip that held an item was
--                               cleared, so a button that follows Held can ask again. Returns what stops it
--   Tooltips.Beside(itemLink)   the game's own tooltip of that item, to the right of the screen (the add-on's
--                               lines come with it, through the hook below)
--   Tooltips.Words(title, text) a title and words there instead
--   Tooltips.Clear()            nothing there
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
-- How the item in sight is known: the same hook keeps the link by tooltip, a second one on ZO_Tooltip:ClearLines
-- (the game clears a tooltip before every layout and as it takes it off) forgets it, and Held asks the game's
-- tooltips which of them has its fragment showing. One text a tooltip is all that is held.
local GM = GuildMarket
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

local function Tell()
  for i = 1, #hearers do
    Guard.Call(hearers[i].label, hearers[i].fn)
  end
end

local function OnClear(tooltip)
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

local function OnItemTitle(tooltip, itemLink, name)
  heldBy[tooltip] = itemLink
  Tell()
  count = 0
  for i = 1, #features do
    local before = count
    if not Guard.Call(features[i].label, features[i].fn, itemLink, Add, name) then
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

function Tooltips.Beside(itemLink)
  GAMEPAD_TOOLTIPS:LayoutItem(GAMEPAD_RIGHT_TOOLTIP, itemLink)
end

function Tooltips.Words(title, text)
  GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(GAMEPAD_RIGHT_TOOLTIP, title, text or "")
end

function Tooltips.Clear()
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

Events.Hook(ZO_Tooltip, "AddItemTitle", "the add-on's tooltip lines", OnItemTitle)
Events.Hook(ZO_Tooltip, "ClearLines", "a tooltip cleared", OnClear)

GM.Tooltips = Tooltips
