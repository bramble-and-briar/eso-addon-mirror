local ADDON_NAME = "SetNameInInventoryTwoLine"
local LEFT_OFFSET = 110
local ROW_TEXT_WIDTH = 300

local function GetOrCreateSetLabel(rowControl)
    if rowControl.sniTwoLineSetLabel then
        return rowControl.sniTwoLineSetLabel
    end

    local label = WINDOW_MANAGER:CreateControl(nil, rowControl, CT_LABEL)
    rowControl.sniTwoLineSetLabel = label
    label:SetFont("ZoFontGameSmall")
    label:SetColor(0.68, 0.68, 0.68, 1)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetDimensions(ROW_TEXT_WIDTH, 18)
    label:SetAnchor(TOPLEFT, rowControl, TOPLEFT, LEFT_OFFSET, 28)
    return label
end

local function RestoreNormalName(rowControl, nameControl)
    nameControl:SetFont("ZoFontGameShadow")
    nameControl:SetMaxLineCount(2)
    nameControl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    nameControl:ClearAnchors()
    nameControl:SetAnchor(LEFT, rowControl, LEFT, LEFT_OFFSET, 0)
    nameControl:SetDimensions(270, 44)

    if rowControl.sniTwoLineSetLabel then
        rowControl.sniTwoLineSetLabel:SetHidden(true)
    end
end

local function UpdateInventoryRow(rowControl)
    if not rowControl or not rowControl.dataEntry then
        return
    end

    local slot = rowControl.dataEntry.data
    if not slot or not slot.name or not slot.bagId or not slot.slotIndex then
        return
    end

    local nameControl = rowControl:GetNamedChild("Name")
    if not nameControl then
        return
    end

    local itemLink = slot.itemLink
    if not itemLink or itemLink == "" then
        itemLink = GetItemLink(slot.bagId, slot.slotIndex)
    end

    local hasSet, setName = false, nil
    if itemLink and itemLink ~= "" then
        hasSet, setName = GetItemLinkSetInfo(itemLink, false)
    end

    if hasSet and setName and setName ~= "" then
        nameControl:SetFont("ZoFontGameShadow")
        nameControl:SetMaxLineCount(1)
        nameControl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        nameControl:ClearAnchors()
        nameControl:SetAnchor(TOPLEFT, rowControl, TOPLEFT, LEFT_OFFSET, 4)
        nameControl:SetDimensions(ROW_TEXT_WIDTH, 22)
        nameControl:SetText(slot.name)

        local setLabel = GetOrCreateSetLabel(rowControl)
        setLabel:SetText(setName)
        setLabel:SetHidden(false)
    else
        RestoreNormalName(rowControl, nameControl)
        nameControl:SetText(slot.name)
    end
end

local function OnAddonLoaded(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end

    if SecurePostHook then
        SecurePostHook("ZO_PlayerInventorySlot_SetupSlot", UpdateInventoryRow)
    end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
