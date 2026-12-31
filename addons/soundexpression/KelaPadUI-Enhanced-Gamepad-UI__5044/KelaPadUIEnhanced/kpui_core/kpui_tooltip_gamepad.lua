local KelaPadUI = KelaPadUI

-- The game's tooltip class, with tooltips, backgrounds and layouts of our own.
local KPUI_GamepadTooltip = setmetatable({}, { __index = ZO_GamepadTooltip })
local colors = KelaPadUI.Const.Colors

-- The add-on's own layout functions, called as Layout...(tooltip, ...) with the tooltip to
-- fill. They live here, not on the game's ZO_Tooltip class, so the game's tooltip code and
-- other add-ons never see them. KelaPadUI.GamepadTooltips:Layout<Name>(type, ...) looks a
-- name up here first and then on the tooltip itself (the game's own layouts).
KelaPadUI.TooltipLayouts = {}


local unknownLayoutsLogged = {}

local function LayoutFunction(self, tooltipType, ...)
    local tooltipContainer = self:GetTooltipContainer(tooltipType)
    if tooltipContainer == nil then
        return
    end

    local tooltipContainerTip = self:GetAndInitializeTooltipContainerTip(tooltipType)

    local tooltipFunction = KelaPadUI.TooltipLayouts[self.currentLayoutFunctionName]
        or tooltipContainerTip.tooltip[self.currentLayoutFunctionName]
    if tooltipFunction == nil then
        -- A layout name that exists neither here nor on the tooltip: usually a typo. Log it
        -- once per name so it does not fail silently.
        if not unknownLayoutsLogged[self.currentLayoutFunctionName] then
            unknownLayoutsLogged[self.currentLayoutFunctionName] = true
            KelaPadUI.LogMessage("Warn", "Unknown tooltip layout: %s", tostring(self.currentLayoutFunctionName))
        end
        return nil
    end

    local tooltipInfo = self:GetTooltipInfo(tooltipType)
    tooltipContainerTip:ClearLines(tooltipInfo.resetScroll)
    local returnValue = tooltipFunction(tooltipContainerTip.tooltip, ...)
    local tooltipFragment = self:GetTooltipFragment(tooltipType)
    if tooltipContainerTip:HasControls() then
        SCENE_MANAGER:AddFragment(tooltipFragment)
        if self:DoesAutoShowTooltipBg(tooltipType) then
            SCENE_MANAGER:AddFragment(self:GetTooltipBgFragment(tooltipType))
        end
    else
        SCENE_MANAGER:RemoveFragment(tooltipFragment)
        if self:DoesAutoShowTooltipBg(tooltipType) then
            SCENE_MANAGER:RemoveFragment(self:GetTooltipBgFragment(tooltipType))
        end
    end
    return returnValue
end

KPUI_GamepadTooltip.metaTable =
{
    __index = function(t, key)
        local value = KPUI_GamepadTooltip[key]
        -- Only Layout... names become layout calls; any other unknown name stays nil so a typo
        -- fails loudly instead of running a layout.
        if value == nil and type(key) == "string" and key:sub(1, 6) == "Layout" then
            t.currentLayoutFunctionName = key
            return LayoutFunction
        end
        return value
    end,
}

-- Tooltip types: the keys of KelaPadUI.GamepadTooltips.tooltips.
KelaPadUI.TooltipType = {
    RIGHT = "KPUI_GAMEPAD_RIGHT_TOOLTIP",
    TRADING = "KPUI_GAMEPAD_TRADING_TOOLTIP",
    COMPARE = "KPUI_GAMEPAD_COMPARE_TOOLTIP",
    COMPARE2 = "KPUI_GAMEPAD_COMPARE_TOOLTIP2",
    LEFT_DIALOG = "KPUI_GAMEPAD_LEFT_DIALOG_TOOLTIP",
}

-- Not a layout name, so it is a real method: it clears the tooltip control itself.
function KPUI_GamepadTooltip:ClearLines(tooltipType)
    self.currentLayoutFunctionName = "ClearLines"
    return LayoutFunction(self, tooltipType)
end

local function CreateTooltipWindow(name, drawTier)
    local window = CreateTopLevelWindow(name)
    window:SetAnchorFill(GuiRoot)
    window:SetDrawTier(drawTier)
    return window
end

function KPUI_GamepadTooltip:Initialize()
    self.tooltips = {}

    -- Above the dialogs, for the tooltip that stands next to one.
    local dialogWindow = CreateTooltipWindow("KPUI_GamepadDialogTooltipTopLevel", DT_HIGH)
    local window = CreateTooltipWindow("KPUI_GamepadTooltipTopLevel", DT_MEDIUM)
    self:InitializeTooltip(KelaPadUI.TooltipType.RIGHT, window, "Right", 4, GAMEPAD_TOOLTIP_NORMAL_BG, LEFT)
    self:InitializeTooltip(KelaPadUI.TooltipType.TRADING, window, "Trading", 4, GAMEPAD_TOOLTIP_NORMAL_BG, RIGHT)
    self:InitializeTooltip(KelaPadUI.TooltipType.COMPARE, window, "Compare", 4, GAMEPAD_TOOLTIP_DARK_BG, LEFT)
    self:InitializeTooltip(KelaPadUI.TooltipType.COMPARE2, window, "Compare2", 4, GAMEPAD_TOOLTIP_DARK_BG, LEFT)
    self:InitializeTooltip(KelaPadUI.TooltipType.LEFT_DIALOG, dialogWindow, "Left", 2, GAMEPAD_TOOLTIP_DARK_BG, RIGHT)
end

-- `layers`: the background is drawn once for each name, so two make a darker one.
local function CreateBackground(tooltipControl, suffix, quadrant, layers)
    local background = CreateControl(tooltipControl:GetName()..suffix, tooltipControl:GetParent(), CT_CONTROL)
    background:SetHidden(true)
    background:SetAnchorFill(tooltipControl)
    for _, layer in ipairs(layers) do
        CreateControlFromVirtual("$(parent)"..layer, background, "ZO_SharedGamepadNavQuadrant_"..quadrant.."_Background_Template")
    end
    return background, ZO_FadeSceneFragment:New(background, true)
end

-- Replaces the game's version, which looks its controls up by name and stores fragments in globals.
function KPUI_GamepadTooltip:InitializeTooltip(tooltipType, window, prefix, quadrant, bgType, scrollIndicatorSide)
    local control = CreateControlFromVirtual("$(parent)"..prefix.."Tooltip", window, "ZO_GamepadGrid_NavQuadrant_"..quadrant.."_Anchors")
    control:SetHidden(true)
    control.container = CreateControlFromVirtual("$(parent)Container", control, "ZO_GamepadGrid_NavQuadrant_ContainerAnchors")
    local tip = CreateControlFromVirtual("$(parent)Tip", control.container, "ZO_ScrollTooltip_Gamepad")
    tip:SetAnchorFill(control.container)
    tip:SetDrawTier(DT_MEDIUM)
    tip.initialized = false
    control.container.tip = tip

    local bgControl, bgFragment = CreateBackground(control, "Bg", quadrant, { "Bg" })
    local darkBgControl, darkBgFragment = CreateBackground(control, "DarkBg", quadrant, { "Bg", "Darkener" })
    self.tooltips[tooltipType] =
    {
        control = control,
        bgControl = bgControl,
        darkBgControl = darkBgControl,
        fragment = ZO_FadeSceneFragment:New(control, true),
        bgFragment = bgFragment,
        darkBgFragment = darkBgFragment,
        autoShowBg = true,
        defaultAutoShowBg = true,
        bgType = bgType,
        resetScroll = true,
        scrollIndicatorSide = scrollIndicatorSide,
    }
    self:SetScrollIndicatorSide(tooltipType, scrollIndicatorSide)
end

function KPUI_GamepadTooltip:HideTooltip(tooltipType)
	SCENE_MANAGER:RemoveFragment(self:GetTooltipFragment(tooltipType))
	SCENE_MANAGER:RemoveFragment(self:GetTooltipBgFragment(tooltipType))
end

-- The game's ClearTooltip calls this; these tooltips have no status label.
function KPUI_GamepadTooltip:ClearStatusLabel()
end

KelaPadUI.GamepadTooltips = KPUI_GamepadTooltip:New()


function KelaPadUI.TooltipLayouts.LayoutDescriptionTooltip(self, title, desc)
    self:AddLine(title, self:GetStyle("title"))
    local bodySection = self:AcquireSection(self:GetStyle("bodySection"))	
    if desc then bodySection:AddLine(desc, self:GetStyle("bodyDescription")) end
    self:AddSection(bodySection)
end

function KelaPadUI.TooltipLayouts.LayoutItemStatComparisonItemLink(self, itemLink, comparisonSlot)
 	
	local name = colors.COLOR_WHITE:Colorize(string.upper(GetString("SI_EQUIPSLOT", comparisonSlot)))
	self:AddLine(name, self:GetStyle("title"), {fontSize = KelaPadUI.TooltipSize.FONT_BIG, customSpacing = 0, childSpacing = 30})
	
	local statDeltaLookup = ZO_GetStatDeltaLookupFromItemComparisonReturns(CompareItemLinkToCurrentlyEquipped(itemLink, comparisonSlot))
    for _, statGroup in ipairs(ZO_INVENTORY_STAT_GROUPS) do
        local statSection = self:AcquireSection(self:GetStyle("itemComparisonStatSection"))
        for _, stat in ipairs(statGroup) do
            
            local statName = zo_strformat(SI_STAT_NAME_FORMAT, GetString("SI_DERIVEDSTATS", stat))
            local currentValue = GetPlayerStat(stat)
            local statDelta = statDeltaLookup[stat] or 0
            local valueToShow = currentValue + statDelta
            
            if stat == STAT_SPELL_CRITICAL or stat == STAT_CRITICAL_STRIKE then
                local newPercent = GetCriticalStrikeChance(valueToShow)
                valueToShow = zo_strformat(SI_STAT_VALUE_PERCENT, newPercent)
            end

            local colorStyle = self:GetStyle("itemComparisonStatValuePairDefaultColor")
            if statDelta ~= 0 then
                local icon
                if statDelta > 0 then
                    colorStyle = self:GetStyle("succeeded")
                    icon = "EsoUI/Art/Buttons/Gamepad/gp_upArrow.dds"
                else
                    colorStyle = self:GetStyle("failed")
                    icon = "EsoUI/Art/Buttons/Gamepad/gp_downArrow.dds"
                end
                valueToShow = valueToShow .. zo_iconFormatInheritColor(icon, 24, 24)
            end

            local statValuePair = statSection:AcquireStatValuePair(self:GetStyle("itemComparisonStatValuePair"))
            statValuePair:SetStat(statName, self:GetStyle("statValuePairStat"))
            statValuePair:SetValue(valueToShow, self:GetStyle("itemComparisonStatValuePairValue"), colorStyle)
            statSection:AddStatValuePair(statValuePair)
        end
        self:AddSection(statSection)
    end
end

-- A line of space at the bonuses' height.
local function AddSetSpacer(tooltip, section)
	section:AddLine(" ", tooltip:GetStyle("bodyDescription"), {customSpacing = -20})
end

local function AddSetBonuses(tooltip, data, isSpaced)
	local itemLink = LibSets.buildItemLink(LibSets.GetSetItemId(data.setID))
	if not itemLink then
		return
	end
	local section = tooltip:AcquireSection(tooltip:GetStyle("bodySection"))
	if isSpaced then
		AddSetSpacer(tooltip, section)
	end
	section:AddLine(colors.COLOR_WHITE:Colorize(GetString(KELA_SETS_TOOLTIP_BONUSES)), tooltip:GetStyle("bodyDescription"))
	local _, _, numBonuses = GetItemLinkSetInfo(itemLink, false)
	for i = 1, numBonuses do
		local _, bonusDescription = GetItemLinkSetBonusInfo(itemLink, false, i)
		section:AddLine(bonusDescription, tooltip:GetStyle("activeBonus"), tooltip:GetStyle("bodyDescription"))
	end
	if isSpaced then
		AddSetSpacer(tooltip, section)
	end
	tooltip:AddSection(section)
end

-- One side of a comparison: the set's name, what it is made of, and its bonuses.
local function AddComparedSet(tooltip, data)
	local section = tooltip:AcquireSection(tooltip:GetStyle("bodySection"))
	section:AddLine(colors.COLOR_WHITE:Colorize(string.upper(data.setName)), tooltip:GetStyle("title"))
	section:AddLine(GetString(KELA_SETSLIST_HEADER_OBTAINABLEITEMS)..": "..colors.COLOR_WHITE:Colorize(data.setObtainableItemsFull), tooltip:GetStyle("bodyDescription"))
	tooltip:AddSection(section)
	AddSetBonuses(tooltip, data)
end

-- A set, or a set below the one it is compared with.
function KelaPadUI.TooltipLayouts.LayoutSetTooltip(self, data, comparedData)
	if comparedData then
		AddComparedSet(self, comparedData)
		local divider = self:AcquireSection(self:GetStyle("bodySection"))
		AddSetSpacer(self, divider)
		divider:AddLine("________________________________", self:GetStyle("bodyDescription"), {customSpacing = -20, horizontalAlignment = TEXT_ALIGN_CENTER})
		AddSetSpacer(self, divider)
		self:AddSection(divider)
		AddComparedSet(self, data)
	else	
		local bodySection = self:AcquireSection(self:GetStyle("bodySection"))	
		local name = colors.COLOR_WHITE:Colorize(string.upper(data.setName))
		if name then bodySection:AddLine(name, self:GetStyle("title")) end

		if data.setTypeName then bodySection:AddLine(GetString(KELA_SETSLIST_HEADER_SETTYPE)..": "..data.setTypeName, self:GetStyle("bodyDescription")) end
		if data.setDLCName then bodySection:AddLine(GetString(KELA_SETSLIST_HEADER_DLC)..": "..colors.COLOR_WHITE:Colorize(data.setDLCName), self:GetStyle("bodyDescription")) end
		if data.setObtainableItemsFull then bodySection:AddLine(GetString(KELA_SETSLIST_HEADER_OBTAINABLEITEMS)..": "..colors.COLOR_WHITE:Colorize(data.setObtainableItemsFull), self:GetStyle("bodyDescription")) end

		if data.setZoneNames then 
			local ZoneText
			if data.DMText then
				ZoneText = GetString(KELA_SETSLIST_HEADER_DROPZONE)..": "..colors.COLOR_WHITE:Colorize(tostring(data.setZoneNames)).." ("..data.DMText..")"
			else
				ZoneText = GetString(KELA_SETSLIST_HEADER_DROPZONE)..": "..colors.COLOR_WHITE:Colorize(tostring(data.setZoneNames))
			end
			bodySection:AddLine(ZoneText, self:GetStyle("bodyDescription")) 
		end

		bodySection:AddLine(" ", self:GetStyle("bodyDescription"), {customSpacing = -20}) 
		self:AddSection(bodySection)
		
		if data.setTraits or data.setVeteran or data.setBindType then -- or data.setWayshrines then
			local bodySection = self:AcquireSection(self:GetStyle("bodySection"))	
			bodySection:AddLine(colors.COLOR_WHITE:Colorize(GetString(KELA_SETS_TOOLTIP_EXTRA)), self:GetStyle("bodyDescription"))
			self:AddSection(bodySection)
			local ExtraList
			local infoExtraSection = self:AcquireSection(self:GetStyle("InfoTooltipDesc"))
			local infoExtra = self:AcquireStatValuePair(self:GetStyle("InfoTooltipStatValuePair"))
			local bop = colors.COLOR_BROWN:Colorize("- ")
			if data.setTraits then 
				ExtraList = bop..colors.COLOR_PINK:Colorize(GetString(KELA_SETS_TOOLTIP_TRAITS1))..colors.COLOR_WHITE:Colorize(data.setTraits)..colors.COLOR_PINK:Colorize(GetString(KELA_SETS_TOOLTIP_TRAITS2))
			end
			if data.canTeleport then 
				if ExtraList then
					ExtraList = ExtraList.."\n"..bop..colors.COLOR_STAMINA:Colorize(GetString(KELA_SETS_TOOLTIP_HAVEWAYSHRINE))
				else
					ExtraList = bop..colors.COLOR_STAMINA:Colorize(GetString(KELA_SETS_TOOLTIP_HAVEWAYSHRINE))
				end
			end
			if data.setVeteran then
				if ExtraList then
					ExtraList = ExtraList.."\n"..bop..colors.COLOR_ORANGE:Colorize(GetString(KELA_SETS_VETERANFULL))
				else
					ExtraList = bop..colors.COLOR_ORANGE:Colorize(GetString(KELA_SETS_VETERANFULL))
				end
			end
			if data.setBindType then 
				if ExtraList then
					ExtraList = ExtraList.."\n"..bop..colors.COLOR_BROWN:Colorize(GetString("SI_BINDTYPE", data.setBindType))
				else
					ExtraList = bop..colors.COLOR_BROWN:Colorize(GetString("SI_BINDTYPE", data.setBindType))
				end
			end
			infoExtra:SetStat(" ", self:GetStyle("InfoTooltipStatValuePairStat"))
			infoExtra:SetValue(ExtraList, self:GetStyle("InfoTooltipStatValuePairValueLeftAlign"))
			infoExtraSection:AddStatValuePair(infoExtra)
			self:AddSection(infoExtraSection)		
		end	
		
		AddSetBonuses(self, data, true)

		if data.DMTextFull then 
			local bodySection = self:AcquireSection(self:GetStyle("bodySection"))	
			bodySection:AddLine(colors.COLOR_WHITE:Colorize(GetString(KELA_SETS_TOOLTIP_DROPMECHANIC)), self:GetStyle("bodyDescription"))
			self:AddSection(bodySection)
			local infoDMSection = self:AcquireSection(self:GetStyle("InfoTooltipDesc"))
			local infoDM = self:AcquireStatValuePair(self:GetStyle("InfoTooltipStatValuePair"))
			infoDM:SetStat(" ", self:GetStyle("InfoTooltipStatValuePairStat"))
			infoDM:SetValue(data.DMTextFull, self:GetStyle("InfoTooltipStatValuePairValueLeftAlign"))
			infoDMSection:AddStatValuePair(infoDM)
			self:AddSection(infoDMSection)	
		end	
			
	
	end
	
end
