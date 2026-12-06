RidinDirty = {
	name = "RidinDirty",
	author = "@sinnereso",
	version = "2026.12.05",
	svName = "RidinDirtyVars",
	svVersion = 1,
}
-- Constants --
local RD = RidinDirty
local ADDON_NAME = RidinDirty.name
local ADDON_AUTHOR = RidinDirty.author
local LAM2 = LibAddonMenu2
local LCM = LibCustomMenu
local TTC = TamrielTradeCentre
local LCK = LibCharacterKnowledge
local RD_LOGO = "|c6666FF[RD]|r "
local GOLD_ICON = " |t18:18:/esoui/art/currency/currency_gold.dds|t"
local AP_ICON = " |t18:18:/esoui/art/currency/alliancepoints.dds|t"
local TELVAR_ICON = " |t18:18:/esoui/art/currency/currency_telvar.dds|t"
local VOUCHER_ICON = " |t18:18:/esoui/art/currency/currency_writvoucher.dds|t"
local VETERANCY_ICON = " |t18:18:/esoui/art/notifications/notificationicon_veterancyrankrewards.dds|t"
local SEARCH_DELAY = 300
-- Variables --
local CUSTOM_WITHDRAW_SLOT
local TP_PLAYER = nil
local TP_HOUSE = nil
local HAS_PASSENGER = false
local PASSENGER_NAME = ""
local CHAT_HOOK = false
local TRADER_HOOK = false

local AVP_PROCESSING = false
local AVP_DATA = {
	allianceGained = 0,
	telvarDifference = 0,
	veterancyGained = 0,
	}
local TICK_REASON = nil
local REASON_INFO = nil
local TRADE_LINK_TABLE = {}
local CRAFT_SEARCH_TABLE = {}
local DPS_STATS = { damageDone = 0 }
local DPS_RESULTS = {
    [ACTION_RESULT_DAMAGE] = true,
    [ACTION_RESULT_CRITICAL_DAMAGE] = true,
    [ACTION_RESULT_DOT_TICK] = true,
    [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
    [ACTION_RESULT_BLOCKED_DAMAGE] = true,
	[ACTION_RESULT_DAMAGE_SHIELDED] = true,
}
-- Required Pre-declarations for Special Controls & Functions --
local TravelToHome, TeleportZone, JunkMemoryWindow, WithdrawTake, ArmoryUnlock, RDBopTradeable, RDUnboundSets
---------------------------------------------
--------- HELPER FUNCTIONS --
---------------------------------------------
local function InAlphaList(name)
	local names = {
	"@sinnereso",
	"@MisBHaven",
	"@snipareso",
	}
	for _, userName in ipairs(names) do
		if userName == name then return true end
	end
	return false
end

local function InPvpZone()
	if IsPlayerInAvAWorld() or IsActiveWorldBattleground() then
		return true
	end
	return false
end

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
	if data.displayName == GetUnitDisplayName("player") then return end
	AddCustomMenuItem("Save for RidinDirty", function() SavePlayer(data.displayName) end)
end
--IsCollectibleUnlocked(GetCollectibleIdFromLink(itemLink))--if itemType == ITEMTYPE_COLLECTIBLE
local function IsKnowledgeUnknown(itemLink)
	local itemId = GetItemLinkItemId(itemLink)
	local itemType, specialType = GetItemLinkItemType(itemLink)
	if IsItemLinkSetCollectionPiece(itemLink) and not IsItemSetCollectionPieceUnlocked(itemId) then return "|cFB2C36(+)|r" end
	if LCK then
		if specialType == SPECIALIZED_ITEMTYPE_COLLECTIBLE_STYLE_PAGE and CanItemLinkBeUsedToLearn(itemLink) then return "|cFB2C36(+)|r" end
		if LCK.GetItemKnowledgeForCharacter(itemId, nil, GetCurrentCharacterId()) == LCK.KNOWLEDGE_UNKNOWN then return "|cFB2C36(+)|r" end
		local characters = LCK.GetItemKnowledgeList(itemLink)
		for i = 1, GetNumCharacters() do
			local charName, charGender, charLevel, charClassID, charRaceID, charAlliance, charID, charLocatonID = GetCharacterInfo(i)
			for c, character in ipairs(characters) do
				if (character.id == charID) then
					if LCK.GetItemKnowledgeForCharacter(itemId, nil, charID) == LCK.KNOWLEDGE_UNKNOWN then return "|cff8000(+)|r" end
				end
			end
		end
	else
		if CanItemLinkBeUsedToLearn(itemLink) then return "|cFB2C36(+)|r" end
		if itemType == ITEMTYPE_CRAFTED_ABILITY_SCRIPT then
			local isItemUseTypeCraftedAbilityScript = GetItemLinkItemUseType(itemLink) == ITEM_USE_TYPE_CRAFTED_ABILITY_SCRIPT
			local craftedAbilityScriptId = isItemUseTypeCraftedAbilityScript and GetItemLinkItemUseReferenceId(itemLink) or 0
			if not IsCraftedAbilityScriptUnlocked(craftedAbilityScriptId) then return "|cFB2C36(+)|r" end
		end
	end
	return false
end

local function GetLastDailyReset()
	local utcReset = {["NA Megaserver"] = 10, ["EU Megaserver"] = 3, ["PTS"] = 10,}
	local time = os.time()
	local local_table = os.date("*t", time)
	local_table.isdst = false
	local utc_table = os.date("!*t", time)
	local local_sec = os.time(local_table)
	local utc_sec = os.time(utc_table)
	local offset = os.difftime(local_sec, utc_sec) / 3600
	local t = os.date("!*t", time)
	t.hour = (utcReset[GetWorldName()] + offset)
	local lastReset = os.time({year = t.year, month = t.month, day = t.day, hour = t.hour, min = 0, sec = 0})
	if lastReset > time then lastReset = lastReset - 86400 end
	--df("Last Reset: " .. tostring(os.date("%Y-%m-%d %H:%M:%S", lastReset)) .. ", Stamp: " .. tostring(lastReset) .. ", Timezone: (" .. tostring(offset) .. ")")
	return lastReset
end

--/script df(tostring(DistanceToUnit("group1")))--player--companion--reticleover--reticleovertarget--groupX--groupXcompanion--playerpetX
local function DistanceToUnit(unitID)
	local _, selfX, selfY, selfH = GetUnitWorldPosition("player")
	local _, targetX, targetY, targetH = GetUnitWorldPosition(unitID)
	local nDistance = zo_distance3D(targetX, targetY, targetH, selfX, selfY, selfH) / 100
	return nDistance
end

local function GetPassengerName()
	local displayNamePref
	for iD = 1, GetGroupSize() do
		local playerID = GetGroupUnitTagByIndex(iD)
		local charName = GetUnitName(playerID)
		local displayName = GetUnitDisplayName(playerID)
		local mountedState, hasEnabledGroupMount, hasFreePassengerSlot = GetTargetMountedStateInfo(displayName)
		if mountedState == MOUNTED_STATE_MOUNT_PASSENGER and DistanceToUnit(playerID) < 0.1 then
			if not ZO_ShouldPreferUserId() then displayNamePref = charName else displayNamePref = displayName end
			displayNamePref = zo_strformat("<<1>>", displayNamePref)--<< Strip genders
			PASSENGER_NAME = displayNamePref
			return displayNamePref
		end
	end
	return "UNKNOWN"
end

local function PassengerStateChange(eventCode, isMounted)
	local mountedState, hasEnabledGroupMount, hasFreePassengerSlot = GetTargetMountedStateInfo(GetUnitDisplayName("player"))
	if mountedState ~= MOUNTED_STATE_MOUNT_RIDER or not hasEnabledGroupMount then
		HAS_PASSENGER = false
		return
	elseif mountedState == MOUNTED_STATE_MOUNT_RIDER and hasEnabledGroupMount and hasFreePassengerSlot and HAS_PASSENGER then
		HAS_PASSENGER = false CENTER_SCREEN_ANNOUNCE:AddMessage( 0, CSA_CATEGORY_SMALL_TEXT, "New_Mail", ("|cC99912" .. tostring(PASSENGER_NAME) .. " has dismounted|r"), nil, nil, nil, nil, nil, 5000, nil)
	elseif mountedState == MOUNTED_STATE_MOUNT_RIDER and hasEnabledGroupMount and not hasFreePassengerSlot and not HAS_PASSENGER then
		HAS_PASSENGER = true CENTER_SCREEN_ANNOUNCE:AddMessage( 0, CSA_CATEGORY_SMALL_TEXT, "New_Mail", ("|cC99912" .. tostring(GetPassengerName()) .. " is RidinDirty|r"), nil, nil, nil, nil, nil, 5000, nil)
	end
	if mountedState == MOUNTED_STATE_MOUNT_RIDER and hasEnabledGroupMount then zo_callLater(function() PassengerStateChange() end, 1000) end
end
--MAX_JOURNAL_QUESTS do
local function HasWritQuest()
	for quest = 1, GetNumJournalQuests() + 1 do
		if GetJournalQuestType(quest) == QUEST_TYPE_CRAFTING then return true end
	end
	return false
end
--if RD.acctVars.autoRecharge then zo_callLater(function() BrokenGearCheck() end, 2000) end--<< RUN AUTO RECHARGE IF ENABLED
local function BrokenGearCheck()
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
local function GetHomeCampLeadScore()
	for index = 1, GetNumCampaignAllianceLeaderboardEntries(GetAssignedCampaignId(), GetUnitAlliance("player")) do
		local isPlayer, rank, name, points, class, displayName = GetCampaignAllianceLeaderboardEntryInfo(GetAssignedCampaignId(), GetUnitAlliance("player"), index)
		if isPlayer then
			return rank, ZO_LocalizeDecimalNumber(points)
		end
	end
	return false
end
--/script SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, oldState, newState) d(scene:GetName() .. " " .. newState) end)
local function GetLowPopCyroCampaignId()
	QueryCampaignSelectionData()
	for index = 1, GetNumSelectionCampaigns() do
		local campaignId = GetSelectionCampaignId(index)
		local campaignPopEstimate = GetSelectionCampaignPopulationData(index, GetUnitAlliance("player"))
		if not IsImperialCityCampaign(campaignId) and not CanCampaignBeAllianceLocked(campaignId) and campaignPopEstimate <= 2 then return campaignId end
	end
	return false
end

local function GetLastBGModeItem(modeName)
    for i, item in ipairs(BATTLEGROUND_FINDER_KEYBOARD.filterComboBox.m_sortedItems) do
        if item.name == modeName then return item end
    end
end

local function GetVeterancyTier()
	local trackType = REWARD_TRACK_TYPE_AVA_VETERANCY
	local _, currTierIndex, currProgress = GetInfoForRewardTrack(trackType, GetActiveReferenceTrackIdsForRewardTrackType(trackType))
	CURRENT_TIER_INDEX = currTierIndex
end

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


-- /script df(tostring(GetPlayerActiveZoneName()))
local function InZoneWhitelist(value)
	local zones = {
	"Alik'r Desert",
	"Apocrypha",
	"Artaeum",
	"Auridon",
	"Bal Foyen",
	"Bangkorai",
	"Betnikh",
	"Blackreach: Arkthzand Cavern",
	"Blackreach: Greymoor Caverns",
	"Blackwood",
	"Bleakrock Isle",
	"Clockwork City",
	"Coldharbour",
	"Craglorn",
	"Deshaan",
	"Eastmarch",
	"Fargrave",
	"Galen",
	"Glenumbra",
	"Gold Coast",
	"Grahtwood",
	"Greenshade",
	"Hew's Bane",
	"High Isle",
	"Khenarthi's Roost",
	"Malabal Tor",
	"Murkmire",
	"Night Market",
	"Northern Elsweyr",
	"Reaper's March",
	"Rivenspire",
	"Shadowfen",
	"Southern Elsweyr",
	"Solstice",
	"Stirk",
	"Stonefalls",
	"Stormhaven",
	"Stros M'Kai",
	"Summerset",
	"Telvanni Peninsula",
	"The Brass Fortress",
	"The Deadlands",
	"The Reach",
	"The Rift",
	"The Scholarium",
	"The Shambles",
	"Tideholm",
	"Vvardenfell",
	"Western Skyrim",
	"West Weald",
	"Wrothgar",
	}
	for _, zoneName in ipairs(zones) do
		if zoneName == value then return true end
	end
	return false
