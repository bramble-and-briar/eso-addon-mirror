-- Addon: ShowRepairCosts
-- Version: 1.0
-- Created by P A G O O K

ShowRepairCosts = {}

-- Fenster
local window = WINDOW_MANAGER:CreateTopLevelWindow("ShowRepairCostsWindow")
	ShowRepairCostsWindow:SetDimensions(230, 70)
	ShowRepairCostsWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 40, 30)
	ShowRepairCostsWindow:SetMouseEnabled(true)
	ShowRepairCostsWindow:SetMovable(true)
	
-- Label-Einstellungen
local Label = WINDOW_MANAGER:CreateControl("Label", ShowRepairCostsWindow, CT_LABEL)
	Label:SetAnchor(TOPLEFT, ShowRepairCostsWindow, TOPLEFT, 40, 30)
	Label:SetFont("ZoFontChat")
	Label:SetInheritAlpha(true)
	Label:SetMovable(false)
	Label:SetMouseEnabled(true)
	Label.isToggled = true
	Label:SetHidden(false)

-- Automatische Reparatur An/Aus-Funktion (rechte Maustaste)
function AutomaticRepairOnOff()
	Label.isToggled = not Label.isToggled
		if Label.isToggled then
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

Label:SetHandler("OnMouseDown", function(self, button)
	if button == MOUSE_BUTTON_INDEX_LEFT then
		ShowRepairCostsWindow:StartMoving()
	end
end)

Label:SetHandler("OnMouseUp", function(self, button)
	if button == MOUSE_BUTTON_INDEX_LEFT then
		return
	end

	if button == MOUSE_BUTTON_INDEX_RIGHT then
		AutomaticRepairOnOff()
	end
end)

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
end

-- Gold-Icon
local GoldIcon = "|t16:16:EsoUI/Art/Currency/Currency_Gold.dds|t"

-- Label
function Label_RepairAllCost()
		Label:SetText(string.format("|cffffffRepair costs: |cf82121") .. GetRepairAllCost(repairCost) .. string.format(" ") .. GoldIcon)

		if (GetRepairAllCost(repairCost) == 0) then
			Label:SetText(string.format(""))
	end
end

-- Label aus- oder einblenden
local function LabelEinAusblenden()
    Label:SetHidden(not Label:IsHidden())
end

SLASH_COMMANDS["/src"] = LabelEinAusblenden

function ShowRepairCosts.OnAddOnLoaded(event, addonName)
  if addonName == ShowRepairCosts.name then
  end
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
local window = WINDOW_MANAGER:CreateTopLevelWindow("window_ausruestung", GuiRoot, CT_BACKDROP)
	window_ausruestung:SetDimensions(170, 0)

-- Label (Ausrüstung)
local window_ausruestung_label = WINDOW_MANAGER:CreateControl("Label2", window_ausruestung, CT_LABEL)
window_ausruestung_label:SetAnchor(TOPLEFT, window_ausruestung, TOPLEFT, 0, 0)
window_ausruestung_label:SetFont("ZoFontGame")

Label:SetMouseEnabled(true)

-- Maus fährt über das Label
Label:SetHandler("OnMouseEnter", function(control)
    window_ausruestung_label:SetText(BeschaedigteGegenstaende())
    window_ausruestung:ClearAnchors()
    window_ausruestung:SetAnchor(TOP, control, BOTTOM, 0, 4)
    window_ausruestung:SetDrawTier(DT_HIGH)
    window_ausruestung:SetDrawLayer(DL_OVERLAY)
    window_ausruestung:SetHidden(false)
end)

-- Maus verlässt das Label
Label:SetHandler("OnMouseExit", function()
    window_ausruestung:SetHidden(true)
end)

EVENT_MANAGER:RegisterForEvent("ShowRepairCosts", EVENT_ADD_ON_LOADED, ShowRepairCosts.OnAddOnLoaded)
EVENT_MANAGER:RegisterForEvent("ShowRepairCosts", EVENT_PLAYER_ACTIVATED, PlayerEinloggen)