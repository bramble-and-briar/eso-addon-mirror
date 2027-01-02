RidinDirty = {
	name = "RidinDirty",
	author = "@sinnereso",
	version = "2027.01.01",
	svName = "RidinDirtyVars",
	svVersion = 1,
}
local ALPHA_LIST = {
	["@sinnereso"] = true,
	["@MisBHaven"] = true,
}
-- Constants --
local RD = RidinDirty
local ADDON_NAME = RidinDirty.name
local LAM2 = LibAddonMenu2
local LCM = LibCustomMenu
local TTC = TamrielTradeCentre
local LCK = LibCharacterKnowledge
local BASE_DELAY = 500
local RD_LOGO = "|c6666FF[RD]|r "
local USER_NAME = GetUnitDisplayName("player")
local GOLD_ICON = " |t18:18:/esoui/art/currency/currency_gold.dds|t"
local AP_ICON = " |t18:18:/esoui/art/currency/alliancepoints.dds|t"
local TELVAR_ICON = " |t18:18:/esoui/art/currency/currency_telvar.dds|t"
local VOUCHER_ICON = " |t18:18:/esoui/art/currency/currency_writvoucher.dds|t"
local VETERANCY_ICON = " |t18:18:/esoui/art/notifications/notificationicon_veterancyrankrewards.dds|t"
-- Colors --
--CREAM_DEF:UnpackRGBA() text = --CREAM_DEF:Colorize("hello")
local CTRLPNL_DEF = ZO_ColorDef:New(0.6,0.6,0,1)
local CTRLPNL_HEX = "|c" .. CTRLPNL_DEF:ToHex()
local WHITE_DEF = ZO_ColorDef:New(1,1,1,1)
--local WHITE_HEX = "|c" .. WHITE_DEF:ToHex()
local CREAM_DEF = ZO_ColorDef:New(1,1,0.9,1)
local CREAM_HEX = "|c" .. CREAM_DEF:ToHex()
local LTGREY_DEF = ZO_ColorDef:New(0.75,0.75,0.75,1)
local LTGREY_HEX = "|c" .. LTGREY_DEF:ToHex()
local DKGREY_DEF = ZO_ColorDef:New(0.4,0.4,0.4,1)
local DKGREY_HEX = "|c" .. DKGREY_DEF:ToHex()
local RED_DEF = ZO_ColorDef:New(1,0,0,1)
local RED_HEX = "|c" .. RED_DEF:ToHex()
local LTRED_DEF = ZO_ColorDef:New(1,0.5,0.5,1)
local LTRED_HEX = "|c" .. LTRED_DEF:ToHex()
local DKRED_DEF = ZO_ColorDef:New(0.5,0,0,1)
--local DKRED_HEX = "|c" .. DKRED_DEF:ToHex()
local YELLOW_DEF = ZO_ColorDef:New(1,1,0,1)
--local YELLOW_HEX = "|c" .. YELLOW_DEF:ToHex()
local GREEN_DEF = ZO_ColorDef:New(0,1,0,1)
local GREEN_HEX = "|c" .. GREEN_DEF:ToHex()
local LTGREEN_DEF = ZO_ColorDef:New(0.4,0.8,0.4,1)
local LTGREEN_HEX = "|c" .. LTGREEN_DEF:ToHex()
local ORANG_DEF = ZO_ColorDef:New(1,0.4,0,1)
local ORANG_HEX = "|c" .. ORANG_DEF:ToHex()
local LTBROWN_DEF = ZO_ColorDef:New(0.8,0.5,0.2,1)
local LTBROWN_HEX = "|c" .. LTBROWN_DEF:ToHex()
local AP_DEF = ZO_ColorDef:New(0.18,0.72,0.18,1)
local AP_HEX = "|c" .. AP_DEF:ToHex()
local TELV_DEF = ZO_ColorDef:New(0.32,0.64,0.9,1)
local TELV_HEX = "|c" .. TELV_DEF:ToHex()
-- Variables --
local IN_PVP_ZONE = false
local CHAT_HOOK = false
local TRADER_HOOK = false
local AVP_PROCESSING = false
local TICK_REASON = nil
local REASON_INFO = nil
-- Special Bouncy Controls & Functions --
local Travel, HousingWindow, JunkMemoryWindow, WithdrawTake, ArmoryUnlock, RDTradeableItems, CUS_WTD_SLT
local BANK_BAGS, HOUSE_BAGS, DEPO_CACHE, TRAVEL_TAB, SKP_DLG_TAB, TRD_LNK_TAB, CRAFT_TAB = { BAG_BANK, BAG_SUBSCRIBER_BANK }, {}, {}, {}, {}, {}, {}, {}
local DPS_STATS = { damageDone = 0, startTime = nil, endTime = nil }
local AVP_DATA = { apGain = 0, telvDiff = 0, vetGain = 0 }
local TELEPORT_FILTER = {
    ["reach"] = "the reach",
	--Blackwood & Blackwood Borderlands issue,
}
--|H1:item:190013:1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h
local LOOT_TABLE = {
	[56862] = true,--fortified nirncrux
	[56863] = true,--potent nirncrux
	[68342] = true,--hakeijo
	[114895] = true,--heartwood
	[114892] = true,--mundane rune
	[114894] = true,--decorative wax
	[139411] = true,--aurbic amber
	[139409] = true,--dawn prism
	[139412] = true,--gilding wax
	[139414] = true,--slaughterstone
	[166045] = true,--indeko
	------
	-- [114889] = true,--regulas
	-- [114890] = true,--bast
	-- [114891] = true,--clean pelt
	-- [114893] = true,--alchemical resin
	-- [135161] = true,--ochre
	-- [204881] = true,--luminous ink
	------
	[29533] = true,--ald forward camp
	[29534] = true,--pact forward camp
	[29535] = true,--dag forward camp
	[64515] = true,--ald cold fire balista
	[64516] = true,--pact cold fire balista
	[64517] = true,--dag cold fire balista
	[64512] = true,--ald cold fire treb
	[64513] = true,--pact cold fire treb
	[64514] = true,--dag cold fire treb
	[64520] = true,--ald cold stone treb
	[64519] = true,--pact cold stone treb
	[64518] = true,--dag cold stone treb
	[141731] = true,--keep recall stone
	------
	[43757] = true,--Wet Gunny Sac
	[78003] = true,--Large Laundered Shipment
	[79677] = true,--Assassin's Potion Kit
	[178470] = true,--Hidden Treasure Bag
	[197790] = true,--Research Portfolio
	[188144] = true,--Fallen Knight's Pack
	[187747] = true,--Hidden Wallet
	[135005] = true,--Prisoner's Ragged Style Box
	[126012] = true,--Waterlogged Strong Box
	[197853] = true,--Abyss-Drenched Folio Volume
	[217654] = true,--Algae-Laden Sunport Pack
	[224302] = true,--Wondrous Nowhere Keys
	[227312] = true,--Sack of Pirate Gold
	------
	-- [187909] = true,--Tribute Roister Purse
	-- [134583] = true,--Trans Geode 1
	-- [171531] = true,--Trans Geode 3
	-- [134622] = true,--Uncracked Trans Geode 1-3
}
---------------------------------------------
--------- HELPER FUNCTIONS --
---------------------------------------------
local function GetLastDailyReset()
	local nextReset = GetTimeUntilNextDailyLoginRewardClaimS()
	local now = GetTimeStamp()
	local lastReset = zo_roundToNearest((now + nextReset) - 86400, 10)
	return lastReset
end
--MAX_JOURNAL_QUESTS do
local function HasWritQuest()
	for quest = 1, GetNumJournalQuests() + 1 do
		if GetJournalQuestType(quest) == QUEST_TYPE_CRAFTING then return true end
	end
	return false
end

local function GetTotalHouses()
	return GetTotalCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_HOUSE) + 5
end

local function HasPrimaryHouse()
    local houseId = GetHousingPrimaryHouse()
    return houseId ~= nil and houseId > 0
end

--local isUnlocked = IsCollectibleUnlocked(collectibleId)
local function GetHouseID(search)
    local search = string.lower(search)
	for index = 1, GetTotalHouses() do
		local collectibleId = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_HOUSE, index)
        local houseName = string.lower(GetCollectibleName(collectibleId))
        if string.find(houseName, search, 1, true) ~= nil then
            local houseId = GetCollectibleReferenceId(collectibleId)
            return houseId ~= nil and houseId > 0, houseId
        end
    end
	return false
end
--IsCollectibleUnlocked(GetCollectibleIdFromLink(itemLink))--if itemType == ITEMTYPE_COLLECTIBLE
local function IsKnowledgeUnknown(itemLink)
	local itemId = GetItemLinkItemId(itemLink)
	local itemType, specialType = GetItemLinkItemType(itemLink)
	if IsItemLinkSetCollectionPiece(itemLink) and not IsItemSetCollectionPieceUnlocked(itemId) then return (RED_HEX .. "(+)|r") end
	if LCK then
		if specialType == SPECIALIZED_ITEMTYPE_COLLECTIBLE_STYLE_PAGE and CanItemLinkBeUsedToLearn(itemLink) then return (RED_HEX .. "(+)|r") end
		if LCK.GetItemKnowledgeForCharacter(itemId, nil, GetCurrentCharacterId()) == LCK.KNOWLEDGE_UNKNOWN then return (RED_HEX .. "(+)|r") end
		local characters = LCK.GetItemKnowledgeList(itemLink)
		for i = 1, GetNumCharacters() do
			local charName, charGender, charLevel, charClassID, charRaceID, charAlliance, charID, charLocatonID = GetCharacterInfo(i)
			for c, character in ipairs(characters) do
				if (character.id == charID) then
					if LCK.GetItemKnowledgeForCharacter(itemId, nil, charID) == LCK.KNOWLEDGE_UNKNOWN then return (ORANG_HEX .. "(+)|r") end
				end
			end
		end
	else
		if CanItemLinkBeUsedToLearn(itemLink) then return (RED_HEX .. "(+)|r") end
		if itemType == ITEMTYPE_CRAFTED_ABILITY_SCRIPT then
			local isItemUseTypeCraftedAbilityScript = GetItemLinkItemUseType(itemLink) == ITEM_USE_TYPE_CRAFTED_ABILITY_SCRIPT
			local craftedAbilityScriptId = isItemUseTypeCraftedAbilityScript and GetItemLinkItemUseReferenceId(itemLink) or 0
			if not IsCraftedAbilityScriptUnlocked(craftedAbilityScriptId) then return (RED_HEX .. "(+)|r") end
		end
	end
	return false
end

local function InPvpZone()--<< UNUSED
	if IsPlayerInAvAWorld() or IsActiveWorldBattleground() then--IsInJerallPass()
		return true
	end
	return false
end
--if RD.acctVars.autoRecharge then zo_callLater(function() BrokenGearCheck() end, 2000) end--<< RUN AUTO RECHARGE IF ENABLED
local function BrokenGearCheck()-->> UNUSED
	local equipment = {
		EQUIP_SLOT_MAIN_HAND,
		EQUIP_SLOT_OFF_HAND,
		EQUIP_SLOT_BACKUP_MAIN,
		EQUIP_SLOT_BACKUP_OFF,
		EQUIP_SLOT_CHEST,
		EQUIP_SLOT_LEGS,
		EQUIP_SLOT_HEAD,
		EQUIP_SLOT_SHOULDERS,
		EQUIP_SLOT_FEET,
		EQUIP_SLOT_HAND,
		EQUIP_SLOT_WAIST,
	}
	for _, slotIndex in ipairs(equipment) do
		local charge, maxCharge = GetChargeInfoForItem(BAG_WORN, slotIndex)
		if IsItemChargeable(BAG_WORN, slotIndex) and charge == 0 and not IsUnitDeadOrReincarnating("player") then
			local gemSlot = GetSoulGemSlot()
			if gemSlot ~= nil then
				ZO_Alert(UI_ALERT_CATEGORY_ALERT, "InventoryItem_ApplyCharge", (GetItemName(BAG_WORN, slotIndex) .. " recharged."))
				ChargeItemWithSoulGem(BAG_WORN, slotIndex, BAG_BACKPACK, gemSlot)
				zo_callLater(function() BrokenGearCheck() end, 2000)
				return
			else
				ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("No soul gems to recharge " .. GetItemName(BAG_WORN, slotIndex) .. "."))
				break
			end
		elseif DoesItemHaveDurability(BAG_WORN, slotIndex) and GetItemCondition(BAG_WORN, slotIndex) == 0 and not IsUnitDeadOrReincarnating("player") then
			local kitSlot = GetRepairKitSlot()
			if kitSlot ~= nil then
				PlaySound("InventoryItem_ApplyCharge")
				RepairItemWithRepairKit(BAG_WORN, slotIndex, BAG_BACKPACK, kitSlot)
				zo_callLater(function() BrokenGearCheck() end, 2000)
				return
			else
				ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("No repair kits to repair " .. GetItemName(BAG_WORN, slotIndex) .. "."))
				break
			end
		end
	end
end
--StackBag(BAG_BACKPACK)
local function GetHomeCampLeadScore()-->> UNUSED
	for index = 1, GetNumCampaignAllianceLeaderboardEntries(GetAssignedCampaignId(), GetUnitAlliance("player")) do
		local isPlayer, rank, name, points, class, displayName = GetCampaignAllianceLeaderboardEntryInfo(GetAssignedCampaignId(), GetUnitAlliance("player"), index)
		if isPlayer then
			return rank, ZO_LocalizeDecimalNumber(points)
		end
	end
	return false
end
--/script SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, oldState, newState) d(scene:GetName() .. " " .. newState) end)
local function GetLowPopCyroCampaignId()-->> UNUSED
	QueryCampaignSelectionData()
	for index = 1, GetNumSelectionCampaigns() do
		local campaignId = GetSelectionCampaignId(index)
		local campaignPopEstimate = GetSelectionCampaignPopulationData(index, GetUnitAlliance("player"))
		if not IsImperialCityCampaign(campaignId) and not CanCampaignBeAllianceLocked(campaignId) and campaignPopEstimate <= 2 then return campaignId end
	end
	return false
end

local function SettingsPanelCharacterList()-->> UNUSED
	local charList = {}
	local disabled = "|ccc0000*DISABLED*|r"
	local count = 1
	for i = 1, GetNumCharacters() do
		local charName = GetCharacterInfo(i)
		charName = charName:sub(1, charName:find("%^") - 1)
		if count == 1 then table.insert(charList, disabled) end
		if (nil == charList[charName]) then
			table.insert(charList, charName)
		end
		count = (count + 1)
	end
	return charList
end
---------------------------------------------
------ CONTROLS & ANIMATIONS
---------------------------------------------
-- Ouroboros Hourglass Animation --
local HourGlass = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_HourGlass")
--HourGlass = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_HourGlass", GuiRoot, CT_CONTROL)
HourGlass:SetAnchor(CENTER, GuiRoot, TOP, 0, 300)
--HourGlass:SetParent(GuiRoot)
HourGlass:SetDimensions(64,64)
HourGlass.image = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_HourGlassImage", HourGlass, CT_TEXTURE)
HourGlass.image:SetAnchorFill(HourGlass)
HourGlass.image:SetTexture("/esoui/art/miscellaneous/wait_icon.dds")
HourGlass.label = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_HourGlassLabel", HourGlass, CT_LABEL)
HourGlass.label:SetAnchor(BOTTOM, HourGlass, TOP, 0, 0)
HourGlass.label:SetColor(LTBROWN_DEF:UnpackRGBA())
HourGlass.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
HourGlass.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
HourGlass.label:SetFont("ZoFontWinH1")
HourGlass.label:SetText("")
HourGlass.animation = ANIMATION_MANAGER:CreateTimelineFromVirtual("LoadIconAnimation", HourGlass.image)
HourGlass.animation:GetFirstAnimation():SetDuration(4000)
--HourGlass:SetTopmost()
local hourglassFrag = ZO_SimpleSceneFragment:New(HourGlass)
HourGlass:SetHidden(true)

-- Combat Indicator --
local InCombat = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_InCombat")
--InCombat = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_InCombat", GuiRoot, CT_CONTROL)
InCombat:SetAnchor(CENTER, GuiRoot, CENTER)
InCombat:SetDimensions(32,32)
InCombat.image = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_InCombatImage", InCombat, CT_TEXTURE)
InCombat.image:SetAnchorFill(InCombat)
InCombat.image:SetTexture("/esoui/art/mainmenu/menubar_map_up.dds")
InCombat.image:SetTransformRotationZ(math.rad(45))
InCombat.image:SetColor(RED_DEF:UnpackRGBA())
--InCombat:SetTopmost()
local combatFrag = ZO_SimpleSceneFragment:New(InCombat)
InCombat:SetHidden(true)

-- Taunt Timer Indicator --
local TauntCounter = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_TauntCounter")
--TauntCounter = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_TauntCounter", GuiRoot, CT_CONTROL)
TauntCounter:SetAnchor(CENTER, GuiRoot, CENTER)
TauntCounter:SetDimensions(32,32)
TauntCounter.label = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_TauntCounterLabel", TauntCounter, CT_LABEL)
TauntCounter.label:SetAnchor(CENTER, TauntCounter, CENTER, 0, 0)
TauntCounter.label:SetColor(CREAM_DEF:UnpackRGBA())
TauntCounter.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
TauntCounter.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
TauntCounter.label:SetFont("ZoFontWinH3")
TauntCounter.label:SetText("")
--TauntCounter:SetTopmost()
local tauntFrag = ZO_SimpleSceneFragment:New(TauntCounter)
TauntCounter:SetHidden(true)

-- DPS Meter Indicator --
local DPSMeter = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_DPSMeter")
DPSMeter:SetAnchor(LEFT, GuiRoot, CENTER, 50, -4)
DPSMeter:SetDimensions(128,20)
DPSMeter.label = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_DPSLabel", DPSMeter, CT_LABEL)
DPSMeter.label:SetAnchorFill(DPSMeter)
DPSMeter.label:SetFont("ZoFontWinH3")
DPSMeter.label:SetText("")
DPSMeter.label:SetColor(CREAM_DEF:UnpackRGBA())
local dpsFrag = ZO_SimpleSceneFragment:New(DPSMeter)
DPSMeter:SetHidden(true)
-- for movable remove frags here and below and SetHidden false
-- DPSMeter:SetMovable(true)
-- DPSMeter:SetMouseEnabled(true)
-- DPSMeter:SetHandler("OnMoveStop", function()
	-- local offsetX = DPSMeter:GetLeft()
	-- local offsetY = DPSMeter:GetTop()
-- end)

-- Trader Listing Count Indicator --
--TraderListingCounter = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_TraderListingCounter")
local TraderListingCounter = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_TraderListingCounter", ZO_TradingHouse, CT_CONTROL)
TraderListingCounter:SetAnchor(BOTTOM, ZO_TradingHouse, TOP, 0, 10)
TraderListingCounter:SetParent(ZO_TradingHouse)
TraderListingCounter:SetDimensions(64,64)
TraderListingCounter.label = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_TraderListingCounterLabel", TraderListingCounter, CT_LABEL)
TraderListingCounter.label:SetAnchor(CENTER, TraderListingCounter, CENTER, 0, 0)
TraderListingCounter.label:SetColor(WHITE_DEF:UnpackRGBA())
TraderListingCounter.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
TraderListingCounter.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
TraderListingCounter.label:SetFont("ZoFontWinH2")
TraderListingCounter.label:SetText("")
--TraderListingCounter:SetTopmost()
local traderListingFrag = ZO_SimpleSceneFragment:New(TraderListingCounter)
TraderListingCounter:SetHidden(true)

-- Trader Sales Total Indicator --
--TraderSalesTotal = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_TraderSalesTotal")
local TraderSalesTotal = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_TraderSalesTotal", ZO_TradingHouse, CT_CONTROL)
TraderSalesTotal:SetAnchor(TOP, TraderListingCounter, BOTTOM, 0, -20)
TraderSalesTotal:SetParent(ZO_TradingHouse)
TraderSalesTotal:SetDimensions(64,64)
TraderSalesTotal.label = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_TraderSalesTotalLabel", TraderSalesTotal, CT_LABEL)
TraderSalesTotal.label:SetAnchor(CENTER, TraderSalesTotal, CENTER, 0, 0)
TraderSalesTotal.label:SetColor(WHITE_DEF:UnpackRGBA())
TraderSalesTotal.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
TraderSalesTotal.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
TraderSalesTotal.label:SetFont("ZoFontWinH2")
TraderSalesTotal.label:SetText("")
--TraderSalesTotal:SetTopmost()
local traderSalesFrag = ZO_SimpleSceneFragment:New(TraderSalesTotal)
TraderSalesTotal:SetHidden(true)
TraderSalesTotal:SetAlpha(0)

-- ArmoryUnlock Button --
--ArmoryLock = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_ArmoryLock")
local ArmoryLock = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_ArmoryLock", ZO_Armory_Keyboard_TopLevelTitleSectionHeader, CT_BUTTON)
ArmoryLock:SetDimensions(32, 32)
ArmoryLock:SetAnchor(LEFT, ZO_Armory_Keyboard_TopLevelTitleSectionHeader, RIGHT, 10, 0)
--ArmoryLock:SetNormalTexture("/esoui/art/buttons/btn_normal.dds")
--ArmoryLock:SetPressedTexture("/esoui/art/buttons/btn_pressed.dds")
--ArmoryLock:SetMouseOverTexture("/esoui/art/buttons/btn_mouseover.dds")
ArmoryLock:SetFont("ZoFontWinH3")
ArmoryLock:SetText("")
ArmoryLock:SetMouseEnabled(false)
ArmoryLock:SetHidden(true)
ArmoryLock:SetHandler("OnMouseUp", function(self, mouseButton, upInside)
	if upInside then
		ArmoryUnlock()
	end
end)
ArmoryLock:SetHandler("OnMouseEnter", function(self)
	InitializeTooltip(InformationTooltip, self, BOTTOM, 0, 0)
	SetTooltipText(InformationTooltip, "CLICK TO UNLOCK")
end)
ArmoryLock:SetHandler("OnMouseExit", function(self)
	ClearTooltip(InformationTooltip)
end)
local armoryFrag = ZO_SimpleSceneFragment:New(ArmoryLock)
ArmoryLock:SetHidden(true)
ArmoryLock:SetAlpha(0)

-- Furnishing Crafting Search Box --
--local filters = PROVISIONER.provisioningFiltersControl
--local menuDivider = PROVISIONER.control:GetNamedChild("MenuBarDivider")
local CraftSearch = CreateControlFromVirtual(ADDON_NAME .. "_CraftSearch", PROVISIONER.provisioningFiltersControl, "ZO_InventorySearchTemplate")
CraftSearch:SetAnchor(TOPLEFT, PROVISIONER.control:GetNamedChild("MenuBarDivider"), BOTTOMLEFT, 20, -48)
CraftSearch:SetWidth(160)
local CraftSearchBox = CraftSearch:GetNamedChild("Box")
CraftSearchBox:SetHandler("OnTextChanged", function() PROVISIONER:DirtyRecipeList() end)
CraftSearchBox:SetHandler("OnEnter", function(self) self:LoseFocus() end)
CraftSearch:SetHidden(true)

-- Custom Withdraw Popup Window --
local CustomWithdrawBox = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_CustomWithdrawBox")
CustomWithdrawBox:SetDimensions(128, 60)
CustomWithdrawBox:SetClampedToScreen(true)
CustomWithdrawBox:SetDrawTier(DT_HIGH)
CustomWithdrawBox.label = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_CustomWithdrawBoxlabel", CustomWithdrawBox, CT_LABEL)
CustomWithdrawBox.label:SetFont("ZoFontGameLarge")
--CustomWithdrawBox.label:SetText(LTBROWN_DEF:Colorize(zo_strformat("- WITHDRAW -")))
--CustomWithdrawBox.label:SetColor(LTBROWN_DEF:UnpackRGBA())
CustomWithdrawBox.label:SetAnchor(TOP, CustomWithdrawBox, TOP, 0, 6)
CustomWithdrawBox.BG = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_CustomWithdrawBoxBG", CustomWithdrawBox, CT_BACKDROP)
CustomWithdrawBox.BG:SetAnchorFill(CustomWithdrawBox)
CustomWithdrawBox.BG:SetCenterColor(0,0,0,1)
CustomWithdrawBox.BG:SetEdgeColor(LTBROWN_DEF:UnpackRGBA())
CustomWithdrawBox.BG:SetEdgeTexture(nil,2,2,4)
CustomWithdrawBox.editbox = WINDOW_MANAGER:CreateControlFromVirtual(ADDON_NAME .. "_CustomWithdrawBoxEditBox", CustomWithdrawBox.BG, "ZO_DefaultEdit")
CustomWithdrawBox.editbox:ClearAnchors()
CustomWithdrawBox.editbox:SetAnchor(BOTTOM, CustomWithdrawBox, BOTTOM, 0, -8)
CustomWithdrawBox.editbox:SetTextType(TEXT_TYPE_NUMERIC_UNSIGNED_INT)
CustomWithdrawBox.editbox:SetMaxInputChars(4)
CustomWithdrawBox.editbox:SetDimensions(36, 20)
CustomWithdrawBox.editbox:SetDefaultText(" Qty:")
CustomWithdrawBox.editbox:SetHandler("OnEnter", function(self)
	local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(CUS_WTD_SLT)
	local stackCount = GetSlotStackSize(bagId, slotIndex)
	local text = tonumber(self:GetText()) or 0
	local amount = math.min(text, stackCount - 1)
	if amount > 0 then
		WithdrawTake(CUS_WTD_SLT, amount)
	end
	self:LoseFocus()
	CustomWithdrawBox:SetHidden(true)
end)