end
--<< /script df(tostring(GetCurrentZoneHouseId()))-- /script df("HouseName --> " .. GetHousingLink(106, RidinDirty.author))
local function GetHouseID(value)
	local playerHouses = {
	["Mara's Kiss Public House"] = 1,
	["The Rosy Lion"] = 2,
	["The Ebony Flask Inn Room"] = 3,
	["Barbed Hook Private Room"] = 4,
	["Sisters of the Sands Apartment"] = 5,
	["Flaming Nix Deluxe Garret"] = 6,
	["Black Vine Villa"] = 7,
	["Cliffshade"] = 8,
	["Mathiisen Manor"] = 9,
	["Humblemud"] = 10,
	["The Ample Domicile"] = 11,
	["Stay-Moist Mansion"] = 12,
	["Snugpod"] = 13,
	["Bouldertree Refuge"] = 14,
	["The Gorinir Estate"] = 15,
	["Captain Margaux's Place"] = 16,
	["Ravenhurst"] = 17,
	["Gardner House"] = 18,
	["Kragenhome"] = 19,
	["Velothi Reverie"] = 20,
	["Quondam Indorilia"] = 21,
	["Moonmirth House"] = 22,
	["Sleek Creek House"] = 23,
	["Dawnshadow"] = 24,
	["Cyrodilic Jungle House"] = 25,
	["Domus Phrasticus"] = 26,
	["Strident Springs Demesne"] = 27,
	["Autumn's-Gate"] = 28,
	["Grymharth's Woe"] = 29,
	["Old Mistveil Manor"] = 30,
	["Hammerdeath Bungalow"] = 31,
	["Mournoth Keep"] = 32,
	["Forsaken Stronghold"] = 33,
	["Twin Arches"] = 34,
	["House of the Silent Magnifico"] = 35,
	["Hunding's Palatial Hall"] = 36,
	["Serenity Falls Estate"] = 37,
	["Daggerfall Overlook"] = 38,
	["Ebonheart Chateau"] = 39,
	["Grand Topal Hideaway"] = 40,
	["Earthtear Cavern"] = 41,
	["Saint Delyn Penthouse"] = 42,
	["Amaya Lake Lodge"] = 43,
	["Ald Velothi Harbor House"] = 44,
	["Tel Galen"] = 45,
	["Linchal Grand Manor"] = 46,
	["Coldharbour Surreal Estate"] = 47,
	["Hakkvild's High Hall"] = 48,
	["Exorcised Coven Cottage"] = 49,
	["Pariah's Pinnacle"] = 54,
	["The Orbservatory Prior"] = 55,
	["The Erstwhile Sanctuary"] = 56,
	["Princely Dawnlight Palace"] = 57,
	["Golden Gryphon Garret"] = 58,
	["Alinor Crest Townhouse"] = 59,
	["Colossal Aldmeri Grotto"] = 60,
	["Hunter's Glade"] = 61,
	["Grand Psijic Villa"] = 62,
	["Enchanted Snow Globe Home"] = 63,
	["Lakemire Xanmeer Manor"] = 64,
	["Frostvault Chasm"] = 65,
	["Elinhir Private Arena"] = 66,
	["Sugar Bowl Suite"] = 68,
	["Jode's Embrace"] = 69,
	["Hall of the Lunar Champion"] = 70,
	["Moon-Sugar Meadow"] = 71,
	["Wraithhome"] = 72,
	["Lucky Cat Landing"] = 73,
	["Potentate's Retreat"] = 74,
	["Forgemaster Falls"] = 75,
	["Thieves' Oasis"] = 76,
	["Snowmelt Suite"] = 77,
	["Proudspire Manor"] = 78,
	["Bastion Sanguinaris"] = 79,
	["Stillwaters Retreat"] = 80,
	["Antiquarian's Alpine Gallery"] = 81,
	["Shalidor's Shrouded Realm"] = 82,
	["Stone Eagle Aerie"] = 83,
	["Kushalit Sanctuary"] = 85,
	["Varlaisvea Ayleid Ruins"] = 86,
	["Pilgrim's Rest"] = 87,
	["Water's Edge"] = 88,
	["Pantherfang Chapel"] = 89,
	["Doomchar Plateau"] = 90,
	["Sweetwater Cascades"] = 91,
	["Ossa Accentium"] = 92,
	["Agony's Ascent"] = 93,
	["Seaveil Spire"] = 94,
	["Ancient Anchor Berth"] = 95,
	["Highhallow Hold"] = 96,
	["Fogbreak Lighthouse"] = 98,
	["Fair Winds"] = 99,
	["Journey's End Lodgings"] = 100,
	["Emissary's Enclave"] = 101,
	["Shadow Queen's Labyrinth"] = 102,
	["Sword-Singer's Redoubt"] = 103,
	["Kelesan'ruhn"] = 104,
	["Gladesong Arboretum"] = 105,
	["Tower of Unutterable Truths"] = 106,
	["Willowpond Haven"] = 107,
	["Zhan Khaj Crest"] = 108,
	["Rosewine Retreat"] = 109,
	["Merryvine Estate"] = 110,
	["Seabloom Villa"] = 111,
	["Haven of the Five Companions"] = 112,
	["Kthendral Deep Mines"] = 113,
	["Grand Gallery of Tamriel"] = 114,
	["Shattered Mirror Isle"] = 115,
	["Castle Skingrad"] = 116,
	["Bismuth Steam Baths"] = 117,
	["Sleepy Sloth"] = 118,
	["Theater of the Ancestors"] = 119,
	["Hiddenspring Cottage"] = 120,
	["Wildgrown Chapel of Julianos"] = 121,
	["Cradle of the Worm Colossus"] = 122,
	["Druidspring Conservatory"] = 123,
	["Night's Den"] = 124,
	["Buccaneer Bay"] = 125,
	["Rogue's Refuge"] = 128,
	["Dancing Waters Wellspring"] = 129,
	["Star-Gazer's Vigil"] = 130,
	["Grotto of Desires"] = 131,
	["Sheogorad Chateau"] = 132,
	------
	["Shimmerfrost Vale"] = 134,
	}
	for houseName, houseId in pairs(playerHouses) do
		if string.find(string.lower(houseName), string.lower(value), 1, true) ~= nil then return houseId end
	end
	return nil
end
--|H1:item:190013:1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h
local function InLootWhitelist(value)
	local items = {
	114895,--heartwood
	114892,--mundane rune
	114894,--decorative wax
	139411,--aurbic amber
	139409,--dawn prism
	139412,--gilding wax
	139414,--slaughterstone
	56862,--fortified nirncrux
	56863,--potent nirncrux
	68342,--hakeijo
	166045,--indeko
	------
	--204881,--luminous ink
	--114889,--regulas
	--114890,--bast
	--114891,--clean pelt
	--114893,--alchemical resin
	--135161,--ochre
	------
	141731,--keep recall stone
	29533,--ald forward camp
	29534,--pact forward camp
	29535,--dag forward camp
	64515,--ald cold fire balista
	64516,--pact cold fire balista
	64517,--dag cold fire balista
	64512,--ald cold fire treb
	64513,--pact cold fire treb
	64514,--dag cold fire treb
	64520,--ald cold stone treb
	64519,--pact cold stone treb
	64518,--dag cold stone treb
	------
	178470,--Hidden Treasure Bag
	197790,--Research Portfolio
	188144,--Fallen Knight's Pack
	187747,--Hidden Wallet
	135005,--Prisoner's Ragged Style Box
	78003,--Large Laundered Shipment
	79677,--Assassin's Potion Kit
	43757,--Wet Gunny Sac
	126012,--Waterlogged Strong Box
	197853,--Abyss-Drenched Folio Volume
	217654,--Algae-Laden Sunport Pack
	224302,--Wondrous Nowhere Keys
	227312,--Sack of Pirate Gold
	------
	--187909,--Tribute Roister Purse
	--134583,--Trans Geode 1
	--171531,--Trans Geode 3
	--134622,--Uncracked Trans Geode 1-3
	------
	}
	for _, itemId in ipairs(items) do
		if itemId == value then return true end
	end
	return false
end
---------------------------------------------
------ CONTROLS & ANIMATIONS
---------------------------------------------
-- Ouroboros Hourglass Animation --
local HourGlass = WINDOW_MANAGER:CreateTopLevelWindow("HourGlass")
--HourGlass = WINDOW_MANAGER:CreateControl("HourGlass", GuiRoot, CT_CONTROL)
HourGlass:SetAnchor(CENTER, GuiRoot, TOP, 0, 300)
--HourGlass:SetParent(GuiRoot)
HourGlass:SetDimensions(64,64)
HourGlass.image = WINDOW_MANAGER:CreateControl("HourGlassImage", HourGlass, CT_TEXTURE)
HourGlass.image:SetAnchorFill(HourGlass)
--HourGlass.image:SetTexture("/esoui/art/screens_app/load_ourosboros.dds")--original
HourGlass.image:SetTexture("/esoui/art/login/credits_ourosboros.dds")
HourGlass.label = WINDOW_MANAGER:CreateControl("HourGlassLabel", HourGlass, CT_LABEL)
HourGlass.label:SetAnchor(CENTER, HourGlass, CENTER, 0, -60)
HourGlass.label:SetColor(128,128,0,0.8)
HourGlass.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
HourGlass.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
HourGlass.label:SetFont("ZoFontWinH2")
HourGlass.label:SetText ("")
HourGlass.animation = ANIMATION_MANAGER:CreateTimelineFromVirtual("LoadIconAnimation", HourGlass.image)
HourGlass.animation:GetFirstAnimation():SetDuration(6000)
--HourGlass:SetTopmost()
local hourglassFrag = ZO_SimpleSceneFragment:New(HourGlass)
HourGlass:SetHidden(true)

-- Combat Indicator --
local InCombat = WINDOW_MANAGER:CreateTopLevelWindow("InCombat")
--InCombat = WINDOW_MANAGER:CreateControl("InCombat", GuiRoot, CT_CONTROL)
InCombat:SetAnchor(CENTER, GuiRoot, CENTER)
InCombat:SetDimensions(32,32)
InCombat.image = WINDOW_MANAGER:CreateControl("InCombatImage", InCombat, CT_TEXTURE)
InCombat.image:SetAnchorFill(InCombat)
InCombat.image:SetTexture("/esoui/art/mainmenu/menubar_map_up.dds")
InCombat.image:SetTransformRotationZ(math.rad(45))
InCombat.image:SetColor(128,0,0,1)
--InCombat:SetTopmost()
local combatFrag = ZO_SimpleSceneFragment:New(InCombat)
InCombat:SetHidden(true)

-- DPS Meter Indicator --
local DPSMeter = WINDOW_MANAGER:CreateTopLevelWindow("DPSMeter")
DPSMeter:SetAnchor(LEFT, GuiRoot, CENTER, 50, -4)
DPSMeter:SetDimensions(128,20)
DPSMeter.label = WINDOW_MANAGER:CreateControl("DPSLabel", DPSMeter, CT_LABEL)
DPSMeter.label:SetAnchorFill(DPSMeter)
DPSMeter.label:SetFont("ZoFontWinH3")
DPSMeter.label:SetText("")
DPSMeter.label:SetColor(128,128,128,1)
local dpsFrag = ZO_SimpleSceneFragment:New(DPSMeter)
DPSMeter:SetHidden(true)

-- Taunt Timer Indicator --
local TauntCounter = WINDOW_MANAGER:CreateTopLevelWindow("TauntCounter")
--TauntCounter = WINDOW_MANAGER:CreateControl("TauntCounter", GuiRoot, CT_CONTROL)
TauntCounter:SetAnchor(CENTER, GuiRoot, CENTER)
TauntCounter:SetDimensions(32,32)
TauntCounter.label = WINDOW_MANAGER:CreateControl("TauntCounterLabel", TauntCounter, CT_LABEL)
TauntCounter.label:SetAnchor(CENTER, TauntCounter, CENTER, 0, 0)
TauntCounter.label:SetColor(128,128,128,1)
TauntCounter.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
TauntCounter.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
TauntCounter.label:SetFont("ZoFontWinH3")
TauntCounter.label:SetText ("")
--TauntCounter:SetTopmost()
local tauntFrag = ZO_SimpleSceneFragment:New(TauntCounter)
TauntCounter:SetHidden(true)

-- Trader Listing Count Indicator --
--TraderListingCounter = WINDOW_MANAGER:CreateTopLevelWindow("TraderListingCounter")
local TraderListingCounter = WINDOW_MANAGER:CreateControl("TraderListingCounter", ZO_TradingHouse, CT_CONTROL)
TraderListingCounter:SetAnchor(BOTTOM, ZO_TradingHouse, TOP, 0, 10)
TraderListingCounter:SetParent(ZO_TradingHouse)
TraderListingCounter:SetDimensions(64,64)
TraderListingCounter.label = WINDOW_MANAGER:CreateControl("TraderListingCounterLabel", TraderListingCounter, CT_LABEL)
TraderListingCounter.label:SetAnchor(CENTER, TraderListingCounter, CENTER, 0, 0)
TraderListingCounter.label:SetColor(128,128,128,1)
TraderListingCounter.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
TraderListingCounter.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
TraderListingCounter.label:SetFont("ZoFontWinH2")
TraderListingCounter.label:SetText ("")
--TraderListingCounter:SetTopmost()
local traderListingFrag = ZO_SimpleSceneFragment:New(TraderListingCounter)
TraderListingCounter:SetHidden(true)

-- Trader Sales Total Indicator --
--TraderSalesTotal = WINDOW_MANAGER:CreateTopLevelWindow("TraderSalesTotal")
local TraderSalesTotal = WINDOW_MANAGER:CreateControl("TraderSalesTotal", ZO_TradingHouse, CT_CONTROL)
TraderSalesTotal:SetAnchor(TOP, TraderListingCounter, BOTTOM, 0, -20)
TraderSalesTotal:SetParent(ZO_TradingHouse)
TraderSalesTotal:SetDimensions(64,64)
TraderSalesTotal.label = WINDOW_MANAGER:CreateControl("TraderSalesTotalLabel", TraderSalesTotal, CT_LABEL)
TraderSalesTotal.label:SetAnchor(CENTER, TraderSalesTotal, CENTER, 0, 0)
TraderSalesTotal.label:SetColor(128,128,128,1)
TraderSalesTotal.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
TraderSalesTotal.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
TraderSalesTotal.label:SetFont("ZoFontWinH2")
TraderSalesTotal.label:SetText ("")
--TraderSalesTotal:SetTopmost()
local traderSalesFrag = ZO_SimpleSceneFragment:New(TraderSalesTotal)
TraderSalesTotal:SetHidden(true)
TraderSalesTotal:SetAlpha(0)

-- ArmoryUnlock Button --
--ArmoryLock = WINDOW_MANAGER:CreateTopLevelWindow("ArmoryLock")
local ArmoryLock = WINDOW_MANAGER:CreateControl("ArmoryLock", ZO_Armory_Keyboard_TopLevelTitleSectionHeader, CT_BUTTON)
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
local CraftSearch = CreateControlFromVirtual("CraftSearch", PROVISIONER.provisioningFiltersControl, "ZO_InventorySearchTemplate")
CraftSearch:SetAnchor(TOPLEFT, PROVISIONER.control:GetNamedChild("MenuBarDivider"), BOTTOMLEFT, 20, -48)
CraftSearch:SetWidth(160)
local CraftSearchBox = CraftSearch:GetNamedChild("Box")
CraftSearchBox:SetHandler("OnTextChanged", function() PROVISIONER:DirtyRecipeList() end)
CraftSearchBox:SetHandler("OnEnter", function(self) self:LoseFocus() end)
CraftSearch:SetHidden(true)

