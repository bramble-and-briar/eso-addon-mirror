
SERVER_INFO_DISPLAY = {}
local SERVER_INFO_DISPLAY = SERVER_INFO_DISPLAY
local ADDON_NAME = "ServerInfoDisplay"

-- Read ## AddOnVersion (e.g., 10000) and split into "1.0.0"
local function GetFormattedAddOnVersion()
    local addOnManager = GetAddOnManager()
    for i = 1, addOnManager:GetNumAddOns() do
        local name = addOnManager:GetAddOnInfo(i)
        if name == ADDON_NAME then
            local rawVersion = addOnManager:GetAddOnVersion(i) or 0
            local major = math.floor(rawVersion / 10000)
            local minor = math.floor((rawVersion % 10000) / 100)
            local patch = rawVersion % 100
            return string.format("%d.%d.%d", major, minor, patch)
        end
    end
    return "0.0.0"
end

SERVER_INFO_DISPLAY.version = GetFormattedAddOnVersion()
SERVER_INFO_DISPLAY.author = "|c2046e5sshogrin|r"
SERVER_INFO_DISPLAY.name = ADDON_NAME
SERVER_INFO_DISPLAY.variableVersion = 2


SERVER_INFO_DISPLAY.defaults = {
    windowPosX = 0,
    windowPosY = 0,
    isLocked = false,
    fontColor = {
        R = 1,
        G = 1,
        B = 0,
        A = 1,
    },
    font = "BOLD_FONT",
    fontSize = 18
}

-- Function to display server info
function SERVER_INFO_DISPLAY:UpdateInfo()
    local serverName = GetWorldName()
    local accountName = GetDisplayName()
    local latency = GetLatency()
    local coloredLatency

    if latency >= 500 then
        coloredLatency = "|cFF0000" .. latency .. "ms|r"
    elseif latency >= 150 then
        coloredLatency = "|cFFFF00" .. latency .. "ms|r"
    else
        coloredLatency = "|c00FF00" .. latency .. "ms|r"
    end

    local infoString = string.format("  Server: %s | Account: %s | Latency: %s", serverName, accountName, coloredLatency)
    local label = GetControl("ServerInfoDisplayWindowLabel")
    if label then
        label:SetText(infoString)
    end
    return infoString
end

-- Display the message in the chat window (a simple way to show info)   
    --d(infoString) 

--Saves Display Window Location
function SERVER_INFO_DISPLAY:SaveLoc()
    local windowControl = GetControl("ServerInfoDisplayWindow")
        local currentX = windowControl:GetLeft()
        local currentY = windowControl:GetTop()
        SERVER_INFO_DISPLAY.savedVariables.windowPosX = currentX
        SERVER_INFO_DISPLAY.savedVariables.windowPosY = currentY
end

-- Restores Window Position
-- Restores Window Position
function SERVER_INFO_DISPLAY:RestoreWindowPosition()
    local left = SERVER_INFO_DISPLAY.savedVariables.windowPosX
    local top = SERVER_INFO_DISPLAY.savedVariables.windowPosY
    local windowControl = GetControl("ServerInfoDisplayWindow")

    if windowControl and left and top then
        windowControl:ClearAnchors()
        windowControl:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, top)
    end
end

-- Sets lock state of window.
function SERVER_INFO_DISPLAY:SetLockState(locked)
    local mainWindow = GetControl("ServerInfoDisplayWindow")
    SERVER_INFO_DISPLAY.savedVariables.isLocked = locked      
    if locked then
        mainWindow:SetMovable(false)
        mainWindow:SetMouseEnabled(false)
        -- Optional: Add a visual indicator that it is locked
    else
        mainWindow:SetMovable(true)
        mainWindow:SetMouseEnabled(true)
        -- Optional: Add a visual indicator that it is unlocked and can be moved
    end
end

-- Gets Lock State.
function SERVER_INFO_DISPLAY:GetLockState()
    return SERVER_INFO_DISPLAY.savedVariables.isLocked
end

