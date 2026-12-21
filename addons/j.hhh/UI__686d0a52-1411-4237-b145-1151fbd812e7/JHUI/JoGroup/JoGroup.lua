JHUI_JoGroup = JHUI_JoGroup or {}
local Jo = JHUI_JoGroup
local evm = GetEventManager()
local sf = Jo.Scale()

Jo.name = "JHUI_JoGroup"
Jo.version = 1.36
Jo.varsVersion = 1
Jo.unit = {}
Jo.delayedRebuildCounter = 0
Jo.unlocked = false
Jo.previewCount = 12
local HEALTH = COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH
-- Original JoGroup class artwork; no custom textures or extra controls.
local classIcons = {
    [1] = "esoui/art/icons/class/class_dragonknight.dds",
    [2] = "esoui/art/icons/class/class_sorcerer.dds",
    [3] = "esoui/art/icons/class/class_nightblade.dds",
    [4] = "esoui/art/icons/class/class_warden.dds",
    [5] = "esoui/art/icons/class/class_necromancer.dds",
    [6] = "esoui/art/icons/class/class_templar.dds",
    [117] = "esoui/art/icons/class/class_arcanist.dds",
}
local previewClasses = {1, 6, 117, 3, 4, 5, 2}
local function FormatClassName(classId, name)
    local icon = classIcons[classId]
    if not icon then return name end
    local size = Jo.classIconSize or math.max(1, zo_round(Jo.savedVars.text.fontSize * sf))
    return zo_iconFormat(icon, size, size) .. " " .. name
end

-- Seed the new independent setting with the old displayed height once.
-- A height of zero in defaults is a migration sentinel, not a selectable value.
function Jo.GetBarHeight()
    local height = tonumber(Jo.savedVars.barHeight)
    if not height or height <= 0 then height = Jo.savedVars.text.fontSize + 8 end
    height = math.max(12, math.min(48, zo_round(height)))
    Jo.savedVars.barHeight = height
    return height
end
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
-- Same visualizer tuple and exact number format as AlternativeAttributes.lua.
local function readMitigation(tag, visual)
    if not visual or type(GetUnitAttributeVisualizerEffectInfo) ~= "function" then return nil end
    local ok, value = pcall(GetUnitAttributeVisualizerEffectInfo, tag, visual, STAT_MITIGATION, ATTRIBUTE_HEALTH, HEALTH)
    if not ok then return nil end
    return math.abs(tonumber(value) or 0)
end

local function refreshMitigation(tag, unit)
    local shield = readMitigation(tag, ATTRIBUTE_VISUAL_POWER_SHIELDING)
    local trauma = readMitigation(tag, ATTRIBUTE_VISUAL_TRAUMA)
    if shield ~= nil then unit.shield = shield end
    if trauma ~= nil then unit.trauma = trauma end
end

local function formatHealth(current, maximum, shield, trauma)
    local fraction = math.max(0, math.min(1, current / math.max(1, maximum)))
    local text = string.format("%.0f", current)
    -- Healing absorption wins visually and in the label; keep both effect values.
    if trauma and trauma > 0 then text = text .. string.format(" - %.0f", trauma)
    elseif shield and shield > 0 then text = text .. string.format(" + %.0f", shield) end
    return text .. string.format(" (%d%%)", math.floor(100 * fraction))
end