-- Custom Withdraw Popup Window --
local CustomWithdrawBox = WINDOW_MANAGER:CreateTopLevelWindow("CustomWithdrawBox")
CustomWithdrawBox:SetDimensions(128, 60)
CustomWithdrawBox:SetClampedToScreen(true)
CustomWithdrawBox:SetDrawTier(DT_HIGH)
CustomWithdrawBox.label = WINDOW_MANAGER:CreateControl("CustomWithdrawBoxlabel", CustomWithdrawBox, CT_LABEL)
CustomWithdrawBox.label:SetFont("ZoFontGameLarge")
CustomWithdrawBox.label:SetText("- WITHDRAW -")
CustomWithdrawBox.label:SetColor(1, 1, 1, 1)
CustomWithdrawBox.label:SetAnchor(TOP, CustomWithdrawBox, TOP, 0, 6)
CustomWithdrawBox.BG = WINDOW_MANAGER:CreateControl("CustomWithdrawBoxBG", CustomWithdrawBox, CT_BACKDROP)
CustomWithdrawBox.BG:SetAnchorFill(CustomWithdrawBox)
CustomWithdrawBox.BG:SetCenterColor(0.05, 0.05, 0.05, 0.9)
CustomWithdrawBox.BG:SetEdgeColor(0.5, 0.5, 0.4, 1)
CustomWithdrawBox.BG:SetEdgeTexture(nil, 2, 2, 2)
CustomWithdrawBox.editbox = WINDOW_MANAGER:CreateControlFromVirtual("CustomWithdrawBoxEditBox", CustomWithdrawBox.BG, "ZO_DefaultEdit")
CustomWithdrawBox.editbox:ClearAnchors()
CustomWithdrawBox.editbox:SetAnchor(BOTTOM, CustomWithdrawBox, BOTTOM, 0, -8)
CustomWithdrawBox.editbox:SetTextType(TEXT_TYPE_NUMERIC_UNSIGNED_INT)
CustomWithdrawBox.editbox:SetMaxInputChars(4)
CustomWithdrawBox.editbox:SetDimensions(36, 20)
CustomWithdrawBox.editbox:SetDefaultText("Qty:")
CustomWithdrawBox.editbox:SetHandler("OnEnter", function(self)
	local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(CUSTOM_WITHDRAW_SLOT)
	local stackCount = GetSlotStackSize(bagId, slotIndex)
	local text = tonumber(self:GetText()) or 0
	local amount = math.min(text, stackCount - 1)
	if amount > 0 then
		WithdrawTake(CUSTOM_WITHDRAW_SLOT, amount)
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
CustomWithdrawBox.editboxBG = WINDOW_MANAGER:CreateControl("CustomWithdrawBoxEditBoxBG", CustomWithdrawBox.editbox, CT_BACKDROP)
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
			local formattedText, saveTarget, _, originalText = origFormat(channelType, fromName, text, isCustomerService, fromDisplayName)
			return formattedText, saveTarget, fromDisplayName, originalText
		end)
	elseif not CHAT_HOOK and RD.acctVars.spamFilter then
		CHAT_HOOK = true
		local origFormat = CHAT_ROUTER:GetRegisteredMessageFormatters()[EVENT_CHAT_MESSAGE_CHANNEL]
		CHAT_ROUTER:RegisterMessageFormatter(EVENT_CHAT_MESSAGE_CHANNEL, function(channelType, fromName, text, isCustomerService, fromDisplayName)
			text = string.gsub(text, ".-(|H.:guild:.-|h.-|h).*", "[SPAM]: %1")
			local formattedText, saveTarget, _, originalText = origFormat(channelType, fromName, text, isCustomerService, fromDisplayName)
			return formattedText, saveTarget, fromDisplayName, originalText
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
	PassengerStateChange()
end
---------------------------------------------
-------- MOUNT GROUP MEMBER --
---------------------------------------------
function RD.MountPlayer()-->> Global Keybind
	if IsUnitDeadOrReincarnating("player") then return end
	local displayNamePref
	local isMountable = false
	for iD = 1, GetGroupSize() do
		local playerID = GetGroupUnitTagByIndex(iD)
		local playerCharName = GetUnitName(playerID)
		local playerDisplayName = GetUnitDisplayName(playerID)
		local mountedState, hasEnabledGroupMount, hasFreePassengerSlot = GetTargetMountedStateInfo(playerDisplayName)
		if mountedState == MOUNTED_STATE_MOUNT_RIDER and hasEnabledGroupMount and hasFreePassengerSlot then isMountable = true else isMountable = false end
		if not ZO_ShouldPreferUserId() then displayNamePref = playerCharName else displayNamePref = playerDisplayName end
		displayNamePref = zo_strformat("<<1>>", displayNamePref)--<< Strip genders
		if playerDisplayName ~= GetUnitDisplayName("player") and IsUnitOnline(playerID) and IsUnitInGroupSupportRange(playerID) and isMountable and DistanceToUnit(playerID) < 5.0 then
			if IsMounted() then CallSecureProtected("ToggleMount") end
			CENTER_SCREEN_ANNOUNCE:AddMessage( 0, CSA_CATEGORY_SMALL_TEXT, "New_Mail", ("|cC99912Mounting " .. displayNamePref .. "|r"), nil, nil, nil, nil, nil, 5000, nil)
			UseMountAsPassenger(playerDisplayName)
			return
		end
	end
	ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "No group member in range.")
end
---------------------------------------------
------- TELEPORT FUNCTIONS --
---------------------------------------------
-- Teleport to Your Primary Home --
local function QueueDeathState()
	if IsUnitDead("player") then
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueState", EVENT_PLAYER_COMBAT_STATE)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
		HourGlass:SetAlpha(0)
		HourGlass.animation:Stop()
	end
end

local function TeleportHomeQueue()
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueState", EVENT_PLAYER_COMBAT_STATE)
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
	HourGlass:SetAlpha(0)
	HourGlass.animation:Stop()
	TravelToHome()
end

local function TeleportHomeQueueOn()
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QueueState", EVENT_PLAYER_COMBAT_STATE, TeleportHomeQueue)
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED, QueueDeathState)
	EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "player")
	PlaySound("GuildRoster_Added")
	HourGlass.label:SetText (RD_LOGO .. "Travel Home Combat Queued")
	HourGlass:SetAlpha(1)
	HourGlass.animation:PlayForward()
	if SCENE_MANAGER:GetCurrentScene() == HUD_SCENE and GetUnitGender("player") == GENDER_MALE then
		if IsCollectibleUnlocked(9863) then DoCommand("/ritualcasting") end
	else
		if IsCollectibleUnlocked(9004) then DoCommand("/dayoflights") end
	end
end

local function TeleportHomeQueueOff()
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueState", EVENT_PLAYER_COMBAT_STATE)
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
	HourGlass:SetAlpha(0)
	HourGlass.animation:Stop()
end

function TravelToHome()--> pre-declared local
	if InPvpZone() then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("You cannot travel from this location.")) return end
	if IsUnitDeadOrReincarnating("player") then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("You are dead and cannot travel.")) return end
	local travelOutside = RD.acctVars.travelOutside
	if IsUnitInCombat("player") then
		if HourGlass:GetAlpha() == 1 then
			TeleportHomeQueueOff()
			return
		else
			TeleportHomeQueueOn()
			return
		end
	else
		if IsMounted() then CallSecureProtected("ToggleMount") end
		if InAlphaList(GetUnitDisplayName("player")) then--<< TESTING
			df(RD_LOGO .. "|cFF3399Headin To The LOOOVE SHACK BAEEEBY!!!|r")
		else
			df(RD_LOGO .. "Traveling to " .. tostring(GetCollectibleNickname(GetCollectibleIdForHouse(GetHousingPrimaryHouse()))))
		end
		RequestJumpToHouse(GetHousingPrimaryHouse(), travelOutside)
		SCENE_MANAGER:Show("hud")
		return
	end
end
-- Teleport to Saved Player or Same Zone --
local function TeleportPlayerQueue()
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueState", EVENT_PLAYER_COMBAT_STATE)
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
	HourGlass:SetAlpha(0)
	HourGlass.animation:Stop()
	RD.TravelToPlayer()
end

local function TeleportPlayerQueueOn(playerName)
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QueueState", EVENT_PLAYER_COMBAT_STATE, TeleportPlayerQueue)
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED, QueueDeathState)
	EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "player")
	PlaySound("GuildRoster_Added")
	HourGlass.label:SetText (RD_LOGO .. "Travel To " .. playerName .. " Combat Queued")
	HourGlass:SetAlpha(1)
	HourGlass.animation:PlayForward()
	if SCENE_MANAGER:GetCurrentScene() == HUD_SCENE and GetUnitGender("player") == GENDER_MALE then
		if IsCollectibleUnlocked(9863) then DoCommand("/ritualcasting") end
	else
		if IsCollectibleUnlocked(9004) then DoCommand("/dayoflights") end
	end
end

local function TeleportPlayerQueueOff()
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueState", EVENT_PLAYER_COMBAT_STATE)
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
	HourGlass:SetAlpha(0)
	HourGlass.animation:Stop()
end

local function spInGroup()
	local savedPlayer = RD.acctVars.savedPlayer
	for iD = 1, GetGroupSize() do
		local playerID = GetGroupUnitTagByIndex(iD)
		local playerDisplayName = GetUnitDisplayName(playerID)
		if playerDisplayName ~= GetUnitDisplayName("player") and playerDisplayName == savedPlayer and IsUnitOnline(playerID) then
			return true
		end
	end
	return false
end

function RD.TravelToPlayer()-->> Global Keybind
	if InPvpZone() then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("You cannot travel from this location.")) return end
	if IsUnitDeadOrReincarnating("player") then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("You are dead and cannot travel.")) return end
	local savedPlayer = RD.acctVars.savedPlayer
	local displayNamePref
	local spInGroup = spInGroup()
	for iD = 1, GetGroupSize() do
		local playerID = GetGroupUnitTagByIndex(iD)
		local playerCharName = GetUnitName(playerID)
		local playerDisplayName = GetUnitDisplayName(playerID)
		local zoneName = GetUnitZone(playerID)
		if not ZO_ShouldPreferUserId() then displayNamePref = playerCharName else displayNamePref = playerDisplayName end
		displayNamePref = zo_strformat("<<1>>", displayNamePref)--<< Strip genders
		if playerDisplayName ~= GetUnitDisplayName("player") and (playerDisplayName == savedPlayer or (zoneName == GetUnitZone("player") and not spInGroup))and IsUnitOnline(playerID) then
			if IsUnitInCombat("player") then
				if HourGlass:GetAlpha() == 1 then
					TeleportPlayerQueueOff()
					return
				else
					TeleportPlayerQueueOn(displayNamePref)
					return
				end
			else
				if IsMounted() then CallSecureProtected("ToggleMount") end
				local targetLocation = "zone"
				if spInGroup then targetLocation = zoneName end
				df(RD_LOGO .. "Traveling to " .. displayNamePref .. " in " .. targetLocation)
				JumpToGroupMember(playerDisplayName)
				SCENE_MANAGER:Show("hud")
				return
			end
		end
	end
	for friendIndex = 1, GetNumFriends() do
		local friendName, _, friendStatus = GetFriendInfo(friendIndex)
		local _, friendCharName, friendZone = GetFriendCharacterInfo(friendIndex)
		if not ZO_ShouldPreferUserId() then displayNamePref = friendCharName else displayNamePref = friendName end
		displayNamePref = zo_strformat("<<1>>", displayNamePref)--<< Strip genders
		if friendZone == GetUnitZone("player") and friendStatus ~= PLAYER_STATUS_OFFLINE then
			if IsUnitInCombat("player") then
				if HourGlass:GetAlpha() == 1 then
					TeleportPlayerQueueOff()
					return
				else
					TeleportPlayerQueueOn(displayNamePref)
					return
				end
			else
				if IsMounted() then CallSecureProtected("ToggleMount") end
				df(RD_LOGO .. "Traveling to " .. displayNamePref .. " in zone")
				JumpToFriend(friendName)
				SCENE_MANAGER:Show("hud")
				return
			end
		end
	end
	for guildIndex = 1, GetNumGuilds() do
		local guildId = GetGuildId(guildIndex)
		local memberNumber = GetNumGuildMembers(guildId)
		local myIndex = GetPlayerGuildMemberIndex(guildId)
		for memberIndex = 1, memberNumber, 1 do
			local memberName, _, _, memberStatus = GetGuildMemberInfo(guildId, memberIndex)
			local _, memberCharName, memberZone = GetGuildMemberCharacterInfo(guildId, memberIndex)
			if not ZO_ShouldPreferUserId() then displayNamePref = memberCharName else displayNamePref = memberName end
			displayNamePref = zo_strformat("<<1>>", displayNamePref)--<< Strip genders
			if memberIndex ~= myIndex and memberName ~= GetUnitDisplayName("player") and memberZone == GetUnitZone("player") and memberStatus ~= PLAYER_STATUS_OFFLINE then
				if IsUnitInCombat("player") then
					if HourGlass:GetAlpha() == 1 then
						TeleportPlayerQueueOff()
						return
					else
						TeleportPlayerQueueOn(displayNamePref)
						return
					end
				else
					if IsMounted() then CallSecureProtected("ToggleMount") end
					df(RD_LOGO .. "Traveling to " .. displayNamePref .. " in zone")
					JumpToGuildMember(memberName)
					SCENE_MANAGER:Show("hud")
					return
				end
			end
		end
	end
	ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "No player found in zone.")
	SCENE_MANAGER:Show("hud")
end
-- Teleport to All Zones or Houses --
local function TeleportZoneQueue()
	local value1 = TP_PLAYER
	local value2 = TP_HOUSE
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueState", EVENT_PLAYER_COMBAT_STATE)
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
	HourGlass:SetAlpha(0)
	HourGlass.animation:Stop()
	TeleportZone(value1, value2)
end

local function TeleportZoneQueueOn(value1, value2)
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QueueState", EVENT_PLAYER_COMBAT_STATE, TeleportZoneQueue)
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED, QueueDeathState)
	EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "player")
	PlaySound("GuildRoster_Added")
	local teleportTarget = nil
	if value2 == nil then teleportTarget = value1 else teleportTarget = GetHousingLink(GetHouseID(value2), value1) end
	HourGlass.label:SetText (RD_LOGO .. "Travel To " .. teleportTarget .. " Combat Queued")
	HourGlass:SetAlpha(1)
	HourGlass.animation:PlayForward()
	if SCENE_MANAGER:GetCurrentScene() == HUD_SCENE and GetUnitGender("player") == GENDER_MALE then
		if IsCollectibleUnlocked(9863) then DoCommand("/ritualcasting") end
	else
		if IsCollectibleUnlocked(9004) then DoCommand("/dayoflights") end
	end
end

local function TeleportZoneQueueOff()
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueState", EVENT_PLAYER_COMBAT_STATE)
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_QueueDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
	HourGlass:SetAlpha(0)
	HourGlass.animation:Stop()
end

