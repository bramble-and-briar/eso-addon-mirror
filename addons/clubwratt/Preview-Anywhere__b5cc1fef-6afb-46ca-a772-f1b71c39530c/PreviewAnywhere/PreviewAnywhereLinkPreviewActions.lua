-- PreviewAnywhereLinkPreviewActions.lua: previews raw item links (chat, mail, guild hub) in a
-- pushed scene assembled from the same fragments as the guild store's preview scene
-- (TRADING_HOUSE_PREVIEW_GAMEPAD_SCENE in gamepadingamescenes.lua).
--
-- Open question this build answers: does the public PreviewItemLink actually render a link the
-- client did not hand us itself? Every step logs so the exported log shows where it stops.
local PA = PreviewAnywhere
local ProbeUtils = PA.ProbeUtils

local LinkPreview = {}

LinkPreview.SCENE_NAME = "PreviewAnywhere_LinkPreview"
LinkPreview.PREVIEW_TYPE = "PreviewAnywhere_ItemLink" -- string key: cannot collide with ZO_ITEM_PREVIEW_* numbers

local pending = nil -- { links = string[], index = integer }
local sceneCreated = false
-- Pushing a plain scene over a ZO_InteractScene (bank, vendor, guild store, crafting...) ends the
-- interaction. The game's own trading-house preview scene avoids that by being an interact scene
-- of the same interaction, so we create one link-preview scene per interaction type on demand.
local interactScenes = {} -- interactionInfo.type -> scene name

---Preview type that renders an arbitrary item link through PreviewItemLink.
local ItemLinkPreviewType = ZO_ItemPreviewType:Subclass()

---Recipes / furnishing plans resolve to the link of what they craft (the plan itself is not
---previewable); anything else renders as-is. Forced probes pass links the engine rejected.
function ItemLinkPreviewType:SetStaticParameters(itemLink)
    self.itemLink = itemLink
    local resolved = ProbeUtils.ResolvePreviewLink(itemLink)
    self.renderLink = resolved or itemLink
end

function ItemLinkPreviewType:ResetStaticParameters()
    self.itemLink = nil
    self.renderLink = nil
end

function ItemLinkPreviewType:HasStaticParameters(itemLink)
    return self.itemLink == itemLink
end

function ItemLinkPreviewType:Apply(variationIndex)
    pcall(PreviewItemLink, self.renderLink, variationIndex)
end

function ItemLinkPreviewType:GetNumVariations()
    local ok, n = pcall(GetNumItemLinkPreviewVariations, self.renderLink)
    return ok and n or 0
end

function ItemLinkPreviewType:GetVariationName(variationIndex)
    local ok, name = pcall(GetItemLinkPreviewVariationDisplayName, self.renderLink, variationIndex)
    if ok and name and name ~= "" then
        return name
    end
    return tostring(variationIndex)
end

local backKeybinds =
{
    alignment = KEYBIND_STRIP_ALIGN_LEFT,
    {
        name = GetString(SI_GAMEPAD_BACK_OPTION),
        keybind = "UI_SHORTCUT_NEGATIVE",
        callback = function()
            SCENE_MANAGER:HideCurrentScene()
        end,
    },
}

local function OnSceneStateChange(_oldState, newState)
    if newState == SCENE_SHOWING then
        KEYBIND_STRIP:AddKeybindButtonGroup(backKeybinds)
    elseif newState == SCENE_SHOWN then
        if pending and #pending.links > 0 then
            PA.SafeCall("PreviewList", function()
                ITEM_PREVIEW_LIST_HELPER_GAMEPAD:PreviewList(LinkPreview.PREVIEW_TYPE, pending.links, pending.index)
            end)
        end
    elseif newState == SCENE_HIDDEN then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(backKeybinds)
        pending = nil
    end
end

local function AddPreviewFragments(scene)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_CENTERED_NO_BLUR)
    -- Options fragment must precede the ITEM_PREVIEW_GAMEPAD fragment (inside the list helper group).
    scene:AddFragment(GAMEPAD_NAV_QUADRANT_2_3_FURNITURE_ITEM_PREVIEW_OPTIONS_FRAGMENT)
    scene:AddFragmentGroup(ZO_ITEM_PREVIEW_LIST_HELPER_GAMEPAD_FRAGMENT_GROUP)
    scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    scene:RegisterCallback("StateChange", PA.Guard("LinkSceneStateChange", OnSceneStateChange))
