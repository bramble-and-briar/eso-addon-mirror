-- Addon: ShowRepairCosts
-- Version: 1.0
-- Created by P A G O O K

local ShowRepairCosts = {}

-- Gold-Icon
local GoldIcon = "|t16:16:EsoUI/Art/Currency/Currency_Gold.dds|t"

local default = {left=40, top=30}

-- Fenster
local window = WINDOW_MANAGER:CreateTopLevelWindow("ShowRepairCostsWindow")
	ShowRepairCostsWindow:SetDimensions(230, 70)
	ShowRepairCostsWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 40, 30)
	ShowRepairCostsWindow:SetMouseEnabled(true)
	ShowRepairCostsWindow:SetMovable(true)
	ShowRepairCostsWindow:SetHandler("OnMoveStop", function(self)
    default.left, default.top = self:GetLeft(), self:GetTop()
end)
	
-- Label-Einstellungen
local RepairCostsLabel = WINDOW_MANAGER:CreateControl("RepairCostsLabel", ShowRepairCostsWindow, CT_LABEL)
	RepairCostsLabel:SetAnchor(TOPLEFT, ShowRepairCostsWindow, TOPLEFT, 40, 30)
	RepairCostsLabel:SetText("")
	RepairCostsLabel:SetFont("ZoFontChat")
	RepairCostsLabel:SetInheritAlpha(true)
	RepairCostsLabel:SetMovable(false)
	RepairCostsLabel:SetMouseEnabled(true)
	RepairCostsLabel.isToggled = true
	RepairCostsLabel:SetHidden(false)

-- Automatische Reparatur An/Aus-Funktion (rechte Maustaste)
local function AutomaticRepairOnOff()
	RepairCostsLabel.isToggled = not RepairCostsLabel.isToggled
		if RepairCostsLabel.isToggled then
			d("Automatic repair: |c2dc50eENABLED")
				local function OnOpenStore()
					RepairAll()
			end
		EVENT_MANAGER:RegisterForEvent("ShowRepairCosts", EVENT_OPEN_STORE, OnOpenStore)

    else
        d("Automatic repair: |cf82121DISABLED")
		EVENT_MANAGER:UnregisterForEvent("ShowRepairCosts", EVENT_OPEN_STORE, OnOpenStore)
    end
end

RepairCostsLabel:SetHandler("OnMouseDown", function(self, button)
	if button == MOUSE_BUTTON_INDEX_LEFT then
		ShowRepairCostsWindow:StartMoving()
	end
end)

RepairCostsLabel:SetHandler("OnMouseUp", function(self, button)

	if button == MOUSE_BUTTON_INDEX_RIGHT then
		AutomaticRepairOnOff()
	end
end)

-- Label
local function Label_RepairAllCost()
    local reparaturkosten = GetRepairAllCost()
    if reparaturkosten <= 0 then
        RepairCostsLabel:SetText("")
        RepairCostsLabel:SetHidden(true)
        return
    end
    RepairCostsLabel:SetHidden(false)
    RepairCostsLabel:SetText(string.format("|cffffffRepair costs: |r|cf82121%d|r %s", reparaturkosten, GoldIcon))
end

-- Spieler loggt sich ins Spiel ein
local function PlayerEinloggen()
    local bagId = BAG_BACKPACK
    local totalRepairKits = 0
    local bagSize = GetBagSize(bagId)

    for slotIndex = 0, bagSize - 1 do
        if IsItemRepairKit(bagId, slotIndex) then
            local _, RepairKitsAnzahl = GetItemInfo(bagId, slotIndex)
            totalRepairKits = totalRepairKits + RepairKitsAnzahl
        end
    end
			d("Automatic repair: |c2dc50eENABLED")
			local function OnOpenStore()
					RepairAll()
			end
			if totalRepairKits == 0 then
			df("Repair Kits|r: |cFFFFFF%d |r", totalRepairKits)

		else 
			df("Repair Kits|r: |cFFFFFF%d |r", totalRepairKits)
		end
		EVENT_MANAGER:RegisterForEvent("ShowRepairCosts", EVENT_OPEN_STORE, OnOpenStore)
		EVENT_MANAGER:UnregisterForEvent("ShowRepairCosts", EVENT_PLAYER_ACTIVATED, PlayerEinloggen)
		Label_RepairAllCost()
end


