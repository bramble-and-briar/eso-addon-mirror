local KelaPadUI = KelaPadUI

-- Apply only the properties that differ from the current core style so future
-- ESO defaults are inherited. `removedKeys` preserves deliberate omissions.
local function KelaOverrideTooltipStyle(styleName, overrides, removedKeys)
    local style = ZO_TOOLTIP_STYLES[styleName]
    if not style then
        return
    end

    for key, value in pairs(overrides) do
        style[key] = value
    end

    if removedKeys then
        for _, key in ipairs(removedKeys) do
            style[key] = nil
        end
    end
end

-- redefine styles
function KelaPadUI.RedefineTooltipStyles ()
    --General 

    KelaOverrideTooltipStyle("title", {
        fontSize = KelaPadUI.TooltipSize.FONT_BIG,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        fontFace = "$(GAMEPAD_MEDIUM_FONT)",
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("statValuePairStat", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("statValuePairValue", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("championRequirements", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("fullWidth", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("statValueSlider", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("statValueSliderStat", {
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
    })
    KelaOverrideTooltipStyle("statValueSliderValue", {
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("succeeded", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("failed", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("bodySection", {
        customSpacing = 15,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    ZO_TOOLTIP_STYLES.bodySection1 = { 
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT, 
		width = KelaPadUI.TooltipSize.CONTENT_WIDTH, 
        fontColorField = KelaPadUI.Const.Colors.GENERAL_COLOR_OFF_WHITE, 
		fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,	
        fontFace = "$(GAMEPAD_LIGHT_FONT)", 
    }
    KelaOverrideTooltipStyle("bodyHeader", {
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("itemTagsSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("itemTradeBoPSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("itemTradeBoPHeader", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("bodyDescription", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("enchantIrreplaceable", {
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
    })
    --Character Attribute Tooltip 
    KelaOverrideTooltipStyle("attributeBody", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("equipmentBonusValue", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("equipmentBonusLowestPieceHeader", {
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
    })
    --Item Tooltip 
    KelaOverrideTooltipStyle("baseStatsSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("valueStatsSection", {
        paddingTop = 15,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("conditionOrChargeBarSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("conditionOrChargeBar", {
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("itemImprovementConditionOrChargeBar", {
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("ridingTrainingChargeBar", {
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("enchantDiff", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("enchantDiffAdd", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("enchantDiffRemove", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    ZO_TOOLTIP_STYLES.enchantDiffTextureContainer = { 
        layoutPrimaryDirection = "right", 
        layoutSecondaryDirection = "down", 
        paddingLeft = -35, 
        paddingTop = 3, 
        paddingRight = 3, 
        paddingBottom = -49, 
    }
    ZO_TOOLTIP_STYLES.enchantDiffTexture = { 
        width = 32, 
        height = 32 
    } 
    KelaOverrideTooltipStyle("topSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        fontFace = "$(GAMEPAD_MEDIUM_FONT)",
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("topSubsection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
    }, { "height" })
    KelaOverrideTooltipStyle("collectionsTopSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    }, { "dimensionConstraints" })
    KelaOverrideTooltipStyle("topSubsectionItemDetails", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        customSpacing = -4,
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
        height = 32,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("flavorText", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("prioritySellText", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("inactiveBonus", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("activeBonus", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("degradedStat", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("qualityTrash", {
        fontColorField = ITEM_QUALITY_TRASH,
    })
    KelaOverrideTooltipStyle("qualityNormal", {
        fontColorField = ITEM_QUALITY_NORMAL,
    })
    KelaOverrideTooltipStyle("qualityMagic", {
        fontColorField = ITEM_QUALITY_MAGIC,
    })
    KelaOverrideTooltipStyle("qualityArcane", {
        fontColorField = ITEM_QUALITY_ARCANE,
    })
    KelaOverrideTooltipStyle("qualityArtifact", {
        fontColorField = ITEM_QUALITY_ARTIFACT,
    })
    KelaOverrideTooltipStyle("qualityLegendary", {
        fontColorField = ITEM_QUALITY_LEGENDARY,
    })
    KelaOverrideTooltipStyle("bind", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("stolen", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("bagCountSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("itemTagTitle", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("itemTagDescription", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })

    --Gamepad Stable Tooltip 
    KelaOverrideTooltipStyle("stableGamepadTooltip", {
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("stableGamepadFlavor", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("stableGamepadTitle", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("poisonCount", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("equippedPoisonSection", {
        customSpacing = 15,
    })

    --Ability Tooltip 
    KelaOverrideTooltipStyle("abilityStatsSection", {
        childSpacing = 3,
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("abilityUpgrade", {
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("newEffectTitle", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("newEffectBody", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("abilityProgressBar", {
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
	-- Traits, Ingredient
    KelaOverrideTooltipStyle("hasIngredient", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("doesntHaveIngredient", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("traitKnown", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("traitUnknown", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })


    KelaOverrideTooltipStyle("keepBaseTooltipContent", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH - 120,
    })
    KelaOverrideTooltipStyle("keepUpgradeTooltipContent", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("gamepadElderScrollTooltipContent", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
	
	
    -- Achievement Tooltip 
    KelaOverrideTooltipStyle("achievementRewardsSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        paddingTop = 10,
        childSpacing = 10,
    })
    KelaOverrideTooltipStyle("achievementSummaryCategorySection", {
        paddingBottom = 10,
    })
    KelaOverrideTooltipStyle("achievementCriteriaSection", {
        paddingTop = 10,
        paddingBottom = 7,
        childSpacing = 7,
    })
    KelaOverrideTooltipStyle("achievementCriteriaBar", {
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH - 20,
    }, { "statusBarTemplateOverrideName" })
    KelaOverrideTooltipStyle("achievementDescriptionComplete", {
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH - 40,
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("achievementDescriptionIncomplete", {
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH - 40,
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("achievementName", {
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH - 60,
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    }, { "fontColorField" })
    KelaOverrideTooltipStyle("achievementComplete", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("achievementIncomplete", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })


    -- Loot tooltip 
    KelaOverrideTooltipStyle("lootTooltip", {
        width = 100,
    })
    -- Gamepad Social Tooltip 
    KelaOverrideTooltipStyle("socialTitle", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("socialStatsSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("socialStatsValue", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("socialOffline", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    -- Gamepad Collections  
    KelaOverrideTooltipStyle("collectionsInfoSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })

    KelaOverrideTooltipStyle("collectionsStatsSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })

    KelaOverrideTooltipStyle("collectionsRestrictionsSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })

    KelaOverrideTooltipStyle("collectionsStatsValue", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })

    KelaOverrideTooltipStyle("collectionsPersonality", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })

    -- Extra companion details in the Collections tooltip. Match the body text
    -- used by the base Collections info section (27px light font, off-white).
    -- The companion rapport sources table: one right-then-down section whose cells are lines with a
    -- width each, so every three cells make a row.
    ZO_TOOLTIP_STYLES.kelaRapportTable = {
        layoutPrimaryDirection = "right",
        layoutSecondaryDirection = "down",
        widthPercent = 100,
        paddingTop = 6,
        childSecondarySpacing = 8,
    }
    ZO_TOOLTIP_STYLES.kelaRapportAmountCell = { widthPercent = 20, fontSize = "$(GP_27)", fontColorField = GAMEPAD_TOOLTIP_COLOR_GENERAL_COLOR_1 }
    ZO_TOOLTIP_STYLES.kelaRapportActionCell = { widthPercent = 44, fontSize = "$(GP_27)", fontColorField = GAMEPAD_TOOLTIP_COLOR_GENERAL_COLOR_3 }
    ZO_TOOLTIP_STYLES.kelaRapportCooldownCell = { widthPercent = 36, fontSize = "$(GP_27)", fontColorField = GAMEPAD_TOOLTIP_COLOR_GENERAL_COLOR_3, horizontalAlignment = TEXT_ALIGN_RIGHT }
    ZO_TOOLTIP_STYLES.kelaRapportHeaderCell = { uppercase = true, fontColorField = GAMEPAD_TOOLTIP_COLOR_GENERAL_COLOR_2 }

    ZO_TOOLTIP_STYLES.companionCollectionsSection = {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        childSpacing = 10,
        customSpacing = 25,
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontFace = "$(GAMEPAD_LIGHT_FONT)",
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        fontColorField = GAMEPAD_TOOLTIP_COLOR_GENERAL_COLOR_3,
    }

    KelaOverrideTooltipStyle("collectionsEmoteGranted", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    -- Gamepad Crown Store Market 
    KelaOverrideTooltipStyle("instantUnlockIneligibilitySection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("instantUnlockIneligibilityLine", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    -- Gamepad Keep Information 
    KelaOverrideTooltipStyle("keepInfoSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    --Gamepad Voice Chat 
    KelaOverrideTooltipStyle("voiceChatBodyHeader", {
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("voiceChatPairLabel", {
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("voiceChatPairText", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("voiceChatGamepadReputation", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("voiceChatGamepadSpeaker", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("voiceChatGamepadSpeakerTitle", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("voiceChatGamepadSpeakerText", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("voiceChatGamepadStatValuePair", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })

    KelaOverrideTooltipStyle("groupTitleSection", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("groupDescription", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("groupDescriptionError", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("groupRolesTitleSection", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("groupRolesStatValuePairValue", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
	-- Gamepad Champion Screen 
    KelaOverrideTooltipStyle("championTitleSection", {
        width = 390,
        uppercase = true,
    })
    KelaOverrideTooltipStyle("championTitle", {
        width = 390,
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorField = KelaPadUI.Const.Colors.GENERAL_COLOR_WHITE,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        fontFace = "$(GAMEPAD_MEDIUM_FONT)",
    })
    KelaOverrideTooltipStyle("dividerLine", {
        width = 390,
    })
	-- Comparison
    KelaOverrideTooltipStyle("itemComparisonStatSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("itemComparisonStatValuePair", {
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT,
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("itemComparisonStatValuePairValue", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("itemComparisonStatValuePairDefaultColor", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    -- Dyes 
    KelaOverrideTooltipStyle("dyesSection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("dyeSwatchStyle", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("dyeSwatchEntrySection", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("dyeStampError", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    -- Housing Tooltips 
    KelaOverrideTooltipStyle("defaultAccessTopSection", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    KelaOverrideTooltipStyle("defaultAccessTitle", {
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("defaultAccessBody", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
    })
    --Gamepad Currency Tooltip 
    KelaOverrideTooltipStyle("currencyStatValuePair", {
        width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    })
    KelaOverrideTooltipStyle("currencyStatValuePairStat", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("currencyStatValuePairValue", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("requirementPass", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })
    KelaOverrideTooltipStyle("requirementFail", {
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM,
        fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    })

	-- Kela Styles
	ZO_TOOLTIP_STYLES.kelaTrade = {
		paddingTop = 3,
		paddingBottom = 3,
		customSpacing = 5, 
		childSpacing = 5, 
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT, 
		width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
		fontSize = KelaPadUI.TooltipSize.FONT_SMALL, 
		fontFace = "$(GAMEPAD_LIGHT_FONT)", 
		fontColorType = INTERFACE_COLOR_TYPE_TEXT_COLORS, 
		fontColorField = INTERFACE_TEXT_COLOR_NORMAL, 
		fontStyle = "soft-shadow-thick",
		uppercase = true, 
	}
	-- kela Quad1 (left collection) styles
 	ZO_TOOLTIP_STYLES.QUAD1title = { 
		fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM, 
        customSpacing = 5,		
        uppercase = true, 
        fontColorField = KelaPadUI.Const.Colors.GENERAL_COLOR_WHITE, 
        widthPercent = 100, 
	}
	ZO_TOOLTIP_STYLES.QUAD1collectionsInfoSection = { 
		customSpacing = 25, 
		childSpacing = 25, 
		widthPercent = 100, 
		fontColorType = INTERFACE_COLOR_TYPE_TEXT_COLORS, 
		fontColorField = INTERFACE_TEXT_COLOR_NORMAL,         
		fontFace = "$(GAMEPAD_LIGHT_FONT)", 
	}
	ZO_TOOLTIP_STYLES.QUAD1collectionsStatsSection = { 
		statValuePairSpacing = 10, 
		childSpacing = 20, 
		customSpacing = 20, 
		widthPercent = 100, 
		fontColorType = INTERFACE_COLOR_TYPE_TEXT_COLORS, 
		fontColorField = INTERFACE_TEXT_COLOR_NORMAL,  
	}
	ZO_TOOLTIP_STYLES.QUAD1collectionsRestrictionsSection = { 
		statValuePairSpacing = 10, 
		childSpacing = 10, 
		customSpacing = 20, 
		widthPercent = 100, 
		fontColorType = INTERFACE_COLOR_TYPE_TEXT_COLORS, 
		fontColorField = INTERFACE_TEXT_COLOR_NORMAL,  
	}
	
	-- Kela Styles InfoTooltip-------------------////////////////////////////////////////////////////////////
	
	ZO_TOOLTIP_STYLES.InfoTooltipDesc = {
		statValuePairSpacing = 20, 
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT, 
		width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
		fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM, 
		fontFace = "$(GAMEPAD_LIGHT_FONT)", 
		fontColorType = INTERFACE_COLOR_TYPE_TEXT_COLORS, 
		fontColorField = INTERFACE_TEXT_COLOR_NORMAL, 
		fontStyle = "soft-shadow-thick",
		uppercase = false, 
	}
    ZO_TOOLTIP_STYLES.InfoTooltipStatValuePair = { 
        height = 30, 
        widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT, 
		width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
    } 
    ZO_TOOLTIP_STYLES.InfoTooltipStatValuePairValueLeftAlign = { 
        fontSize = KelaPadUI.TooltipSize.FONT_MEDIUM, 
		widthPercent = KelaPadUI.TooltipSize.CONTENT_WIDTH_PERCENT, 
		width = KelaPadUI.TooltipSize.CONTENT_WIDTH,
        fontFace = "$(GAMEPAD_LIGHT_FONT)", 
        horizontalAlignment = TEXT_ALIGN_LEFT, 
    }
    ZO_TOOLTIP_STYLES.InfoTooltipStatValuePairStat = { 
        fontSize = KelaPadUI.TooltipSize.FONT_SMALL, 
		fontFace = "$(GAMEPAD_LIGHT_FONT)",
        uppercase = false, 
        fontColorField = KelaPadUI.Const.Colors.GENERAL_COLOR_OFF_WHITE, 
		fontColorType = INTERFACE_COLOR_TYPE_GAMEPAD_TOOLTIP,
    }

end
