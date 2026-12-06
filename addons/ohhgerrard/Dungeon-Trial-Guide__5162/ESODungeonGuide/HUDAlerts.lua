-- Theme-independent combat detection; the small banner is only a presentation.
-- Factual ability mappings and limitations: docs/HUD-ALERTS.md.
local G=ESODungeonGuide
local wm=WINDOW_MANAGER
local function now() return GetFrameTimeMilliseconds() end
local function clean(s) return (s or ""):gsub("%^[%a]+",""):gsub("|c%x%x%x%x%x%x",""):gsub("|r","") end
G.hudRules={
    [47587]={instance="the-banished-cells-i",boss="Shadowrend",spell="Tail Smite",action="BLOCK",duration=3000},
    [33189]={instance="the-banished-cells-i",boss="High Kinlord Rilis",spell="Crushing Blow",action="BLOCK",duration=2000},
    [18840]={instance="the-banished-cells-i",boss="High Kinlord Rilis",spell="Soul Blast",action="BLOCK",duration=750},
    [27826]={instance="the-banished-cells-ii",boss="Keeper Voranil",spell="Crushing Blow",action="BLOCK",duration=2000},
    [28750]={instance="the-banished-cells-ii",boss="Keeper Voranil",spell="Essence Siphon",action="BLOCK",duration=1750},
    [16834]={instance="elden-hollow-i",boss="Akash gra-Mal",spell="Executioner's Strike",action="BLOCK",duration=2000},
    [15999]={instance="elden-hollow-i",boss="Akash gra-Mal",spell="Leaping Strike",action="BLOCK",duration=750},
    [25034]={instance="city-of-ash-i",boss="Golor the Banekin Handler",spell="Crushing Blow",action="BLOCK",duration=2000},
    [34607]={instance="city-of-ash-i",boss="Warden of the Shrine",spell="Measured Uppercut",action="BLOCK",duration=1500},
    [90876]={instance="halls-of-fabrication",boss="Pinnacle Factotum",spell="Direct Current",action="INTERRUPT"},
    [105380]={instance="cloudrest",boss="Relequen",spell="Direct Current",action="INTERRUPT",minimum=2000,portal=true},
    [106405]={instance="cloudrest",boss="Galenwe",spell="Glacial Spikes",action="INTERRUPT",portal=true},
    [146314]={instance="the-cauldron",boss="Taskmaster Viccia",spell="Execute",action="INTERRUPT"},
    [156509]={instance="the-dread-cellar",boss="Scorion Broodlord",spell="Deluge of Pain",action="INTERRUPT"},
    [157573]={instance="red-petal-bastion",boss="Watcher",spell="Dire Gaze",action="INTERRUPT"},
}

function G:CreateHUDAlert()
    if self.hudAlert then return end
    local c=wm:CreateTopLevelWindow("ESODungeonGuideHUDAlert");self.hudAlert=c
    c:SetDimensions(460,76);c:SetClampedToScreen(true);c:SetMovable(true);c:SetMouseEnabled(false)
    self:RestoreHUDPosition()
    c.bg=wm:CreateControl(nil,c,CT_BACKDROP);c.bg:SetAnchorFill();c.bg:SetEdgeTexture("",1,1,2)
    c.art=wm:CreateControl(nil,c,CT_TEXTURE);c.art:SetAnchorFill();c.art:SetMouseEnabled(false)
    -- Deliberately independent of guide font/color registries.
    local function text(y,font)
        local t=wm:CreateControl(nil,c,CT_LABEL);t:SetAnchor(TOPLEFT,c,TOPLEFT,14,y)
        t:SetDimensions(432,26);t:SetFont(font);t:SetMaxLineCount(1)
        t:SetHorizontalAlignment(TEXT_ALIGN_CENTER);t:SetMouseEnabled(false);return t
    end
    c.casting=text(10,"$(BOLD_FONT)|$(KB_16)")
    c.action=text(36,"$(BOLD_FONT)|$(KB_20)")
    c.drag=wm:CreateControl(nil,c,CT_CONTROL);c.drag:SetAnchorFill();c.drag:SetMouseEnabled(false)
    c.drag:SetHandler("OnMouseDown",function(_,button) if self.hudPositioning and button==MOUSE_BUTTON_INDEX_LEFT then c:StartMoving() end end)
    c.drag:SetHandler("OnMouseUp",function() c:StopMovingOrResizing() end)
    c:SetHandler("OnMoveStop",function()
        self.saved.hudAlerts.x,self.saved.hudAlerts.y=c:GetLeft(),c:GetTop()
    end)
    c:SetHidden(true)
end

function G:RestoreHUDPosition()
    local c=self.hudAlert;if not c then return end
    local s=self.saved.hudAlerts;c:ClearAnchors()
    if type(s.x)=="number" and type(s.y)=="number" then c:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,s.x,s.y)
    else c:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,(GuiRoot:GetWidth()-460)/2,GuiRoot:GetHeight()*.24) end