CustomWithdrawBox.editbox:SetHandler("OnEscape", function(self)
	self:LoseFocus()
	CustomWithdrawBox:SetHidden(true)
end)
CustomWithdrawBox.editbox:SetHandler("OnFocusLost", function()
	CustomWithdrawBox:SetHidden(true)
end)
CustomWithdrawBox.editboxBG = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_CustomWithdrawBoxEditBoxBG", CustomWithdrawBox.editbox, CT_BACKDROP)
CustomWithdrawBox.editboxBG:SetAnchorFill(CustomWithdrawBox.editbox)
CustomWithdrawBox.editboxBG:SetCenterColor(0.1, 0.1, 0.1, 1)
CustomWithdrawBox.editboxBG:SetEdgeColor(0, 0, 0, 0)
--CustomWithdrawBox.editboxBG:SetEdgeTexture(nil, 2, 2, 1)
CustomWithdrawBox:SetHidden(true)

-- Apply Fragments --
local hudscene = SCENE_MANAGER:GetScene("hud")
local traderscene = SCENE_MANAGER:GetScene("tradinghouse")
local armoryscene = SCENE_MANAGER:GetScene("armoryKeyboard")
local rdFrag1 = { hourglassFrag, combatFrag, dpsFrag, tauntFrag }
local rdFrag2 = { traderListingFrag, traderSalesFrag }
local rdFrag3 = { armoryFrag }
hudscene:AddFragmentGroup(rdFrag1)
traderscene:AddFragmentGroup(rdFrag2)
armoryscene:AddFragmentGroup(rdFrag3)

HourGlass:SetAlpha(0)
InCombat:SetAlpha(0)
TauntCounter:SetAlpha(0)
---------------------------------------------
-------- PLAYER ACTIVATED --
---------------------------------------------
local function OnPlayerActivated()
	if not CHAT_HOOK and RD.acctVars.lootManager then
		CHAT_HOOK = true
		local origFormat = CHAT_ROUTER:GetRegisteredMessageFormatters()[EVENT_CHAT_MESSAGE_CHANNEL]
		CHAT_ROUTER:RegisterMessageFormatter(EVENT_CHAT_MESSAGE_CHANNEL, function(channelType, fromName, text, isCustomerService, fromDisplayName)
			if RD.acctVars.spamFilter then
				text = string.gsub(text, ".-(|H.:guild:.-|h)(.-)(|h).*", "%1SPAM%3")
			end
			local text = string.gsub(text, "|H.:item:.-|h.-|h", function(itemLink)
				local itemNeeded = IsKnowledgeUnknown(itemLink)
				if itemNeeded then return (itemNeeded .. itemLink) else return itemLink end
			end)
			local fText, saveTarget, _, originalText = origFormat(channelType, fromName, text, isCustomerService, fromDisplayName)
			return fText, saveTarget, fromDisplayName, originalText
		end)
	elseif not CHAT_HOOK and RD.acctVars.spamFilter then
		CHAT_HOOK = true
		local origFormat = CHAT_ROUTER:GetRegisteredMessageFormatters()[EVENT_CHAT_MESSAGE_CHANNEL]
		CHAT_ROUTER:RegisterMessageFormatter(EVENT_CHAT_MESSAGE_CHANNEL, function(channelType, fromName, text, isCustomerService, fromDisplayName)
			text = string.gsub(text, ".-(|H.:guild:.-|h.-|h).*", "[SPAM]: %1")
			local fText, saveTarget, _, originalText = origFormat(channelType, fromName, text, isCustomerService, fromDisplayName)
			return fText, saveTarget, fromDisplayName, originalText
		end)
	end
	if ARMORY_KEYBOARD.keybindStripDescriptor[2].enabled and RD.acctVars.lockArmory then
		ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "Armory save build auto locked.")
		ARMORY_KEYBOARD.keybindStripDescriptor[2].enabled = false
		ARMORY_KEYBOARD.keybindStripDescriptor[2].name = ("Save Locked")
		ArmoryLock:SetText("|t32:32:ESOUI/art/miscellaneous/locked_up.dds|t")
		ArmoryLock:SetMouseEnabled(true)
		ArmoryLock:SetAlpha(1)
	end
	if RD.acctVars.stackAttributes then
		ZO_PlayerAttributeHealth:SetAnchor(TOP, ZO_BuffDebuffTopLevelSelfContainer, BOTTOM, 0, 24)
		ZO_PlayerAttributeMagicka:SetAnchor(TOPRIGHT, ZO_PlayerAttributeHealth, BOTTOM, 0, 8)
		ZO_PlayerAttributeStamina:SetAnchor(TOPLEFT, ZO_PlayerAttributeHealth, BOTTOM, 0, 8)
	end
	if RD.acctVars.fontBoost then
		SetNameplateKeyboardFont(string.format("%s|%d", "$(BOLD_FONT)", RD.acctVars.fontBoost), FONT_STYLE_SOFT_SHADOW_THIN)
	end
	IN_PVP_ZONE = (IsPlayerInAvAWorld() or IsActiveWorldBattleground())--IsInJerallPass())
end
---------------------------------------------
-------- MOUNT GROUP MEMBER --
---------------------------------------------
--/script df(tostring(DistanceToUnit("group1")))--player--companion--reticleover--reticleovertarget--groupX--groupXcompanion--playerpetX
local function DistanceToUnit(unitID)
	local _, selfX, selfY, selfH = GetUnitWorldPosition("player")
	local _, targetX, targetY, targetH = GetUnitWorldPosition(unitID)
	local nDistance = zo_distance3D(targetX, targetY, targetH, selfX, selfY, selfH) / 100
	return nDistance
end

function RD.MountPlayer()-->> Global Keybind
	if IsUnitDeadOrReincarnating("player") then return end
	--local displayNamePref
	for iD = 1, GetGroupSize() do
		local playerID = GetGroupUnitTagByIndex(iD)
		local playerName = GetUnitDisplayName(playerID)
		--local playerCharName = GetUnitName(playerID)
		local mountedState, hasGroupMount, hasFreeSeat = GetTargetMountedStateInfo(playerName)
		--if not ZO_ShouldPreferUserId() then displayNamePref = playerCharName else displayNamePref = playerName end
		--displayNamePref = zo_strformat("<<1>>", displayNamePref)--<< Strip genders
		if playerName ~= USER_NAME and IsUnitOnline(playerID) and hasFreeSeat and DistanceToUnit(playerID) < 5.01 then
			if IsMounted() then CallSecureProtected("ToggleMount") end
			CENTER_SCREEN_ANNOUNCE:AddMessage( 0, CSA_CATEGORY_LARGE_TEXT, "New_Mail", (LTBROWN_HEX .. "MOUNTING: " .. playerName .. "|r"), nil, nil, nil, nil, nil, 5000, nil)
			UseMountAsPassenger(playerName)
			return
		end
	end
	ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "No group member in range.")
end
---------------------------------------------
------- TRAVEL FUNCTIONS --
---------------------------------------------
local function SavedPlayerZone()
	local savedPlayer = RD.acctVars.savedPlayer
	for iD = 1, GetGroupSize() do
		local playerID = GetGroupUnitTagByIndex(iD)
		local unitName = GetUnitDisplayName(playerID)
		if IsUnitOnline(playerID) and unitName == savedPlayer then
			return GetUnitZone(playerID), 1
		end
	end
	if not RD.acctVars.spEverywhere then return false, 0 end
	for friendIndex = 1, GetNumFriends() do
		local friendName, _, friendStatus = GetFriendInfo(friendIndex)
		local _, friendCharName, friendZone, _, _, _, _, friendzoneID = GetFriendCharacterInfo(friendIndex)
		if friendStatus ~= PLAYER_STATUS_OFFLINE and friendName == savedPlayer then
			return friendZone, 2
		end
	end
	for guildIndex = 1, GetNumGuilds() do
		local guildId = GetGuildId(guildIndex)
		for memberIndex = 1, GetNumGuildMembers(guildId), 1 do
			local memberName, _, _, memberStatus = GetGuildMemberInfo(guildId, memberIndex)
			local _, memberCharName, memberZone, _, _, _, _, memberzoneID = GetGuildMemberCharacterInfo(guildId, memberIndex)
			if memberStatus ~= PLAYER_STATUS_OFFLINE and memberName == savedPlayer then
				return memberZone, 3
			end
		end
	end
	return false, 0
end

local function PopulateHousingWindow()
	local housingList = {}
	local counter = 0
	for i = 1, GetTotalHouses() do
		local collectibleId = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_HOUSE, i)
        local houseId = GetCollectibleReferenceId(collectibleId)
		local houseName = GetCollectibleName(collectibleId)
		local zoneId = GetHouseFoundInZoneId(houseId)
		local zoneName = GetZoneNameById(zoneId)
        if houseId ~= nil and houseId > 0 and IsCollectibleUnlocked(collectibleId) then
			counter = counter + 1
			housingList[counter] = {
				index = i,
				id = houseId,
				name = houseName,
				zone = zoneName,
			}
		end
    end
	return housingList
end

local function UpdateHousingWindow(control, data, rowType)
	local dataCopy = ZO_DeepTableCopy(data)
	local dataList = ZO_ScrollList_GetDataList(control)
	ZO_ScrollList_Clear(control)
	for key, value in ipairs(dataCopy) do
		local entry = ZO_ScrollList_CreateDataEntry(rowType, value)
		table.insert(dataList, entry)
	end
	table.sort(dataList, function(a,b)
		if a.data.zone ~= b.data.zone then
			return a.data.zone < b.data.zone
		end
		return a.data.name < b.data.name
	end)
	ZO_ScrollList_Commit(control)
end

local function HousingWindowLayoutRow(rowControl, data, scrollList)
	rowControl:SetFont("ZoFontWinH4")
	rowControl:SetMaxLineCount(1)
	local zoneId = GetHouseFoundInZoneId(data.id)
	local zoneName = GetZoneNameById(zoneId)
	if RD.worldVars["Teleport Housing"][data.id] then
		rowControl:SetText(zoneName .. " ~ " .. data.name)
	else
		rowControl:SetText(DKGREY_HEX .. zoneName .. " ~ " .. data.name .. "|r")
	end
	rowControl:SetHandler("OnMouseUp", function(control, button, upInside)
		if button == 1 and upInside then
			PlaySound("Click")
			if RD.worldVars["Teleport Housing"][data.id] then
				RD.worldVars["Teleport Housing"][data.id] = nil
				local housingList = PopulateHousingWindow()
				UpdateHousingWindow(HousingWindow.list, housingList, 1)
			else
				RD.worldVars["Teleport Housing"][data.id] = true
				for i = 1, GetTotalHouses() do
					local cId = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_HOUSE, i)
					local hId = GetCollectibleReferenceId(cId)
					local zId = GetHouseFoundInZoneId(hId)
					local zName = GetZoneNameById(zId)
					if hId ~= nil and hId > 0 and IsCollectibleUnlocked(cId) and zName == data.zone and hId ~= data.id then
						RD.worldVars["Teleport Housing"][hId] = nil
					end
				end
				local housingList = PopulateHousingWindow()
				UpdateHousingWindow(HousingWindow.list, housingList, 1)
			end
		end
	end)
end

local function TravelQueueOff(eventCode, unitTag, deadOrToggle)
	if deadOrToggle then
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_TravelQueue", EVENT_PLAYER_COMBAT_STATE)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_TravelQueue", EVENT_UNIT_DEATH_STATE_CHANGED)
		HourGlass:SetAlpha(0)
		HourGlass.animation:Stop()
	else
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_TravelQueue", EVENT_PLAYER_COMBAT_STATE)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_TravelQueue", EVENT_UNIT_DEATH_STATE_CHANGED)
		HourGlass:SetAlpha(0)
		HourGlass.animation:Stop()
		Travel()
	end
end

local function TravelQueueOn()
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_TravelQueue", EVENT_PLAYER_COMBAT_STATE, TravelQueueOff)
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_TravelQueue", EVENT_UNIT_DEATH_STATE_CHANGED, TravelQueueOff)
	EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_TravelQueue", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "player")
	PlaySound("GuildRoster_Added")
	HourGlass.label:SetText("WAITING FOR COMBAT")
	HourGlass:SetAlpha(1)
	HourGlass.animation:PlayForward()
	if SCENE_MANAGER:GetCurrentScene() == HUD_SCENE and GetUnitGender("player") == GENDER_MALE then
		if IsCollectibleUnlocked(9863) then DoCommand("/ritualcasting") end
	else
		if IsCollectibleUnlocked(9004) then DoCommand("/dayoflights") end
	end
end

function Travel()--> pre-declared local
	if IsUnitDeadOrReincarnating("player") then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("You are dead and can not travel.")) return end
	if IN_PVP_ZONE then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("You can not travel from this location.")) return end
	if TRAVEL_TAB.isPrimaryHome and not HasPrimaryHouse() then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("No primary home set.")) return end
	local isKeybind = (not TRAVEL_TAB.isPrimaryHome and not TRAVEL_TAB.isOtherHome and not TRAVEL_TAB.isPlayerHome and not TRAVEL_TAB.isZone)
	local houseExists, houseID = GetHouseID(TRAVEL_TAB.word2)
	local savedPlayer = RD.acctVars.savedPlayer
	local travelOutside = RD.acctVars.travelOutside
	if TRAVEL_TAB.isPrimaryHome and HasPrimaryHouse() then
		if IsUnitInCombat("player") then
			if HourGlass:GetAlpha() == 1 then
				TravelQueueOff(nil, nil, true)
				return
			else
				TravelQueueOn()
				return
			end
		else
			if IsMounted() then CallSecureProtected("ToggleMount") end
			df(RD_LOGO .. "Traveling to " .. GetCollectibleName(GetCollectibleIdForHouse(GetHousingPrimaryHouse())))
			RequestJumpToHouse(GetHousingPrimaryHouse(), travelOutside)
			return
		end
	elseif (TRAVEL_TAB.isOtherHome or TRAVEL_TAB.isPlayerHome) and not houseExists then
		ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("No house found matching: " .. TRAVEL_TAB.word2 .. "."))
		return
	elseif TRAVEL_TAB.isOtherHome and houseExists then
		if IsUnitInCombat("player") then
			if HourGlass:GetAlpha() == 1 then
				TravelQueueOff(nil, nil, true)
				return
			else
				TravelQueueOn()
				return
			end
		else
			if IsCollectibleUnlocked(GetCollectibleIdForHouse(houseID)) then
				if IsMounted() then CallSecureProtected("ToggleMount") end
				df(RD_LOGO .. "Traveling to your " .. GetCollectibleName(GetCollectibleIdForHouse(houseID)))
				RequestJumpToHouse(houseID, travelOutside)
				return
			else
				if IsMounted() then CallSecureProtected("ToggleMount") end
				df(RD_LOGO .. "Traveling to preview " .. GetCollectibleName(GetCollectibleIdForHouse(houseID)))
				RequestJumpToHouse(houseID, travelOutside)
				return
			end
		end
	elseif TRAVEL_TAB.isPlayerHome and houseExists then
		if IsUnitInCombat("player") then
			if HourGlass:GetAlpha() == 1 then
				TravelQueueOff(nil, nil, true)
				return
			else
				TravelQueueOn()
				return
			end
		else
			if IsMounted() then CallSecureProtected("ToggleMount") end
			df(RD_LOGO .. "Traveling to " .. (TRAVEL_TAB.word1 .. "'s " .. GetCollectibleName(GetCollectibleIdForHouse(houseID))))
			JumpToSpecificHouse(TRAVEL_TAB.word1, houseID)
			return
		end
	elseif TRAVEL_TAB.isZone or isKeybind then
		local spZone, spList = SavedPlayerZone()
		local targetZone
		if isKeybind and spZone then
			if IsUnitInCombat("player") then
				if HourGlass:GetAlpha() == 1 then
					TravelQueueOff(nil, nil, true)
					return
				else
					TravelQueueOn()
					return
				end
			else
				if IsMounted() then CallSecureProtected("ToggleMount") end
				df(RD_LOGO .. "Traveling to " .. savedPlayer .. " in " .. spZone)
				if spList == 1 then
					JumpToGroupMember(savedPlayer)
					return
				elseif spList == 2 then
					JumpToFriend(savedPlayer)
					return
				elseif spList == 3 then
					JumpToGuildMember(savedPlayer)
				end
			end
		else
			if isKeybind then targetZone = GetUnitZone("player") else targetZone = TRAVEL_TAB.word1 end
			for iD = 1, GetGroupSize() do
				local playerID = GetGroupUnitTagByIndex(iD)
				local zoneIndex = GetUnitZoneIndex(playerID)
				local zoneID = GetZoneId(zoneIndex)
				local unitZone = GetUnitZone(playerID)
				local unitName = GetUnitDisplayName(playerID)
				if IsUnitOnline(playerID) and unitName ~= USER_NAME and string.find(string.lower(unitZone), string.lower(targetZone), 1, true) and not GetHouseID(unitZone) then
					if IsUnitInCombat("player") then
						if HourGlass:GetAlpha() == 1 then
							TravelQueueOff(nil, nil, true)
							return
						else
							TravelQueueOn()
							return
						end
					else
						if IsMounted() then CallSecureProtected("ToggleMount") end
						df(RD_LOGO .. "Traveling to " .. unitName .. " in " .. unitZone)
						JumpToGroupMember(unitName)
						return
					end
				end
			end
			for friendIndex = 1, GetNumFriends() do
				local friendName, _, friendStatus = GetFriendInfo(friendIndex)
				local _, friendCharName, friendZone, _, _, _, _, friendzoneID = GetFriendCharacterInfo(friendIndex)
				if friendStatus ~= PLAYER_STATUS_OFFLINE and string.find(string.lower(friendZone), string.lower(targetZone), 1, true) ~= nil and not GetHouseID(friendZone) then
					if IsUnitInCombat("player") then
						if HourGlass:GetAlpha() == 1 then
							TravelQueueOff(nil, nil, true)
							return
						else
							TravelQueueOn()
							return
						end
					else
						if IsMounted() then CallSecureProtected("ToggleMount") end
						df(RD_LOGO .. "Traveling to " .. friendName .. " in " .. friendZone)
						JumpToFriend(friendName)
						return
					end
				end
			end
			for guildIndex = 1, GetNumGuilds() do
				local guildId = GetGuildId(guildIndex)
				local myIndex = GetPlayerGuildMemberIndex(guildId)
				for memberIndex = 1, GetNumGuildMembers(guildId), 1 do
					local memberName, _, _, memberStatus = GetGuildMemberInfo(guildId, memberIndex)
					local _, memberCharName, memberZone, _, _, _, _, memberzoneID = GetGuildMemberCharacterInfo(guildId, memberIndex)
					if memberStatus ~= PLAYER_STATUS_OFFLINE and memberIndex ~= myIndex and string.find(string.lower(memberZone), string.lower(targetZone), 1, true) ~= nil and not GetHouseID(memberZone) then
						if IsUnitInCombat("player") then
							if HourGlass:GetAlpha() == 1 then
								TravelQueueOff(nil, nil, true)
								return
							else
								TravelQueueOn()
								return
							end
						else
							if IsMounted() then CallSecureProtected("ToggleMount") end
							df(RD_LOGO .. "Traveling to " .. memberName .. " in " .. memberZone)
							JumpToGuildMember(memberName)
							return
						end
					end
				end
			end
			if RD.acctVars.useDwellings then
				for houseIndex = 1, GetTotalHouses() do
					local collectibleId = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_HOUSE, houseIndex)
					local houseId = GetCollectibleReferenceId(collectibleId)
					local zoneId = GetHouseFoundInZoneId(houseId)
					local zoneName = GetZoneNameById(zoneId)
					if string.find(string.lower(zoneName), string.lower(targetZone), 1, true) ~= nil and RD.worldVars["Teleport Housing"][houseId] then
						if IsUnitInCombat("player") then
							if HourGlass:GetAlpha() == 1 then
								TravelQueueOff(nil, nil, true)
								return
							else
								TravelQueueOn()
								return
							end
						else
							if IsMounted() then CallSecureProtected("ToggleMount") end
							df(RD_LOGO .. "Diverting to " .. GetCollectibleName(GetCollectibleIdForHouse(houseId)) .. " in " .. zoneName)
							RequestJumpToHouse(houseId, true)
							return
						end
					end
				end
				ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("No player or house found anywhere matching: " .. targetZone .. "."))
			else			
				ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("No player found anywhere matching: " .. targetZone .. "."))
			end			
		end
	end
end

function RD.Travel()-->> Global Keybind
	ZO_ClearTable(TRAVEL_TAB)
	Travel()
end
---------------------------------------------
------ AUTO BANK & STORAGE STACKER --
---------------------------------------------
--if IsESOPlusSubscriber() then
local function CheckBankMemory()
	local bankList ={}
	for slotIndex = 0, GetBagSize(BAG_BANK) - 1 do
		bankList[GetItemId(BAG_BANK, slotIndex)] = GetItemLink(BAG_BANK, slotIndex, LINK_STYLE_BRACKETS)
	end
	for slotIndex = 0, GetBagSize(BAG_SUBSCRIBER_BANK) - 1 do
		bankList[GetItemId(BAG_SUBSCRIBER_BANK, slotIndex)] = GetItemLink(BAG_SUBSCRIBER_BANK, slotIndex, LINK_STYLE_BRACKETS)
	end
	for i, v in pairs(RD.worldVars["Bank Memory"]) do
		if i and i ~= "version" and not bankList[i] then
			df(RD_LOGO .. LTRED_HEX .. "Missing:|r " .. tostring(v))
		end
	end
	bankList = nil
end

