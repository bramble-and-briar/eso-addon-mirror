-- Preview: the game's 3D preview of an item (ITEM_PREVIEW_GAMEPAD, publicallingames/itempreview/), put into the
-- scene on show in the place of the add-on's screen (Shell.Aside), as the game's own vendor puts it into its
-- screen (storewindowbuy_gamepad.lua:242-249) and with the fragments of the game's own preview scenes. No scene is
-- shown for it: at a guild trader a scene over the trader's would end the visit or stop what runs there. Nothing
-- of it is the add-on's but a preview type that renders a link through the public PreviewItemLink.
--
--   Preview.Can(link) -> renderLink, plan   whether the game can preview the item of that link, and the link it
--                                renders: the link itself where CanItemLinkBePreviewed says so, else for a furnishing
--                                plan (IsItemLinkFurnitureRecipe, the game's own test of one: itempreview_shared.lua,
--                                CanItemLinkBePreviewedAsFurniture) the link of what it makes
--                                (GetItemLinkRecipeResultItemLink) where that can be previewed, and plan true. nil
--                                where neither
--   Preview.Show(link, take) -> how   puts the game's preview into the scene on show and asks it to render `link`
--                                (a renderLink of Preview.Can). Each thing it takes of the game it records with
--                                take(undo) at once, so the caller's flow gives everything back however it ends.
--                                how, in words for the log: "the trader's camera" inside an interaction that holds
--                                the interact camera (a guild trader): the game's own call for it, as its trader's
--                                preview scene makes it (tradinghouse_browseresults_gamepad.lua:500, :509);
--                                "the scene's framing" else (the add-on's own scene): the framing and fragments of
--                                the game's own preview scenes (gamepadingamescenes.lua:435-443). nil where the
--                                preview's fragment did not show (no scene shown)
--   Preview.Showing() -> previews, available   whether the game previews an item now (IsCurrentlyPreviewing: about
--                                400 ms after a preview that rendered, on the console), and whether it says a preview
--                                may be shown (IsCharacterPreviewingAvailable: the game's own gate before it applies
--                                one, itempreview_shared.lua:728)
--   Preview.Held() -> words      what the game still holds of what the add-on took for a preview, read from the
--                                game's own state, as short words; empty where all was given back. Whether the game
--                                previews is no part of it: it may say so a moment after the end, as it says so
--                                only a moment after the start (Preview.Showing)
--
-- What it takes, each with its undo, newest given back first:
--   the preview type             one object of the add-on's in ITEM_PREVIEW_GAMEPAD.previewTypeObjects under KEY
--   the scene's framing          the framing fragments the game's preview scenes do without, lifted from the scene on
--                                show while it holds them (Scenes.Lift): the trader's blur of quadrant 4, the add-on
--                                scene's framing on the right and its blur
--   the preview's fragments      as `how` says (TakeFragments below)
-- The answer on a mount (a preview dismounts the player) is not taken here: the screen holds it for as long as the
-- add-on's own scene shows (Scenes.KeepOnMount, ui/Shell.lua), since the dismount may come after the preview's end.
local GM = GuildMarket
local Guard = GM.Guard
local Scenes = GM.Scenes

local Preview = {}

local KEY = "GuildMarket_ItemLink"      -- a text: no number of the game's preview types (1 to 11) can meet it
local LIFTED = { "FRAME_TARGET_BLUR_QUADRANT_4_GAMEPAD_FRAGMENT", "FRAME_TARGET_GAMEPAD_RIGHT_FRAGMENT",
  "FRAME_TARGET_BLUR_GAMEPAD_RIGHT_FRAGMENT" }

local linkType = nil            -- the preview type, made at the first preview (the game's class is there by then)
local lifted = {}               -- the names of the fragments lifted and not yet put back

local function Options()
  return GAMEPAD_NAV_QUADRANT_2_3_FURNITURE_ITEM_PREVIEW_OPTIONS_FRAGMENT
end

-- The four fragments of the game's interaction camera preview, in the order its toggle adds them.
local function Camera()
  return FRAME_TARGET_CENTERED_FRAGMENT, FRAME_PLAYER_ON_SCENE_HIDDEN_FRAGMENT, Options()
end

local function Type()
  if not linkType then
    local class = ZO_ItemPreviewType:Subclass()
    function class:SetStaticParameters(link) self.link = link end
    function class:ResetStaticParameters() self.link = nil end
    function class:HasStaticParameters(link) return self.link == link end
    class.Apply = Guard.Wrap("the preview of a link", function(self, variation)
      PreviewItemLink(self.link, variation)
    end)
    function class:GetNumVariations() return GetNumItemLinkPreviewVariations(self.link) or 0 end
    function class:GetVariationName(variation) return GetItemLinkPreviewVariationDisplayName(self.link, variation) end
    linkType = class:New()
  end
  return linkType
end

function Preview.Can(link)
  if type(link) ~= "string" or link == "" then
    return nil
  end
  if CanItemLinkBePreviewed(link) then
    return link, false
  end
  if IsItemLinkFurnitureRecipe(link) then
    local made = GetItemLinkRecipeResultItemLink(link, LINK_STYLE_DEFAULT)
    if type(made) == "string" and made ~= "" and CanItemLinkBePreviewed(made) then
      return made, true
    end
  end
  return nil
end

local function TakeType(take)
  local objects = ITEM_PREVIEW_GAMEPAD.previewTypeObjects
  local object = Type()
  objects[KEY] = object
  take(function()
    if objects[KEY] == object then
      objects[KEY] = nil
    end
  end)
end

local function TakeLifts(take)
  for i = 1, #LIFTED do
    local name = LIFTED[i]
    local back = Scenes.Lift(rawget(_G, name))
    if back then
      lifted[name] = true
      take(function()
        lifted[name] = nil
        back()
      end)
    end
  end
end

-- Inside an interaction: the game's own toggle, as its trader's preview scene calls it. Given back in the game's own
-- order (itempreview_shared.lua:1013-1019), each part its own undo, so a throw inside one leaves the next to run: the
-- toggle; then whatever of its four fragments is still added, taken off as the toggle takes them off (the trader may
-- have closed first and the toggle then does nothing, or the toggle threw partway); then the interaction's camera,
-- where the interaction still stands without it. Else: the framing the game's preview scenes hold, where the scene
-- lacks it, the options and the preview; given back the same way, the preview's fragment at once.
local function TakeFragments(take)
  local preview = ITEM_PREVIEW_GAMEPAD
  local target, framing, options = Camera()
  if GetInteractionType() ~= INTERACTION_NONE and IsInteractionUsingInteractCamera() then
    take(function()
      if GetInteractionType() ~= INTERACTION_NONE and not IsInteractionUsingInteractCamera() then
        SetInteractionUsingInteractCamera(true)
      end
    end)
    take(function()
      SCENE_MANAGER:RemoveFragmentImmediately(preview:GetFragment())
      SCENE_MANAGER:RemoveFragment(options)
      SCENE_MANAGER:RemoveFragmentImmediately(framing)
      SCENE_MANAGER:RemoveFragment(target)
    end)
    take(function()
      preview:SetInteractionCameraPreviewEnabled(false, target, framing, options)
    end)
    preview:SetInteractionCameraPreviewEnabled(true, target, framing, options)
    return "the trader's camera"
  end
  local scene, group, added = SCENE_MANAGER:GetCurrentScene(), FRAGMENT_GROUP.FRAME_TARGET_CENTERED_NO_BLUR, {}
  for i = 1, #group do
    if not (scene and scene:HasFragment(group[i])) then
      added[#added + 1] = group[i]
    end
  end
  take(function()
    SCENE_MANAGER:RemoveFragmentImmediately(preview:GetFragment())
    SCENE_MANAGER:RemoveFragment(options)
    for i = #added, 1, -1 do
      SCENE_MANAGER:RemoveFragment(added[i])
    end
  end)
  for i = 1, #added do
    SCENE_MANAGER:AddFragment(added[i])
  end
  SCENE_MANAGER:AddFragment(options)              -- (the options before the preview: gamepadingamescenes.lua:437)
  SCENE_MANAGER:AddFragment(preview:GetFragment())
  return "the scene's framing"
end

function Preview.Show(link, take)
  TakeType(take)
  TakeLifts(take)
  local how = TakeFragments(take)
  local preview = ITEM_PREVIEW_GAMEPAD
  if not preview:GetFragment():IsShowing() then
    return nil
  end
  preview:SharedPreviewSetup(KEY, link)
  return how
end

function Preview.Showing()
  return IsCurrentlyPreviewing() == true, IsCharacterPreviewingAvailable() == true
end

function Preview.Held()
  local held = {}
  local preview = ITEM_PREVIEW_GAMEPAD
  if type(preview) == "table" then
    if preview:GetFragment():IsShowing() then
      held[#held + 1] = "the preview"
    end
    if Options():IsShowing() then
      held[#held + 1] = "the preview's options"
    end
    if PREVIEW_KEYBIND_ACTION_LAYER_FRAGMENT:IsShowing() then
      held[#held + 1] = "the preview's buttons"
    end
    if preview.previewTypeObjects[KEY] ~= nil then
      held[#held + 1] = "the preview type"
    end
  end
  for name in pairs(lifted) do
    held[#held + 1] = "the scene's " .. name
  end
  if GetInteractionType() ~= INTERACTION_NONE and not IsInteractionUsingInteractCamera() then
    held[#held + 1] = "the interaction's camera"
  end
  table.sort(held)
  return held
end

GM.Preview = Preview
