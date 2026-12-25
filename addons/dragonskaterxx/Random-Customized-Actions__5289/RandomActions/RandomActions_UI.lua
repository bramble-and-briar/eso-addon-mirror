-- Random tiles in Collections > Customized Actions, built like the game's Random Mount tiles.

local RA = RandomActions

local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER
local FX_CATEGORY = COLLECTIBLE_CATEGORY_TYPE_PLAYER_FX_OVERRIDE
local TILE_TEMPLATE = "ZO_CollectibleImitationTile_Keyboard_Control"

local TILES = {
    [RA.MODE_ACTIONS] = {
        name = "Random Action",
        icon = "EsoUI/Art/Icons/justice_stolen_dice_001.dds",
        description = "Picks one of your customized actions at random after each use.",
    },
    [RA.MODE_MIXED] = {
        name = "Random or Default",
        icon = "EsoUI/Art/Icons/ability_u34_pirates_dice.dds",
        description = "Picks one of your customized actions or the default look at random after each use.",
    },
}

local function RefreshTiles()
    local book = COLLECTIONS_BOOK
    if book.gridListPanelList and book.scene:IsShowing() then
        book.gridListPanelList:RefreshGridList()
    end
end

------------------------------------------------------------------------
-- Tile data, with the same functions as ZO_RandomMountCollectibleData
------------------------------------------------------------------------

local TileData = ZO_InitializingObject:Subclass()

function TileData:Initialize(key, mode, showLabel)
    self.key = key
    self.mode = mode
    self.showLabel = showLabel
end

function TileData:GetCategoryType()
    return FX_CATEGORY
end

function TileData:GetName()
    local name = TILES[self.mode].name
    if self.showLabel then
        name = name .. ": " .. RA.GetLabel(self.key)
    end
    return name
end

function TileData:GetIcon()
    return TILES[self.mode].icon
end

function TileData:GetDescription()
    local text = TILES[self.mode].description
    local looks = RA.BuildPool(self.key, self.mode)
    if #looks > 0 then
        local names = {}
        for index, id in ipairs(looks) do
            names[index] = RA.GetLookName(id)
        end
        text = text .. "\n\nIn the mix: " .. table.concat(names, ", ")
        text = text .. "\n\nRight-click an action to leave it out."
    end
    return text
end

function TileData:GetActiveCollectibleText()
    return "Next: " .. ZO_SELECTED_TEXT:Colorize(RA.GetLookName(RA.GetNextLook(self.key)))
end

function TileData:IsActive()
    return RA.GetMode(self.key) == self.mode
end

function TileData:IsLocked()
    return false
end

function TileData:IsBlocked()
    return #RA.BuildPool(self.key) == 0
end

function TileData:GetBlockReason()
    return self:IsBlocked() and "You have no customized action to pick from here." or ""
end

function TileData:IsUsable()
    return true
end

function TileData:Use()
    if self:IsActive() then
        RA.SetMode(self.key, nil)
    elseif self:IsBlocked() then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.GENERAL_ALERT_ERROR, self:GetBlockReason())
        return
    else
        RA.SetMode(self.key, self.mode)
    end
    RefreshTiles()
end

function TileData:GetPrimaryInteractionStringId()
    return self:IsActive() and SI_COLLECTIBLE_ACTION_PUT_AWAY or SI_COLLECTIBLE_ACTION_SET_ACTIVE
end

function TileData:ShouldSuppressActiveState()
    return false
end

function TileData:IsActiveStateSuppressed()
    return false
end

------------------------------------------------------------------------
-- Hooks
------------------------------------------------------------------------

-- The kinds of action shown in a category, normally one.
local function GetCategoryKeys(categoryData)
    local keys, seen = {}, {}
    for _, collectibleData in ipairs(categoryData:GetAllCollectibleDataObjects()) do
        if collectibleData:IsCategoryType(FX_CATEGORY) then
            local key = RA.GetKey(collectibleData:GetId())
            if key and not seen[key] then
                seen[key] = true
                keys[#keys + 1] = key
            end
        end
    end
    return keys
end

-- The grid can only be added to at the end, so refill it with the random tiles first.
local function OnContentListBuilt(book, categoryData)
    if not categoryData or not categoryData:GetCollectibleCategoryTypesInCategory()[FX_CATEGORY] then return end

    local grid = book.gridListPanelList
    local entries = {}
    for _, dataEntry in ipairs(grid:GetData()) do
        local data = dataEntry.data
        -- Leaves out headers, line breaks and empty cells, which the grid adds again itself.
        if data and data.gridHeaderTemplate and data.GetId then
            entries[#entries + 1] = data
        end
    end
    local keys = GetCategoryKeys(categoryData)
    if #entries == 0 or #keys == 0 then return end

    local function AddTile(key, mode)
        local entry = book.entryDataObjectPool:AcquireObject()
        entry:SetDataSource(TileData:New(key, mode, #keys > 1))
        entry.gridHeaderTemplate = ZO_GRID_SCROLL_LIST_DEFAULT_HEADER_TEMPLATE_KEYBOARD
        entry.gridHeaderName = ""
        grid:AddEntry(entry, TILE_TEMPLATE)
    end

    grid:ClearGridList()
    for _, key in ipairs(keys) do
        AddTile(key, RA.MODE_ACTIONS)
        AddTile(key, RA.MODE_MIXED)
    end
    for _, entry in ipairs(entries) do
        grid:AddEntry(entry, "ZO_CollectibleTile_Keyboard_Control")
    end
    grid:CommitGridList()
end

-- Choosing an action by hand turns random off, like choosing a mount does.
local function OnCollectibleUsed(collectibleData, actorCategory)
    if (actorCategory or PLAYER) ~= PLAYER or not collectibleData:IsCategoryType(FX_CATEGORY) then return end
    local key = RA.GetKey(collectibleData:GetId())
    if key and RA.GetMode(key) then
        RA.SetMode(key, nil)
        RefreshTiles()
    end
end

local function OnTileMenu(tile)
    local collectibleData = tile.collectibleData
    if not collectibleData or not collectibleData:IsUnlocked() or not collectibleData:IsCategoryType(FX_CATEGORY) then return end
    local id = collectibleData:GetId()
    local excluded = RA.IsExcluded(id)
    AddMenuItem(excluded and "Put Back in Random" or "Leave Out of Random", function()
        RA.SetExcluded(id, not excluded)
        RefreshTiles()
    end)
end

function RA.InitializeMenu()
    SecurePostHook(ZO_CollectionsBook, "BuildContentList", OnContentListBuilt)
    SecurePostHook(ZO_CollectibleData_Base, "Use", OnCollectibleUsed)
    SecurePostHook(ZO_CollectibleTile_Keyboard, "AddMenuOptions", OnTileMenu)
end