-- Shield: original JoGroup remaining-width logic and expanded capacity.
-- Trauma: Alternative Groupframes 1.0.45 reversed overlay, independent of HP.
-- Its old console default was 270 wide, HP inset 1 and trauma inset 50.
-- Keep that visual proportion at JoGroup's independently adjustable widths.
function Jo.PositionMitigation(frame)
    local bar, effect = frame.bar, frame.mitigation
    if not frame.jhEffectMode then if not effect:IsHidden() then effect:SetHidden(true) end;return end
    local width=bar:GetWidth()
    local offset
    if frame.jhEffectMode=="trauma" then
        offset=width*(49/268)
    else
        local lo,hi=bar:GetMinMax()
        local fraction=hi>lo and math.max(0, math.min(1,(bar:GetValue()-lo)/(hi-lo))) or 0
        offset=width*fraction
    end
    local remaining=width-offset
    local height=bar:GetHeight()
    if frame.jhEffectOffset~=offset or frame.jhEffectWidth~=width or frame.jhEffectHeight~=height then
        effect:ClearAnchors()
        effect:SetAnchor(TOPLEFT,bar,TOPLEFT,offset,0)
        effect:SetDimensions(math.max(.01,remaining),height)
        frame.jhEffectOffset,frame.jhEffectWidth,frame.jhEffectHeight=offset,width,height
    end
    if effect:IsHidden()~=(remaining<=0) then effect:SetHidden(remaining<=0) end
end

local function clearMitigation(frame)
    frame.jhEffectMode=nil
    frame.jhEffectAmount=nil
    frame.jhEffectMax=nil
    frame.jhHealthTarget=nil
    frame.jhHealthCapacity=nil
    frame.mitigation:SetHidden(true)
end

local function renderPower(frame,current,maximum,shield,trauma,force)
    current=math.max(0,math.min(current,maximum))
    local mode,amount
    if trauma and trauma>0 then
        mode,amount="trauma",math.min(trauma,maximum)
    elseif shield and shield>0 then
        mode,amount="shield",shield
    end
    local capacity=maximum+(mode=="shield" and amount or 0)
    local available=mode=="trauma" and maximum or math.max(0,capacity-current)
    local previous=frame.jhEffectMode
    if not amount or amount<=0 then mode=nil end
    frame.jhEffectMode=mode
    if mode~=previous then
        ZO_StatusBar_SmoothTransition(frame.mitigation,0,1,true)
        frame.jhEffectAmount=nil
        -- Reuse the same statusbar, with the original ALTGF reverse direction
        -- and a draw level above HP/gloss but below the existing black border.
        frame.mitigation:SetBarAlignment(mode=="trauma" and (BAR_ALIGNMENT_REVERSE or 1) or (BAR_ALIGNMENT_NORMAL or 0))
        frame.mitigation:SetDrawLevel(mode=="trauma" and 4 or 2)
    end
    if mode and (force or mode~=previous) then
        frame.mitigation:SetColor(unpack(Jo.savedVars.colours[mode]))
    elseif not mode then frame.mitigation:SetHidden(true) end
    if force or frame.jhHealthTarget~=current or frame.jhHealthCapacity~=capacity then
        ZO_StatusBar_SmoothTransition(frame.bar,current,capacity,force)
        frame.jhHealthTarget,frame.jhHealthCapacity=current,capacity
    end
    if mode and (force or frame.jhEffectAmount~=amount or frame.jhEffectMax~=available) then
        ZO_StatusBar_SmoothTransition(frame.mitigation,amount,math.max(1,available),force)
        frame.jhEffectAmount,frame.jhEffectMax=amount,available
    end
    Jo.PositionMitigation(frame)
end