-- Gets Font Color
function SERVER_INFO_DISPLAY:GetFontColor()
   return SERVER_INFO_DISPLAY.savedVariables.fontColor.R, SERVER_INFO_DISPLAY.savedVariables.fontColor.G, SERVER_INFO_DISPLAY.savedVariables.fontColor.B, SERVER_INFO_DISPLAY.savedVariables.fontColor.A
end

-- Sets Font Color
function SERVER_INFO_DISPLAY:SetFontColor(r, g, b, a)
    local label = GetControl("ServerInfoDisplayWindowLabel")
    if label then
        label:SetColor(r, g, b, a)
    end
    SERVER_INFO_DISPLAY.savedVariables.fontColor.R = r
    SERVER_INFO_DISPLAY.savedVariables.fontColor.G = g
    SERVER_INFO_DISPLAY.savedVariables.fontColor.B = b
    SERVER_INFO_DISPLAY.savedVariables.fontColor.A = a
end

function SERVER_INFO_DISPLAY:GetFontSize()
   return SERVER_INFO_DISPLAY.savedVariables.fontSize
end

function SERVER_INFO_DISPLAY:SetFontSize(v)
    local value = v
    if value == 38 then
        value = 36
    elseif value == 39 then
        value = 40
    elseif value > 26 and value % 2 ~= 0 then
        value = value - 1
    end

    local label = GetControl("ServerInfoDisplayWindowLabel")
    if label then
        label:SetFont("$(" .. SERVER_INFO_DISPLAY.savedVariables.font .. ")|$(KB_" .. value .. ")|soft-shadow-thick")
    end
    SERVER_INFO_DISPLAY.savedVariables.fontSize = value
end

function SERVER_INFO_DISPLAY:SetFont(font)
    local label = GetControl("ServerInfoDisplayWindowLabel")
    if label then
        label:SetFont("$(" .. font .. ")|$(KB_" .. SERVER_INFO_DISPLAY:GetFontSize() .. ")|soft-shadow-thick")
    end
    SERVER_INFO_DISPLAY.savedVariables.font = font
end

function SERVER_INFO_DISPLAY:GetFont()
   return SERVER_INFO_DISPLAY.savedVariables.font
end

-- Settings Panel
local function initializeServerInfoDisplayOptions()

    local panelName = "ServerInfoDisplayOptions"

    local panelData = {
        type = "panel",
		name = "Server Info Display",
        displayName = "|c2046e5Server Info Display|r",
        author = "|c2046e5s|r|c403cccs|r|c6032b2h|r|c802898o|r|c9f1e7eg|r|cbf1465r|r|cdf0a4bi|r|cff0031n|r",
        version = SERVER_INFO_DISPLAY.version,
        registerForRefresh = true,
    }

    local optionsTable = {
    [1] = {
        type = "checkbox",
        name = "Lock Window Position",
        tooltip = "Check this to lock the window in place to prevent moving it with the mouse.",
        getFunc = function() return SERVER_INFO_DISPLAY:GetLockState() end,
        setFunc = function(value) SERVER_INFO_DISPLAY:SetLockState(value) end,
        },
    [2] = {
           type = "colorpicker",
           name = "Font color",
           tooltip = "The color of the font for the server info window.",
           getFunc = function() return SERVER_INFO_DISPLAY:GetFontColor() end,
           setFunc = function( r, g, b, a ) SERVER_INFO_DISPLAY:SetFontColor(r, g, b, a) end
      },
    [3] = {
            type = "dropdown",
            name = "Font",
            tooltip = "The font of the server info display window.",
            default = SERVER_INFO_DISPLAY.savedVariables.font,
            choices = {
            "MEDIUM_FONT",
            "BOLD_FONT",
            "CHAT_FONT",
            "GAMEPAD_LIGHT_FONT",
            "GAMEPAD_MEDIUM_FONT",
            "GAMEPAD_BOLD_FONT",
            "ANTIQUE_FONT",
            "HANDWRITTEN_FONT",
            "STONE_TABLET_FONT"
         },
            getFunc = function() return SERVER_INFO_DISPLAY:GetFont() end,
            setFunc = function(value) SERVER_INFO_DISPLAY:SetFont(value) end,
      },
    [4] = {
           type = "slider",
           name = "Font size",
           tooltip = "The font size of the server info display window.",
           getFunc = function() return SERVER_INFO_DISPLAY:GetFontSize() end,
           setFunc = function(value) SERVER_INFO_DISPLAY:SetFontSize(value) end,
           min = 8,
           max = 40
      },
    }
    
    local LAM = LibAddonMenu2
    LAM:RegisterAddonPanel(panelName, panelData)
    LAM:RegisterOptionControls(panelName, optionsTable)
