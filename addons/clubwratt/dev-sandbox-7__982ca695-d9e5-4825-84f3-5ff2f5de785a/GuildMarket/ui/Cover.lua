-- Cover: the pieces a host's cover is made of (ui/Shell, Shell.Host). A cover puts a screen of the game's out of
-- sight and out of the pad's and the strip's way while the add-on's screen sits inside that screen's scene, and
-- records with take(undo, value) what gives each piece back; the shell runs those as its screen goes, newest first.
-- Each host's cover (features/trader/Stock, features/sell/Layout, features/lookup/Bank) is made of these and of
-- what only its own screen has. A piece of the game screen's input is given back only while the host's scene still
-- shows (`scene` here is the scene object): as the scene hides, the game's own code takes its input off; a control
-- is always shown again.
--
--   Cover.Hide(take, control)          a control in sight out of sight, in sight again at the giving back; nothing
--                                      for a control already hidden or none
--   Cover.Strip(take, scene, lone)     every group of buttons on the strip off it, the game's and every add-on's,
--                                      and the game screen's lone button where given and there (Input.Clear), so
--                                      the add-on's screen puts its own on a strip that holds no keybind of
--                                      theirs; each put back that is not on the strip by then
--   Cover.Tooltip(take, scene, lay)    the tooltip on the left, the game screen's item, cleared; lay() lays it again
--   Cover.Header(take, scene, header)  a gamepad header's tabs made inactive where they are active (they hold the
--                                      shoulders, which the add-on's own tabs take); active again
--   Cover.While(scene, undo) -> fn     undo, run only while that scene shows
local GM = GuildMarket
local Input = GM.Input

local Cover = {}

local function Shown(scene)
  return scene ~= nil and scene:GetState() == SCENE_SHOWN
end

function Cover.While(scene, undo)
  return function()
    if Shown(scene) then
      undo()
    end
  end
end

local function ShowAgain(control)
  control:SetHidden(false)
end

function Cover.Hide(take, control)
  if control and not control:IsHidden() then
    control:SetHidden(true)
    take(ShowAgain, control)
  end
end

function Cover.Strip(take, scene, lone)
  take(Cover.While(scene, Input.Clear(lone)))
end

function Cover.Tooltip(take, scene, lay)
  GAMEPAD_TOOLTIPS:ClearTooltip(GAMEPAD_LEFT_TOOLTIP)
  take(Cover.While(scene, lay))
end

function Cover.Header(take, scene, header)
  local tabBar = header and header.tabBar
  if type(tabBar) == "table" and tabBar.active then
    ZO_GamepadGenericHeader_Deactivate(header)
    take(Cover.While(scene, function()
      ZO_GamepadGenericHeader_Activate(header)
    end))
  end
end

GM.Cover = Cover