function TeleportZone(value1, value2)--> pre-declared local
	if InPvpZone() then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("You cannot travel from this location.")) return end
	if IsUnitDeadOrReincarnating("player") then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("You are dead and cannot travel.")) return end
	local travelOutside = RD.acctVars.travelOutside
	local displayNamePref
	if TP_PLAYER ~= nil then
		value1 = TP_PLAYER
		value2 = TP_HOUSE
		TP_PLAYER = nil
		TP_HOUSE = nil
	end
	if value2 ~= nil then
		if string.lower(value1) == "home" then
			if IsUnitInCombat("player") then
				if HourGlass:GetAlpha() == 1 then
					TeleportZoneQueueOff()
					return
				else
					TP_PLAYER = value1
					TP_HOUSE = value2
					TeleportZoneQueueOn(value1, value2)
					return
				end
			else
				if IsCollectibleUnlocked(GetCollectibleIdForHouse(GetHouseID(value2))) then
					if IsMounted() then CallSecureProtected("ToggleMount") end
					df(RD_LOGO .. "Traveling to your " .. GetHousingLink(GetHouseID(value2), ""))
					RequestJumpToHouse(GetHouseID(value2), travelOutside)
					SCENE_MANAGER:Show("hud")
					return
				else
					if IsMounted() then CallSecureProtected("ToggleMount") end
					df(RD_LOGO .. "Traveling to preview " .. GetHousingLink(GetHouseID(value2), ""))
					RequestJumpToHouse(GetHouseID(value2), travelOutside)
					SCENE_MANAGER:Show("hud")
					return
				end
			end
		else
			if IsUnitInCombat("player") then
				if HourGlass:GetAlpha() == 1 then
					TeleportZoneQueueOff()
					return
				else
					TP_PLAYER = value1
					TP_HOUSE = value2
					TeleportZoneQueueOn(value1, value2)
					return
				end
			else
				if IsMounted() then CallSecureProtected("ToggleMount") end
				df(RD_LOGO .. "Traveling to " .. GetHousingLink(GetHouseID(value2), value1))
				JumpToSpecificHouse(value1, GetHouseID(value2))
				SCENE_MANAGER:Show("hud")
				return
			end
		end
		return
	end
	for iD = 1, GetGroupSize() do
		local playerID = GetGroupUnitTagByIndex(iD)
		local zoneIndex = GetUnitZoneIndex(playerID)
		local zoneID = GetZoneId(zoneIndex)
		local memberZone = GetUnitZone(playerID)
		local memberName = GetUnitDisplayName(playerID)
		local memberCharName = GetUnitName(playerID)
		if not ZO_ShouldPreferUserId() then displayNamePref = memberCharName else displayNamePref = memberName end
		displayNamePref = zo_strformat("<<1>>", displayNamePref)--<< Strip genders
		if memberName ~= GetUnitDisplayName("player") and string.find(string.lower(memberZone), string.lower(value1), 1, true) ~= nil and IsUnitOnline(playerID) and InZoneWhitelist(memberZone) then
			if IsUnitInCombat("player") then
				if HourGlass:GetAlpha() == 1 then
					TeleportZoneQueueOff()
					return
				else
					TP_PLAYER = value1
					TeleportZoneQueueOn(displayNamePref)
					return
				end
			else
				if IsMounted() then CallSecureProtected("ToggleMount") end
				df(RD_LOGO .. "Traveling to " .. displayNamePref .. " in " .. memberZone)
				JumpToGroupMember(memberName)
				SCENE_MANAGER:Show("hud")
				return
			end
		end
	end
	for friendIndex = 1, GetNumFriends() do
		local friendName, _, friendStatus = GetFriendInfo(friendIndex)
		local _, friendCharName, friendZone, _, _, _, _, friendzoneID = GetFriendCharacterInfo(friendIndex)
		if not ZO_ShouldPreferUserId() then displayNamePref = friendCharName else displayNamePref = friendName end
		displayNamePref = zo_strformat("<<1>>", displayNamePref)--<< Strip genders
		if string.find(string.lower(friendZone), string.lower(value1), 1, true) ~= nil and friendStatus ~= PLAYER_STATUS_OFFLINE and InZoneWhitelist(friendZone) then
			if IsUnitInCombat("player") then
				if HourGlass:GetAlpha() == 1 then
					TeleportZoneQueueOff()
					return
				else
					TP_PLAYER = value1
					TeleportZoneQueueOn(displayNamePref)
					return
				end
			else
				if IsMounted() then CallSecureProtected("ToggleMount") end
				df(RD_LOGO .. "Traveling to " .. displayNamePref .. " in " .. friendZone)
				JumpToFriend(friendName)
				SCENE_MANAGER:Show("hud")
				return
			end
		end
	end
	for guildIndex = 1, GetNumGuilds() do
		local guildId = GetGuildId(guildIndex)
		local memberNumber = GetNumGuildMembers(guildId)
		local myIndex = GetPlayerGuildMemberIndex(guildId)
		for memberIndex = 1, memberNumber, 1 do
			local memberName, _, _, memberStatus = GetGuildMemberInfo(guildId, memberIndex)
			local _, memberCharName, memberZone, _, _, _, _, memberzoneID = GetGuildMemberCharacterInfo(guildId, memberIndex)
			if not ZO_ShouldPreferUserId() then displayNamePref = memberCharName else displayNamePref = memberName end
			displayNamePref = zo_strformat("<<1>>", displayNamePref)--<< Strip genders
			if memberIndex ~= myIndex and string.find(string.lower(memberZone), string.lower(value1), 1, true) ~= nil and memberStatus ~= PLAYER_STATUS_OFFLINE and InZoneWhitelist(memberZone) then
				if IsUnitInCombat("player") then
					if HourGlass:GetAlpha() == 1 then
						TeleportZoneQueueOff()
						return
					else
						TP_PLAYER = value1
						TeleportZoneQueueOn(displayNamePref)
						return
					end
				else
					if IsMounted() then CallSecureProtected("ToggleMount") end
					df(RD_LOGO .. "Traveling to " .. displayNamePref .. " in " .. memberZone)
					JumpToGuildMember(memberName)
					SCENE_MANAGER:Show("hud")
					return
				end
			end
		end
	end
	ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("No player found anywhere matching: " .. value1 .. "."))
	SCENE_MANAGER:Show("hud")
end
---------------------------------------------
------ AUTO BANK & STORAGE STACKER --
---------------------------------------------
local function CheckBankMemory()
	zo_callLater(function()
		local itemFound = false
		for i, v in pairs(RD.acctVars["Banked Memory"]) do
			if i ~= nil and i ~= "version" and i ~= "default" then
				for slotIndex = 0, GetBagSize(BAG_BANK) - 1 do
					if i == GetItemId(BAG_BANK, slotIndex) then itemFound = true break end
				end
				if IsESOPlusSubscriber() then
					for slotIndex = 0, GetBagSize(BAG_SUBSCRIBER_BANK) - 1 do
						if i == GetItemId(BAG_SUBSCRIBER_BANK, slotIndex) then itemFound = true break end
					end
				end
				if not itemFound then
					df(RD_LOGO .. "|cFFA2A2MISSING:|r --> " .. tostring(v))
				end
			end
			itemFound = false
		end
	end, 3000)
end

local function DepositCurrency(eventCode, bagId)
	local carriedGold = GetCarriedCurrencyAmount(CURT_MONEY)
	local goldReserve = RD.acctVars.goldReserve
	local carriedAP = GetCarriedCurrencyAmount(CURT_ALLIANCE_POINTS)
	local apReserve = RD.acctVars.apReserve
	local carriedTelvar = GetCarriedCurrencyAmount(CURT_TELVAR_STONES)
	local telvarReserve = RD.acctVars.telvarReserve
	local carriedVoucher = GetCarriedCurrencyAmount(CURT_WRIT_VOUCHERS)
	if RD.acctVars.goldDeposit and GetUnitName("player") ~= RD.acctVars.noDeposit then
		if (carriedGold < goldReserve) and ((goldReserve - carriedGold) < GetBankedCurrencyAmount(CURT_MONEY)) then
			df(RD_LOGO .. "Withdrew:" .. GOLD_ICON .. ZO_LocalizeDecimalNumber(goldReserve - carriedGold))
			WithdrawCurrencyFromBank(CURT_MONEY, goldReserve - carriedGold)
		elseif (carriedGold > goldReserve) then
			df(RD_LOGO .. "Deposited:" .. GOLD_ICON .. ZO_LocalizeDecimalNumber(carriedGold - goldReserve))
			DepositCurrencyIntoBank(CURT_MONEY, carriedGold - goldReserve)
		end
	end
	if RD.acctVars.apDeposit then
		if (carriedAP < apReserve) and ((apReserve - carriedAP) < GetBankedCurrencyAmount(CURT_ALLIANCE_POINTS)) then
			df(RD_LOGO .. "Withdrew:" .. AP_ICON .. "|c339933" .. ZO_LocalizeDecimalNumber(apReserve - carriedAP) .. "|r")
			WithdrawCurrencyFromBank(CURT_ALLIANCE_POINTS, apReserve - carriedAP)
		elseif (carriedAP > apReserve) then
			df(RD_LOGO .. "Deposited:" .. AP_ICON .. "|c339933" .. ZO_LocalizeDecimalNumber(carriedAP - apReserve) .. "|r")
			DepositCurrencyIntoBank(CURT_ALLIANCE_POINTS, carriedAP - apReserve)
		end
	end
	if RD.acctVars.telvarDeposit then
		if (carriedTelvar < telvarReserve) and ((telvarReserve - carriedTelvar) < GetBankedCurrencyAmount(CURT_TELVAR_STONES)) then
			df(RD_LOGO .. "Withdrew:" .. TELVAR_ICON .. "|c33CCCC" .. ZO_LocalizeDecimalNumber(telvarReserve - carriedTelvar) .. "|r")
			WithdrawCurrencyFromBank(CURT_TELVAR_STONES, telvarReserve - carriedTelvar)
		elseif (carriedTelvar > telvarReserve) then
			df(RD_LOGO .. "Deposited:" .. TELVAR_ICON .. "|c33CCCC" .. ZO_LocalizeDecimalNumber(carriedTelvar - telvarReserve) .. "|r")
			DepositCurrencyIntoBank(CURT_TELVAR_STONES, carriedTelvar - telvarReserve)
		end
	end
	if RD.acctVars.voucherDeposit then
		if (carriedVoucher > 0) then
			df(RD_LOGO .. "Deposited:" .. VOUCHER_ICON .. "|cFFEECC" .. ZO_LocalizeDecimalNumber(carriedVoucher) .. "|r")
			DepositCurrencyIntoBank(CURT_WRIT_VOUCHERS, carriedVoucher)
		end
	end
	if RD.acctVars.checkBankMemory then
		CheckBankMemory()
	end
end

local function BankManager(eventCode, bagId)
	if bagId ~= BAG_BANK and not RD.acctVars.storageManager then return end
	if HasWritQuest() then ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "Auto deposit disabled while writs active.") return end--<< CRAFTING WRIT COMPATIBILITY
	local bankCache = SHARED_INVENTORY:GetOrCreateBagCache(bagId)
	local bagCache  = SHARED_INVENTORY:GetOrCreateBagCache(BAG_BACKPACK)
	if (RD.acctVars.bankManager and bagId == BAG_BANK) or (RD.acctVars.storageManager and bagId ~= BAG_BANK) then
		for bankSlot, bankSlotData in pairs(bankCache) do
			local bankStack, bankMaxStack = GetSlotStackSize(bagId, bankSlot)
			if bankStack > 0 and bankStack < bankMaxStack then
				for bagSlot, bagSlotData in pairs(bagCache) do
					if ((bagId == BAG_BANK and not RD.acctVars.bankALL) or (bagId ~= BAG_BANK and not RD.acctVars.storageAll))
						and (bankSlotData.itemType == ITEMTYPE_FOOD or bankSlotData.itemType == ITEMTYPE_DRINK or bankSlotData.itemType == ITEMTYPE_POTION
						or bankSlotData.itemType == ITEMTYPE_POISON or bankSlotData.itemType == ITEMTYPE_SOUL_GEM or bankSlotData.itemType == ITEMTYPE_TOOL
						or bankSlotData.itemType == ITEMTYPE_AVA_REPAIR or bankSlotData.itemType == ITEMTYPE_RECALL_STONE or bankSlotData.itemType == ITEMTYPE_SIEGE) then break end
					if bankSlotData.rawName == bagSlotData.rawName and IsItemBound(BAG_BACKPACK, bagSlot) == IsItemBound(BAG_BANK, bankSlot) and not bagSlotData.stolen
						and not (bagSlotData.itemType == ITEMTYPE_SIEGE and select(23, ZO_LinkHandler_ParseLink(GetItemLink(BAG_BACKPACK, bagSlot, LINK_STYLE_DEFAULT))) ~= "0") then
							local bagStack, bagMaxStack = GetSlotStackSize(BAG_BACKPACK, bagSlot)
							local bagItemLink = GetItemLink(BAG_BACKPACK, bagSlot, LINK_STYLE_DEFAULT)
							local quantity = zo_min(bagStack, bankMaxStack - bankStack)
							if IsProtectedFunction("RequestMoveItem") then
								CallSecureProtected("RequestMoveItem", BAG_BACKPACK, bagSlot, bagId, bankSlot, quantity)
							else
								RequestMoveItem(BAG_BACKPACK, bagSlot, bagId, bankSlot, quantity)
							end
							df(zo_strformat(RD_LOGO .. "Deposited: [<<1>>/<<2>>] <<t:3>>", quantity, bagStack, bagItemLink))
							local bankStack = bankStack + quantity
							if bankStack == bankMaxStack then
								break
							end
					end
				end
			end
		end
	end
	if IsESOPlusSubscriber() then
		local subBankCache = SHARED_INVENTORY:GetOrCreateBagCache(BAG_SUBSCRIBER_BANK)
		local subBagCache  = SHARED_INVENTORY:GetOrCreateBagCache(BAG_BACKPACK)
		if (RD.acctVars.bankManager and bagId == BAG_BANK) then
			for bankSlot, bankSlotData in pairs(subBankCache) do
				local bankStack, bankMaxStack = GetSlotStackSize(BAG_SUBSCRIBER_BANK, bankSlot)
				if bankStack > 0 and bankStack < bankMaxStack then
					for bagSlot, bagSlotData in pairs(subBagCache) do
						if (bagId == BAG_BANK and not RD.acctVars.bankALL)
							and (bankSlotData.itemType == ITEMTYPE_FOOD or bankSlotData.itemType == ITEMTYPE_DRINK or bankSlotData.itemType == ITEMTYPE_POTION
							or bankSlotData.itemType == ITEMTYPE_POISON or bankSlotData.itemType == ITEMTYPE_SOUL_GEM or bankSlotData.itemType == ITEMTYPE_TOOL
							or bankSlotData.itemType == ITEMTYPE_AVA_REPAIR or bankSlotData.itemType == ITEMTYPE_RECALL_STONE or bankSlotData.itemType == ITEMTYPE_SIEGE) then break end
						if bankSlotData.rawName == bagSlotData.rawName and IsItemBound(BAG_BACKPACK, bagSlot) == IsItemBound(BAG_BANK, bankSlot) and not bagSlotData.stolen
							and not (bagSlotData.itemType == ITEMTYPE_SIEGE and select(23, ZO_LinkHandler_ParseLink(GetItemLink(BAG_BACKPACK, bagSlot, LINK_STYLE_DEFAULT))) ~= "0") then
								local bagStack, bagMaxStack = GetSlotStackSize(BAG_BACKPACK, bagSlot)
								local bagItemLink = GetItemLink(BAG_BACKPACK, bagSlot, LINK_STYLE_DEFAULT)
								local quantity = zo_min(bagStack, bankMaxStack - bankStack)
								if IsProtectedFunction("RequestMoveItem") then
									CallSecureProtected("RequestMoveItem", BAG_BACKPACK, bagSlot, BAG_SUBSCRIBER_BANK, bankSlot, quantity)
								else
									RequestMoveItem(BAG_BACKPACK, bagSlot, BAG_SUBSCRIBER_BANK, bankSlot, quantity)
								end
								df(zo_strformat(RD_LOGO .. "Deposited: [<<1>>/<<2>>] <<t:3>>", quantity, bagStack, bagItemLink))
								local bankStack = bankStack + quantity
								if bankStack == bankMaxStack then
									break
								end
						end
					end
				end
			end
		end
	end
	if bagId ~= BAG_BANK then return end
	DepositCurrency(eventCode, bagId)
