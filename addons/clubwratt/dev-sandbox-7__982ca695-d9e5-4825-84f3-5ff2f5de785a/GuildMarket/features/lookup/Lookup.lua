-- Lookup: from any item in the game's own gamepad screens, one held button, "Market" (Triangle held), that shows
-- that item in the Market; and in the chat's history (Lookup.LISTINGS) "View Listings" (Square held) beside it, the
-- item's Listings, as Square held is wherever the add-on meets an item.
--
-- The item is the one whose gamepad tooltip is in sight (Tooltips.Held). The buttons are put on the strip the first
-- time an item's tooltip is up in one of the scenes named below while that scene is shown, and taken off as the
-- scene hides; they are in sight only while an item's tooltip is. Where another button holds the same hold in a
-- scene, the lookup has no button on that hold there (one "ui U04" line names it) and its others stand. A scene not
-- named here gets nothing. The scenes are watched from the add-on's load; one the game makes later is watched from
-- the first item tooltip laid out in it, and has its buttons from its next showing (one "ui:" line says so).
--
-- In the chat's history the item in sight is the link of the message under the cursor that the tooltip shows: the
-- game lays each link's tooltip as the D-pad steps through a message's links (ZO_GamepadLinks:Show, through
-- GAMEPAD_TOOLTIPS:LayoutLink and an item's AddItemTitle: zo_gamepadlinks.lua:294-312, zo_tooltip.lua:1279-1287),
-- so Tooltips.Held follows the step; a link that is no item (a collectible, an achievement, a guild) lays no item
-- title, and has no button. Triangle held there is the Market's press as in every scene (James, 2026-12-16: "there
-- is no hold triangle to open the market"): the chat's own buttons and the links' hold no Triangle held
-- (chatmenu_gamepad.lua:112-189, zo_gamepadlinks.lua:54-112), and Preview Anywhere holds Square held on every link,
-- so with it installed the Market is the one button of the lookup's in the chat. Square held is the item feature's
-- action, Actions.Get("listingsOf").run(link, from): its Listings pushed over the chat, or its card where they
-- cannot open. Whichever opened over the chat, where the cursor stood (Chat.Spot, read at the press) is given back
-- as the chat shows again after the screen went down for it: the message and the link he had stepped to
-- (Chat.Return), with one "ui U22" line; the game's own showing would put the cursor in the text input.
--
-- What a press of Market does is the flow "lookup":
--   "open the market"     in a scene named as the player's own menu (the inventory), with no interaction under way
--                         and room (PUSH_MB) for the Market's reading and the game's own save of the menu it
--                         hides, pushed over it; in a scene named with a host of the shell's (the bank's and the
--                         guild bank's, features/lookup/Bank: a scene shown over either would end the
--                         interaction), with room (INSIDE_MB) for the Market's reading and the host not busy
--                         (LookupBank.Busy: the guild bank still fetching its items), inside that scene, so the
--                         bank stays open. Either way the same: the Market's filters and words as they stand are
--                         kept aside (below), the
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
--   Lookup.LISTINGS  by scene name: the scenes of SCENES where View Listings stands beside the Market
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

local Lookup = {}

Lookup.PLACE = "market"
Lookup.SEEK_MS = 30000
Lookup.SCENES = {
  gamepad_inventory_root = true,              -- the inventory and the craft bag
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
Lookup.LISTINGS = {
  [Chat.SCENE] = true,                        -- the chat's history (James, 2026-12-16: "if somehow they posted
                                              -- multiple, it will search for the one that we're currently tabbed to")
}
-- The room the Market's push over a menu needs: its reading, and the game's own save as the menu hides, billed
-- to the add-ons' pool while a press of an add-on runs (+8.6 to +9.6 MB in the old add-on's console log).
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
local inSight = false           -- whether the strip last showed the button in sight (as Put or a refresh left it)
local looking = nil             -- stops the look at the next frame, while one is pending
local free = {}                 -- scratch: the buttons put in the scene shown, those whose hold is free there
local watched = {}              -- by scene name: true once its changes are heard
local values = {}               -- scratch: the Market's filter values by id
local spotId, spotLink = nil, nil   -- where the chat's cursor stood at a press whose screen opened over it
local returning = false         -- the screen went down for the chat: the cursor goes back as it shows

