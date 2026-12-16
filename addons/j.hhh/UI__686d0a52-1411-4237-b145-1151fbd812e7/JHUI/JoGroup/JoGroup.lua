JHUI_JoGroup = JHUI_JoGroup or {}
local Jo = JHUI_JoGroup
local evm = GetEventManager()
local wim = GetWindowManager()
local anm = GetAnimationManager()
local sf = Jo.Scale()

Jo.name = "JHUI_JoGroup"
Jo.version = 1.36
Jo.varsVersion = 1
Jo.unit = {}
Jo.delayedRebuildCounter = 0
Jo.unlocked = false
Jo.previewCount = 12
local HEALTH = COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH
local function readHealth(tag)
    local current, maximum, effective = GetUnitPower(tag, HEALTH)
    local function valid(c,m) return tonumber(m) and m>0 and (tonumber(c) and c>0 or IsUnitDead(tag)) end
    if not valid(current,maximum) and UNIT_FRAMES and UNIT_FRAMES.GetFrame then
        local ok, native = pcall(UNIT_FRAMES.GetFrame, UNIT_FRAMES, tag)
        local bar = ok and native and native.healthBar
        if bar and valid(bar.currentValue,bar.maxValue) then return bar.currentValue,bar.maxValue,bar.maxValue end
    end
    if not valid(current,maximum) and GetUnitPowerInfo then
        for i=1,tonumber(COMBAT_MECHANIC_FLAGS_MAX_INDEX) or tonumber(NUM_POWER_POOLS) or 16 do
            local kind,c,m,e=GetUnitPowerInfo(tag,i)
            if kind==HEALTH and valid(c,m) then return c,m,e end
        end
    end
    return current,maximum,effective
end
local function readShield(tag)
    if not GetUnitAttributeVisualizerEffectInfo then return 0 end
    local ok,v,m=pcall(GetUnitAttributeVisualizerEffectInfo,tag,ATTRIBUTE_VISUAL_POWER_SHIELDING,STAT_MITIGATION,ATTRIBUTE_HEALTH,HEALTH)
    if ok then return tonumber(v) or 0,m end
    return 0
end
local function isGroupTag(tag)
    return type(tag)=="string" and Jo.frame[tag]~=nil
end
function Jo.ApplyNativeFrames()
    if ZO_UnitFramesGroups and Jo.savedVars then
        local hide=not Jo.savedVars.show.defaultFrames
        if ZO_UnitFramesGroups:IsHidden()~=hide then ZO_UnitFramesGroups:SetHidden(hide) end
    end
end



