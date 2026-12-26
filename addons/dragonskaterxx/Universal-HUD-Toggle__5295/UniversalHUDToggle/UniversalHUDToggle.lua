local name = "UniversalHUDToggle"
local events = EVENT_MANAGER
local hiddenByUs = false

ZO_CreateStringId("SI_BINDING_NAME_UHT_TOGGLE", "Hide / restore entire HUD")

-- The renderer hides the whole in-game GUI, including windows created
-- after this call. Leave individual controls and their animations alone.
function UniversalHUDToggle_Toggle()
    local hidden = GetGuiHidden("ingame")
    if not hidden and not (HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()) then
        return
    end
    ToggleShowIngameGui()
    hiddenByUs = not hidden and GetGuiHidden("ingame")
end

local function restore()
    if hiddenByUs and GetGuiHidden("ingame") then
        SetGuiHidden("ingame", false)
    end
    hiddenByUs = false
end

local function initialize(_, addon)
    if addon ~= name then return end
    events:UnregisterForEvent(name, EVENT_ADD_ON_LOADED)

    local panel = WINDOW_MANAGER:CreateTopLevelWindow("UHTCursorPanel")
    panel:SetDimensions(132, 32)
    panel:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -16, 16)
    panel:SetDrawTier(DT_HIGH)
    panel:SetHidden(true)
    local button = WINDOW_MANAGER:CreateControlFromVirtual("UHTHideButton", panel, "ZO_DefaultButton")
    button:SetAnchorFill()
    button:SetText("Hide HUD")
    button:SetHandler("OnClicked", UniversalHUDToggle_Toggle)

    HUD_UI_SCENE:RegisterCallback("StateChange", function(_, state)
        panel:SetHidden(state ~= SCENE_SHOWN)
    end)

    -- While the GUI is invisible the button itself cannot receive clicks.
    -- Listen for a fresh press in its rectangle only in cursor mode.
    events:RegisterForEvent(name, EVENT_GLOBAL_MOUSE_DOWN, function(_, key)
        if not hiddenByUs or key ~= MOUSE_BUTTON_INDEX_LEFT
            or not HUD_UI_SCENE:IsShowing() or not IsGameCameraUIModeActive() then return end
        local x, y = WINDOW_MANAGER:GetUIMousePosition()
        if x >= panel:GetLeft() and x <= panel:GetRight()
            and y >= panel:GetTop() and y <= panel:GetBottom() then
            restore()
        end
    end)

    -- Relinquish ownership if ESO or another add-on shows the GUI.
    events:RegisterForEvent(name, EVENT_GUI_HIDDEN, function(_, gui, hidden)
        if gui == "ingame" and not hidden then hiddenByUs = false end
    end)
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, _, state)
        if state == SCENE_SHOWING and scene ~= HUD_SCENE and scene ~= HUD_UI_SCENE then
            restore()
        end
    end)
    events:RegisterForEvent(name, EVENT_PLAYER_DEACTIVATED, restore)
    SLASH_COMMANDS["/uht"] = UniversalHUDToggle_Toggle
end

events:RegisterForEvent(name, EVENT_ADD_ON_LOADED, initialize)
