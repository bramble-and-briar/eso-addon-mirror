local KelaPadUI = KelaPadUI

local colors = KelaPadUI.Const.Colors	

------------------------------------------------------------------------------
-- The item tooltip's layout is this add-on's main feature, and it replaces four methods of the
-- game's ZO_Tooltip on the two gamepad item tooltips (instances, not the class):
-- AddTypeSlotUniqueLine, AddItemValue, AddPoisonInfo and AddEnchant. A post-hook cannot do it,
-- because it cannot remove the lines the game's method adds. AddItemTitle only wraps the game's
-- method and calls it. Each replacement keeps the game's signature, and a replacement does not
-- follow the game when the game changes the method, so _tools/esoui_rules.py records the
-- fingerprint of each base method it was reconciled with (REPLACED_BASE_METHODS): the `replaced`
-- check warns when the game's version changes. Reconcile with the base method
-- (esoui/publicallingames/tooltip/itemtooltips.lua), then update the fingerprint.
	-- replace tooltips
function KelaPadUI.ReplaceTooltips (tooltip)	

	-- replace type, style and unique info
	tooltip.AddTypeSlotUniqueLine = function(control, itemLink, itemType, section, text1, text2, ...)	
		
		if(text1) then 
			local unique = IsItemLinkUnique(itemLink) 
			local uniqueEquipped = IsItemLinkUniqueEquipped(itemLink) 
			local formatSuffix 
			if(unique) then 
				formatSuffix = "_UNIQUE"
			elseif(uniqueEquipped) then 
				formatSuffix = "_UNIQUE_EQUIPPED"
			else 
				formatSuffix = "" 
			end 		
			-- The game marks a companion item on its own line (the base method does the same).
			if GetItemLinkActorCategory(itemLink) == GAMEPLAY_ACTOR_CATEGORY_COMPANION then
				section:AddLine(GetString(SI_ITEM_FORMAT_STR_COMPANION))
			end
			local lineText 
			local itemStyle = GetItemLinkItemStyle(itemLink)
			local equipType = GetItemLinkEquipType(itemLink) 	
			if equipType and itemStyle ~= ITEMSTYLE_NONE and equipType ~= EQUIP_TYPE_INVALID and equipType ~= EQUIP_TYPE_RING and equipType ~= EQUIP_TYPE_POISON and equipType ~= EQUIP_TYPE_NECK and equipType ~= EQUIP_TYPE_COSTUME then
		
				local itemType, specializedItemType = GetItemLinkItemType(itemLink) 
				local specializedItemTypeText = ZO_GetSpecializedItemTypeText(itemType, specializedItemType) 
				local armorType = GetItemLinkArmorType(itemLink)
				local weaponType = GetItemLinkWeaponType(itemLink) 			
				local styleColor, styleText = KelaPadUI.GetStyleHeaderLine(itemStyle)
				if itemType == ITEMTYPE_ARMOR and weaponType == WEAPONTYPE_NONE then 
					lineText = GetString("SI_EQUIPTYPE", equipType).." ("..GetString("SI_ARMORTYPE", armorType).." - "..styleColor:Colorize(styleText)..")"
				elseif weaponType ~= WEAPONTYPE_NONE then 
					lineText = GetString("SI_WEAPONTYPE", weaponType).." ("..GetString("SI_EQUIPTYPE", equipType).." - "..styleColor:Colorize(styleText)..")" 					
				end
			else
				-- The base game has no "unique" variants of these formats: format the text, then add the unique marker.
				if text2 and equipType ~= EQUIP_TYPE_RING and equipType ~= EQUIP_TYPE_NECK and equipType ~= EQUIP_TYPE_COSTUME then
					lineText = zo_strformat(SI_ITEM_FORMAT_STR_TEXT1_TEXT2, text1, text2)
				else
					lineText = text1
				end
				if formatSuffix == "_UNIQUE" then
					lineText = lineText.." "..GetString(SI_ITEM_FORMAT_STR_UNIQUE)
				elseif formatSuffix == "_UNIQUE_EQUIPPED" then
					lineText = lineText.." "..GetString(SI_ITEM_FORMAT_STR_UNIQUE_EQUIPPED)
				end
			end 
			if(lineText) then 
				section:AddLine(lineText, {fontSize = KelaPadUI.TooltipSize.FONT_SMALL, customSpacing = 0, childSpacing = 0})
			end 
			

		end
	end 
	
	-- replace currency and add trading info
	tooltip.AddItemValue = function(control, itemLink, ...)
	end
	
	local oldAddItemTitle = tooltip.AddItemTitle
	tooltip.AddItemTitle = function(control, itemLink, name, ...)
		local kelaLine = control:AcquireSection(control:GetStyle("kelaTrade")) 

		-- build the price line for the item
		local iconGold = zo_iconFormat("EsoUI/Art/currency/gamepad/gp_gold.dds", "32", "32") 

		local CONSIDER_CONDITION = true 
		local value = GetItemLinkValue(itemLink, not CONSIDER_CONDITION)
		local finalValue
		local effectiveValue
		local valueString = colors.COLOR_WHITE:Colorize(zo_strformat(SI_GAMEPAD_TOOLTIP_ITEM_VALUE_FORMAT, "0", iconGold))
		if(value > 0) then 
			effectiveValue = GetItemLinkValue(itemLink, CONSIDER_CONDITION) 
			finalValue = value 
			if(effectiveValue ~= value) then 
				finalValue = zo_strformat(SI_ITEM_FORMAT_STR_EFFECTIVE_VALUE_OF_MAX, effectiveValue, value)
			end 
			valueString = colors.COLOR_WHITE:Colorize(zo_strformat(SI_GAMEPAD_TOOLTIP_ITEM_VALUE_FORMAT, finalValue, iconGold))
		end
		-- The base-game value and the average price share the first line; each
		-- price source gets a line of its own below.
		local priceLines, averagePrice = KelaPadUI.GetPriceSummary(itemLink)
		if averagePrice then
			valueString = valueString..colors.COLOR_LIGHT_GREY:Colorize("   |   "..GetString(KELA_TOOLTIP_AVERAGE)..": ")..colors.COLOR_GOLD:Colorize(KelaPadUI.LocalizedFormatNumber(averagePrice, 0)).." |t24:24:EsoUI/Art/currency/currency_gold.dds|t"
		end

		kelaLine:AddLine(valueString)
		for _, line in ipairs(priceLines) do
			kelaLine:AddLine(line)
		end
		control:AddSection(kelaLine)
		oldAddItemTitle(control, itemLink, name, ...)
	end
	
	-- replace charge, condition and poison bar
	tooltip.AddPoisonInfo = function(control, itemLink, equipSlot, ...)	
		local hasPoison, poisonCount, poisonHeader, poisonItemLink = GetItemPairedPoisonInfo(equipSlot) 
		if(hasPoison) then 
			--Poison Count 
			local poisonSection = control:AcquireSection(control:GetStyle("bodyHeader"), {paddingTop = 2, paddingBottom = -5, uppercase = false})
			local poisonString = colors.COLOR_POISON:Colorize(zo_iconTextFormatNoSpace("EsoUI/Art/Tooltips/icon_poison.dds", 32, 32, poisonCount).." - "..poisonHeader)
			poisonSection:AddLine(poisonString, {fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM}) 
			control:AddSection(poisonSection) 
			--Poison Ability 
			control:AddOnUseAbility(poisonItemLink, {fontSize = KelaPadUI.TooltipSize.FONT_SMALL})
		end 
	end