-------------------------------------------------------------------------------------------------
--  Update units  --
-------------------------------------------------------------------------------------------------
function Jo.UpdateUnits(event)
	

	for i = 1, Jo.capacity do
		local unitTag = "group"..i
		local unit = Jo.unit[unitTag]
		local frame = Jo.frame[unitTag]
		local compactMode = Jo.savedVars.compactMode

		if DoesUnitExist(unitTag) and IsUnitGrouped("player") then
			-- In case of index change
			if unit.index ~= GetGroupIndexByUnitTag(unitTag) or unit.accountName~=GetUnitDisplayName(unitTag) then
				unit.health,unit.maxHealth=nil,nil
				frame.bar:SetMinMax(0,1)
				frame.bar:SetValue(0)
				frame.shield:SetWidth(0)
				frame.shieldBar:SetHidden(true)
				frame.shieldGloss:SetHidden(true)
				Jo.GetShield(unitTag)

				unit.index = GetGroupIndexByUnitTag(unitTag) or i
			end

			-- Update unitslist
			unit.index = GetGroupIndexByUnitTag(unitTag) or i
			unit.accountName = GetUnitDisplayName(unitTag)
			unit.characterName = GetUnitName(unitTag)

			unit.class = GetUnitClassId(unitTag)
            unit.classIcon = ""
			unit.className = ""
			unit.level = (GetUnitChampionPoints(unitTag) or 0) > 0 and zo_iconTextFormat("esoui/art/champion/champion_icon_32.dds", Jo.champIconSize, Jo.champIconSize, GetUnitChampionPoints(unitTag)) or tostring(GetUnitLevel(unitTag) or "")
			unit.isLeader = IsUnitGroupLeader(unitTag)

			-- Name
			if compactMode then
				if not ZO_ShouldPreferUserId or ZO_ShouldPreferUserId() then
					unit.name = zo_strformat("<<1>>", unit.accountName)
				else
					unit.name = zo_strformat("<<1>>", unit.characterName)
				end
			else -- Normal size
				if not ZO_ShouldPreferUserId or ZO_ShouldPreferUserId() then
					unit.name = zo_strformat(SI_PLAYER_PRIMARY_AND_SECONDARY_NAME_FORMAT, unit.accountName, unit.characterName)
				else
					unit.name = zo_strformat("<<2>><<1>>", unit.accountName, unit.characterName)
				end
				if not Jo.savedVars.show.acctName then				
					unit.name = zo_strformat("<<1>>", unit.characterName)
				end					
			end
			frame.name:SetText(unit.name)

			-- Class
			if unit.class == 1 then
				unit.classIcon = zo_iconFormat("esoui/art/icons/class/class_dragonknight.dds", Jo.classIconSize, Jo.classIconSize)

			elseif unit.class == 2 then
				unit.classIcon = zo_iconFormat("esoui/art/icons/class/class_sorcerer.dds", Jo.classIconSize, Jo.classIconSize)

			elseif unit.class == 3 then
				unit.classIcon = zo_iconFormat("esoui/art/icons/class/class_nightblade.dds", Jo.classIconSize, Jo.classIconSize)
				
			elseif unit.class == 6 then
				unit.classIcon = zo_iconFormat("esoui/art/icons/class/class_templar.dds", Jo.classIconSize, Jo.classIconSize)
				
			elseif unit.class == 4 then
				unit.classIcon = zo_iconFormat("esoui/art/icons/class/class_warden.dds", Jo.classIconSize, Jo.classIconSize)
			
			elseif unit.class == 5 then
				unit.classIcon = zo_iconFormat("esoui/art/icons/class/class_necromancer.dds", Jo.classIconSize, Jo.classIconSize)
			
			elseif unit.class == 117 then
				unit.classIcon = zo_iconFormat("esoui/art/icons/class/class_arcanist.dds", Jo.classIconSize, Jo.classIconSize)
			end

			-- Update unit
			Jo.UpdateUnit(event, unitTag)

			-- Show populated frame
			frame:SetHidden(false)
		else
			-- Not in group
			frame:SetHidden(not Jo.unlocked or IsUnitGrouped("player") or i>Jo.previewCount)
			unit.index = 0
			unit.shield = 0
			unit.regen = 0
			unit.health = nil
			unit.maxHealth = nil
			evm:UnregisterForUpdate(Jo.name.."CheckRes"..unitTag)
            evm:UnregisterForUpdate(Jo.name.."Regen"..unitTag)

            if Jo.unlocked and not IsUnitGrouped("player") and i<=Jo.previewCount then
            local maximum = i==1 and 42000 or (i==2 and 26000 or 24000)
            local current = maximum - (i%4)*2000
            frame.bar:SetMinMax(0,maximum); frame.bar:SetValue(current)
            frame.name:SetText((Jo.savedVars.show.acctName and "@" or "")..(i==1 and "Tank" or i==2 and "Healer" or "Damage "..(i-2)))
            frame.class:SetText("");frame.dead:SetHidden(true);frame.statusBar:SetHidden(false);frame:SetAlpha(1)
            frame.shield:SetWidth(0);frame.food:SetWidth(0);frame.hidden:SetWidth(0)
            frame.shieldBar:SetHidden(true);frame.shieldGloss:SetHidden(true)
            local v=Jo.savedVars.show.fullNumberHealth and tostring(current) or tostring(zo_round(current/1000)).."k"
            local m=Jo.savedVars.show.fullNumberHealth and tostring(maximum) or tostring(zo_round(maximum/1000)).."k"
            frame.info:SetText(Jo.savedVars.show.healthValues and (v.." / "..m.." ("..zo_round(current/maximum*100).."%)") or "")
            -- Create previews
			if i==1 then
				if Jo.savedVars.colours.customColour then
					frame.bar:SetColor(unpack(Jo.savedVars.colours.customTankColour))
				else
					ZO_StatusBar_SetGradientColor(frame.bar, Jo.barColour[Jo.savedVars.colours.tankColour])
				end
			elseif i==2 then
				if Jo.savedVars.colours.customColour then
					frame.bar:SetColor(unpack(Jo.savedVars.colours.customHealerColour))
				else
					ZO_StatusBar_SetGradientColor(frame.bar, Jo.barColour[Jo.savedVars.colours.healerColour])
				end
			else
				if Jo.savedVars.colours.customColour then
					frame.bar:SetColor(unpack(Jo.savedVars.colours.customDpsColour))
				else
					ZO_StatusBar_SetGradientColor(frame.bar, Jo.barColour[Jo.savedVars.colours.dpsColour])
				end
			end
            end
		end
	end
    Jo.ReAnchor()
    Jo.ApplyNativeFrames()
end

