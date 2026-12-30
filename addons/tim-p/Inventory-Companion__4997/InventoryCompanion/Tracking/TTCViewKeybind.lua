local this = InventoryCompanion
local keybind = {}
this.TTCViewKeybind = keybind

local activeScene, stripAdded, initialized, polling, resumeAfterActivation
local updateName = this.Name .. "_TTCViewAvailability"
local group

local function Available()
    local ac = AutoCategory
    return this.accountWide.ttcIntegration.state == "enabled"
        and this.TamrielTradeCentre.IsReady()
        and type(ac) == "table" and ac.Inited == true and ac.Enabled == true
        and this.GetAutoCategoryState().enabled and this.AutoCategoryIntegration.IsAvailable()
end

local function SceneHasInventory()
    if activeScene == "store" or activeScene == "trade" then
        return INVENTORY_FRAGMENT:IsShowing()
    end
    return activeScene ~= nil or INVENTORY_FRAGMENT:IsShowing()
end

function keybind.Refresh()
    if not initialized then return end
    local integration = this.AutoCategoryIntegration
    if integration.IsTTCViewEnabled() and not Available() then
        integration.Run(function() integration.SetTTCViewEnabled(false) end)
    end
    local show = SceneHasInventory() and not IsInGamepadPreferredMode() and Available()
    if show and not stripAdded then
        KEYBIND_STRIP:AddKeybindButtonGroup(group)
        stripAdded = true
    elseif not show and stripAdded then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(group)
        stripAdded = false
    elseif show then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(group)
    end
    local needsPolling = integration.IsTTCViewEnabled() or this.accountWide.ttcIntegration.state == "enabled"
        and (activeScene ~= nil or INVENTORY_FRAGMENT:IsShowing())
    if needsPolling and not polling then
        EVENT_MANAGER:RegisterForUpdate(updateName, 1000, keybind.Refresh)
        polling = true
    elseif not needsPolling and polling then
        EVENT_MANAGER:UnregisterForUpdate(updateName)
        polling = false
    end
end

function keybind.Toggle()
    if not SceneHasInventory() or IsInGamepadPreferredMode() or not Available() then return end
    this.AutoCategoryIntegration.Run(function()
        this.AutoCategoryIntegration.SetTTCViewEnabled(not this.AutoCategoryIntegration.IsTTCViewEnabled())
    end)
    keybind.Refresh()
end

function keybind.Initialize()
    if initialized then return end
    initialized = true
    group = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = function()
                return this.AutoCategoryIntegration.IsTTCViewEnabled() and "TTC Mode: Active" or "TTC Mode: Activate"
            end,
            keybind = "InventoryCompanion_Toggle_TTCView",
            callback = keybind.Toggle,
        },
    }
    for _, name in ipairs({ "inventory", "bank", "houseBank", "guildBank", "furnitureVault",
        "smithing", "universalDeconstructionSceneKeyboard", "trade", "store" }) do
        local sceneName = name
        local scene = SCENE_MANAGER:GetScene(sceneName)
        if scene then
            scene:RegisterCallback("StateChange", function(_, state)
                if state == SCENE_SHOWN then
                    activeScene = sceneName
                    keybind.Refresh()
                elseif state == SCENE_HIDING and activeScene == sceneName then
                    activeScene = nil
                    keybind.Refresh()
                end
            end)
        else
            d("[InventoryCompanion] TTC view: inventory scene unavailable: " .. sceneName)
        end
    end
    INVENTORY_FRAGMENT:RegisterCallback("StateChange", keybind.Refresh)
    EVENT_MANAGER:RegisterForEvent(updateName, EVENT_PLAYER_DEACTIVATED, function()
        local integration = this.AutoCategoryIntegration
        if integration.IsTTCViewEnabled() then
            integration.Run(function() integration.SetTTCViewEnabled(false) end)
            resumeAfterActivation = not integration.IsTTCViewEnabled()
        end
    end)
    EVENT_MANAGER:RegisterForEvent(updateName, EVENT_PLAYER_ACTIVATED, function()
        if resumeAfterActivation then
            resumeAfterActivation = false
            if Available() then
                this.AutoCategoryIntegration.Run(function() this.AutoCategoryIntegration.SetTTCViewEnabled(true) end)
            end
            keybind.Refresh()
        end
    end)
end
