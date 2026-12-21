-- Lookup: on any item in the game's own gamepad screens, the add-on's two held buttons, the same two wherever it
-- meets an item (James, 2026-12-17: "holding square to open the listings, and ... holding triangle to open the market
-- filterd to that item. That should pretty much be the user experience everywhere"): "Market" (Triangle held), which
-- shows that item in the Market, and "View Listings" (Square held), the item's Listings. Market stands in every
-- scene named below; View Listings in those where a screen of the add-on's can open (SCENES' value a host or true),
-- since where only the card can show one button to it is enough. The trader's tabs and Create Listing, whose item is
-- no tooltip's, put the same two on their own strips and run them by id: the item feature's `listingsOf` and this
-- file's `marketOf`.
--
-- The item is the one whose gamepad tooltip is in sight (Tooltips.Held). The buttons are put on the strip the first
-- time an item's tooltip is up in one of the scenes named below while that scene is shown, and taken off as the
-- scene hides; they are in sight only while an item's tooltip is. Where another button holds the same hold in a
-- scene, the lookup has no button on that hold there (one "ui U04" line names it) and its others stand. A scene not
-- named here gets nothing. The scenes are watched from the add-on's load; one the game makes later is watched from
-- the first item tooltip laid out in it, and has its buttons from its next showing (one "ui:" line says so).
--
-- In a scene whose lists put Square held on the strip themselves (GROUPS: the Inventory's item lists, for the game's
-- Preview of an item it can preview; the bank's, for Stow All Furniture on the furnishing vault's deposit side) View
-- Listings is no button of the lookup's own: put beside such a list's group it would be a second button on one
-- keybind, and the strip keeps the later of two (zo_keybindstrip.lua:322-344). It is put into each of the scene's own
-- groups instead, once and for good (Input.Share), so the game shows it and takes it off with its own: a button of
-- the group where the group has none on that hold (the Inventory's category list and Craft Bag), and where it has
-- one, that one button shared: the game's wherever the game shows it, View Listings on every other item.
--
-- In the chat's history the item in sight is the link of the message under the cursor that the tooltip shows: the
-- game lays each link's tooltip as the D-pad steps through a message's links (ZO_GamepadLinks:Show, through
-- GAMEPAD_TOOLTIPS:LayoutLink and an item's AddItemTitle: zo_gamepadlinks.lua:294-312, zo_tooltip.lua:1279-1287),
-- so Tooltips.Held follows the step; a link that is no item (a collectible, an achievement, a guild) lays no item
-- title, and has no button. Triangle held there is the Market's press as in every scene (James, 2026-12-16: "there
-- is no hold triangle to open the market"): the chat's own buttons and the links' hold neither hold
-- (chatmenu_gamepad.lua:112-189, zo_gamepadlinks.lua:54-112). Preview Anywhere held Square held on every link up to
-- its 1.4.3, and has its Preview on Square pressed from the build after. Square held is the item feature's
-- action, Actions.Get("listingsOf").run(link, from): the item's Listings inside the scene's host, or pushed over the
-- chat; its card where they cannot open, or where the host is busy (LookupBank.Busy, LookupInventory.Busy: one
-- "ui U22" line says so). Whichever opened over the chat, where the cursor stood (Chat.Spot, read at the press) is given back
-- as the chat shows again after the screen went down for it: the message and the link he had stepped to
-- (Chat.Return), with one "ui U22" line; the game's own showing would put the cursor in the text input.
--
-- What a press of Market does is the flow "lookup", begun here by the button and from the trader's tabs and Create
-- Listing by the action `marketOf`, Actions.Get("marketOf").run(link, from): from.name the words for where he
-- pressed, from.host the shell's host the Market opens inside (the trader's, Create Listing's), from.given what the
-- card is handed where no screen opens.
--   "open the market"     in a scene named with a host of the shell's (the bank's and the guild bank's,
--                         features/lookup/Bank: a scene shown over either would end the interaction; the
--                         inventory's, features/lookup/Inventory: the inventory asks the console for a save as it
--                         hides, billed to the add-ons' pool inside the press), with room (INSIDE_MB) for the
--                         Market's reading and the host not busy (LookupBank.Busy: the guild bank still fetching
--                         its items; LookupInventory.Busy: another tab or the game's preview has the inventory),
--                         inside that scene, so the scene under it never hides; in a scene named as the player's
--                         own menu (the chat's history), with no interaction under way and room (PUSH_MB), pushed
--                         over it. Either way the same: the Market's filters and words as they stand are kept
--                         aside (below), the
--                         Market is set to show the item (its name in the search; every tick off, nothing left
--                         out, every choice at its first option, since a filter chosen there could hide it), and
--                         the Market tab is opened, tabs and all, given { item, kind } with the cursor word
--                         "held": the Market's view lands the cursor on that item's row, and Back returns to the
--                         screen he was in. Everywhere else (a scene shown over a vendor or a station ends it),
--                         with no room, where the host is busy or refuses (its scene no longer on show), or
--                         for an item no listing was ever read of: the item's card, by the action "card"
--                         (card.run(link, place)), in place, with one line saying why.
--   "seek the held row"   waits for the Market's first reading ("market read") and writes one line saying where
--                         the cursor is; given up at SEEK_MS with one line (the game dropped the scene it was
--                         asked to show, or the rows never came), and what was kept aside is put back where the
--                         screen never came up; ended where the screen hides first.
--
-- Kept aside: one copy of the Market's filters and words, in the saved choices under ASIDE, taken at a press where
-- none is kept (a second lookup before the screen is left finds the first standing), and put back as the Market's
-- own as the screen is left, whatever was changed meanwhile and on whichever tab: Back, or any other way out. It is
-- saved, so a reload while the screen is up finds it as the add-on loads and puts it back then. The Market's sort
-- is left as it stands: it hides nothing.
--
--   Lookup.PLACE     "market"
--   Lookup.SCENES    by scene name: true where the Market may be opened over it, a host's name where inside it,
--                    false where only the card
--   Lookup.SEEK_MS   30,000
--
-- Read from the game here, beside the adapters: GetInteractionType (public). Whether another button holds the
-- hold is the pad's to say (Input.Taken).
local GM = GuildMarket
local Parts = GM.Parts
local Log = GM.Log
local Signal = GM.Signal
local Flow = GM.Flow
local Room = GM.Room
local Loop = GM.Loop
local Events = GM.Events
local Scenes = GM.Scenes
local Input = GM.Input
local Tooltips = GM.Tooltips
local Items = GM.Items
local Choices = GM.Choices
local Views = GM.Views
local Actions = GM.Actions
local Nav = GM.Nav
local Page = GM.Page
local Shell = GM.Shell
local Chat = GM.Chat
local LookupBank = GM.LookupBank
local LookupInventory = GM.LookupInventory

local Lookup = {}

Lookup.PLACE = "market"
Lookup.SEEK_MS = 30000
Lookup.SCENES = {
  [LookupInventory.SCENE] = LookupInventory.HOST,   -- the inventory and the craft bag
  [Chat.SCENE] = true,                        -- the chat's history (the main menu's Text Chat)
  [LookupBank.SCENE] = LookupBank.HOST,       -- the bank, a house's storage and the furnishing vault
  [LookupBank.GUILD_SCENE] = LookupBank.GUILD_HOST,   -- the guild bank
  gamepad_store = false,                      -- a vendor, a fence
  gamepad_smithing_refine = false,            -- the crafting stations
  gamepad_smithing_deconstruct = false,
  gamepad_smithing_improvement = false,
  gamepad_enchanting_extraction = false,
  gamepad_enchanting_creation = false,
  gamepad_alchemy_creation = false,
  universalDeconstructionSceneGamepad = false,
  gamepadTrade = false,                       -- the trade window
  lootGamepad = false,                        -- the loot windows
  lootInventoryGamepad = false,
  companionEquipmentGamepad = false,          -- a companion's gear
}
-- By scene: what answers the groups of buttons the scene's own lists put on the strip, where one of them holds Square
-- held (the screen's hands: its file). View Listings goes into those groups there, never beside them.
local GROUPS = { [LookupInventory.SCENE] = LookupInventory.Groups, [LookupBank.SCENE] = LookupBank.Groups }
-- The room the Market's push over a menu needs: its reading, and a save of the game's as a menu hides, billed to
-- the add-ons' pool while a press of an add-on runs (+8.6 to +9.6 MB in the old add-on's console log, over the
-- inventory, which is a host now).
local PUSH_MB = 10
-- The room the Market inside a game scene needs: its reading alone, no menu hiding and so no save of the game's; the
-- room the Market's own reading is refused under (features/market/View.lua, MarketView.READ_MB: features share no
-- module, so the figure is repeated with its reason).
local INSIDE_MB = 1
local READ, HIDING = "market read", "screen hiding"
local ASIDE = "lookup"          -- the saved choices that hold what is kept aside: "aside" and "aside <filter id>"

local shown = nil               -- the named scene that is shown now
local passed = nil              -- the scene in which other buttons hold every hold of the lookup's
local off, refresh = nil, nil   -- the buttons on the strip
local sharing = {}              -- what refreshes View Listings in each of the shown scene's own groups (GROUPS)
local inSight = false           -- whether the strip last showed the buttons in sight (as a refresh left them)
local looking = nil             -- stops the look at the next frame, while one is pending
local free = {}                 -- scratch: the buttons put in the scene shown, those whose hold is free there
local watched = {}              -- by scene name: true once its changes are heard
local values = {}               -- scratch: the Market's filter values by id
local spotId, spotLink = nil, nil   -- where the chat's cursor stood at a press whose screen opened over it
local returning = false         -- the screen went down for the chat: the cursor goes back as it shows

local function Pressed()
  local link = Tooltips.Held()
  if link then
    Flow.Start("lookup", { link = link, scene = shown, where = Lookup.SCENES[shown] })
  end
end

local function Held()
  return Tooltips.Held() ~= nil
end

local MARKET = { button = "quinary", name = "Market", run = Pressed, shown = Held, among = true }

-- The Market on an item met on a screen of the game's whose item is no tooltip's, by the action's id.
Actions.Declare({ id = "marketOf", label = "Market", run = function(link, from)
  Flow.Start("lookup", { link = link, scene = from.name, where = from.host or false, given = from.given })
end })

-- Where the chat's cursor stood at a press whose screen opened over the chat, kept for Return; id and n are read by
-- Chat.Spot before the screen is pushed (the chat's own hiding lets its links go). A press elsewhere keeps nothing.
local function Opened(opened, scene, id, n)
  spotId, spotLink, returning = nil, nil, false
  if opened and scene == Chat.SCENE then
    spotId, spotLink = id, n
  end
  return opened
end

-- Why the add-on's screen may not sit inside the host now, by the host's own state; nil where it may, or with none.
local function Busy(host)
  return LookupBank.Busy(host) or LookupInventory.Busy(host)
end

-- Square held: the item's Listings, inside the scene's host or pushed over the chat; the card where the host is busy.
local function Listings()
  local link = Tooltips.Held()
  if not link then
    return
  end
  local scene, id, n = shown, Chat.Spot()
  local where = Lookup.SCENES[scene]
  local host = where ~= true and where or nil
  local why = host and Busy(host)
  if why then
    local card = Actions.Get("card")
    local carded = card and card.run(link, { name = scene, scene = scene })
    Log.Add("ui U22", "View Listings from %s: %s: %s", scene, why, carded and "the item's card instead"
      or "and no card to show")
    return
  end
  Opened(Actions.Get("listingsOf").run(link, { name = scene, scene = scene, host = host }), scene, id, n)
end

local LISTED = { button = "quaternary", name = "View Listings", run = Listings, shown = Held, among = true }

local function Take()
  if off then
    off()
    off, refresh = nil, nil
  end
  if looking then
    looking()
    looking = nil
  end
end

-- The button among those put in the scene shown where its hold is free there; one line where another holds it.
local function Offer(spec)
  if Input.Taken(spec.button) then
    Log.Add("ui U04", "lookup: no %s in %s: another button holds its hold there", spec.name, shown)
  else
    free[#free + 1] = spec
  end
end

-- The buttons onto the strip, where an item's tooltip is up in the scene shown: each whose hold is free there. View
-- Listings where a screen can open, and only where the scene's own groups do not carry it (GROUPS).
local function Put()
  if off or not shown or passed == shown or not Tooltips.Held() then
    return
  end
  local dialog = rawget(_G, "ZO_Dialogs_IsShowingDialog")
  if dialog and dialog() then
    return
  end
  for i = #free, 1, -1 do
    free[i] = nil
  end
  Offer(MARKET)
  if Lookup.SCENES[shown] and not GROUPS[shown] then
    Offer(LISTED)
  end
  passed = #free == 0 and shown or nil
  if not passed then
    off, refresh = Input.Buttons("the lookup", free)
  end
end

-- View Listings into each of the shown scene's own groups of buttons, once and for good; what refreshes each kept.
local function Share(name)
  for i = #sharing, 1, -1 do
    sharing[i] = nil
  end
  local groups = GROUPS[name] and GROUPS[name]()
  for i = 1, groups and #groups or 0 do
    sharing[i] = Input.Share(groups[i], "the lookup", LISTED)
  end
end

-- Every button of the lookup's asks its showing again.
local function Refresh()
  if refresh then
    refresh()
  end
  for i = 1, #sharing do
    sharing[i]()
  end
end

-- The chat shown again after the screen went down for it: the cursor back where it stood.
local function Return()
  local id, n = spotId, spotLink
  spotId, spotLink, returning = nil, nil, false
  local at, of = Chat.Return(id, n)
  if at then
    Log.Add("ui U22", "back in the chat's history: the cursor on the message, its link %s of %s", at, of)
  else
    Log.Add("ui U22", "back in the chat's history: the message has left it; the game's own text input has the cursor")
  end
end

local function OnScene(name, state)
  if state == "shown" then
    shown, passed = name, nil
    if returning and name == Chat.SCENE then
      Return()
    end
    Share(name)
    Put()
    inSight = Tooltips.Held() ~= nil
    Refresh()
  elseif state == "hiding" and shown == name then
    Take()
    shown = nil
  end
end

local function Watch(name)
  watched[name] = Scenes.Watch(name, "the lookup's scene", function(state)
    OnScene(name, state)
  end) ~= nil
  return watched[name]
end

-- The buttons put, or refreshed where what they show has changed: an item in sight or none (their words never change).
-- Looked at once, on the frame after a tooltip's change, never inside it: the game clears a tooltip before each
-- layout, so a move of the cursor is a clear and a layout in one call and the button stays as it was; and it adds
-- the tooltip's fragment, which Held asks, only once the layout has returned (zo_tooltip_gamepad.lua:31-44), so
-- inside the layout a tooltip cleared just before (ClearTooltip takes the fragment off, :156-168) or laid first in
-- this scene reads as out of sight. The chat's history clears its tooltip at every move to a message
-- (chatmenu_gamepad.lua:285-291 and :476-484, through ZO_GamepadLinks:ResetLinks and Hide, zo_gamepadlinks.lua:
-- 197-204, :230-238), so a button put only inside the layout never came there.
local function Look()
  looking = nil
  if not refresh then
    Put()
  end
  local held = Tooltips.Held() ~= nil
  if held ~= inSight then
    inSight = held
    Refresh()
  end
end

local function OnTooltip()
  if shown then
    looking = looking or Events.Later("the lookup's button", 0, Look)
    return
  end
  -- A named scene the game made after the add-on loaded is watched from its first item tooltip on.
  local name = Scenes.Current()
  if name and Lookup.SCENES[name] ~= nil and not watched[name] and Watch(name) then
    Log.Add("ui U04", "lookup: the scene %s was made after the add-on loaded: its button comes at its next showing", name)
  end
end

-- The Market's filters and words as they stand, kept aside where nothing is kept yet. Answers how many were chosen
-- there (a choice kept, words typed); nil where what an earlier lookup kept aside stands.
local function Aside(market)
  if Choices.Get(ASIDE, "aside", false) then
    return nil
  end
  Page.Kept(market, values)
  local list, chosen = Views.Get(market.view).filters or {}, 0
  for i = 1, #list do
    local value = values[list[i].id]
    Choices.Set(ASIDE, "aside " .. list[i].id, value)
    if value ~= nil and value ~= "" then
      chosen = chosen + 1
    end
  end
  Choices.Set(ASIDE, "aside", true)
  return chosen
end

-- What was kept aside, put back as the Market's own and taken out of the saved choices; nothing where none is kept.
local function PutBack(why)
  if not Choices.Get(ASIDE, "aside", false) then
    return
  end
  local market = Nav.Place(Lookup.PLACE)
  local list = Views.Get(market.view).filters or {}
  for i = 1, #list do
    local name = "aside " .. list[i].id
    values[list[i].id] = Choices.Get(ASIDE, name, nil)
    Choices.Set(ASIDE, name, nil)
  end
  Choices.Set(ASIDE, "aside", nil)
  Page.Keep(market, values)
  Log.Add("ui U04", "lookup: the Market's filters kept aside are put back: %s", why)
end

-- The Market set to show the item whatever was chosen there: its name in the search, every tick off, nothing
-- left out, every choice at its first option (the one that leaves everything in).
local function ShowItem(market, name)
  local list = Views.Get(market.view).filters or {}
  for i = 1, #list do
    local filter = list[i]
    local value = nil
    if filter.kind == "words" then
      value = name
    elseif filter.kind == "tick" then
      value = false
    elseif filter.kind == "set" then
      value = ""
    elseif filter.kind == "choice" then
      value = filter.options[1].id
    end
    values[filter.id] = value
  end
  Page.Keep(market, values)
end

-- Why the Market is not opened for this press; nothing where it may be. `where` is the scene's value in SCENES, or
-- the host a press by `marketOf` named.
local function Barred(item, where)
  local interaction = rawget(_G, "GetInteractionType")
  if not item then
    return "no listing of the item was ever read"
  elseif not where or (where == true and (not interaction or interaction() ~= INTERACTION_NONE)) then
    return "a scene shown here would end what the player is doing"
  elseif not Nav.Place(Lookup.PLACE) then
    return "the Market has no place for a lookup"
  elseif where ~= true then
    return not Room.For(INSIDE_MB) and "no room for the Market's reading" or Busy(where)
  elseif not Room.For(PUSH_MB) then
    return "no room for the Market's reading and the game's save of the menu"
  end
  return nil
end

Flow.Step("open the market", function(_, context)
  local link, scene = context.link, context.scene
  local item, kind = Items.Find(link)
  local where = context.where
  local why = Barred(item, where)
  if not why then
    context.item, context.name = item, Items.Name(item)
    local market = Nav.Place(Lookup.PLACE)
    local chosen = Aside(market)
    ShowItem(market, context.name)
    local host = where ~= true and where or nil
    local id, n = Chat.Spot()
    if Opened(Shell.Open(Lookup.PLACE, { item = item, kind = kind }, { cursor = "held", host = host }), scene, id, n) then
      Log.Add("ui U04", "lookup: pressed in %s on %s: the Market is asked for, on its name%s; %s", scene,
        context.name, host and ", inside the scene" or ", pushed over it", chosen and "its filters kept aside, "
        .. chosen .. " of them chosen there" or "the filters an earlier lookup kept aside stand")
      return Flow.NEXT
    end
    why = "the Market did not open" .. (host and " inside the scene" or "")
    PutBack(why)
  end
  -- (The card refuses an item the facts hold nothing of, and tells him so itself: features/item/Card.lua.)
  local card = Actions.Get("card")
  local carded = card ~= nil and card.run(link, { name = Lookup.PLACE, scene = scene, given = context.given }) ~= false
  Log.Add("ui U04", "lookup: pressed in %s: %s: %s", scene, why, carded and "the item's card instead" or
    "and no card to show")
  return Flow.End(carded and "card" or "nothing")
end)

Flow.Step("seek the held row", function(_, context, signal, place, rows)
  if signal == Flow.TIMEOUT then
    Log.Add("ui U04", "lookup: the seek for %s was given up after %s s: the Market's rows had not come", context.name,
      Lookup.SEEK_MS / 1000)
    if not Shell.Place() then
      PutBack("the Market never came up")
    end
    return Flow.End("gave up")
  elseif signal == HIDING then
    return Flow.End("hidden")
  elseif signal ~= READ or place ~= Lookup.PLACE then
    return Flow.Wait(Lookup.SEEK_MS, READ, HIDING)
  end
  Log.Add("ui U04", "lookup: the Market shows %s, %s rows: %s", context.name, rows,
    Shell.Row() == context.item and "the cursor on the held item's row" or "the held item has no row")
  return Flow.NEXT
end)

Flow.Define("lookup", { "open the market", "seek the held row" }, { whileRunning = "replace" })

-- Whichever way the screen goes, what a lookup kept aside is put back; and where it goes for the chat it came from,
-- the chat's cursor goes back as the chat shows.
Signal.On(HIDING, function()
  PutBack("the screen was left")
  returning = spotId ~= nil and Scenes.Next() == Chat.SCENE
  if not returning then
    spotId, spotLink = nil, nil
  end
end)

-- The part placed at the load, its setting read by then (game/Parts: decided as the facts open).
Signal.On(Loop.LOADED, function()
  if Parts.lookup then
    Tooltips.Hear("the lookup's button", OnTooltip)
    for name in pairs(Lookup.SCENES) do
      Watch(name)
    end
  end
  -- The saved choices are in by now ("facts opened" comes first): a reload with the screen up kept them aside.
  PutBack("kept aside when the UI was loaded again")
end)

GM.Lookup = Lookup