end

local function BankManagerToggle(toggle)
	RD.acctVars.bankManager = toggle
	if RD.acctVars.bankManager or RD.acctVars.storageManager or RD.acctVars.goldDeposit or
		RD.acctVars.apDeposit or RD.acctVars.telvarDeposit or RD.acctVars.voucherDeposit then
			EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_BankManager", EVENT_OPEN_BANK, BankManager)
	else
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_BankManager", EVENT_OPEN_BANK)
	end
end
---------------------------------------------
----- WITHDRAW 1 and CUSTOM POPUP MENU --
---------------------------------------------
--local function CloseGuildBank(eventCode)
	--EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Withdraw", EVENT_CLOSE_GUILD_BANK)
	--StackBag(BAG_BACKPACK)
--end

--local function OpenGuildBank(eventCode)
	--EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Withdraw", EVENT_CLOSE_GUILD_BANK, CloseGuildBank)
--end

local function WithdrawReturn(bagId, slotIndex, targetSlot)
	return function(eventCode, _bagId, _slotIndex, isNewItem, itemSoundCategory, updateReason, stackChange)
		if not (targetSlot == _slotIndex) then return end
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Withdraw", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
		TransferToGuildBank(bagId, slotIndex)
	end
end

local function WithdrawSplit(itemId, quantity, amount)
	return function(eventCode, bagId, slotIndex, isNewItem, itemSoundCategory, updateReason, stackChange)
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
	CUSTOM_WITHDRAW_SLOT = inventorySlot
	AddCustomMenuItem("Withdraw 1", function()
		WithdrawTake(inventorySlot, 1)
	end)
	if ValidWithdrawContainer(inventorySlot, 2) then
		AddCustomMenuItem("Withdraw ?", function()
			local x, y = GetUIMousePosition()
			CustomWithdrawBox:ClearAnchors()
			CustomWithdrawBox:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - (CustomWithdrawBox:GetWidth() / 2), y - (CustomWithdrawBox:GetHeight() * 2))
			CustomWithdrawBox:SetHidden(false)
			CustomWithdrawBox.editbox:SetText("")
			CustomWithdrawBox.editbox:TakeFocus()
		end)
	end
end

local function WithdrawOneToggle(toggle)
	if toggle then
		RD.acctVars.withdrawOne = toggle
		local primary = LCM.CATEGORY_PRIMARY
		LCM:RegisterContextMenu(WithdrawMenu, primary)
		--EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Withdraw", EVENT_OPEN_GUILD_BANK, OpenGuildBank)
	else
		RD.acctVars.withdrawOne = toggle
		--EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_Withdraw", EVENT_OPEN_GUILD_BANK)
		ReloadUI()
	end
end
---------------------------------------------
-------- JUNK MANAGER --
---------------------------------------------
--ZO_SharedInventoryManager:ClearNewStatus(bagId, slotIndex)--ITEMTYPE_CONTAINER_STACKABLE--SPECIALIZED_ITEMTYPE_CONTAINER_STACKABLE
local function JunkManager(eventCode, bagId, slotIndex, isNewItem, soundCategory, updateReason, stackChange, byCharacterName, byDisplayName, isLastUpdate, bonusDropSource)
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
			df(RD_LOGO .. "|cFFA2A2*PREMIUM EXPORTS*|r -->" .. GOLD_ICON .. ZO_LocalizeDecimalNumber(stolenValue)
				.. " (+" .. (GetItemSellValueWithBonuses(bagId, slotIndex) * ((GetTotalFenceHagglingBonus() + 100) / 100)) .. ")")
		end
	end
	if not IsItemJunk(bagId, slotIndex) and (RD.junkMemory[itemId] ~= nil or isTrash) and not IsItemPlayerLocked(bagId, slotIndex) then
		if isCrafted then RD.junkMemory[itemId] = nil return end--<< Cleanup
		if isTrash and not IsItemStolen(bagId, slotIndex) then RD.junkMemory[itemId] = nil end--<< Cleanup
		if RD.acctVars.destroyLQStolen and IsItemStolen(bagId, slotIndex) and GetItemLinkDisplayQuality(itemLink) <= 1 and
			(GetItemSellValueWithBonuses(bagId, slotIndex) < 60 and not InLootWhitelist(itemId)) then
				DestroyItem(bagId, slotIndex)
				if not RD.acctVars.junkSilentMode then df(RD_LOGO .. "|cFFA2A2Destroying|r " .. itemLink) end
		elseif RD.acctVars.destroyUnsellable and RD.junkMemory[itemId] ~= nil and
			GetItemSellInformation(bagId, slotIndex) == ITEM_SELL_INFORMATION_CANNOT_SELL then
				DestroyItem(bagId, slotIndex)
				if not RD.acctVars.junkSilentMode then df(RD_LOGO .. "|cFFA2A2Destroying|r " .. itemLink) end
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
local function LootManager(eventCode, receivedBy, itemLink, quantity, _, lootType, isSelf, isPickpocket, questItemIcon, itemId, isStolen)
	local itemType, specialType = GetItemLinkItemType(itemLink)
	local _, _, _, equipType, itemStyleId = GetItemLinkInfo(itemLink)
	local leadHeader = ""
	local needHeader = IsKnowledgeUnknown(itemLink) or ""
	if (itemType == ITEMTYPE_ARMOR or itemType == ITEMTYPE_WEAPON) and not (GetItemLinkSetInfo(itemLink, false) or GetItemStyleName(itemStyleId) == (nil or "")) then return end
	if (GetItemLinkDisplayQuality(itemLink) >= RD.acctVars.lootQuality and itemType ~= ITEMTYPE_TRASH and itemType ~= ITEMTYPE_TREASURE and itemType ~= ITEMTYPE_SOUL_GEM)--(itemType == ITEMTYPE_TREASURE and isStolen)
	or (lootType == LOOT_TYPE_ANTIQUITY_LEAD) or (InLootWhitelist(itemId)) or needHeader ~= "" then
		local traitType, traitDesc = GetItemLinkTraitInfo(itemLink)
		local traitName = ""
		if lootType == LOOT_TYPE_ANTIQUITY_LEAD then leadHeader = "LEAD: " end
		if traitType ~= 0 then traitName = (" |cC0C0C0[" .. string.lower(GetString("SI_ITEMTRAITTYPE", traitType)) .. "]|r") end
		if quantity > 1 then quantity = (" x" .. quantity) else quantity = "" end
		if isSelf then receivedBy = "" else receivedBy = (" --> " .. ZO_LinkHandler_CreatePlayerLink(zo_strformat("<<1>>", receivedBy))) end
		df(zo_strformat(RD_LOGO .. leadHeader .. needHeader .. itemLink .. traitName .. quantity .. receivedBy))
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
		control:AddLine("|c00FF00Use to add to your codex library.|r")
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
				SellPriceControl:SetText("|cFFA2A2" .. ZO_LocalizeDecimalNumber(itemData.purchasePrice) .. "|r" .. GOLD_ICON .. "\n@ " .. ZO_LocalizeDecimalNumber(zo_roundToNearest((tonumber(itemData.purchasePrice) / tonumber(itemData.stackCount)), 1)))
			else
				SellPriceControl:SetText(ZO_LocalizeDecimalNumber(itemData.purchasePrice) .. GOLD_ICON .. "\n@ " .. ZO_LocalizeDecimalNumber(zo_roundToNearest((tonumber(itemData.purchasePrice) / tonumber(itemData.stackCount)), 1)))
			end
		elseif itemData.purchasePrice > (TTCStackPrice * 1.2) then
			SellPriceControl:SetText("|cFFA2A2" .. ZO_LocalizeDecimalNumber(itemData.purchasePrice) .. "|r" .. GOLD_ICON)
		elseif itemData.purchasePrice < (TTCStackPrice * 0.95) and TRADING_HOUSE:GetCurrentMode() ~= ZO_TRADING_HOUSE_MODE_LISTINGS then
			SellPriceControl:SetText("|c7BF1A8" .. ZO_LocalizeDecimalNumber(itemData.purchasePrice) .. "|r" .. GOLD_ICON)
		end
	elseif TRADING_HOUSE:GetCurrentMode() ~= ZO_TRADING_HOUSE_MODE_BROWSE and TRADING_HOUSE:GetCurrentMode() ~= ZO_TRADING_HOUSE_MODE_LISTINGS then
		if itemData.stackCount > 1 then
			SellPriceControl:SetText("|cC99912" .. tostring(ZO_LocalizeDecimalNumber(zo_roundToNearest(TTCStackPrice, 1))) .. GOLD_ICON .. "\n@ " .. tostring(ZO_LocalizeDecimalNumber(zo_roundToNearest(TTCPrice, 1))))
		else
			SellPriceControl:SetText("|cC99912" .. tostring(ZO_LocalizeDecimalNumber(zo_roundToNearest(TTCStackPrice, 1))) .. "|r" .. GOLD_ICON)
		end
	end
end