local function DepositCurrency(eventCode, bagId)
	if RD.acctVars.goldDeposit then
		local carriedGold = GetCarriedCurrencyAmount(CURT_MONEY)
		local goldReserve = RD.acctVars.goldReserve
		if (carriedGold < goldReserve) and ((goldReserve - carriedGold) < GetBankedCurrencyAmount(CURT_MONEY)) then
			WithdrawCurrencyFromBank(CURT_MONEY, goldReserve - carriedGold)
			DEPO_CACHE[#DEPO_CACHE + 1] = (RD_LOGO .. "Withdrew:" .. GOLD_ICON .. tostring(ZO_LocalizeDecimalNumber(goldReserve - carriedGold)))
		elseif (carriedGold > goldReserve) then
			DepositCurrencyIntoBank(CURT_MONEY, carriedGold - goldReserve)
			DEPO_CACHE[#DEPO_CACHE + 1] = (RD_LOGO .. "Deposited:" .. GOLD_ICON .. tostring(ZO_LocalizeDecimalNumber(carriedGold - goldReserve)))
		end
	end
	if RD.acctVars.apDeposit then
		local carriedAP = GetCarriedCurrencyAmount(CURT_ALLIANCE_POINTS)
		local apReserve = RD.acctVars.apReserve
		if (carriedAP < apReserve) and ((apReserve - carriedAP) < GetBankedCurrencyAmount(CURT_ALLIANCE_POINTS)) then
			WithdrawCurrencyFromBank(CURT_ALLIANCE_POINTS, apReserve - carriedAP)
			DEPO_CACHE[#DEPO_CACHE + 1] = (RD_LOGO .. "Withdrew:" .. AP_ICON .. AP_HEX .. tostring(ZO_LocalizeDecimalNumber(apReserve - carriedAP)) .. "|r")
		elseif (carriedAP > apReserve) then
			DepositCurrencyIntoBank(CURT_ALLIANCE_POINTS, carriedAP - apReserve)
			DEPO_CACHE[#DEPO_CACHE + 1] = (RD_LOGO .. "Deposited:" .. AP_ICON ..AP_HEX .. tostring(ZO_LocalizeDecimalNumber(carriedAP - apReserve)) .. "|r")
		end
	end
	if RD.acctVars.telvarDeposit then
		local carriedTelvar = GetCarriedCurrencyAmount(CURT_TELVAR_STONES)
		local telvarReserve = RD.acctVars.telvarReserve
		if (carriedTelvar < telvarReserve) and ((telvarReserve - carriedTelvar) < GetBankedCurrencyAmount(CURT_TELVAR_STONES)) then
			WithdrawCurrencyFromBank(CURT_TELVAR_STONES, telvarReserve - carriedTelvar)
			DEPO_CACHE[#DEPO_CACHE + 1] = (RD_LOGO .. "Withdrew:" .. TELVAR_ICON .. TELV_HEX .. tostring(ZO_LocalizeDecimalNumber(telvarReserve - carriedTelvar)) .. "|r")
		elseif (carriedTelvar > telvarReserve) then
			DepositCurrencyIntoBank(CURT_TELVAR_STONES, carriedTelvar - telvarReserve)
			DEPO_CACHE[#DEPO_CACHE + 1] = (RD_LOGO .. "Deposited:" .. TELVAR_ICON .. TELV_HEX .. tostring(ZO_LocalizeDecimalNumber(carriedTelvar - telvarReserve)) .. "|r")
		end
	end
	if RD.acctVars.voucherDeposit then
		local carriedVoucher = GetCarriedCurrencyAmount(CURT_WRIT_VOUCHERS)
		if (carriedVoucher > 0) then
			DepositCurrencyIntoBank(CURT_WRIT_VOUCHERS, carriedVoucher)
			DEPO_CACHE[#DEPO_CACHE + 1] = (RD_LOGO .. "Deposited:" .. VOUCHER_ICON .. CREAM_HEX .. tostring(ZO_LocalizeDecimalNumber(carriedVoucher)) .. "|r")
		end
	end
	zo_callLater(function()
		CHAT_SYSTEM:AddMessage(table.concat(DEPO_CACHE, "\n"))
		if RD.acctVars.checkBankMemory then zo_callLater(function() CheckBankMemory() end, BASE_DELAY * 2) end
	end, BASE_DELAY)
end

local function ActiveBags(bagId)
    if bagId == BAG_BANK then
        return BANK_BAGS
    else
        HOUSE_BAGS[1] = bagId
        return HOUSE_BAGS
    end
end

local NOSTACK_TYPES = {
	[ITEMTYPE_FOOD] = true,
	[ITEMTYPE_DRINK] = true,
	[ITEMTYPE_POTION] = true,
	[ITEMTYPE_POISON] = true,
	[ITEMTYPE_SOUL_GEM] = true,
	[ITEMTYPE_TOOL] = true,
	[ITEMTYPE_CROWN_REPAIR] = true,
	[ITEMTYPE_GROUP_REPAIR] = true,
	[ITEMTYPE_SIEGE] = true,
	[ITEMTYPE_AVA_REPAIR] = true,
	[ITEMTYPE_RECALL_STONE] = true,
}

local STACK_IDS = {
	[217635] = true,--potent black gem
	--[151939] = true,--siege of cyrodiil merit
}
--bankCache = SHARED_INVENTORY:GenerateFullSlotData(nil, bagId)
local function StorageManager(eventCode, bagId)
	if HasWritQuest() then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "Auto deposit disabled with active writs.") return end
	if RD.acctVars.storageManager then
		for _, bagsId in pairs(ActiveBags(bagId)) do
			local bankCache = SHARED_INVENTORY:GetOrCreateBagCache(bagsId)
			local bagCache = SHARED_INVENTORY:GetOrCreateBagCache(BAG_BACKPACK)
			for _, bankData in pairs(bankCache) do
				local bankSlot = bankData.slotIndex
				local bankBag = bankData.bagId
				if not (bankBag == BAG_SUBSCRIBER_BANK and not IsESOPlusSubscriber()) then
					local bankStack, bankMaxStack = GetSlotStackSize(bankBag, bankSlot)
					if bankStack < bankMaxStack then
						local bankItemId = GetItemId(bankBag, bankSlot)
						for bagSlot, bagData in pairs(bagCache) do
							local bagItemId = GetItemId(BAG_BACKPACK, bagSlot)
							if bagItemId == bankItemId and not bagData.stolen and not IsItemBound(BAG_BACKPACK, bagSlot) ~= IsItemBound(bankBag, bankSlot) then
								if STACK_IDS[bagItemId] or not NOSTACK_TYPES[bagData.itemType] then
									local bagStack = GetSlotStackSize(BAG_BACKPACK, bagSlot)
									local bagItemLink = GetItemLink(BAG_BACKPACK, bagSlot, LINK_STYLE_DEFAULT)
									local quantity = zo_min(bagStack, bankMaxStack - bankStack)
									if quantity > 0 then
										if IsProtectedFunction("RequestMoveItem") then
											CallSecureProtected("RequestMoveItem", BAG_BACKPACK, bagSlot, bankBag, bankSlot, quantity)
										else
											RequestMoveItem(BAG_BACKPACK, bagSlot, bankBag, bankSlot, quantity)
										end
										DEPO_CACHE[#DEPO_CACHE + 1] = zo_strformat(RD_LOGO .. "Deposited: [<<1>>/<<2>>] <<t:3>>", quantity, bagStack, bagItemLink)
										bankStack = bankStack + quantity
										if bankStack == bankMaxStack then
											break
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end
	if bagId ~= BAG_BANK then zo_callLater(function() CHAT_SYSTEM:AddMessage(table.concat(DEPO_CACHE, "\n")) end, BASE_DELAY) return end
	DepositCurrency(eventCode, bagId)
end
--CHAT_SYSTEM:AddMessage(table.concat(DEPO_CACHE, "\n", 1, #DEPO_CACHE))
--df(zo_strformat(RD_LOGO .. "Deposited: [<<1>>/<<2>>] <<t:3>>", quantity, bagStack, bagItemLink))
local function ClearDepositCache()
	ZO_ClearTable(DEPO_CACHE)
end

local function StorageManagerToggle(toggle)
	RD.acctVars.storageManager = toggle
	if RD.acctVars.storageManager or RD.acctVars.goldDeposit or RD.acctVars.apDeposit or RD.acctVars.telvarDeposit or RD.acctVars.voucherDeposit then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_StorageManager", EVENT_OPEN_BANK, StorageManager)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_StorageManager", EVENT_CLOSE_BANK, ClearDepositCache)
	else
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_StorageManager", EVENT_OPEN_BANK)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_StorageManager", EVENT_CLOSE_BANK)
	end
end
---------------------------------------------
----- WITHDRAW 1 and CUSTOM POPUP MENU --
---------------------------------------------
local function WithdrawReturn(bagId, slotIndex, targetSlot)
	return function(eventCode, _bagId, _slotIndex, isNewItem, itemSoundCategory, reason, stackChange)
		if not (targetSlot == _slotIndex) then return end
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Withdraw", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
		TransferToGuildBank(bagId, slotIndex)
	end
end

local function WithdrawSplit(itemId, quantity, amount)
	return function(eventCode, bagId, slotIndex, isNewItem, itemSoundCategory, reason, stackChange)
		if not (bagId == BAG_BACKPACK) then return end
		local itemLink = GetItemLink(bagId, slotIndex)
		local _itemId = GetItemLinkItemId(itemLink)
		if not (_itemId == itemId) then return end
		local _quantity = GetSlotStackSize(bagId, slotIndex)
		if not (_quantity == quantity) then return end
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Withdraw", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        local targetSlot = FindFirstEmptySlotInBag(BAG_BACKPACK)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Withdraw", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, WithdrawReturn(bagId, slotIndex, targetSlot))
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Withdraw", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
		CallSecureProtected("RequestMoveItem", bagId, slotIndex, BAG_BACKPACK, targetSlot, amount)
		df(zo_strformat(RD_LOGO .. "Withdrew: [<<1>>/<<2>>] <<t:3>>", amount, quantity, GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)))
	end
end

function WithdrawTake(inventorySlot, amount)--> pre-declared local
	local slotType = ZO_InventorySlot_GetType(inventorySlot)
	local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)
	if not slotIndex then return end
	local itemLink = GetItemLink(bagId, slotIndex)
	local itemId = GetItemLinkItemId(itemLink)
	--if not (itemId == selectedID) then return end
	if not itemId then return end
	local targetSlot = FindFirstEmptySlotInBag(BAG_BACKPACK)
	if not targetSlot then return end
	local quantity = GetSlotStackSize(bagId, slotIndex)
	if (slotType == SLOT_TYPE_BANK_ITEM or slotType == SLOT_TYPE_CRAFT_BAG_ITEM or slotType == SLOT_TYPE_FURNITURE_VAULT) then
		for stackIndex = 1, GetBagSize(BAG_BACKPACK) do
			local bagitemId = GetItemId(BAG_BACKPACK, stackIndex)
			local stackAmount, maxStack = GetSlotStackSize(BAG_BACKPACK, stackIndex)
			if itemId == bagitemId and stackAmount < maxStack then
				CallSecureProtected("RequestMoveItem", bagId, slotIndex, BAG_BACKPACK, stackIndex, amount)
				if amount + stackAmount > maxStack then amount = maxStack - stackAmount end
				df(zo_strformat(RD_LOGO .. "Withdrew: [<<1>>/<<2>>] <<t:3>>", amount, quantity, GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)))
				return
			end
		end
		CallSecureProtected("RequestMoveItem", bagId, slotIndex, BAG_BACKPACK, targetSlot, amount)
		df(zo_strformat(RD_LOGO .. "Withdrew: [<<1>>/<<2>>] <<t:3>>", amount, quantity, GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)))
	elseif slotType == SLOT_TYPE_GUILD_BANK_ITEM then
	    --------
		-- for stackIndex = 1, GetBagSize(BAG_BACKPACK) do-->> Completes existing stack as a seperate stack
			-- local bagitemId = GetItemId(BAG_BACKPACK, stackIndex)
			-- local stackAmount, maxStack = GetSlotStackSize(BAG_BACKPACK, stackIndex)
			-- if itemId == bagitemId and stackAmount < maxStack then
				-- if amount + stackAmount > maxStack then amount = maxStack - stackAmount end
			-- end
		-- end
		--------
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Withdraw", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, WithdrawSplit(itemId, quantity, amount))
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Withdraw", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
		TransferFromGuildBank(slotIndex)	
	end
end

local function ValidWithdrawContainer(inventorySlot, amount)
    local slotType = ZO_InventorySlot_GetType(inventorySlot)
	local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)
	if not (slotType == SLOT_TYPE_BANK_ITEM or slotType == SLOT_TYPE_GUILD_BANK_ITEM or slotType == SLOT_TYPE_CRAFT_BAG_ITEM or slotType == SLOT_TYPE_FURNITURE_VAULT) then return false end
	if not (GetSlotStackSize(bagId, slotIndex) > amount) then return false end
	if slotType == SLOT_TYPE_GUILD_BANK_ITEM then
		if not CheckInventorySpaceSilently(2) then return false end
		local guildId = GetSelectedGuildBankId()
		if not guildId then return false end
		if not DoesGuildHavePrivilege(guildId, GUILD_PRIVILEGE_BANK_DEPOSIT) then
			return false
		elseif not (DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_DEPOSIT) and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_WITHDRAW)) then
			return false
		end
	elseif (slotType == SLOT_TYPE_BANK_ITEM or slotType == SLOT_TYPE_CRAFT_BAG_ITEM or slotType == SLOT_TYPE_FURNITURE_VAULT) and not CheckInventorySpaceSilently(1) then
	    ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "Inventory full.")
		return false
	end
	return true
end

local function WithdrawMenu(inventorySlot, slotActions)
	if not ValidWithdrawContainer(inventorySlot, 1) then return end
	CUS_WTD_SLT = inventorySlot
	AddCustomMenuItem("Withdraw 1", function()
		WithdrawTake(inventorySlot, 1)
	end)
	if ValidWithdrawContainer(inventorySlot, 2) then
		AddCustomMenuItem("Withdraw ?", function()
			local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)
			local iconPath = GetItemInfo(bagId, slotIndex)
			local x, y = GetUIMousePosition()
			CustomWithdrawBox:ClearAnchors()
			CustomWithdrawBox:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - (CustomWithdrawBox:GetWidth() / 2), y - (CustomWithdrawBox:GetHeight() * 2))
			CustomWithdrawBox.label:SetText(LTBROWN_HEX .. "- WITHDRAW -\n |t28:28:" .. iconPath .. "|t")
			CustomWithdrawBox.editbox:SetText("")
			CustomWithdrawBox:SetHidden(false)
			CustomWithdrawBox.editbox:TakeFocus()
		end)
	end
end

local function WithdrawOneToggle(toggle)
	RD.acctVars.withdrawOne = toggle
	if toggle then
		local primary = LCM.CATEGORY_PRIMARY
		LCM:RegisterContextMenu(WithdrawMenu, primary)
	else
		ReloadUI()
	end
end
---------------------------------------------
-------- JUNK MANAGER --
---------------------------------------------
local function ClearJunkMemory()
	ZO_ClearTable(RD.acctVars["Junk Memory"])
	RD.junkMemory["version"] = 1
	ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "Junk memory cleared.")
end

local function PopulateJunkMemory()
	local junkMemory = {}
	local counter = 0
	for i, v in pairs(RD.acctVars["Junk Memory"]) do
		if i ~= nil and i ~= "version" then
			counter = counter + 1
			junkMemory[counter] = {
				index = i,
				itemLink = v,
				name = GetItemLinkName(v),
			}
		end
	end
	return junkMemory
end

local function UpdateJunkMemoryList(control, data, rowType)
	local dataCopy = ZO_DeepTableCopy(data)
	local dataList = ZO_ScrollList_GetDataList(control)
	ZO_ScrollList_Clear(control)
	for key, value in ipairs(dataCopy) do
		local entry = ZO_ScrollList_CreateDataEntry(rowType, value)
		table.insert(dataList, entry)
	end
	table.sort(dataList, function(a,b) return a.data.name < b.data.name end)
	ZO_ScrollList_Commit(control)
end

local function JunkMemoryLayoutRow(rowControl, data, scrollList)
	rowControl:SetFont("ZoFontWinH4")
	rowControl:SetMaxLineCount(1)
	rowControl:SetText(data.itemLink)
	rowControl:SetHandler("OnMouseUp", function(control, button, upInside)
		local itemData = control.dataEntry and control.dataEntry.data
		local itemLink = itemData.itemLink
		local itemId = GetItemLinkItemId(itemLink)
		if button == 1 and upInside then
			PlaySound("Click")
			ZO_PopupTooltip_SetLink(itemLink)
		elseif button == 2 and upInside then
			ClearMenu()
			AddMenuItem("Unmark Perm Junk", function()
				local dataList = ZO_ScrollList_GetDataList(control)
				RD.junkMemory[itemId] = nil
				local junkMemory = PopulateJunkMemory()
				UpdateJunkMemoryList(JunkMemoryWindow.list, junkMemory, 1)
				for slotIndex = 0, GetBagSize(BAG_BACKPACK) do
					if itemId == GetItemId(BAG_BACKPACK, slotIndex) then
						SetItemIsJunk(BAG_BACKPACK, slotIndex, false)
					end
				end
			end)
			AddMenuItem("Link in Chat", function()
				local chatLink = itemLink:gsub("|H0", "|H1")
				ZO_LinkHandler_InsertLink(chatLink)
			end)
			ShowMenu(rowControl)
		end
	end)
end
--ZO_SharedInventoryManager:ClearNewStatus(bagId, slotIndex)--ITEMTYPE_CONTAINER_STACKABLE--SPECIALIZED_ITEMTYPE_CONTAINER_STACKABLE
local function JunkManager(eventCode, bagId, slotIndex, isNewItem, soundCategory, reason, stackChange, byCharacterName, byDisplayName, isLastUpdate, bonusDropSource)
	local itemId = GetItemId(bagId, slotIndex)
	local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
	local itemType, specialType = GetItemType(bagId, slotIndex)
	local itemTrait = GetItemTraitInformation(bagId, slotIndex)
	local itemValue = GetItemSellValueWithBonuses(bagId, slotIndex)
	local isCrafted = (IsItemLinkCrafted(itemLink) and (itemType ~= ITEMTYPE_BLACKSMITHING_MATERIAL and
		itemType ~= ITEMTYPE_CLOTHIER_MATERIAL and itemType ~= ITEMTYPE_WOODWORKING_MATERIAL and
			itemType ~= ITEMTYPE_JEWELRYCRAFTING_MATERIAL and itemType ~= ITEMTYPE_ENCHANTING_RUNE_ASPECT and
				itemType ~= ITEMTYPE_ENCHANTING_RUNE_ESSENCE and itemType ~= ITEMTYPE_ENCHANTING_RUNE_POTENCY))
	local isTrash = (itemType == ITEMTYPE_TRASH or itemTrait == ITEM_TRAIT_INFORMATION_ORNATE or
		(itemType == ITEMTYPE_COLLECTIBLE and specialType == SPECIALIZED_ITEMTYPE_COLLECTIBLE_MONSTER_TROPHY) or
			(itemType == ITEMTYPE_COLLECTIBLE and specialType == SPECIALIZED_ITEMTYPE_COLLECTIBLE_RARE_FISH) or
				(RD.acctVars.junkIntricates and itemTrait == ITEM_TRAIT_INFORMATION_INTRICATE) or
					(RD.acctVars.junkTreasures and itemType == ITEMTYPE_TREASURE and itemValue > 0) or
						(RD.acctVars.junkStolen and IsItemStolen(bagId, slotIndex)) or
							(RD.acctVars.junkMaps and (itemType == ITEMTYPE_TROPHY and specialType == SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP and not CanItemBeUsedToLearn(bagId, slotIndex))) or
								(RD.acctVars.junkKnownScripts and (itemType == ITEMTYPE_CRAFTED_ABILITY_SCRIPT and IsItemBound(bagId, slotIndex) and not IsKnowledgeUnknown(itemLink))))
	if RD.acctVars.destroyLQStolen and IsItemStolen(bagId, slotIndex) and GetItemSellValueWithBonuses(bagId, slotIndex) >= 100 then
		local stolenValue = 0
		for slotIndex = 0, GetBagSize(bagId) do
			if IsItemStolen(bagId, slotIndex) and GetItemSellValueWithBonuses(bagId, slotIndex) >= 100 then
				stolenValue = (stolenValue + (GetItemSellValueWithBonuses(bagId, slotIndex) * GetSlotStackSize(bagId, slotIndex)) * ((GetTotalFenceHagglingBonus() + 100) / 100))
			end
		end
		if stolenValue > 0 then
			df(RD_LOGO .. LTRED_HEX .. "*PREMIUM EXPORTS*: |r" .. GOLD_ICON .. tostring(ZO_LocalizeDecimalNumber(stolenValue))
				.. " (+" .. tostring(GetItemSellValueWithBonuses(bagId, slotIndex) * ((GetTotalFenceHagglingBonus() + 100) / 100)) .. ")")
		end
	end
	if not IsItemJunk(bagId, slotIndex) and (RD.junkMemory[itemId] ~= nil or isTrash) and not IsItemPlayerLocked(bagId, slotIndex) then
		if isCrafted then RD.junkMemory[itemId] = nil return end--<< Cleanup
		if isTrash and not IsItemStolen(bagId, slotIndex) then RD.junkMemory[itemId] = nil end--<< Cleanup
		if RD.acctVars.destroyLQStolen and IsItemStolen(bagId, slotIndex) and GetItemLinkDisplayQuality(itemLink) <= 1 and
			(GetItemSellValueWithBonuses(bagId, slotIndex) < 60 and not LOOT_TABLE[itemId]) then
				DestroyItem(bagId, slotIndex)
				if not RD.acctVars.junkSilentMode then df(RD_LOGO .. LTRED_HEX .. "Destroying: |r" .. itemLink) end
		elseif RD.acctVars.destroyUnsellable and RD.junkMemory[itemId] ~= nil and
			GetItemSellInformation(bagId, slotIndex) == ITEM_SELL_INFORMATION_CANNOT_SELL then
				DestroyItem(bagId, slotIndex)
				if not RD.acctVars.junkSilentMode then df(RD_LOGO .. LTRED_HEX .. "Destroying: |r" .. itemLink) end
		else
			SetItemIsJunk(bagId, slotIndex, true)
			if not RD.acctVars.junkSilentMode then df(RD_LOGO .. "Moved " .. itemLink .. " to junk!") end
		end
	end
end

local function MarkPermJunkMenu(inventorySlot, slotActions)
	local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)
	local itemId = GetItemId(bagId, slotIndex)
	local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
	local itemType, specialType = GetItemType(bagId, slotIndex)
	local itemTrait = GetItemTraitInformation(bagId, slotIndex)
	local itemValue = GetItemSellValueWithBonuses(bagId, slotIndex)
	local isCrafted = (IsItemLinkCrafted(itemLink) and (itemType ~= ITEMTYPE_BLACKSMITHING_MATERIAL and
		itemType ~= ITEMTYPE_CLOTHIER_MATERIAL and itemType ~= ITEMTYPE_WOODWORKING_MATERIAL and
			itemType ~= ITEMTYPE_JEWELRYCRAFTING_MATERIAL and itemType ~= ITEMTYPE_ENCHANTING_RUNE_ASPECT and
				itemType ~= ITEMTYPE_ENCHANTING_RUNE_ESSENCE and itemType ~= ITEMTYPE_ENCHANTING_RUNE_POTENCY))
	local isTrash = (itemType == ITEMTYPE_TRASH or itemTrait == ITEM_TRAIT_INFORMATION_ORNATE or
		(itemType == ITEMTYPE_COLLECTIBLE and specialType == SPECIALIZED_ITEMTYPE_COLLECTIBLE_MONSTER_TROPHY) or
			(itemType == ITEMTYPE_COLLECTIBLE and specialType == SPECIALIZED_ITEMTYPE_COLLECTIBLE_RARE_FISH) or
				(RD.acctVars.junkIntricates and itemTrait == ITEM_TRAIT_INFORMATION_INTRICATE) or
					(RD.acctVars.junkTreasures and itemType == ITEMTYPE_TREASURE and itemValue > 0) or
						(RD.acctVars.junkStolen and IsItemStolen(bagId, slotIndex)) or
							(RD.acctVars.junkMaps and (itemType == ITEMTYPE_TROPHY and specialType == SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP and not CanItemBeUsedToLearn(bagId, slotIndex))) or
								(RD.acctVars.junkKnownScripts and (itemType == ITEMTYPE_CRAFTED_ABILITY_SCRIPT and IsItemBound(bagId, slotIndex) and not IsKnowledgeUnknown(itemLink))))
	if IsItemJunk(bagId, slotIndex) or IsItemPlayerLocked(bagId, slotIndex) or bagId ~= BAG_BACKPACK or not CanItemBeMarkedAsJunk(bagId, slotIndex) or RD.junkMemory[itemId] ~= nil or isCrafted or isTrash then return end
	AddCustomMenuItem("Mark Perm Junk", function() RD.junkMemory[itemId] = itemLink
		SetItemIsJunk(bagId, slotIndex, true) df(RD_LOGO .. "Added " .. itemLink .. " to junk memory!")
			local junkMemory = PopulateJunkMemory() UpdateJunkMemoryList(JunkMemoryWindow.list, junkMemory, 1) end)
end

