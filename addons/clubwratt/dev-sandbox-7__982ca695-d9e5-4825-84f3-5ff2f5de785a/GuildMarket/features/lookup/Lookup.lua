-- Lookup: from any item in the game's own gamepad screens, one held button, "Market" (Triangle held), that shows
-- that item in the Market.
--
-- The item is the one whose gamepad tooltip is in sight (Tooltips.Held). The button is put on the strip the first
-- time an item's tooltip is up in one of the scenes named below while that scene is shown, and taken off as the
-- scene hides; it is in sight only while an item's tooltip is. Where another button holds the same hold in a
-- scene, the lookup has no button there. A scene not named here gets nothing. The scenes are watched from the
-- add-on's load; one the game makes later is watched from the first item tooltip laid out in it, and has its
-- button from its next showing (one "ui:" line says so).
--
-- What a press does is the flow "lookup":
--   "open the market"     in a scene named as the player's own menu (the inventory), with no interaction under way
--                         and room (PUSH_MB) for the Market's reading and the game's own save of the menu it
--                         hides: the Market's filters and words as they stand are kept aside (below), the Market
--                         is set to show the item (its name in the search; every tick off, nothing left out,
--                         every choice at its first option, since a filter chosen there could hide it), and the
--                         Market tab is opened, tabs and all, given { item, kind } with the cursor word "held":
--                         the Market's view lands the cursor on that item's row, and Back returns to the scene
--                         he was in. Everywhere else (a scene shown over a bank, a vendor or a station ends it),
--                         with no room, or for an item no listing was ever read of: the item's card, by the
--                         action "card" (card.run(link, place)), in place.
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
--   Lookup.SCENES    by scene name: true where the Market may be opened over it, false where only the card
--   Lookup.SEEK_MS   30,000
--
-- Read from the game here, beside the adapters: GetInteractionType (public), and the keybind strip's own table
-- of the keybinds in use (KEYBIND_STRIP.keybinds, as the old add-on read it) to stay off another button's hold.
local GM = GuildMarket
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

local Lookup = {}

Lookup.PLACE = "market"
Lookup.SEEK_MS = 30000
Lookup.SCENES = {
  gamepad_inventory_root = true,              -- the inventory and the craft bag
  gamepad_banking = false,                    -- the bank and the house banks
  gamepad_guild_bank = false,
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
-- The room the Market's push over a menu needs: its reading, and the game's own save as the menu hides, billed
-- to the add-ons' pool while a press of an add-on runs (+8.6 to +9.6 MB in the old add-on's console log).
local PUSH_MB = 10
local READ, HIDING = "market read", "screen hiding"
local HOLD = Input.BUTTONS.quinary
local ASIDE = "lookup"          -- the saved choices that hold what is kept aside: "aside" and "aside <filter id>"

local shown = nil               -- the named scene that is shown now
local passed = nil              -- the scene in which another button holds the hold
local off, refresh = nil, nil   -- the button on the strip
local inSight = false           -- whether the strip last showed the button in sight (as Put or a refresh left it)
local looking = nil             -- stops the look at the next frame, while one is pending
local watched = {}              -- by scene name: true once its changes are heard
local values = {}               -- scratch: the Market's filter values by id

local function Pressed()
  local link = Tooltips.Held()
  if link then
    Flow.Start("lookup", { link = link, scene = shown })
  end
end

local BUTTON = { { button = "quinary", name = "Market", run = Pressed, shown = function() return Tooltips.Held() ~= nil end } }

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

-- The button onto the strip, where an item's tooltip is up in the scene shown and the hold is free there.
local function Put()
  if off or not shown or passed == shown or not Tooltips.Held() then
    return
  end
  local dialog = rawget(_G, "ZO_Dialogs_IsShowingDialog")
  if dialog and dialog() then
    return
  end
  local preferred = KEYBIND_STRIP.keybindsByGamepadPreferredKeybind
  if KEYBIND_STRIP.keybinds[HOLD] ~= nil or (type(preferred) == "table" and preferred[HOLD] ~= nil) then
    passed = shown
    Log.Add("ui", "lookup: no button in %s: another button holds its hold there", shown)
    return
  end
  off, refresh = Input.Buttons("the lookup", BUTTON)
  inSight = true