local function LootManagerToggle(toggle)
	if toggle then
		RD.acctVars.lootManager = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_LootManager", EVENT_LOOT_RECEIVED, LootManager)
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
			zo_callLater(function() if TRADING_HOUSE_SEARCH:CanDoCommonOperation() then TRADING_HOUSE_SEARCH:DoSearch() end end, SEARCH_DELAY)-- + GetTradingHouseCooldownRemaining())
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
						TraderSalesTotal.label:SetText (tostring(ZO_LocalizeDecimalNumber(GetTotalListingsValue())) .. " " .. GOLD_ICON .. " TOTAL")
						TraderSalesTotal:SetAlpha(1)
					end
				end, SEARCH_DELAY)
			else
				TraderSalesTotal:SetAlpha(0)
			end
		end)
		SecurePostHook(TRADING_HOUSE, "UpdateForGuildChange", function()
			local count, countmax = GetTradingHouseListingCounts()
			TraderListingCounter.label:SetText ("Listings " .. tostring(count) .. " of " .. tostring(countmax))
			if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
				zo_callLater(function()
					if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
						TraderSalesTotal.label:SetText (tostring(ZO_LocalizeDecimalNumber(GetTotalListingsValue())) .. " " .. GOLD_ICON .. " TOTAL")
						TraderSalesTotal:SetAlpha(1)
					end
				end, SEARCH_DELAY)
			else
				TraderSalesTotal:SetAlpha(0)
			end
		end)
		SecurePostHook(TRADING_HOUSE, "OnResponseReceived", function(responseType, result)
			if result == TRADING_HOUSE_RESULT_POST_PENDING or result == TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING then
				local count, countmax = GetTradingHouseListingCounts()
				TraderListingCounter.label:SetText ("Listings " .. tostring(count) .. " of " .. tostring(countmax))
				if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
					zo_callLater(function()
						if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
							TraderSalesTotal.label:SetText (tostring(ZO_LocalizeDecimalNumber(GetTotalListingsValue())) .. " " .. GOLD_ICON .. " TOTAL")
							TraderSalesTotal:SetAlpha(1)
						end
					end, SEARCH_DELAY)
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
			zo_callLater(function() if TRADING_HOUSE_SEARCH:CanDoCommonOperation() then TRADING_HOUSE_SEARCH:DoSearch() end end, SEARCH_DELAY)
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
	local dataReady = AVP_DATA.allianceGained > RD.acctVars.minimumAVT or
		AVP_DATA.telvarDifference > RD.acctVars.minimumAVT or AVP_DATA.telvarDifference < -RD.acctVars.minimumAVT or
			AVP_DATA.veterancyGained > RD.acctVars.minimumAVT
	local formattedText = ""
	local tickReason = "Gained: "
	if dataReady and AVP_DATA.allianceGained ~= 0 then
		if TICK_REASON and REASON_INFO and TICK_REASON == CURRENCY_CHANGE_REASON_OFFENSIVE_KEEP_REWARD then
			tickReason = (GetKeepName(REASON_INFO) .. " Capture: ")
		elseif TICK_REASON and REASON_INFO and TICK_REASON == CURRENCY_CHANGE_REASON_DEFENSIVE_KEEP_REWARD then
			tickReason = (GetKeepName(REASON_INFO) .. " Defence: ")
		elseif TICK_REASON and REASON_INFO and TICK_REASON == CURRENCY_CHANGE_REASON_KEEP_REPAIR then
			tickReason = (GetKeepName(REASON_INFO) .. " Repair: ")
		end
		tickReason = tickReason:gsub("Castle ", ""):gsub("Fort ", ""):gsub(" Keep", ""):gsub(" Outpost", ""):gsub(" District", "")
		formattedText = tostring(RD_LOGO .. tickReason .. AP_ICON .. "|c339933" .. ZO_LocalizeDecimalNumber(AVP_DATA.allianceGained) .. "|r")
	end
	if dataReady and AVP_DATA.telvarDifference ~= 0 then
		if formattedText == "" then
			if AVP_DATA.telvarDifference > 0 then
				formattedText = tostring(RD_LOGO .. tickReason .. TELVAR_ICON .. "|c33CCCC" .. ZO_LocalizeDecimalNumber(AVP_DATA.telvarDifference) .. " [" .. ZO_LocalizeDecimalNumber(GetCarriedCurrencyAmount(CURT_TELVAR_STONES)) .. "]|r")
			else
				formattedText = tostring(RD_LOGO .. tickReason .. TELVAR_ICON .. "|ccc0000" .. ZO_LocalizeDecimalNumber(AVP_DATA.telvarDifference) .. " [" .. ZO_LocalizeDecimalNumber(GetCarriedCurrencyAmount(CURT_TELVAR_STONES)) .. "]|r")
			end
		else
			if AVP_DATA.telvarDifference > 0 then
				formattedText = tostring(formattedText .. " " .. TELVAR_ICON .. "|c33CCCC" .. ZO_LocalizeDecimalNumber(AVP_DATA.telvarDifference) .. " [" .. ZO_LocalizeDecimalNumber(GetCarriedCurrencyAmount(CURT_TELVAR_STONES)) .. "]|r")
			else
				formattedText = tostring(formattedText .. " " .. TELVAR_ICON .. "|ccc0000" .. ZO_LocalizeDecimalNumber(AVP_DATA.telvarDifference) .. " [" .. ZO_LocalizeDecimalNumber(GetCarriedCurrencyAmount(CURT_TELVAR_STONES)) .. "]|r")
			end
		end
	end
	if dataReady and AVP_DATA.veterancyGained ~= 0 then
		local trackType = REWARD_TRACK_TYPE_AVA_VETERANCY
		local _, currTierIndex, currProgress = GetInfoForRewardTrack(trackType, GetActiveReferenceTrackIdsForRewardTrackType(trackType))
		local rewardTrackId = GetRewardTrackIdFromReferenceTrackId(trackType, GetActiveReferenceTrackIdsForRewardTrackType(trackType))
		local totalNeeded = GetTotalProgressAtRewardTrackTier(rewardTrackId, currTierIndex)
		local percent = (currProgress / totalNeeded) * 100
		if formattedText == "" then
			if percent > 100 then percent = percent - (math.floor(percent / 100) * 100) end
			formattedText = tostring(RD_LOGO .. tickReason .. VETERANCY_ICON .. "|cC0C0C0" .. zo_roundToNearest(percent, 0.01) .. "%%|r")
		else
			if percent > 100 then percent = percent - (math.floor(percent / 100) * 100) end
			formattedText = tostring(formattedText .. " " .. VETERANCY_ICON .. "|cC0C0C0" .. zo_roundToNearest(percent, 0.01) .. "%%|r")
		end
	end
	if formattedText ~= "" then
		if TICK_REASON and (TICK_REASON == CURRENCY_CHANGE_REASON_OFFENSIVE_KEEP_REWARD or TICK_REASON == CURRENCY_CHANGE_REASON_DEFENSIVE_KEEP_REWARD) then
			PlaySound("Duel_Accepted")
		else
			PlaySound("AlliancePoint_Transact")
		end
		AVP_DATA.allianceGained = 0
		AVP_DATA.telvarDifference = 0
		AVP_DATA.veterancyGained = 0
		TICK_REASON = nil
		REASON_INFO = nil
		df(tostring(formattedText))
		AVP_PROCESSING = false
	else
		AVP_DATA.allianceGained = 0
		AVP_DATA.telvarDifference = 0
		AVP_DATA.veterancyGained = 0
		TICK_REASON = nil
		REASON_INFO = nil
		AVP_PROCESSING = false
	end
end
--ZO_ClearTable(AVP_DATA)--AVP_DATA.veterancyGained % totalNeeded == 0-----if percent > 100 then percent = percent - (math.floor(percent / 100) * 100) end
local function CollectAVPData(allianceGained, telvarDifference, veterancyGained)
	if allianceGained then
		AVP_DATA.allianceGained = AVP_DATA.allianceGained + allianceGained
	end
	if telvarDifference then
		AVP_DATA.telvarDifference = AVP_DATA.telvarDifference + telvarDifference
	end
	if veterancyGained then
		AVP_DATA.veterancyGained = AVP_DATA.veterancyGained + veterancyGained
	end
	if not AVP_PROCESSING then
        AVP_PROCESSING = true
		zo_callLater(function() OutputAVPData() end, RD.acctVars.bombSensitivity)
    end
end

local function ApLog(eventCode, _, _, currencyAmount, changeReason, reasonInfo)
	if changeReason ~= CURRENCY_CHANGE_REASON_BANK_DEPOSIT and changeReason ~= CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL and changeReason ~= CURRENCY_CHANGE_REASON_VENDOR then
		if changeReason == CURRENCY_CHANGE_REASON_OFFENSIVE_KEEP_REWARD then
			TICK_REASON = CURRENCY_CHANGE_REASON_OFFENSIVE_KEEP_REWARD
			REASON_INFO = reasonInfo
		elseif changeReason == CURRENCY_CHANGE_REASON_DEFENSIVE_KEEP_REWARD then
			TICK_REASON = CURRENCY_CHANGE_REASON_DEFENSIVE_KEEP_REWARD
			REASON_INFO = reasonInfo
		elseif changeReason == CURRENCY_CHANGE_REASON_KEEP_REPAIR and not TICK_REASON then
			TICK_REASON = CURRENCY_CHANGE_REASON_KEEP_REPAIR
			REASON_INFO = reasonInfo
		end
		CollectAVPData(currencyAmount, nil, nil)
	end
end

local function TelvarLog(eventCode, newStones, oldStones, updateReason)
	if updateReason ~= CURRENCY_CHANGE_REASON_PVP_KILL_TRANSFER and updateReason ~= CURRENCY_CHANGE_REASON_LOOT and
		updateReason ~= CURRENCY_CHANGE_REASON_LOOT_CURRENCY_CONTAINER and updateReason ~= CURRENCY_CHANGE_REASON_DEATH then return end
	local difference = newStones - oldStones
	CollectAVPData(nil, difference, nil)
end

local function VetLog(eventCode, trackType, trackId, prevTierIndex, tierIndex, newProgress)
	if trackType ~= REWARD_TRACK_TYPE_AVA_VETERANCY then return end
	local rewardTrackId = GetRewardTrackIdFromReferenceTrackId(REWARD_TRACK_TYPE_AVA_VETERANCY, GetActiveReferenceTrackIdsForRewardTrackType(REWARD_TRACK_TYPE_AVA_VETERANCY))
	local totalNeeded = GetTotalProgressAtRewardTrackTier(rewardTrackId, tierIndex)
	local veterancyGained = newProgress - RD.charVars.veterancyProgress
	if veterancyGained < 0 then
		local totalPrevNeeded = GetTotalProgressAtRewardTrackTier(rewardTrackId, prevTierIndex)
		veterancyGained = newProgress + (totalPrevNeeded - RD.charVars.veterancyProgress)
	end
	RD.charVars.veterancyProgress = newProgress
	CollectAVPData(nil, nil, veterancyGained)
end

local function AVTLogToggle(toggle)
	if toggle then
		RD.acctVars.avtLog = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AVT_AP", EVENT_ALLIANCE_POINT_UPDATE, ApLog)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AVT_PEND_AP", EVENT_PENDING_CURRENCY_REWARD_CACHED, ApLog)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AVT_VET", EVENT_REWARD_TRACK_PROGRESS_GAINED, VetLog)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AVT_TELV", EVENT_TELVAR_STONE_UPDATE, TelvarLog)
		if InAlphaList(GetUnitDisplayName("player")) then--<< TESTING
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
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_AVT_AP", EVENT_ALLIANCE_POINT_UPDATE)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_AVT_PEND_AP", EVENT_PENDING_CURRENCY_REWARD_CACHED)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_AVT_VET", EVENT_REWARD_TRACK_PROGRESS_GAINED)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_AVT_TELV", EVENT_TELVAR_STONE_UPDATE)
		ReloadUI()--<< TESTING
	end
end
---------------------------------------------
--------- PVP PERSONAL / GROUP KILL FEED ----GetDate() = "20231009"--GetTimeString() >= "06:00:00"
---------------------------------------------
local function PvpKillFeed(eventCode, killLocation, killerDisplayName, killerCharacterName, killerAlliance, killerRank, victomDisplayName, victomCharacterName, victomAlliance, victomRank, isKillLocation)
	if (GetUnitDisplayName('player') == killerDisplayName or IsPlayerInGroup(killerDisplayName)) and not isKillLocation then
		if GetUnitDisplayName('player') == killerDisplayName then RD.acctVars.pvpKills = (RD.acctVars.pvpKills + 1) end
		PlaySound("Ability_Companion_Ultimate_Ready_Sound")
		if GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_SHOW_PVP_KILL_FEED_NOTIFICATIONS) then return end
		if not ZO_ShouldPreferUserId() then
			victomCharacterName = zo_strformat("<<1>>", victomCharacterName)--<< Strip gemders
			killerCharacterName = zo_strformat("<<1>>", killerCharacterName)--<< Strip gemders
			if GetUnitDisplayName('player') == killerDisplayName then
				df(RD_LOGO .. " |cCC6600You killed " .. tostring(victomCharacterName) .. " [K-" .. tostring(RD.acctVars.pvpKills) .. " / D-" .. tostring(RD.acctVars.pvpDeaths) .. " / " .. tostring(zo_round((RD.acctVars.pvpKills / math.max(1, RD.acctVars.pvpDeaths)) * 100)) .. "%%]|r")
			else
				df(RD_LOGO .. " |cCC6600" .. killerCharacterName .. " killed " .. tostring(victomCharacterName) .. "|r")
			end
		else
			if GetUnitDisplayName('player') == killerDisplayName then
				df(RD_LOGO .. " |cCC6600You killed " .. tostring(victomDisplayName) .. " [K-" .. tostring(RD.acctVars.pvpKills) .. " / D-" .. tostring(RD.acctVars.pvpDeaths) .. " / " .. tostring(zo_round((RD.acctVars.pvpKills / math.max(1, RD.acctVars.pvpDeaths)) * 100)) .. "%%]|r")
			else
				df(RD_LOGO .. " |cCC6600" .. killerDisplayName .. " killed " .. tostring(victomDisplayName) .. "|r")
			end
		end
	elseif (GetUnitDisplayName('player') == victomDisplayName or IsPlayerInGroup(victomDisplayName)) and not isKillLocation then
		if GetUnitDisplayName('player') == victomDisplayName then RD.acctVars.pvpDeaths = (RD.acctVars.pvpDeaths + 1) end
		if GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_SHOW_PVP_KILL_FEED_NOTIFICATIONS) then return end
		if not ZO_ShouldPreferUserId() then
			killerCharacterName = zo_strformat("<<1>>", killerCharacterName)--<< Strip genders
			victomCharacterName = zo_strformat("<<1>>", victomCharacterName)--<< Strip genders
			if GetUnitDisplayName('player') == victomDisplayName then
				df(RD_LOGO .. "|cCC6600Killed by " .. tostring(killerCharacterName) .. " [K-" .. tostring(RD.acctVars.pvpKills) .. " / D-" .. tostring(RD.acctVars.pvpDeaths) .. "]|r")
			else
				df(RD_LOGO .. "|cCC6600" .. victomCharacterName .. " killed by " .. tostring(killerCharacterName) .. "|r")
			end
		else
			if GetUnitDisplayName('player') == victomDisplayName then
				df(RD_LOGO .. "|cCC6600Killed by " .. tostring(killerDisplayName) .. " [K-" .. tostring(RD.acctVars.pvpKills) .. " / D-" .. tostring(RD.acctVars.pvpDeaths) .. "]|r")
			else
				df(RD_LOGO .. "|cCC6600" .. victomDisplayName .. " killed by " .. tostring(killerDisplayName) .. "|r")
			end
		end
	end
end

local function SetClearKillFeed(isSetting)
	if isSetting then
		--PlaySound("Click")
		local time = os.time()
		local t = os.date("*t", time)
		local resetTime = os.time({year = t.year, month = t.month, day = t.day, hour = t.hour, min = 0, sec = 0})
		RD.acctVars.pvpKillsReset = resetTime
		ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", ("PvP Kill Feed cleared and set to " .. tostring(os.date("%H:%M:%S", resetTime)) .. " daily."))
	else
		local ONE_DAY = 86400
		local time = os.time()
		local lastReset = RD.acctVars.pvpKillsReset
		--local r = os.date("!*t", lastReset)
		--local t = os.date("!*t", time)
		local diff_secs = os.difftime(time, lastReset)
		local diff_days = diff_secs / ONE_DAY
		local whole_days = math.floor(diff_days)
		local wholedays_secs = whole_days * ONE_DAY
		RD.acctVars.pvpKillsReset = RD.acctVars.pvpKillsReset + wholedays_secs
		zo_callLater(function() df(RD_LOGO .. "|cCC6600PvP Kill Feed *DAILY RESET*|r") end, 7000)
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
local function ChatNotify(eventId, channelType, fromName, chatText, isCustomerService, fromDisplayName)
	if (channelType == CHAT_CHANNEL_WHISPER or channelType == CHAT_CHANNEL_PARTY or channelType == CHAT_CHANNEL_YELL) and fromDisplayName ~= GetUnitDisplayName("player") then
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
	df(RD_LOGO .. companionName .. " Rapport: " .. tostring(currRapport - prevRapport) .. " ( " .. currRapport .. " / " .. GetMaximumRapport() .. " )")
end

local function GetUnlockedAssistant()-->> TESTING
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
local function CompanionReSummon()-->> TESTING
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
	if IsUnitDead("companion") then
		local companionName = zo_strformat("<<1>>", GetUnitName(unitTag))--<< Strip Genders
		CENTER_SCREEN_ANNOUNCE:AddMessage( 0, CSA_CATEGORY_LARGE_TEXT, "Console_Game_Enter", ("|ccc0000WARNING! " .. companionName .. " DIED...|r"), nil, nil, nil, nil, nil, 5000, nil)
		if InAlphaList(GetUnitDisplayName("player")) and not IsUnitDeadOrReincarnating("player") then-->> TESTING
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
local function CompanionSummonResult(eventID, summonResult, companionId)-->> TESTING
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
		if InAlphaList(GetUnitDisplayName("player")) then--<< TESTING
			EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CompSummon", EVENT_COMPANION_SUMMON_RESULT, CompanionSummonResult)
		end
	else
		RD.acctVars.companionRapport = toggle
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_CompRapport", EVENT_COMPANION_RAPPORT_UPDATE)
		EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_CompDeath", EVENT_UNIT_DEATH_STATE_CHANGED)
		if InAlphaList(GetUnitDisplayName("player")) then--<< TESTING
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
local function ChatterWhiteList(choice)
	local options = {
	"Guild Store",
	"Store",
	"Bank",
	"Deconstruct",
	"Armory",
	}
	for _, option in ipairs(options) do
		if string.find(choice, option, 1, true) then return true end
	end
	return false
end
--df(tostring(i) .. " - " .. tostring(choiceNumbers[i]) .. " - " .. tostring(choiceNames[i]))
local function ChatterMonitor(eventCode, optionCount, debugSource)
	local choiceNames = {}
	local choiceNumbers = {}
	for i = 1, optionCount do
		local choiceName, choiceNumber = GetChatterOption(i)
		choiceNames[i] = choiceName
		choiceNumbers[i] = choiceNumber
	end
	if (choiceNames[2] == nil or choiceNumbers[2] == 3800) and ChatterWhiteList(GetChatterOption(1)) then
		if HasWritQuest() then
			ZO_Alert(UI_ALERT_CATEGORY_ALERT, "PlayerAction_NotEnoughMoney", "Skip dialogs disabled while writs active.")
		else
			SelectChatterOption(1)
		end
	end
end

