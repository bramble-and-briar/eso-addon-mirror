local sam = JHUI_Samurai
local EM = GetEventManager()
local strformat = string.format

-- One shared clock, with a record per cast/effect. Never use damage as a duration.
local timedAttackListMaster = {}
local activeObjects = {}
local updateName = sam.name.."TimedAttackCountdown"

local function timedAttackCounter()
    local now = GetGameTimeMilliseconds()
    local lines = {}
    local empty = {}
    for key, subList in pairs(timedAttackListMaster) do
        local values = {}
        for id, record in pairs(subList[3]) do
            local remaining = record[1] - now
            if remaining > 0 then
                values[#values+1] = {remaining, record[5]}
            else
                subList[3][id] = nil
            end
        end
        table.sort(values, function(a,b) return a[1] < b[1] end)
        if #values > 0 then
            local formatted = {}
            for i, value in ipairs(values) do
                local color = value[1] < 1000 and "FF0000" or subList[2]
                formatted[i] = value[2] and ("|c"..color.."!|r") or strformat("|c%s%.1f|r",color,math.max(0.1,value[1]/1000))
            end
            lines[#lines+1] = {subList[1]..table.concat(formatted," / "),values[1][1]}
        elseif not subList.owner then empty[#empty+1] = key end
    end
    for _,key in ipairs(empty) do timedAttackListMaster[key] = nil end
    table.sort(lines,function(a,b) if a[2]==b[2] then return a[1]<b[1] end return a[2]<b[2] end)
    local label = sam.UI.timedAlert
    if #lines == 0 then
        EM:UnregisterForUpdate(updateName)
        label:SetText("")
        label:SetHidden(true)
    else
        local text = {}
        for i,line in ipairs(lines) do text[i]=line[1] end
        label:SetText(table.concat(text,"\n"))
        label:SetHidden(false)
    end
end

-- Returns a logical row, not a control per ability. Positive milliseconds are
-- supplied either by a filtered ESO event or an explicit source prediction.
function sam.putTimer(key, text, color, duration, source, target, abilityId, noInterrupt, hideTime, preserve, perTarget, isEffect)
    if type(duration)~="number" or duration<=0 then return end
    local row = timedAttackListMaster[key]
    if not row then
        row = {text..": ", color or "FFFFFF", {}}
        timedAttackListMaster[key] = row
    end
    row[1],row[2]=text..": ",color or row[2]
    local id = source and source~=0 and source or (target or 0)
    if perTarget then id=tostring(id)..":"..tostring(target or 0) end
    if preserve and row[3][id] and row[3][id][1]>GetGameTimeMilliseconds() then return end
    row[3][id] = {GetGameTimeMilliseconds()+duration,target,abilityId,noInterrupt,hideTime,source,isEffect}
    timedAttackCounter()
    EM:UnregisterForUpdate(updateName)
    EM:RegisterForUpdate(updateName,100,timedAttackCounter)
end
function sam.stopTimer(key)
    local row=timedAttackListMaster[key]
    if row then row[3]={}; timedAttackCounter() end
end

local function removeCancelledAttack(_, result, _, _, _, _, _, _, _, targetType, _, _, _, _, _, targetUnitId, abilityId)
    if not targetUnitId or targetUnitId==0 then return end
    local death = result==ACTION_RESULT_DIED or result==ACTION_RESULT_DIED_XP
    local faded = result==ACTION_RESULT_EFFECT_FADED
    local changed=false
    for _,row in pairs(timedAttackListMaster) do
        for key, record in pairs(row[3]) do
            -- An interrupt targets the caster, not the victim of the cast.
            -- Actual effects may persist after caster interruption.
            if (death and (record[6]==targetUnitId or record[2]==targetUnitId))
                or (faded and record[2]==targetUnitId and record[3]==abilityId and (record[7] or (sam.crutchData and sam.crutchData.fadedInterrupt[abilityId])))
                or (not death and not faded and targetType==COMBAT_UNIT_TYPE_NONE and record[6]==targetUnitId and not record[4] and not record[7]) then
                row[3][key]=nil;changed=true
            end
        end
    end
    if changed then timedAttackCounter() end
end

function sam.onStartupNotificationSetup()
    for _,result in ipairs({ACTION_RESULT_DIED,ACTION_RESULT_DIED_XP,ACTION_RESULT_INTERRUPT,ACTION_RESULT_STUNNED,ACTION_RESULT_FEARED}) do
        local key=sam.name.."Cancel"..tostring(result)
        EM:RegisterForEvent(key,EVENT_COMBAT_EVENT,removeCancelledAttack)
        EM:AddFilterForEvent(key,EVENT_COMBAT_EVENT,REGISTER_FILTER_COMBAT_RESULT,result)
    end
    -- A fade is relevant only for a currently displayed effect; the callback
    -- is registered by the Crutch data module for explicit IDs.
    sam.removeCancelledAttack=removeCancelledAttack
end

function sam.clearNotifications()
    for _,row in pairs(timedAttackListMaster) do row[3]={} end
    for obj in pairs(activeObjects) do obj:Clear() end
    timedAttackCounter()
end
function sam.registerCombatCheck()
    EM:RegisterForEvent(sam.name.."clearTable",EVENT_PLAYER_COMBAT_STATE,function(_,inCombat)
        if not inCombat then
            sam.clearNotifications()
            if sam.clearSpawnTimer then sam.clearSpawnTimer() end
            if sam.clearApoc then sam.clearApoc() end
        end
    end)
end
function sam.masterPrint()
    for key,row in pairs(timedAttackListMaster) do
        sam.debug("%s: %s",tostring(key),tostring(row[1]))
    end
end

-- NOTIFICATION OBJECT PARENT
sam.Notification = ZO_Object:Subclass()

function sam.Notification:New()
	local noti = ZO_Object.New(self)
	noti:Initialize()
	return noti
end

function sam.Notification:InitializeParent(name, color, event, result, IDs, text)
	self.name = name
	self.color = color
	self.event = event
	self.IDs = IDs
	self.text = text
	self.result = result
end


-- TIMED ALERT OBJECT
sam.TimerNotification = sam.Notification:Subclass()

function sam.TimerNotification:New(name, color, text, event, result, IDs, targetPlayer)
	local timer = ZO_Object.New(self)
	timer:Initialize(name, color, text, event, result, IDs, targetPlayer)
	return timer
end

function sam.TimerNotification:Initialize(name, color, text, event, result, IDs, targetPlayer)
	self:InitializeParent(name, color, event, result, IDs, text)
	self.targetPlayer = targetPlayer
end

function sam.TimerNotification:Handler(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId)
    if sam.savedVars.notis[self.name] == false or isError or result~=self.result then return end
    if (self.targetPlayer and targetType ~= COMBAT_UNIT_TYPE_PLAYER) or type(hitValue)~="number" or hitValue<400 then return end
    if sam.crutchFilter and not sam.crutchFilter(abilityId,hitValue,targetType,targetUnitId) then return end
    local duration,color,hide,protect,allowed = hitValue,self.color,false,false,true
    if sam.crutchFormat then duration,color,hide,protect,allowed = sam.crutchFormat(abilityId,result,hitValue,self.color) end
    if not allowed then return end
    local isEffect=result~=ACTION_RESULT_BEGIN
    sam.putTimer(self.name,self.text,color,duration,sourceUnitId,targetUnitId,abilityId,protect,false,false,isEffect,isEffect)
    PlaySound(SOUNDS.CHAMPION_POINTS_COMMITTED)
end

function sam.TimerNotification:Register()
    if self.event==nil or self.result==nil then return end
	sam.debug("registering timed alert with name: %s", self.name)
	local function wrapper(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId)
		self:Handler(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId)
	end
	timedAttackListMaster[self.name] = {self.text..": ", self.color, {}, owner=self }
	for k,v in pairs(self.IDs) do
		sam.EM:RegisterForEvent(sam.name..self.name..tostring(v), self.event, wrapper)
		sam.EM:AddFilterForEvent(sam.name..self.name..tostring(v), self.event, REGISTER_FILTER_ABILITY_ID, v)
        if self.result then sam.EM:AddFilterForEvent(sam.name..self.name..tostring(v), self.event, REGISTER_FILTER_COMBAT_RESULT,self.result) end
        if ACTION_RESULT_EFFECT_FADED~=nil and self.result~=ACTION_RESULT_BEGIN then
            local key=sam.name..self.name.."Fade"..v
            EM:RegisterForEvent(key,EVENT_COMBAT_EVENT,removeCancelledAttack)
            EM:AddFilterForEvent(key,EVENT_COMBAT_EVENT,REGISTER_FILTER_ABILITY_ID,v)
            EM:AddFilterForEvent(key,EVENT_COMBAT_EVENT,REGISTER_FILTER_COMBAT_RESULT,ACTION_RESULT_EFFECT_FADED)
        end
    end
end

function sam.TimerNotification:Unregister()
    timedAttackListMaster[self.name] = nil
    for _,v in pairs(self.IDs) do
        sam.EM:UnregisterForEvent(sam.name..self.name..tostring(v),self.event)
        if ACTION_RESULT_EFFECT_FADED~=nil and self.result~=ACTION_RESULT_BEGIN then EM:UnregisterForEvent(sam.name..self.name.."Fade"..v,EVENT_COMBAT_EVENT) end
    end
    timedAttackCounter()
end

-- ACTIVE ALERT OBJECT
sam.ActiveNotification = sam.Notification:Subclass()

-- for now, we will pass the appropriate handler function as a parameter for anything complex
function sam.ActiveNotification:New(customRegister, customUnregister, name, color, event, result, IDs, text, duration, targetPlayer)
	local alert = ZO_Object.New(self)
	alert:Initialize(customRegister, customUnregister, name, color, event, result, IDs, text, duration, targetPlayer)
	return alert
end

function sam.ActiveNotification:Initialize(customRegister, customUnregister, name, color, event, result, IDs, text, duration, targetPlayer)
	self:InitializeParent(name, color, event, result, IDs, text)
	self.duration = duration
	self.targetPlayer = targetPlayer -- true if we are only listening to direct player attacks
	self.customRegister = customRegister -- for handling more complex alerts...
	self.customUnregister = customUnregister -- we just (un)register custom external handlers

	self.currentFrame = -1
	self.displaying = false
	self.alertCounter = 0
end

function sam.ActiveNotification:Clear()
    self.generation=(self.generation or 0)+1
    if self.displaying then sam.UI.hideAlert(self.currentFrame) end
    self.displaying=false
    self.currentFrame=-1
    self.alertCounter=0
    activeObjects[self]=nil
end

function sam.ActiveNotification:Handler(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId)
    if sam.savedVars.notis[self.name]==false or isError or result~=self.result then return end
    if self.targetPlayer and targetType~=COMBAT_UNIT_TYPE_PLAYER then return end
    if not self.displaying then
        self.currentFrame=sam.UI.getAvailableNotificationFrame()
        self.displaying=true
        activeObjects[self]=true
        sam.UI.displayAlert(self.currentFrame,string.format("|c%s%s|r",self.color,self.text))
    end
    self.generation=(self.generation or 0)+1
    local generation=self.generation
    PlaySound(SOUNDS.CHAMPION_POINTS_COMMITTED)
    zo_callLater(function()
        if self.generation==generation then self:Clear() end
    end,self.duration)
end

function sam.ActiveNotification:Register()
	sam.debug("registering active alert with name: %s", tostring(self.name))
	if self.customRegister then
		self.customRegister()
	else
        if self.event==nil or self.result==nil then return end
		local function wrapper(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId)
			self:Handler(eventCode, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId)
		end
		for k,v in pairs(self.IDs) do
			sam.EM:RegisterForEvent(sam.name..self.name..tostring(v), self.event, wrapper)
			sam.EM:AddFilterForEvent(sam.name..self.name..tostring(v), self.event, REGISTER_FILTER_ABILITY_ID, v)
        if self.result then sam.EM:AddFilterForEvent(sam.name..self.name..tostring(v), self.event, REGISTER_FILTER_COMBAT_RESULT,self.result) end
		end
	end
end

function sam.ActiveNotification:Unregister()
    if self.customUnregister then self.customUnregister() end
    if self.IDs then
        for _,v in pairs(self.IDs) do
            sam.EM:UnregisterForEvent(sam.name..self.name..tostring(v),self.event)
        end
    end
    self:Clear()
end
