
local NAME = 'JHUI_MORBossBar'
local SV_VER = 2

local SETTINGS
-- Console builds may omit MAX_BOSSES. Use ESO's normal six boss slots as fallback.
local BOSS_SLOT_COUNT = math.max(1, math.floor(tonumber(MAX_BOSSES) or tonumber(MAX_BOSS_UNITS) or 6))

local ICONSIZE = math.max(8,(tonumber(ZO_COMPASS_FRAME_HEIGHT_KEYBOARD) or 30)-8)
local bossTags = {}
for i=1,BOSS_SLOT_COUNT do bossTags[i]="boss"..i end
local BOSS_HEIGHT = 30
local BOSS_GAP = 3
local HEALTH_TYPES = {}
for _,name in ipairs({"POWERTYPE_HEALTH","COMBAT_MECHANIC_FLAGS_HEALTH"}) do
    local v=_G[name]; if type(v)=="number" and v~=HEALTH_TYPES[1] then HEALTH_TYPES[#HEALTH_TYPES+1]=v end
end
local healthEvents = {}
local function readPower(tag)
    if type(GetUnitPower)~="function" then return nil end
    local zeroHp,zeroMax
    for _,powerType in ipairs(HEALTH_TYPES) do
        local ok,h,m,eff=pcall(GetUnitPower,tag,powerType)
        h,m,eff=tonumber(h),tonumber(m),tonumber(eff)
        if ok and h and ((m and m>0) or (eff and eff>0)) then
            local maximum=m and m>0 and m or eff
            if h>0 then return h,maximum end
            zeroHp,zeroMax=h,maximum
        end
    end
    return zeroHp,zeroMax
end
local function ReadBossHealth(tag)
    local h,m=readPower(tag)
    if h and h>0 and m and m>0 then return h,m end
    if type(IsUnitDead)=="function" and IsUnitDead(tag) and m and m>0 then return 0,m end
    -- The target frame may have data when the boss-slot power API has not been populated.
    if type(AreUnitsEqual)=="function" and DoesUnitExist("reticleover") and AreUnitsEqual(tag,"reticleover") then
        local th,tm=readPower("reticleover")
        if th and tm and tm>0 and th>0 then return th,tm end
    end
    local e=healthEvents[tag]
    if e and e.name==GetUnitName(tag) and GetGameTimeMilliseconds()-e.at<1000 then return e.hp,e.max end
    return h,m
end
local HEALTH_FORMAT_API = { ["Off"]=RESOURCE_NUMBERS_SETTING_OFF, ["Number Only"]=RESOURCE_NUMBERS_SETTING_NUMBER_ONLY, ["Percent Only"]=RESOURCE_NUMBERS_SETTING_PERCENT_ONLY, ["Number and Percent"]=RESOURCE_NUMBERS_SETTING_NUMBER_AND_PERCENT }
local HEALTH_FORMAT_CHOICES={"Off","Number Only","Percent Only","Number and Percent"}

local OVERSHIELD_COLOR_START = ZO_ColorDef:New("392952")
local OVERSHIELD_COLOR_END = ZO_ColorDef:New("968498")
local UNWAVERING_COLOR_START = ZO_ColorDef:New("7D7750")
local UNWAVERING_COLOR_END = ZO_ColorDef:New("DDDDCB")
local HP_COLOR_START = ZO_ColorDef:New("722323")
local HP_COLOR_END = ZO_ColorDef:New("DA3030")

local OVERSHIELD_GRADIENT = { OVERSHIELD_COLOR_START, OVERSHIELD_COLOR_END }
local UNWAVERING_GRADIENT = { UNWAVERING_COLOR_START, UNWAVERING_COLOR_END }
local HP_GRADIENT = { HP_COLOR_START, HP_COLOR_END } -- equal to ZO_POWER_BAR_GRADIENT_COLORS[COMBAT_MECHANIC_FLAGS_HEALTH]

AlternativeBossBars = {}



-- Modifying health thresholds to personal preference
local localData = {}



-- Assume +3 until something or another can be found to tell the differences
localData["Z'Maja"] = {
    [75] = "Siroria Spawn",
    [50] = "Relequen Spawn",
    [40] = "Creepers",
    [25] = "Galenwe Spawn",
    [5] = "Execute"
}

-- Crutch didnt show atro spawn points, also add blank bar at 20% for telling when to swap
localData["Lylanar"] = {
    normHealth = 10906420,
    vetHealth = 27943440,
    hmHealth = 55886880,
    ["Normal"] = {
            [90] = "Atronach",
            [80] = "Atronach",
            [70] = "2nd Boss Teleports",
            [65] = "1st Boss Teleports"
    },
    ["Veteran"] = {
            [90] = "Atronach",
            [80] = "Atronach",
            [70] = "2nd Boss Teleports",
            [65] = "1st Boss Teleports"
    },
    ["Hardmode"] = {
            [90] = "Same Colour Atronach",
            [85] = "Wrong Colour Atronach",
            [80] = "Same Colour Atronach",
            [75] = "Wrong Colour Atronach",
            [70] = "2nd Boss Teleports",
            [65] = "1st Boss Teleports",
            [20] = ""
    }
}

-- u46 Boss with 6 health bars, use total health instead of individual health
localData["Shaper of Flesh"] = {
    [84] = "Portal Activated",
    [67] = "Portal Activated",
    [50] = "Portal Activated",
    [34] = "Portal Activated",
    [17] = "Portal Activated",
    combinedHealthbar = true,
}



-- Crutch only uses boss1 names, ABB uses both bosses names, so add aliases

-- Thank you notnear for quickly mentioning this fix
local aliases = {}
aliases["Turlassil"] = "Lylanar"
aliases["Reducer"] = "Reactor"
aliases["Reclaimer"] = "Reactor"
aliases["Hunter-Killer Positrox"] = "Hunter-Killer Negatrix"



-- need to add language aliases for turli, reducer, reclaimer, positrox, shaper of flesh, lyl, zmaja
AlternativeBossBars.aliases = aliases




-- language aliases
-- de
aliases["Abfänger Positrox"] = "Hunter-Killer Negatrix"
aliases["Lylanar"] = "Lylanar"
aliases["Minderer"] = "Reactor"
aliases["Rückforderer"] = "Reactor"
aliases["Turlassil"] = "Lylanar"
aliases["Z'Maja"] = "Z'Maja"
-- es
aliases["Lylanar"] = "Lylanar"
aliases["Reinvindicador"] = "Reactor"
aliases["Turlassil"] = "Lylanar"
aliases["Z'Maja"] = "Z'Maja"
aliases["cazador asesino Positrox"] = "Hunter-Killer Negatrix"
aliases["reductor"] = "Reactor"
-- fr
aliases["Lylanar"] = "Lylanar"
aliases["Turlassil"] = "Lylanar"
aliases["Z'Maja"] = "Z'Maja"
aliases["chasseur-tueur positrox"] = "Hunter-Killer Negatrix"
aliases["récupérateur"] = "Reactor"
aliases["réducteur"] = "Reactor"
-- jp
aliases["ズマジャ"] = "Z'Maja"
aliases["トゥルラシル"] = "Lylanar"
aliases["ハンターキラー・ポジトロクス"] = "Hunter-Killer Negatrix"
aliases["リクライマー"] = "Reactor"
aliases["リデューサー"] = "Reactor"
aliases["リラナー"] = "Lylanar"
-- ru
aliases["З'Маджа"] = "Z'Maja"
aliases["Лиланар"] = "Lylanar"
aliases["Охотник-убийца Позитрокс"] = "Hunter-Killer Negatrix"
aliases["Регенератор"] = "Reactor"
aliases["Редуктор"] = "Reactor"
aliases["Турлассил"] = "Lylanar"
-- zh
aliases["减速器人"] = "Reactor"
aliases["图拉塞尔"] = "Lylanar"
aliases["泽玛亚"] = "Z'Maja"
aliases["猎杀者博西特洛克斯"] = "Hunter-Killer Negatrix"
aliases["莱拉纳尔"] = "Lylanar"
aliases["采集器人"] = "Reactor"






local combinedBossNames = {}
combinedBossNames["Shaper of Flesh"] = "Hall of Fleshcraft"
-- de
combinedBossNames["Former des Fleisches"] = "Halle des Fleischwerks^f"
-- es
combinedBossNames["moldeador de carne"] = "Salón de Manipulación de la Carne^m"
-- fr
combinedBossNames["façonneur de chair"] = "Salle des sculptechairs"
-- jp
combinedBossNames["肉の加工者"] = "肉細工の間"
-- ru
combinedBossNames["Формирователь плоти"] = "Зал Преображения Плоти"
-- zh
combinedBossNames["血肉塑形者"] = "血肉大厅"







AlternativeBossBars.combinedBossNames = combinedBossNames




local function getBossPercentagesByName(name, isTotalBar)


    -- Following code was taken from Crutch. Prob better way of doing it, but not a priority rn


    local data
    local crutch = CrutchAlerts and CrutchAlerts.BossHealthBar
    local thresholds = crutch and crutch.thresholds or {}
    local eaThresholds = crutch and crutch.eaThresholds or {}


    local localPotential = localData[name] or localData[aliases[name]]
    if localPotential then
        data = ZO_DeepTableCopy(localPotential)
    elseif type(GetZoneId)=="function" and type(GetUnitZoneIndex)=="function" and GetZoneId(GetUnitZoneIndex("player")) == 1436 then
        data = eaThresholds[name] or eaThresholds[aliases[name]]
    else
        data = thresholds[name] or thresholds[aliases[name]]
    end

    if data then data = ZO_DeepTableCopy(data) end
    --a = data
    if data and data.combinedHealthbar and (isTotalBar ~= true) then
    	--d("Was not a thing")
    	--d(data.combinedHealthbar)
        return nil
    end

    -- Detect HM or vet or normal first based on boss health
    -- If not found, prioritize HM, then vet, and finally whatever data there is
    -- If there's no stages, do a default 75, 50, 25
    local _, powerMax = ReadBossHealth("boss1")
    if (not data) then
        data = {
            [75] = "",
            [50] = "",
            [25] = "",
        }
    elseif (powerMax == data.hmHealth and data.Hardmode) then
        data = data.Hardmode
    elseif (powerMax == data.vetHealth and data.Veteran) then
        data = data.Veteran
    elseif (powerMax == data.normHealth and data.Normal) then
        data = data.Normal
    elseif (data.Hardmode) then
        data = data.Hardmode
    elseif (data.Veteran) then
        data = data.Veteran
    elseif (data.Normal) then
        data = data.Normal
    else
        -- how did we get here
    end


    for i,v in pairs(data) do -- prob a better way of doing this, idk
        if type(i) ~= "number" then
            data[i] = nil
        end
    end

    return data
    
end

local function getWidth()
    return zo_clamp(GuiRoot:GetWidth() * .35, 400, 800) * 1.25
end

local PercentLineManager = ZO_ControlPool:Subclass()
function PercentLineManager:New(parent, ...)
    local obj = ZO_ControlPool.New(self, "ABB_HP_Line_Template", parent, "ABB_HP_Line")
    --obj:Initialize( ... )
    return obj
end

local ABB_BossBar = ZO_Object:Subclass()
function ABB_BossBar:New(...)
    local bar = ZO_Object.New(self)
    bar:Initialize(...)
    return bar
end

function ABB_BossBar:Initialize(bossTag, topLevelCtrl, previousBar, combinedHealthbar)
    self.unitTag = bossTag
    self.parent = topLevelCtrl
    self.control = CreateControlFromVirtual("ABB_Frame"..bossTag, topLevelCtrl, "ABB_BossBar")
    self.control:SetHidden(true)
    local healthControl = GetControl(self.control, "Health")
    self.nameText = GetControl(healthControl, "Name")
    self.mechText = GetControl(healthControl, "Mech")
    self.healthText = GetControl(healthControl, "Text")
    self.healthBar = GetControl(healthControl, "Bar")
    self.healthControl = healthControl
    self.lastHealth, self.lastMax = 0,0
    self.previousBar = previousBar
    self.nextBar = nil
    self.percentLinePool = PercentLineManager:New(self.healthBar)
    self.bossPercentages = nil
    self.hasShield = false
    self.hasImmunity = false
    self.oldMax = 0
    self.lines = {}

    self:ResetColors()

    
    self.control:RegisterForEvent(EVENT_PLAYER_ACTIVATED, function() self:UpdateWidth() end)
    self.control:RegisterForEvent(EVENT_SCREEN_RESIZED, function() self:UpdateWidth() end)

    if combinedHealthbar == nil then
        self.control:RegisterForEvent(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, function(eventCode, unitTag, ...) self:OnUavUpdate(...) end)
        self.control:AddFilterForEvent(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, REGISTER_FILTER_UNIT_TAG, self.unitTag)
        self.control:RegisterForEvent(EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, function(eventCode, unitTag, ...) self:OnUavUpdate(...) end)
        self.control:AddFilterForEvent(EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, REGISTER_FILTER_UNIT_TAG, self.unitTag)
        self.control:RegisterForEvent(EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, function(eventCode, unitTag, ...) self:OnUavRemoval(...) end)
        self.control:AddFilterForEvent(EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, REGISTER_FILTER_UNIT_TAG, self.unitTag)
    end

    self:ApplyStyle()
    self:ApplyAnchors()
end

function ABB_BossBar:CreateLine(percent)
    local line = self.percentLinePool:AcquireObject()
    local x = ((getWidth()-2) / 100) * percent
    -- Thresholds now align with the continuous health fill.
    line:SetAnchor(TOPLEFT, self.healthBar, TOPLEFT, x, 0)
    line:SetAnchor(BOTTOMRIGHT, self.healthBar, TOPLEFT, x, BOSS_HEIGHT-2)
    self.lines[percent] = line
end

function ABB_BossBar:Refresh(force)
    self.lastTextHealth,self.lastTextMax=nil,nil
    if force then
        self:ApplyStyle()
    end
    local bossName = GetUnitName(self.unitTag)
    self.bossPercentages = getBossPercentagesByName(bossName)
    --d(bossName)
    --d(self.bossPercentages)
    --d("")
    self.percentLinePool:ReleaseAllObjects()
    self.lines = {}
    if self.bossPercentages ~= nil then
    	AlternativeBossBars.setCombinedBarVisible(self.unitTag, false)
        self.lines = {}
        for i,v in pairs(self.bossPercentages) do
            self:CreateLine(i)
        end
    else
    	AlternativeBossBars.setCombinedBarVisible(self.unitTag, true)
    	self:Hide()
    	return true
    end
    self.nameText:SetText(bossName)
    local health, maxHealth = ReadBossHealth(self.unitTag)
    if type(health)=="number" and type(maxHealth)=="number" and maxHealth>0 then
        self:OnPowerUpdate(health,maxHealth,force)
    else
        self:ClearHealth()
    end
end

function ABB_BossBar:FormatPercent(health, maxHealth)
    local percentText
    
    local percent = 0
    if maxHealth ~= 0 then
        percent = (health / maxHealth) * 100
    end
    
    -- seperate from base game UI settings as some people had issues.
    local mode=SETTINGS.JHUIHealthMode or "Number and Percent"
    local apiFormat=HEALTH_FORMAT_API[mode]
    local ok,formatted=false,nil
    if apiFormat~=nil and type(ZO_FormatResourceBarCurrentAndMax)=="function" then
        ok,formatted=pcall(ZO_FormatResourceBarCurrentAndMax,health,maxHealth,apiFormat)
    end
    if mode=="Off" then
        percentText=""
    elseif ok and type(formatted)=="string" and formatted~="" and (mode=="Number Only" or formatted:find("%%")) then
        percentText=formatted
    elseif mode=="Percent Only" then
        percentText=string.format("%.0f%%",percent)
    elseif mode=="Number Only" then
        percentText=string.format("%.0f",health)
    else
        percentText=string.format("%.0f (%.0f%%)",health,percent)
    end

    local nextMech = ""
    local nextPercent = 0

    if self.bossPercentages ~= nil then
        for i,v in pairs(self.bossPercentages) do

            if i > nextPercent and percent >= i then
                nextMech = v
                nextPercent = i
            end
        end
    end


    local colouredLine = 0
    if (percent >= nextPercent and percent <= nextPercent + (tonumber(SETTINGS.NOTIFY_BEFORE_PERCENT) or 2)) then
        self.mechText:SetColor(1,1,0,1)
        colouredLine=nextPercent
    else
        self.mechText:SetColor(1,1,1,1)
    end

    for i,v in pairs(self.lines) do
        if i == colouredLine then
            self.lines[i]:SetColor(1,1,0,1)
        else
            self.lines[i]:SetColor(1,1,1,1)
        end
    end

    ---[[
    if nextMech ~= "" then
        self.mechText:SetText("Next at "..nextPercent.."%: "..nextMech)
    else
        self.mechText:SetText("")
    end
    --]]
    return percentText
end

-- Original M0R / MyUI status-bar template and transition API.
function ABB_BossBar:SetFillColor(color)
    local gradient = HP_GRADIENT
    if color == UNWAVERING_COLOR_START then gradient = UNWAVERING_GRADIENT
    elseif color == OVERSHIELD_COLOR_START then gradient = OVERSHIELD_GRADIENT end
    ZO_StatusBar_SetGradientColor(self.healthBar, gradient)
end
function ABB_BossBar:SetHealthFill(health,maxHealth,force)
    if type(health)~="number" or type(maxHealth)~="number" or maxHealth<=0 then return false end
    health=math.max(0,math.min(health,maxHealth))
    local changed=health~=self.lastHealth or maxHealth~=self.lastMax
    local immediate=force or self.lastMax~=maxHealth
    self.lastHealth,self.lastMax=health,maxHealth
    self.healthBar:SetHidden(false)
    -- Do not restart the same animation on each poll.
    if changed or force then
        ZO_StatusBar_SmoothTransition(self.healthBar, health, maxHealth, immediate)
    end
    return true
end
function ABB_BossBar:ClearHealth()
    self.lastTextHealth,self.lastTextMax=nil,nil
    self.lastHealth,self.lastMax=0,0
    ZO_StatusBar_SmoothTransition(self.healthBar, 0, 1, true)
    self.healthText:SetText("–")
    self.mechText:SetText("")
end
-- Percent/mechanic labels are only recomputed when their input changes or
-- Refresh invalidates them (boss/name/style/settings changes).
function ABB_BossBar:UpdateHealthText(health,maxHealth,force)
    if not force and self.lastTextHealth==health and self.lastTextMax==maxHealth then return end
    self.healthText:SetText(self:FormatPercent(health,maxHealth))
    self.lastTextHealth,self.lastTextMax=health,maxHealth
end

function ABB_BossBar:OnPowerUpdate(health,maxHealth,force)
    if not self:SetHealthFill(health,maxHealth,force) then return end
    self:UpdateHealthText(health,maxHealth,force)
    self.oldMax=maxHealth
end

function ABB_BossBar:OnUavUpdate(unitAttributeVisual, _, _, _, value1)
    if (unitAttributeVisual == ATTRIBUTE_VISUAL_UNWAVERING_POWER) then
        if value1 ~= nil and value1 > 0 then
            if not self.hasImmunity then
                self.hasImmunity = true
                self:SetFillColor(UNWAVERING_COLOR_START)
            end
        else
            self:OnUavRemoval(unitAttributeVisual)
        end
        return
    end
    if (unitAttributeVisual == ATTRIBUTE_VISUAL_POWER_SHIELDING and not self.hasImmunity) then
        if value1 ~= nil and value1 > 0 then
            if not self.hasShield then
                self.hasShield = true
                self:SetFillColor(OVERSHIELD_COLOR_START)
            end
        else
            self:OnUavRemoval(unitAttributeVisual)
        end
    end
end

function ABB_BossBar:OnUavRemoval(unitAttributeVisual)
    if (unitAttributeVisual == ATTRIBUTE_VISUAL_UNWAVERING_POWER) then
        if self.hasImmunity then
            self.hasImmunity = false
            self:ResetColors()
        end
        return
    end
    if (unitAttributeVisual == ATTRIBUTE_VISUAL_POWER_SHIELDING and not self.hasImmunity) then
        if self.hasShield then
            self.hasShield = false
            self:ResetColors()
        end
    end
end

function ABB_BossBar:ResetColors()
    self:SetFillColor(HP_COLOR_END)
end

function ABB_BossBar:ApplyAnchors()
    self.control:ClearAnchors()
    if self.previousBar ~= nil then
        self.previousBar.nextBar = self
        self.control:SetAnchor(TOP, self.previousBar.control, BOTTOM, 0, BOSS_GAP)
    else
        self.control:SetAnchor(TOP, self.parent, BOTTOM)
    end
end

function ABB_BossBar:ApplyStyle()
    -- A single explicit rectangle for both gamepad and keyboard; never reapply ESO compass templates.
    self.control:SetHeight(BOSS_HEIGHT)
    local bg=GetControl(self.control,"RectBackground")
    bg:SetCenterColor(.09,.09,.09,1)
    bg:SetEdgeColor(1,0,0,1)
    bg:SetEdgeTexture(nil,1,1,1)
    self:UpdateWidth()
    if self.lastMax>0 then self:SetHealthFill(self.lastHealth,self.lastMax,true) end
    self:ResetColors()
end

function ABB_BossBar:UpdateWidth()
    local width=getWidth()
    if width and width>0 and math.abs(self.control:GetWidth()-width)>0.1 then
        self.control:SetWidth(width)
        self.nameText:SetWidth(width*.29)
        self.mechText:SetWidth(width*.38)
        self.healthText:SetWidth(width*.29)
        if self.lastMax and self.lastMax>0 then self:SetHealthFill(self.lastHealth,self.lastMax,true) end
        for percent,line in pairs(self.lines or {}) do
            local x=(width-2)*percent/100
            line:ClearAnchors()
            line:SetAnchor(TOPLEFT,self.healthBar,TOPLEFT,x,0)
            line:SetAnchor(BOTTOMRIGHT,self.healthBar,TOPLEFT,x,BOSS_HEIGHT-2)
        end
    end
end

function ABB_BossBar:Show()
    self.control:SetHidden(false)
end

function ABB_BossBar:Hide(dueToDespawn)
    if (dueToDespawn) and (not DoesUnitExist(self.unitTag)) then AlternativeBossBars.setCombinedBarVisible(self.unitTag, false) end
    self.control:SetHidden(true)
    self:ClearHealth()
    self.hasShield = false
    self.hasImmunity = false
    self:ResetColors()
    -- Other boss slots have independent visibility.
end








local combinedVisibleTags = {}
local combinedBossBar = ABB_BossBar:Subclass()
function combinedBossBar:New(bossTag, topLevelCtrl, prevBossBar)
    local bar = ZO_Object.New(self)
    ABB_BossBar.Initialize(bar, bossTag, topLevelCtrl, prevBossBar, true)
    bar:Initialize()
    return bar
end


function combinedBossBar:Initialize()
    self.unitTags = {}

    self.bossHealthsCurrent = {}
    self.bossHealthsMax = {}


    local function onCombinedPowerUpdate(unitTag, powerPoolIndex, powerType, powerPool, powerPoolMax)
        self:OnPowerUpdate(unitTag, powerPool, powerPoolMax)
    end

    for i = 1, BOSS_SLOT_COUNT do
        local bossTag = bossTags[i]
        self.unitTags[#self.unitTags+1] = bossTag


    end
end

function combinedBossBar:OnPowerUpdate(unitTag,powerPool,powerPoolMax)
    if type(powerPool)~="number" or type(powerPoolMax)~="number" or powerPoolMax<=0 then return end
    self.bossHealthsCurrent[unitTag]=powerPool
    self.bossHealthsMax[unitTag]=powerPoolMax
    local health,maxHealth=0,0
    for tag in pairs(combinedVisibleTags) do
        health=health+(self.bossHealthsCurrent[tag] or 0); maxHealth=maxHealth+(self.bossHealthsMax[tag] or 0)
    end
    if self:SetHealthFill(health,maxHealth) then self:UpdateHealthText(health,maxHealth) end
end

function combinedBossBar:Refresh(force)
    self.lastTextHealth,self.lastTextMax=nil,nil
    if force then
        self:ApplyStyle()
    end

    local bossName = ""
    local displayName = ""
    for v in pairs(combinedVisibleTags) do
    	bossName = GetUnitName(v)
    	if (bossName ~= "") then
            displayName = bossName
            local potentialCombinedName = combinedBossNames[bossName] or combinedBossNames[aliases[bossName]]
            if potentialCombinedName then
                displayName = potentialCombinedName
            end
            
    		break
    	end
    end
    
    if (bossName == nil) or (bossName == "") then
    	-- TODO: hide health bar and return
    	--self:Hide()
    	return
    end


    self.bossPercentages = getBossPercentagesByName(bossName, true)
    self.percentLinePool:ReleaseAllObjects()
    self.lines = {}
    if self.bossPercentages ~= nil then
        self.lines = {}
        for i,v in pairs(self.bossPercentages) do
            self:CreateLine(i)
        end
    end
    self.nameText:SetText(displayName)
    --local health, maxHealth = ReadBossHealth(self.unitTag)
    --d("Refreshing: "..maxHealth.." from "..self.oldMax)
    --self.oldMax = maxHealth
    self.bossHealthsCurrent = {}
    self.bossHealthsMax = {}
    local lastTag
    for tag in pairs(combinedVisibleTags) do
        local hp,maxhp=ReadBossHealth(tag)
        if type(hp)=="number" and type(maxhp)=="number" and maxhp>0 then
            self.bossHealthsCurrent[tag]=hp
            self.bossHealthsMax[tag]=maxhp
            lastTag=tag
        end
    end
    if lastTag then self:OnPowerUpdate(lastTag,self.bossHealthsCurrent[lastTag],self.bossHealthsMax[lastTag]) else self:ClearHealth() end

end

function combinedBossBar:unitCreated(unitTag)
    if self.bossHealthsCurrent[unitTag] == nil then
        local unitHealth, unitMaxHealth = ReadBossHealth(unitTag)
        self:OnPowerUpdate(unitTag, unitHealth, unitMaxHealth)
    end
end


function combinedBossBar:allUnitsDestroyed()
    for i,unitTag in pairs(self.unitTags) do
        self.bossHealthsCurrent[unitTag] = nil
        self.bossHealthsMax[unitTag] = nil
    end
end












local bossBars = {}
AlternativeBossBars.totalBossBar = {}
local totalBossBar = AlternativeBossBars.totalBossBar

local function anchorOnce(control, relative, relativePoint, y)
    if not control or not relative then return end
    local valid, point, oldRelative, oldPoint, x, oldY = control:GetAnchor(0)
    if valid and point==TOP and oldRelative==relative and oldPoint==relativePoint
        and math.abs(x or 0)<0.1 and math.abs((oldY or 0)-y)<0.1
        and control:GetNumAnchors()==1 then return end
    control:ClearAnchors()
    control:SetAnchor(TOP, relative, relativePoint, 0, y)
end

local compassHidden = nil
local function ApplyBossStackLayout()
    local compass=ZO_CompassFrame
    local anchor=JHUI_CompassAnchor
    if not compass or not anchor then return end
    local container=ABB_Container
    if container then anchorOnce(container, anchor, TOP, 0) end
    local width=getWidth()
    if math.abs(anchor:GetWidth()-width)>0.1 then anchor:SetWidth(width) end
    -- Align the custom compass visual's top with the boss stack's top while
    -- keeping the native pin container at its original height.
    local compassHeight=math.max(1,compass:GetHeight())
    local visualHeight,compassOffset=compassHeight,0
    if MyUIMover.GetCompassLayout then
        visualHeight,compassOffset=MyUIMover.GetCompassLayout(compassHeight)
    end
    if math.abs(anchor:GetHeight()-visualHeight)>0.1 then anchor:SetHeight(visualHeight) end
    local last=nil
    local function append(bar)
        if not bar or not bar.control or bar.control:IsHidden() then return end
        bar:UpdateWidth()
        anchorOnce(bar.control, last or anchor, last and BOTTOM or TOP, last and BOSS_GAP or 0)
        last=bar.control
    end
    for i=1,BOSS_SLOT_COUNT do append(bossBars[bossTags[i]]) end
    append(totalBossBar)
    local active=last~=nil
    if COMPASS_FRAME_FRAGMENT and compassHidden~=active then
        COMPASS_FRAME_FRAGMENT:SetHiddenForReason("ABBar", active)
        compassHidden=active
    end
    anchorOnce(compass,anchor,TOP,compassOffset)
    if not COMPASS_FRAME_FRAGMENT then compass:SetHidden(active) end
    local target=ZO_TargetUnitFramereticleover
    if not target and UNIT_FRAMES then
        local frame=UNIT_FRAMES:GetFrame("reticleover")
        target=frame and frame.frame
    end
    anchorOnce(target,last or anchor,BOTTOM,15)
end
MyUIMover.ApplyBossStackLayout=ApplyBossStackLayout

local function InitBars(topLevelCtrl)
    local prevBossBar
    for i = 1, BOSS_SLOT_COUNT do
        local bossTag = bossTags[i]
        bossBars[bossTag] = ABB_BossBar:New(bossTag, topLevelCtrl, prevBossBar)
        prevBossBar = bossBars[bossTag]
    end
    totalBossBar = combinedBossBar:New('bossCombined', topLevelCtrl)
    AlternativeBossBars.totalBossBar = totalBossBar
end




local refreshing = false
local barsReady = false
local function RefreshAllBosses(forceReset)
    if refreshing or not barsReady then return end
    refreshing = true
    local ok,err=pcall(function()
    for i = 1, BOSS_SLOT_COUNT do
        local bossTag = bossTags[i]

        if DoesUnitExist(bossTag) and not IsUnitDead(bossTag) then
            local combined = bossBars[bossTag]:Refresh(forceReset)
            if not combined then
            	bossBars[bossTag]:Show()
            end
        else
            
            bossBars[bossTag]:Hide(true)
            AlternativeBossBars.setCombinedBarVisible(bossTag,false)
            -- Continue checking later boss slots even if this slot is empty.
        end


    end

    if totalBossBar and not totalBossBar.control:IsHidden() then totalBossBar:Refresh(forceReset) end
    ApplyBossStackLayout()
    end)
    refreshing = false
    if not ok and d then d("JH UI boss refresh: "..tostring(err)) end
end
AlternativeBossBars.RefreshAllBosses = RefreshAllBosses


local hiddenBar = true
local function setCombinedBarVisible(unitTag, visible)
	if visible then
		combinedVisibleTags[unitTag] = true
        -- Health is read from the unit directly by the polling update.
	else
		combinedVisibleTags[unitTag] = nil
	end

    --d("Visible:")
    --for i,v in pairs(combinedVisibleTags) do
    --    d(i)
    --end
	if ZO_IsTableEmpty(combinedVisibleTags) then
		-- set hidden
		if hiddenBar == false then
            hiddenBar = true
			totalBossBar:Hide()
			RefreshAllBosses()
			totalBossBar:Refresh()
            totalBossBar:allUnitsDestroyed()
            --hiddenBar = true
		end
	else
		if hiddenBar == true then
            hiddenBar = false
			totalBossBar:Show()
			--RefreshAllBosses()
			totalBossBar:Refresh()
		end
		-- set visible
	end
    if not refreshing then ApplyBossStackLayout() end
end
AlternativeBossBars.setCombinedBarVisible = setCombinedBarVisible


-- Compare the fixed slot-name snapshot directly instead of building a table
-- and concatenating strings ten times a second, even outside combat.
local lastBossNames={}
local haveSignature=false
local function PollBossHealth()
    if not barsReady or refreshing then return end
    local changed=not haveSignature
    for i=1,BOSS_SLOT_COUNT do
        local tag=bossTags[i]
        local name=DoesUnitExist(tag) and not IsUnitDead(tag) and (GetUnitName(tag) or "") or false
        if lastBossNames[i]~=name then
            lastBossNames[i]=name
            changed=true
        end
    end
    if changed then
        haveSignature=true
        for tag,e in pairs(healthEvents) do if not DoesUnitExist(tag) or e.name~=GetUnitName(tag) then healthEvents[tag]=nil end end
        RefreshAllBosses()
    end
    for i=1,BOSS_SLOT_COUNT do
        local tag=bossTags[i]
        local bar=bossBars[tag]
        if bar and not bar.control:IsHidden() then
            local hp,maxhp=ReadBossHealth(tag)
            if type(hp)=="number" and type(maxhp)=="number" and maxhp>0 then
                bar:OnPowerUpdate(hp,maxhp,false)
            end
        end
    end
    if totalBossBar and not totalBossBar.control:IsHidden() then
        local hp,maxhp=0,0
        for tag in pairs(combinedVisibleTags) do
            if DoesUnitExist(tag) then
                local h,m=ReadBossHealth(tag)
                if type(h)=="number" and type(m)=="number" and m>0 then
                    totalBossBar.bossHealthsCurrent[tag]=h
                    totalBossBar.bossHealthsMax[tag]=m
                    hp=hp+h
                    maxhp=maxhp+m
                else
                    totalBossBar.bossHealthsCurrent[tag]=nil
                    totalBossBar.bossHealthsMax[tag]=nil
                end
            end
        end
        if maxhp>0 then
            totalBossBar:SetHealthFill(hp,maxhp)
            totalBossBar:UpdateHealthText(hp,maxhp)
        end
    end
end




ABB_FakeGloss = ZO_Object:Subclass()
function ABB_FakeGloss:New()
    return ZO_Object.New(self)
end
function ABB_FakeGloss:SetMinMax() end
function ABB_FakeGloss:SetValue() end

-------------------------------------
--Settings Menu--
-------------------------------------
function MyUI_GetBossBarOptions()
    if not SETTINGS then return {} end
    return {
        {
            type = "dropdown",
            name = "Health Bar Number Format",
            choices = HEALTH_FORMAT_CHOICES,
            getFunc = function() return SETTINGS.JHUIHealthMode or "Number and Percent" end,
            setFunc = function(newValue)
                for _,choice in ipairs(HEALTH_FORMAT_CHOICES) do
                    if choice==newValue then SETTINGS.JHUIHealthMode=choice; SETTINGS.HealthFormat=HEALTH_FORMAT_API[choice]; break end
                end
                RefreshAllBosses()
                PollBossHealth()
            end,
        },
        {
            type = "checkbox",
            name = "Show Default Percent Lines (75%, 50%, 25%)",
            getFunc = function() return SETTINGS.SHOW_DEFAULTS end,
            setFunc = function(newValue)
                SETTINGS.SHOW_DEFAULTS = newValue
                RefreshAllBosses()
            end,
        },
        {
            type = "slider",
            name = 'Number of %, BEFORE showing alert icon',
            min = 0,
            max = 5,
            step = 1,
            getFunc = function() return SETTINGS.NOTIFY_BEFORE_PERCENT end,
            setFunc = function(newValue)
                SETTINGS.NOTIFY_BEFORE_PERCENT = zo_round(newValue)
                RefreshAllBosses()
            end,
        },
    }
end

function ABB_Initialize(topLevelCtrl)

    local function OnAddOnLoaded()
        if MyUIMover.Vars then

            SETTINGS = ZO_SavedVars:NewAccountWide("AltBossBarSavedVariables", SV_VER, nil, {
                SHOW_DEFAULTS = false,
                NOTIFY_BEFORE_PERCENT = 2,
                HealthFormat = RESOURCE_NUMBERS_SETTING_NUMBER_AND_PERCENT,
                JHUIHealthMode = "Number and Percent",
            })



            if COMPASS_FRAME and COMPASS_FRAME.SetBossBarHiddenForReason then COMPASS_FRAME:SetBossBarHiddenForReason('modded', true) end
            local fragment = ZO_SimpleSceneFragment:New(topLevelCtrl)
            if HUD_SCENE then HUD_SCENE:AddFragment(fragment) end
            if HUD_UI_SCENE then HUD_UI_SCENE:AddFragment(fragment) end

            local compass=ZO_CompassFrame
            if compass and not JHUI_CompassAnchor then
                local anchor=WINDOW_MANAGER:CreateControl("JHUI_CompassAnchor",GuiRoot,CT_CONTROL)
                anchor:SetDimensions(getWidth(),math.max(1,compass:GetHeight()))
                local x,y=compass:GetCenter()
                local gx,gy=GuiRoot:GetCenter()
                anchor:SetAnchor(CENTER,GuiRoot,CENTER,(x or gx)-gx,(y or gy)-gy)
                MyUIMover.Vars.JHUI_CompassAnchor=MyUIMover.Vars.JHUI_CompassAnchor or MyUIMover.Vars.ZO_CompassFrame
            end
            if not SETTINGS.JHUI19FormatMigrated then
                -- Previous versions could silently compare nil enum values and hide HP. Restore visible M0R default once.
                SETTINGS.JHUIHealthMode="Number and Percent"
                SETTINGS.HealthFormat=HEALTH_FORMAT_API[SETTINGS.JHUIHealthMode]
                SETTINGS.JHUI19FormatMigrated=true
            end
            InitBars(topLevelCtrl)
            barsReady = true
            topLevelCtrl:RegisterForEvent(EVENT_BOSSES_CHANGED, function(_, forceReset) RefreshAllBosses(forceReset) end)
            topLevelCtrl:RegisterForEvent(EVENT_PLAYER_ACTIVATED, function() RefreshAllBosses() end)
            topLevelCtrl:RegisterForEvent(EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function() RefreshAllBosses(true) end)

            if EVENT_POWER_UPDATE then
                EVENT_MANAGER:RegisterForEvent(NAME.."_Health",EVENT_POWER_UPDATE,function(_,tag,_,powerType,h,m,eff)
                    if type(tag)~="string" or not tag:match("^boss%d+$") then return end
                    local healthType=false
                    for _,v in ipairs(HEALTH_TYPES) do if powerType==v then healthType=true;break end end
                    if not healthType then return end
                    h,m,eff=tonumber(h),tonumber(m),tonumber(eff)
                    if not h or not m or m<=0 then return end
                    local entry=healthEvents[tag]
                    if not entry then entry={};healthEvents[tag]=entry end
                    entry.hp,entry.max,entry.name,entry.at=h,m,GetUnitName(tag),GetGameTimeMilliseconds()
                    local bar=bossBars[tag]
                    if bar and not bar.control:IsHidden() then bar:OnPowerUpdate(h,m,false) end
                    if combinedVisibleTags[tag] and totalBossBar and not totalBossBar.control:IsHidden() then totalBossBar:OnPowerUpdate(tag,h,m) end
                end)
            end
            RefreshAllBosses()
            EVENT_MANAGER:RegisterForUpdate("JHUI_BossHealthPoll",100,PollBossHealth)
        end
    end

    MyUIMover.Register(OnAddOnLoaded)
end


--AlternativeBossBars = bossBars
AlternativeBossBars.bossBars = bossBars