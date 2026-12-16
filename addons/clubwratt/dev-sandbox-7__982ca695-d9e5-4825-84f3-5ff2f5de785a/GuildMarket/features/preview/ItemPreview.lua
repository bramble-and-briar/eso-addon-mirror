-- ItemPreview: the action "preview" on a row whose item the game can preview, and the flow "preview" that shows
-- the game's 3D preview of it in the place of the add-on's screen, inside the same scene. So at a guild trader the
-- visit goes on and a scan under way goes on reading pages behind the preview, and away from one (the screen
-- opened from the main menu) it works the same. A furnishing plan is previewed as the furnishing it makes. Back
-- returns to the screen as it was: the same place, tab, row and window, its rows not read again.
--
-- The button: Square, "Preview", the game's own button and word for a preview at its guild trader's results
-- (tradinghouse_browseresults_gamepad.lua:370-380). It is free on every place of Nav that holds the action (Square
-- held is View Listings, Triangle held Buy, the right stick Clear Filters; the left stick stays free at a trader).
-- It shows where the row's item can be previewed: the row's item and kind read through the view's get(row, "item")
-- and get(row, "kind") (the contract View Listings reads; a kind of 0, "any", reads as the item's first), the link
-- Items.Link makes of them, and Preview.Can's answer. The game is asked only once the cursor has rested on a row
-- (Tooltips.Rest, as the tooltip beside it is laid), and the answer kept for that item and kind: the first question
-- about an item by its link costs the pool about 0.8 KB until the game restarts (skill eso-addon-memory), and a held
-- D-pad passes many rows. So the button comes a moment after the cursor stops.
--
-- The flow "preview" (one at a time):
--   "preview: show"   the screen set aside (Shell.Aside: its layer, its control and backdrop out of sight, its
--                     pad still), Back put on that layer, the scheduler told he watches the world (Scenes.Watching:
--                     background work takes the world's share of a frame and a full collection waits, so the 3D
--                     view keeps its frame; nothing is paused and the scan's pages are no job), and the game's
--                     preview put into the scene (Preview.Show). Where the screen cannot be set aside the flow ends
--                     at once with nothing taken
--   "preview: up"     waits for its end: Back, the shell bringing the screen back itself (it goes down: the scene
--                     hides, a loading screen; a place is opened), the trader left, the UI going. Half a second
--                     after the ask it says once whether the game previews
-- Every thing taken is recorded on the flow as it is taken (Flow.Took), so each way out, and a throw at any step,
-- gives back all of it, newest first: the preview's fragments, the scene's framing, the preview type, the share of
-- the frame, Back, and last the screen in sight with its buttons. (The answer on a mount is the screen's, kept while
-- the add-on's own scene shows: Scenes.KeepOnMount.)
--
-- Its lines ("ui:"), one an event: as a preview is asked (the item, the place, inside which scene, whether a
-- trader is open and a scan runs); half a second later, whether the game previews; as it ends, how, after how
-- long, and what of the game's is still held (Input.Held, Preview.Held) or that everything was given back, then
-- "; the game still previews" where the game says so at that moment (it may, a moment after the end).
local GM = GuildMarket
local Log = GM.Log
local Signal = GM.Signal
local Clock = GM.Clock
local Flow = GM.Flow
local Loop = GM.Loop
local Input = GM.Input
local Scenes = GM.Scenes
local Tooltips = GM.Tooltips
local Preview = GM.Preview
local TradingHouse = GM.TradingHouse
local Items = GM.Items
local Scan = GM.Scan
local Views = GM.Views
local Actions = GM.Actions
local Shell = GM.Shell

local ItemPreview = {}

ItemPreview.FLOW = "preview"
local SHOW, UP = "preview: show", "preview: up"
local ENDS = "preview ends"
local CHECK_MS = 500            -- the look at whether the game previews: IsCurrentlyPreviewing reads true about
                                -- 400 ms after a preview that rendered (field, item-preview-api)
local UP_MS = 600000            -- the wait of the last step; it waits again each time this runs out

Signal.Declare(ENDS)

local askedItem, askedKind, render, plan = nil, nil, nil, false   -- the last item asked about, and the answer

local function ItemOf(row, place)
  local view = place and Views.Get(place.view)
  if row == nil or not (view and view.get) then
    return nil
  end
  local item, kind = view.get(row, "item"), view.get(row, "kind")
  if type(item) ~= "number" then
    return nil
  end
  return item, (type(kind) == "number" and kind >= 1) and kind or 1
end

local function Ask(item, kind)
  askedItem, askedKind = item, kind
  render, plan = Preview.Can(Items.Link(item, kind))
  Actions.Refresh()
end

local Moved = Tooltips.Rest("the preview's question", Ask)

-- The button's answer: known at once for the row last asked about; else asked once the cursor rests. Each row it is
-- asked for tells the rest where the cursor is, the known row too: so a rest begun on another row is called off and
-- cannot ask about that row after the cursor came back, which took the button away for a rest.
local function Shows(row, place)
  local item, kind = ItemOf(row, place)
  if not item then
    return false
  end
  Moved(item, kind)
  return item == askedItem and kind == askedKind and render ~= nil
end

local function Run(row, place)
  local item, kind = ItemOf(row, place)
  if not (item and item == askedItem and kind == askedKind and render) then
    return
  end
  local context = { item = item, name = tostring(Items.Name(item)), link = render, plan = plan,
    place = place.name, took = 0, at = Clock.Ms() }
  local guildId, guildName = TradingHouse.Open()
  Log.Add("ui U07", "preview: %s asked from %s (%s), %s, %s, %s", context.name, tostring(place.name),
    plan and "a plan, previewed as what it makes" or "the item", place.host and "inside the scene of the "
    .. tostring(place.host) or "in the add-on's own scene", guildId and "a trader open (" .. tostring(guildName) .. ")"
    or "no trader open", Scan.Running() and "a scan running" or "no scan running")
  Flow.Start(ItemPreview.FLOW, context)
end

Flow.Step(SHOW, function(flow, context)
  local function Take(undo, value)
    Flow.Took(flow, undo, value)
    context.took = context.took + 1
  end
  context.mark = Input.Mark()
  local layer, back = Shell.Aside(function(why)
    context.returned = why
    Signal.Emit(ENDS, why)
  end)
  if not layer then
    context.refused = back
    return Flow.NEXT
  end
  Take(back)
  Take((Input.Buttons("the preview", { { button = "back", run = function() Signal.Emit(ENDS, "Back") end } }, layer)))
  Take(Scenes.Watching())
  context.how = Preview.Show(context.link, Take)
  if not context.how then
    context.refused = "the preview's fragment did not show"
  end
  return Flow.NEXT
end)

Flow.Step(UP, function(_, context, signal, why)
  if context.refused or context.returned then
    context.ended = context.refused and ("not shown: " .. context.refused) or context.returned
    return Flow.NEXT
  elseif signal == nil then
    return Flow.Wait(CHECK_MS, ENDS, "trader left", Loop.GOES)
  elseif signal == Flow.TIMEOUT then
    if not context.checked then
      context.checked = true
      local previews, available = Preview.Showing()
      Log.Add("ui U07", "preview: %s: %s, by %s, %.1f s after the ask (the game %s a preview)", context.name, previews
        and "the game previews it" or "the game previews nothing", tostring(context.how),
        (Clock.Ms() - context.at) / 1000, available and "allows" or "does not allow")
    end
    return Flow.Wait(UP_MS, ENDS, "trader left", Loop.GOES)
  end
  context.ended = signal == ENDS and why or signal == "trader left" and "the trader closed" or "the UI went"
  return Flow.NEXT
end)

Flow.Define(ItemPreview.FLOW, { SHOW, UP })

Signal.On("flow ended", function(name, reason, context)
  if name ~= ItemPreview.FLOW then
    return
  end
  local held = Input.Held(context.mark or Input.Mark())
  local game = Preview.Held()
  for i = 1, #game do
    held[#held + 1] = game[i]
  end
  local previews = Preview.Showing()
  Log.Add("ui U07", "preview: %s ended (%s) after %.1f s: %s%s", context.name, tostring(context.ended or reason),
    (Clock.Ms() - context.at) / 1000, #held == 0 and "the " .. context.took .. " things it took given back"
    or "still held: " .. table.concat(held, ", "), previews and "; the game still previews" or "")
end)

Actions.Declare({ id = "preview", label = "Preview", button = "secondary", shows = Shows, run = Run })

GM.ItemPreview = ItemPreview