end

local function OnScene(name, state)
  if state == "shown" then
    shown, passed = name, nil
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

-- The button refreshed where what it shows has changed: an item in sight or none (its words never change). Looked
-- at once, on the frame after a tooltip's change, since the game clears a tooltip before each layout: a move of the
-- cursor is a clear and a layout in one call, and the button stays as it was.
local function Look()
  looking = nil
  local held = Tooltips.Held() ~= nil
  if refresh and held ~= inSight then
    inSight = held
    refresh()
  end
end

local function OnTooltip()
  if shown then
    if refresh then
      looking = looking or Events.Later("the lookup's button", 0, Look)
    else
      Put()
    end
    return
  end
  -- A named scene the game made after the add-on loaded is watched from its first item tooltip on.
  local name = Scenes.Current()
  if name and Lookup.SCENES[name] ~= nil and not watched[name] and Watch(name) then
    Log.Add("ui", "lookup: the scene %s was made after the add-on loaded: its button comes at its next showing", name)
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
  Log.Add("ui", "lookup: the Market's filters kept aside are put back: %s", why)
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

-- Why the Market is not opened for this press; nothing where it may be.
local function Barred(item, scene)
  local interaction = rawget(_G, "GetInteractionType")
  if not item then
    return "no listing of the item was ever read"
  elseif Lookup.SCENES[scene] ~= true or not interaction or interaction() ~= INTERACTION_NONE then
    return "a scene shown here would end what the player is doing"
  elseif not Nav.Place(Lookup.PLACE) then
    return "the Market has no place for a lookup"
  elseif not Room.For(PUSH_MB) then
    return "no room for the Market's reading and the game's save of the menu"
  end
  return nil
end

Flow.Step("open the market", function(_, context)
  local link, scene = context.link, context.scene
  local item, kind = Items.Find(link)
  local why = Barred(item, scene)
  if not why then
    context.item, context.name = item, Items.Name(item)
    local market = Nav.Place(Lookup.PLACE)
    local chosen = Aside(market)
    ShowItem(market, context.name)
    if Shell.Open(Lookup.PLACE, { item = item, kind = kind }, { cursor = "held" }) then
      Log.Add("ui", "lookup: pressed in %s on %s: the Market is asked for, on its name; %s", scene, context.name,
        chosen and "its filters kept aside, " .. chosen .. " of them chosen there" or
        "the filters an earlier lookup kept aside stand")
      return Flow.NEXT
    end
    why = "the Market did not open"
    PutBack(why)
  end
  local card = Actions.Get("card")
  if card then
    card.run(link, { name = Lookup.PLACE, scene = scene })
  end
  Log.Add("ui", "lookup: pressed in %s: %s: %s", scene, why, card and "the item's card instead" or "and no card to show")
  return Flow.End(card and "card" or "nothing")
end)

Flow.Step("seek the held row", function(_, context, signal, place, rows)
  if signal == Flow.TIMEOUT then
    Log.Add("ui", "lookup: the seek for %s was given up after %s s: the Market's rows had not come", context.name,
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
  Log.Add("ui", "lookup: the Market shows %s, %s rows: %s", context.name, rows,
    Shell.Row() == context.item and "the cursor on the held item's row" or "the held item has no row")
  return Flow.NEXT
end)

Flow.Define("lookup", { "open the market", "seek the held row" }, { whileRunning = "replace" })

Tooltips.Hear("the lookup's button", OnTooltip)

-- Whichever way the screen goes, what a lookup kept aside is put back.
Signal.On(HIDING, function()
  PutBack("the screen was left")
end)

Signal.On(Loop.LOADED, function()
  for name in pairs(Lookup.SCENES) do
    Watch(name)
  end
  -- The saved choices are in by now ("facts opened" comes first): a reload with the screen up kept them aside.
  PutBack("kept aside when the UI was loaded again")
end)

GM.Lookup = Lookup
