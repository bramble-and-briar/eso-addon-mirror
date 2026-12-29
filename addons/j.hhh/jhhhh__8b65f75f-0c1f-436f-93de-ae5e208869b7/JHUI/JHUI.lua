-- JH UI settings menu and shared FAB scribing storage.
-- The reticle, stealth eye, combat colors and hit animation remain entirely
-- owned by ESO. Do not register any reticle events or change its controls.
local NAME = "JHUI"
local function allowed()
    return type(GetDisplayName)=="function" and string.lower(tostring(GetDisplayName() or "")):gsub("^@", "")=="jh20405270"
end
local function registerMenu()
    local lam = LibAddonMenu2
    if not lam and LibStub then
        local ok, lib = pcall(LibStub, "LibAddonMenu-2.0")
        if ok then lam = lib end
    end
    if lam and lam.RegisterAddonPanel and lam.RegisterOptionControls then
        lam:RegisterAddonPanel(NAME.."Options", {
            type="panel", name="JH UI", displayName="JH UI",
            author="Satuve, j.hhh", version="1.0.127", registerForRefresh=true,
            registerForDefaults=true,
        })
        local options = {{type="button", name="Move Frames", tooltip="UI-Editor öffnen", func=function() if MyUIMover.StartMoveFramesFromChat then MyUIMover.StartMoveFramesFromChat() end end}}
        for _,option in ipairs(MyUIMover.extraOptions) do options[#options+1]=option end
        lam:RegisterOptionControls(NAME.."Options",options)
    end
end
local function initialize()
    if not allowed() then return end
    EVENT_MANAGER:UnregisterForEvent(NAME,EVENT_PLAYER_ACTIVATED)
    -- Preserve the existing FAB scribing overrides for users upgrading from
    -- an older version. The legacy SavedVariables name is used only for FAB.
    local settings=ZO_SavedVars:NewAccountWide("MyUIReticleVars",1,nil,{})
    settings.style=nil
    if FancyActionBar and FancyActionBar.SetScribedConfigStorage then FancyActionBar.SetScribedConfigStorage(settings) end
    if MyUIMover.modulesReady then registerMenu()
    else MyUIMover.OnModulesReady=registerMenu end
end
EVENT_MANAGER:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,initialize)