end

---Name of the scene to push from the current scene: the plain one, or an interact-scene twin
---carrying the current interaction so the bank/vendor/station stays open underneath.
---@return string|nil
local function GetSceneNameForCurrentContext()
    local current = SCENE_MANAGER:GetCurrentScene()
    local interactionInfo = current and current.GetInteractionInfo and current:GetInteractionInfo()
    if not interactionInfo then
        return LinkPreview.SCENE_NAME
    end
    local key = tostring(interactionInfo.type or interactionInfo)
    if not interactScenes[key] then
        local name = LinkPreview.SCENE_NAME .. "_" .. key
        local ok = pcall(function()
            local scene = ZO_InteractScene:New(name, SCENE_MANAGER, interactionInfo)
            AddPreviewFragments(scene)
        end)
        if not ok then
            return nil
        end
        interactScenes[key] = name
    end
    return interactScenes[key]
end

---Push the preview scene for a list of item links.
---@param links string[]
---@param startIndex integer|nil
function LinkPreview.Show(links, startIndex)
    if not sceneCreated then
        return
    end
    local sceneName = GetSceneNameForCurrentContext()
    if not sceneName then
        return
    end
    pending = { links = links, index = startIndex or 1 }
    SCENE_MANAGER:Push(sceneName)
end

---Convenience for a single link.
---@param link string
function LinkPreview.ShowLink(link)
    LinkPreview.Show({ link }, 1)
end

---Collect previewable item links from a ZO_GamepadLinks instance.
---@param gamepadLinks table
---@return string[] links
---@return integer startIndex
local function GetPreviewableLinks(gamepadLinks)
    local links, startIndex = {}, 1
    local current = gamepadLinks:GetCurrentLink()
    for _, linkData in ipairs(gamepadLinks:GetLinks()) do
        if ProbeUtils.CanPreviewLink(linkData.link) then
            links[#links + 1] = linkData.link
            if linkData == current then
                startIndex = #links
            end
        end
    end
    return links, startIndex
end

local SQUARE, SQUARE_HELD = "UI_SHORTCUT_SECONDARY", "UI_SHORTCUT_QUATERNARY"

---Whether the link the carousel is on is an item the preview can render, with the add-on on.
local function Previews(gamepadLinks)
    if not PA.state.savedVars.enabled then
        return false
    end
    local linkData = gamepadLinks:GetCurrentLink()
    local can = linkData ~= nil and ProbeUtils.CanPreviewLink(linkData.link)
    if linkData and linkData.linkType == ITEM_LINK_TYPE then
        PA.state.lastHoveredLink = linkData.link
    end
    return can
end

local function Preview(gamepadLinks)
    local links, startIndex = GetPreviewableLinks(gamepadLinks)
    if #links > 0 then
        LinkPreview.Show(links, startIndex)
    end
end

---Square pressed: the links' own "Use" button doubles as Preview. The game shows that button only
---on a link it has an action for (a guild, a help page, a house: LINK_ACTION_NAMES,
---zo_gamepadlinks.lua:2-7), never on an item, and the strip keeps one button a keybind (a second
---on Square would put the game's off the strip), so the one descriptor is wrapped, as the player
---bank's R3 is (WrapBankUpgradeKeybind): on an item the preview can render it reads Preview, on the
---left with the screen's own buttons, and its press previews; on any other link every field
---answers as the game's own, where the game put it.
local function ShareUseKeybind(gamepadLinks, use)
    local origName, origVisible, origCallback, origAlignment = use.name, use.visible, use.callback, use.alignment
    local function Original(value, ...)
        if type(value) == "function" then
            return value(...)
        end
        return value
    end
    use.name = function(...)
        if Previews(gamepadLinks) then
            return GetString(SI_ITEM_ACTION_PREVIEW)
        end
        return Original(origName, ...)
    end
    use.visible = function(...)
        return Previews(gamepadLinks) or Original(origVisible, ...)
    end
    use.callback = function(...)
        if Previews(gamepadLinks) then
            Preview(gamepadLinks)
            return
        end
        return origCallback(...)
    end
    use.alignment = function(descriptor, group)
        if Previews(gamepadLinks) then
            return KEYBIND_STRIP_ALIGN_LEFT
        end
        if origAlignment ~= nil then
            return Original(origAlignment, descriptor, group)
        end
        return group and group.alignment
    end
end

---Secure post-hook body for ZO_GamepadLinks:AddKeybinds: Preview joins the instance's link buttons,
---once. Where the links' own "Use" button is on Square pressed (the chat's history, the guild hub)
---Preview shares it (ShareUseKeybind), so Square held is left free there for another add-on's
---button. Where the screen moved "Use" to another key because Square pressed is its own (the mail
---inbox: Delete on Square, "Use" on the left stick, mailinbox_gamepad.lua:59, :481-494), Preview is
---a button of its own on Square held (QUATERNARY), appended to the instance's group; the group is
---already registered on the first pass, so the new button is registered directly this time
---(RemoveKeybinds later removes the whole group, ours included: ZO_KeybindStrip:RemoveKeybindButtonGroup
---walks every descriptor in the group). That button carries its own alignment, LEFT, beside the
---screen's own buttons: the strip reads a descriptor's alignment before its group's
---(GetValueFromRawOrFunction in zo_keybindstrip.lua), and the group's is the game's choice for its
---link buttons, which they keep. A button added alone (the first pass) has no group and would fall
---to the strip's default, RIGHT. Its place among the left buttons is the strip's ordinary order (on
---gamepad, by key), so other add-ons' buttons fit.
local function InjectLinkKeybind(gamepadLinks)
    if PA.Hover then
        PA.Hover.OnGamepadLinksKeybinds()
    end
    if gamepadLinks.previewAnywhereInjected then
        return
    end
    gamepadLinks.previewAnywhereInjected = true

    local use = gamepadLinks.keybindStripDescriptor[1]
    if use.keybind == SQUARE then
        ShareUseKeybind(gamepadLinks, use)
        if gamepadLinks.registeredKeybinds then
            KEYBIND_STRIP:UpdateKeybindButton(use)
        end
        return
    end

    local descriptor = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        order = 30,
        keybind = SQUARE_HELD,
        name = GetString(SI_ITEM_ACTION_PREVIEW),
        callback = function()
            Preview(gamepadLinks)
        end,
        visible = function()
            return Previews(gamepadLinks)
        end,
    }
    table.insert(gamepadLinks.keybindStripDescriptor, descriptor)
    if gamepadLinks.registeredKeybinds then
        KEYBIND_STRIP:AddKeybindButton(descriptor)
    end