end

function G:RenderHUDAlert()
    local c=self.hudAlert;if not c then return end
    local chosen,count=nil,0
    for _,cast in pairs(self.hudCasts or {}) do
        count=count+1
        if not chosen or (cast.action=="INTERRUPT" and chosen.action~="INTERRUPT") or
            (cast.action==chosen.action and cast.expires<chosen.expires) then chosen=cast end
    end
    if self.hudPreview then chosen=self.hudPreview;count=1 end
    local visible=chosen~=nil
    if c.hudVisible~=visible then c:SetHidden(not visible);c.hudVisible=visible end
    local movable=self.hudPositioning==true
    if c.hudMovable~=movable then
        c:SetMouseEnabled(movable);c.drag:SetMouseEnabled(movable);c.hudMovable=movable
    end
    if not chosen then return end
    local styled=self.saved.theme.ui=="Blizz"
    local accent=styled and {.88,.67,.28} or self.saved.theme.accent
    c.bg:SetCenterColor(.035,.043,.055,.96);c.bg:SetEdgeColor(accent[1],accent[2],accent[3],1)
    c.art:SetHidden(not styled)
    c.art:SetTexture("ESODungeonGuide/Textures/Blizz/section.dds")
    c.art:SetTextureCoords(.14,.99,.13,.99)
    c.casting:SetColor(styled and .07 or .95,styled and .04 or .93,styled and .02 or .87,1)
    c.action:SetColor(styled and .12 or 1,styled and .025 or .74,styled and .01 or .3,1)
    local heading=chosen.native and "ESO combat cue" or (chosen.boss.." is casting "..chosen.spell)
    c.casting:SetText((chosen.preview and "PREVIEW / " or "")..heading)
    -- Long names remain one line; reduce font rather than enlarge the HUD banner.
    c.casting:SetFont("$(BOLD_FONT)|$(KB_16)")
    if c.casting:WasTruncated() then c.casting:SetFont("$(BOLD_FONT)|$(KB_13)") end
    local action=chosen.action=="BLOCK" and (chosen.personal and "BLOCK NOW" or "TARGETED PLAYER: BLOCK NOW") or "INTERRUPT NOW"
    if self.hudPositioning then action="DRAG TO MOVE  /  POSITION SAVES AUTOMATICALLY";c.action:SetFont("$(BOLD_FONT)|$(KB_14)")
    else c.action:SetFont("$(BOLD_FONT)|$(KB_20)") end
    c.action:SetText(action..(count>1 and ("  +"..(count-1)) or ""))
end

function G:ClearHUDAlerts()
    self.hudCasts={};self.hudPreview=nil;self.hudPositioning=false
    EVENT_MANAGER:UnregisterForUpdate(self.name.."HUDExpiry")
    self:RenderHUDAlert()
end

function G:TickHUDAlerts()
    local time=now()
    if self.hudPreview then
        if self:GroupInCombat() or self.hudPreview.expires<=time then
            self.hudPreview=nil;self.hudPositioning=false
            if self.settingsOpen and self.scene:IsShowing() and not self:GroupInCombat() then self:RenderSettings() end
        end
    end
    if not self.saved.hudAlerts.enabled or not self.hudInstance or IsUnitDead("player") or not self:GroupInCombat() then self.hudCasts={} end
    for key,cast in pairs(self.hudCasts) do if cast.expires<=time then self.hudCasts[key]=nil end end
    self:RenderHUDAlert()
    if not next(self.hudCasts) and not self.hudPreview then EVENT_MANAGER:UnregisterForUpdate(self.name.."HUDExpiry") end
end

function G:StartHUDTicker()
    EVENT_MANAGER:RegisterForUpdate(self.name.."HUDExpiry",50,function() self:TickHUDAlerts() end)
end

function G:PreviewHUDAlert(positioning,action)
    if self:GroupInCombat() then return end
    self.hudPositioning=positioning==true
    self.hudPreview={boss="Shadowrend",spell="Tail Smite",action=action or "BLOCK",preview=true,
        expires=now()+(positioning and 30000 or 4000)}
    if action=="INTERRUPT" then self.hudPreview.boss="Relequen";self.hudPreview.spell="Direct Current" end
    if self.settingsWindow then self.settingsWindow:SetHidden(true) end
    self:RenderHUDAlert();self:StartHUDTicker()
end