-- Beschädigte Rüstung anzeigen
local function BeschaedigteGegenstaende()
    local lines = {}
		for slotId = EQUIP_SLOT_MIN_VALUE, EQUIP_SLOT_MAX_VALUE do
		if slotId ~= EQUIP_SLOT_NECK and slotId ~= EQUIP_SLOT_RING1 and slotId ~= EQUIP_SLOT_RING2 and slotId ~= EQUIP_SLOT_MAIN_HAND and slotId ~= EQUIP_SLOT_OFF_HAND and slotId ~= EQUIP_SLOT_BACKUP_MAIN and slotId ~= EQUIP_SLOT_BACKUP_OFF then
			local haltbarkeit = GetItemCondition(BAG_WORN, slotId)
			local itemName = GetItemName(BAG_WORN, slotId)
				if itemName and itemName ~= "" then
					-- Rot (Haltbarkeit < 40%)
					if haltbarkeit < 41 then
						table.insert(lines, string.format("%s: |cf82121%d|cFFFFFF %%|r", zo_strformat(SI_TOOLTIP_ITEM_NAME, itemName), haltbarkeit))
					-- Orange (Haltbarkeit < 75%)
					elseif haltbarkeit < 76 then
						table.insert(lines, string.format("%s: |cFFA500%d|cFFFFFF %%|r", zo_strformat(SI_TOOLTIP_ITEM_NAME, itemName), haltbarkeit))
				-- Grün (Haltbarkeit < 100%)
				else table.insert(lines, string.format("%s: |c2dc50e%d|cFFFFFF %%|r", zo_strformat(SI_TOOLTIP_ITEM_NAME, itemName), haltbarkeit))
			end
		end
	end
end
    return table.concat(lines, "\n")
end

-- Fenster (Ausrüstung)
local window = WINDOW_MANAGER:CreateTopLevelWindow("ShowRepairCosts_WindowAusruestung", GuiRoot, CT_BACKDROP)
	ShowRepairCosts_WindowAusruestung:SetDimensions(170, 0)

-- Label (Ausrüstung)
local window_ausruestung_label = WINDOW_MANAGER:CreateControl("window_ausruestung_label", ShowRepairCosts_WindowAusruestung, CT_LABEL)
window_ausruestung_label:SetAnchor(TOPLEFT, ShowRepairCosts_WindowAusruestung, TOPLEFT, 0, 0)
window_ausruestung_label:SetFont("ZoFontGame")

RepairCostsLabel:SetMouseEnabled(true)

-- Maus fährt über das Label
RepairCostsLabel:SetHandler("OnMouseEnter", function(control)
    window_ausruestung_label:SetText(BeschaedigteGegenstaende())
    ShowRepairCosts_WindowAusruestung:ClearAnchors()
    ShowRepairCosts_WindowAusruestung:SetAnchor(TOP, control, BOTTOM, 0, 4)
    ShowRepairCosts_WindowAusruestung:SetDrawTier(DT_HIGH)
    ShowRepairCosts_WindowAusruestung:SetDrawLayer(DL_OVERLAY)
    ShowRepairCosts_WindowAusruestung:SetHidden(false)
end)

-- Maus verlässt das Label
RepairCostsLabel:SetHandler("OnMouseExit", function()
    ShowRepairCosts_WindowAusruestung:SetHidden(true)
end)

EVENT_MANAGER:RegisterForEvent("ShowRepairCosts", EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= "ShowRepairCosts" then return end
	EVENT_MANAGER:UnregisterForEvent("ShowRepairCosts", EVENT_ADD_ON_LOADED)
    default = ZO_SavedVars:NewAccountWide("ShowRepairCosts_SavedVariables", 1, nil, { left = 40, top = 30 })
    ShowRepairCostsWindow:ClearAnchors()
    ShowRepairCostsWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, default.left, default.top)
 
   EVENT_MANAGER:RegisterForEvent("ShowRepairCosts", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, Label_RepairAllCost)
   EVENT_MANAGER:AddFilterForEvent("ShowRepairCosts", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
   EVENT_MANAGER:RegisterForEvent("ShowRepairCosts", EVENT_INVENTORY_FULL_UPDATE, Label_RepairAllCost)
   EVENT_MANAGER:RegisterForEvent("ShowRepairCosts", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
       if not inCombat then Label_RepairAllCost() end
   end)
   EVENT_MANAGER:RegisterForEvent("ShowRepairCosts", EVENT_PLAYER_ACTIVATED, PlayerEinloggen)
 
end)