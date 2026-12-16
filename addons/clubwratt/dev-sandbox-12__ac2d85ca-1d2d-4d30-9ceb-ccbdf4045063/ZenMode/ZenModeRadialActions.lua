-- ZenModeRadialActions.lua: Puts the on/off switch and the
-- nameplates switch on the LibRadialMenu wheel. LibRadialMenu is an optional
-- dependency: without it the same switches are rows of the settings page.

local ZenModeRadialActions = {}

local ADDON_ID = "ZenMode"
local ENTRY_ID = "toggle"
local ENTRY_ICON = "EsoUI/Art/Options/Gamepad/gp_options_camera.dds"
local NAMEPLATES_ENTRY_ID = "nameplates"
local NAMEPLATES_ENTRY_ICON = "EsoUI/Art/Options/Gamepad/gp_options_nameplates.dds"

function ZenModeRadialActions.Initialize()
    local radialMenu = _G["LibRadialMenu"]
    if type(radialMenu) ~= "table" or not radialMenu.RegisterAddon or not radialMenu.RegisterEntry then
        ZenMode.Log("LibRadialMenu not available; no wheel entry (the settings page has the switch)")
        return
    end

    radialMenu:RegisterAddon(ADDON_ID, ZenMode.title)
    radialMenu:RegisterEntry(ADDON_ID, "Zen Mode", ENTRY_ID, ENTRY_ICON,
        function()
            ZenMode.VisibilityActions.Toggle()
        end,
        "Turn hiding the UI on or off.")
    -- The game's own Screenshot Mode has a button for this.
    radialMenu:RegisterEntry(ADDON_ID, "Toggle Nameplates", NAMEPLATES_ENTRY_ID, NAMEPLATES_ENTRY_ICON,
        function()
            local settings = ZenMode.state.savedVars
            settings.hideNameplates = not settings.hideNameplates
            ZenMode.Log("hide nameplates: " .. tostring(settings.hideNameplates))
            ZenMode.VisibilityActions.Update()
        end,
        "Hide the names over heads with the UI, or leave them.")
end

ZenMode.RadialActions = ZenModeRadialActions