local function Pressed()
  local link = Tooltips.Held()
  if link then
    Flow.Start("lookup", { link = link, scene = shown })
  end
end

local function Held()
  return Tooltips.Held() ~= nil
end

local MARKET = { button = "quinary", name = "Market", run = Pressed, shown = Held }

-- Where the chat's cursor stood at a press whose screen opened over the chat, kept for Return; id and n are read by
-- Chat.Spot before the screen is pushed (the chat's own hiding lets its links go). A press elsewhere keeps nothing.
local function Opened(opened, scene, id, n)
  spotId, spotLink, returning = nil, nil, false
  if opened and scene == Chat.SCENE then
    spotId, spotLink = id, n
  end
  return opened
end

-- Square held in the chat's history: the item's Listings.
local function Listings()
  local link = Tooltips.Held()
  if not link then
    return
  end
  local scene, id, n = shown, Chat.Spot()
  Opened(Actions.Get("listingsOf").run(link, { name = scene, scene = scene }), scene, id, n)
end

local LISTED = { button = "quaternary", name = "View Listings", run = Listings, shown = Held }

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

-- The buttons onto the strip, where an item's tooltip is up in the scene shown: each whose hold is free there.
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
  if Lookup.LISTINGS[shown] then
    Offer(LISTED)
  end
  passed = #free == 0 and shown or nil
  if not passed then
    off, refresh = Input.Buttons("the lookup", free)
    inSight = true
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
    Put()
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

-- The button put, or refreshed where what it shows has changed: an item in sight or none (its words never change).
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
    return
  end
  local held = Tooltips.Held() ~= nil
  if refresh and held ~= inSight then
    inSight = held
    refresh()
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

-- Why the Market is not opened for this press; nothing where it may be. `where` is the scene's value in SCENES.
local function Barred(item, where)
  local interaction = rawget(_G, "GetInteractionType")
  if not item then
    return "no listing of the item was ever read"
  elseif not where or (where == true and (not interaction or interaction() ~= INTERACTION_NONE)) then
    return "a scene shown here would end what the player is doing"
  elseif not Nav.Place(Lookup.PLACE) then
    return "the Market has no place for a lookup"
  elseif where ~= true then
    return not Room.For(INSIDE_MB) and "no room for the Market's reading" or LookupBank.Busy(where)
  elseif not Room.For(PUSH_MB) then
    return "no room for the Market's reading and the game's save of the menu"
  end
  return nil
end

Flow.Step("open the market", function(_, context)
  local link, scene = context.link, context.scene
  local item, kind = Items.Find(link)
  local where = Lookup.SCENES[scene]
  local why = Barred(item, where)
  if not why then
    context.item, context.name = item, Items.Name(item)
    local market = Nav.Place(Lookup.PLACE)
    local chosen = Aside(market)
    ShowItem(market, context.name)
    local host = where ~= true and where or nil
    local id, n = Chat.Spot()
    if Opened(Shell.Open(Lookup.PLACE, { item = item, kind = kind }, { cursor = "held", host = host }), scene, id, n) then
      Log.Add("ui U04", "lookup: pressed in %s on %s: the Market is asked for, on its name%s; %s", scene, context.name,
        host and ", inside the scene" or "", chosen and "its filters kept aside, " .. chosen .. " of them chosen there"
        or "the filters an earlier lookup kept aside stand")
      return Flow.NEXT
    end
    why = "the Market did not open" .. (host and " inside the scene" or "")
    PutBack(why)
  end
  local card = Actions.Get("card")
  if card then
    card.run(link, { name = Lookup.PLACE, scene = scene })
  end
  Log.Add("ui U04", "lookup: pressed in %s: %s: %s", scene, why, card and "the item's card instead" or "and no card to show")
  return Flow.End(card and "card" or "nothing")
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