-- Keep complete numbers on narrow raid frames without truncating them.
-- Scale only the value label when the full text actually exceeds the bar.
local function setInfo(frame, text, force)
    local label = frame.info
    if not force and frame.jhInfoText == text then return end
    frame.jhInfoText = text
    label:SetScale(1)
    label:SetText(text)
    if label.GetTextWidth then
        local width = label:GetTextWidth()
        local available = frame.bar:GetWidth()
        if type(width) == "number" and type(available) == "number" and width > available and available > 0 then
            label:SetScale(available / width)
        end
    end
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
    local grouped = IsUnitGrouped("player")
	for i = 1, Jo.capacity do
		local unitTag = "group"..i
		local unit = Jo.unit[unitTag]
		local frame = Jo.frame[unitTag]

		if grouped and DoesUnitExist(unitTag) then
			-- In case of index change
			local index = GetGroupIndexByUnitTag(unitTag) or i
            local accountName = GetUnitDisplayName(unitTag)
            if unit.index ~= index or unit.accountName ~= accountName then
				unit.health,unit.maxHealth=nil,nil
                clearMitigation(frame)
				frame.bar:SetMinMax(0,1)
				frame.bar:SetValue(0)
				unit.shield, unit.trauma = 0, 0
                unit.regen = 0
                evm:UnregisterForUpdate(Jo.name.."CheckRes"..unitTag)
                evm:UnregisterForUpdate(Jo.name.."Regen"..unitTag)
                frame.jhInfoText = nil

			end

			-- Update unitslist
			unit.index = index
			unit.accountName = accountName
			unit.isLeader = IsUnitGroupLeader(unitTag)
			-- Class icon inline, but the account name is still the only name shown.
			local classId = GetUnitClassId and GetUnitClassId(unitTag)
			unit.name = FormatClassName(classId, zo_strformat("<<1>>", unit.accountName))

			-- Update unit
			Jo.UpdateUnit(event, unitTag)

			-- Show populated frame
			frame:SetHidden(false)
		else
			-- Not in group
			frame:SetHidden(not Jo.unlocked or grouped or i>Jo.previewCount)
			unit.index = 0
            clearMitigation(frame)
			unit.shield, unit.trauma = 0, 0
			unit.regen = 0
			unit.health = nil
			unit.maxHealth = nil
			evm:UnregisterForUpdate(Jo.name.."CheckRes"..unitTag)
            evm:UnregisterForUpdate(Jo.name.."Regen"..unitTag)

            if Jo.unlocked and not grouped and i<=Jo.previewCount then
            local maximum = i==1 and 42000 or (i==2 and 26000 or 24000)
            local current = maximum - (i%4)*2000
            frame.name:SetText(FormatClassName(previewClasses[(i-1)%#previewClasses+1], "@"..(i==1 and "Tank" or i==2 and "Healer" or "Damage "..(i-2))))
            frame.dead:SetHidden(true);frame.statusBar:SetHidden(false);frame:SetAlpha(1)
            frame.food:SetWidth(0);frame.hidden:SetWidth(0)
            -- Sample actual fills and exact effect values in the solo HUD editor.
            local shield = i==1 and 5200 or i==3 and 3200 or 0
            local trauma = i==2 and 1800 or i==3 and 1200 or 0
            renderPower(frame,current,maximum,shield,trauma,true)
            setInfo(frame, Jo.savedVars.show.healthValues and formatHealth(current, maximum, shield, trauma) or "")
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

	-- Support range
	if not IsUnitInGroupSupportRange(unitTag) then
		frame:SetAlpha(Jo.savedVars.opacity.oorAlpha)
	else
		frame:SetAlpha(1)
	end

	-- Offline
	if not IsUnitOnline(unitTag) then
        clearMitigation(frame)
		unit.shield, unit.trauma = 0, 0
		unit.regen = 0
        evm:UnregisterForUpdate(Jo.name.."CheckRes"..unitTag)
        evm:UnregisterForUpdate(Jo.name.."Regen"..unitTag)
        frame.dead:SetHidden(true)
        frame.food:SetWidth(0)
		setInfo(frame, GetString(SI_PLAYERSTATUS4))
		frame.statusBar:SetHidden(true)
		frame.hidden:SetWidth(0)
		unit.health, unit.maxHealth = nil, nil
		frame.bar:SetHeight(Jo.innerBarHeight)
		frame.gloss:SetHeight(frame.bar:GetHeight())
		frame.bgColor:SetCenterColor(0, 0, 0, 0)
		return
	end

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

	-- Buffs
	Jo.UpdateBuffs(unitTag)

	-- Reconcile exact shield and healing absorption on the existing group refresh.
    refreshMitigation(unitTag, unit)

	-- Power
	local powerValue, powerMax, powerEffectiveMax = readHealth(unitTag)
	Jo.UpdatePower(event, unitTag, nil, nil, powerValue, powerMax, powerEffectiveMax)

end

-------------------------------------------------------------------------------------------------
--  Visuals  --
-------------------------------------------------------------------------------------------------
local function updateMitigationEvent(event, tag, visual, statType, attributeType, powerType, value)
    if statType ~= STAT_MITIGATION or attributeType ~= ATTRIBUTE_HEALTH or powerType ~= HEALTH then return end
    if not IsUnitOnline(tag) or IsUnitDead(tag) then return end
    local unit = Jo.unit[tag]
    local key
    if ATTRIBUTE_VISUAL_POWER_SHIELDING and visual == ATTRIBUTE_VISUAL_POWER_SHIELDING then key = "shield"
    elseif ATTRIBUTE_VISUAL_TRAUMA and visual == ATTRIBUTE_VISUAL_TRAUMA then key = "trauma" end
    if not key then return end
    local amount = math.abs(tonumber(value) or 0)
    if unit[key] == amount then return end
    unit[key] = amount
    local current, maximum, effective = readHealth(tag)
    Jo.UpdatePower(event, tag, nil, HEALTH, current, maximum, effective)
end

function Jo.VisualAdded(event, unitTag, unitAttributeVisual, statType, attributeType, powerType, value, maxValue)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end

	updateMitigationEvent(event, unitTag, unitAttributeVisual, statType, attributeType, powerType, value)
	if unitAttributeVisual == ATTRIBUTE_VISUAL_INCREASED_REGEN_POWER then
		local was=Jo.unit[unitTag].regen or 0
        Jo.unit[unitTag].regen = value
        if was<=0 then Jo.SetRegen(event, unitTag, statType, 1) end
	end
end

function Jo.VisualUpdated(event, unitTag, unitAttributeVisual, statType, attributeType, powerType, oldValue, newValue, oldMaxValue, newMaxValue)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end

	updateMitigationEvent(event, unitTag, unitAttributeVisual, statType, attributeType, powerType, newValue)
end

function Jo.VisualRemoved(event, unitTag, unitAttributeVisual, statType, attributeType, powerType, value, maxValue)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end

	updateMitigationEvent(event, unitTag, unitAttributeVisual, statType, attributeType, powerType, 0)
	if unitAttributeVisual == ATTRIBUTE_VISUAL_INCREASED_REGEN_POWER then
		Jo.unit[unitTag].regen = 0
	end
end

-- Regen
function Jo.SetRegen(event, unitTag, statType, walker)
	if not Jo.savedVars.show.regen or not IsUnitGrouped("player") then return end
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]

	if statType == STAT_HEALTH_REGEN_COMBAT then
		local regen = unit.regen or 0
		if regen > 0 then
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

            arrow:SetTextureCoords(1, 0, 0, 1)
            arrow.animation:PlayFromStart()
			evm:UnregisterForUpdate(Jo.name.."Regen"..unitTag)
            evm:RegisterForUpdate(Jo.name.."Regen"..unitTag,750,function()
                evm:UnregisterForUpdate(Jo.name.."Regen"..unitTag)
                Jo.SetRegen(event,unitTag,statType,walker+1)
            end)
		end
	end
end

-------------------------------------------------------------------------------------------------
--  Power  --
-------------------------------------------------------------------------------------------------
function Jo.UpdatePower(event, unitTag, powerIndex, powerType, powerValue, powerMax, powerEffectiveMax)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]
    if powerType and powerType ~= HEALTH then return end
    if not IsUnitOnline(unitTag) then return end
    if IsUnitDead(unitTag) then return Jo.UpdateDeath(nil, unitTag, true) end

    local current = tonumber(powerValue) or 0
    local effective = tonumber(powerEffectiveMax) or 0
    local maximum = effective > 0 and effective or (tonumber(powerMax) or 0)
    if maximum <= 0 or current <= 0 then
        current, maximum = unit.health or 0, unit.maxHealth or 0
    end
    if maximum <= 0 or current <= 0 then

        clearMitigation(frame)
        setInfo(frame, Jo.savedVars.show.healthValues and "—" or "")
        return
    end
    current = math.max(0, current)
    unit.health, unit.maxHealth = current, maximum

    frame.dead:SetHidden(true)
    frame.statusBar:SetHidden(false)
    local text = formatHealth(current, maximum, unit.shield, unit.trauma)

    setInfo(frame, Jo.savedVars.show.healthValues and text or "")
    renderPower(frame,current,maximum,unit.shield,unit.trauma,false)

end

-------------------------------------------------------------------------------------------------
--  Stealth  --
-------------------------------------------------------------------------------------------------
function Jo.UpdateStealth(event, unitTag, stealthState)
	if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) then return end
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
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]

	if isDead then
        clearMitigation(frame)
		unit.shield, unit.trauma = 0, 0
        unit.health, unit.maxHealth = nil, nil

		unit.regen = 0

		frame.hidden:SetWidth(0)
		frame.dead:SetHidden(false)
		frame.statusBar:SetHidden(true)
		setInfo(frame, "")
		frame.bar:SetHeight(Jo.innerBarHeight)
		frame.gloss:SetHeight(frame.bar:GetHeight())
		--frame.bgColor:SetCenterColor(0, 0, 0, 0)
	else

		frame.dead:SetHidden(true)
		frame.statusBar:SetHidden(false)
	end
	Jo.CheckRes(unitTag)