local function UnMarkPermJunkMenu(inventorySlot, slotActions)
	local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)
	local itemId = GetItemId(bagId, slotIndex)
	local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
	local itemType, specialType = GetItemType(bagId, slotIndex)
	local itemTrait = GetItemTraitInformation(bagId, slotIndex)
	local itemValue = GetItemSellValueWithBonuses(bagId, slotIndex)
	local isCrafted = (IsItemLinkCrafted(itemLink) and (itemType ~= ITEMTYPE_BLACKSMITHING_MATERIAL and
		itemType ~= ITEMTYPE_CLOTHIER_MATERIAL and itemType ~= ITEMTYPE_WOODWORKING_MATERIAL and
			itemType ~= ITEMTYPE_JEWELRYCRAFTING_MATERIAL and itemType ~= ITEMTYPE_ENCHANTING_RUNE_ASPECT and
				itemType ~= ITEMTYPE_ENCHANTING_RUNE_ESSENCE and itemType ~= ITEMTYPE_ENCHANTING_RUNE_POTENCY))
	local isTrash = (itemType == ITEMTYPE_TRASH or itemTrait == ITEM_TRAIT_INFORMATION_ORNATE or
		(itemType == ITEMTYPE_COLLECTIBLE and specialType == SPECIALIZED_ITEMTYPE_COLLECTIBLE_MONSTER_TROPHY) or
			(itemType == ITEMTYPE_COLLECTIBLE and specialType == SPECIALIZED_ITEMTYPE_COLLECTIBLE_RARE_FISH) or
				(RD.acctVars.junkIntricates and itemTrait == ITEM_TRAIT_INFORMATION_INTRICATE) or
					(RD.acctVars.junkTreasures and itemType == ITEMTYPE_TREASURE and itemValue > 0) or
						(RD.acctVars.junkStolen and IsItemStolen(bagId, slotIndex)) or
							(RD.acctVars.junkMaps and (itemType == ITEMTYPE_TROPHY and specialType == SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP and not CanItemBeUsedToLearn(bagId, slotIndex))) or
								(RD.acctVars.junkKnownScripts and (itemType == ITEMTYPE_CRAFTED_ABILITY_SCRIPT and IsItemBound(bagId, slotIndex) and not IsKnowledgeUnknown(itemLink))))
	if not IsItemJunk(bagId, slotIndex) or bagId ~= BAG_BACKPACK or RD.junkMemory[itemId] == nil or isCrafted or isTrash then return end
	AddCustomMenuItem("UnMark Perm Junk", function() RD.junkMemory[itemId] = nil
		SetItemIsJunk(bagId, slotIndex, false) df(RD_LOGO .. "Removed " .. itemLink .. " from junk memory!")
			local junkMemory = PopulateJunkMemory() UpdateJunkMemoryList(JunkMemoryWindow.list, junkMemory, 1) end)
end

local function AutoSellRepair()
	local junkValue = 0
	if HasAnyJunk(BAG_BACKPACK, true) then
		for slotIndex = 1, GetNumBagUsedSlots(BAG_BACKPACK) do
			if IsItemJunk(BAG_BACKPACK, slotIndex) and not IsItemStolen(BAG_BACKPACK, slotIndex) then
				junkValue = junkValue + (GetItemSellValueWithBonuses(BAG_BACKPACK, slotIndex) * GetSlotStackSize(BAG_BACKPACK, slotIndex))
			end
		end
		if junkValue > 0 then
			df(RD_LOGO .. "All junk sold for" .. GOLD_ICON .. ZO_LocalizeDecimalNumber(junkValue))
		end
		SellAllJunk()
	end
	local repairCost = GetRepairAllCost()
	if not CanStoreRepair() then return end
	if repairCost > 0 and repairCost < GetCurrentMoney() then
		df(RD_LOGO .. "All items repaired for" .. GOLD_ICON .. ZO_LocalizeDecimalNumber(repairCost))
		RepairAll()
	elseif repairCost > 0 and repairCost > GetCurrentMoney() then
		ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "Insufficient gold for repairs.")
	end
end

local function JunkManagerToggle(toggle)
	if toggle then
		RD.acctVars.junkManager = toggle
		local tertiary = LCM.CATEGORY_TERTIARY
		LCM:RegisterContextMenu(MarkPermJunkMenu, tertiary)
		LCM:RegisterContextMenu(UnMarkPermJunkMenu, tertiary)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_JunkManager", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, JunkManager)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_JunkManager", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_JunkManager", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_IS_NEW_ITEM, true)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AutoSellRepair", EVENT_OPEN_STORE, AutoSellRepair)
	else
		RD.acctVars.junkManager = toggle
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_JunkManager", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_AutoSellRepair", EVENT_OPEN_STORE)
		ReloadUI()
	end
end
---------------------------------------------
------ LOOT MANAGER AND PRICING --
---------------------------------------------
--EVENT_CURRENCY_UPDATE (*[CurrencyType|#CurrencyType]* _currencyType_, *[CurrencyLocation|#CurrencyLocation]* _currencyLocation_, *integer* _newAmount_, *integer* _oldAmount_, *[CurrencyChangeReason|#CurrencyChangeReason]* _reason_, *integer* _reasonSupplementaryInfo_)
local CURRENCY_TYPE = {
	--[CURT_ALLIANCE_POINTS] = true,
	[CURT_ARCHIVAL_FORTUNES] = true,
	[CURT_CROWNS] = true,
	[CURT_CROWN_GEMS] = true,
	[CURT_IMPERIAL_FRAGMENTS] = true,
	[CURT_MONEY] = true,
	--[CURT_NONE] = true,
	[CURT_SEALS] = true,
	[CURT_STYLE_STONES] = true,
	--[CURT_TELVAR_STONES] = true,
	[CURT_TOME_CHALLENGE_REROLLS] = true,
	[CURT_TOME_POINTS] = true,
	[CURT_TOME_POINT_CACHES] = true,
	[CURT_TOME_TOKENS] = true,
	[CURT_TRADE_BARS] = true,
	[CURT_TRANSMUTE_CRYSTALS] = true,
	[CURT_UNDAUNTED_CRESTS] = true,
	[CURT_UNDAUNTED_KEYS] = true,
	[CURT_WRIT_VOUCHERS] = true,
}

local CURRENCY_REASON = {
	[CURRENCY_CHANGE_REASON_LOOT] = true,
	[CURRENCY_CHANGE_REASON_LOOT_CURRENCY_CONTAINER] = true,
	[CURRENCY_CHANGE_REASON_LOOT_STOLEN] = true,
	[CURRENCY_CHANGE_REASON_REWARD] = true,
	[CURRENCY_CHANGE_REASON_QUESTREWARD] = true,
	[CURRENCY_CHANGE_REASON_TRIBUTE] = true,
}
--and currencyLocation == CURRENCY_LOCATION_CHARACTER then
local function CurrencyUpdate(eventCode, currencyType, location, newAmount, oldAmount, changeReason, suppInfo)
	if RD.acctVars.showCurrency and CURRENCY_REASON[changeReason] and CURRENCY_TYPE[currencyType] then
		local amount = newAmount - oldAmount
		df(RD_LOGO .. GetCurrencyName(currencyType) .. " x " .. ZO_LocalizeDecimalNumber(amount))
	end
end

local function LootManager(eventCode, receivedBy, itemLink, quantity, _, lootType, isSelf, isPickpocket, questItemIcon, itemId, isStolen)
	local itemType, specialType = GetItemLinkItemType(itemLink)
	local _, _, _, equipType, itemStyleId = GetItemLinkInfo(itemLink)
	local leadHeader = ""
	local needHeader = IsKnowledgeUnknown(itemLink) or ""
	if (itemType == ITEMTYPE_ARMOR or itemType == ITEMTYPE_WEAPON) and not (GetItemLinkSetInfo(itemLink, false) or GetItemStyleName(itemStyleId) == (nil or "")) then return end
	if (GetItemLinkDisplayQuality(itemLink) >= RD.acctVars.lootQuality and itemType ~= ITEMTYPE_TRASH and itemType ~= ITEMTYPE_TREASURE and itemType ~= ITEMTYPE_SOUL_GEM)--(itemType == ITEMTYPE_TREASURE and isStolen)
	or (lootType == LOOT_TYPE_ANTIQUITY_LEAD) or (LOOT_TABLE[itemId]) or needHeader ~= "" then
		local traitType, traitDesc = GetItemLinkTraitInfo(itemLink)
		local traitName = ""
		if lootType == LOOT_TYPE_ANTIQUITY_LEAD then leadHeader = "LEAD: " end
		if traitType ~= 0 then traitName = (LTGREY_HEX .. "[" .. string.lower(GetString("SI_ITEMTRAITTYPE", traitType)) .. "]|r") end
		if quantity > 1 then quantity = (" x " .. quantity) else quantity = "" end
		if isSelf then receivedBy = "" else receivedBy = (" --> " .. ZO_LinkHandler_CreatePlayerLink(zo_strformat("<<1>>", receivedBy))) end
		df(RD_LOGO .. leadHeader .. needHeader .. itemLink .. traitName .. quantity .. receivedBy)
	end
end
--local zone = GetAntiquityZoneId(antiquityId)
local function TooltipLeadInfo(control, slot)
	local lootId = GetLootItemInfo(slot)--slot.lootId?
	local antiquityId = GetStoreEntryAntiquityId(slot)
	if lootId ~= 0 then
		antiquityId = GetLootAntiquityLeadId(lootId)
	end
	if not antiquityId or antiquityId == 0 then return end
	local r, g, b = ZO_TOOLTIP_DEFAULT_COLOR:UnpackRGB()
	local numAcquired, numEntries = GetNumAntiquityLoreEntriesAcquired(antiquityId), GetNumAntiquityLoreEntries(antiquityId)
	if numAcquired > 0 or DoesAntiquityHaveLead(antiquityId) then
		control:AddLine("")
		ZO_Tooltip_AddDivider(control)
		control:AddLine(("Collected: " .. tostring(numAcquired) .. " / " .. tostring(numEntries)), "ZoFontWinH4", r, g, b)
	else
		control:AddLine("")
		control:AddLine(GREEN_HEX .. "Use to add to your codex library.|r")
		ZO_Tooltip_AddDivider(control)
		control:AddLine(("Collected: " .. tostring(numAcquired) .. " / " .. tostring(numEntries)), "ZoFontWinH4", r, g, b)
	end
end
--STORE_WINDOW:RefreshCurrency()
--STORE_WINDOW:GetStoreItems()
--STORE_WINDOW:UpdateList()
--STORE_WINDOW:InitializeStore()
--zo_callLater(function() ZO_ScrollList_Commit(STORE_WINDOW.list) end, 500)
local function RefreshStore()
	if not STORE_FRAGMENT:IsHidden() then
		ZO_ScrollList_Commit(STORE_WINDOW.list)
		return
	end
end
--local statusControl = control:GetNamedChild("StatusTexture")--("StatusIcon")--("Status")
--if not statusControl then return end
--df(nameText .. " - " .. tostring(statusControl:IsHidden()))--statusControl:SetHidden(true)
--local RDPrice = ((ttcPriceData.Avg + (ttcPriceData.SaleAvg or ttcPriceData.Avg)) / 2)--<< UNUSED
--local nameText = string.gsub(nameControl:GetText(), "%(%+%)", "")
--local originalPrice = SellPriceControl:GetText()
local function NeedsAndPrice(control, slot)
	local itemData = control.dataEntry and control.dataEntry.data
	local bagId = itemData.bagId
	local slotIndex = itemData.slotIndex
	local itemLink = GetItemLink(bagId, slotIndex)
	if not bagId then itemLink = itemData.itemLink or GetStoreItemLink(slot.slotIndex) end
	if slot.lootId then
		local lootID = slot.lootId
		itemLink = GetLootItemLink(lootID)
	end
	if not itemLink then return end
	local itemId = GetItemLinkItemId(itemLink)
	local itemType, specialType = GetItemLinkItemType(itemLink)
	local nameControl = control:GetNamedChild("Name")
	if not nameControl then return end
	local nameText = nameControl:GetText()
	if RD.acctVars.lootManager then
		local itemNeeded = IsKnowledgeUnknown(itemLink)
		if itemNeeded then nameControl:SetText(itemNeeded .. nameText) end
	end
	if slot.lootId or STORE_FRAGMENT:IsShowing() then return end
	if bagId and (IsItemBound(bagId, slotIndex) or IsItemBoPAndTradeable(bagId, slotIndex)) then return end
	if not TTC then return end
	local SellPriceControl = control:GetNamedChild("SellPriceText") or control:GetNamedChild("SellPrice")
	if not SellPriceControl then return end
	local ttcPriceData = TamrielTradeCentrePrice:GetPriceInfo(itemLink)
	if not ttcPriceData then return end
	local TTCPrice = ttcPriceData[RD.acctVars.ttcPricing] or ttcPriceData.Avg
	local TTCStackPrice = (TTCPrice * itemData.stackCount)
	if itemData.purchasePrice and RD.acctVars.traderEnhance then
		if itemData.stackCount > 1 and TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
			if itemData.purchasePrice > (TTCStackPrice * 1.2) then
				SellPriceControl:SetText(LTRED_HEX .. ZO_LocalizeDecimalNumber(itemData.purchasePrice) .. "|r" .. GOLD_ICON .. "\n@ " .. ZO_LocalizeDecimalNumber(zo_roundToNearest((tonumber(itemData.purchasePrice) / tonumber(itemData.stackCount)), 1)))
			else
				SellPriceControl:SetText(ZO_LocalizeDecimalNumber(itemData.purchasePrice) .. GOLD_ICON .. "\n@ " .. ZO_LocalizeDecimalNumber(zo_roundToNearest((tonumber(itemData.purchasePrice) / tonumber(itemData.stackCount)), 1)))
			end
		elseif itemData.purchasePrice > (TTCStackPrice * 1.2) then
			SellPriceControl:SetText(LTRED_HEX .. ZO_LocalizeDecimalNumber(itemData.purchasePrice) .. "|r" .. GOLD_ICON)
		elseif itemData.purchasePrice < (TTCStackPrice * 0.95) and TRADING_HOUSE:GetCurrentMode() ~= ZO_TRADING_HOUSE_MODE_LISTINGS then
			SellPriceControl:SetText(LTGREEN_HEX .. ZO_LocalizeDecimalNumber(itemData.purchasePrice) .. "|r" .. GOLD_ICON)
		end
	elseif TRADING_HOUSE:GetCurrentMode() ~= ZO_TRADING_HOUSE_MODE_BROWSE and TRADING_HOUSE:GetCurrentMode() ~= ZO_TRADING_HOUSE_MODE_LISTINGS then
		if itemData.stackCount > 1 then
			SellPriceControl:SetText(LTBROWN_HEX .. ZO_LocalizeDecimalNumber(zo_roundToNearest(TTCStackPrice, 1)) .. GOLD_ICON .. "\n@ " .. ZO_LocalizeDecimalNumber(zo_roundToNearest(TTCPrice, 1)) .. "|r")
		else
			SellPriceControl:SetText(LTBROWN_HEX .. ZO_LocalizeDecimalNumber(zo_roundToNearest(TTCStackPrice, 1)) .. "|r" .. GOLD_ICON)
		end
	end
end

local function LootManagerToggle(toggle)
	if toggle then
		RD.acctVars.lootManager = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_LootManager", EVENT_LOOT_RECEIVED, LootManager)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_LootManager", EVENT_CURRENCY_UPDATE, CurrencyUpdate)
		ZO_PostHook(ItemTooltip, "SetStoreItem", TooltipLeadInfo)
		ZO_PostHook(ItemTooltip, "SetLootItem", TooltipLeadInfo)
		--ZO_PostHook(ItemTooltip, "SetBagItem", function(control, bagId, slotIndex)
			--ZO_Tooltip_AddDivider(ItemTooltip)
		--end)
		for _, i in pairs(PLAYER_INVENTORY.inventories) do
			local ListView = i.listView
			if ListView and ListView.dataTypes and ListView.dataTypes[1] and ListView:GetName() ~= "ZO_PlayerInventoryQuest" then
				local DataType = ListView.dataTypes[1]
				SecurePostHook(DataType, 'setupCallback', function(control, slot)
					if SCENE_MANAGER:GetCurrentScene() ~= STABLES_SCENE then
						NeedsAndPrice(control, slot)
					end
				end)
			end
		end
		--deconstruction (assistant)
		SecurePostHook(ZO_UniversalDeconstructionTopLevel_KeyboardPanelInventoryBackpack.dataTypes[1], "setupCallback", function(control, slot)
			NeedsAndPrice(control, slot)
		end)
		--deconstruction (crafting stations)
		SecurePostHook(ZO_SmithingTopLevelDeconstructionPanelInventoryBackpack.dataTypes[1], "setupCallback", function(control, slot)
			NeedsAndPrice(control, slot)
		end)
		--refinement (crafting stations)
		SecurePostHook(ZO_SmithingTopLevelRefinementPanelInventoryBackpack.dataTypes[1], "setupCallback", function(control, slot)
			NeedsAndPrice(control, slot)
		end)
		--improvement (crafting stations)
		SecurePostHook(ZO_SmithingTopLevelImprovementPanelInventoryBackpack.dataTypes[1], "setupCallback", function(control, slot)
			NeedsAndPrice(control, slot)
		end)
		--enchanting (crafting stations)
		SecurePostHook(ZO_EnchantingTopLevelInventoryBackpack.dataTypes[1], "setupCallback", function(control, slot)
			NeedsAndPrice(control, slot)
		end)
		--loot window
		SecurePostHook(ZO_LootAlphaContainerList.dataTypes[1], "setupCallback", function(control, slot)
			NeedsAndPrice(control, slot)
		end)
		--Trade window
		--SecurePostHook(TRADE, "AddItemToTrade", OnAddItemToTrade)
		--SecurePostHook(ZO_TradeWindow, "InitializeSlot", function(self, who, tradeIndex, name, icon, stackCount, displayQuality)
			--if who == TRADE_ME then
				--df("BYE")
			--elseif who == TRADE_THEM then
				--df("HI")
			--end
		--end)
		--Store window
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CollectionUpdate", EVENT_COLLECTION_UPDATED, RefreshStore)
		SecurePostHook(ZO_StoreManager, "SetUpBuySlot", function(self, control, slot)
			NeedsAndPrice(control, slot)
		end)
		SecurePostHook(TRADING_HOUSE, "OpenTradingHouse", function()
			if not TRADER_HOOK then
				TRADER_HOOK = true
				local oldSearch = ZO_ScrollList_GetDataTypeTable(ZO_TradingHouseBrowseItemsRightPaneSearchResults, 1).setupCallback
				local oldListing = ZO_ScrollList_GetDataTypeTable(ZO_TradingHousePostedItemsList, 2).setupCallback
					ZO_ScrollList_GetDataTypeTable(ZO_TradingHouseBrowseItemsRightPaneSearchResults, 1).setupCallback = function(control, slot)
						oldSearch(control, slot) NeedsAndPrice(control, slot) end
					ZO_ScrollList_GetDataTypeTable(ZO_TradingHousePostedItemsList, 2).setupCallback = function(control, slot)
						oldListing(control, slot) NeedsAndPrice(control, slot) end
			end
		end)
		ReloadUI()
	else
		RD.acctVars.lootManager = toggle
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_LootManager", EVENT_LOOT_RECEIVED)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_LootManager", EVENT_CURRENCY_UPDATE)
		ReloadUI()
	end
end
---------------------------------------------
-------- TRADER ENHANCE --
---------------------------------------------
--ZO_MenuBar_SelectDescriptor(TRADING_HOUSE.menuBar, ZO_TRADING_HOUSE_MODE_BROWSE, true, true)
--CanSellOnTradingHouse(guildId)--HasTradingHouseListings()--ZO_TRADING_HOUSE_MODE_BROWSE--ZO_TRADING_HOUSE_MODE_SELL--ZO_TRADING_HOUSE_MODE_LISTINGS
local function GetTotalListingsValue()
	local total = 0
	for i = 1, GetTradingHouseListingCounts() do
		local icon, itemName, displayQuality, stackCount, sellerName, timeRemaining, salePrice, currencyType, itemUniqueId, salePricePerUnit = GetTradingHouseListingItemInfo(i)
		total = total + salePrice
	end
	return total
end

local function CycleTradingGuilds()
	if SCENE_MANAGER:GetCurrentScene() == TRADING_HOUSE_SCENE and GetNumTradingHouseGuilds() > 1 then
		local currentId = GetSelectedTradingHouseGuildId()
		local numGuilds = GetNumTradingHouseGuilds()
		local nextIndex = 1
		for i = 1, numGuilds do
			local guildId = GetTradingHouseGuildDetails(i)
			if guildId == currentId then
				nextIndex = (i % numGuilds) + 1
				break
			end
		end
		local nextGuildId = GetTradingHouseGuildDetails(nextIndex)
		SelectTradingHouseGuildId(nextGuildId)
		if not CanSellOnTradingHouse(GetCurrentTradingHouseGuildDetails()) and not HasTradingHouseListings() then CycleTradingGuilds() return end
		if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_BROWSE then
			zo_callLater(function() if TRADING_HOUSE_SEARCH:CanDoCommonOperation() then TRADING_HOUSE_SEARCH:DoSearch() end end, BASE_DELAY)-- + GetTradingHouseCooldownRemaining())
		end
	end
end

local function TraderEnhanceToggle(toggle)
	if toggle then
		RD.acctVars.traderEnhance = toggle
		ZO_TradingHouseTitleLabel:SetMouseEnabled(true)
		ZO_TradingHouseTitleLabel:SetHandler("OnMouseUp", function(self, mouseButton, upInside)
			if upInside then
				PlaySound("Click")
				CycleTradingGuilds()
			end
		end)
		ZO_TradingHouseTitleLabel:SetHandler("OnMouseEnter", function(self)
			InitializeTooltip(InformationTooltip, self, BOTTOM, 0, 0)
			SetTooltipText(InformationTooltip, "CLICK TO CYCLE TRADING GUILDS")
		end)
		ZO_TradingHouseTitleLabel:SetHandler("OnMouseExit", function(self)
			ClearTooltip(InformationTooltip)
		end)
		SecurePostHook(TRADING_HOUSE, "SetCurrentMode", function(self, mode)
			if mode == ZO_TRADING_HOUSE_MODE_LISTINGS then
				zo_callLater(function()
					if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
						TraderSalesTotal.label:SetText(ZO_LocalizeDecimalNumber(GetTotalListingsValue()) .. " " .. GOLD_ICON .. " TOTAL")
						TraderSalesTotal:SetAlpha(1)
					end
				end, BASE_DELAY)
			else
				TraderSalesTotal:SetAlpha(0)
			end
		end)
		SecurePostHook(TRADING_HOUSE, "UpdateForGuildChange", function()
			local count, countmax = GetTradingHouseListingCounts()
			TraderListingCounter.label:SetText("Listings " .. tostring(count) .. " of " .. tostring(countmax))
			if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
				zo_callLater(function()
					if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
						TraderSalesTotal.label:SetText(ZO_LocalizeDecimalNumber(GetTotalListingsValue()) .. " " .. GOLD_ICON .. " TOTAL")
						TraderSalesTotal:SetAlpha(1)
					end
				end, BASE_DELAY)
			else
				TraderSalesTotal:SetAlpha(0)
			end
		end)
		SecurePostHook(TRADING_HOUSE, "OnResponseReceived", function(responseType, result)
			if result == TRADING_HOUSE_RESULT_POST_PENDING or result == TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING then
				local count, countmax = GetTradingHouseListingCounts()
				TraderListingCounter.label:SetText("Listings " .. tostring(count) .. " of " .. tostring(countmax))
				if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
					zo_callLater(function()
						if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
							TraderSalesTotal.label:SetText(ZO_LocalizeDecimalNumber(GetTotalListingsValue()) .. " " .. GOLD_ICON .. " TOTAL")
							TraderSalesTotal:SetAlpha(1)
						end
					end, BASE_DELAY)
				else
					TraderSalesTotal:SetAlpha(0)
				end
			end
		end)
		SecurePostHook(TRADING_HOUSE, "OnPendingPostItemUpdated", function(tradingHouse, slotId, isPending)
			if not isPending or not slotId or not TTC then return end
			local itemLink = GetItemLink(BAG_BACKPACK, slotId)
			if not itemLink or itemLink == "" then return end
			local priceInfo = TamrielTradeCentrePrice:GetPriceInfo(itemLink)
			if not priceInfo then return end
			local unitPrice = priceInfo[RD.acctVars.ttcPricing] or priceInfo.Avg
			if not unitPrice or unitPrice <= 0 then return end
			local stackCount = GetSlotStackSize(BAG_BACKPACK, slotId)
			local finalPrice = math.max(99, math.floor(((unitPrice * stackCount) + 1) / 100) * 100 - 1)
			TRADING_HOUSE:SetPendingPostPrice(finalPrice)
		end)
		SecurePostHook(TRADING_HOUSE, "OpenTradingHouse", function()
			zo_callLater(function() if TRADING_HOUSE_SEARCH:CanDoCommonOperation() then TRADING_HOUSE_SEARCH:DoSearch() end end, BASE_DELAY)
		end)
	else
		RD.acctVars.traderEnhance = toggle
		ReloadUI()
	end
