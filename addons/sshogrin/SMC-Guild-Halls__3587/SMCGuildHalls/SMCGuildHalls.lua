SMCGuildHalls = SMCGuildHalls or {}

local ADDON_NAME = "SMCGuildHalls"
local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER
local ChatWindow = ZO_ChatWindow
local ChatNotifications = ZO_ChatWindowNotifications
local InfoTooltip = InformationTooltip
local MyDisplayName = GetDisplayName()

-- Read ## AddOnVersion (e.g., 10108) and split into "1.1.8"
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

SMCGuildHalls.name = ADDON_NAME
SMCGuildHalls.author = "|c2046e5sshogrin|r"
SMCGuildHalls.version = GetFormattedAddOnVersion()

local function TeleportToAccountHouse(targetAccount)
    if string.lower(targetAccount) == string.lower(MyDisplayName) then
        local primaryHouseId = GetHousingPrimaryHouse()
        if primaryHouseId and primaryHouseId > 0 then
            RequestJumpToHouse(primaryHouseId)
        else
            d("[SMCGuildHalls] You do not have a primary residence set.")
        end
    else
        JumpToHouse(targetAccount)
    end
end

local function SMCGuildHalls_Initialize(eventCode, addOnName)
    if addOnName ~= ADDON_NAME then return end

    EM:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    local button1 = WM:CreateControl("SMCGuildHalls1", ChatWindow, CT_BUTTON)
    button1:SetDimensions(32, 32)
    button1:SetAnchor(TOPLEFT, ChatNotifications, TOPRIGHT, 20, -2)
    -- Button sshogrin
    button1:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InfoTooltip, control)
        SetTooltipText(InfoTooltip, "sshogrin")
    end)
    button1:SetHandler("OnMouseExit", function()
        ClearTooltip(InfoTooltip)
    end)
    button1:SetNormalTexture("SMCGuildHalls/imgs/sshogrinUp.dds")
    button1:SetPressedTexture("SMCGuildHalls/imgs/teleport.dds")
    button1:SetMouseOverTexture("SMCGuildHalls/imgs/sshogrinOver.dds")

    local button2 = WM:CreateControl("SMCGuildHalls2", ChatWindow, CT_BUTTON)
    button2:SetDimensions(30, 30)
    button2:SetAnchor(TOPLEFT, ChatNotifications, TOPRIGHT, 55, 0)
    -- Button barcabeagle
    button2:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InfoTooltip, control)
        SetTooltipText(InfoTooltip, "barcabeagle")
    end)
    button2:SetHandler("OnMouseExit", function()
        ClearTooltip(InfoTooltip)
    end)
    button2:SetNormalTexture("SMCGuildHalls/imgs/barcaUp.dds")
    button2:SetPressedTexture("SMCGuildHalls/imgs/teleport.dds")
    button2:SetMouseOverTexture("SMCGuildHalls/imgs/barcaOver.dds")

    button1:SetHandler("OnClicked", function()
        TeleportToAccountHouse("@sshogrin")
    end)

    button2:SetHandler("OnClicked", function()
        TeleportToAccountHouse("@barcabeagle")
    end)
end

EM:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, SMCGuildHalls_Initialize)