local function SkipDialogsToggle(toggle)
	if toggle then
		RD.acctVars.skipDialogs = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Chatter", EVENT_CHATTER_BEGIN, ChatterMonitor)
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
local function AutoQueue(eventCode, queueStatus)
	if queueStatus ~= ACTIVITY_FINDER_STATUS_READY_CHECK then
		return
	elseif InPvpZone() then-- was IsActiveWorldBattleground() -->> TESTING
		return
	elseif HasLFGReadyCheckNotification() then
		AcceptLFGReadyCheckNotification()
		return
	end
end

local function PvPAutoQueue(eventCode, id, isGroup, state)
	if state == CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING then
		PlaySound("GuildRoster_Added")
		HourGlass.label:SetText (RD_LOGO .. "|cCCCC00Entering (" .. GetCampaignName(id) .. ")|r")
		HourGlass:SetAlpha(1)
		HourGlass.animation:PlayForward()
		ConfirmCampaignEntry(id, isGroup, true)
		zo_callLater(function()
			HourGlass:SetAlpha(0)
			HourGlass.animation:Stop()
		 end, 4000)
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
local function AutoRepair(_, bagId, slotIndex, _, _, updateReason)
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

local function AutoRecharge(_, bagId, slotIndex, _, _, updateReason)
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
			TauntCounter.label:SetColor(128,0,0,1)
			TauntCounter.label:SetText("IMMUNE")
			InCombat:SetAlpha(0)
			TauntCounter:SetAlpha(1)
			return
		elseif tauntEnd ~= 0 then
			local timeLeft = zo_roundToNearest(tauntEnd - GetFrameTimeSeconds(), 1)
			if playerTaunt then
				if timeLeft <= 3 then
					TauntCounter.label:SetColor(128,128,0,1)
				else
					TauntCounter.label:SetColor(0,128,0,1)
				end
			else
				TauntCounter.label:SetColor(128,128,128,1)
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

local function CollectDamage(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType,
	sourceName, sourceUnitType, targetName, targetUnitType, hitValue, powerType, damageType, somelog, sourceUnitId, targetUnitId, abilityId, overflow)
		if not InPvpZone() then
			if targetType == COMBAT_UNIT_TYPE_PLAYER or isError or not DPS_RESULTS[result] then return end
			if DPS_STATS.damageDone == 0 then DPS_STATS.startTime = GetGameTimeMilliseconds() end
			DPS_STATS.damageDone = DPS_STATS.damageDone + hitValue
			DPS_STATS.endTime = GetGameTimeMilliseconds()
		end
end

local function UpdateDPS()
	if DPS_STATS.startTime and DPS_STATS.damageDone > 0 then
		DPSMeter.label:SetText("DPS: " .. tostring(ZO_LocalizeDecimalNumber(zo_roundToNearest(DPS_STATS.damageDone / (GetGameTimeMilliseconds() - DPS_STATS.startTime), 0.1))) .. "K")
	end
end

local function ShutDownDPS()
	DPSMeter.label:SetText("")
	EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_DpsMeterOff")
end
--GetGameTimeMilliseconds()--GetTimeStamp()
local function CombatState()
	if IsUnitInCombat("player") and not IsUnitDead("player") then
		if not InPvpZone() then
			--DPS_STATS.startTime = GetGameTimeMilliseconds()
			EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_DpsMeterOff")
			EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_CombatReticle", 500, CombatReticle)
			EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CombatReticle", EVENT_RETICLE_TARGET_CHANGED, CombatReticle)
			DPSMeter.label:SetText("")
			DPSMeter.label:SetColor(128,128,128,0.8)
			EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_DpsMeter", 1000, UpdateDPS)
		else
			InCombat:SetAlpha(1)
			DPSMeter.label:SetText("")
		end
	else
		if not InPvpZone() then
			--DPS_STATS.endTime = GetGameTimeMilliseconds()
			EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_DpsMeter")
			if not IsUnitDead("player") and DPS_STATS.startTime and DPS_STATS.endTime and DPS_STATS.damageDone > 0 then
				DPSMeter.label:SetText("DPS: " .. tostring(ZO_LocalizeDecimalNumber(zo_roundToNearest(DPS_STATS.damageDone / (DPS_STATS.endTime - DPS_STATS.startTime), 0.1))) .. "K")
				DPSMeter.label:SetColor(0,128,0,0.8)
				EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_DpsMeterOff", 8000, ShutDownDPS)
			else
				DPSMeter.label:SetText("")
			end
			DPS_STATS.damageDone = 0
			DPS_STATS.startTime = nil
			DPS_STATS.endTime = nil
			EVENT_MANAGER:UnregisterForEvent(ADDON_NAME .. "_CombatReticle", EVENT_RETICLE_TARGET_CHANGED)
			EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_CombatReticle")
		end
		TauntCounter:SetAlpha(0)
		InCombat:SetAlpha(0)
	end
end

local function CombatReticleToggle(toggle)
	if toggle then
		RD.acctVars.combatReticle = toggle
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CombatState", EVENT_PLAYER_COMBAT_STATE, CombatState)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PlayerDead", EVENT_PLAYER_DEAD, CombatState)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PlayerAlive", EVENT_PLAYER_ALIVE, CombatState)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CombatEvent", EVENT_COMBAT_EVENT, CollectDamage)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Pet_CombatEvent", EVENT_COMBAT_EVENT, CollectDamage)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Pet_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Comp_CombatEvent", EVENT_COMBAT_EVENT, CollectDamage)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Comp_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_COMPANION)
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
local function CraftingModeSelector(eventId, stationType, sameStation, craftMode)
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
					CRAFT_SEARCH_TABLE[recipe.resultItemId] = zo_strlower(recipe.name)
				end
			end
		end)
		ZO_PreHook(ZO_Provisioner, "DoesRecipePassFilter", function(self, ...)
			local text = zo_strlower(CraftSearchBox:GetText())
			if text == "" or self.filterType ~= PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING then return false end
			local resultItemId = select(10, ...)
			return not (CRAFT_SEARCH_TABLE[resultItemId] or ""):find(text, 1, true)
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
------------- SLASH COMMANDS --
---------------------------------------------
---------------------------------------------
---------------- /tp --
---------------------------------------------
local function TeleportInstructions()
	df(RD_LOGO .. " /tp partialzonename => overland zones") df(RD_LOGO .. " /tp home => your primary home")
	df(RD_LOGO .. " /tp home partialhousename => owned or preview home") df(RD_LOGO .. " /tp exact@name partialhousename => player houses")
end

SLASH_COMMANDS["/tp"] = function (options)
	local word = {}
	for words in string.gmatch(options, "%S+") do
		table.insert(word, words)
		if #word == 2 then break end
	end
	local isHome = string.lower(word[1]) == "home"
	local isUsername = string.find(word[1], "@", 1, true)
	
	if word[1] ~= nil then
		if isHome and word[2] == nil then
			TravelToHome()
		elseif not isUsername and word[2] == nil then
			TeleportZone(word[1])
		elseif ((isUsername and word[1] ~= GetUnitDisplayName("player")) or isHome) and word[2] ~= nil and GetHouseID(word[2]) then
			TeleportZone(word[1], word[2])
		else
			TeleportInstructions()
		end
	else
		TeleportInstructions()
	end
end
---------------------------------------------
---------------- /rdlink --
---------------------------------------------
local function InTradeTable(itemLink)
	for _, link in ipairs(TRADE_LINK_TABLE) do
		if link == itemLink then return true end
	end
	return false
end

local function TradeLinkWait(decision)
	if CHAT_SYSTEM.textEntry:GetEditControl():GetText() ~= "" then
		zo_callLater(function() TradeLinkWait(decision) end, 1000)
	elseif decision == "sets" then
		RDUnboundSets()
	elseif decision == "bops" then
		RDBopTradeable()
	end
end

function RDBopTradeable()--> pre-declared local
	local bagId = BAG_BACKPACK
	local count = 0
	local links = ""
	for slotIndex = 0, GetBagSize(bagId) do
		local itemId = GetItemId(bagId, slotIndex)
		local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
		local itemType, specialType = GetItemType(bagId, slotIndex)
		if count < 4 and IsItemBoPAndTradeable(bagId, slotIndex) and not IsKnowledgeUnknown(itemLink) and not InTradeTable(itemLink) then
			local isTradeable = false
			for iD = 1, GetGroupSize() do
				local playerID = GetGroupUnitTagByIndex(iD)
				local playerDisplayName = GetUnitDisplayName(playerID)
				if playerDisplayName ~= GetUnitDisplayName("player") and string.find(GetItemBoPTradeableDisplayNamesString(bagId, slotIndex), playerDisplayName, 1, true) then
					isTradeable = true
					break
				end
			end
			if isTradeable then
				count = count + 1
				table.insert(TRADE_LINK_TABLE, itemLink)
				links = (links .. itemLink)
			end
		end
	end
	local editControl = CHAT_SYSTEM.textEntry:GetEditControl()
	if links == "" and editControl:GetText() == "" then
		ZO_ClearTable(TRADE_LINK_TABLE) df(RD_LOGO .. "*Linking complete*") CHAT_SYSTEM.textEntry:GetEditControl():LoseFocus()
	else
		StartChatInput(links, CHAT_CHANNEL_PARTY)
		TradeLinkWait("bops")
	end
end

function RDUnboundSets()--> pre-declared local
	local bagId = BAG_BACKPACK
	local count = 0
	local links = ""
	for slotIndex = 0, GetBagSize(bagId) do
		local itemId = GetItemId(bagId, slotIndex)
		local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
		local itemType, specialType = GetItemType(bagId, slotIndex)
		if count < 4 and not IsItemBound(bagId, slotIndex) and not IsItemBoPAndTradeable(bagId, slotIndex) and IsItemLinkSetCollectionPiece(itemLink) and IsItemSetCollectionPieceUnlocked(itemId) and not InTradeTable(itemLink) then
			count = count + 1
			table.insert(TRADE_LINK_TABLE, itemLink)
			if count == 1 then links = (links .. itemLink) else links = (links .. "-" .. itemLink) end
		end
	end
	if links == "" then
		ZO_ClearTable(TRADE_LINK_TABLE) df(RD_LOGO .. "*Linking complete*") CHAT_SYSTEM.textEntry:GetEditControl():LoseFocus()
	else
		StartChatInput(links, CHAT_CHANNEL_PARTY)
		TradeLinkWait("sets")
	end
end

SLASH_COMMANDS["/rdlink"] = function (option)
	local bagId = BAG_BACKPACK
	for slotIndex = 0, GetBagSize(bagId) do
		if IsItemBoPAndTradeable(bagId, slotIndex) and IsUnitInDungeon("player") then
			RDBopTradeable()
			return
		end
	end
	RDUnboundSets()
end
---------------------------------------------
---------------- /rdpvp --
---------------------------------------------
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
---------------------------------------------
---------------- /rdfc --
---------------------------------------------
SLASH_COMMANDS["/rdfc"] = function (option)
	local secondsLeft = ((GetNextForwardCampRespawnTime() - GetGameTimeMilliseconds()) / 1000)
	if GetNextForwardCampRespawnTime() ~= 0 and secondsLeft > 0 then
		local respawnTime = ZO_FormatTimeAsDecimalWhenBelowThreshold(secondsLeft)
		df(RD_LOGO .. "Forward Camp Use Available In " .. tostring(respawnTime))
	else
		df(RD_LOGO .. "Forward Camp Use Available")
	end
end
---------------------------------------------
---------------- /admin slash stuff --
---------------------------------------------
if InAlphaList(GetUnitDisplayName("player")) then
	SLASH_COMMANDS["/rdadmin"] = function (option)--<< ADMIN INVENTORY DATA FUNCTION
		if option ~= "" then
			local links = ("|H1:item:" .. option .. ":1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h")
			StartChatInput(links, CHAT_CHANNEL_PARTY)
		else
			local bagId = BAG_BACKPACK
			for slotIndex = 0, GetBagSize(bagId) do
				local itemId = GetItemId(bagId, slotIndex)
				local itemLink = GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS)
				local itemType, specialType = GetItemType(bagId, slotIndex)
				--local containerCoId = GetItemLinkContainerCollectibleId(itemLink)
				local itemNeeded = IsKnowledgeUnknown(itemLink)
				if itemNeeded then itemLink = (itemNeeded .. itemLink) end
				if itemLink ~= (nil or "") then
					df(itemLink .. " - " .. itemId .. " - " .. itemType .. " - " .. specialType)-- .. " - " .. containerCoId)
				end
			end
		end
	end
end
---------------------------------------------
------ SETTINGS PANEL --
---------------------------------------------
local function SettingsPanelCharacterList()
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