end

-- Resurrection
function Jo.CheckRes(unitTag)
  evm:UnregisterForUpdate(Jo.name.."CheckRes"..unitTag)

  if not isGroupTag(unitTag) or not DoesUnitExist(unitTag) or not IsUnitOnline(unitTag) then return end
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]

	if IsUnitDead(unitTag) then
		if IsUnitBeingResurrected and IsUnitBeingResurrected(unitTag) then

			frame.dead:SetHidden(true)
			frame.statusBar:SetHidden(true)
			setInfo(frame, GetString(SI_JOGROUP_BEINGRESSED))

		elseif DoesUnitHaveResurrectPending and DoesUnitHaveResurrectPending(unitTag) then

			frame.dead:SetHidden(true)
			frame.statusBar:SetHidden(true)
			setInfo(frame, GetString(SI_JOGROUP_RESPENDING))
		else

			frame.dead:SetHidden(false)
			frame.statusBar:SetHidden(true)
			setInfo(frame, "")
		end
		evm:RegisterForUpdate(Jo.name.."CheckRes"..unitTag, 500, function() Jo.CheckRes(unitTag) end)

	elseif IsUnitReincarnating and IsUnitReincarnating(unitTag) then

		frame.dead:SetHidden(true)
		frame.statusBar:SetHidden(true)
		setInfo(frame, GetString(SI_JOGROUP_REINCARNATING))

		evm:RegisterForUpdate(Jo.name.."CheckRes"..unitTag, 500, function() Jo.CheckRes(unitTag) end)
	else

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
	if Jo.unit[unitTag] == nil then return end
	local unit = Jo.unit[unitTag]
	local frame = Jo.frame[unitTag]
	local numBuffs = GetNumBuffs(unitTag)

    local buffEndTime = 0
    frame.food:SetWidth(0)

	frame.bgColor:SetCenterColor(0, 0, 0, 0)

	if numBuffs > 0 then
		for i = 1, numBuffs do
			local _, _, endTime, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo(unitTag, i)

			-- Food
			if Jo.isFoodBuff[abilityId] then
                buffEndTime = endTime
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

	if buffEndTime < GetFrameTimeSeconds() then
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

			name = "",

			isLeader = false,
			role = nil,

			shield = 0,
			trauma = 0,
			hidden = false,
			regen = 0,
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

	local frameWidth = Jo.savedVars.frameWidth
	local s = "|"
	local fontFam = "$("..Jo.savedVars.text.fontFam..")"
	local fontSize = Jo.savedVars.text.fontSize*sf
	local fontThin = "soft-shadow-thin"
	local fontThick = "soft-shadow-thick"
	local bgAlpha = Jo.savedVars.opacity.bgAlpha
	local glossAlpha = Jo.savedVars.opacity.glossAlpha
    local statusBarHeight = Jo.GetBarHeight() * sf
    -- If a large font is selected with a thin HP bar, reserve the text's
    -- overhang rather than silently increasing the configured bar height.
    local textOverhang = math.max(0, ((fontSize-sf)-statusBarHeight)/2)
    Jo.statusBarHeight = statusBarHeight
    Jo.innerBarHeight = statusBarHeight-(4*sf)
    Jo.deadIconSize = (3*sf) + statusBarHeight + (8*sf)
    Jo.frameHeight = (3*sf) + statusBarHeight + fontSize + (6*sf) + 2*textOverhang
    Jo.classIconSize = math.max(1, zo_round(fontSize))

	for i = 1, Jo.capacity do
		local unitTag = "group"..i
		local frame = Jo.frame[unitTag]

		frame.name:SetFont(fontFam..s..fontSize..s..fontThin)

		frame.info:SetFont(fontFam..s..(fontSize-sf)..s..fontThick)
        frame.jhInfoText = nil

		Jo.indicatorSize = fontSize+(2*sf)
		Jo.leaderIconSize = fontSize+(2*sf)

		Jo.arrowSize = fontSize+(3*sf)

		frame.statusBar:ClearAnchors()
		frame.statusBar:SetAnchor(BOTTOM, frame, BOTTOM, 0, -(3*sf)-textOverhang)
		frame.name:ClearAnchors()
		frame.name:SetAnchor(BOTTOMLEFT, frame.statusBar, TOPLEFT, sf, -sf-textOverhang)
		frame.name:SetDimensions(frameWidth-(6*sf), fontSize)

		frame.hidden:SetHeight(Jo.indicatorSize)
		frame.food:SetHeight(Jo.indicatorSize)
		frame.dead:SetDimensions(Jo.deadIconSize, Jo.deadIconSize)

		frame.statusBar:SetDimensions(frameWidth-(4*sf), Jo.statusBarHeight)
		frame.bar:SetDimensions(frame.statusBar:GetWidth()-(4*sf), Jo.innerBarHeight)
		frame.gloss:SetDimensions(frame.bar:GetDimensions())
        if frame.jhEffectMode then frame.mitigation:SetColor(unpack(Jo.savedVars.colours[frame.jhEffectMode])) end
        Jo.PositionMitigation(frame)

		frame.bg:SetAlpha(bgAlpha)
		frame.barBg:SetEdgeTexture(nil, 1, 1, (2*sf))
		frame.gloss:SetAlpha(glossAlpha)

		frame:SetDimensions(frameWidth, Jo.frameHeight)
		frame.bg:SetDimensions(frame:GetWidth()+(5*sf), frame:GetHeight()+(20*sf))

	end

	Jo.UpdateUnits()
end

-------------------------------------------------------------------------------------------------
--  Anchors  --
-------------------------------------------------------------------------------------------------
local ordered={}
local ranks={[2]=1,[4]=2,[1]=3}
function Jo.ReAnchor()
    for i=#ordered,1,-1 do ordered[i]=nil end
    local grouped=IsUnitGrouped("player")
    if grouped then
        for i=1,GetGroupSize() do
            local tag=GetGroupUnitTagByIndex(i)
            if tag and Jo.frame[tag] and DoesUnitExist(tag) then ordered[#ordered+1]=tag end
        end
        if Jo.savedVars.ordening.sort=="role" then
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
    -- Migrate only the previous fixed default; preserve user-selected colours.
    if not Jo.savedVars.altgfTraumaMigrated then
        local c=Jo.savedVars.colours.trauma
        if c and c[1]==.55 and c[2]==.22 and c[3]==.85 and c[4]==.85 then
            Jo.savedVars.colours.trauma={.8,.8,.8,.6}
        end
        Jo.savedVars.altgfTraumaMigrated=true
    end
    Jo.GetBarHeight()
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