end
---------------------------------------------
-------- AP, VET & TELVAR LOG TO CHAT --
---------------------------------------------
local function OutputAVPData()
	local dataReady = AVP_DATA.apGain > RD.acctVars.minimumAVT or
		AVP_DATA.telvDiff > RD.acctVars.minimumAVT or AVP_DATA.telvDiff < -RD.acctVars.minimumAVT or
			AVP_DATA.vetGain > RD.acctVars.minimumAVT
	local fText = ""
	local tickReason = "Reward: "
	if dataReady and AVP_DATA.apGain ~= 0 then
		if TICK_REASON and REASON_INFO and TICK_REASON == CURRENCY_CHANGE_REASON_OFFENSIVE_KEEP_REWARD then
			tickReason = (GetKeepName(REASON_INFO) .. " Capture: ")
		elseif TICK_REASON and REASON_INFO and TICK_REASON == CURRENCY_CHANGE_REASON_DEFENSIVE_KEEP_REWARD then
			tickReason = (GetKeepName(REASON_INFO) .. " Defence: ")
		end
		tickReason = tickReason:gsub("Castle ", ""):gsub("Fort ", ""):gsub(" Keep", ""):gsub(" Outpost", ""):gsub(" District", "")
		fText = (RD_LOGO .. tickReason .. AP_ICON .. AP_HEX .. ZO_LocalizeDecimalNumber(AVP_DATA.apGain) .. "|r")
	end
	if dataReady and AVP_DATA.telvDiff ~= 0 then
		if fText == "" then
			if AVP_DATA.telvDiff > 0 then
				fText = (RD_LOGO .. tickReason .. TELVAR_ICON .. TELV_HEX .. ZO_LocalizeDecimalNumber(AVP_DATA.telvDiff) .. "|r")
			else
				fText = (RD_LOGO .. tickReason .. TELVAR_ICON .. LTRED_HEX .. ZO_LocalizeDecimalNumber(AVP_DATA.telvDiff) .. "|r")
			end
		else
			if AVP_DATA.telvDiff > 0 then
				fText = (fText .. " " .. TELVAR_ICON .. TELV_HEX .. ZO_LocalizeDecimalNumber(AVP_DATA.telvDiff) .. "|r")
			else
				fText = (fText .. " " .. TELVAR_ICON .. LTRED_HEX .. ZO_LocalizeDecimalNumber(AVP_DATA.telvDiff) .. "|r")
			end
		end
	end
	if dataReady and AVP_DATA.vetGain ~= 0 then
		local trackType = REWARD_TRACK_TYPE_AVA_VETERANCY
		local _, currTierIndex, currProgress = GetInfoForRewardTrack(trackType, GetActiveReferenceTrackIdsForRewardTrackType(trackType))
		local rewardTrackId = GetRewardTrackIdFromReferenceTrackId(trackType, GetActiveReferenceTrackIdsForRewardTrackType(trackType))
		local totalNeeded = GetTotalProgressAtRewardTrackTier(rewardTrackId, currTierIndex)
		local percent = (currProgress / totalNeeded) * 100
		if fText == "" then
			if percent > 100 then percent = percent - (math.floor(percent / 100) * 100) end
			fText = (RD_LOGO .. tickReason .. VETERANCY_ICON .. LTGREY_HEX .. zo_roundToNearest(percent, 0.01) .. "%%|r")
		else
			if percent > 100 then percent = percent - (math.floor(percent / 100) * 100) end
			fText = (fText .. " " .. VETERANCY_ICON .. LTGREY_HEX .. zo_roundToNearest(percent, 0.01) .. "%%|r")
		end
	end
	if fText ~= "" then
		if TICK_REASON and (TICK_REASON == CURRENCY_CHANGE_REASON_OFFENSIVE_KEEP_REWARD or TICK_REASON == CURRENCY_CHANGE_REASON_DEFENSIVE_KEEP_REWARD) then
			PlaySound("Duel_Accepted")
		else
			PlaySound("AlliancePoint_Transact")
		end
		AVP_DATA.apGain = 0
		AVP_DATA.telvDiff = 0
		AVP_DATA.vetGain = 0
		TICK_REASON = nil
		REASON_INFO = nil
		df(tostring(fText))
		AVP_PROCESSING = false
	else
		AVP_DATA.apGain = 0
		AVP_DATA.telvDiff = 0
		AVP_DATA.vetGain = 0
		TICK_REASON = nil
		REASON_INFO = nil
		AVP_PROCESSING = false
	end
end
--ZO_ClearTable(AVP_DATA)--AVP_DATA.vetGain % totalNeeded == 0-----if percent > 100 then percent = percent - (math.floor(percent / 100) * 100) end
local function CollectAVPData(apGain, telvDiff, vetGain)
	if apGain then
		AVP_DATA.apGain = AVP_DATA.apGain + apGain
	end
	if telvDiff then
		AVP_DATA.telvDiff = AVP_DATA.telvDiff + telvDiff
	end
	if vetGain then
		AVP_DATA.vetGain = AVP_DATA.vetGain + vetGain
	end
	if not AVP_PROCESSING then
        AVP_PROCESSING = true
		zo_callLater(function() OutputAVPData() end, RD.acctVars.bombSens)
    end
end

local PVP_CURRENCY_REASON = {
	--AP
	[CURRENCY_CHANGE_REASON_OFFENSIVE_KEEP_REWARD] = true,
	[CURRENCY_CHANGE_REASON_DEFENSIVE_KEEP_REWARD] = true,
	--[CURRENCY_CHANGE_REASON_KEEP_REPAIR] = true,
	--[CURRENCY_CHANGE_REASON_PVP_RESURRECT] = true,
	--TELV
	--[CURRENCY_CHANGE_REASON_PVP_KILL_TRANSFER] = true,
	--[CURRENCY_CHANGE_REASON_DEATH] = true,
	--[CURRENCY_CHANGE_REASON_LOOT] = true,
	--[CURRENCY_CHANGE_REASON_LOOT_CURRENCY_CONTAINER] = true,
	--[CURRENCY_CHANGE_REASON_LOOT_STOLEN] = true,
}

local PVP_CURRENCY_IGNORE = {
	--[CURRENCY_CHANGE_REASON_TRADE] = true,
	[CURRENCY_CHANGE_REASON_BANK_DEPOSIT] = true,
	[CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL] = true,
	--[CURRENCY_CHANGE_REASON_GUILD_BANK_DEPOSIT] = true,
	--[CURRENCY_CHANGE_REASON_GUILD_BANK_WITHDRAWAL] = true,
	[CURRENCY_CHANGE_REASON_VENDOR] = true,
	[CURRENCY_CHANGE_REASON_UNKNOWN] = true,
	[CURRENCY_CHANGE_REASON_PLAYER_INIT] = true,
}
-- MIGHT NEED CACHED TO USE OLD APLOG
local function ApTelvLog(eventCode, currencyType, location, newAmount, oldAmount, reason, reasonInfo)
	if PVP_CURRENCY_IGNORE[reason] then return end
	if currencyType == CURT_ALLIANCE_POINTS then
		if PVP_CURRENCY_REASON[reason] then
			TICK_REASON = reason
			REASON_INFO = reasonInfo
		end
		local amount = newAmount - oldAmount
		CollectAVPData(amount, nil, nil)
	end
	if currencyType == CURT_TELVAR_STONES then
		--if PVP_CURRENCY_REASON[reason] then
			local diff = newAmount - oldAmount
			CollectAVPData(nil, diff, nil)
		--end
	end
end

local function VetLog(eventCode, trackType, trackId, prevTierIndex, tierIndex, newProgress)
	if trackType ~= REWARD_TRACK_TYPE_AVA_VETERANCY then return end
	local rewardTrackId = GetRewardTrackIdFromReferenceTrackId(REWARD_TRACK_TYPE_AVA_VETERANCY, GetActiveReferenceTrackIdsForRewardTrackType(REWARD_TRACK_TYPE_AVA_VETERANCY))
	local totalNeeded = GetTotalProgressAtRewardTrackTier(rewardTrackId, tierIndex)
	local vetGain = newProgress - RD.worldVars.vetProg
	if vetGain < 0 then
		local totalPrevNeeded = GetTotalProgressAtRewardTrackTier(rewardTrackId, prevTierIndex)
		vetGain = newProgress + (totalPrevNeeded - RD.worldVars.vetProg)
	end
	RD.worldVars.vetProg = newProgress
	CollectAVPData(nil, nil, vetGain)
end

local function GetLastBGModeItem(modeName)
    for i, item in ipairs(BATTLEGROUND_FINDER_KEYBOARD.filterComboBox.m_sortedItems) do
        if item.name == modeName then return item end
    end
end

local function AVTLogToggle(toggle)
	if toggle then
		RD.acctVars.avtLog = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AVT_AP_TELV", EVENT_CURRENCY_UPDATE, ApTelvLog)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AVT_VET", EVENT_REWARD_TRACK_PROGRESS_GAINED, VetLog)
		if ALPHA_LIST[USER_NAME] then--<< TESTING
			ZO_PostHook(BATTLEGROUND_FINDER_KEYBOARD.filterComboBox, 'SelectItem', function(_, item)
				if not item then return end
				if not BATTLEGROUND_FINDER_KEYBOARD.filterComboBox:IsDropdownVisible() then return end
				RD.acctVars.lastBGMode = item.name
			end)
			ZO_PostHook(BATTLEGROUND_FINDER_KEYBOARD, 'RefreshFilters', function()
				local lastBGMode = RD.acctVars.lastBGMode and GetLastBGModeItem(RD.acctVars.lastBGMode)
				if lastBGMode and lastBGMode.name ~= BATTLEGROUND_FINDER_KEYBOARD.filterComboBox:GetSelectedItemData().name and BATTLEGROUND_FINDER_KEYBOARD.fragment:IsShowing() then
					BATTLEGROUND_FINDER_KEYBOARD.filterComboBox:SelectItem(lastBGMode)
				end
			end)
		end
	else
		RD.acctVars.avtLog = toggle
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_AVT_AP_TELV", EVENT_CURRENCY_UPDATE)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_AVT_PEND", EVENT_PENDING_CURRENCY_REWARD_CACHED)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_AVT_VET", EVENT_REWARD_TRACK_PROGRESS_GAINED)
		ReloadUI()--<< TESTING
	end
end
---------------------------------------------
--------- PVP PERSONAL / GROUP KILL FEED ----GetDate() = "20231009"--GetTimeString() >= "06:00:00"
---------------------------------------------
local function PvpKillFeed(eventCode, killLoc, killDispName, killCharName, killAlliance, killRank, vicDispName, vicCharName, vicAlliance, vicRank, isKillLoc)
	if (GetUnitDisplayName('player') == killDispName or IsPlayerInGroup(killDispName)) and not isKillLoc then
		if GetUnitDisplayName('player') == killDispName then RD.acctVars.pvpKills = (RD.acctVars.pvpKills + 1) end
		PlaySound("Ability_Companion_Ultimate_Ready_Sound")
		if GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_SHOW_PVP_KILL_FEED_NOTIFICATIONS) then return end
		if GetUnitDisplayName('player') == killDispName then
			df(RD_LOGO .. LTBROWN_HEX .. "You killed " .. vicDispName .. " [K-" .. tostring(RD.acctVars.pvpKills) .. " / D-" .. tostring(RD.acctVars.pvpDeaths) .. "]|r")
		else
			df(RD_LOGO .. LTBROWN_HEX .. killDispName .. " killed " .. vicDispName .. "|r")
		end
	elseif (GetUnitDisplayName('player') == vicDispName or IsPlayerInGroup(vicDispName)) and not isKillLoc then
		if GetUnitDisplayName('player') == vicDispName then RD.acctVars.pvpDeaths = (RD.acctVars.pvpDeaths + 1) end
		if GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_SHOW_PVP_KILL_FEED_NOTIFICATIONS) then return end
		if GetUnitDisplayName('player') == vicDispName then
			df(RD_LOGO .. LTBROWN_HEX .. "Killed by " .. killDispName .. " [K-" .. tostring(RD.acctVars.pvpKills) .. " / D-" .. tostring(RD.acctVars.pvpDeaths) .. "]|r")
		else
			df(RD_LOGO .. LTBROWN_HEX .. vicDispName .. " killed by " .. killDispName .. "|r")
		end
	end
end

local function SetClearKillFeed(isSetting)
	if isSetting then
		local time = os.time()
		local t = os.date("*t", time)
		local resetTime = os.time({year = t.year, month = t.month, day = t.day, hour = t.hour, min = 0, sec = 0})
		RD.acctVars.pvpKillsReset = resetTime
		ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("PvP Kill Feed cleared and set to " .. tostring(os.date("%H:%M:%S", resetTime)) .. " daily."))
	else
		local ONE_DAY = 86400
		local time = os.time()
		local lastReset = RD.acctVars.pvpKillsReset
		local diff_secs = os.difftime(time, lastReset)
		local diff_days = diff_secs / ONE_DAY
		local whole_days = math.floor(diff_days)
		local wholedays_secs = whole_days * ONE_DAY
		RD.acctVars.pvpKillsReset = RD.acctVars.pvpKillsReset + wholedays_secs
		zo_callLater(function() df(RD_LOGO .. LTBROWN_HEX .. "PvP Kill Feed *DAILY RESET*|r") end, 7000)
	end
	RD.acctVars.pvpKills = 0
	RD.acctVars.pvpDeaths = 0
end

local function ResetKillFeed()
	RD.acctVars.pvpKillsReset = GetLastDailyReset()
	ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("PvP Kill Feed reset to default " .. tostring(os.date("%H:%M:%S", RD.acctVars.pvpKillsReset)) .. " daily."))
end

local function PvpKillFeedToggle(toggle)
	if toggle then
		RD.acctVars.pvpKillFeed = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_KillFeed", EVENT_PVP_KILL_FEED_DEATH, PvpKillFeed)
	else
		RD.acctVars.pvpKillFeed = toggle
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_KillFeed", EVENT_PVP_KILL_FEED_DEATH)
	end
end
---------------------------------------------
-------- NAMEPLATE FONT BOOST --
---------------------------------------------
local function NamePlatesToggle(toggle)
	if toggle then
		RD.acctVars.fontBoost = toggle
		SetNameplateKeyboardFont(string.format("%s|%d", "$(BOLD_FONT)", RD.acctVars.fontBoost), FONT_STYLE_SOFT_SHADOW_THIN)
	else
		RD.acctVars.fontBoost = toggle
		SetNameplateKeyboardFont(string.format("%s|%d", "$(BOLD_FONT)", "20"), FONT_STYLE_SOFT_SHADOW_THIN)
	end
end
---------------------------------------------
--------- LOCK ARMORY SAVE BUILD --
---------------------------------------------
function ArmoryUnlock()--> pre-declared local
	local armoryScene = SCENE_MANAGER:GetScene("armoryKeyboard")
	if RD.acctVars.lockArmory and armoryScene:GetState() == SCENE_SHOWN then
		if not ARMORY_KEYBOARD.keybindStripDescriptor[2].enabled then
			PlaySound("Click")
			SCENE_MANAGER:Show("hud")
			ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "Armory save temporarily enabled.")
			ARMORY_KEYBOARD.keybindStripDescriptor[2].name = ("Save Build")
			ARMORY_KEYBOARD.keybindStripDescriptor[2].enabled = true
			ArmoryLock:SetText("|t32:32:ESOUI/art/miscellaneous/unlocked_down.dds|t")
			ArmoryLock:SetHandler("OnMouseEnter", function(self)
				InitializeTooltip(InformationTooltip, self, BOTTOM, 0, 0)
				SetTooltipText(InformationTooltip, "CLICK TO LOCK")
			end)
			ArmoryLock:SetHandler("OnMouseExit", function(self)
				ClearTooltip(InformationTooltip)
			end)
		else
			PlaySound("Click")
			SCENE_MANAGER:Show("hud")
			ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "Armory save build locked.")
			ARMORY_KEYBOARD.keybindStripDescriptor[2].name = ("Save Locked")
			ARMORY_KEYBOARD.keybindStripDescriptor[2].enabled = false
			ArmoryLock:SetText("|t32:32:ESOUI/art/miscellaneous/locked_up.dds|t")
			ArmoryLock:SetHandler("OnMouseEnter", function(self)
				InitializeTooltip(InformationTooltip, self, BOTTOM, 0, 0)
				SetTooltipText(InformationTooltip, "CLICK TO UNLOCK")
			end)
			ArmoryLock:SetHandler("OnMouseExit", function(self)
				ClearTooltip(InformationTooltip)
			end)
		end
	end
end

local function LockArmoryToggle(toggle)
	if toggle then
		RD.acctVars.lockArmory = toggle
		ARMORY_KEYBOARD.keybindStripDescriptor[2].enabled = false
		ARMORY_KEYBOARD.keybindStripDescriptor[2].name = ("Save Locked")
		ArmoryLock:SetText("|t32:32:ESOUI/art/miscellaneous/locked_up.dds|t")
		ArmoryLock:SetMouseEnabled(true)
		ArmoryLock:SetAlpha(1)
	else
		RD.acctVars.lockArmory = toggle
		ARMORY_KEYBOARD.keybindStripDescriptor[2].enabled = true
		ArmoryLock:SetText("")
		ArmoryLock:SetMouseEnabled(false)
		ArmoryLock:SetAlpha(0)
	end
end
---------------------------------------------
--------- STACK ATTRIBUTE BARS --
---------------------------------------------
local function StackAttributesToggle(toggle)
	if toggle then
		RD.acctVars.stackAttributes = toggle
		ZO_PlayerAttributeHealth:SetAnchor(TOP, ZO_BuffDebuffTopLevelSelfContainer, BOTTOM, 0, 24)
		ZO_PlayerAttributeMagicka:SetAnchor(TOPRIGHT, ZO_PlayerAttributeHealth, BOTTOM, 0, 8)
		ZO_PlayerAttributeStamina:SetAnchor(TOPLEFT, ZO_PlayerAttributeHealth, BOTTOM, 0, 8)
	else
		RD.acctVars.stackAttributes = toggle
		ReloadUI()
	end
end
---------------------------------------------------------
-------- CHAT NOTIFICATIONS --
---------------------------------------------------------
--or IsFriend(fromDisplayName)
local function ChatNotify(eventCode, channelType, fromName, chatText, isCustomerService, fromDisplayName)
	if (channelType == CHAT_CHANNEL_WHISPER or channelType == CHAT_CHANNEL_PARTY or channelType == CHAT_CHANNEL_YELL) and fromDisplayName ~= USER_NAME then
		PlaySound(RD.acctVars.chatNotify)
	end
end

local function ChatNotifyToggle(toggle)
	if toggle then
		RD.acctVars.chatNotify = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_ChatNotify", EVENT_CHAT_MESSAGE_CHANNEL, ChatNotify)
		PlaySound(RD.acctVars.chatNotify)
	else
		RD.acctVars.chatNotify = toggle
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_ChatNotify", EVENT_CHAT_MESSAGE_CHANNEL)
	end
end
---------------------------------------------
-------- LOG COMPANION RAPPORT & DEATH --
---------------------------------------------
local function CompanionRapport(eventCode, companionId, prevRapport, currRapport, rapportChange)
	local companionName = zo_strformat("<<1>>", GetCompanionName(companionId))--<< Strip Genders
	df(RD_LOGO .. companionName .. " Rapport: " .. tostring(currRapport - prevRapport) .. " ( " .. tostring(currRapport) .. " / " .. tostring(GetMaximumRapport()) .. " )")
end

local function GetUnlockedAssistant()--<< TESTING
	for index = 1, GetTotalCollectiblesByCategoryType(8) do
		local collectibleID = GetCollectibleIdFromType(8, index)
		if IsCollectibleUnlocked(collectibleID) then
			return collectibleID
		end
	end
	return false
end
--HasActiveCompanion()
--HasPendingCompanion()
--HasSuppressedCompanion()
--HasBlockedCompanion()
local ASSISTANT_ID
local function CompanionReSummon()--<< TESTING
	--if HasSuppressedCompanion() then df("SURPRESSED") end
	--if HasBlockedCompanion() then df("BLOCKED") end
	if not IsUnitDeadOrReincarnating("player") and not HasPendingCompanion() then
		--df("TRY")
		UseCollectible(ASSISTANT_ID)
		return
	end
	--df("NO TRY")
end
--and IsUnitInCombat("player") then
local function CompanionDeathState(eventCode, unitTag, isDead)
	if isDead then
		local companionName = zo_strformat("<<1>>", GetUnitName(unitTag))--<< Strip Genders
		CENTER_SCREEN_ANNOUNCE:AddMessage( 0, CSA_CATEGORY_LARGE_TEXT, "Console_Game_Enter", (LTRED_HEX .. "WARNING " .. companionName .. " DIED!|r"), nil, nil, nil, nil, nil, 5000, nil)
		if ALPHA_LIST[USER_NAME] and not IsUnitDeadOrReincarnating("player") then--<< TESTING
			ASSISTANT_ID = GetUnlockedAssistant()
			if ASSISTANT_ID then
				--UseCollectible(ASSISTANT_ID)
				--zo_callLater(function() UseCollectible(ASSISTANT_ID) end, 1100)
				EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_CompRevive", 1100, CompanionReSummon)--2200
			end
		end
	end
end
--/script df(tostring(COMPANION_SUMMON_RESULT_SUMMON_REQUESTED))
local function CompanionSummonResult(eventCode, summonResult, companionId)--<< TESTING
	--df("SUMMONING COMPANION - " .. tostring(summonResult) .. " - " .. tostring(companionId))
	if summonResult == 4 or summonResult == 11 or IsUnitDeadOrReincarnating("player") then
		EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_CompRevive")
		--df("UNREGISTERED")
	end
end

local function CompanionRapportToggle(toggle)
	if toggle then
		RD.acctVars.companionRapport = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CompRapport", EVENT_COMPANION_RAPPORT_UPDATE, CompanionRapport)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CompDeath", EVENT_UNIT_DEATH_STATE_CHANGED, CompanionDeathState)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_CompDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "companion")
		if ALPHA_LIST[USER_NAME] then--<< TESTING
			EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CompSummon", EVENT_COMPANION_SUMMON_RESULT, CompanionSummonResult)
		end
	else
		RD.acctVars.companionRapport = toggle
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_CompRapport", EVENT_COMPANION_RAPPORT_UPDATE)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_CompDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
		if ALPHA_LIST[USER_NAME] then--<< TESTING
			EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_CompSummon", EVENT_COMPANION_SUMMON_RESULT)
		end
	end
end
---------------------------------------------
---------- SKIP MANY DIALOGS --
---------------------------------------------
--GetChatterOptionCount() do
--isQuestGiver = (i == 1 and choice == CHATTER_START_NEW_QUEST_BESTOWAL)
--isQuestAdvance = (i == 1 and choice == CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS)
--isQuestCompletion = (i == 1 and choice == CHATTER_START_COMPLETE_QUEST)
--isBankerNPC = (i == 3 and choice == CHATTER_START_TRADINGHOUSE)
local DIALOG_FILTER = {
	[1200] = true,--CHATTER_START_BANK
	[600] = true,--CHATTER_START_SHOP
	[3400] = true,--CHATTER_START_TRADINGHOUSE
	[4780] = true,--CHATTER_START_ARMORY
	[2900] = true,--CHATTER_START_CRAFT
	--[300] = true,--CHATTER_START_COMPLETE_QUEST
}
--df(tostring(optType)) --CHATTER_START_STABLE --AttemptForceLock()
local function SkipDialog(eventCode, optCount)
	ZO_ClearTable(SKP_DLG_TAB)
	for i = 1, optCount do
        local optStr, optType = GetChatterOption(i)
        SKP_DLG_TAB[i] = optType
	end
	if DIALOG_FILTER[SKP_DLG_TAB[1]] and (SKP_DLG_TAB[2] == nil or SKP_DLG_TAB[2] == CHATTER_START_GUILDKIOSK_BID) then
		if HasWritQuest() then
			ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "Skip dialogs disabled with active writs.")
		else
			SelectChatterOption(1)
		end
	end
end

local function SkipDialogsToggle(toggle)
	if toggle then
		RD.acctVars.skipDialogs = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Chatter", EVENT_CHATTER_BEGIN, SkipDialog)
	else
		RD.acctVars.skipDialogs = toggle
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Chatter", EVENT_CHATTER_BEGIN)
	end
end
---------------------------------------------
---------- GUILD SPAM FILTER --
---------------------------------------------
local function SpamFilterToggle(toggle)
	if toggle then
		RD.acctVars.spamFilter = toggle
		ReloadUI()
	else
		RD.acctVars.spamFilter = toggle
		ReloadUI()
	end
end
---------------------------------------------
------ AUTO ACCEPT QUEUES --
---------------------------------------------
local function AutoQueue(eventCode, queueStat)
	if queueStat ~= ACTIVITY_FINDER_STATUS_READY_CHECK then
		return
	elseif IN_PVP_ZONE then
		return
	elseif HasLFGReadyCheckNotification() then
		AcceptLFGReadyCheckNotification()
	end
end

local function PvPAutoQueue(eventCode, id, isGroup, state)
	if state == CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING then
		PlaySound("GuildRoster_Added")
		HourGlass.label:SetText("ENTERING: " .. GetCampaignName(id))
		HourGlass:SetAlpha(1)
		HourGlass.animation:PlayForward()
		ConfirmCampaignEntry(id, isGroup, true)
		zo_callLater(function()
			HourGlass:SetAlpha(0)
			HourGlass.animation:Stop()
		 end, 5000)
	end