function G:OnHUDCombat(_,result,isError,abilityName,_,_,sourceName,sourceType,_,targetType,hitValue,_,_,_,sourceId,targetId,abilityId)
    if isError then return end
    if result==ACTION_RESULT_INTERRUPT or result==ACTION_RESULT_DIED or result==ACTION_RESULT_DIED_XP then
        if targetId and targetId~=0 then
            for key,cast in pairs(self.hudCasts) do if cast.sourceId==targetId then self.hudCasts[key]=nil end end
        end
        self:RenderHUDAlert();return
    end
    local rule=self.hudRules[abilityId]
    if not rule or rule.instance~=self.hudInstance then return end
    local key=tostring(sourceId and sourceId~=0 and sourceId or clean(sourceName))..":"..abilityId
    if result==ACTION_RESULT_EFFECT_FADED then self.hudCasts[key]=nil;self:RenderHUDAlert();return end
    if result~=ACTION_RESULT_BEGIN or not self.saved.hudAlerts.enabled or IsUnitDead("player") or not self:GroupInCombat() then return end
    if sourceType==COMBAT_UNIT_TYPE_PLAYER or sourceType==COMBAT_UNIT_TYPE_GROUP or
        (COMBAT_UNIT_TYPE_PLAYER_PET and sourceType==COMBAT_UNIT_TYPE_PLAYER_PET) or
        (COMBAT_UNIT_TYPE_GROUP_PET and sourceType==COMBAT_UNIT_TYPE_GROUP_PET) then return end
    if rule.portal and next(self.hudPortalEffects) then return end
    if rule.minimum and (tonumber(hitValue) or 0)<rule.minimum then return end
    local duration=tonumber(hitValue) or 0
    if duration<=0 then duration=rule.duration or 0 end
    if duration<=0 or duration>60000 then return end -- No invented lifetime for an unknown cast.
    local old=self.hudCasts[key]
    if old and old.expires>now() then return end -- Multi-target events must not extend a cast.
    local count=0;for _ in pairs(self.hudCasts) do count=count+1 end
    if count>=8 then return end
    self.hudPreview=nil;self.hudPositioning=false
    self.hudCasts[key]={sourceId=sourceId,boss=clean(sourceName)~="" and clean(sourceName) or rule.boss,
        spell=rule.spell,action=rule.action,personal=targetType==COMBAT_UNIT_TYPE_PLAYER,expires=now()+duration}
    self:RenderHUDAlert();self:StartHUDTicker()
end

function G:SyncHUDAlerts(instance)
    local id=self.saved.hudAlerts.enabled and instance and instance.id or nil
    if id==self.hudInstance then return end
    for _,name in ipairs(self.hudListeners or {}) do EVENT_MANAGER:UnregisterForEvent(name,EVENT_COMBAT_EVENT) end
    self.hudListeners={};self.hudInstance=id;self.hudPortalEffects={};self:ClearHUDAlerts()
    if not id then return end
    local function listen(suffix,ability,result)
        local name=self.name.."HUD"..suffix;self.hudListeners[#self.hudListeners+1]=name
        EVENT_MANAGER:RegisterForEvent(name,EVENT_COMBAT_EVENT,function(...) self:OnHUDCombat(...) end)
        if ability then EVENT_MANAGER:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_ABILITY_ID,ability) end
        if result then EVENT_MANAGER:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_COMBAT_RESULT,result) end
    end
    for ability,rule in pairs(self.hudRules) do if rule.instance==id then listen(tostring(ability),ability) end end
    for _,result in ipairs({ACTION_RESULT_INTERRUPT,ACTION_RESULT_DIED,ACTION_RESULT_DIED_XP}) do listen("Stop"..result,nil,result) end
end

function G:InitHUDAlerts()
    self.hudCasts={};self.hudPortalEffects={};self.hudListeners={};self:CreateHUDAlert()
    EVENT_MANAGER:RegisterForEvent(self.name.."HUDTip",EVENT_DISPLAY_ACTIVE_COMBAT_TIP,function(_,tipId)
        if not self.hudInstance or not self.saved.hudAlerts.enabled or not self:GroupInCombat() or IsUnitDead("player") then return end
        local name=G.Normalize(GetActiveCombatTipInfo(tipId))
        local action=name=="block" and "BLOCK" or name=="interrupt" and "INTERRUPT" or nil
        if not action or next(self.hudCasts) then return end
        self.hudCasts["tip:"..tipId]={native=true,personal=true,action=action,expires=now()+8000}
        self:RenderHUDAlert();self:StartHUDTicker()
    end)
    EVENT_MANAGER:RegisterForEvent(self.name.."HUDTip",EVENT_REMOVE_ACTIVE_COMBAT_TIP,function(_,tipId)
        self.hudCasts["tip:"..tipId]=nil;self:RenderHUDAlert()
    end)
    EVENT_MANAGER:RegisterForEvent(self.name.."HUDPortal",EVENT_EFFECT_CHANGED,function(_,change,_,_,tag,_,_,_,_,_,_,_,_,_,_,ability)
        if self.hudInstance~="cloudrest" or (ability~=108045 and ability~=104620) or not AreUnitsEqual(tag,"player") then return end
        self.hudPortalEffects[ability]=change~=EFFECT_RESULT_FADED and true or nil
        if next(self.hudPortalEffects) then self:ClearHUDAlerts() end
    end)
    EVENT_MANAGER:AddFilterForEvent(self.name.."HUDPortal",EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
end
