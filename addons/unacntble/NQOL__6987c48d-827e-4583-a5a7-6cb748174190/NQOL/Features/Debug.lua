NQOL = NQOL or {}
NQOL.Features = NQOL.Features or {}

local Debug = {}

local FEATURE_NAME = "Debug"
local MEMORY_HUD_UPDATE_NAMESPACE = "NQOL_DebugMemoryHud"
local MEMORY_HUD_UPDATE_INTERVAL_MS = 1000
local MEMORY_HUD_WIDTH = 700
local MEMORY_HUD_HEIGHT = 72
local MEMORY_HUD_FONT_SIZE = 48
local MEMORY_HUD_DRAW_LEVEL = 200
local MEMORY_HUD_DEFAULT_INSET = 24
local MEMORY_HUD_BOTTOM_OFFSET = 72
local MEMORY_HUD_FONT = "EsoUI/Common/Fonts/FTN87.slug"
local memoryHud
local initialized = false
local memoryHudUpdateRegistered = false
local memoryHudDisplayInitialized = false
local memoryHudUsedTenths
local memoryHudCapacity

local function IsDebugMode()
    return NQOL.IsDevMode and NQOL.IsDevMode() == true
end

local function GetMemoryDisplayValues()
    if type(GetTotalUserAddOnMemoryPoolUsageMB) ~= "function" then
        return nil, nil
    end

    local usedMemory = GetTotalUserAddOnMemoryPoolUsageMB() or 0
    local usedTenths = math.floor(usedMemory * 10 + 0.5)
    if type(GetTotalUserAddOnMemoryPoolCapacityMB) ~= "function" then
        return usedTenths, nil
    end

    local capacity = GetTotalUserAddOnMemoryPoolCapacityMB() or 0
    return usedTenths, math.floor(capacity + 0.5)
end

local function RefreshMemoryHud()
    if not memoryHud then
        return
    end

    if not IsDebugMode() then
        memoryHud:SetHidden(true)
        if EVENT_MANAGER then
            EVENT_MANAGER:UnregisterForUpdate(MEMORY_HUD_UPDATE_NAMESPACE)
        end
        memoryHudUpdateRegistered = false
        return
    end

    local usedTenths, capacity = GetMemoryDisplayValues()
    if memoryHudDisplayInitialized and memoryHudUsedTenths == usedTenths and memoryHudCapacity == capacity then
        return
    end

    memoryHudDisplayInitialized = true
    memoryHudUsedTenths = usedTenths
    memoryHudCapacity = capacity

    if usedTenths == nil then
        memoryHud.label:SetText("MEMORY unavailable")
    elseif capacity == nil then
        memoryHud.label:SetText(string.format("MEMORY %.1f MB", usedTenths * 0.1))
    else
        memoryHud.label:SetText(string.format("MEMORY %.1f/%d MB", usedTenths * 0.1, capacity))
    end
    memoryHud:SetHidden(false)
end

local function CreateMemoryHud()
    if memoryHud or not WINDOW_MANAGER or not GuiRoot then
        return
    end

    memoryHud = WINDOW_MANAGER:CreateTopLevelWindow("NQOLDebugMemoryHud")
    memoryHud:SetDimensions(MEMORY_HUD_WIDTH, MEMORY_HUD_HEIGHT)

    local insetX = tonumber(ZO_GAMEPAD_SAFE_ZONE_INSET_X) or MEMORY_HUD_DEFAULT_INSET
    local insetY = tonumber(ZO_GAMEPAD_SAFE_ZONE_INSET_Y) or MEMORY_HUD_DEFAULT_INSET
    memoryHud:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, -insetX, -(insetY + MEMORY_HUD_BOTTOM_OFFSET))

    if memoryHud.SetDrawTier and DT_HIGH then
        memoryHud:SetDrawTier(DT_HIGH)
    end
    if memoryHud.SetDrawLayer and DL_OVERLAY then
        memoryHud:SetDrawLayer(DL_OVERLAY)
    end
    memoryHud:SetDrawLevel(MEMORY_HUD_DRAW_LEVEL)

    local label = WINDOW_MANAGER:CreateControl(nil, memoryHud, CT_LABEL)
    label:SetAnchorFill(memoryHud)
    label:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetFont(NQOL.Util.CreateFontString(MEMORY_HUD_FONT, MEMORY_HUD_FONT_SIZE, "ZoFontGamepad42"))
    label:SetColor(1.00, 0.42, 0.30, 1)
    if label.SetDrawTier and DT_HIGH then
        label:SetDrawTier(DT_HIGH)
    end
    if label.SetDrawLayer and DL_OVERLAY then
        label:SetDrawLayer(DL_OVERLAY)
    end
    label:SetDrawLevel(MEMORY_HUD_DRAW_LEVEL + 1)
    memoryHud.label = label