end

local function AutoQueueToggle(toggle)
   if toggle then
		RD.acctVars.autoQueue = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AutoQueue", EVENT_ACTIVITY_FINDER_STATUS_UPDATE, AutoQueue)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PvpAutoQueue", EVENT_CAMPAIGN_QUEUE_STATE_CHANGED, PvPAutoQueue)
	else
		RD.acctVars.autoQueue = toggle
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_AutoQueue", EVENT_ACTIVITY_FINDER_STATUS_UPDATE)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_PvpAutoQueue", EVENT_CAMPAIGN_QUEUE_STATE_CHANGED)
	end
end
---------------------------------------------
------ AUTO REPAIR & RECHARGE --
---------------------------------------------
local function GetSoulGemSlot()
	for slotId = 0, GetBagSize(BAG_BACKPACK) do
		if IsItemSoulGem(SOUL_GEM_TYPE_FILLED, BAG_BACKPACK, slotId) then
			return slotId
		end
	end
end
--IsItemNonCrownRepairKit(BAG_BACKPACK, slotId)
local function GetRepairKitSlot()
	for slotId = 0, GetBagSize(BAG_BACKPACK) do
		if IsItemRepairKit(BAG_BACKPACK, slotId) and IsItemNonGroupRepairKit(BAG_BACKPACK, slotId) then
			return slotId
		end
	end
end
--if IsItemChargeable(BAG_WORN, slotIndex) or DoesItemHaveDurability(BAG_WORN, slotIndex) then df(tostring(GetItemName(BAG_WORN, slotIndex))) end
local function AutoRepair(eventCode, bagId, slotIndex, _, _, reason)
	if SCENE_MANAGER:IsShowing("store") then return end
	local minDura = 10--100 max
	if DoesItemHaveDurability(bagId, slotIndex) and GetItemCondition(bagId, slotIndex) <= minDura and not IsUnitDeadOrReincarnating("player") then
		local kitSlot = GetRepairKitSlot()
		if kitSlot ~= nil then
			PlaySound("InventoryItem_ApplyCharge")
			RepairItemWithRepairKit(bagId, slotIndex, BAG_BACKPACK, kitSlot)
		else
			ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("No repair kits to repair " .. GetItemName(bagId, slotIndex) .. "."))
		end
	end
end

local function AutoRecharge(eventCode, bagId, slotIndex, _, _, reason)
	local minCharge = 50--500 max
	local charge, maxCharge = GetChargeInfoForItem(bagId, slotIndex)
	if IsItemChargeable(bagId, slotIndex) and charge <= minCharge and not IsUnitDeadOrReincarnating("player") then
		local gemSlot = GetSoulGemSlot()
		if gemSlot ~= nil then
			ZO_Alert(UI_ALERT_CATEGORY_ALERT, "InventoryItem_ApplyCharge", (GetItemName(bagId, slotIndex) .. " recharged."))
			ChargeItemWithSoulGem(bagId, slotIndex, BAG_BACKPACK, gemSlot)
		else
			ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("No soul gems to recharge " .. GetItemName(bagId, slotIndex) .. "."))
		end
	end
end

local function AutoRepairToggle(toggle)
	if toggle then
		RD.acctVars.autoRepair = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AutoRepair", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, AutoRepair)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_AutoRepair", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_AutoRepair", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, INVENTORY_UPDATE_REASON_DURABILITY_CHANGE)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AutoRecharge", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, AutoRecharge)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_AutoRecharge", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_AutoRecharge", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, INVENTORY_UPDATE_REASON_ITEM_CHARGE)
	else
		RD.acctVars.autoRepair = toggle
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_AutoRepair", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_AutoRecharge", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
	end
end
---------------------------------------------
------------ COMBAT RETICLE --
---------------------------------------------
--eventCode(131123)--Taunt(38254)--TauntStacks(52790)--TauntImmunity(52788)--OffBalance(45902)--OffBalanceImmunity(134599)--MinorVul(79717)--MajorVul(106754)--CCI(28301)--taunt counter(52790)
--157235provoke--(tauntID)Blazing grasp--193132scathing rune--213165perigean armor--157242savage instinct--159179frost blast
--df(tostring(buffName) .. " - " .. tostring(abilityId) .. " - " .. tostring(zo_roundToNearest(timeEnding - GetFrameTimeSeconds(), 1)))
--IsUnitAttackable(target) ----IsUnitDead(target)
--taunt=ABILITY_TYPE_SETTARGET=7, 
-- Pre-unpack RGBA values once to avoid table unpacking every tick
local function CombatReticle()
	local target = "reticleover"
	if DoesUnitExist(target) and not IsUnitPlayer(target) then
		local tauntEnd, immuneEnd, playerTaunt = 0, 0, false
		for buff = 1, GetNumBuffs(target) do
			local buffName, timeStarted, timeEnd, _, stackCount, _, buffType, effectType, abilityType, statusType, abilityId, _, playerCast = GetUnitBuffInfo(target, buff)
			if abilityId == 52788 then
				immuneEnd = timeEnd
				break
			elseif abilityType == 7 then
				tauntEnd = timeEnd
				if playerCast then playerTaunt = true end
			end
		end
		if immuneEnd ~= 0 then
			TauntCounter.label:SetColor(LTRED_DEF:UnpackRGBA())
			TauntCounter.label:SetText("IMMUNE")
			InCombat:SetAlpha(0)
			TauntCounter:SetAlpha(1)
			return
		elseif tauntEnd ~= 0 then
			local timeLeft = math.max(0, zo_roundToNearest(tauntEnd - GetFrameTimeSeconds(), 1))
			if playerTaunt then
				if timeLeft <= 3 then
					TauntCounter.label:SetColor(YELLOW_DEF:UnpackRGBA())
				else
					TauntCounter.label:SetColor(GREEN_DEF:UnpackRGBA())
				end
			else
				TauntCounter.label:SetColor(CREAM_DEF:UnpackRGBA())
			end
			TauntCounter.label:SetText(timeLeft)
			InCombat:SetAlpha(0)
			TauntCounter:SetAlpha(1)
			return
		end
		TauntCounter:SetAlpha(0)
		InCombat:SetAlpha(1)
	else
		TauntCounter:SetAlpha(0)
		InCombat:SetAlpha(1)
	end
end

local DPS_RESULTS = {
    [ACTION_RESULT_DAMAGE] = true,
    [ACTION_RESULT_CRITICAL_DAMAGE] = true,
    [ACTION_RESULT_DOT_TICK] = true,
    [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
    [ACTION_RESULT_BLOCKED_DAMAGE] = true,
	[ACTION_RESULT_DAMAGE_SHIELDED] = true,
	--[ACTION_RESULT_ABSORBED] = true,
}

local function CollectDamage(eventCode, result, isError, abilityName, abilityGraphic, abilitySlotType,
	sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, somelog, sourceId, targetId, abilityId, overflow)
	if IN_PVP_ZONE or not DPS_RESULTS[result] or targetId == sourceId or (overflow > 0 and not IsUnitInCombat("player")) then return end
	if not DPS_STATS.startTime then DPS_STATS.startTime = GetGameTimeMilliseconds() else DPS_STATS.endTime = GetGameTimeMilliseconds() end
	DPS_STATS.damageDone = DPS_STATS.damageDone + hitValue
end

local function UpdateDPS()
	if DPS_STATS.damageDone > 0 then
		DPSMeter.label:SetText("DPS: " .. ZO_LocalizeDecimalNumber(zo_roundToNearest(DPS_STATS.damageDone / math.max(1000, GetGameTimeMilliseconds() - DPS_STATS.startTime), 0.1)) .. "K")
	end
end

local function DpsMeterOff()
	DPSMeter.label:SetText("")
	EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_DpsMeterOff")
end

local function CombatState(eventCode, inCombat)
	if inCombat and not IsUnitDead("player") then
		if not IN_PVP_ZONE then
			EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_CombatReticle", 900, CombatReticle)
			EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CombatReticle", EVENT_RETICLE_TARGET_CHANGED, CombatReticle)
			EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_DpsMeterOff")
			DPSMeter.label:SetText("")
			DPSMeter.label:SetColor(CREAM_DEF:UnpackRGBA())
			EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_DpsMeter", 1000, UpdateDPS)
		else
			InCombat:SetAlpha(1)
			DPSMeter.label:SetText("")
		end
	elseif inCombat == false or (inCombat == nil and IsUnitDead("player")) then
		if not IN_PVP_ZONE then
			EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_CombatReticle", EVENT_RETICLE_TARGET_CHANGED)
			EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_CombatReticle")
			EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_DpsMeter")
			if not IsUnitDead("player") and DPS_STATS.damageDone > 0 and DPS_STATS.startTime and DPS_STATS.endTime then
				DPSMeter.label:SetText("DPS: " .. ZO_LocalizeDecimalNumber(zo_roundToNearest(DPS_STATS.damageDone / math.max(1000, DPS_STATS.endTime - DPS_STATS.startTime), 0.1)) .. "K")
				DPSMeter.label:SetColor(GREEN_DEF:UnpackRGBA())
				EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_DpsMeterOff", 8000, DpsMeterOff)
			else
				DPSMeter.label:SetText("")
			end
			DPS_STATS = { damageDone = 0, startTime = nil, endTime = nil }
		end
		TauntCounter:SetAlpha(0)
		InCombat:SetAlpha(0)
	end
end
--EVENT_ZONE_CHANGED (*string* _zoneName_, *string* _subZoneName_, *bool* _newSubzone_, *integer* _zoneId_, *integer* _subZoneId_)
local function CombatReticleToggle(toggle)
	if toggle then
		RD.acctVars.combatReticle = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CombatState", EVENT_PLAYER_COMBAT_STATE, CombatState)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PlayerDead", EVENT_PLAYER_DEAD, CombatState)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PlayerAlive", EVENT_PLAYER_ALIVE, CombatState)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CombatEvent", EVENT_COMBAT_EVENT, CollectDamage)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Pet_CombatEvent", EVENT_COMBAT_EVENT, CollectDamage)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Pet_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Pet_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Comp_CombatEvent", EVENT_COMBAT_EVENT, CollectDamage)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Comp_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_COMPANION)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Comp_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
	else
		RD.acctVars.combatReticle = toggle
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_CombatState", EVENT_PLAYER_COMBAT_STATE)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_PlayerDead", EVENT_PLAYER_DEAD)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_PlayerAlive", EVENT_PLAYER_ALIVE)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_CombatEvent", EVENT_COMBAT_EVENT)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Pet_CombatEvent", EVENT_COMBAT_EVENT)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Comp_CombatEvent", EVENT_COMBAT_EVENT)
	end
end
---------------------------------------------
--------- FURNISHING CRAFTING SEARCH BAR --
---------------------------------------------
local function CraftingModeSelector(eventCode, stationType, sameStation, craftMode)
	if not sameStation and CraftSearchBox:GetText() ~= "" then
		if stationType == CRAFTING_TYPE_ALCHEMY then
			ZO_MenuBar_SelectDescriptor(ALCHEMY.modeBar, ZO_ALCHEMY_MODE_RECIPES)
		elseif stationType == CRAFTING_TYPE_ENCHANTING then
			ZO_MenuBar_SelectDescriptor(ENCHANTING.modeBar, ENCHANTING_MODE_RECIPES)
		elseif stationType == CRAFTING_TYPE_PROVISIONING then
			ZO_MenuBar_SelectDescriptor(PROVISIONER.tabs, PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING)
		else
			ZO_MenuBar_SelectDescriptor(SMITHING.modeBar, SMITHING_MODE_RECIPES)
		end
	end
end

local function CraftingSearchToggle(toggle)
	if toggle then
		RD.acctVars.craftingSearch = toggle
		CraftSearch:SetHidden(false)
		ZO_PostHook(ZO_Provisioner, "OnTabFilterChanged", function(provisioner)
			local show = provisioner.filterType == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING
			if SCENE_MANAGER:GetCurrentScene() == PROVISIONER_SCENE then CraftSearch:SetAnchor(TOPLEFT, PROVISIONER.control:GetNamedChild("MenuBarDivider"), BOTTOMLEFT, -20, -42)
				else CraftSearch:SetAnchor(TOPLEFT, PROVISIONER.control:GetNamedChild("MenuBarDivider"), BOTTOMLEFT, 20, -48) end
			CraftSearch:SetHidden(not show)
		end)
		ZO_PreHook(ZO_Provisioner, "RefreshRecipeList", function()
			for _, list in pairs(PROVISIONER_MANAGER:GetRecipeListData(GetCraftingInteractionType())) do
				for _, recipe in ipairs(list.recipes) do
					CRAFT_TAB[recipe.resultItemId] = string.lower(recipe.name)
				end
			end
		end)
		ZO_PreHook(ZO_Provisioner, "DoesRecipePassFilter", function(self, ...)
			local text = string.lower(CraftSearchBox:GetText())
			if text == "" or self.filterType ~= PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING then return false end
			local resultItemId = select(10, ...)
			return not (CRAFT_TAB[resultItemId] or ""):find(text, 1, true)
		end)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CraftingInteract", EVENT_CRAFTING_STATION_INTERACT, CraftingModeSelector)
	else
		RD.acctVars.craftingSearch = toggle
		ReloadUI()
	end
end
---------------------------------------------
--------- LEAVE GROUP & EXIT INSTANCE --
---------------------------------------------
function RD.GroupLeave()-->> Global Keybind
	if IsUnitGrouped("player") then
		GroupLeave()
		if CanExitInstanceImmediately() then
			ExitInstanceImmediately()
			--LeaveBattleground()???
		end
	elseif CanExitInstanceImmediately() then
		ExitInstanceImmediately()
		--LeaveBattleground()???
	elseif not IsUnitGrouped("player") then
		ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("Inviting " .. RD.acctVars.savedPlayer .. " to group."))
		GroupInviteByName(RD.acctVars.savedPlayer)
	end
end
---------------------------------------------
-------- SIEGE CAMERA TOGLE --
---------------------------------------------
function RD.SiegeCamera()-->> Global Keybind
	if IsUnitDeadOrReincarnating("player") then return end
	PlaySound("GuildRoster_Added")
	local setting = GetSetting(SETTING_TYPE_CAMERA, CAMERA_SETTING_THIRD_PERSON_SIEGE_WEAPONRY)
    if setting == "1" then setting = "0" else setting = "1" end
    SetSetting(SETTING_TYPE_CAMERA, CAMERA_SETTING_THIRD_PERSON_SIEGE_WEAPONRY, setting, 1)
end
---------------------------------------------
----------- SETTINGS PANEL --
---------------------------------------------
local function UpdateSettingsSavedPlayer(displayName)
	if RIDINDIRTY_SETTINGS_SAVEDPLAYER_TEXT ~= nil then
		RIDINDIRTY_SETTINGS_SAVEDPLAYER_TEXT.data.text = ("Saved Player: " .. displayName)
		RIDINDIRTY_SETTINGS_SAVEDPLAYER_TEXT:UpdateValue()
	end
end

local function SavePlayer(displayName)
	RD.acctVars.savedPlayer = displayName
	df(RD_LOGO .. "Saving: " .. displayName)
	UpdateSettingsSavedPlayer(displayName)
end

local function SaveMenu(data)
	if data.displayName == USER_NAME then return end
	AddCustomMenuItem("Save for RidinDirty", function() SavePlayer(data.displayName) end)
end

local function SaveBankMemory()
	ZO_ClearTable(RD.worldVars["Bank Memory"])
	RD.worldVars["Bank Memory"]["version"] = 1
	for slotIndex = 0, GetBagSize(BAG_BANK) - 1 do
		itemId = GetItemId(BAG_BANK, slotIndex)
		itemLink = GetItemLink(BAG_BANK, slotIndex, LINK_STYLE_BRACKETS)
		if itemId ~= nil and itemId ~= 0 then RD.worldVars["Bank Memory"][itemId] = itemLink end
	end
	if IsESOPlusSubscriber() then
		for slotIndex = 0, GetBagSize(BAG_SUBSCRIBER_BANK) - 1 do
			itemId = GetItemId(BAG_SUBSCRIBER_BANK, slotIndex)
			itemLink = GetItemLink(BAG_SUBSCRIBER_BANK, slotIndex, LINK_STYLE_BRACKETS)
			if itemId ~= nil and itemId ~= 0 then RD.worldVars["Bank Memory"][itemId] = itemLink end
		end
	end
	ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "Bank memory saved.")
end

local function devAddons(addon)
	local addons = {
	"merTorchbug",
	"Zgoo",
	"TextureIt",
	"SoundBoard",
	}
	for _, name in ipairs(addons) do
		if name == addon then return true end
	end
	return false
end

local function PvPAddonSave()
	local addOnManager = GetAddOnManager()
	local numAddOns = addOnManager:GetNumAddOns()
	ZO_ClearTable(RD.acctVars["Addon Memory"])
	RD.addonMemory["version"] = 1
	for addonIndex = 1, numAddOns do
		local addonName, addonTitle, addonAuthor, addonDescription, isEnabled, addonState, isOutOfDate, isLibrary = addOnManager:GetAddOnInfo(addonIndex)
		if ((isEnabled and addonState == 2) or (addonName == ADDON_NAME)) and not devAddons(addonName) then RD.addonMemory[addonIndex] = addonName end
	end
	ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("Performance mode addons saved."))
end

