-- Scenes: the game's scene manager, scenes and fragments, as the screens need them. A screen of the add-on's is
-- one control in one fragment (a ZO_SimpleSceneFragment: it shows and hides at once, so no closure of the
-- add-on's ends an animation that shows the game's next scene). The same fragment serves two ways of showing:
-- in the add-on's own scene, or added for a while to a scene of the game's that must stay on show (a guild
-- trader's: any scene shown over it ends the visit on the console).
--
--   Scenes.Fragment(control, label, heard)   the fragment around a control. heard(state) at each change:
--                                            "showing", "shown", "hiding", "hidden"
--   Scenes.Scene(name, fragment, label, heard)   the add-on's own scene: the fragment, the game's backdrop for
--                                            a wide gamepad screen and its keybind strip. heard(state) for the
--                                            scene's own changes, and "dropped" where the game takes the scene
--                                            out of its queue before it ever showed (another scene was asked for)
--   Scenes.Inside(fragment)                  adds the fragment, with the game's backdrop, to the scene on show,
--                                            for as long as that scene shows; returns what takes both off. The
--                                            game takes them off itself as the scene hides
--   Scenes.Over(fragment)                    adds a fragment alone to the scene on show (a box over a screen);
--                                            returns what takes it off
--   Scenes.Watch(name, label, fn [, first])  fn(state) at each change of the game scene of that name; returns what
--                                            stops it. nil where there is no such scene. A plain listener, last
--                                            in the scene's list: it hears a change once the game's own listeners
--                                            and every earlier add-on's have done theirs, and leaves their order
--                                            as it was. With `first`, ahead of every listener without a priority,
--                                            the game's own included, at a cost to every other listener there: a
--                                            scene's listeners are one list the game and every add-on share, and
--                                            a priority makes the game sort that whole list by a sort that keeps
--                                            no order among the rest (zo_callbackobject.lua:9-19, 54-60), so
--                                            another add-on's listener can come to run ahead of the game's own
--                                            (field, 2026-12-15, the Inventory's scene: AutoBindSetItems' ran
--                                            ahead of the Inventory's and threw, and the Inventory stayed half
--                                            shown). So `first` is for the one watcher that must give a screen of
--                                            the game's back before the game's own listeners hear its hiding
--                                            (ui/Shell, a host's scene, for as long as the screen sits inside it)
--   Scenes.Lift(fragment)                    takes a fragment off the scene on show for a while, whether the scene
--                                            holds it from its making or it was added for a while, and hides it now
--                                            (a framing blur too, which would else wait for the scene's end);
--                                            returns what puts it back the same way (back for a while only where
--                                            that scene still shows). nil where the scene on show does not hold it
--   Scenes.Aside(fragment, control)          puts a screen of the add-on's out of sight while its fragment stays
--                                            shown, so no scene and no fragment changes: the control hidden and
--                                            the game's backdrop lifted (Scenes.Lift). Returns what puts both back
--                                            (the control in sight again only while its fragment still shows)
--   Scenes.KeepOnMount(name)                 the scene of that name stays on show at a change of mount, as the
--                                            game's own scenes that preview do: the in-game manager leaves UI
--                                            mode at every change of mount, closing the scene on show, unless its
--                                            DoesCurrentSceneOverrideMountStateChange says yes, which it does only
--                                            for a list of its own scenes (ingamescenemanager.lua:259-315; a
--                                            preview dismounts the player, and the dismount, or a remount at the
--                                            preview's end, may come after the preview is gone: field, Furnishing
--                                            Catalog 0.2.1 closed on its first preview while mounted). The answer is
--                                            yes while that scene is the one on show, the game's own else, as
--                                            Preview Anywhere answers on the console. Returns what gives the
--                                            manager its own method back; from then the answer is the game's own
--                                            even where another add-on wrapped it since
--   Scenes.Watching()                        the player watches the world through a menu (the game's preview of an
--                                            item, in the scene on show): told to the scheduler as moving in the
--                                            world until what it returns is called
--   Scenes.Current()                         the name of the scene on show; nil with none
--   Scenes.Next()                            the name of the scene the manager shows next, during a change; nil
--                                            with none
--   Scenes.Showing(name)                     whether that scene is the one on show
--   Scenes.World()                           whether the world shows: a scene of WORLD is the one on show, or is
--                                            going for the other (hud for hudui, as the cursor comes up); false
--                                            from the moment it begins hiding for any other scene
--
-- What the player is doing, told to the scheduler (Work.Doing) as the game tells it: in combat from the game's
-- EVENT_PLAYER_COMBAT_STATE; else on the map while a scene of MAP, the game's world map, is the one shown (its scene,
-- never its control: a minimap add-on keeps the map's control in sight in the world); else moving in the world
-- while a scene of WORLD is the one shown, or while he watches
-- the world through a preview (Scenes.Watching: the 3D view is the frame's, as when he moves, and a full collection
-- of a trader's share would stall it); else trading while a trader's screen or a screen of the add-on's is up (where
-- he is at the add-on, below); else at a menu, any other of the game's.
-- A sign only: the shares are the scheduler's.
--
-- Showing a scene (SCENE_MANAGER:Push and :Show) is ui/Shell.lua's alone. Every way out is the game's own
-- Back (Input.BackLeaves). Clean-up belongs at "hiding": the manager tells its own listeners a scene's "hidden"
-- only after the next scene began to show.
local GM = GuildMarket
local Parts = GM.Parts
local Signal = GM.Signal
local Guard = GM.Guard
local Work = GM.Work
local Events = GM.Events

local Scenes = {}

local FIRST = 1     -- the priority of a watcher asked for as first: the game sorts the scene's whole list for it
local MOUNT = "DoesCurrentSceneOverrideMountStateChange"
-- The game's scenes of the world itself (ingame/hud: the HUD, and the HUD with the cursor up).
local WORLD = { hud = true, hudui = true }
-- The game's world map, gamepad and keyboard: the two scenes ZO_WorldMap_IsWorldMapShowing names (ingame/map/
-- worldmap.lua:3180-3182, made at 4030 and 4049); its panels (the key, the quests) are fragments inside it.
local MAP = { gamepad_worldMap = true, worldMap = true }
local inWorld, inCombat, inMap = true, false, false
local watching = 0  -- previews up now (Scenes.Watching)

-- Where he is at the add-on, known with no listener of the game's scenes: a trader's screen is up (the game's own
-- events of a trader opened and closed, below), or a fragment of the add-on's is not hidden.
local trading, up, upCount = false, {}, 0

local function Tell()
  local near = trading or upCount > 0
  if not Parts.scenes then
    inWorld = not near          -- (no listener: a menu is known only as a trader's screen or the add-on's own)
  end
  if not Parts.background then
    Work.Away(not near)
  end
  Work.Doing(inCombat and Work.COMBAT or inMap and Work.MAP or (inWorld or watching > 0) and Work.WORLD
    or near and Work.TRADING or Work.MENU)
end

local function Hears(label, heard)
  return Guard.Wrap(label, function(_, state)
    heard(state)
  end)
end

function Scenes.Fragment(control, label, heard)
  local fragment = ZO_SimpleSceneFragment:New(control)
  fragment:RegisterCallback("StateChange", Hears(label, function(state)
    local shows = state ~= "hidden"
    if shows ~= (up[fragment] == true) then
      up[fragment], upCount = shows or nil, upCount + (shows and 1 or -1)
      Tell()
    end
    heard(state)
  end))
  return fragment
end

function Scenes.Scene(name, fragment, label, heard)
  local scene = ZO_Scene:New(name, SCENE_MANAGER)
  scene:AddFragment(fragment)
  scene:AddFragment(GAMEPAD_NAV_QUADRANT_1_2_3_BACKGROUND_FRAGMENT)
  scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
  scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
  scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD_RIGHT)
  scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
  scene:RegisterCallback("StateChange", Hears(label, heard))
  -- The scene object is the add-on's own: this field stands in front of no call of the game's.
  scene.OnRemovedFromQueue = Guard.Wrap(label, function()
    heard("dropped")
  end)
end

function Scenes.Inside(fragment)
  SCENE_MANAGER:AddFragment(GAMEPAD_NAV_QUADRANT_1_2_3_BACKGROUND_FRAGMENT)
  SCENE_MANAGER:AddFragment(fragment)
  local live = true
  return function()
    if live then
      live = false
      SCENE_MANAGER:RemoveFragment(fragment)
      SCENE_MANAGER:RemoveFragment(GAMEPAD_NAV_QUADRANT_1_2_3_BACKGROUND_FRAGMENT)
    end
  end
end

function Scenes.Over(fragment)
  SCENE_MANAGER:AddFragment(fragment)
  local live = true
  return function()
    if live then
      live = false
      SCENE_MANAGER:RemoveFragment(fragment)
    end
  end
end

-- Takes a fragment off now, as the game's own RemoveFragmentImmediately does (zo_scenemanager_base.lua:127-138): a
-- fragment that waits for its scene's hiding to hide (a framing blur: ingamefragments.lua:96-99) would else stay
-- on show, half hidden, until the scene goes.
local function Off(fragment, remove)
  if fragment:GetHideOnSceneHidden() then
    fragment:SetAllowShowHideTimeUpdates(true)
    fragment:SetHideOnSceneHidden(false)
    remove()
    fragment:SetHideOnSceneHidden(true)
    fragment:SetAllowShowHideTimeUpdates(false)
  else
    remove()
  end
end

function Scenes.Lift(fragment)
  local scene = SCENE_MANAGER:GetCurrentScene()
  if not (fragment and scene and scene:HasFragment(fragment)) then
    return nil
  end
  local live = true
  Off(fragment, function() SCENE_MANAGER:RemoveFragment(fragment) end)   -- (one added for a while goes here)
  if not scene:HasFragment(fragment) then
    return function()
      if live then
        live = false
        if SCENE_MANAGER:GetCurrentScene() == scene then
          SCENE_MANAGER:AddFragment(fragment)
        end
      end
    end
  end
  Off(fragment, function() scene:RemoveFragment(fragment) end)            -- (one the scene holds from its making)
  return function()
    if live then
      live = false
      scene:AddFragment(fragment)
    end
  end
end

function Scenes.Aside(fragment, control)
  control:SetHidden(true)
  local back = Scenes.Lift(GAMEPAD_NAV_QUADRANT_1_2_3_BACKGROUND_FRAGMENT)
  local live = true
  return function()
    if live then
      live = false
      if back then
        back()
      end
      if fragment:IsShowing() then
        control:SetHidden(false)
      end
    end
  end
end

function Scenes.KeepOnMount(name)
  local manager = SCENE_MANAGER
  local own, game = rawget(manager, MOUNT), manager[MOUNT]
  local live = true
  local function answer(self, ...)
    if live and self:IsShowing(name) then
      return true
    end
    return game(self, ...)
  end
  manager[MOUNT] = answer
  return function()
    if live then
      live = false
      if rawget(manager, MOUNT) == answer then
        manager[MOUNT] = own
      end
    end
  end
end

function Scenes.Watching()
  watching = watching + 1
  Tell()
  local live = true
  return function()
    if live then
      live = false
      watching = watching - 1
      Tell()
    end
  end
end

function Scenes.Watch(name, label, fn, first)
  local scene = SCENE_MANAGER:GetScene(name)
  if not scene then
    return nil
  end
  local hears = Hears(label, fn)
  scene:RegisterCallback("StateChange", hears, nil, first and FIRST or nil)   -- (no priority: the game sorts nothing)
  return function()
    scene:UnregisterCallback("StateChange", hears)
  end
end

function Scenes.Current()
  local scene = SCENE_MANAGER:GetCurrentScene()
  return scene and scene:GetName() or nil
end

function Scenes.Next()
  local scene = SCENE_MANAGER:GetNextScene()
  return scene and scene:GetName() or nil
end

function Scenes.Showing(name)
  return SCENE_MANAGER:IsShowing(name)
end

function Scenes.World()
  local scene = SCENE_MANAGER:GetCurrentScene()
  local name = scene and scene:GetName()
  if not WORLD[name] then
    return false
  end
  local next = SCENE_MANAGER:GetNextScene()
  return SCENE_MANAGER:IsShowing(name) or (next ~= nil and WORLD[next:GetName()] == true)
end

Events.On(EVENT_PLAYER_COMBAT_STATE, "what he does", function(combat)
  inCombat = combat == true
  Tell()
end)

-- The parts, placed as they are decided at the load (game/Parts): before it no scene of the game's has shown and no
-- trader has opened, since both come after the player's arrival, which follows every add-on's load event.
Signal.On(Parts.DECIDED, function()
  -- (With the part off the scheduler takes him for trading at a trader's screen and at a screen of the add-on's,
  -- as Tell knows them, and for moving in the world everywhere else.)
  if Parts.scenes then
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", Guard.Wrap("what he does", function(scene, _, new)
      if new == SCENE_SHOWN then
        local name = scene:GetName()
        inWorld, inMap = WORLD[name] == true, MAP[name] == true
        Tell()
      end
    end))
  end
  Events.On(EVENT_OPEN_TRADING_HOUSE, "what he does: a trader opened", function()
    trading = true
    Tell()
  end)
  Events.On(EVENT_CLOSE_TRADING_HOUSE, "what he does: a trader left", function()
    trading = false
    Tell()
  end)
  -- (A loading screen ends any trader's screen, whether or not the game tells its closing first: a trader taken for
  -- open after it would give the work the whole frame at every menu, or everywhere with the scenes' part off.)
  Events.On(EVENT_PLAYER_DEACTIVATED, "what he does: the world left", function()
    trading = false
    Tell()
  end)
  if not Parts.background then
    Work.Away(true)             -- (away until a trader's screen or a screen of the add-on's is up)
  end
end)

GM.Scenes = Scenes
