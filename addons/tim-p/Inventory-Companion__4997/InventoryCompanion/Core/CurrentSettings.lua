-- Core/CurrentSettings.lua
-- Which profile is in use, and the settings and positions of its panels.
local this = InventoryCompanion
local checks = this.SettingsChecks
local ValidateCoordinate = checks.ValidateCoordinate
local knownSceneLayouts = checks.knownSceneLayouts
local IsKnownPanelKey = checks.IsKnownPanelKey

-- Items
function this.GetActiveTrackedItems()
    return this.GetSettingsProfile().trackedItems
end

function this.GetSettingsProfile()
    if this.character.useCharacterItemList then return this.character end
    return this.accountWide
end

function this.GetItemTransfersPanelPosition(context)
    assert(context == "bank" or context == "houseBank", "Unknown Quick Transfers position context")
    return this.character.itemTransfersPanelPositions[context]
end

function this.SaveItemTransfersPanelPosition(context, offsetX, offsetY)
    assert(context == "bank" or context == "houseBank", "Unknown Quick Transfers position context")
    ValidateCoordinate(offsetX, "Quick Transfers offsetX", true)
    ValidateCoordinate(offsetY, "Quick Transfers offsetY", true)
    this.character.itemTransfersPanelPositions[context] = { offsetX = offsetX, offsetY = offsetY }
end

function this.GetPanelSettings(panelKey)
    assert(IsKnownPanelKey(panelKey), "Unknown panel ID: " .. tostring(panelKey))
    local settings = this.GetSettingsProfile().PanelSettings[panelKey]
    assert(type(settings) == "table", "Panel settings were not prepared for " .. panelKey)
    return settings
end

local function ValidateLayoutKey(layoutKey)
    assert(layoutKey == "Layout_NoScene" or knownSceneLayouts[layoutKey] == true,
        "Unknown panel layout ID: " .. tostring(layoutKey))
end

function this.GetPanelLayout(panelKey, layoutKey, characterId)
    assert(IsKnownPanelKey(panelKey), "Unknown panel ID: " .. tostring(panelKey))
    ValidateLayoutKey(layoutKey)
    local panel = this.GetPanelSettings(panelKey)
    if layoutKey == "Layout_NoScene" then
        local position = panel.Layout_NoScene
        assert(type(position) == "table", "Normal panel layout was not prepared for " .. panelKey)
        return position
    end
    assert(type(characterId) == "string" and characterId ~= "",
        "Scene panel layouts require a non-empty character ID")
    local layout = panel[layoutKey]
    if layout == nil then return nil end
    assert(type(layout) == "table", "Panel layout must be a table: " .. layoutKey)
    return layout[characterId]
end

function this.SavePanelLayout(panelKey, layoutKey, characterId, offsetX, offsetY)
    assert(IsKnownPanelKey(panelKey), "Unknown panel ID: " .. tostring(panelKey))
    ValidateLayoutKey(layoutKey)
    local allowNegative = panelKey == "Tracker" or panelKey == "Currency"
    ValidateCoordinate(offsetX, "Panel offsetX", allowNegative)
    ValidateCoordinate(offsetY, "Panel offsetY", allowNegative)
    local panel = this.GetPanelSettings(panelKey)
    if layoutKey == "Layout_NoScene" then
        local position = panel.Layout_NoScene
        assert(type(position) == "table", "Normal panel layout was not prepared for " .. panelKey)
        position.offsetX, position.offsetY = offsetX, offsetY
        return
    end
    assert(type(characterId) == "string" and characterId ~= "",
        "Scene panel layouts require a non-empty character ID")
    local layout = panel[layoutKey]
    if layout == nil then
        layout = {}
        panel[layoutKey] = layout
    end
    assert(type(layout) == "table", "Panel layout must be a table: " .. layoutKey)
    local position = layout[characterId]
    if position == nil then
        position = {}
        layout[characterId] = position
    end
    assert(type(position) == "table", "Panel scene position must be a table")
    position.offsetX, position.offsetY = offsetX, offsetY
end