local function InitializeSettingsPanel()
	local panelName = "RidinDirtySettingsPanel"
	local panelData = {
		type = "panel",
		name = ADDON_NAME,
		displayName = "|c6666FFRIDINDIRTY|r",
		author = RD.author,
		version = RD.version,
		feedback = "https://www.esoui.com/downloads/info3560-RidinDirty.html#comments",
		registerForRefresh = true,
	}
	local optionsData = {
    {
		type = "header",
		name = (CTRLPNL_HEX .. "TRAVEL SETTINGS|r"),
		width = "full",
    },
    {
		type = "description",
		text = ("Saved Player: " .. RD.acctVars.savedPlayer),
		reference = "RIDINDIRTY_SETTINGS_SAVEDPLAYER_TEXT",
		width = "half",
	},
	{
		type = "checkbox",
		name = "Travel To Ungrouped Saved Player",
		tooltip = "Enables keybind teleporting to your saved player even while not grouped using friend/guild lists",
		getFunc = function() return RD.acctVars.spEverywhere end,
		setFunc = function(value) RD.acctVars.spEverywhere = (value) end,
		width = "half",
	},
	{
		type = "checkbox",
		name = "Travel Outside Housing",
		tooltip = "Enables teleporting outside when teleporting directly to your owned homes",
		getFunc = function() return RD.acctVars.travelOutside end,
		setFunc = function(value) RD.acctVars.travelOutside = (value) end,
	},
	{
		type = "checkbox",
		name = "Travel Housing Fallback",
		tooltip = "Enables travel to outside of enabled fallback housing if no player can be found in desired zone",
		getFunc = function() return RD.acctVars.useDwellings end,
		setFunc = function(value) RD.acctVars.useDwellings = (value) end,
	},
	{
		type = "button",
		name = "FALLBACK HOUSING",
		tooltip = "Opens housing select window to select which owned housing(sorted by zone) you would like to fallback to if no players found",
		func = function() JunkMemoryWindow:SetHidden(true) HousingWindow:ToggleHidden() PlaySound("Click") end,
		disabled = function() return not RD.acctVars.useDwellings end,
	},
	{
		type = "submenu",
		name = (CTRLPNL_HEX .. "STORAGE MANAGER|r"),
		controls = {
			{
				type = "checkbox",
				name = "Storage Manager",
				tooltip = "Fills select existing stacks in all banks and storages. Does not stack foods, drinks, potions, poisons, soul gems, repair kits or pvp related equipment",
				getFunc = function() return RD.acctVars.storageManager end,
				setFunc = function(value) StorageManagerToggle(value) end,
				warning = "Temporarily disables while crafting writ active",
			},
			{
				type = "checkbox",
				name = "Custom Withdrawls",
				tooltip = "Adds popup withdraw 1 and withdraw ? (custom amount) from all storages if stack size permits",
				getFunc = function() return RD.acctVars.withdrawOne end,
				setFunc = function(value) WithdrawOneToggle(value) end,
			},
			{
				type = "checkbox",
				name = "Check Bank Memory",
				tooltip = "Automatically compares the current bank inventory to the saved bank memory when opening the bank. Currently ONLY works for the bank",
				getFunc = function() return RD.acctVars.checkBankMemory end,
				setFunc = function(value) RD.acctVars.checkBankMemory = (value) end,
				warning = "Requires bank manager or any currency deposit enabled. Temporarily disables while crafting writ active",
			},
			{
				type = "button",
				name = "SAVE BANK MEMORY",
				tooltip = "Saves current bank inventory(per account & server) to memory for Check Bank Memory use",
				func = function() SaveBankMemory() end,
				isDangerous = true,
			},
			{
				type = "header",
				name = (CTRLPNL_HEX .. "CURRENCY SETTINGS|r"),
				width = "full",
			},
			{
				type = "checkbox",
				name = "Gold Deposit",
				tooltip = "Auto deposits or withdraws gold above or below GOLD RESERVE to or from bank",
				getFunc = function() return RD.acctVars.goldDeposit end,
				setFunc = function(value) RD.acctVars.goldDeposit = (value) end,
				warning = "Temporarily disables while crafting writ active",
			},
			{
				type = "dropdown",
				name = "Gold Reserve",
				tooltip = "Maximum gold to reserve on each character",
				choices = {"|t18:18:/esoui/art/currency/currency_gold.dds|t" .. "0", "|t18:18:/esoui/art/currency/currency_gold.dds|t" .. "10,000", "|t18:18:/esoui/art/currency/currency_gold.dds|t" .. "50,000", "|t18:18:/esoui/art/currency/currency_gold.dds|t" .. "100,000", "|t18:18:/esoui/art/currency/currency_gold.dds|t" .. "500,000", "|t18:18:/esoui/art/currency/currency_gold.dds|t" .. "1,000,000", "|t18:18:/esoui/art/currency/currency_gold.dds|t" .. "10,000,000"},
				choicesValues = {0, 10000, 50000, 100000, 500000, 1000000, 10000000},
				getFunc = function() return RD.acctVars.goldReserve end,
				setFunc = function(var) RD.acctVars.goldReserve = (var) end,
				disabled = function() return not RD.acctVars.goldDeposit end,
			},
			{
				type = "checkbox",
				name = "(AP) Deposit",
				tooltip = "Auto deposits ALL alliance points into bank",
				getFunc = function() return RD.acctVars.apDeposit end,
				setFunc = function(value) RD.acctVars.apDeposit = (value) end,
				warning = "Temporarily disables while crafting writ active",
			},
			{
				type = "dropdown",
				name = "(AP) Reserve",
				tooltip = "Maximum AP to reserve on each character",
				choices = {"|t18:18:/esoui/art/currency/alliancepoints.dds|t" .. "0", "|t18:18:/esoui/art/currency/alliancepoints.dds|t" .. "10,000", "|t18:18:/esoui/art/currency/alliancepoints.dds|t" .. "50,000", "|t18:18:/esoui/art/currency/alliancepoints.dds|t" .. "100,000", "|t18:18:/esoui/art/currency/alliancepoints.dds|t" .. "500,000", "|t18:18:/esoui/art/currency/alliancepoints.dds|t" .. "1,000,000", "|t18:18:/esoui/art/currency/alliancepoints.dds|t" .. "10,000,000"},
				choicesValues = {0, 10000, 50000, 100000, 500000, 1000000, 10000000},
				getFunc = function() return RD.acctVars.apReserve end,
				setFunc = function(var) RD.acctVars.apReserve = (var) end,
				disabled = function() return not RD.acctVars.apDeposit end,
			},
			{
				type = "checkbox",
				name = "Telvar Deposit",
				tooltip = "Auto deposits or withdraws telvar stones above or below TELVAR RESERVE to or from bank",
				getFunc = function() return RD.acctVars.telvarDeposit end,
				setFunc = function(value) RD.acctVars.telvarDeposit = (value) end,
				warning = "Temporarily disables while crafting writ active",
			},
			{
				type = "dropdown",
				name = "Telvar Reserve",
				tooltip = "Maximum telvar to reserve on each character for X multiplier",
				choices = {"|t18:18:/esoui/art/currency/currency_telvar.dds|t" .. "0", "|t18:18:/esoui/art/currency/currency_telvar.dds|t" .. "99", "|t18:18:/esoui/art/currency/currency_telvar.dds|t" .. "1,000", "|t18:18:/esoui/art/currency/currency_telvar.dds|t" .. "10,000"},
				choicesValues = {0, 99, 1000, 10000},
				choicesTooltips = {"No Multiplier", "2X Queue Max", "3X Multiplier", "4X Multiplier"},
				getFunc = function() return RD.acctVars.telvarReserve end,
				setFunc = function(var) RD.acctVars.telvarReserve = (var) end,
				disabled = function() return not RD.acctVars.telvarDeposit end,
			},
			{
				type = "checkbox",
				name = "Voucher Deposit",
				tooltip = "Auto deposits ALL writ vouchers into bank",
				getFunc = function() return RD.acctVars.voucherDeposit end,
				setFunc = function(value) RD.acctVars.voucherDeposit = (value) end,
				warning = "Temporarily disables while crafting writ active",
			},
		},
	},
	{
		type = "submenu",
		name = (CTRLPNL_HEX .. "JUNK MANAGER|r"),
		controls = {
			{
				type = "checkbox",
				name = "Junk Manager",
				tooltip = "Marks and sells all trash, monster trophy's, rare fish, ornates and enabled options below. Also self cleans junk list and repairs gear at merchants",
				getFunc = function() return RD.acctVars.junkManager end,
				setFunc = function(value) JunkManagerToggle(value) end,
				width = "half",
			},
			{
				type = "checkbox",
				name = "Silent Junk Mode",
				tooltip = "Silently move junk without chat output",
				getFunc = function() return RD.acctVars.junkSilentMode end,
				setFunc = function(value) RD.acctVars.junkSilentMode = (value) end,
				disabled = function() return not RD.acctVars.junkManager end,
				width = "half",
			},
			{
				type = "checkbox",
				name = "Save Craftables",
				tooltip = "Don't move all newly crafted items to junk",
				getFunc = function() return RD.acctVars.saveCraftables end,
				setFunc = function(value) RD.acctVars.saveCraftables = (value) end,
				disabled = function() return RD.acctVars.junkManager or not RD.acctVars.junkManager end,
				warning = "Forced on for crafting writ compatibility",
			},
			{
				type = "checkbox",
				name = "Junk Intricates",
				tooltip = "Move all newly looted intricates to junk",
				getFunc = function() return RD.acctVars.junkIntricates end,
				setFunc = function(value) RD.acctVars.junkIntricates = (value) end,
				disabled = function() return not RD.acctVars.junkManager end,
			},
			{
				type = "checkbox",
				name = "Junk Treasures",
				tooltip = "Move all newly looted treasures with a value greater than 0 to junk",
				getFunc = function() return RD.acctVars.junkTreasures end,
				setFunc = function(value) RD.acctVars.junkTreasures = (value) end,
				disabled = function() return not RD.acctVars.junkManager end,
			},
			{
				type = "checkbox",
				name = "Junk Stolen Items",
				tooltip = "Move all newly looted stolen items to junk",
				getFunc = function() return RD.acctVars.junkStolen end,
				setFunc = function(value) RD.acctVars.junkStolen = (value) end,
				disabled = function() return not RD.acctVars.junkManager end,
			},
			{
				type = "checkbox",
				name = "Junk Known Scripts",
				tooltip = "Move all newly looted known scribing scripts to junk",
				getFunc = function() return RD.acctVars.junkKnownScripts end,
				setFunc = function(value) RD.acctVars.junkKnownScripts = (value) end,
				disabled = function() return not RD.acctVars.junkManager end,
				warning = "Requires LibCharacterKnowledge to detect what is knownst on other characters",
			},
			{
				type = "checkbox",
				name = "Junk Treasure Maps",
				tooltip = "Move all newly looted treasure maps to junk",
				getFunc = function() return RD.acctVars.junkMaps end,
				setFunc = function(value) RD.acctVars.junkMaps = (value) end,
				disabled = function() return not RD.acctVars.junkManager end,
			},
			{
				type = "checkbox",
				name = "DESTROY LQ Stolen Items",
				tooltip = "DESTROYS all newly looted low quality stolen items(not crafting materials) of white quality or less valued < 60 and indicate carried value, for the professional thief",
				getFunc = function() return RD.acctVars.destroyLQStolen end,
				setFunc = function(value) RD.acctVars.destroyLQStolen = (value) end,
				disabled = function() return not RD.acctVars.junkManager end,
			},
			{
				type = "checkbox",
				name = "DESTROY Marked Unsellable",
				tooltip = "DESTROYS all newly looted unsellable items that have been marked as permanent junk ONLY",
				getFunc = function() return RD.acctVars.destroyUnsellable end,
				setFunc = function(value) RD.acctVars.destroyUnsellable = (value) end,
				disabled = function() return not RD.acctVars.junkManager end,
			},
			{
				type = "button",
				name = "RESET JUNK MEMORY",
				tooltip = "Completely clears junk memory",
				func = function() ClearJunkMemory() end,
				disabled = function() return not RD.acctVars.junkManager end,
				isDangerous = true,
				width = "half",
			},
			{
				type = "button",
				name = "EDIT JUNK MEMORY",
				tooltip = "Brings up the junk memory window so you can remove items as needed",
				func = function() HousingWindow:SetHidden(true) JunkMemoryWindow:ToggleHidden() PlaySound("Click") end,
				disabled = function() return not RD.acctVars.junkManager end,
				width = "half",
			},
		},
	},
	{
		type = "submenu",
        name = (CTRLPNL_HEX .. "LOOT MANAGER|r"),
        controls = {
			{
				type = "checkbox",
				name = "Loot Manager",
				tooltip = "Outputs group loot to chat and filters out most trash and anything below selected quality with a minimal whitelist and TTC values everywhere",
				getFunc = function() return RD.acctVars.lootManager end,
				setFunc = function(value) LootManagerToggle(value) end,
				warning = "NOT compatible with Loot Log. Requires LibCharacterKnowledge to detect what is knownst on other characters and TTC for pricing data",
			},
			{
				type = "dropdown",
				name = "Minimum Quality",
				tooltip = "Minimum general loot quality to log to chat",
				choices = {"|cF8FAFCWHITE|r", "|c7CCF35GREEN|r", "|c2B7FFFBLUE|r", "|cAD46FFPURPLE|r", "|cFFDF20GOLD|r"},
				choicesValues = {1, 2, 3, 4, 5},
				getFunc = function() return RD.acctVars.lootQuality end,
				setFunc = function(var) RD.acctVars.lootQuality = (var) end,
				disabled = function() return not RD.acctVars.lootManager end,
			},
			{
				type = "checkbox",
				name = "Show Currency Gains",
				tooltip = "Shows most currency gains in chat with other loots(AP/Telvar use PvP Manager) when looting pretty much anything",
				getFunc = function() return RD.acctVars.showCurrency end,
				setFunc = function(value) RD.acctVars.showCurrency = (value) end,
				disabled = function() return not RD.acctVars.lootManager end,
			},
			{
				type = "divider",
				alpha = 0.5,
				width = "full",
			},
			{
				type = "dropdown",
				name = "TTC Preferred Pricing",
				tooltip = "Preferred pricing for all features to use unless otherwise specified. Fallback to listing average if no preferred data",
				choices = {"Suggested Price", "Sales Average", "List Average", "List Minimum", "List Maximum"},
				choicesValues = {"SuggestedPrice", "SaleAvg", "Avg", "Min", "Max"},
				getFunc = function() return RD.acctVars.ttcPricing end,
				setFunc = function(var) RD.acctVars.ttcPricing = (var) end,
			},
			{
				type = "divider",
				alpha = 0.5,
				width = "full",
			},
			{
				type = "checkbox",
				name = "Trader Enhancements",
				tooltip = "Adds QoL trader features including trader cycling, auto pricing(ttc preferred rounded down *99), auto last search, listing counts and totals",
				getFunc = function() return RD.acctVars.traderEnhance end,
				setFunc = function(value) TraderEnhanceToggle(value) end,
				warning = "NOT compatible with AwesomeGuildStore. Requires LibCharacterKnowledge to detect what is knownst on other characters and TTC for pricing data",
			},
		},
	},
	{
		type = "submenu",
		name = (CTRLPNL_HEX .. "PvP MANAGER|r"),
		controls = {
			{
				type = "checkbox",
				name = "AP, Vet & Telvar Log to Chat",
				tooltip = "If either conditions below are met then all cached data will be output",
				getFunc = function() return RD.acctVars.avtLog end,
				setFunc = function(value) AVTLogToggle(value) end,
				width = "full",
			},
			{
				type = "slider",
				name = "Output Sensitivity",
				tooltip = "Minimum ap, telvar or veterancy gain to trigger chat output",
				min = 20,
				max = 400,
				step = 20,
				getFunc = function() return RD.acctVars.minimumAVT end,
				setFunc = function(value) RD.acctVars.minimumAVT = (value) end,
				disabled = function() return not RD.acctVars.avtLog end,
				width = "full",
			},
			{
				type = "slider",
				name = "BOMB Sensitivity Delay",
				tooltip = "Adjusts wait duration to compile several events into a single output 1000 = 1sec",
				min = 100,
				max = 2000,
				step = 100,
				getFunc = function() return RD.acctVars.bombSens end,
				setFunc = function(value) RD.acctVars.bombSens = (value) end,
				disabled = function() return not RD.acctVars.avtLog end,
				width = "full",
			},
			{
				type = "divider",
				alpha = 0.5,
				width = "full",
			},
			{
				type = "checkbox",
				name = "PvP Personal / Group Kill Feed",
				tooltip = "Enables personal / group kill feed including personal total daily killing blows, deaths and ratio% in cyrodiil, imperial city and battlegrounds",
				getFunc = function() return RD.acctVars.pvpKillFeed end,
				setFunc = function(value) PvpKillFeedToggle(value) end,
				warning = "Audio feedback only if ingame global kill feed is enabled",
				width = "full",
			},
			{
				type = "button",
				name = "CLEAR & SET",
				tooltip = "Set to current time for daily reset and clear daily statistics for pvp personal kill feed",
				func = function() SetClearKillFeed(true) end,
				disabled = function() return not RD.acctVars.pvpKillFeed end,
				isDangerous = true,
				width = "half",
			},
			{
				type = "button",
				name = "RESET TO DEFAULT",
				tooltip = "Reset to default original daily reset time for pvp personal kill feed",
				func = function() ResetKillFeed() end,
				disabled = function() return not RD.acctVars.pvpKillFeed end,
				isDangerous = true,
				width = "half",
			},
		},
	},
	{
		type = "header",
		name = (CTRLPNL_HEX .. "ADDITIONAL FEATURES|r"),
		width = "full",
    },
	{
		type = "dropdown",
		name = "Channel Notifications",
		tooltip = "Audio notification of whispers, group messages and yells",
		choices = {"*DISABLED*", "Selection 1", "Selection 2", "Selection 3", "Selection 4", "Selection 5"},
		choicesValues = {false, "Book_Acquired", "InventoryItem_ApplyCharge", "New_Mail", "New_NotificationTimed", "Ability_Companion_Ultimate_Ready_Sound"},
		getFunc = function() return RD.acctVars.chatNotify end,
		setFunc = function(value) ChatNotifyToggle(value) end,
	},
	{
		type = "dropdown",
		name = "Nameplate Font Boost",
		tooltip = "Increase nameplate font size from 20pt to 26, 32, 38 and 44pt",
		choices = {"*DISABLED*", "Slightly Bigger", "Considerably Bigger", "Massively Bigger", "Hugemungusly Bigger"},
		choicesValues = {false, 26, 32, 38, 44},
		getFunc = function() return RD.acctVars.fontBoost end,
		setFunc = function(value) NamePlatesToggle(value) end,
	},
	{
		type = "checkbox",
		name = "Lock Armory Save Build",
		tooltip = "Locks armory save build button from accidental use and adds a clickable lock button to the armory window",
		getFunc = function() return RD.acctVars.lockArmory end,
		setFunc = function(value) LockArmoryToggle(value) end,
	},
	{
		type = "checkbox",
		name = "Stack Attribute Bars",
		tooltip = "Stacks all default attribute bars into a tight pyramid above the ability bars. Does not modify anything else and works well with UI scaling",
		getFunc = function() return RD.acctVars.stackAttributes end,
		setFunc = function(value) StackAttributesToggle(value) end,
	},
	{
		type = "checkbox",
		name = "Log Companion Info",
		tooltip = "Logs companion rapport changes to chat with display of current / maximum rapport and notifies on companion death",
		getFunc = function() return RD.acctVars.companionRapport end,
		setFunc = function(value) CompanionRapportToggle(value) end,
	},
	{
		type = "checkbox",
		name = "Skip Many Dialogs",
		tooltip = "Skips many NPC dialogs including assistants, merchants and traders if no writ quest active for compatability",
		getFunc = function() return RD.acctVars.skipDialogs end,
		setFunc = function(value) SkipDialogsToggle(value) end,
	},
	{
		type = "checkbox",
		name = "Guild Spam Filter",
		tooltip = "Filters most guild spam down to a single small line leaving only the still clickable guild link labeled [Guild: SPAM]",
		getFunc = function() return RD.acctVars.spamFilter end,
		setFunc = function(value) SpamFilterToggle(value) end,
	},
	{
		type = "checkbox",
		name = "Auto Accept Queues",
		tooltip = "Auto accept queues for dungeons, battlegrounds, cyrodiil and imperial city",
		getFunc = function() return RD.acctVars.autoQueue end,
		setFunc = function(value) AutoQueueToggle(value) end,
	},
	{
		type = "checkbox",
		name = "Auto Repair & Charge",
		tooltip = "Auto repairs worn gear with kits and recharges worn weapons with gems",
		getFunc = function() return RD.acctVars.autoRepair end,
		setFunc = function(value) AutoRepairToggle(value) end,
	},
	{
		type = "checkbox",
		name = "Combat & Taunt Reticle",
		tooltip = "Shows if in combat, dps and target taunt time left as well as taunt immunity in the center of reticle",
		getFunc = function() return RD.acctVars.combatReticle end,
		setFunc = function(value) CombatReticleToggle(value) end,
	},
	{
		type = "checkbox",
		name = "Furnishing Craft Search",
		tooltip = "Adds a search field for furnishing crafting",
		getFunc = function() return RD.acctVars.craftingSearch end,
		setFunc = function(value) CraftingSearchToggle(value) end,
	},
	{
		type = "header",
		name = (CTRLPNL_HEX .. "SLASH FUNCTIONS|r"),
		width = "full",
    },
	{
		type = "description",
		text = ("/tp home OR partialzonename\n/tp home AND partialhousename\n/tp exact@name AND partialhousename\n/rdlink = group trade links for unneeded bop tradeable or set pieces\n/rdfc = time left to use forward camp in cyrodiil\n/rdpvp = pvp performance mode toggle for saved addons"),
	},
	{
		type = "button",
		name = "SAVE ENABLED ADDONS",
		tooltip = "Saves currently selected addons you want for PvP performance mode. Only needs to be selected in addons list",
		func = function() PvPAddonSave() end,
		isDangerous = true,
	},
	}
	RD.settingsPanel = LAM2:RegisterAddonPanel(panelName, panelData)
	LAM2:RegisterOptionControls(panelName, optionsData)
	CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(panel)
		if panel ~= RD.settingsPanel then return end
		UpdateSettingsSavedPlayer(RD.acctVars.savedPlayer)
		local housingList = PopulateHousingWindow()
		UpdateHousingWindow(HousingWindow.list, housingList, 1)
		local junkMemory = PopulateJunkMemory()
		UpdateJunkMemoryList(JunkMemoryWindow.list, junkMemory, 1)
	end)
	CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(panel)
		if panel ~= RD.settingsPanel then return end
		HousingWindow:SetHidden(true)
		JunkMemoryWindow:SetHidden(true)
	end)
	--CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
		--if panel ~= RD.settingsPanel then return end
		--UpdateSettingsSavedPlayer(RD.acctVars.savedPlayer)
	--end)

	-- Teleport Housing Settings Scroll Window --
	--HousingWindow = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_HousingWindow")
	HousingWindow = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_HousingWindow", LAMAddonSettingsWindow, CT_CONTROL)-->> pre-declared local
	HousingWindow:SetAnchor(LEFT, LAMAddonSettingsWindow, RIGHT, 0, 0)
	HousingWindow:SetParent(LAMAddonSettingsWindow)
	HousingWindow:SetDimensions(420, 700)
	HousingWindow.label = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_HousingWindowLabel", HousingWindow, CT_LABEL)
	HousingWindow.label:SetAnchor(CENTER, HousingWindow, TOP, 0, 0)
	HousingWindow.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	HousingWindow.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
	HousingWindow.label:SetFont("ZoFontWinH1")
	HousingWindow.label:SetColor(LTBROWN_DEF:UnpackRGBA())
	HousingWindow.label:SetText("SELECT FALLBACK HOUSING")
	HousingWindow.BG = WINDOW_MANAGER:CreateControlFromVirtual(ADDON_NAME .. "_HousingWindowBG", HousingWindow, "ZO_DefaultBackdrop")
	HousingWindow.BG:SetCenterColor(0, 0, 0, 0.9)
	HousingWindow.BG:SetEdgeColor(0, 0, 0, 0)
	HousingWindow.BG:SetAnchorFill(HousingWindow)
	HousingWindow.list = WINDOW_MANAGER:CreateControlFromVirtual(ADDON_NAME .. "_HousingWindowList", HousingWindow, "ZO_ScrollList")
	local width, height = HousingWindow:GetDimensions()
	HousingWindow.list:SetDimensions((width - 40), (height - 40))
	HousingWindow.list:SetAnchor(CENTER, HousingWindow, CENTER)
	ZO_ScrollList_AddDataType(HousingWindow.list, 1, "ZO_SelectableLabel", 25, HousingWindowLayoutRow, nil, nil, nil)
	--local selectTemplate = "ZO_ThinListHighlight"
	--local selectCallback = RD.OnRowSelect
	--ZO_ScrollList_EnableSelection(control, selectTemplate, selectCallback)
	HousingWindow:SetHidden(true)

	-- JunkMemory Settings Scroll Window --
	--JunkMemoryWindow = WINDOW_MANAGER:CreateTopLevelWindow(ADDON_NAME .. "_JunkMemoryWindow")
	JunkMemoryWindow = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_JunkMemoryWindow", LAMAddonSettingsWindow, CT_CONTROL)-->> pre-declared local
	JunkMemoryWindow:SetAnchor(LEFT, LAMAddonSettingsWindow, RIGHT, 0, 0)
	JunkMemoryWindow:SetParent(LAMAddonSettingsWindow)
	JunkMemoryWindow:SetDimensions(360, 700)
	JunkMemoryWindow.label = WINDOW_MANAGER:CreateControl(ADDON_NAME .. "_JunkMemoryWindowLabel", JunkMemoryWindow, CT_LABEL)
	JunkMemoryWindow.label:SetAnchor(CENTER, JunkMemoryWindow, TOP, 0, 0)
	JunkMemoryWindow.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	JunkMemoryWindow.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
	JunkMemoryWindow.label:SetFont("ZoFontWinH1")
	JunkMemoryWindow.label:SetColor(LTBROWN_DEF:UnpackRGBA())
	JunkMemoryWindow.label:SetText("JUNK MEMORY")
	JunkMemoryWindow.BG = WINDOW_MANAGER:CreateControlFromVirtual(ADDON_NAME .. "_JunkMemoryWindowBG", JunkMemoryWindow, "ZO_DefaultBackdrop")
	JunkMemoryWindow.BG:SetCenterColor(0, 0, 0, 0.9)
	JunkMemoryWindow.BG:SetEdgeColor(0, 0, 0, 0)
	JunkMemoryWindow.BG:SetAnchorFill(JunkMemoryWindow)
	JunkMemoryWindow.list = WINDOW_MANAGER:CreateControlFromVirtual(ADDON_NAME .. "_JunkMemoryWindowList", JunkMemoryWindow, "ZO_ScrollList")
	local width, height = JunkMemoryWindow:GetDimensions()
	JunkMemoryWindow.list:SetDimensions((width - 40), (height - 40))
	JunkMemoryWindow.list:SetAnchor(CENTER, JunkMemoryWindow, CENTER)
	ZO_ScrollList_AddDataType(JunkMemoryWindow.list, 1, "ZO_SelectableLabel", 25, JunkMemoryLayoutRow, nil, nil, nil)
	--local selectTemplate = "ZO_ThinListHighlight"
	--local selectCallback = RD.OnRowSelect
	--ZO_ScrollList_EnableSelection(control, selectTemplate, selectCallback)
	JunkMemoryWindow:SetHidden(true)
end