-------------------------------------------------------------------------------------------------
--  Update unit  --
-------------------------------------------------------------------------------------------------
function Jo.UpdateUnit(event, unitTag)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]

	-- Leader
	if unit.isLeader then
		if IsGroupUsingVeteranDifficulty() and Jo.savedVars.show.diffIndicator then
			frame.name:SetText(zo_iconTextFormatNoSpace("esoui/art/lfg/gamepad/lfg_activityicon_veterandungeon.dds", Jo.leaderIconSize+(3*sf), Jo.leaderIconSize+(3*sf), unit.name))
		else
			frame.name:SetText(zo_iconTextFormatNoSpace("esoui/art/unitframes/gamepad/gp_group_leader.dds", Jo.leaderIconSize, Jo.leaderIconSize, unit.name))
		end
		frame.name:SetInheritAlpha(false)
	else
		frame.name:SetText(unit.name)
		frame.name:SetInheritAlpha(true)
	end

	-- Class & level
	if unit.level ~= 0 and not IsUnitDead(unitTag) then
		frame.class:SetText(unit.classIcon..unit.level)
	else
		frame.class:SetText(unit.classIcon)
	end

	-- Support range
	if not IsUnitInGroupSupportRange(unitTag) then
		frame:SetAlpha(Jo.savedVars.opacity.oorAlpha)
	else
		frame:SetAlpha(1)
	end

	-- Offline
	if not IsUnitOnline(unitTag) then
		if unit.offline == 0 then
			unit.offline = GetFrameTimeSeconds()
		end
		unit.shield = 0
		unit.regen = 0
		frame.info:SetText(GetString(SI_PLAYERSTATUS4))
		frame.statusBar:SetHidden(true)
		frame.hidden:SetWidth(0)
		frame.shield:SetWidth(0)
		frame.bar:SetHeight(Jo.innerBarHeight)
		frame.gloss:SetHeight(frame.bar:GetHeight())
		frame.bgColor:SetCenterColor(0, 0, 0, 0)
		return
	end
	unit.offline = 0

	-- Role APIs available on the gamepad client.
    local role = GetGroupMemberAssignedRole and GetGroupMemberAssignedRole(unitTag)
    if not role or role==0 then
        role = AreUnitsEqual(unitTag,"player") and GetSelectedLFGRole() or GetGroupMemberSelectedRole(unitTag)
    end
    unit.role = role or 1

	if unit.role == 2 then
		if Jo.savedVars.colours.customColour then
			frame.bar:SetColor(unpack(Jo.savedVars.colours.customTankColour))
		else
			ZO_StatusBar_SetGradientColor(frame.bar, Jo.barColour[Jo.savedVars.colours.tankColour])
		end
	elseif unit.role == 4 then
		if Jo.savedVars.colours.customColour then
			frame.bar:SetColor(unpack(Jo.savedVars.colours.customHealerColour))
		else
			ZO_StatusBar_SetGradientColor(frame.bar, Jo.barColour[Jo.savedVars.colours.healerColour])
		end
	else
		if Jo.savedVars.colours.customColour then
			frame.bar:SetColor(unpack(Jo.savedVars.colours.customDpsColour))
		else
			ZO_StatusBar_SetGradientColor(frame.bar, Jo.barColour[Jo.savedVars.colours.dpsColour])
		end
	end

	if event == EVENT_GROUP_MEMBER_ROLES_CHANGED or event == EVENT_UNIT_CREATED or event == EVENT_UNIT_DESTROYED then
		-- ordering is updated once after all roles are refreshed
	end

	-- Buffs
	Jo.UpdateBuffs(unitTag)

	-- Shield
	local shieldValue, shieldMax = readShield(unitTag)
	if shieldValue ~= nil then
		Jo.SetShield(event, unitTag, shieldValue, shieldMax)
	end

	-- Power
	local powerValue, powerMax, powerEffectiveMax = readHealth(unitTag)
	Jo.UpdatePower(event, unitTag, nil, nil, powerValue, powerMax, powerEffectiveMax)


end

-------------------------------------------------------------------------------------------------
--  Mark player  --
-------------------------------------------------------------------------------------------------
--[[
function Jo.MarkPlayer(unitTag, isMarked, markType)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]

	if isMarked then
		unit.mark = markType
	else
		unit.mark = 0
	end

	if unit.mark == 1 then
		frame.bgColor:SetEdgeColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_POWER_START, POWERTYPE_MAGICKA))
	else
		frame.bgColor:SetEdgeColor(0, 0, 0, 0)
	end
end
]]
-------------------------------------------------------------------------------------------------
--  Visuals  --
-------------------------------------------------------------------------------------------------
function Jo.VisualAdded(event, unitTag, unitAttributeVisual, statType, attributeType, powerType, value, maxValue)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end

	if unitAttributeVisual == ATTRIBUTE_VISUAL_POWER_SHIELDING then
		Jo.SetShield(event, unitTag, value, maxValue)
	end
	if unitAttributeVisual == ATTRIBUTE_VISUAL_INCREASED_REGEN_POWER then
		local was=Jo.unit[unitTag].regen or 0
        Jo.unit[unitTag].regen = value
        if was<=0 then Jo.SetRegen(event, unitTag, statType, 1) end
	end
end

function Jo.VisualUpdated(event, unitTag, unitAttributeVisual, statType, attributeType, powerType, oldValue, newValue, oldMaxValue, newMaxValue)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end

	if unitAttributeVisual == ATTRIBUTE_VISUAL_POWER_SHIELDING then
		Jo.SetShield(event, unitTag, newValue, newMaxValue)
	end
end

function Jo.VisualRemoved(event, unitTag, unitAttributeVisual, statType, attributeType, powerType, value, maxValue)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end

	if unitAttributeVisual == ATTRIBUTE_VISUAL_POWER_SHIELDING then
		Jo.SetShield(event, unitTag, 0)
	end
	if unitAttributeVisual == ATTRIBUTE_VISUAL_INCREASED_REGEN_POWER then
		Jo.unit[unitTag].regen = 0
	end
end

-- Regen
function Jo.SetRegen(event, unitTag, statType, walker)
	if not Jo.savedVars.show.regen or not IsUnitGrouped("player") then return end
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]

	if statType == STAT_HEALTH_REGEN_COMBAT then
		local regen = unit.regen or 0
		if regen > 0 then
			local forward = unit.regen > 0
			local bar = frame.bar
			local width = bar:GetWidth() --* 0.95
			local offsetX = width - Jo.arrowSize

			if walker > Jo.maxArrows then
				walker = 1
			end

			local arrow = frame.arrow[walker]
            if not arrow or not arrow.animation then return end
            arrow:ClearAnchors()

			arrow:SetDimensions(Jo.arrowSize, Jo.arrowSize)
			arrow:SetAnchor(RIGHT, bar, RIGHT, -offsetX, 1)
			arrow.animation:GetFirstAnimation():SetTranslateDeltas(offsetX - 3, 0)

			arrow:SetHidden(false)

			if forward then
				arrow:SetTextureCoords(1, 0, 0, 1)
				arrow.animation:PlayFromStart()
			else
				arrow:SetTextureCoords(0, 1, 0, 1)
				arrow.animation:PlayFromEnd()
			end
			evm:UnregisterForUpdate(Jo.name.."Regen"..unitTag)
            evm:RegisterForUpdate(Jo.name.."Regen"..unitTag,750,function()
                evm:UnregisterForUpdate(Jo.name.."Regen"..unitTag)
                Jo.SetRegen(event,unitTag,statType,walker+1)
            end)
		end
	end