------------------------------------------------------------------------------
	-- replace enchant section	ESOUI/art/enchanting/enchanting_highlight.dds
	-- Signature and return values follow core ZO_Tooltip:AddEnchant: the caller
	-- uses the returned suppression info to add the "disabled by" line.
	tooltip.AddEnchant = function(control, itemLink, enchantDiffMode, equipSlot, extraData)
		local hasEnchant, enchantHeader, enchantDescription = GetItemLinkEnchantInfo(itemLink)
		if not hasEnchant then
			return ITEM_BONUS_SUPPRESSION_TYPE_NONE, 0
		end
		local stringEnchant = ""
		enchantDiffMode = enchantDiffMode or (extraData and extraData.enchantDiffMode) or ZO_ENCHANT_DIFF_NONE
		local itemBonusSuppressionType, itemBonusSuppressionRefId = ITEM_BONUS_SUPPRESSION_TYPE_NONE, 0
		if enchantDiffMode == ZO_ENCHANT_DIFF_NONE and extraData and extraData.showSuppression then
			itemBonusSuppressionType, itemBonusSuppressionRefId = GetItemEnchantSuppressionInfo()
		end
		local enchantSection = control:AcquireSection(control:GetStyle("bodySection"))
		local itemType = GetItemLinkItemType(itemLink)
		local equipType = GetItemLinkEquipType(itemLink) 	
		local strIcon = "ESOUI/art/enchanting/enchanting_highlight.dds"
		if(hasEnchant) then 
			stringEnchant = enchantHeader
				local stringEnchantShort
			if string.find(stringEnchant,":") then 
				stringEnchantShort = string.upper(string.sub(stringEnchant, string.find(stringEnchant,":") + 2, string.len(stringEnchant)))
			else 
				stringEnchantShort = string.upper(stringEnchant)
			end
			if enchantDiffMode == ZO_ENCHANT_DIFF_NONE then 
				if (IsItemAffectedByPairedPoison(equipSlot)) then 
					stringEnchant = zo_iconFormat(strIcon, 44, 44).." "..colors.COLOR_WHITE:Colorize(stringEnchantShort).." - "..colors.COLOR_POISON:Colorize(GetString(SI_TOOLTIP_ENCHANT_SUPPRESSED_BY_POISON))
					local suppressedStyle = control:GetStyle("suppressedAbility") 
				else 
					stringEnchant = zo_iconFormat(strIcon, 44, 44).." "..colors.COLOR_WHITE:Colorize(stringEnchantShort).." - "..enchantDescription
				end 
			end 
		end 
		enchantSection:AddLine(stringEnchant, control:GetStyle("bodyDescription"))  
		control:AddSection(enchantSection) 
		if hasEnchant and enchantDiffMode ~= ZO_ENCHANT_DIFF_NONE then 
			local diffColorStyle, icon 
			if enchantDiffMode == ZO_ENCHANT_DIFF_ADD then 
				diffColorStyle = control:GetStyle("enchantDiffAdd") 
				icon = "EsoUI/Art/Buttons/pointsPlus_up.dds" 
			elseif enchantDiffMode == ZO_ENCHANT_DIFF_REMOVE then 
				diffColorStyle = control:GetStyle("enchantDiffRemove") 
				icon = "EsoUI/Art/Buttons/pointsMinus_up.dds" 
			else 
				-- If this assert is hit, support needs to be added for the additional 
				-- enchant diff modes, which do not exist at the time of writing. 
				assert(false) 
			end 
			local enchantmentDescriptionSection = control:AcquireSection(diffColorStyle, control:GetStyle("enchantDiff")) 
			local diffSection = control:AcquireSection(control:GetStyle("enchantDiffTextureContainer")) 
			diffSection:AddTexture(icon, control:GetStyle("enchantDiffTexture")) 
			enchantmentDescriptionSection:AddSection(diffSection) 
			enchantmentDescriptionSection:AddLine(enchantDescription, control:GetStyle("bodyDescription"))
			control:AddSection(enchantmentDescriptionSection)
		end
		return itemBonusSuppressionType, itemBonusSuppressionRefId
	end
end