local function InitializeSettings()
	--- BASE FEATURES --
	local late = LCM.CATEGORY_LATE
	LCM:RegisterGuildRosterContextMenu(SaveMenu, late)
	LCM:RegisterFriendsListContextMenu(SaveMenu, late)
	LCM:RegisterGroupListContextMenu(SaveMenu, late)
	-- ADDITIONAL FEATURES --
	if RD.acctVars.storageManager or RD.acctVars.goldDeposit or RD.acctVars.apDeposit or RD.acctVars.telvarDeposit or RD.acctVars.voucherDeposit then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_StorageManager", EVENT_OPEN_BANK, StorageManager)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_StorageManager", EVENT_CLOSE_BANK, ClearDepositCache)
	end
	if RD.acctVars.withdrawOne then
		local primary = LCM.CATEGORY_PRIMARY
		LCM:RegisterContextMenu(WithdrawMenu, primary)
	end
	if RD.acctVars.junkManager then
		local tertiary = LCM.CATEGORY_TERTIARY
		LCM:RegisterContextMenu(MarkPermJunkMenu, tertiary)
		LCM:RegisterContextMenu(UnMarkPermJunkMenu, tertiary)
		--LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_MOUSE_UP_EVENT, ChatLinkUnMarkMenu)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_JunkManager", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, JunkManager)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_JunkManager", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_JunkManager", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_IS_NEW_ITEM, true)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AutoSellRepair", EVENT_OPEN_STORE, AutoSellRepair)
	end
	if RD.acctVars.lockArmory then
		ARMORY_KEYBOARD.keybindStripDescriptor[2].enabled = false
		ARMORY_KEYBOARD.keybindStripDescriptor[2].name = ("Save Locked")
		ArmoryLock:SetText("|t32:32:ESOUI/art/miscellaneous/locked_up.dds|t")
		ArmoryLock:SetMouseEnabled(true)
		ArmoryLock:SetAlpha(1)
	end
	if RD.acctVars.chatNotify then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_ChatNotify", EVENT_CHAT_MESSAGE_CHANNEL, ChatNotify)
	end
	if RD.acctVars.companionRapport then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CompRapport", EVENT_COMPANION_RAPPORT_UPDATE, CompanionRapport)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CompDeath", EVENT_UNIT_DEATH_STATE_CHANGED, CompanionDeathState)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_CompDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "companion")
		if ALPHA_LIST[USER_NAME] then--<< TESTING
			EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CompSummon", EVENT_COMPANION_SUMMON_RESULT, CompanionSummonResult)
		end
	end
	if RD.acctVars.skipDialogs then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Chatter", EVENT_CHATTER_BEGIN, SkipDialog)
	end
	if RD.acctVars.autoQueue then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AutoQueue", EVENT_ACTIVITY_FINDER_STATUS_UPDATE, AutoQueue)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PvpAutoQueue", EVENT_CAMPAIGN_QUEUE_STATE_CHANGED, PvPAutoQueue)
	end
	if RD.acctVars.autoRepair then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AutoRepair", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, AutoRepair)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_AutoRepair", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_AutoRepair", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, INVENTORY_UPDATE_REASON_DURABILITY_CHANGE)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AutoRecharge", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, AutoRecharge)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_AutoRecharge", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_AutoRecharge", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, INVENTORY_UPDATE_REASON_ITEM_CHARGE)
	end
	if RD.acctVars.combatReticle then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CombatState", EVENT_PLAYER_COMBAT_STATE, CombatState)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PlayerDead", EVENT_PLAYER_DEAD, CombatState)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PlayerAlive", EVENT_PLAYER_ALIVE, CombatState)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CombatEvent", EVENT_COMBAT_EVENT, CollectDamage)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Pet_CombatEvent", EVENT_COMBAT_EVENT, CollectDamage)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Pet_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Pet_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Comp_CombatEvent", EVENT_COMBAT_EVENT, CollectDamage)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Comp_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_COMPANION)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Comp_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
	end
	if RD.acctVars.craftingSearch then
		CraftSearch:SetHidden(false)
		ZO_PostHook(ZO_Provisioner, "OnTabFilterChanged", function(provisioner)
			local show = provisioner.filterType == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING
			if SCENE_MANAGER:GetCurrentScene() == PROVISIONER_SCENE then CraftSearch:SetAnchor(TOPLEFT, PROVISIONER.control:GetNamedChild("MenuBarDivider"), BOTTOMLEFT, -20, -42)
				else CraftSearch:SetAnchor(TOPLEFT, PROVISIONER.control:GetNamedChild("MenuBarDivider"), BOTTOMLEFT, 20, -48) end
			CraftSearch:SetHidden(not show)
		end)
		ZO_PreHook(ZO_Provisioner, "RefreshRecipeList", function()
			for _, list in pairs(PROVISIONER_MANAGER:GetRecipeListData(GetCraftingInteractionType())) do
				for _, recipe in ipairs(list.recipes) do
					CRAFT_TAB[recipe.resultItemId] = string.lower(recipe.name)
				end
			end
		end)
		ZO_PreHook(ZO_Provisioner, "DoesRecipePassFilter", function(self, ...)
			local text = string.lower(CraftSearchBox:GetText())
			if text == "" or self.filterType ~= PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING then return false end
			local resultItemId = select(10, ...)
			return not (CRAFT_TAB[resultItemId] or ""):find(text, 1, true)
		end)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CraftingInteract", EVENT_CRAFTING_STATION_INTERACT, CraftingModeSelector)
	end
	if RD.acctVars.avtLog then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AVT_AP_TELV", EVENT_CURRENCY_UPDATE, ApTelvLog)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AVT_VET", EVENT_REWARD_TRACK_PROGRESS_GAINED, VetLog)
		if ALPHA_LIST[USER_NAME] then--<< TESTING
			ZO_PostHook(BATTLEGROUND_FINDER_KEYBOARD.filterComboBox, 'SelectItem', function(_, item)
				if not item then return end
				if not BATTLEGROUND_FINDER_KEYBOARD.filterComboBox:IsDropdownVisible() then return end
				RD.acctVars.lastBGMode = item.name
			end)
			ZO_PostHook(BATTLEGROUND_FINDER_KEYBOARD, 'RefreshFilters', function()
				local lastBGMode = RD.acctVars.lastBGMode and GetLastBGModeItem(RD.acctVars.lastBGMode)
				if lastBGMode and lastBGMode.name ~= BATTLEGROUND_FINDER_KEYBOARD.filterComboBox:GetSelectedItemData().name and BATTLEGROUND_FINDER_KEYBOARD.fragment:IsShowing() then
					BATTLEGROUND_FINDER_KEYBOARD.filterComboBox:SelectItem(lastBGMode)
				end
			end)
		end
	end
	if RD.acctVars.lootManager then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_LootManager", EVENT_LOOT_RECEIVED, LootManager)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_LootManager", EVENT_CURRENCY_UPDATE, CurrencyUpdate)
		ZO_PostHook(ItemTooltip, "SetStoreItem", TooltipLeadInfo)
		ZO_PostHook(ItemTooltip, "SetLootItem", TooltipLeadInfo)
		--ZO_PostHook(ItemTooltip, "SetBagItem", function(control, bagId, slotIndex)
			--ZO_Tooltip_AddDivider(ItemTooltip)
		--end)
		for _, i in pairs(PLAYER_INVENTORY.inventories) do
			local ListView = i.listView
			if ListView and ListView.dataTypes and ListView.dataTypes[1] and ListView:GetName() ~= "ZO_PlayerInventoryQuest" then
				local DataType = ListView.dataTypes[1]
				SecurePostHook(DataType, 'setupCallback', function(control, slot)
					if SCENE_MANAGER:GetCurrentScene() ~= STABLES_SCENE then
						NeedsAndPrice(control, slot)
					end
				end)
			end
		end
		--deconstruction (assistant)
		SecurePostHook(ZO_UniversalDeconstructionTopLevel_KeyboardPanelInventoryBackpack.dataTypes[1], "setupCallback", function(control, slot)
			NeedsAndPrice(control, slot)
		end)
		--deconstruction (crafting stations)
		SecurePostHook(ZO_SmithingTopLevelDeconstructionPanelInventoryBackpack.dataTypes[1], "setupCallback", function(control, slot)
			NeedsAndPrice(control, slot)
		end)
		--refinement (crafting stations)
		SecurePostHook(ZO_SmithingTopLevelRefinementPanelInventoryBackpack.dataTypes[1], "setupCallback", function(control, slot)
			NeedsAndPrice(control, slot)
		end)
		--improvement (crafting stations)
		SecurePostHook(ZO_SmithingTopLevelImprovementPanelInventoryBackpack.dataTypes[1], "setupCallback", function(control, slot)
			NeedsAndPrice(control, slot)
		end)
		--enchanting (crafting stations)
		SecurePostHook(ZO_EnchantingTopLevelInventoryBackpack.dataTypes[1], "setupCallback", function(control, slot)
			NeedsAndPrice(control, slot)
		end)
		--loot window
		SecurePostHook(ZO_LootAlphaContainerList.dataTypes[1], "setupCallback", function(control, slot)
			NeedsAndPrice(control, slot)
		end)
		--Trade window
		--SecurePostHook(TRADE, "AddItemToTrade", OnAddItemToTrade)
		--SecurePostHook(ZO_TradeWindow, "InitializeSlot", function(self, who, tradeIndex, name, icon, stackCount, displayQuality)
			--if who == TRADE_ME then
				--df("BYE")
			--elseif who == TRADE_THEM then
				--df("HI")
			--end
		--end)
		--Store window
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CollectionUpdate", EVENT_COLLECTION_UPDATED, RefreshStore)
		SecurePostHook(ZO_StoreManager, "SetUpBuySlot", function(self, control, slot)
			NeedsAndPrice(control, slot)
		end)
		SecurePostHook(TRADING_HOUSE, "OpenTradingHouse", function()
			if not TRADER_HOOK then
				TRADER_HOOK = true
				local oldSearch = ZO_ScrollList_GetDataTypeTable(ZO_TradingHouseBrowseItemsRightPaneSearchResults, 1).setupCallback
				local oldListing = ZO_ScrollList_GetDataTypeTable(ZO_TradingHousePostedItemsList, 2).setupCallback
					ZO_ScrollList_GetDataTypeTable(ZO_TradingHouseBrowseItemsRightPaneSearchResults, 1).setupCallback = function(control, slot)
						oldSearch(control, slot) NeedsAndPrice(control, slot) end
					ZO_ScrollList_GetDataTypeTable(ZO_TradingHousePostedItemsList, 2).setupCallback = function(control, slot)
						oldListing(control, slot) NeedsAndPrice(control, slot) end
			end
		end)
	end
	if RD.acctVars.traderEnhance then
		ZO_TradingHouseTitleLabel:SetMouseEnabled(true)
		ZO_TradingHouseTitleLabel:SetHandler("OnMouseUp", function(self, mouseButton, upInside)
			if upInside then
				PlaySound("Click")
				CycleTradingGuilds()
			end
		end)
		ZO_TradingHouseTitleLabel:SetHandler("OnMouseEnter", function(self)
			InitializeTooltip(InformationTooltip, self, BOTTOM, 0, 0)
			SetTooltipText(InformationTooltip, "CLICK TO CYCLE TRADING GUILDS")
		end)
		ZO_TradingHouseTitleLabel:SetHandler("OnMouseExit", function(self)
			ClearTooltip(InformationTooltip)
		end)
		SecurePostHook(TRADING_HOUSE, "SetCurrentMode", function(self, mode)
			if mode == ZO_TRADING_HOUSE_MODE_LISTINGS then
				zo_callLater(function()
					if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
						TraderSalesTotal.label:SetText(ZO_LocalizeDecimalNumber(GetTotalListingsValue()) .. " " .. GOLD_ICON .. " TOTAL")
						TraderSalesTotal:SetAlpha(1)
					end
				end, BASE_DELAY)
			else
				TraderSalesTotal:SetAlpha(0)
			end
		end)
		SecurePostHook(TRADING_HOUSE, "UpdateForGuildChange", function()
			local count, countmax = GetTradingHouseListingCounts()
			TraderListingCounter.label:SetText("Listings " .. tostring(count) .. " of " .. tostring(countmax))
			if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
				zo_callLater(function()
					if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
						TraderSalesTotal.label:SetText(ZO_LocalizeDecimalNumber(GetTotalListingsValue()) .. " " .. GOLD_ICON .. " TOTAL")
						TraderSalesTotal:SetAlpha(1)
					end
				end, BASE_DELAY)
			else
				TraderSalesTotal:SetAlpha(0)
			end
		end)
		SecurePostHook(TRADING_HOUSE, "OnResponseReceived", function(responseType, result)
			if result == TRADING_HOUSE_RESULT_POST_PENDING or result == TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING then
				local count, countmax = GetTradingHouseListingCounts()
				TraderListingCounter.label:SetText("Listings " .. tostring(count) .. " of " .. tostring(countmax))
				if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
					zo_callLater(function()
						if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
							TraderSalesTotal.label:SetText(ZO_LocalizeDecimalNumber(GetTotalListingsValue()) .. " " .. GOLD_ICON .. " TOTAL")
							TraderSalesTotal:SetAlpha(1)
						end
					end, BASE_DELAY)
				else
					TraderSalesTotal:SetAlpha(0)
				end
			end
		end)
		SecurePostHook(TRADING_HOUSE, "OnPendingPostItemUpdated", function(tradingHouse, slotId, isPending)
			if not isPending or not slotId or not TTC then return end
			local itemLink = GetItemLink(BAG_BACKPACK, slotId)
			if not itemLink or itemLink == "" then return end
			local priceInfo = TamrielTradeCentrePrice:GetPriceInfo(itemLink)
			if not priceInfo then return end
			local unitPrice = priceInfo[RD.acctVars.ttcPricing] or priceInfo.Avg
			if not unitPrice or unitPrice <= 0 then return end
			local stackCount = GetSlotStackSize(BAG_BACKPACK, slotId)
			local finalPrice = math.max(99, math.floor(((unitPrice * stackCount) + 1) / 100) * 100 - 1)
			TRADING_HOUSE:SetPendingPostPrice(finalPrice)
		end)
		SecurePostHook(TRADING_HOUSE, "OpenTradingHouse", function()
			zo_callLater(function() if TRADING_HOUSE_SEARCH:CanDoCommonOperation() then TRADING_HOUSE_SEARCH:DoSearch() end end, BASE_DELAY)
		end)
	end
	if RD.acctVars.pvpKillFeed then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_KillFeed", EVENT_PVP_KILL_FEED_DEATH, PvpKillFeed)
	end
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PlayerActivate", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end
---------------------------------------------
----------- SLASH COMMAND STUFF --
---------------------------------------------
local function TravelInstructions()
	df(RD_LOGO .. "/tp partialzonename => desired destination") df(RD_LOGO .. "/tp home => your primary home")
	df(RD_LOGO .. "/tp home partialhousename => owned or preview home") df(RD_LOGO .. "/tp exact@name partialhousename => other player home")
	df(RD_LOGO .. "----- SPECIAL ZONE FILTERS -----")
	for k, v in pairs(TELEPORT_FILTER) do
		df(RD_LOGO .. '"' .. k .. '"' .. " ==> " .. v)
	end
end

local function TradeLinkWait()
	if CHAT_SYSTEM.textEntry:GetEditControl():GetText() ~= "" then
		zo_callLater(function() TradeLinkWait() end, 1000)
	else
		RDTradeableItems(true)
	end
end

local function GetQualifiedPlayer(bagId, slotIndex)
	for iD = 1, GetGroupSize() do
		local playerID = GetGroupUnitTagByIndex(iD)
		local playerName = GetUnitDisplayName(playerID)
		if playerName ~= USER_NAME and string.find(GetItemBoPTradeableDisplayNamesString(bagId, slotIndex), playerName, 1, true) then
			return true
		end
	end
	return false
end

function RDTradeableItems(skipScan)--> pre-declared local
	local bagId = BAG_BACKPACK
	if not skipScan then
		for slotIndex = 0, GetBagSize(bagId) do
			local itemId = GetItemId(bagId, slotIndex)
			local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
			local itemType, specialType = GetItemType(bagId, slotIndex)
			if IsUnitInDungeon("player") then
				if IsItemBoPAndTradeable(bagId, slotIndex) and not IsKnowledgeUnknown(itemLink) and GetQualifiedPlayer(bagId, slotIndex) then
					table.insert(TRD_LNK_TAB, itemLink)
				end
			else
				if IsItemBoPAndTradeable(bagId, slotIndex) and not IsKnowledgeUnknown(itemLink) and GetQualifiedPlayer(bagId, slotIndex) then
					table.insert(TRD_LNK_TAB, itemLink)
				elseif not IsItemBound(bagId, slotIndex) and not IsItemBoPAndTradeable(bagId, slotIndex) and IsItemLinkSetCollectionPiece(itemLink) and IsItemSetCollectionPieceUnlocked(itemId) then
					table.insert(TRD_LNK_TAB, itemLink)
				end
			end
		end
	end
	local entries = math.min(5, #TRD_LNK_TAB)
	if entries > 0 then
		local links = table.concat(TRD_LNK_TAB, "-", 1, entries)
		for i = entries, 1, -1 do
			table.remove(TRD_LNK_TAB, i)
		end
		StartChatInput(links, CHAT_CHANNEL_PARTY)
		TradeLinkWait()
	else
		df(RD_LOGO .. "*Linking complete*")
		CHAT_SYSTEM.textEntry:GetEditControl():LoseFocus()
	end
end

local function RDLinkFurniture()--<< TESTING
	local bagId = BAG_BACKPACK
	for slotIndex = 0, GetBagSize(bagId) do
		local itemId = GetItemId(bagId, slotIndex)
		local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
		local itemType, specialType = GetItemType(bagId, slotIndex)
		if itemType == ITEMTYPE_FURNISHING and not IsItemBound(bagId, slotIndex) and not IsItemFromCrownStore(bagId, slotIndex) then
			table.insert(TRD_LNK_TAB, itemLink)
		end
	end
	local entries = math.min(5, #TRD_LNK_TAB)
	if entries > 0 then
		TradeLinkWait()
	else
		df(RD_LOGO .. "*Linking complete*")
		CHAT_SYSTEM.textEntry:GetEditControl():LoseFocus()
	end
end

local function RDCleanHouse()--<< TESTING
	if not IsOwnerOfCurrentHouse() then
		df("You must be inside a house you own.")
		return
	end
	local furnitureIds = {}
	local id = GetNextPlacedHousingFurnitureId(nil)
	while id do
		table.insert(furnitureIds, id)
		id = GetNextPlacedHousingFurnitureId(id)
	end
	if #furnitureIds == 0 then
		df("No placed furniture found.")
		return
	end
	if SetHousingEditorRetrieveDestination then
		SetHousingEditorRetrieveDestination(HOUSING_EDITOR_RETRIEVE_DESTINATION_BACKPACK)
	end
	local index = 1
	local function RemoveNext()
		if index > #furnitureIds then
			df("Finished picking up furniture.")
			return
		end
		local currentId = furnitureIds[index]
		index = index + 1
		local itemLink, collectibleLink = GetPlacedFurnitureLink(currentId)
		if itemLink ~= "" and GetNumBagFreeSlots(BAG_BACKPACK) == 0 then
			df("Backpack is full! Stopped early.")
			return
		end
		HousingEditorRequestRemoveFurniture(currentId)
		zo_callLater(RemoveNext, 200)
	end
	RemoveNext()
end

local function InitializeSlashCommands()
	SLASH_COMMANDS["/rdlink"] = function (option)
		if not IsUnitGrouped("player") then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("You must be grouped to share links.")) return end
		ZO_ClearTable(TRD_LNK_TAB)
		RDTradeableItems()
	end
	if not Teleport and not EasyTravel then-- Compatibility
		SLASH_COMMANDS["/tp"] = function (options)
			ZO_ClearTable(TRAVEL_TAB)
			-- for word in string.gmatch(options, "%S+") do
				-- table.insert(TP_WORDS, word)
				-- if #TP_WORDS == 2 then break end
			-- end
			local option1, option2 = string.match(options, "^%s*(%S+)%s*(%S*)")
			option1 = TELEPORT_FILTER[string.lower(option1)] or option1
			if option2 == "" then option2 = nil end
			if not option1 then TravelInstructions() return end
			if not option2 then option1 = TELEPORT_FILTER[string.lower(option1)] or option1 end
			TRAVEL_TAB.word1 = option1
			TRAVEL_TAB.word2 = option2
			TRAVEL_TAB.isPrimaryHome = (string.lower(option1) == "home" and option2 == nil)
			TRAVEL_TAB.isOtherHome = (string.lower(option1) == "home" and option2 ~= nil)
			TRAVEL_TAB.isPlayerHome = (string.find(option1, "@", 1, true) and option2 ~= nil)
			TRAVEL_TAB.isZone = (string.lower(option1) ~= "home" and option2 == nil)
			local isInvalid = (not TRAVEL_TAB.isPrimaryHome and not TRAVEL_TAB.isOtherHome and not TRAVEL_TAB.isPlayerHome and not TRAVEL_TAB.isZone)
			if isInvalid then
				TravelInstructions()
			else
				Travel()
			end
		end
	end
	SLASH_COMMANDS["/rdpvp"] = function (option)
		local addOnManager = GetAddOnManager()
		local numAddOns = addOnManager:GetNumAddOns()
		local pvpMode = false
		for addonIndex = 1, numAddOns do
			local addonName, addonTitle, addonAuthor, addonDescription, isEnabled, addonState, isOutOfDate, isLibrary = addOnManager:GetAddOnInfo(addonIndex)
			if not isEnabled and not devAddons(addonName) then pvpMode = true break end
		end
		if pvpMode then
			for addonIndex = 1, numAddOns do
				local addonName, addonTitle, addonAuthor, addonDescription, isEnabled, addonState, isOutOfDate, isLibrary = addOnManager:GetAddOnInfo(addonIndex)
				if not devAddons(addonName) then addOnManager:SetAddOnEnabled(addonIndex, true) end
			end
			ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "PvP performance mode disabled.")
		else
			for addonIndex = 1, numAddOns do
				addOnManager:SetAddOnEnabled(addonIndex, false)
				local addonName, addonTitle, addonAuthor, addonDescription, isEnabled, addonState, isOutOfDate, isLibrary = addOnManager:GetAddOnInfo(addonIndex)
				for i, v in pairs(RD.acctVars["Addon Memory"]) do
					if i ~= nil and i ~= "version" then
						if v == addonName then addOnManager:SetAddOnEnabled(addonIndex, true) end
					end
				end
			end
			ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "PvP performance mode enabled.")
		end
		zo_callLater(function() ReloadUI() end, 2000)
	end
	SLASH_COMMANDS["/rdfc"] = function (option)
		local secondsLeft = ((GetNextForwardCampRespawnTime() - GetGameTimeMilliseconds()) / 1000)
		if GetNextForwardCampRespawnTime() ~= 0 and secondsLeft > 0 then
			local respawnTime = ZO_FormatTimeAsDecimalWhenBelowThreshold(secondsLeft)
			df(RD_LOGO .. "Forward Camp Use Available In " .. tostring(respawnTime))
		else
			df(RD_LOGO .. "Forward Camp Use Available")
		end
	end
	if ALPHA_LIST[USER_NAME] then
		SLASH_COMMANDS["/rdadmin"] = function (option)--<< ADMIN STUFF
			--df(RD_LOGO .. LTBROWN_DEF:Colorize(zo_strformat("Testing text colors and other goodies!")))
			if option == "cleanhouse" then
				RDCleanHouse()
			elseif option == "linkhouse" then
				if not IsUnitGrouped("player") then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("You must be grouped to share links.")) return end
				ZO_ClearTable(TRD_LNK_TAB)
				RDLinkFurniture()
			elseif option == "baginfo" then
				local bagId = BAG_BACKPACK
				for slotIndex = 0, GetBagSize(bagId) do
					local itemId = GetItemId(bagId, slotIndex)
					local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
					local itemType, specialType = GetItemType(bagId, slotIndex)
					local itemNeeded = IsKnowledgeUnknown(itemLink)
					if itemNeeded then itemLink = (itemNeeded .. itemLink) end
					if itemLink ~= (nil or "") then
						df(itemLink .. " - " .. itemId .. " - " .. itemType .. " - " .. specialType)
					end
				end
			elseif option ~= "" then
				local links = ("|H1:item:" .. option .. ":1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h")
				StartChatInput(links, CHAT_CHANNEL_PARTY)
			end
		end
	end
end

local function AddOnLoaded(eventCode, addOnName)
	if addOnName ~= ADDON_NAME then return end
	ZO_CreateStringId("SI_BINDING_NAME_MOUNT_PLAYER", "Mount Group Member")
	ZO_CreateStringId("SI_BINDING_NAME_TRAVEL_TO_PLAYER", "Travel To Player & In Zone")
	ZO_CreateStringId("SI_BINDING_NAME_LEAVE_GROUP", "Leave Group & Exit Instance")
	if not BUI then ZO_CreateStringId("SI_BINDING_NAME_SIEGE_CAMERA_TOGGLE", "Siege Camera Toggle") end
	local defAcctVars = {
		savedPlayer = "@NotSet",
		spEverywhere = false,
		travelOutside = false,
		useDwellings = false,
		storageManager = false,
		withdrawOne = false,
		checkBankMemory = false,
		goldDeposit = false,
		goldReserve = 10000,
		apDeposit = false,
		apReserve = 0,
		telvarDeposit = false,
		telvarReserve = 0,
		voucherDeposit = false,
		junkManager = false,
		junkSilentMode = false,
		saveCraftables = true,
		junkTreasures = false,
		junkIntricates = false,
		junkStolen = false,
		junkMaps = false,
		junkKnownScripts = false,
		destroyLQStolen = false,
		destroyUnsellable = false,
		autoRecharge = false,
		lootManager = false,
		lootQuality = 2,
		showCurrency = false,
		ttcPricing = "SuggestedPrice",
		traderEnhance = false,
		avtLog = false,
		minimumAVT = 100,
		bombSens = 500,
		pvpKillFeed = false,
		pvpKillsReset = GetLastDailyReset(),
		pvpKills = 0,
		pvpDeaths = 0,
		chatNotify = false,
		fontBoost = false,
		lockArmory = false,
		stackAttributes = false,
		companionRapport = false,
		skipDialogs = false,
		spamFilter = false,
		autoQueue = false,
		autoRepair = false,
		combatReticle = false,
		craftingSearch = false,
	}
	local defWorldVars = {
		vetProg = 0,
		["Bank Memory"] = {},
		["Teleport Housing"] = {},
	}
	-- local defCharVars = {
		-- worldName = GetWorldName(),
		-- origName = GetUnitName("player"),
		-- origClass = GetUnitClass("player"),
	-- }
	local defJunkVars = {
	}
	local defAddonVars = {
	}
	--local defBankVars = {
	--}
	RD.acctVars = ZO_SavedVars:NewAccountWide( RD.svName, RD.svVersion, nil, defAcctVars )
	RD.worldVars = ZO_SavedVars:NewAccountWide( RD.svName, RD.svVersion, GetWorldName(), defWorldVars )
	--RD.charVars = ZO_SavedVars:NewAccountWide( RD.svName, RD.svVersion, GetCurrentCharacterId(), defCharVars )
	RD.junkMemory = ZO_SavedVars:NewAccountWide( RD.svName, RD.svVersion, "Junk Memory", defJunkVars )
	RD.addonMemory = ZO_SavedVars:NewAccountWide( RD.svName, RD.svVersion, "Addon Memory", defAddonVars )
	--RD.bankMemory = ZO_SavedVars:NewAccountWide( RD.svName, RD.svVersion, GetWorldName() .. " Bank Memory", defBankedVars )
	if RD.acctVars.bombSensitivity then RD.acctVars.bombSens = RD.acctVars.bombSensitivity RD.acctVars.bombSensitivity = nil end
	RD.acctVars[GetWorldName() .. " Bank Memory"] = nil
	RD.acctVars[GetCurrentCharacterId()] = nil
	RD.acctVars[GetUnitName("player")] = nil
	RD.acctVars["Banked Memory"] = nil
	RD.acctVars.useFavorites = nil
	RD.acctVars.reverseOrder = nil
	RD.acctVars.balanceDisplay = nil
	RD.acctVars.withdrawAmount = nil
	RD.acctVars.bankManager = nil
	RD.acctVars.bankALL = nil
	RD.acctVars.storageAll = nil
	RD.acctVars.noDeposit = nil
	--RD.acctVars.travelHome = nil--<< SAVE
	InitializeSettingsPanel()
	InitializeSettings()
	InitializeSlashCommands()
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
	if GetTimeStamp() > (RD.acctVars.pvpKillsReset + 86400) then SetClearKillFeed() end
end
EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, AddOnLoaded)