end

local function GetItemLinkFromItemId(itemId)
    return string.format("|H1:item:%d:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", itemId)
end

local ANNOTATION_TEST_ITEMS = {
    45913,
    132187,
    51688,
    215055,
    212199,
    97332,
    97338,
    97218,
}
local ANNOTATION_TEST_ICON_TEXTURE = "EsoUI/Art/Inventory/inventory_sell_forbidden_icon.dds"

local function GetAnnotationTestItems()
    local testItems = {}
    for index, itemId in ipairs(ANNOTATION_TEST_ITEMS) do
        testItems[index] = GetItemLinkFromItemId(itemId)
    end
    return testItems
end

local function GetAnnotationTestIcon()
    local chatFontSize = GetChatFontSize and tonumber(GetChatFontSize()) or 22
    local iconSize = math.max(1, math.floor((chatFontSize * 32 / 22) + 0.5))
    return string.format("|t%d:%d:%s|t", iconSize, iconSize, ANNOTATION_TEST_ICON_TEXTURE)
end

local function EmulateIncomingPlayerChatMessage(message)
    if not CHAT_ROUTER
        or not CHAT_ROUTER.FormatAndAddChatMessage
        or not EVENT_CHAT_MESSAGE_CHANNEL
        or not CHAT_CHANNEL_SAY
    then
        return false
    end

    local fromName = "NQOL Debugger"
    local fromDisplayName = "@NQOLDebug"

    CHAT_ROUTER:FormatAndAddChatMessage(
        EVENT_CHAT_MESSAGE_CHANNEL,
        CHAT_CHANNEL_SAY,
        fromName,
        message,
        false,
        fromDisplayName
    )
    return true
end

function Debug.Initialize()
    if initialized or not IsDebugMode() then
        return
    end

    initialized = true
    CreateMemoryHud()
    memoryHudDisplayInitialized = false
    RefreshMemoryHud()

    if EVENT_MANAGER and memoryHud and not memoryHudUpdateRegistered then
        EVENT_MANAGER:RegisterForUpdate(MEMORY_HUD_UPDATE_NAMESPACE, MEMORY_HUD_UPDATE_INTERVAL_MS, RefreshMemoryHud)
        memoryHudUpdateRegistered = true
    end
end

function Debug.PrintAnnotationTestItemLinks()
    local testItems = GetAnnotationTestItems()
    local numTestItems = #testItems
    local testIcon = GetAnnotationTestIcon()

    for index, itemLink in ipairs(testItems) do
        local message = "Annotation test " .. tostring(index) .. "/" .. tostring(numTestItems) .. ": " .. itemLink .. " " .. testIcon

        if not EmulateIncomingPlayerChatMessage(message) then
            NQOL.Chat.Message("The player chat formatter is not available.", FEATURE_NAME)
            return
        end
    end
end

function Debug.GenerateBenignLuaError()
    error("NQOL benign test Lua error. This error is intentional and safe to dismiss.")
end

function Debug.GetPrintAnnotationTestItemLinksLabel()
    return "Print annotation test item links"
end

function Debug.GetPrintAnnotationTestItemLinksTooltip()
    return "Emulates separate Say messages containing recipes, plans, motifs, collectibles, weapons, armor, and jewelry, with the missing-item icon beside each link."
end

function Debug.GetGenerateBenignLuaErrorLabel()
    return "Generate benign Lua error"
end

function Debug.GetGenerateBenignLuaErrorTooltip()
    return "Raises an intentional Lua error for testing the Errors dismissal setting."
end

NQOL.Features.Debug = Debug
