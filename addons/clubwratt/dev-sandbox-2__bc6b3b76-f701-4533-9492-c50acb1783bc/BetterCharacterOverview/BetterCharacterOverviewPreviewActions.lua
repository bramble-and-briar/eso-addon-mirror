-- BetterCharacterOverviewPreviewActions.lua: the 3D preview of a furnishing row on BCO's own scene.
-- A row is shown from its item link through the game's shared preview
-- object, the way the game's own link previews are. The preview's two
-- fragments join BCO's scene with the first preview of a visit and leave it
-- as the scene starts to hide. See ARCHITECTURE.md.
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local Count = I.Count
local IsFurnishing = I.IsFurnishing
-- @imports end

BCO.PREVIEW_TYPE = "BetterCharacterOverviewLink"
BCO.previewTypeRegistered = false
BCO.previewNote = nil

-- ZO_ItemPreviewType exists only in the game, so the type is made the first
-- time a preview is asked for rather than when this file loads.
local function EnsurePreviewType()
    if BCO.previewTypeRegistered then
        return true
    end

    if type(ZO_ItemPreviewType) ~= "table"
        or type(ITEM_PREVIEW_GAMEPAD) ~= "table"
        or type(ITEM_PREVIEW_GAMEPAD.previewTypeObjects) ~= "table"
    then
        return false
    end

    local LinkPreviewType = ZO_ItemPreviewType:Subclass()

    function LinkPreviewType:SetStaticParameters(itemLink)
        self.itemLink = itemLink
    end

    function LinkPreviewType:ResetStaticParameters()
        self.itemLink = nil
    end

    function LinkPreviewType:HasStaticParameters(itemLink)
        return self.itemLink == itemLink
    end

    function LinkPreviewType:Apply(variationIndex)
        pcall(PreviewItemLink, self.itemLink, variationIndex)
    end

    function LinkPreviewType:GetNumVariations()
        local ok, numVariations =
            pcall(GetNumItemLinkPreviewVariations, self.itemLink)
        return ok and numVariations or 0
    end

    function LinkPreviewType:GetVariationName(variationIndex)
        local ok, name = pcall(
            GetItemLinkPreviewVariationDisplayName,
            self.itemLink,
            variationIndex
        )
        if ok and name and name ~= "" then
            return name
        end
        return tostring(variationIndex)
    end

    ITEM_PREVIEW_GAMEPAD.previewTypeObjects[BCO.PREVIEW_TYPE] =
        LinkPreviewType:New()
    BCO.previewTypeRegistered = true
    return true
end

-- The game's preview fragment adds its own button layer (the furnishing's
-- variations) to whichever scene is up as it shows, and takes it back as it
-- hides. A scene that shares the fragment with the Inventory keeps it shown
-- from one scene to the other, so the layer would leave with the first
-- scene and never return to the second. So BCO's scene does not hold the
-- preview's fragments: they hide with the Inventory on the way in and show
-- with it again on the way back, as from any other screen, and BCO adds
-- them to its own scene only for the time it shows a preview.
BCO.previewFragmentsShown = false

---@return boolean shown the preview's fragments are on BCO's scene
function BCO:ShowPreviewFragments()
    if self.previewFragmentsShown then
        return true
    end

    if not self:IsScreenShowing() then
        return false
    end

    -- The options fragment first: the preview reads them as it shows.
    SCENE_MANAGER:AddFragment(
        GAMEPAD_NAV_QUADRANT_2_3_4_ITEM_PREVIEW_OPTIONS_FRAGMENT
    )
    SCENE_MANAGER:AddFragment(ITEM_PREVIEW_GAMEPAD:GetFragment())
    self.previewFragmentsShown = true
    return true
end

-- Called as BCO's scene starts to hide, so both are hidden before the
-- scene under it shows. The preview's fragment waits for its scene to be
-- hidden unless it is removed at once.
function BCO:HidePreviewFragments()
    if not self.previewFragmentsShown then
        return
    end

    self.previewFragmentsShown = false
    SCENE_MANAGER:RemoveFragmentImmediately(
        ITEM_PREVIEW_GAMEPAD:GetFragment()
    )
    SCENE_MANAGER:RemoveFragment(
        GAMEPAD_NAV_QUADRANT_2_3_4_ITEM_PREVIEW_OPTIONS_FRAGMENT
    )
end

local function IsPlayerMounted()
    return type(IsMounted) == "function" and IsMounted() == true
end

local function CanPreviewLink(itemLink)
    if type(CanItemLinkBePreviewed) ~= "function" then
        return false
    end
    local ok, canPreview = pcall(CanItemLinkBePreviewed, itemLink)
    return ok and canPreview == true
