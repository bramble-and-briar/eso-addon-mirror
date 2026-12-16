-- BetterCharacterOverviewListActions.lua: filling the category and item lists, the item tooltip, the locations view, the source filter.
-- See ARCHITECTURE.md.
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local BuildSectionedItemRows = I.BuildSectionedItemRows
local Count = I.Count
local EMPTY_STATUS_INDICATOR_ICONS = I.EMPTY_STATUS_INDICATOR_ICONS
local ExpandedLocationText = I.ExpandedLocationText
local ForceTooltipControlVisible = I.ForceTooltipControlVisible
local IsGuildCategoryKey = I.IsGuildCategoryKey
local LocationCount = I.LocationCount
local LocationStatusText = I.LocationStatusText
local SetLocationTooltipInputEnabled = I.SetLocationTooltipInputEnabled
-- @imports end

-- The guild history's trader icon: a gamepad list icon of the game's own.
local GUILD_CATEGORY_ICON =
    "EsoUI/Art/Guild/History/Gamepad/gp_guildHistory_trader.dds"

function BCO:HandleItemSelectionChanged(selectedData)
    if not self.active
        or self:GetCurrentList() ~= self.itemList
    then
        return
    end

    Count("selection changes")

    local targetData = self.itemList:GetTargetData()
        or selectedData
    local settledData =
        self:GetSelectedItemData(targetData)

    self.lastSelectedItemData = settledData

    self:ScheduleActiveFurnishingPreview(
        settledData
    )
    -- The keybind strip is refreshed by the closures the list screen's
    -- base class attached when the list was created (they update the
    -- screen's current button group), so no extra pass is needed here.
    self:ScheduleItemTooltip(settledData)
end

function BCO:RefreshItemKeybinds()
    if not self.itemKeybinds then
        return
    end

    if KEYBIND_STRIP
        and type(KEYBIND_STRIP.UpdateKeybindButtonGroup)
            == "function"
    then
        pcall(
            KEYBIND_STRIP.UpdateKeybindButtonGroup,
            KEYBIND_STRIP,
            self.itemKeybinds
        )
    end
end

function BCO:ScheduleItemKeybindRefresh()
    self.itemKeybindRefreshGeneration =
        (self.itemKeybindRefreshGeneration or 0) + 1

    local generation =
        self.itemKeybindRefreshGeneration
    -- SetActiveKeybinds already evaluated the group once synchronously;
    -- only the late settling pass remains.
    local delays = { 200 }

    for index = 1, #delays do
        zo_callLater(function()
            if generation
                    ~= BCO.itemKeybindRefreshGeneration
                or not BCO.active
                or not BCO.screen
                or BCO.screen:GetCurrentList()
                    ~= BCO.itemList
            then
                return
            end

            -- The first row is selected while the custom list is becoming
            -- active. On PS5 its target data can arrive after the keybind
            -- group was initially evaluated, so refresh it over the same
            -- short settling window used by the tooltip.
            BCO:RefreshItemKeybinds()
        end, delays[index])
    end
end

function BCO:CollapseLocationView(refreshTooltip)
    local wasExpanded = self.locationViewExpanded

    self.locationViewExpanded = false
    self.expandedLocationItemKey = nil

    if wasExpanded then
        SetLocationTooltipInputEnabled(false)
        self:RefreshItemKeybinds()
    end

    if refreshTooltip
        and self.active
        and BCO.screen
        and BCO.screen:GetCurrentList()
            == self.itemList
    then
        self:ScheduleItemTooltip(
            self.itemList:GetTargetData()
        )
    end
end

function BCO:SetLocationViewExpanded(
    expanded,
    selectedData
)
    local item = selectedData
        and selectedData.bcoItem

    if not item then
        return
    end

    if expanded
        and LocationCount(item)
            <= self.collapsedLocationRows
    then
        return
    end

    self.locationViewExpanded = expanded == true
    self.expandedLocationItemKey =
        self.locationViewExpanded
        and item.key
        or nil

    SetLocationTooltipInputEnabled(
        self.locationViewExpanded
    )

    self.tooltipRefreshGeneration =
        self.tooltipRefreshGeneration + 1

    self:UpdateItemTooltip(selectedData)
    self:RefreshItemKeybinds()
end

function BCO:RenderExpandedLocationTooltip(item)
    local locationText, locationCount =
        ExpandedLocationText(item)

    if locationCount == 0 then
        return false
    end

    if GAMEPAD_TOOLTIPS.ClearStatusLabel then
        pcall(
            GAMEPAD_TOOLTIPS.ClearStatusLabel,
            GAMEPAD_TOOLTIPS,
            GAMEPAD_LEFT_TOOLTIP
        )
    end

    local rendered = false

    if GAMEPAD_TOOLTIPS.LayoutTitleAndDescriptionTooltip then
        rendered = pcall(
            GAMEPAD_TOOLTIPS.LayoutTitleAndDescriptionTooltip,
            GAMEPAD_TOOLTIPS,
            GAMEPAD_LEFT_TOOLTIP,
            "ITEM LOCATIONS",
            locationText
        )
    elseif GAMEPAD_TOOLTIPS.LayoutTextBlockTooltip then
        rendered = pcall(
            GAMEPAD_TOOLTIPS.LayoutTextBlockTooltip,
            GAMEPAD_TOOLTIPS,
            GAMEPAD_LEFT_TOOLTIP,
            "ITEM LOCATIONS\n\n" .. locationText
        )
    end

    if not rendered then
        local tooltipInfo =
            GAMEPAD_TOOLTIPS.tooltips
            and GAMEPAD_TOOLTIPS.tooltips[
                GAMEPAD_LEFT_TOOLTIP
            ]

        local tip = tooltipInfo
            and tooltipInfo.control
            and tooltipInfo.control.container
            and tooltipInfo.control.container.tip

        if tip
            and type(tip.LayoutTitleAndDescriptionTooltip)
                == "function"
        then
            rendered = pcall(
                tip.LayoutTitleAndDescriptionTooltip,
                tip,
                "ITEM LOCATIONS",
                locationText
            )
        elseif tip
            and tip.tooltip
            and type(
                tip.tooltip.LayoutTitleAndDescriptionTooltip
            ) == "function"
        then
            rendered = pcall(
                tip.tooltip.LayoutTitleAndDescriptionTooltip,
                tip.tooltip,
                "ITEM LOCATIONS",
                locationText
            )
        end
    end

    ForceTooltipControlVisible(
        GAMEPAD_LEFT_TOOLTIP
    )

    SetLocationTooltipInputEnabled(true)

    if GAMEPAD_TOOLTIPS.ResetScrollTooltipToTop then
        GAMEPAD_TOOLTIPS:ResetScrollTooltipToTop(
            GAMEPAD_LEFT_TOOLTIP
        )
    end

    return rendered
end

function BCO:UpdateItemTooltip(selectedData)
    if not GAMEPAD_TOOLTIPS then
        return false
    end

    Count("item tooltips")

    GAMEPAD_TOOLTIPS:ClearTooltip(
        GAMEPAD_LEFT_TOOLTIP
    )
    GAMEPAD_TOOLTIPS:ClearTooltip(
        GAMEPAD_RIGHT_TOOLTIP
    )

    local item = selectedData and selectedData.bcoItem
    if not item
        or not item.itemLink
        or item.itemLink == ""
    then
        self.renderedItemTooltipKey = nil
        -- Keep the shared left-tooltip scroll input at ESO's enabled default
        -- even for an empty row. An empty tooltip has no scroll extents, so
        -- ESO leaves the right-stick handler dormant on its own; disabling the
        -- input here previously leaked out and blocked scrolling elsewhere.
        SetLocationTooltipInputEnabled(true)
        return false
    end

    -- Record which item the left tooltip is showing (used by the /bcoscroll
    -- diagnostic to confirm BCO, not native, rendered the visible tooltip).
    self.renderedItemTooltipKey = item.key

    if self.locationViewExpanded
        and self.expandedLocationItemKey ~= item.key
    then
        self:CollapseLocationView(false)
    end

    if self.locationViewExpanded then
        return self:RenderExpandedLocationTooltip(item)
    end

    if GAMEPAD_TOOLTIPS.ResetScrollTooltipToTop then
        GAMEPAD_TOOLTIPS:ResetScrollTooltipToTop(
            GAMEPAD_LEFT_TOOLTIP
        )
    end

    local rendered = false

    -- The layout below runs the item tooltip hook; it counts this row
    -- from the row's own locations (see GetRowHeldCounts).
    self.tooltipRowItem = item

    -- This is the item-link path used by gamepad loot and other screens
    -- where there is no live bag slot available.
    if GAMEPAD_TOOLTIPS.LayoutItemWithStackCount then
        rendered = pcall(
            GAMEPAD_TOOLTIPS.LayoutItemWithStackCount,
            GAMEPAD_TOOLTIPS,
            GAMEPAD_LEFT_TOOLTIP,
            item.itemLink,
            false,                 -- not equipped
            nil,                   -- no creator name
            true,                  -- full durability
            nil,                   -- no preview value
            item.totalCount or 1
        )
    end

    if not rendered
        and GAMEPAD_TOOLTIPS.LayoutItemLink
    then
        rendered = pcall(
            GAMEPAD_TOOLTIPS.LayoutItemLink,
            GAMEPAD_TOOLTIPS,
            GAMEPAD_LEFT_TOOLTIP,
            item.itemLink
        )
    end

    -- Console fallback: call the concrete tooltip control directly.
    if not rendered then
        local tooltipInfo =
            GAMEPAD_TOOLTIPS.tooltips
            and GAMEPAD_TOOLTIPS.tooltips[
                GAMEPAD_LEFT_TOOLTIP
            ]

        local tip = tooltipInfo
            and tooltipInfo.control
            and tooltipInfo.control.container
            and tooltipInfo.control.container.tip

        if tip and type(tip.LayoutItemLink) == "function" then
            rendered = pcall(
                tip.LayoutItemLink,
                tip,
                item.itemLink
            )
        elseif tip
            and tip.tooltip
            and type(tip.tooltip.LayoutItemLink) == "function"
        then
            rendered = pcall(
                tip.tooltip.LayoutItemLink,
                tip.tooltip,
                item.itemLink
            )
        end
    end

    self.tooltipRowItem = nil

    ForceTooltipControlVisible(
        GAMEPAD_LEFT_TOOLTIP
    )

    -- Category mode and scene shutdown disable tooltip input. Item-link
    -- layout does not reliably enable it again on console, so explicitly
    -- restore the standard right-stick scroll handler for ordinary BCO item
    -- tooltips just as the Currencies and expanded Locations views do.
    SetLocationTooltipInputEnabled(true)

    local locationStatusText =
        LocationStatusText(item)

    if locationStatusText ~= ""
        and GAMEPAD_TOOLTIPS.SetStatusLabelText
    then
        GAMEPAD_TOOLTIPS:SetStatusLabelText(
            GAMEPAD_LEFT_TOOLTIP,
            locationStatusText,
            ""
        )
    end

    return rendered
end

-- One short settle timer per selection change. While the stick is held the
-- list reports a new target every frame; each call bumps the generation and
-- cancels the previous timer, so only the row the player stops on is laid
-- out (a full item tooltip layout is one of the more expensive UI
-- operations available). A single late confirmation pass covers the first
-- row's target data arriving late on PS5; it re-lays only if the target
-- row differs from what was drawn.
BCO.tooltipSettleMS = 60
BCO.tooltipConfirmMS = 200

function BCO:ScheduleItemTooltip(selectedData)
    Count("tooltips scheduled")
    self.tooltipRefreshGeneration =
        self.tooltipRefreshGeneration + 1

    local generation = self.tooltipRefreshGeneration
    local pendingData = selectedData
    local renderedData = nil

    local function IsStale()
        return generation ~= BCO.tooltipRefreshGeneration
            or not BCO.active
            or not BCO.screen
            or BCO.screen:GetCurrentList()
                ~= BCO.itemList
    end

    local function Render()
        local currentData =
            BCO.itemList:GetTargetData()
            or pendingData

        if currentData == renderedData then
            return
        end

        if BCO:UpdateItemTooltip(currentData) then
            renderedData = currentData
        end
    end

    zo_callLater(function()
        if IsStale() then
            return
        end

        Render()

        zo_callLater(function()
            if IsStale() then
                return
            end

            Render()
        end, BCO.tooltipConfirmMS)
    end, BCO.tooltipSettleMS)
end

function BCO:RefreshCategoryList(
    selectDefault,
    preferredCategoryKey
)
    Count("category list refreshes")

    local list = self.categoryList
    list:Clear()

    -- Kick off (or continue) the aggregate build; the loading row below
    -- stays until StartIndexBuild's completion callback refreshes this list.
    self:EnsureIndex()

    if not self.indexReady then
        local loading = ZO_GamepadEntryData:New(
            "Building account inventory...",
            nil
        )
        loading.bcoKey = "loading"
        loading.bcoLoading = true

        list:AddEntry(
            "ZO_GamepadItemEntryTemplate",
            loading
        )

        list:Commit()
        return
    end

    if self:GetInventoryFilterKey() == "storage"
        and not self:HasStorageSnapshots()
    then
        if list.SetNoItemText then
            list:SetNoItemText(
                "Open each housing storage container or visit an owned house once to add it to All Inventories."
            )
        end

        list:Commit()
        return
    end

    if self:GetInventoryFilterKey() == "listings"
        and not self:HasListingSnapshots()
    then
        if list.SetNoItemText then
            list:SetNoItemText(
                "Open Listings at a guild trader once to record your guild store listings."
            )
        end

        list:Commit()
        return
    end

    local visibleCategories = {}
    local searchHits = nil

    if self.searchText ~= "" then
        searchHits = self:ComputeCategorySearchHits(
            self.searchText
        )
    end

    for index = 1, #self.categories do
        local category = self.categories[index]

        if category.key == "currencies"
            or not searchHits
            or searchHits[category.key]
        then
            visibleCategories[
                #visibleCategories + 1
            ] = {
                category = category,
                originalIndex = index,
            }
        end

        -- Under ALL ITEMS, a row per guild: what is listed at its trader.
        if category.key == "all"
            and self:ShowsGuildCategories()
        then
            local guildCategories =
                self:GetGuildCategories()

            for guildIndex = 1, #guildCategories do
                local guildCategory =
                    guildCategories[guildIndex]

                if not searchHits
                    or searchHits[guildCategory.key]
                then
                    visibleCategories[
                        #visibleCategories + 1
                    ] = {
                        category = guildCategory,
                        icon = GUILD_CATEGORY_ICON,
                    }
                end
            end
        end
    end

    for visibleIndex = 1, #visibleCategories do
        local entry =
            visibleCategories[visibleIndex]
        local category = entry.category

        local data = ZO_GamepadEntryData:New(
            category.name,
            entry.icon
                or self.categoryIcons[category.key]
        )

        data.bcoKey = category.key
        data.bcoCurrencyEntry =
            category.key == "currencies"
        data.bcoCategoryIndex =
            entry.originalIndex
        data.bcoOfflineEntry = true
        data.overrideStatusIndicatorIcons =
            EMPTY_STATUS_INDICATOR_ICONS

        if data.SetIconTintOnSelection then
            data:SetIconTintOnSelection(true)
        end

        list:AddEntry(
            "ZO_GamepadItemEntryTemplate",
            data
        )
    end

    if list.SetNoItemText then
        if self.searchText ~= "" then
            list:SetNoItemText(
                "No saved items match this search."
            )
        else
            list:SetNoItemText(
                "No saved inventory data."
            )
        end
    end

    list:Commit()

    if selectDefault
        and list.SetSelectedIndexWithoutAnimation
        and #visibleCategories > 0
    then
        local selectedIndex = 1

        if preferredCategoryKey then
            for index = 1, #visibleCategories do
                if visibleCategories[index]
                    .category.key
                    == preferredCategoryKey
                then
                    selectedIndex = index
                    break
                end
            end
        end

        list:SetSelectedIndexWithoutAnimation(
            selectedIndex
        )
    end
end

function BCO:RefreshItemList(
    selectDefault,
    preferredItemKey
)
    Count("item list refreshes")
    self:CollapseLocationView(false)

    local list = self.itemList
    list:Clear()
    self.firstItemEntryData = nil

    local categoryData = self.categoryList:GetTargetData()

    self.selectedCategoryKey =
        categoryData
        and categoryData.bcoKey
        or self.selectedCategoryKey
        or "all"

    -- Save the selected title before the category list becomes inactive.
    -- On console, GetTargetData() is not guaranteed to remain available after
    -- switching to the dedicated item list.
    self.selectedCategoryName =
        self:GetCategoryName(self.selectedCategoryKey)
        or "ALL INVENTORIES"

    if categoryData and categoryData.bcoCategoryIndex then
        self.savedVars.settings.categoryIndex =
            categoryData.bcoCategoryIndex
    end

    local items = self:FilterItems(
        self.selectedCategoryKey
    )

    local sectionedRows =
        BuildSectionedItemRows(
            items,
            self.selectedCategoryKey
        )
    local previousSectionName = nil

    for index = 1, #sectionedRows do
        local row = sectionedRows[index]
        local item = row.item

        -- Reuse the row object across refreshes. A ZO_GamepadEntryData is
        -- ~1.3 KB; rebuilding every row for a few thousand items on each
        -- inventory event was several MB of garbage per refresh. Rows are
        -- cached on the item (or its filtered view) and released with the
        -- aggregate when All Inventories closes. Only the fields that can change
        -- between refreshes are rewritten below.
        local data = rawget(item, "bcoEntryData")

        if not data then
            data = ZO_GamepadEntryData:New(
                item.name,
                item.icon
            )

            data.displayQuality =
                item.quality
                or ITEM_DISPLAY_QUALITY_NORMAL

            if data.SetNameColors
                and data.GetColorsBasedOnQuality
            then
                data:SetNameColors(
                    data:GetColorsBasedOnQuality(
                        data.displayQuality
                    )
                )
            elseif data.SetNameColors
                and GetItemQualityColor
            then
                local qualityColor =
                    GetItemQualityColor(
                        data.displayQuality
                    )

                data:SetNameColors(
                    qualityColor,
                    qualityColor
                )
            end

            data.bcoKey = item.key
            data.bcoItem = item
            data.bcoOfflineEntry = true
            data.itemLink = item.itemLink
            data.overrideStatusIndicatorIcons =
                EMPTY_STATUS_INDICATOR_ICONS

            item.bcoEntryData = data
        end

        data.stackCount = item.totalCount
        data.bestItemCategoryName =
            row.sectionName

        if index == 1 then
            self.firstItemEntryData = data
        end

        if row.sectionName ~= previousSectionName then
            previousSectionName =
                row.sectionName

            data:SetHeader(
                row.sectionName
            )

            list:AddEntry(
                "ZO_GamepadItemSubEntryTemplateWithHeader",
                data
            )
        else
            data.header = nil

            list:AddEntry(
                "ZO_GamepadItemSubEntryTemplate",
                data
            )
        end
    end

    if list.SetNoItemText then
        if self.searchText ~= "" then
            list:SetNoItemText(
                "No items in this category match the search."
            )
        elseif IsGuildCategoryKey(self.selectedCategoryKey) then
            list:SetNoItemText(
                "Nothing listed at this guild's trader."
            )
        elseif self:GetInventoryFilterKey() == "storage"
            and not self:HasStorageSnapshots()
        then
            list:SetNoItemText(
                "Open each housing storage container or visit an owned house once to add it to All Inventories."
            )
        elseif self:GetInventoryFilterKey() == "storage" then
            list:SetNoItemText(
                "No saved storage items in this category."
            )
        elseif self:GetInventoryFilterKey() == "listings"
            and not self:HasListingSnapshots()
        then
            list:SetNoItemText(
                "Open Listings at a guild trader once to record your guild store listings."
            )
        elseif self:GetInventoryFilterKey() == "listings" then
            list:SetNoItemText(
                "No guild store listings in this category."
            )
        else
            list:SetNoItemText(
                "No saved items in this category."
            )
        end
    end

    list:Commit()

    if selectDefault
        and list.SetSelectedIndexWithoutAnimation
        and #items > 0
    then
        local selectedIndex = 1

        if preferredItemKey then
            for index = 1, #sectionedRows do
                if sectionedRows[index].item.key
                    == preferredItemKey
                then
                    selectedIndex = index
                    break
                end
            end
        end

        list:SetSelectedIndexWithoutAnimation(
            selectedIndex
        )
    end

    local targetData = list:GetTargetData()
        or self.firstItemEntryData

    if targetData and targetData.bcoItem then
        self.lastSelectedItemData = targetData
    end
end

function BCO:RefreshActiveBCOList(selectDefault)
    if not self.active or not BCO.screen then
        return
    end

    local current = BCO.screen:GetCurrentList()

    if current == self.categoryList then
        self:RefreshCategoryList(selectDefault)
    elseif current == self.itemList then
        self:RefreshItemList(selectDefault)
    end
end

function BCO:CycleInventoryFilter()
    local filters = self.inventoryFilters

    if not filters or #filters == 0 then
        return
    end

    local current = self:GetCurrentList()

    if current == self.categoryList then
        local currentData =
            self.categoryList:GetTargetData()

        if currentData
            and currentData.bcoKey == "currencies"
        then
            return
        end
    elseif current == self.itemList
        and IsGuildCategoryKey(self.selectedCategoryKey)
    then
        -- A guild's list is its listings under every source.
        return
    end

    self.inventoryFilterIndex =
        (self.inventoryFilterIndex % #filters) + 1

    self:CollapseLocationView(false)
    self.searchText = self:ReadSearchText()

    if current == self.categoryList then
        local selectedData =
            self.categoryList:GetTargetData()
        local preferredCategoryKey = selectedData
            and selectedData.bcoKey

        self:RefreshCategoryList(
            true,
            preferredCategoryKey
        )

        self:UpdateCategoryTooltip(
            self.categoryList:GetTargetData()
        )
    elseif current == self.itemList then
        local selectedData =
            self.itemList:GetTargetData()
        local preferredItemKey = selectedData
            and selectedData.bcoKey

        self:RefreshItemList(
            true,
            preferredItemKey
        )

        local refreshedData =
            self.itemList:GetTargetData()

        self.lastSelectedItemData = refreshedData

        self:ScheduleItemTooltip(
            refreshedData
        )
    end

    self:RefreshCurrentKeybinds()

    if SOUNDS and SOUNDS.DEFAULT_CLICK then
        PlaySound(SOUNDS.DEFAULT_CLICK)
    end
end
