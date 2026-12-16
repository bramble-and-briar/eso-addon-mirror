-- Ardy's Tether by @giga'chad

ArdysTether = ArdysTether or {}
local AT = ArdysTether

AT.NAME        = "ArdysTether"
AT.DISPLAY     = "Ardy's Tether"
AT.TITLE       = "|c9B30FFArdy's Tether|r"
AT.AUTHOR      = "|cFF0800@giga'chad|r"
AT.VERSION     = "1.1.0"
AT.BEAM_TEXTURE = "ArdysTether/textures/beam.dds"
AT.MAX_TETHERS = 5

local function Slot(r, g, b)
    return { target = "", colour = { r, g, b }, rainbow = false }
end

AT.DEFAULTS = {
    tethers = {
        Slot(0.25, 0.55, 1.00), -- blue
        Slot(0.20, 1.00, 0.45), -- green
        Slot(1.00, 0.78, 0.15), -- gold
        Slot(0.75, 0.35, 1.00), -- purple
        Slot(0.10, 0.95, 0.95), -- cyan
    },

    -- Look
    beamWidth   = 60,      -- cm
    height      = 1.7,     -- m above the ground
    maxLength   = 150,     -- m, no beam to anyone further away
    alpha       = 0.8,
    depthBuffer = false,

    -- Distance warning

    -- Trials
    hideInLucent = true,

    -- Guard
    guard = {
        enabled = true,
        colour  = { 0, 1, 0 },
        fade    = true,
        alert   = true, -- on-screen Guard Initiated / Received / Broken / Out of Range messages
    },
}

-- The per-character store also remembers whether this character uses the shared settings
AT.CHARACTER_DEFAULTS = ZO_ShallowTableCopy(AT.DEFAULTS)
AT.CHARACTER_DEFAULTS.useAccountWide = true

-- Switch between shared and per-character settings on the fly
function AT.SetAccountWide(useAccountWide)
    AT.characterSV.useAccountWide = useAccountWide
    AT.sv = useAccountWide and AT.accountSV or AT.characterSV
    AT.RefreshTargetLists()
    AT.RefreshLoop()
    if AT.panel then
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", AT.panel)
    end
end

function AT.Print(text)
    CHAT_ROUTER:AddSystemMessage("|c9B30FF[Tether]|r " .. text)
end

function AT.ClearAllTethers()
    for i = 1, AT.MAX_TETHERS do
        AT.sv.tethers[i].target = ""
    end
    AT.RefreshTargetLists()
    AT.RefreshLoop()
end

local function OnSlash(arg)
    arg = zo_strlower(zo_strtrim(arg or ""))
    if arg == "debug" then
        AT.debug = not AT.debug
        AT.Print("Guard debug messages " .. (AT.debug and "on" or "off") .. ".")
    elseif arg == "clear" or arg == "off" then
        AT.ClearAllTethers()
        AT.Print("All tethers cleared.")
    elseif AT.panel then
        LibAddonMenu2:OpenToPanel(AT.panel)
    end
end

local function OnLoaded(_, addonName)
    if addonName ~= AT.NAME then return end
    EVENT_MANAGER:UnregisterForEvent(AT.NAME, EVENT_ADD_ON_LOADED)

    -- Two stores, both kept separately for each server (NA / EU / PTS):
    -- one shared by the whole account, and one for this character only.
    local world = GetWorldName()
    AT.accountSV = ZO_SavedVars:NewAccountWide("ArdysTetherSV", 3, nil, AT.DEFAULTS, world)
    AT.characterSV = ZO_SavedVars:NewCharacterIdSettings("ArdysTetherSV", 3, nil, AT.CHARACTER_DEFAULTS, world)
    AT.sv = AT.characterSV.useAccountWide and AT.accountSV or AT.characterSV

    AT.InitBeams()
    AT.InitRoster()
    AT.InitGuard()
    AT.InitMenu()

    SLASH_COMMANDS["/tether"] = OnSlash
    AT.RefreshLoop()
end

EVENT_MANAGER:RegisterForEvent(AT.NAME, EVENT_ADD_ON_LOADED, OnLoaded)
