MyUIMover.Register(function()
local BUI=MyUIMover
local NAME = "MyUIMover_Values"


--------------------------------------------------------------------------------
-- Utilities
--------------------------------------------------------------------------------

local function FormatValues(delimited, current, maximum, shield, trauma)
    if not maximum or maximum <= 0 then return "" end
    local function exact(n) return string.format("%.0f", tonumber(n) or 0) end
    local result=exact(current)
    shield=math.abs(tonumber(shield) or 0)
    trauma=math.abs(tonumber(trauma) or 0)
    if shield>0 then result=result.." + "..exact(shield) end
    if trauma>0 then result=result.." - "..exact(trauma) end
    return result..string.format(" (%d%%)",math.floor(100*(tonumber(current) or 0)/maximum))
end

local function GetCurrentShieldAndTrauma( unitTag )
	local shield = GetUnitAttributeVisualizerEffectInfo(unitTag, ATTRIBUTE_VISUAL_POWER_SHIELDING, STAT_MITIGATION, ATTRIBUTE_HEALTH, COMBAT_MECHANIC_FLAGS_HEALTH)
	local trauma = GetUnitAttributeVisualizerEffectInfo(unitTag, ATTRIBUTE_VISUAL_TRAUMA, STAT_MITIGATION, ATTRIBUTE_HEALTH, COMBAT_MECHANIC_FLAGS_HEALTH)
	return shield, trauma
end

local function RegisterShieldAndTraumaUpdate( unitTag, callback )
	local name = NAME .. unitTag
	-- Looping through EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED
	for _,eventCode in ipairs({EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED}) do
		EVENT_MANAGER:RegisterForEvent(name, eventCode, callback)
		EVENT_MANAGER:AddFilterForEvent(name, eventCode, REGISTER_FILTER_UNIT_TAG, unitTag)
	end
end


--------------------------------------------------------------------------------
-- Settings
--------------------------------------------------------------------------------

local SV = { nocolors=false }

-- Attribute Bars
-- /ingame/playerattributebars/playerattributebars.lua
--------------------------------------------------------------------------------

local function RefreshAttributeBar( bar )
	local current, _, effectiveMax = GetUnitPower(bar:GetEffectiveUnitTag(), bar.powerType)
	bar:UpdateResourceNumbersLabel(current, effectiveMax)
end

local function HookAttributeBars( )
	local unitTag = "player"

	local hookFunc = function( self, current, maximum )
		if (self.control.resourceNumbersLabel) then
			local shield,trauma
            if self.powerType==COMBAT_MECHANIC_FLAGS_HEALTH then shield,trauma=GetCurrentShieldAndTrauma(unitTag) end
            self.control.resourceNumbersLabel:SetText(FormatValues(false, current, maximum, shield, trauma))
            self.control.resourceNumbersLabel:SetHidden(false)
		end
		return true
	end

	for _, bar in ipairs(PLAYER_ATTRIBUTE_BARS.bars) do
		if (bar:GetEffectiveUnitTag() == unitTag and (bar.powerType == COMBAT_MECHANIC_FLAGS_HEALTH or bar.powerType == COMBAT_MECHANIC_FLAGS_MAGICKA or bar.powerType == COMBAT_MECHANIC_FLAGS_STAMINA)) then
			ZO_PreHook(bar, "UpdateResourceNumbersLabel", hookFunc)

			if (bar.powerType == COMBAT_MECHANIC_FLAGS_HEALTH) then
				bar.iabShield, bar.iabTrauma = GetCurrentShieldAndTrauma(unitTag)
				RegisterShieldAndTraumaUpdate(unitTag, function( eventCode, _, unitAttributeVisual, _, _, _, value, newValue )
					if (unitAttributeVisual == ATTRIBUTE_VISUAL_POWER_SHIELDING or unitAttributeVisual == ATTRIBUTE_VISUAL_TRAUMA) then
						if (eventCode == EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED) then
							value = 0
						elseif (eventCode == EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED) then
							value = newValue
						end
						if (unitAttributeVisual == ATTRIBUTE_VISUAL_POWER_SHIELDING) then
							bar.iabShield = value
						else
							bar.iabTrauma = value
						end
						RefreshAttributeBar(bar)
					end
				end)
			end

			RefreshAttributeBar(bar)
		end
	end
end


--------------------------------------------------------------------------------
-- Target Frame
-- /esoui/ingame/unitframes/unitframes.lua
-- /esoui/ingame/unitattributevisualizer/modules/powershield.lua
--------------------------------------------------------------------------------

local function GetShieldModule( frame )
	local visualizer = frame.attributeVisualizer
	for module in pairs(visualizer and visualizer.visualModules or { }) do
		if (module.layoutData == VISUALIZER_ANGLE_POWER_SHIELD_LAYOUT_DATA) then
			module.IAB_UpdateGradient = function( self, gradientOverride )
				if (self.layoutData.fakeHealthGradientOverride ~= gradientOverride) then
					self.layoutData.fakeHealthGradientOverride = gradientOverride
					local info = self.attributeInfo and self.attributeInfo[ATTRIBUTE_HEALTH]
					if (info and info.overlayControls) then
						local fakeHealthGradient = gradientOverride or ZO_POWER_BAR_GRADIENT_COLORS[COMBAT_MECHANIC_FLAGS_HEALTH]
						for _, overlay in ipairs(info.overlayControls) do
							ZO_StatusBar_SetGradientColor(overlay.fakeHealthBar, fakeHealthGradient)
						end
					end
				end
			end
			return module
		end
	end
end

local function HookTargetFrame( )
	local unitTag = "reticleover"

	local targetFrame = UNIT_FRAMES:GetFrame(unitTag)

	-- Health Bar --------------------------------------------------------------
	local bar = targetFrame and targetFrame.healthBar
	local numbersLabel = bar and bar.resourceNumbersLabel

	if (numbersLabel) then
		numbersLabel:SetDrawTier(DT_HIGH)
		numbersLabel:SetDrawLayer(DL_OVERLAY)
		numbersLabel:SetDrawLevel(10)

		ZO_PreHook(bar, "UpdateText", function( self )
			numbersLabel:SetText(FormatValues(false, self.currentValue, self.maxValue, GetCurrentShieldAndTrauma(unitTag)))
            numbersLabel:SetHidden(false)
			return true
		end)

		RegisterShieldAndTraumaUpdate(unitTag, function( _, _, unitAttributeVisual )
			if (unitAttributeVisual == ATTRIBUTE_VISUAL_POWER_SHIELDING or unitAttributeVisual == ATTRIBUTE_VISUAL_TRAUMA) then
				bar:UpdateText()
			end
		end)

		bar:UpdateText()

		local GetGradient = function( reactionColorType )
			local r, g, b, a = GetInterfaceColor(INTERFACE_COLOR_TYPE_UNIT_REACTION_COLOR, reactionColorType)
			return { ZO_ColorDef:New(r * 0.6, g * 0.6, b * 0.6, a), ZO_ColorDef:New(r, g, b, a) }
		end

		local reactionOverrides = {
			[UNIT_REACTION_HOSTILE] = GetGradient(UNIT_REACTION_COLOR_HOSTILE),
			[UNIT_REACTION_NEUTRAL] = GetGradient(UNIT_REACTION_COLOR_NEUTRAL),
			[UNIT_REACTION_FRIENDLY] = GetGradient(UNIT_REACTION_COLOR_FRIENDLY),
			[UNIT_REACTION_PLAYER_ALLY] = GetGradient(UNIT_REACTION_COLOR_PLAYER_ALLY),
			[UNIT_REACTION_NPC_ALLY] = GetGradient(UNIT_REACTION_COLOR_NPC_ALLY),
			[UNIT_REACTION_COMPANION] = GetGradient(UNIT_REACTION_COLOR_COMPANION),
		}

		local shieldModule = GetShieldModule(targetFrame)

		SecurePostHook(targetFrame, "UpdateUnitReaction", function( self )
			local override = not SV.nocolors and reactionOverrides[GetUnitReaction(unitTag)] or nil
			if (bar.barType) then
				bar:SetColor(bar.barType, override)
			end
			if (shieldModule) then
				shieldModule:IAB_UpdateGradient(override)
			end
		end)

		targetFrame:UpdateUnitReaction()
	end


end


local function HookTargetClassIcon()
    local unitTag = "reticleover"
    local targetFrame = UNIT_FRAMES:GetFrame(unitTag)
    local rankIcon = targetFrame.rankIcon
    local classIcon = WINDOW_MANAGER:CreateControl(nil, targetFrame.frame, CT_TEXTURE)
    classIcon:SetAnchor(LEFT, rankIcon, RIGHT)
    classIcon:SetHidden(true)
    local function RefreshClassIcon()
        local classId = GetUnitClassId(unitTag)
        local index = classId and classId > 0 and GetClassIndexById(classId)
        if index and index > 0 then
            local gp = BUI.IsGamepad()
            local width, height = rankIcon:GetDimensions()
            local scale = gp and 0.75 or 0.85
            local iconKB, iconGP = select(7, GetClassInfo(index))
            local path = (gp and iconGP) or iconKB
            if path and path ~= "" then
                classIcon:SetDimensions(width * scale, height * scale)
                classIcon:SetTexture(path)
                classIcon:SetHidden(false)
                return
            end
        end
        classIcon:SetHidden(true)
    end
    SecurePostHook(targetFrame, "UpdateRank", RefreshClassIcon)
    EVENT_MANAGER:RegisterForEvent(NAME .. "ClassIcon", EVENT_RETICLE_TARGET_CHANGED, RefreshClassIcon)
    RefreshClassIcon()
end


--------------------------------------------------------------------------------
-- Boss Bar
-- /esoui/ingame/unitframes/bossbar.lua
--------------------------------------------------------------------------------

local function HookBossBar( )
	SecurePostHook(BOSS_BAR, "RefreshBossHealthBar", function( self )
		local totalHealth = 0
		local totalMaxHealth = 0
		for _, bossEntry in pairs(self.bossHealthValues) do
			totalHealth = totalHealth + bossEntry.health
			totalMaxHealth = totalMaxHealth + bossEntry.maxHealth
		end
		self.healthText:SetText(FormatValues(true, totalHealth, totalMaxHealth))
	end)
	BOSS_BAR:RefreshBossHealthBar()
end


--------------------------------------------------------------------------------
-- Bootstrap
--------------------------------------------------------------------------------

local hooked={}
function BUI.InstallValues()
    local function once(key,ready,fn)
        if hooked[key] or not ready then return end
        hooked[key]=true
        local ok,err=pcall(fn)
        if not ok and d then d("MyUI Mover values "..key..": "..tostring(err)) end
    end
    once("player",PLAYER_ATTRIBUTE_BARS and PLAYER_ATTRIBUTE_BARS.bars,HookAttributeBars)
    local frame=UNIT_FRAMES and UNIT_FRAMES:GetFrame("reticleover")
    once("target",frame and frame.healthBar and frame.healthBar.resourceNumbersLabel,HookTargetFrame)
    once("targetClass",frame and frame.frame and frame.rankIcon and frame.UpdateRank,HookTargetClassIcon)
    once("boss",BOSS_BAR and BOSS_BAR.healthText,HookBossBar)
end
BUI.InstallValues()

end)
