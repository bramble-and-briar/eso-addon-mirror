local OSF = OutfitStylesFavoritesPlus

-- Filter.lua
-- Installs a ZO_PreHook on gridListPanelList.AddEntry once at initialisation.
-- When OSF.showFavorites is true, filters entries by favorite status and the
-- active tag filter (All Favorites, Untagged, or a specific custom tag).
-- Also records the list of currently visible style IDs for Batch Edit "Select All".

OSF.visibleStyleKeys = {}

function OSF:DoesStyleMatchFilter(styleKey)
    if not self:IsFavorite(styleKey) then
        return false
    end

    local selectedTag = self.selectedTag
    if not selectedTag then
        return true
    elseif selectedTag == OSF.TAG_FILTER_UNTAGGED then
        return not self:HasAnyTag(styleKey)
    else
        return self:HasTag(styleKey, selectedTag)
    end
end

function OSF:InitializeFilter()
    local panel    = ZO_OUTFIT_STYLES_PANEL_KEYBOARD
    local gridList = panel.gridListPanelList

    ZO_PreHook(gridList, "ClearGridList", function()
        if #OSF.visibleStyleKeys > 0 then
            ZO_ClearNumericallyIndexedTable(OSF.visibleStyleKeys)
        end
    end)

    ZO_PreHook(gridList, "AddEntry", function(_, data)
        -- Always pass the clear-slot entry; it has no collectible ID.
        if data.clearAction then return end

        local styleKey = data:GetId()
        if OSF.showFavorites and not OSF:DoesStyleMatchFilter(styleKey) then
            return true -- returning true prevents the original AddEntry call
        end

        -- Only track visible IDs when Batch Edit mode is active (zero overhead in normal mode).
        if OSF.batchMode then
            table.insert(OSF.visibleStyleKeys, styleKey)
        end
    end)
end
