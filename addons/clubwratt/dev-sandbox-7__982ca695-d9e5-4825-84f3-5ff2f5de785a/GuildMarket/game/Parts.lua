-- Parts: the parts of the add-on a player switches on or off in its settings (features/settings, under "Parts of
-- Guild Market"), each on unless he turned it off. James, 2026-12-13: "if there are big features that can be easily
-- configurable (like turning off background processing, or turning off tooltips, or turning off menu buttons in
-- screens that we don't own), I think that would be good ... for the sake of testing and for the sake of a user".
--
--   Parts.menu        the Market entry and the held Market button of the main menu (features/menu)
--   Parts.lookup      the held Market button at an item in the inventory, bank, vendors, stations, and View
--                     Listings on Square held at an item of the chat's history (features/lookup); it reads the
--                     tooltips, so it is off wherever they are
--   Parts.tooltips    the hooks on every item tooltip of the game's, and the price lines they add (game/Tooltips)
--   Parts.scenes      the listener of every scene change of the game's, and the work widget in the world, which is
--                     drawn by it (game/Scenes, ui/Bar)
--   Parts.trader      the add-on's held buttons on the guild store's three tabs (features/trader/Detours): Market on
--                     the Browse tab, and Market and View Listings on a results row and on an item of the Sell and
--                     Listings tabs, View Listings in the place of the game's Search For Item. Off, the
--                     tabs keep the game's own buttons; Scan Trader and Find Deals on the results are not of it
--   Parts.background  the add-on's work while he is away from it: neither a trader's screen nor a screen of the
--                     add-on's is up. Off, nothing of the add-on's works then: the scheduler gives no job of any rank
--                     a step and shows nothing (work/Work, Work.Away, told by game/Scenes); what begins by itself
--                     after an arrival waits for his first need of the add-on (game/Loop); the guilds' sales are
--                     neither looked at nor asked for, and a fill of them under way ends as he turns away (capture,
--                     at Work.AWAY). Work in hand rests where it stands and goes on at the next trader or screen. What
--                     still runs away: the frame's tick, which returns at once, the flows' time-outs, and the
--                     listeners of the game's events (a guild's sales told, combat, a save, a loading screen)
--   Parts.Decide(on)  the parts of this UI load, from `on` (by name, true or false): told once, by the settings
--                     page as the facts open, before any feature hears "add-on loaded"; a second telling changes
--                     nothing, so a setting turned later takes effect at the next UI load
--   Parts.DECIDED     "parts decided": told once Decide has set them. A part of a layer below the features places
--                     what it places as it hears this, a feature's at "add-on loaded"; a part that is off places
--                     nothing in that UI load: no hook, no button, no listener, no fragment
--
--   Parts.Fail() -> true where the parts were not decided yet: every part is then off for this UI load, and
--                     Parts.failed says so. Told by the settings page where the saved data did not open (what
--                     opens it threw, so no setting was read): the add-on places nothing over saved data it could
--                     not read (James, 2026-12-13: "a case for fail fast rather than trying to defer bigger
--                     problems")
--
-- Until told, every part reads on and none is placed: the saved settings arrive with the add-on's load event, after
-- every add-on's files have run (console-facts: files before events), so nothing is placed as the files run.
local GM = GuildMarket
local Signal = GM.Signal

local Parts = { menu = true, lookup = true, tooltips = true, scenes = true, background = true, trader = true }

local NAMES = { "menu", "lookup", "tooltips", "scenes", "background", "trader" }

Parts.DECIDED = "parts decided"
Signal.Declare(Parts.DECIDED)

local decided = false

function Parts.Decide(on)
  if decided then
    return
  end
  decided = true
  for i = 1, #NAMES do
    Parts[NAMES[i]] = on[NAMES[i]] == true
  end
  Parts.lookup = Parts.lookup and Parts.tooltips
  Signal.Emit(Parts.DECIDED)
end

local NONE = {}

function Parts.Fail()
  if decided then
    return false
  end
  Parts.failed = true
  Parts.Decide(NONE)
  return true
end

GM.Parts = Parts
