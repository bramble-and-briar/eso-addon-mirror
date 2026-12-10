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
--   Scenes.Watch(name, label, fn [, after])  fn(state) at each change of the game scene of that name, ahead of
--                                            the listeners the game adds later without a priority; returns what
--                                            stops it. nil where there is no such scene. With `after`, behind
--                                            every listener already there, the game's own and the first ones: so
--                                            it hears a scene's hiding once those have done theirs
--   Scenes.Current()                         the name of the scene on show; nil with none
--   Scenes.Next()                            the name of the scene the manager shows next, during a change; nil
--                                            with none
--   Scenes.Showing(name)                     whether that scene is the one on show
--
-- What the player is doing, told to the scheduler (Work.Doing) as the game tells it: in combat from the game's
-- EVENT_PLAYER_COMBAT_STATE; else moving in the world while a scene of WORLD is the one shown, at a menu while any
-- other is (a menu, the add-on's own scene, a trader's). A sign only: the shares are the scheduler's.
--
-- Showing a scene (SCENE_MANAGER:Push and :Show) is ui/Shell.lua's alone. Every way out is the game's own
-- Back (Input.BackLeaves). Clean-up belongs at "hiding": the manager tells its own listeners a scene's "hidden"
-- only after the next scene began to show.
local GM = GuildMarket
local Guard = GM.Guard
local Work = GM.Work
local Events = GM.Events

local Scenes = {}

local FIRST = 1     -- the priority of a watcher: sorted ahead of every listener registered without one
-- The game's scenes of the world itself (ingame/hud: the HUD, and the HUD with the cursor up).
local WORLD = { hud = true, hudui = true }
local inWorld, inCombat = true, false

local function Hears(label, heard)
  return Guard.Wrap(label, function(_, state)
    heard(state)
  end)
end

function Scenes.Fragment(control, label, heard)
  local fragment = ZO_SimpleSceneFragment:New(control)
  fragment:RegisterCallback("StateChange", Hears(label, heard))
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

function Scenes.Watch(name, label, fn, after)
  local scene = SCENE_MANAGER:GetScene(name)
  if not scene then
    return nil
  end
  local hears = Hears(label, fn)
  scene:RegisterCallback("StateChange", hears, nil, not after and FIRST or nil)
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

local function Tell()
  Work.Doing(inCombat and Work.COMBAT or inWorld and Work.WORLD or Work.MENU)
end

SCENE_MANAGER:RegisterCallback("SceneStateChanged", Guard.Wrap("what he does", function(scene, _, new)
  if new == SCENE_SHOWN then
    inWorld = WORLD[scene:GetName()] == true
    Tell()
  end
end))

Events.On(EVENT_PLAYER_COMBAT_STATE, "what he does", function(combat)
  inCombat = combat == true
  Tell()
end)

GM.Scenes = Scenes