end

-- Shield
function Jo.GetShield(unitTag)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]

	local value, maxValue = readShield(unitTag)
	if value ~= nil then
		Jo.SetShield(nil, unitTag, value, maxValue)
	end
end

function Jo.SetShield(event, unitTag, value, maxValue)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]
	local powerValue, powerMax, powerEffectiveMax = readHealth(unitTag)
    powerValue,powerMax=tonumber(powerValue) or 0,math.max(1,tonumber(powerMax) or 0)

	if event == EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED then
		frame.bar:SetMinMax(0, math.max(1,powerMax))
	end

	if value and value > 0 then
		frame.shield:SetWidth(Jo.indicatorSize)
		unit.shield = value
		local shield = value

		if event == EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED then
			local newMax = powerMax+shield
			local maxWidth = frame.bar:GetWidth()
			local offsetX = (powerValue*maxWidth)/newMax
			frame.shieldBar:ClearAnchors()
			frame.shieldBar:SetAnchor(TOPLEFT, frame.statusBar, TOPLEFT, (2*sf)+offsetX, (2*sf))
			frame.shieldBar:SetWidth(maxWidth-offsetX)
			frame.shieldBar:SetMinMax(0, (newMax-powerValue))
			frame.shieldBar:SetValue(shield)
		end
	else
		frame.shield:SetWidth(0)
		unit.shield = 0
	end

	Jo.UpdatePower(event, unitTag, nil, nil, powerValue, powerMax, powerEffectiveMax)
end

-------------------------------------------------------------------------------------------------
--  Power  --
-------------------------------------------------------------------------------------------------
function Jo.UpdatePower(event, unitTag, powerIndex, powerType, powerValue, powerMax, powerEffectiveMax)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]
	local shield = unit.shield or 0
    if powerType and powerType~=HEALTH then return end
    if not IsUnitOnline(unitTag) then return end
    powerValue,powerMax=tonumber(powerValue) or 0,tonumber(powerMax) or 0
    if powerMax<=0 or (powerValue<=0 and not IsUnitDead(unitTag)) then
        powerValue,powerMax=unit.health or 0,unit.maxHealth or 0
    end
    if not IsUnitDead(unitTag) and (powerMax<=0 or powerValue<=0) then
        frame.info:SetText(Jo.savedVars.show.healthValues and "—" or "")
        return
    end
    powerMax=math.max(1,powerMax)
    powerEffectiveMax=tonumber(powerEffectiveMax) or powerMax
    if powerEffectiveMax<=0 then powerEffectiveMax=powerMax end
    powerValue=zo_clamp(powerValue,0,powerMax)
    unit.health,unit.maxHealth=powerValue,powerMax

	if IsUnitDead(unitTag) then return Jo.UpdateDeath(nil, unitTag, true) end

	frame.dead:SetHidden(true)
	frame.statusBar:SetHidden(false)

	if powerValue and powerValue > 0 then
		local health = zo_round(powerValue/1000).."k"
		if Jo.savedVars.show.fullNumberHealth then
		    if powerValue > 999 then
				health = (powerValue - powerValue % 1000) / 1000 .. "," .. string.format("%03d",powerValue%1000)
			else
				health = powerValue
			end
		end
		local tipHealth = powerValue
		local maxHealth = zo_round(powerEffectiveMax/1000).."k"		
		if Jo.savedVars.show.fullNumberHealth then
			maxHealth = (powerEffectiveMax - powerEffectiveMax % 1000) / 1000 .. "," .. string.format("%03d",powerEffectiveMax%1000)
		end
		local tipMax = powerEffectiveMax
		local percentage = " ("..zo_round((powerValue/powerEffectiveMax)*100).."%)"
		local values = health.." / "..maxHealth
		local tipValues = tipHealth.." / "..tipMax
		if shield > 0 then
			values = values.." ["..zo_round(shield/1000).."k]"
			tipValues = tipValues.." ["..shield.."]"
		end
		values = values..percentage
		tipValues = tipValues..percentage

		if Jo.savedVars.show.healthValues then
			frame.info:SetText(values)
		else
			frame.info:SetText("")
		end
		unit.healthTip = tipValues
	else
		frame.info:SetText("")
		unit.healthTip = ""
	end

	if shield > 0 then
		local newMax = powerMax+shield
		local maxWidth = frame.bar:GetWidth()
		local offsetX = (powerValue*maxWidth)/newMax

		frame.shieldBar:SetDimensions((maxWidth-offsetX), frame.bar:GetHeight())
		frame.shieldGloss:SetDimensions(frame.shieldBar:GetDimensions())
		frame.shieldBar:SetHidden(false)
		frame.shieldGloss:SetHidden(false)
		ZO_StatusBar_SmoothTransition(frame.bar, powerValue, newMax)
		ZO_StatusBar_SmoothTransition(frame.shieldBar, shield, (newMax-powerValue))
	else
		frame.shield:SetWidth(0)
		frame.shieldBar:SetHidden(true)
		frame.shieldGloss:SetHidden(true)
		ZO_StatusBar_SmoothTransition(frame.bar, powerValue, powerMax)
	end
