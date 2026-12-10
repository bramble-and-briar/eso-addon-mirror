local ADDON_NAME = "SetNameInInventoryTwoLine"
local LEFT_OFFSET = 110
local ROW_TEXT_WIDTH = 300

local function CreateSetLabel()
    local label = WINDOW_MANAGER:CreateControl(nil, GuiRoot, CT_LABEL)
    label:SetFont("ZoFontGameSmall")
    label:SetColor(0.68, 0.68, 0.68, 1)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetDimensions(ROW_TEXT_WIDTH, 18)
    label:SetHidden(true)
    return label
end

local function ResetSetLabel(label)
    label:SetHidden(true)
    label:SetText("")
    label:ClearAnchors()
    label:SetParent(GuiRoot)
end

local setLabelPool = ZO_ObjectPool:New(CreateSetLabel, ResetSetLabel)

local function ReleaseSetLabel(rowControl)
    local key = rowControl.sniSetLabelKey
    if key then
        setLabelPool:ReleaseObject(key)
        rowControl.sniSetLabelKey = nil
    end
end

local function UpdateInventoryRow(rowControl, slot)
    ReleaseSetLabel(rowControl)

    if not slot or not slot.name or not slot.bagId or not slot.slotIndex then
        return
    end

    local itemLink = slot.itemLink
    if not itemLink or itemLink == "" then
        itemLink = GetItemLink(slot.bagId, slot.slotIndex)
    end
    if not itemLink or itemLink == "" then
        return
    end

    local hasSet, setName = GetItemLinkSetInfo(itemLink, false)
    if not hasSet or not setName or setName == "" then
        return
    end

    local nameControl = rowControl:GetNamedChild("Name")
    nameControl:SetMaxLineCount(1)
    nameControl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    nameControl:ClearAnchors()
    nameControl:SetAnchor(TOPLEFT, rowControl, TOPLEFT, LEFT_OFFSET, 4)
    nameControl:SetDimensions(ROW_TEXT_WIDTH, 22)
    nameControl:SetText(slot.name)

    local label, key = setLabelPool:AcquireObject()
    rowControl.sniSetLabelKey = key
    label:SetParent(rowControl)
    label:ClearAnchors()
    label:SetAnchor(TOPLEFT, rowControl, TOPLEFT, LEFT_OFFSET, 28)
    label:SetText(setName)
    label:SetHidden(false)
end

local function UpdateCraftingInventoryRow(rowControl)
    if rowControl.owner and rowControl.owner.list and rowControl.dataEntry and rowControl.dataEntry.data then
        UpdateInventoryRow(rowControl, rowControl.dataEntry.data)
    end
end

local function OnAddonLoaded(_, addonName)
    if addonName == ADDON_NAME then
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

        local listView = PLAYER_INVENTORY.inventories[INVENTORY_BACKPACK].listView
        SecurePostHook(ZO_ScrollList_GetDataTypeTable(listView, 1), "setupCallback", UpdateInventoryRow)
        SecurePostHook("ZO_PlayerInventorySlot_SetupSlot", UpdateCraftingInventoryRow)
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
