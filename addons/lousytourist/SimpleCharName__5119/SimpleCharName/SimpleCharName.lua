SimpleCharName = {}
local SimpleCharName = SimpleCharName

SimpleCharName.name = "SimpleCharName"

-- Localize global API functions, constants, scenes, and XML controls
local EVENT_MANAGER = EVENT_MANAGER
local EVENT_ADD_ON_LOADED = EVENT_ADD_ON_LOADED
local GuiRoot = GuiRoot
local TOPLEFT = TOPLEFT
local GetUnitName = GetUnitName
local GetWorldName = GetWorldName
local ZO_HUDFadeSceneFragment = ZO_HUDFadeSceneFragment
local HUD_SCENE = HUD_SCENE
local HUD_UI_SCENE = HUD_UI_SCENE

local window = SimpleCharNameWindow
local label = SimpleCharNameWindowLabel

local defaults = {
    left = nil,
    top = nil,
}

function SimpleCharName.OnMoveStop()
    SimpleCharName.savedVars.left = window:GetLeft()
    SimpleCharName.savedVars.top = window:GetTop()
end

local function Initialize()
    SimpleCharName.savedVars = ZO_SavedVars:NewAccountWide("SimpleCharNameVars", 1, GetWorldName(), defaults)

    if SimpleCharName.savedVars.left and SimpleCharName.savedVars.top then
        window:ClearAnchors()
        window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, SimpleCharName.savedVars.left, SimpleCharName.savedVars.top)
    end

    label:SetText(GetUnitName("player"))

    -- Register window as a HUD scene fragment so it hides in menus, maps, and dialogues
    local fragment = ZO_HUDFadeSceneFragment:New(window)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

local function OnAddOnLoaded(event, addonName)
    if addonName ~= SimpleCharName.name then return end

    EVENT_MANAGER:UnregisterForEvent(SimpleCharName.name, EVENT_ADD_ON_LOADED)
    Initialize()
end

EVENT_MANAGER:RegisterForEvent(SimpleCharName.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