end

-------------------------------------------------------------------------------------------------
--  Stealth  --
-------------------------------------------------------------------------------------------------
function Jo.UpdateStealth(event, unitTag, stealthState)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]

	if stealthState == DISGUISE_STATE_NONE or stealthState == STEALTH_STATE_NONE then
		frame.hidden:SetWidth(0)
	else
		frame.hidden:SetWidth(Jo.indicatorSize)
	end
end

-------------------------------------------------------------------------------------------------
--  Support range  --
-------------------------------------------------------------------------------------------------
function Jo.UpdateSupportRange(event, unitTag, status)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]

	if not status then
		frame:SetAlpha(Jo.savedVars.opacity.oorAlpha)
	else
		frame:SetAlpha(1)
	end
end

-------------------------------------------------------------------------------------------------
--  Death  --
-------------------------------------------------------------------------------------------------
function Jo.UpdateDeath(event, unitTag, isDead)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]

	if isDead then
		unit.shield = 0
		unit.regen = 0
		frame.class:SetText(unit.classIcon)
		frame.shield:SetWidth(0)
		frame.hidden:SetWidth(0)
		frame.dead:SetHidden(false)
		frame.statusBar:SetHidden(true)
		frame.info:SetText("")
		frame.bar:SetHeight(Jo.innerBarHeight)
		frame.gloss:SetHeight(frame.bar:GetHeight())
		--frame.bgColor:SetCenterColor(0, 0, 0, 0)
	else
		frame.class:SetText(unit.classIcon..unit.level)
		frame.dead:SetHidden(true)
		frame.statusBar:SetHidden(false)
	end
	Jo.CheckRes(unitTag)
end

-- Resurrection
function Jo.CheckRes(unitTag)
  evm:UnregisterForUpdate(Jo.name.."CheckRes"..unitTag)

  if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]

	if IsUnitDead(unitTag) then
		if IsUnitBeingResurrected and IsUnitBeingResurrected(unitTag) then
			frame.class:SetText(unit.classIcon..unit.level)
			frame.dead:SetHidden(true)
			frame.statusBar:SetHidden(true)
			frame.info:SetText(GetString(SI_JOGROUP_BEINGRESSED))

		elseif DoesUnitHaveResurrectPending and DoesUnitHaveResurrectPending(unitTag) then
			frame.class:SetText(unit.classIcon..unit.level)
			frame.dead:SetHidden(true)
			frame.statusBar:SetHidden(true)
			frame.info:SetText(GetString(SI_JOGROUP_RESPENDING))
		else
			frame.class:SetText(unit.classIcon)
			frame.dead:SetHidden(false)
			frame.statusBar:SetHidden(true)
			frame.info:SetText("")
		end
		evm:RegisterForUpdate(Jo.name.."CheckRes"..unitTag, 500, function() Jo.CheckRes(unitTag) end)

	elseif IsUnitReincarnating and IsUnitReincarnating(unitTag) then
		frame.class:SetText(unit.classIcon..unit.level)
		frame.dead:SetHidden(true)
		frame.statusBar:SetHidden(true)
		frame.info:SetText(GetString(SI_JOGROUP_REINCARNATING))

		evm:RegisterForUpdate(Jo.name.."CheckRes"..unitTag, 500, function() Jo.CheckRes(unitTag) end)
	else
		frame.class:SetText(unit.classIcon..unit.level)
		frame.dead:SetHidden(true)
		frame.statusBar:SetHidden(false)

		local powerValue, powerMax, powerEffectiveMax = readHealth(unitTag)
		Jo.UpdatePower(nil, unitTag, nil, nil, powerValue, powerMax, powerEffectiveMax)
	end
end

-------------------------------------------------------------------------------------------------
--  Buffs  --
-------------------------------------------------------------------------------------------------
function Jo.UpdateBuffs(unitTag)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if not isGroupTag(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]
	local numBuffs = GetNumBuffs(unitTag)

	unit.buffName = ""
	unit.buffEndTime = 0
    frame.food:SetWidth(0)

	frame.bgColor:SetCenterColor(0, 0, 0, 0)

	if numBuffs > 0 then
		for i = 1, numBuffs do
			local buffName, startTime, endTime, _, stackCount, iconFile, buffType, effectType, abilityType, statusEffectType, abilityId = GetUnitBuffInfo(unitTag, i)

			-- Food
			if Jo.isFoodBuff[abilityId] then
				unit.buffName = zo_strformat(SI_ABILITY_TOOLTIP_NAME, buffName)
				unit.buffEndTime = endTime
				if Jo.savedVars.show.foodBuffs then frame.food:SetWidth(Jo.indicatorSize) end
			end

			-- War Horn
			if Jo.savedVars.show.warHorn then
				if Jo.isHorny[abilityId] then
					frame.bgColor:SetCenterColor(unpack(Jo.savedVars.colours.warHorn))
					frame.bgColor:SetAlpha(0.5)
				end
			end			
			
			if Jo.savedVars.show.crShade then
				if Jo.hasCRShade[abilityId] then
					frame.bgColor:SetCenterColor(unpack(Jo.savedVars.colours.crShade))
					frame.bgColor:SetAlpha(0.5)
				end
			end
		end
	end

	if unit.buffEndTime < GetFrameTimeSeconds() then
		unit.buffName = ""
		unit.buffEndTime = 0
		frame.food:SetWidth(0)
	end
end