local function SaveBankMemory()
	ZO_ClearTable(RD.acctVars["Banked Memory"])
	RD.bankedMemory["version"] = 1
	for slotIndex = 0, GetBagSize(BAG_BANK) - 1 do
		itemId = GetItemId(BAG_BANK, slotIndex)
		itemLink = GetItemLink(BAG_BANK, slotIndex, LINK_STYLE_BRACKETS)
		if itemId ~= nil and itemId ~= 0 then RD.bankedMemory[itemId] = itemLink end
	end
	if IsESOPlusSubscriber() then
		for slotIndex = 0, GetBagSize(BAG_SUBSCRIBER_BANK) - 1 do
			itemId = GetItemId(BAG_SUBSCRIBER_BANK, slotIndex)
			itemLink = GetItemLink(BAG_SUBSCRIBER_BANK, slotIndex, LINK_STYLE_BRACKETS)
			if itemId ~= nil and itemId ~= 0 then RD.bankedMemory[itemId] = itemLink end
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
		name = "|c999900TRAVEL SETTINGS|r",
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
		name = "/tp home (inside = off, outside = on)",
		getFunc = function() return RD.acctVars.travelOutside end,
		setFunc = function(value) RD.acctVars.travelOutside = (value) end,
		width = "half",
	},
	{
		type = "submenu",
		name = "|c999900STORAGE MANAGER|r",
		controls = {
			{
				type = "checkbox",
				name = "Bank Manager",
				tooltip = "Fills select existing stacks in bank. Does not stack foods, drinks, potions, poisons, soul gems or tools",
				getFunc = function() return RD.acctVars.bankManager end,
				setFunc = function(value) BankManagerToggle(value) end,
				warning = "Temporarily disables while crafting writ active",
			},
			{
				type = "checkbox",
				name = "Bank ALL",
				tooltip = "Fills ALL existing stacks in bank",
				getFunc = function() return RD.acctVars.bankALL end,
				setFunc = function(value) RD.acctVars.bankALL = (value) end,
				disabled = function() return not RD.acctVars.bankManager end,
			},
			{
				type = "checkbox",
				name = "Storage Manager",
				tooltip = "Fills select existing stacks in house storages. Does not stack foods, drinks, potions, poisons, soul gems or tools",
				getFunc = function() return RD.acctVars.storageManager end,
				setFunc = function(value) RD.acctVars.storageManager = (value) end,
				warning = "Temporarily disables while crafting writ active",
			},
			{
				type = "checkbox",
				name = "Store ALL",
				tooltip = "Fills ALL existing stacks in house storages",
				getFunc = function() return RD.acctVars.storageAll end,
				setFunc = function(value) RD.acctVars.storageAll = (value) end,
				disabled = function() return not RD.acctVars.storageManager end,
			},
			{
				type = "checkbox",
				name = "Custom Withdrawls",
				tooltip = "Adds popup withdraw 1 and withdraw ? (custom amount) from all storages if stack size permits",
				getFunc = function() return RD.acctVars.withdrawOne end,
				setFunc = function(value) WithdrawOneToggle(value) end,
				disabled = function() return not RD.acctVars.bankManager end,
			},
			{
				type = "checkbox",
				name = "Check Bank Memory",
				tooltip = "Automatically compares the current bank inventory to the saved bank memory when opening the bank. Currently ONLY works for the bank",
				getFunc = function() return RD.acctVars.checkBankMemory end,
				setFunc = function(value) RD.acctVars.checkBankMemory = (value) end,
				warning = "Requires Bank Manager. Temporarily disables while crafting writ active",
				disabled = function() return not RD.acctVars.bankManager end,
			},
			{
				type = "button",
				name = "SAVE BANK MEMORY",
				tooltip = "Saves current bank inventory to memory for comparison when opening the bank",
				func = function() SaveBankMemory() end,
				disabled = function() return not RD.acctVars.bankManager end,
				isDangerous = true,
			},
			{
				type = "header",
				name = "|c999900CURRENCY SETTINGS|r",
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
				type = "dropdown",
				name = "Gold Hoarder",
				tooltip = "Character that does not auto deposit gold per account",
				choices = SettingsPanelCharacterList(),
				getFunc = function() return RD.acctVars.noDeposit end,
				setFunc = function(var) RD.acctVars.noDeposit = (var) end,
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
		name = "|c999900JUNK MANAGER|r",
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
				func = function() JunkMemoryWindow:ToggleHidden() PlaySound("Click") end,
				disabled = function() return not RD.acctVars.junkManager end,
				width = "half",
			},
		},
	},
	{
		type = "submenu",
        name = "|c999900LOOT MANAGER|r",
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
		name = "|c999900PvP MANAGER|r",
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
				getFunc = function() return RD.acctVars.bombSensitivity end,
				setFunc = function(value) RD.acctVars.bombSensitivity = (value) end,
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
		name = "|c999900ADDITIONAL FEATURES|r",
		width = "full",
    },
	{
		type = "dropdown",
		name = "Channel Notifications",
		tooltip = "Audio notification of whispers, group messages and yells",
		choices = {"|ccc0000*DISABLED*|r", "Selection 1", "Selection 2", "Selection 3", "Selection 4", "Selection 5"},
		choicesValues = {false, "Book_Acquired", "InventoryItem_ApplyCharge", "New_Mail", "New_NotificationTimed", "Ability_Companion_Ultimate_Ready_Sound"},
		getFunc = function() return RD.acctVars.chatNotify end,
		setFunc = function(value) ChatNotifyToggle(value) end,
	},
	{
		type = "dropdown",
		name = "Nameplate Font Boost",
		tooltip = "Increase nameplate font size from 20pt to 26, 32, 38 and 44pt",
		choices = {"|ccc0000*DISABLED*|r", "Slightly Bigger", "Considerably Bigger", "Massively Bigger", "Hugemungusly Bigger"},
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
		name = "|c999900SLASH FUNCTIONS|r",
		width = "full",
    },
	{
		type = "description",
		text = ("/tp home OR partialzonename\n/tp home partialhousename\n/tp exact@name partialhousename\n/rdlink = group trade links for unneeded bop tradeable or set pieces\n/rdfc = time left to use forward camp in cyrodiil\n/rdpvp = pvp performance mode toggle for saved addons"),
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
		local junkMemory = PopulateJunkMemory()
		UpdateJunkMemoryList(JunkMemoryWindow.list, junkMemory, 1)
	end)
	CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(panel)
		if panel ~= RD.settingsPanel then return end
		JunkMemoryWindow:SetHidden(true)
	end)
	--CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
		--if panel ~= RD.settingsPanel then return end
		--UpdateSettingsSavedPlayer(RD.acctVars.savedPlayer)
	--end)
	---------------------------------------------
	------ JUNK MEMORY SETTING PANEL WINDOW --
	---------------------------------------------
	-- JunkMemory Scroll Window --
	--JunkMemoryWindow = WINDOW_MANAGER:CreateTopLevelWindow("JunkMemoryWindow")
	JunkMemoryWindow = WINDOW_MANAGER:CreateControl("JunkMemoryWindow", LAMAddonSettingsWindow, CT_CONTROL)-->> pre-declared local
	JunkMemoryWindow:SetAnchor(LEFT, LAMAddonSettingsWindow, RIGHT, 0, 0)
	JunkMemoryWindow:SetParent(LAMAddonSettingsWindow)
	JunkMemoryWindow:SetDimensions(350, 700)
	JunkMemoryWindow.label = WINDOW_MANAGER:CreateControl("JunkMemoryWindowLabel", JunkMemoryWindow, CT_LABEL)
	JunkMemoryWindow.label:SetAnchor(CENTER, JunkMemoryWindow, TOP, 0, 0)
	JunkMemoryWindow.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
	JunkMemoryWindow.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
	JunkMemoryWindow.label:SetFont("ZoFontWinH2")
	JunkMemoryWindow.label:SetColor(1, 1, 0.9, 1)
	JunkMemoryWindow.label:SetText ("Junk Memory")
	JunkMemoryWindow.BG = WINDOW_MANAGER:CreateControlFromVirtual("JunkMemoryWindowBG", JunkMemoryWindow, "ZO_DefaultBackdrop")
	JunkMemoryWindow.BG:SetCenterColor(0, 0, 0, 0.9)
	JunkMemoryWindow.BG:SetEdgeColor(0, 0, 0, 0)
	JunkMemoryWindow.BG:SetAnchorFill(JunkMemoryWindow)
	JunkMemoryWindow.list = WINDOW_MANAGER:CreateControlFromVirtual("JunkMemoryWindowList", JunkMemoryWindow, "ZO_ScrollList")
	local width, height = JunkMemoryWindow:GetDimensions()
	JunkMemoryWindow.list:SetDimensions((width - 40), (height - 40))
	JunkMemoryWindow.list:SetAnchor(CENTER, JunkMemoryWindow, CENTER)
	local control = JunkMemoryWindow.list
	local typeId = 1
	local templateName = "ZO_SelectableLabel"
	local height = 25
	local setupFunction = JunkMemoryLayoutRow
	local hideCallback = nil
	local dataTypeSelectSound = nil
	local resetControlCallback = nil
	local selectTemplate = "ZO_ThinListHighlight"
	--local selectCallback = RD.OnRowSelect
	ZO_ScrollList_AddDataType(control, typeId, templateName, height, setupFunction, hideCallback, dataTypeSelectSound, resetControlCallback)
	--ZO_ScrollList_EnableSelection(control, selectTemplate, selectCallback)
	JunkMemoryWindow:SetHidden(true)
end

local function InitializeSettings()
	--- BASE FEATURES --
	local late = LCM.CATEGORY_LATE
	LCM:RegisterGuildRosterContextMenu(SaveMenu, late)
	LCM:RegisterFriendsListContextMenu(SaveMenu, late)
	LCM:RegisterGroupListContextMenu(SaveMenu, late)
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_MountState", EVENT_MOUNTED_STATE_CHANGED, PassengerStateChange)
	-- ADDITIONAL FEATURES --
	if RD.acctVars.bankManager or RD.acctVars.storageManager or RD.acctVars.goldDeposit or
		RD.acctVars.apDeposit or RD.acctVars.telvarDeposit or RD.acctVars.voucherDeposit then
			EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_BankManager", EVENT_OPEN_BANK, BankManager)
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
		if InAlphaList(GetUnitDisplayName("player")) then--<< TESTING
			EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CompSummon", EVENT_COMPANION_SUMMON_RESULT, CompanionSummonResult)
		end
	end
	if RD.acctVars.skipDialogs then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Chatter", EVENT_CHATTER_BEGIN, ChatterMonitor)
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
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Pet_CombatEvent", EVENT_COMBAT_EVENT, CollectDamage)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Pet_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Comp_CombatEvent", EVENT_COMBAT_EVENT, CollectDamage)
		EVENT_MANAGER:AddFilterForEvent(ADDON_NAME .. "_Comp_CombatEvent", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_COMPANION)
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
					CRAFT_SEARCH_TABLE[recipe.resultItemId] = zo_strlower(recipe.name)
				end
			end
		end)
		ZO_PreHook(ZO_Provisioner, "DoesRecipePassFilter", function(self, ...)
			local text = zo_strlower(CraftSearchBox:GetText())
			if text == "" or self.filterType ~= PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING then return false end
			local resultItemId = select(10, ...)
			return not (CRAFT_SEARCH_TABLE[resultItemId] or ""):find(text, 1, true)
		end)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_CraftingInteract", EVENT_CRAFTING_STATION_INTERACT, CraftingModeSelector)
	end
	if RD.acctVars.withdrawOne then
		local primary = LCM.CATEGORY_PRIMARY
		LCM:RegisterContextMenu(WithdrawMenu, primary)
		--EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_Withdraw", EVENT_OPEN_GUILD_BANK, OpenGuildBank)
	end
	if RD.acctVars.avtLog then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AVT_AP", EVENT_ALLIANCE_POINT_UPDATE, ApLog)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AVT_PEND_AP", EVENT_PENDING_CURRENCY_REWARD_CACHED, ApLog)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AVT_VET", EVENT_REWARD_TRACK_PROGRESS_GAINED, VetLog)
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_AVT_TELV", EVENT_TELVAR_STONE_UPDATE, TelvarLog)
		if InAlphaList(GetUnitDisplayName("player")) then--<< TESTING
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
						TraderSalesTotal.label:SetText (tostring(ZO_LocalizeDecimalNumber(GetTotalListingsValue())) .. " " .. GOLD_ICON .. " TOTAL")
						TraderSalesTotal:SetAlpha(1)
					end
				end, SEARCH_DELAY)
			else
				TraderSalesTotal:SetAlpha(0)
			end
		end)
		SecurePostHook(TRADING_HOUSE, "UpdateForGuildChange", function()
			local count, countmax = GetTradingHouseListingCounts()
			TraderListingCounter.label:SetText ("Listings " .. tostring(count) .. " of " .. tostring(countmax))
			if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
				zo_callLater(function()
					if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
						TraderSalesTotal.label:SetText (tostring(ZO_LocalizeDecimalNumber(GetTotalListingsValue())) .. " " .. GOLD_ICON .. " TOTAL")
						TraderSalesTotal:SetAlpha(1)
					end
				end, SEARCH_DELAY)
			else
				TraderSalesTotal:SetAlpha(0)
			end
		end)
		SecurePostHook(TRADING_HOUSE, "OnResponseReceived", function(responseType, result)
			if result == TRADING_HOUSE_RESULT_POST_PENDING or result == TRADING_HOUSE_RESULT_CANCEL_SALE_PENDING then
				local count, countmax = GetTradingHouseListingCounts()
				TraderListingCounter.label:SetText ("Listings " .. tostring(count) .. " of " .. tostring(countmax))
				if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
					zo_callLater(function()
						if TRADING_HOUSE:GetCurrentMode() == ZO_TRADING_HOUSE_MODE_LISTINGS then
							TraderSalesTotal.label:SetText (tostring(ZO_LocalizeDecimalNumber(GetTotalListingsValue())) .. " " .. GOLD_ICON .. " TOTAL")
							TraderSalesTotal:SetAlpha(1)
						end
					end, SEARCH_DELAY)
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
			zo_callLater(function() if TRADING_HOUSE_SEARCH:CanDoCommonOperation() then TRADING_HOUSE_SEARCH:DoSearch() end end, SEARCH_DELAY)
		end)
	end
	if RD.acctVars.pvpKillFeed then
		EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_KillFeed", EVENT_PVP_KILL_FEED_DEATH, PvpKillFeed)
	end
	EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_PlayerActivate", EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

local function AddOnLoaded(eventCode, addOnName)
	if addOnName ~= ADDON_NAME then return end
	ZO_CreateStringId("SI_BINDING_NAME_MOUNT_PLAYER", "Mount Group Member")
	ZO_CreateStringId("SI_BINDING_NAME_TRAVEL_TO_PLAYER", "Travel To Player & In Zone")
	ZO_CreateStringId("SI_BINDING_NAME_LEAVE_GROUP", "Leave Group & Exit Instance")
	if not BUI then ZO_CreateStringId("SI_BINDING_NAME_SIEGE_CAMERA_TOGGLE", "Siege Camera Toggle") end
	local defAcctVars = {
		savedPlayer = "|ccc0000@NotSet|r",
		travelOutside = false,
		bankManager = false,
		bankALL = false,
		storageManager = false,
		storageAll = false,
		withdrawOne = false,
		checkBankMemory = false,
		goldDeposit = false,
		noDeposit = "|ccc0000*DISABLED*|r",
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
		ttcPricing = "SuggestedPrice",
		traderEnhance = false,
		avtLog = false,
		minimumAVT = 100,
		bombSensitivity = 500,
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
	local defCharVars = {
		charClass = GetUnitClass("player"),
		veterancyProgress = 0,
	}
	local defJunkVars = {
	}
	local defAddonVars = {
	}
	local defBankedVars = {
	}
	RD.acctVars = ZO_SavedVars:NewAccountWide( RD.svName, RD.svVersion, nil, defAcctVars )
	RD.charVars = ZO_SavedVars:NewAccountWide( RD.svName, RD.svVersion, GetUnitName("player"), defCharVars )
	RD.junkMemory = ZO_SavedVars:NewAccountWide( RD.svName, RD.svVersion, "Junk Memory", defJunkVars )
	RD.addonMemory = ZO_SavedVars:NewAccountWide( RD.svName, RD.svVersion, "Addon Memory", defAddonVars )
	RD.bankedMemory = ZO_SavedVars:NewAccountWide( RD.svName, RD.svVersion, "Banked Memory", defBankedVars )
	RD.acctVars.balanceDisplay = nil
	RD.acctVars.withdrawAmount = nil
	--RD.acctVars.travelHome = nil--<< SAVE
	--RD.charVars.veterancyPoints = nil--<< SAVE
	--RD.charVars.veterancyRank = nil--<< SAVE
	InitializeSettingsPanel()
	InitializeSettings()
	if GetTimeStamp() > (RD.acctVars.pvpKillsReset + 86400) then SetClearKillFeed(false) end
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
end
EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, AddOnLoaded)