end

-- The row the item list is on, else the last one it was on.
function BCO:GetSelectedItemData(fallbackData)
    local targetData = self.itemList
        and self.itemList:GetTargetData()

    if targetData and targetData.bcoItem then
        self.lastSelectedItemData = targetData
        return targetData
    end

    if fallbackData and fallbackData.bcoItem then
        self.lastSelectedItemData = fallbackData
        return fallbackData
    end

    if self.lastSelectedItemData
        and self.lastSelectedItemData.bcoItem
    then
        return self.lastSelectedItemData
    end

    return nil
end

-- True from the Preview button until End Preview or leaving the item list.
function BCO:IsFurnishingPreviewActive()
    return self.furnishingPreviewConfirmed == true
end

-- A preview dismounts the player, and the game then closes any screen that
-- is not one of its own (it keeps a fixed list of scene names). So a
-- mounted player gets no preview here rather than a screen that closes.
function BCO:CanPreviewFurnishing(dataOrItem)
    local item = dataOrItem
        and dataOrItem.bcoItem
        or dataOrItem

    if not item
        or not IsFurnishing(item)
        or not item.itemLink
        or item.itemLink == ""
        or IsPlayerMounted()
    then
        return false
    end

    if type(IsCharacterPreviewingAvailable) == "function" then
        local ok, available = pcall(IsCharacterPreviewingAvailable)
        if ok and not available then
            return false
        end
    end

    local cached = rawget(item, "bcoCanPreviewLink")
    if cached == nil then
        cached = CanPreviewLink(item.itemLink)
        item.bcoCanPreviewLink = cached
    end

    return cached == true
end

---@return boolean shown the game took the preview
function BCO:PreviewFurnishing(item)
    if not self:CanPreviewFurnishing(item)
        or not EnsurePreviewType()
        or not self:ShowPreviewFragments()
    then
        return false
    end

    local preview = ITEM_PREVIEW_GAMEPAD

    preview:SharedPreviewSetup(self.PREVIEW_TYPE, item.itemLink)

    -- The game takes a preview at once, queues it until preview mode is
    -- ready, or drops it without a word when preview mode is off.
    if not preview:IsCurrentlyPreviewing(self.PREVIEW_TYPE, item.itemLink)
        and not preview:IsWaitingForPreviewBegin()
    then
        return false
    end

    Count("furnishing previews")
    self.furnishingPreviewConfirmed = true
    self.previewingFurnishingItemLink = item.itemLink
    self.previewingFurnishingItemKey = item.key
    return true
end

function BCO:EndFurnishingPreview()
    self.previewSelectionGeneration =
        self.previewSelectionGeneration + 1

    local wasActive = self.furnishingPreviewConfirmed

    self.furnishingPreviewConfirmed = false
    self.previewingFurnishingItemLink = nil
    self.previewingFurnishingItemKey = nil

    if wasActive
        and type(ITEM_PREVIEW_GAMEPAD) == "table"
        and type(ITEM_PREVIEW_GAMEPAD.EndCurrentPreview) == "function"
    then
        pcall(
            ITEM_PREVIEW_GAMEPAD.EndCurrentPreview,
            ITEM_PREVIEW_GAMEPAD
        )
    end

    return wasActive
end

-- While a preview is up it follows the cursor: the next furnishing row
-- replaces it, and a row that is no furnishing leaves it standing.
function BCO:UpdateActiveFurnishingPreview(selectedData)
    if not self:IsFurnishingPreviewActive() then
        return
    end

    local settledData = self:GetSelectedItemData(selectedData)
    local item = settledData and settledData.bcoItem

    if not item
        or item.key == self.previewingFurnishingItemKey
        or not self:CanPreviewFurnishing(item)
    then
        return
    end

    self:PreviewFurnishing(item)
end

-- One settle timer per selection change, so a held stick loads the model
-- of the row the player stops on and no other.
function BCO:ScheduleActiveFurnishingPreview(selectedData)
    if not self:IsFurnishingPreviewActive() then
        return
    end

    self.previewSelectionGeneration =
        self.previewSelectionGeneration + 1

    local generation = self.previewSelectionGeneration

    zo_callLater(function()
        if generation ~= BCO.previewSelectionGeneration
            or not BCO.active
            or not BCO:IsFurnishingPreviewActive()
        then
            return
        end

        BCO:UpdateActiveFurnishingPreview(selectedData)
    end, self.furnishingPreviewSettleMS or 90)
end