-------------------------------------------------------------------------------------------------
--  Create  --
-------------------------------------------------------------------------------------------------
function Jo.CreateUnits()
	for i = 1, Jo.capacity do
		Jo.unit["group"..i] = {
			index = 0,
			accountName = "",
			characterName = "",
			name = "",
			offline = 0,
			level = "",
			isLeader = false,
			role = nil,
			class = 6,
			classIcon = "",
			className = "",
			healthTip = "",
			shield = 0,
			hidden = false,
			buffName = "",
			buffEndTime = 0,
			regen = 0,
			mark = 0,
		}
	end

	Jo.CustomizeUnits()

	Jo.fragment = ZO_SimpleSceneFragment:New(Jo.container)
	for _,scene in pairs({HUD_SCENE,HUD_UI_SCENE,SIEGE_BAR_SCENE,SIEGE_BAR_UI_SCENE}) do scene:AddFragment(Jo.fragment) end
    Jo.RegisterEvents()
end

-------------------------------------------------------------------------------------------------
--  Customize  --
-------------------------------------------------------------------------------------------------
function Jo.CustomizeUnits()
	Jo.ApplyNativeFrames()

	sf = Jo.Scale()

	local unitsPerColumn = Jo.savedVars.ordening.unitsPerColumn
	local padding = Jo.savedVars.ordening.padding
	local frameWidth = Jo.savedVars.frameWidth
	local s = "|"
	local fontFam = "$("..Jo.savedVars.text.fontFam..")"
	local fontSize = Jo.savedVars.text.fontSize*sf
	local fontThin = "soft-shadow-thin"
	local fontThick = "soft-shadow-thick"
	local compactMode = Jo.savedVars.compactMode
	local bgAlpha = Jo.savedVars.opacity.bgAlpha
	local glossAlpha = Jo.savedVars.opacity.glossAlpha

	for i = 1, Jo.capacity do
		local unitTag = "group"..i
		local frame = Jo.frame[unitTag]

		frame.name:SetFont(fontFam..s..fontSize..s..fontThin)
		frame.class:SetFont(fontFam..s..(fontSize-sf)..s..fontThin)
		frame.info:SetFont(fontFam..s..(fontSize-sf)..s..fontThick)

		Jo.indicatorSize = fontSize+(2*sf)
		Jo.leaderIconSize = fontSize+(2*sf)
		Jo.classIconSize = fontSize+(4*sf)
		Jo.champIconSize = fontSize-(1*sf)
		Jo.arrowSize = fontSize+(3*sf)

		if compactMode then
			Jo.statusBarHeight = fontSize+(12*sf)
			Jo.deadIconSize = (3*sf) + Jo.statusBarHeight + (8*sf)
			Jo.frameHeight = (3*sf) + Jo.statusBarHeight + fontSize + (6*sf)

			frame.class:SetHidden(true)
			frame.class:ClearAnchors()
			frame.class:SetAnchor(TOPLEFT, frame.statusBar, TOPLEFT, -(2*sf), -(4*sf))
		else
			-- Normal size
			Jo.statusBarHeight = fontSize+(8*sf)
			Jo.deadIconSize = (3*sf) + Jo.statusBarHeight + fontSize-(2*sf) + (6*sf)
			Jo.frameHeight = (3*sf) + Jo.statusBarHeight + 2*fontSize + (6*sf)

			frame.class:SetHidden(false)
			frame.class:ClearAnchors()
			frame.class:SetAnchor(BOTTOMLEFT, frame.statusBar, TOPLEFT, -(2*sf), -(4*sf))
		end
		Jo.innerBarHeight = Jo.statusBarHeight-(4*sf)

		frame.name:SetDimensions(frameWidth-(6*sf), fontSize)
		frame.class:SetDimensions(frame.name:GetDimensions())
		frame.shield:SetHeight(Jo.indicatorSize)
		frame.hidden:SetHeight(Jo.indicatorSize)
		frame.food:SetHeight(Jo.indicatorSize)
		frame.dead:SetDimensions(Jo.deadIconSize, Jo.deadIconSize)

		frame.statusBar:SetDimensions(frameWidth-(4*sf), Jo.statusBarHeight)
		frame.bar:SetDimensions(frame.statusBar:GetWidth()-(4*sf), Jo.innerBarHeight)
		frame.gloss:SetDimensions(frame.bar:GetDimensions())
		frame.shieldBar:SetDimensions(frame.bar:GetDimensions())
		frame.shieldGloss:SetDimensions(frame.shieldBar:GetDimensions())
		frame.shieldBar:SetColor(unpack(Jo.savedVars.colours.shield))


		frame.bg:SetAlpha(bgAlpha)
		frame.barBg:SetEdgeTexture(nil, 1, 1, (2*sf))
		frame.gloss:SetAlpha(glossAlpha)
		frame.shieldGloss:SetAlpha(glossAlpha)

		frame:SetDimensions(frameWidth, Jo.frameHeight)
		frame.bg:SetDimensions(frame:GetWidth()+(5*sf), frame:GetHeight()+(20*sf))

		if not IsUnitGrouped("player") then
			if Jo.savedVars.show.healthValues then
				frame.info:SetText("18k / 18k (100%)")
			else
				frame.info:SetText("")
			end
		end
	end

	local maxWidth = (frameWidth * (Jo.capacity/unitsPerColumn)) + ((padding*sf) * (unitsPerColumn-1))
	local maxHeight = (Jo.frameHeight * unitsPerColumn) + ((padding*sf) * (unitsPerColumn-1))
	Jo.container:SetDimensions(maxWidth, maxHeight)

	Jo.UpdateUnits()
	Jo.ReAnchor()