end

---Keep the link preview scenes open when a preview dismounts the player.
---The scene manager leaves UI mode, closing whatever screen is open, on every mount state change
---(ZO_IngameSceneManager:OnMountStateChanged in ingamescenemanager.lua), except on the scenes of
---a list local to that file: the stock screens that preview, because a preview dismounts the
---player. An add-on scene cannot be put on that list, so the manager's question is answered for
---the link preview scenes (the plain one and its interact twins share the name prefix) and
---passed on otherwise. Field: Furnishing Catalog 0.2.1 closed on its first preview while mounted.
function LinkPreview.KeepOpenOnMountChange()
    local manager = SCENE_MANAGER
    local original = manager.DoesCurrentSceneOverrideMountStateChange
    if type(original) ~= "function" then
        return
    end
    manager.DoesCurrentSceneOverrideMountStateChange = function(self, ...)
        local current = self:GetCurrentScene()
        local name = current and current:GetName()
        if name and string.find(name, LinkPreview.SCENE_NAME, 1, true) == 1 and self:IsShowing(name) then
            return true
        end
        return original(self, ...)
    end
end

function LinkPreview.Initialize()
    ITEM_PREVIEW_GAMEPAD.previewTypeObjects[LinkPreview.PREVIEW_TYPE] = ItemLinkPreviewType:New()
    LinkPreview.KeepOpenOnMountChange()

    local scene = ZO_Scene:New(LinkPreview.SCENE_NAME, SCENE_MANAGER)
    AddPreviewFragments(scene)
    sceneCreated = true

    PA.SecureHook(ZO_GamepadLinks, "AddKeybinds", PA.Guard("InjectLinkKeybind", InjectLinkKeybind))
end

PA.LinkPreview = LinkPreview
