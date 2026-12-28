-- OutfitStylesFavoritesPlus
-- Extends the Outfit Styles panel with a favorites & tag-grouping system:
--   - "Show Favorites" checkbox & custom tag filter dropdown
--   - Custom tag creation, renaming, deletion, and quick-add via right-click menu
--   - Batch Edit mode for multi-selecting styles and bulk favorite / tag actions
--   - Gold-star badge, batch selection overlay, and tooltip tag display
--   - Account-wide persistent storage via ZO_SavedVars

OutfitStylesFavoritesPlus = OutfitStylesFavoritesPlus or {}
local OSF = OutfitStylesFavoritesPlus

-- Runtime filter state; not persisted (defaults to off each session so the
-- player never logs in to a silently filtered grid).
OSF.showFavorites = false
OSF.selectedTag = nil

local function OnAddOnLoaded(_, addonName)
    if addonName ~= "OutfitStylesFavoritesPlus" then return end
    EVENT_MANAGER:UnregisterForEvent("OutfitStylesFavoritesPlus", EVENT_ADD_ON_LOADED)

    OSF:InitializeSavedVars()   -- src/Favorites.lua  – must come first
    OSF:InitializeDialogs()     -- src/Dialogs.lua
    OSF:InitializeFilter()      -- src/Filter.lua
    OSF:InitializeCheckbox()    -- src/Checkbox.lua
    OSF:InitializeBatchEdit()   -- src/BatchEdit.lua
    OSF:InitializeToolbar()     -- src/Toolbar.lua
    OSF:InitializeContextMenu() -- src/ContextMenu.lua
    OSF:InitializeHighlight()   -- src/Highlight.lua
end

EVENT_MANAGER:RegisterForEvent("OutfitStylesFavoritesPlus", EVENT_ADD_ON_LOADED, OnAddOnLoaded)