end

-------------------------------------------------------------------------------------------------
--  Anchors  --
-------------------------------------------------------------------------------------------------
local ordered={}
function Jo.ReAnchor()
    for i=#ordered,1,-1 do ordered[i]=nil end
    local grouped=IsUnitGrouped("player")
    if grouped then
        for i=1,GetGroupSize() do
            local tag=GetGroupUnitTagByIndex(i)
            if tag and Jo.frame[tag] and DoesUnitExist(tag) then ordered[#ordered+1]=tag end
        end
        if Jo.savedVars.ordening.sort=="role" then
            local ranks={[2]=1,[4]=2,[1]=3}
            table.sort(ordered,function(a,b)
                local x,y=Jo.unit[a],Jo.unit[b]
                local r1,r2=ranks[x.role] or 3,ranks[y.role] or 3
                if r1==r2 then return x.index<y.index end
                return r1<r2
            end)
        end
    elseif Jo.unlocked then
        for i=1,math.min(Jo.capacity,Jo.previewCount) do ordered[i]="group"..i end
    end
    local settings=Jo.savedVars.ordening
    local n=math.max(1,settings.unitsPerColumn)
    local pad=settings.padding*sf
    local cols=math.max(1,math.ceil(#ordered/n))
    local rows=math.max(1,math.min(n,#ordered))
    Jo.container:SetDimensions(cols*Jo.savedVars.frameWidth+(cols-1)*pad,rows*Jo.frameHeight+(rows-1)*pad)
    local left=settings.directionX=="right"
    local down=settings.directionY=="down"
    local anchor=left and (down and TOPLEFT or BOTTOMLEFT) or (down and TOPRIGHT or BOTTOMRIGHT)
    for i,tag in ipairs(ordered) do
        local frame=Jo.frame[tag]
        frame:ClearAnchors()
        local x=math.floor((i-1)/n)*(Jo.savedVars.frameWidth+pad)
        local y=((i-1)%n)*(Jo.frameHeight+pad)
        frame:SetAnchor(anchor,Jo.container,anchor,left and x or -x,down and y or -y)
    end
end

-------------------------------------------------------------------------------------------------
--  Unlock  --
-------------------------------------------------------------------------------------------------
function Jo.Unlock(unlock)
    Jo.unlocked=unlock
    Jo.UpdateUnits()
    Jo.container.backdrop:SetHidden(not unlock)
end

function Jo.SaveLoc()
	Jo.savedVars.position.offsetX = zo_round(Jo.container:GetLeft())
	Jo.savedVars.position.offsetY = zo_round(Jo.container:GetTop())

	Jo.container:ClearAnchors()
	Jo.container:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, Jo.savedVars.position.offsetX, Jo.savedVars.position.offsetY)
end

-------------------------------------------------------------------------------------------------
--  Initialize  --
-------------------------------------------------------------------------------------------------
function Jo.Initialize()
    Jo.savedVars=ZO_SavedVars:NewAccountWide("JHUIJoGroupVars",Jo.varsVersion,nil,Jo.defaults)
    Jo.CreateControls()
    Jo.container:ClearAnchors()
    Jo.container:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,Jo.savedVars.position.offsetX,Jo.savedVars.position.offsetY)
    Jo.CreateUnits()
    Jo.CreateSettingsWindow()
end
MyUIMover.Register(Jo.Initialize)

-------------------------------------------------------------------------------------------------
--  Refresh  --
-------------------------------------------------------------------------------------------------
function Jo.DelayedRefreshData(event)
	Jo.delayedRebuildCounter = Jo.delayedRebuildCounter - 1
	if Jo.delayedRebuildCounter == 0 then
		Jo.UpdateUnits(event)
	end
end

function Jo.RegisterDelayedRefresh(event)
	Jo.delayedRebuildCounter = Jo.delayedRebuildCounter + 1
	zo_callLater(function() Jo.DelayedRefreshData(event) end, 50)
end

function Jo.Refresh(event)
	if IsUnitGrouped("player") then Jo.UpdateUnits(event) end
end

-------------------------------------------------------------------------------------------------
--  Register Events --
-------------------------------------------------------------------------------------------------


function Jo.RegisterEvents()
	if EVENT_UNIT_CREATED then evm:RegisterForEvent(Jo.name, EVENT_UNIT_CREATED, Jo.RegisterDelayedRefresh) end
	if EVENT_UNIT_DESTROYED then evm:RegisterForEvent(Jo.name, EVENT_UNIT_DESTROYED, Jo.RegisterDelayedRefresh) end
	if EVENT_LEVEL_UPDATE then evm:RegisterForEvent(Jo.name, EVENT_LEVEL_UPDATE, Jo.UpdateUnits) end
	if EVENT_CHAMPION_POINT_UPDATE then evm:RegisterForEvent(Jo.name, EVENT_CHAMPION_POINT_UPDATE, Jo.UpdateUnits) end
	if EVENT_ZONE_UPDATE then evm:RegisterForEvent(Jo.name, EVENT_ZONE_UPDATE, Jo.UpdateUnits) end
	if EVENT_GROUP_MEMBER_ROLES_CHANGED then evm:RegisterForEvent(Jo.name, EVENT_GROUP_MEMBER_ROLES_CHANGED, Jo.RegisterDelayedRefresh) end
    if EVENT_GROUP_MEMBER_ROLE_CHANGED and EVENT_GROUP_MEMBER_ROLE_CHANGED~=EVENT_GROUP_MEMBER_ROLES_CHANGED then evm:RegisterForEvent(Jo.name, EVENT_GROUP_MEMBER_ROLE_CHANGED, Jo.RegisterDelayedRefresh) end
	if EVENT_GROUP_MEMBER_CONNECTED_STATUS then evm:RegisterForEvent(Jo.name, EVENT_GROUP_MEMBER_CONNECTED_STATUS, Jo.UpdateUnits) end
	if EVENT_LEADER_UPDATE then evm:RegisterForEvent(Jo.name, EVENT_LEADER_UPDATE, Jo.LeaderUpdated) end
	if EVENT_GROUP_UPDATE then evm:RegisterForEvent(Jo.name, EVENT_GROUP_UPDATE, Jo.RegisterDelayedRefresh) end
	if EVENT_PLAYER_ACTIVATED then evm:RegisterForEvent(Jo.name, EVENT_PLAYER_ACTIVATED, Jo.RegisterDelayedRefresh) end
	if EVENT_GROUP_MEMBER_ACCOUNT_NAME_UPDATED then evm:RegisterForEvent(Jo.name, EVENT_GROUP_MEMBER_ACCOUNT_NAME_UPDATED, Jo.UpdateUnits) end
	if EVENT_DIFFICULTY_LEVEL_CHANGED then evm:RegisterForEvent(Jo.name, EVENT_DIFFICULTY_LEVEL_CHANGED, Jo.UpdateUnits) end
	if EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED then evm:RegisterForEvent(Jo.name, EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED, Jo.UpdateUnits) end

	if EVENT_POWER_UPDATE then evm:RegisterForEvent(Jo.name, EVENT_POWER_UPDATE, Jo.UpdatePower) end
	if EVENT_GROUP_SUPPORT_RANGE_UPDATE then evm:RegisterForEvent(Jo.name, EVENT_GROUP_SUPPORT_RANGE_UPDATE, Jo.UpdateSupportRange) end
	if EVENT_UNIT_DEATH_STATE_CHANGED then evm:RegisterForEvent(Jo.name, EVENT_UNIT_DEATH_STATE_CHANGED, Jo.UpdateDeath) end
	if EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED then evm:RegisterForEvent(Jo.name, EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, Jo.VisualAdded) end
	if EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED then evm:RegisterForEvent(Jo.name, EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, Jo.VisualUpdated) end
	if EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED then evm:RegisterForEvent(Jo.name, EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, Jo.VisualRemoved) end
	if EVENT_STEALTH_STATE_CHANGED then evm:RegisterForEvent(Jo.name, EVENT_STEALTH_STATE_CHANGED, Jo.UpdateStealth) end
	if EVENT_DISGUISE_STATE_CHANGED then evm:RegisterForEvent(Jo.name, EVENT_DISGUISE_STATE_CHANGED, Jo.UpdateStealth) end

	if EVENT_GROUP_INVITE_RECEIVED then evm:RegisterForEvent(Jo.name, EVENT_GROUP_INVITE_RECEIVED, Jo.NotifyInvited) end
	if EVENT_GROUP_MEMBER_JOINED then evm:RegisterForEvent(Jo.name, EVENT_GROUP_MEMBER_JOINED, Jo.NotifyUnitJoined) end
	if EVENT_GROUP_MEMBER_LEFT then evm:RegisterForEvent(Jo.name, EVENT_GROUP_MEMBER_LEFT, Jo.NotifyUnitLeft) end

	if EVENT_UNIT_CREATED then evm:AddFilterForEvent(Jo.name, EVENT_UNIT_CREATED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group") end
	if EVENT_UNIT_DESTROYED then evm:AddFilterForEvent(Jo.name, EVENT_UNIT_DESTROYED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group") end
	if EVENT_LEVEL_UPDATE then evm:AddFilterForEvent(Jo.name, EVENT_LEVEL_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "group") end
	if EVENT_CHAMPION_POINT_UPDATE then evm:AddFilterForEvent(Jo.name, EVENT_CHAMPION_POINT_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "group") end
	if EVENT_ZONE_UPDATE then evm:AddFilterForEvent(Jo.name, EVENT_ZONE_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "group") end

	if EVENT_POWER_UPDATE then evm:AddFilterForEvent(Jo.name, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG_PREFIX, "group", REGISTER_FILTER_POWER_TYPE, HEALTH) end
	if EVENT_UNIT_DEATH_STATE_CHANGED then evm:AddFilterForEvent(Jo.name, EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group") end
	if EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED then evm:AddFilterForEvent(Jo.name, EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group") end
	if EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED then evm:AddFilterForEvent(Jo.name, EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group") end
	if EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED then evm:AddFilterForEvent(Jo.name, EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group") end
	if EVENT_STEALTH_STATE_CHANGED then evm:AddFilterForEvent(Jo.name, EVENT_STEALTH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group") end
	if EVENT_DISGUISE_STATE_CHANGED then evm:AddFilterForEvent(Jo.name, EVENT_DISGUISE_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group") end

	
    evm:RegisterForUpdate(Jo.name, 4000, Jo.Refresh) -- (1000 == 1sec)

	if EVENT_INTERFACE_SETTING_CHANGED then evm:RegisterForEvent(Jo.name, EVENT_INTERFACE_SETTING_CHANGED, Jo.CustomizeUnits) end
end
