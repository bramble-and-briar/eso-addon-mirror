-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local Preview = {}
Preview.__index = Preview
LibLFCrafting.Preview = Preview

-- All keyboard stations share ESO's camera and keybind strip. Each Show
-- gets its own object so a delayed failure cannot close a later preview.
local current

local function ToggleCamera()
    ITEM_PREVIEW_KEYBOARD:ToggleInteractionCameraPreview(FRAME_TARGET_CRAFTING_FRAGMENT,
        FRAME_PLAYER_ON_SCENE_HIDDEN_FRAGMENT, CRAFTING_PREVIEW_OPTIONS_FRAGMENT)
end

-- Return whether this controller owns the camera, including a queued preview.
function Preview:IsActive()
    return current ~= nil and current.owner == self
end

-- Release the camera and bindings on station exit or handoff to the stock
-- UI. This skips the host callbacks so the window stays closed.
function Preview:Close()
    if not self:IsActive() then return end

    local preview = current

    current = nil
    self.finish:SetHidden(true)

    if preview.exitButton then
        KEYBIND_STRIP:RemoveKeybindButton(preview.exitButton)
        KEYBIND_STRIP:RestoreDefaultExit()
    end

    if preview.onClose then
        local layer = CLOSE_ACTIONS_INTERCEPT_LAYER_FRAGMENT
        layer:UnregisterCallback("InterceptCloseAction", preview.onClose)

        if preview.addedLayer then SCENE_MANAGER:RemoveFragment(layer) end
    end

    -- As in ZO_Provisioner:TogglePreviewMode, removing the camera fragment
    -- lets OnPreviewHidden end the current preview exactly once.
    if ITEM_PREVIEW_KEYBOARD:IsInteractionCameraPreviewEnabled() then
        ToggleCamera()
    end

    ITEM_PREVIEW_KEYBOARD.previewTypeObjects[self.name] = nil
end

-- Ignore stale camera callbacks and notify only a still-active host.
local function Finish(preview, failed)
    if not preview or current ~= preview then return end

    local owner = preview.owner
    owner:Close()

    if owner.scene:IsShowing() and owner.host.active() then
        if failed then
            owner.host.failed()
        else
            owner.host.closed()
        end
    end
end

-- Return a keyboard preview controller for the addon name and station scene.
-- Supply active(), closed() and failed(). Restore and refresh the host
-- window from either completion callback. Optional button overrides UI.Button.
function Preview.Create(host)
    local name, scene = host.name, host.scene
    local self = setmetatable({ name = name, scene = scene, host = host }, Preview)

    local button = (host.button or LibLFCrafting.UI.Button)(GuiRoot, 0, 0, 166, 32, "End preview", function()
        if self:IsActive() then Finish(current) end
    end)

    button:ClearAnchors()
    button:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, -94)
    button:SetHidden(true)
    self.finish = button

    return self
end

-- ESO's recipe preview calls the private PreviewProvisionerItemAsFurniture.
-- Give the keyboard preview a separate type for the public result-link API
-- so ESO still handles camera readiness, variations and furniture actions.
local LinkPreview = {}
LinkPreview.__index = LinkPreview

function LinkPreview:SetStaticParameters(link) self.link = link end
function LinkPreview:ResetStaticParameters() self.link = nil end
function LinkPreview:HasStaticParameters(link) return self.link == link end
function LinkPreview:GetNumVariations() return GetNumItemLinkPreviewVariations(self.link) end
function LinkPreview:GetVariationName(i) return GetItemLinkPreviewVariationDisplayName(self.link, i) end
function LinkPreview:GetNumActions(i) return GetNumItemLinkPreviewActions(self.link, i) end
function LinkPreview:GetActionName(i, j) return GetItemLinkPreviewActionDisplayName(self.link, i, j) end

-- Apply a variation or action and report only the first preview error.
function LinkPreview:TryApply(fn, ...)
    if self.failed or pcall(fn, ...) then return end

    self.failed = true

    -- A queued preview or a later variation can fail after Show.
    -- Let ESO finish updating its controls before removing the preview.
    zo_callLater(function()
        Finish(self, true)
    end, 0)
end

-- Apply variation i to the first link and the default to each other slot.
function LinkPreview:Apply(i)
    self:TryApply(PreviewItemLink, self.link, i)

    -- ESO displays the collection once, after this callback returns.
    for _, link in ipairs(self.additionalLinks) do
        self:TryApply(PreviewItemLink, link, 1)
    end
end

function LinkPreview:ApplyAction(i, j) self:TryApply(PreviewItemLinkAction, self.link, i, j) end

-- Start the camera for link. A queued preview counts as started.
function LinkPreview:Begin(link)
    local camera = ITEM_PREVIEW_KEYBOARD
    ToggleCamera()

    if not camera:IsInteractionCameraPreviewEnabled() then return false end

    camera:ClearPreviewCollection()
    camera.previewTypeObjects[self.owner.name] = self
    camera:SharedPreviewSetup(self.owner.name, link)

    return not self.failed and (self.link == link or camera:IsWaitingForPreviewBegin())
end

local function CanPreview(link)
    return link and link ~= "" and CanItemLinkBePreviewed(link)
end

-- Show one or more result links together. Hide the host window only on
-- true. An invalid link calls failed(), but a busy camera or inactive
-- station simply returns false. Preview errors can also arrive later.
function Preview:Show(link, ...)
    if current or not self.scene:IsShowing() or IsInGamepadPreferredMode()
        or not self.host.active() or ZO_CraftingUtils_IsPerformingCraftProcess()
        or ITEM_PREVIEW_KEYBOARD:IsInteractionCameraPreviewEnabled() then return false end

    if not CanPreview(link) then
        self.host.failed()
        return false
    end

    local additionalLinks = { ... }

    for i = 1, select("#", ...) do
        if not CanPreview(additionalLinks[i]) then
            self.host.failed()
            return false
        end
    end

    local preview = setmetatable({ owner = self, additionalLinks = additionalLinks }, LinkPreview)
    current = preview

    local ok, started = pcall(preview.Begin, preview, link)

    if not ok or not started then
        Finish(preview, true)
        return false
    end

    if current ~= preview then return false end

    local layer = CLOSE_ACTIONS_INTERCEPT_LAYER_FRAGMENT

    preview.onClose = function(keybind)
        if keybind == "CLOSE_INTERCEPT_TOGGLE_SYSTEM" and current == preview
            and self.scene:IsShowing() and self.host.active() and not ZO_Dialogs_IsShowingDialog() then
            Finish(preview)
            return true
        end
    end

    layer:RegisterCallback("InterceptCloseAction", preview.onClose)
    preview.addedLayer = not self.scene:HasFragment(layer)

    if preview.addedLayer then SCENE_MANAGER:AddFragment(layer) end

    -- The strip's Exit requests the base scene directly, bypassing Escape.
    if KEYBIND_STRIP:HasDefaultExit() then
        preview.exitButton = {
            name = GetString(SI_EXIT_BUTTON), keybind = "UI_SHORTCUT_EXIT",
            order = -10000, callback = function() Finish(preview) end,
        }
        KEYBIND_STRIP:RemoveDefaultExit()
        KEYBIND_STRIP:AddKeybindButton(preview.exitButton)
    end

    self.finish:SetHidden(false)
    return true
end