end

-- Function called when the addon loads
-- Function to display server info
function SERVER_INFO_DISPLAY:UpdateInfo()
    local serverName = GetWorldName()
    local accountName = GetDisplayName()
    local latency = GetLatency()
    local coloredLatency

    if latency >= 500 then
        coloredLatency = "|cFF0000" .. latency .. "ms|r"
    elseif latency >= 150 then
        coloredLatency = "|cFFFF00" .. latency .. "ms|r"
    else
        coloredLatency = "|c00FF00" .. latency .. "ms|r"
    end

    local infoString = string.format("  Server: %s | Account: %s | Latency: %s", serverName, accountName, coloredLatency)
    local label = GetControl("ServerInfoDisplayWindowLabel")
    if label then
        label:SetText(infoString)
    end
    return infoString
end

-- Function called when the addon loads
function SERVER_INFO_DISPLAY:Initialize()
    EVENT_MANAGER:RegisterForEvent(SERVER_INFO_DISPLAY.name, EVENT_PLAYER_ACTIVATED, function()
        SERVER_INFO_DISPLAY:UpdateInfo()
    end)

    EVENT_MANAGER:RegisterForEvent(SERVER_INFO_DISPLAY.name, EVENT_LATENCY_UPDATED, function()
        SERVER_INFO_DISPLAY:UpdateInfo()
    end)

    SERVER_INFO_DISPLAY:RestoreWindowPosition()
    SERVER_INFO_DISPLAY:SetLockState(SERVER_INFO_DISPLAY.savedVariables.isLocked)
    SERVER_INFO_DISPLAY:SetFontColor(
        SERVER_INFO_DISPLAY.savedVariables.fontColor.R,
        SERVER_INFO_DISPLAY.savedVariables.fontColor.G,
        SERVER_INFO_DISPLAY.savedVariables.fontColor.B,
        SERVER_INFO_DISPLAY.savedVariables.fontColor.A
    )
    SERVER_INFO_DISPLAY:SetFont(SERVER_INFO_DISPLAY.savedVariables.font)
    SERVER_INFO_DISPLAY:SetFontSize(SERVER_INFO_DISPLAY.savedVariables.fontSize)

    SLASH_COMMANDS["/serverinfo"] = function()
        d(SERVER_INFO_DISPLAY:UpdateInfo())
    end
end

-- Initialize the addon
function SERVER_INFO_DISPLAY.OnAddOnLoaded(_, addonName)
    if addonName ~= SERVER_INFO_DISPLAY.name then return end
    
    EVENT_MANAGER:UnregisterForEvent(SERVER_INFO_DISPLAY.name, EVENT_ADD_ON_LOADED) 

    SERVER_INFO_DISPLAY.savedVariables = ZO_SavedVars:NewAccountWide("ServerInfoDisplaySavedVariables", SERVER_INFO_DISPLAY.variableVersion, nil, SERVER_INFO_DISPLAY.defaults)

    initializeServerInfoDisplayOptions()
    SERVER_INFO_DISPLAY:Initialize()

end

EVENT_MANAGER:RegisterForEvent(SERVER_INFO_DISPLAY.name, EVENT_ADD_ON_LOADED, SERVER_INFO_DISPLAY.OnAddOnLoaded)