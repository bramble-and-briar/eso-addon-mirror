SMCGuildHalls = SMCGuildHalls or {}

local ADDON_NAME = "SMCGuildHalls"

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
    if string.lower(targetAccount) == string.lower(GetDisplayName()) then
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

function SMCGuildHalls_Initialize(eventCode, addOnName)
    if addOnName ~= ADDON_NAME then return end

    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    local button1 = WINDOW_MANAGER:CreateControl("SMCGuildHalls1", ZO_ChatWindow, CT_BUTTON)
    button1:SetDimensions(32, 32)
    button1:SetAnchor(TOPLEFT, ZO_ChatWindowNotifications, TOPRIGHT, 20, -2)
    -- Button sshogrin
    button1:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control)
        SetTooltipText(InformationTooltip, "sshogrin")
    end)
    button1:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)
    button1:SetNormalTexture("SMCGuildHalls/imgs/sshogrinUp.dds")
    button1:SetPressedTexture("SMCGuildHalls/imgs/teleport.dds")
    button1:SetMouseOverTexture("SMCGuildHalls/imgs/sshogrinOver.dds")

    local button2 = WINDOW_MANAGER:CreateControl("SMCGuildHalls2", ZO_ChatWindow, CT_BUTTON)
    button2:SetDimensions(30, 30)
    button2:SetAnchor(TOPLEFT, ZO_ChatWindowNotifications, TOPRIGHT, 55, 0)
    -- Button barcabeagle
    button2:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control)
        SetTooltipText(InformationTooltip, "barcabeagle")
    end)
    button2:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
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

EVENT_MANAGER:RegisterForEvent("SMCGuildHallsLoaded", EVENT_ADD_ON_LOADED, SMCGuildHalls_Initialize)
