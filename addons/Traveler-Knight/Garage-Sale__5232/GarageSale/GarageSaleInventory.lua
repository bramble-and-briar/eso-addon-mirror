-- Garage Sale inventory integration
--   * A "Garage Sale" button on the inventory screen that opens the
--     marked-items window.
--   * A small gold "$" on every backpack row whose item is marked
--     (grey while the item is paused).
--   * The window closes when you leave the inventory screen.
--
-- Everything here hooks ESO's own inventory UI, so it's the most likely part
-- of the addon to break when ESO updates. Each piece is guarded: a failure is
-- reported at login and only disables that piece.

GarageSale = GarageSale or {}
local GS = GarageSale
GS.Inventory = GS.Inventory or {}
local Inv = GS.Inventory

-------------------------------------------------------------------------------
-- Layout (tweak to taste)
-------------------------------------------------------------------------------
local BUTTON_W, BUTTON_H = 130, 28
-- The button's position is saved and can be changed in game with
-- /garagesale invbutton <x> <y> (offset from the inventory's bottom right).

local MARK_TEXT = "$"
local MARK_OFFSET_X, MARK_OFFSET_Y = 4, 0           -- from the row's top left
local MARK_COLOR = { 1.0, 0.84, 0.0, 1.0 }          -- gold
local MARK_COLOR_PAUSED = { 0.6, 0.6, 0.6, 1.0 }    -- grey

-------------------------------------------------------------------------------
-- Open-window button
-------------------------------------------------------------------------------
function Inv.ApplyButtonAnchor()
    local button = Inv.button
    if not button then return end
    button:ClearAnchors()
    button:SetAnchor(BOTTOMRIGHT, ZO_PlayerInventory, BOTTOMRIGHT,
        GS.sv.invButtonX or -150, GS.sv.invButtonY or 35)
end

local function CreateButton()
    local parent = ZO_PlayerInventory
    if not parent then error("ZO_PlayerInventory not found") end

    local button = WINDOW_MANAGER:CreateControlFromVirtual("GarageSaleInventoryButton", parent, "ZO_DefaultButton")
    button:SetDimensions(BUTTON_W, BUTTON_H)
    button:SetText("Garage Sale")
    button:SetHandler("OnClicked", function()
        if GS.UI and GS.UI.Toggle then GS.UI.Toggle() end
    end)
    Inv.button = button
    Inv.ApplyButtonAnchor()
end

-------------------------------------------------------------------------------
-- Row markers
-------------------------------------------------------------------------------
local reportedMarkerError = false

local function UpdateRowMarker(row, slot)
    local ok, err = pcall(function()
        local marker = row.garageSaleMarker
        if not marker then
            marker = WINDOW_MANAGER:CreateControl(row:GetName() .. "GarageSaleMark", row, CT_LABEL)
            marker:SetFont("ZoFontGameBold")
            marker:SetText(MARK_TEXT)
            marker:SetAnchor(TOPLEFT, row, TOPLEFT, MARK_OFFSET_X, MARK_OFFSET_Y)
            if DL_OVERLAY and marker.SetDrawLayer then marker:SetDrawLayer(DL_OVERLAY) end
            row.garageSaleMarker = marker
        end

        -- Which item is this row showing?
        local bag, index
        if type(slot) == "table" then
            bag, index = slot.bagId, slot.slotIndex
        end
        if bag == nil and ZO_Inventory_GetBagAndIndex then
            bag, index = ZO_Inventory_GetBagAndIndex(row)
        end

        local rule = nil
        if bag == BAG_BACKPACK and index ~= nil then
            rule = GS.GetRule(bag, index)
        end

        if rule then
            local c = (rule.enabled == false) and MARK_COLOR_PAUSED or MARK_COLOR
            marker:SetColor(c[1], c[2], c[3], c[4])
            marker:SetHidden(false)
        else
            marker:SetHidden(true)
        end
    end)
    if not ok and not reportedMarkerError then
        reportedMarkerError = true
        GS.Log("error", "inventory marker error (reported once): %s", tostring(err))
    end
end

local function HookBackpack()
    local inventory = PLAYER_INVENTORY and PLAYER_INVENTORY.inventories
        and PLAYER_INVENTORY.inventories[INVENTORY_BACKPACK]
    local listView = inventory and inventory.listView
    if not listView or not listView.dataTypes then
        error("backpack list not found")
    end

    local hooked = 0
    for _, dataType in pairs(listView.dataTypes) do
        local original = dataType.setupCallback
        if original and not dataType.garageSaleHooked then
            dataType.setupCallback = function(row, data, ...)
                original(row, data, ...)
                UpdateRowMarker(row, data)
            end
            dataType.garageSaleHooked = true
            hooked = hooked + 1
        end
    end
    if hooked == 0 then error("no backpack row types to hook") end

    -- Redraw the rows that are already on screen.
    if ZO_ScrollList_RefreshVisible then
        pcall(ZO_ScrollList_RefreshVisible, listView)
    end
end

-- Redraw markers (call after marks change).
function GS.RefreshInventoryMarkers()
    local ok, inventory = pcall(function()
        return PLAYER_INVENTORY.inventories[INVENTORY_BACKPACK]
    end)
    if ok and inventory and inventory.listView and ZO_ScrollList_RefreshVisible then
        pcall(ZO_ScrollList_RefreshVisible, inventory.listView)
    end
end

-------------------------------------------------------------------------------
-- Close the window when the inventory screen closes
-------------------------------------------------------------------------------
local function HookInventoryScene()
    local scene = SCENE_MANAGER and SCENE_MANAGER:GetScene("inventory")
    if not scene then error("inventory scene not found") end
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_HIDDEN and GS.UI and GS.UI.Hide then
            GS.UI.Hide()
        end
    end)
end

-------------------------------------------------------------------------------
-- Init (called from GarageSale.lua once saved variables are ready).
-- Returns a list of problem descriptions (empty if everything worked).
-------------------------------------------------------------------------------
function Inv.Init()
    local problems = {}
    local function try(label, fn)
        local ok, err = pcall(fn)
        if not ok then
            table.insert(problems, label .. " failed: " .. tostring(err))
        end
    end
    try("inventory button", CreateButton)
    try("inventory row markers", HookBackpack)
    try("inventory scene hook", HookInventoryScene)
    return problems
end
