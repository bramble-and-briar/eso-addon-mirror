local A=CZDangerAlert
local E=EVENT_MANAGER
local WM=WINDOW_MANAGER
local path="CZDangerAlert/art/"
local damageResults={ACTION_RESULT_DAMAGE,ACTION_RESULT_CRITICAL_DAMAGE,ACTION_RESULT_BLOCKED_DAMAGE,
    ACTION_RESULT_DAMAGE_SHIELDED,ACTION_RESULT_ABSORBED,ACTION_RESULT_PRECISE_DAMAGE,
    ACTION_RESULT_WRECKING_DAMAGE}
local ccResults={ACTION_RESULT_STUNNED,ACTION_RESULT_FEARED,ACTION_RESULT_KNOCKBACK,
    ACTION_RESULT_ROOTED,ACTION_RESULT_SNARED,ACTION_RESULT_SILENCED,ACTION_RESULT_DISORIENTED,
    ACTION_RESULT_OFFBALANCE,ACTION_RESULT_STAGGERED,ACTION_RESULT_CHARMED,ACTION_RESULT_DISARMED,
    ACTION_RESULT_PACIFIED,ACTION_RESULT_LEVITATED}
local ccTypes={}
for _,v in ipairs({ABILITY_TYPE_STUN,ABILITY_TYPE_FEAR,ABILITY_TYPE_KNOCKBACK,
    ABILITY_TYPE_SNARE,ABILITY_TYPE_SILENCE,ABILITY_TYPE_DISORIENT,
    ABILITY_TYPE_OFFBALANCE,ABILITY_TYPE_DISARM,ABILITY_TYPE_PACIFY,ABILITY_TYPE_LEVITATE}) do ccTypes[v]=true end
local function pvp()
    local duel=GetDuelInfo()
    return IsPlayerInAvAWorld() or IsActiveWorldBattleground() or IsInCyrodiil() or IsInImperialCity()
        or duel==DUEL_STATE_DUELING or duel==DUEL_STATE_DUEL_TERMINATING
end
local function normalized(name) return zo_strformat("<<1>>",name or "") end
local function hud()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end
local function inInstance()
    return IsUnitInDungeon("player") or IsInstanceEndlessDungeon()
end
local function gameplay()
    return IsPlayerActivated() and not pvp() and not IsUnitDead("player") and hud()
        and (A.sv.outside or inInstance())
end
local function rankFor(name)
    local n=normalized(name)
    if n=="" then return "unknown" end
    local function matches(tag)
        return DoesUnitExist(tag) and (normalized(GetRawUnitName(tag))==n or normalized(GetUnitName(tag))==n)
    end
    if matches("player") then return nil end
    for i=1,MAX_BOSSES do
        local tag="boss"..i
        if matches(tag) and not IsUnitPlayer(tag) then return "boss" end
    end
    local tag="reticleover"
    if matches(tag) then
        if IsUnitPlayer(tag) or not IsUnitAttackable(tag) then return nil end
        local difficulty=GetUnitDifficulty(tag)
        if difficulty==MONSTER_DIFFICULTY_HARD or difficulty==MONSTER_DIFFICULTY_DEADLY then return "elite" end
        if difficulty==MONSTER_DIFFICULTY_NORMAL or difficulty==MONSTER_DIFFICULTY_EASY then return "mob" end
    end
    return "unknown"
end
local function kindFor(slot)
    if slot==ACTION_SLOT_TYPE_LIGHT_ATTACK then return "light" end
    if slot==ACTION_SLOT_TYPE_HEAVY_ATTACK then return "heavy" end
    if slot==ACTION_SLOT_TYPE_NORMAL_ABILITY or slot==ACTION_SLOT_TYPE_ULTIMATE then return "skill" end
    return "unknown" -- WEAPON_ATTACK / OTHER are not reliable light/heavy indicators.
end
A.rankFor=rankFor
A.kindFor=kindFor
A.isPvP=pvp
local function count(key)
    local stats=A.stats
    stats[key]=(stats[key] or 0)+1
end
local function setVisual(t)
    local m=A.motion(t,A.sv.duration/1000)
    if not m then A:hide();return end
    local size=A.sv.size
    local alpha=A.sv.opacity/100
    local function layer(tex,scale,opacity)
        tex:SetDimensions(size*scale,size*scale)
        tex:SetAlpha(alpha*opacity)
    end
    layer(A.haze,m.hazeScale,m.hazeAlpha)
    layer(A.echo,m.echoScale,m.echoAlpha)
    layer(A.glow,m.glowScale,m.glowAlpha)
    layer(A.glyph,m.scale,m.alpha)
    layer(A.flare,m.scale,m.flareAlpha)
end
function A:hide()
    self.start=nil
    self.previewing=false
    self.root:SetHandler("OnUpdate",nil)
    self.root:SetHidden(true)
end
function A:reposition()
    local anchor,x,y,mode=A.Position.anchor()
    self.lastPosition=mode
    if not anchor then
        -- Keep the animation clock running; show again if the head returns
        -- on-screen. Set alpha zero instead of hiding the OnUpdate owner.
        self.root:SetAlpha(0)
        return false
    end
    self.root:SetAlpha(1)
    if self.anchorPoint~=anchor or self.anchorX~=x or self.anchorY~=y then
        self.root:ClearAnchors()
        self.root:SetAnchor(CENTER,GuiRoot,anchor,x,y)
        self.anchorPoint,self.anchorX,self.anchorY=anchor,x,y
    end
    return true
end
function A:show(preview)
    if not preview and not gameplay() then return false end
    local now=GetFrameTimeMilliseconds()
    if not preview and self.last and now-self.last<self.sv.cooldown then count("cooldown");return false end
    if not preview then self.last=now end
    self.previewing=preview
    self.start=GetFrameTimeSeconds()
    self:reposition()
    self.root:SetHidden(false)
    setVisual(0)
    self.root:SetHandler("OnUpdate",function()
        if not self.previewing and (not self.sv.enabled or not gameplay()) then self:hide();return end
        -- The character participates in camera motion, so reproject every
        -- rendered frame, even as the animation itself fades. No idle polling.
        self:reposition()
        setVisual(GetFrameTimeSeconds()-self.start)
    end)
    return true
end
function A:createUI()
    local root=WM:CreateTopLevelWindow(self.name.."Window")
    root:SetDimensions(1,1);root:SetClampedToScreen(false)
    root:SetMouseEnabled(false);root:SetMovable(false)
    root:SetDrawLayer(DL_OVERLAY);root:SetDrawTier(DT_HIGH)
    self.root=root
    for i,n in ipairs({"haze","echo","glow","glyph","flare"}) do
        local tex=WM:CreateControl(self.name..n,root,CT_TEXTURE)
        local file=n=="glow" and "bloom" or n
        tex:SetAnchor(CENTER,root,CENTER,0,0);tex:SetTexture(path..file..".dds")
        tex:SetDrawLevel(i);tex:SetMouseEnabled(false)
        self[n]=tex
    end
    self:reposition();self:hide()
end
-- Registration filters are on the native event manager. Confirmed self-target
-- only; PvP/duels completely suppressed, and other player's actions never inferred.
local function sourceRank(sourceType,name)
    -- ESO classifies ordinary NPC/monster events as NONE, not OTHER (which
    -- can also identify another player). Do not treat NONE as "no attacker".
    -- Only allow OTHER when a visible tag positively identifies an NPC.
    if sourceType~=COMBAT_UNIT_TYPE_NONE and sourceType~=COMBAT_UNIT_TYPE_OTHER then return nil end
    local rank=rankFor(name)
    if not rank then return nil end
    if sourceType==COMBAT_UNIT_TYPE_OTHER and rank=="unknown" then return nil end
    return rank
end
A.sourceRank=sourceRank
local function valid(id) return type(id)=="number" and id>0 end
local function recentKey(id) return tostring(id) end
local function remember(id,rank,kind)
    if not valid(id) then return end
    -- Fixed-size short-lived context for the exact ability ID only.
    A.recent[recentKey(id)]={rank=rank,kind=kind,time=GetFrameTimeMilliseconds()}
    A.recentCount=A.recentCount+1
    if A.recentCount>=128 then
        local now=GetFrameTimeMilliseconds()
        for k,v in pairs(A.recent) do if now-v.time>900 then A.recent[k]=nil end end
        local count=0;for _ in pairs(A.recent) do count=count+1 end
        if count>128 then A.recent={} end
        A.recentCount=0
    end
end
local function context(id)
    local c=A.recent[recentKey(id)]
    if c and GetFrameTimeMilliseconds()-c.time<=900 then return c end
end
local function onBegin(_,_,_,_,_,slot,sourceName,sourceType,_,_,_,_,_,_,sourceId,_,id)
    if not A.sv.enabled or not gameplay() then return end
    count("begin")
    A.lastRaw="type="..tostring(sourceType).." slot="..tostring(slot).." sourceId="..tostring(sourceId)..
        " namePresent="..tostring(type(sourceName)=="string" and sourceName~="").." ability="..tostring(id)
    if not valid(id) then count("invalid");return end
    local rank=sourceRank(sourceType,sourceName)
    if not rank then count("source");return end
    local kind=kindFor(slot)
    local evidence=A.evidence(A.sv,id)
    A.lastCast="id="..id.." "..rank.."/"..kind.." effect="..evidence
    -- An unknown-rank NPC may lack a current target tag. A public weapon
    -- attack or earlier confirmed harmful ability ID is sufficient in broad
    -- mode. A named NPC in combat can also begin a normal skill aimed at the
    -- player; other unclassified events remain excluded until learned.
    if rank=="unknown" and evidence==0 then
        local weapon=kind=="light" or kind=="heavy" or slot==ACTION_SLOT_TYPE_WEAPON_ATTACK
        local npcCast=sourceType==COMBAT_UNIT_TYPE_NONE and type(sourceId)=="number" and sourceId>0
            and type(sourceName)=="string" and sourceName~="" and IsUnitInCombat("player")
        if not weapon and not npcCast then count("unidentified");return end
    end
    remember(id,rank,kind)
    if not A.allowed(A.sv,rank,kind,evidence) then count("filtered");return end
    if A:show(false) then
        count("pre")
        local c=context(id);if c then c.warned=true end
    end
end
local function onImpact(level,_,_,_,_,_,slot,sourceName,sourceType,_,_,_,_,_,_,_,_,id)
    if not A.sv.enabled or not gameplay() or not valid(id) then return end
    local rank=sourceRank(sourceType,sourceName);if not rank then return end
    count(level==3 and "cc" or "hit")
    local kind=kindFor(slot)
    local c=context(id)
    if c then
        if rank=="unknown" then rank=c.rank end
        if kind=="unknown" then kind=c.kind end
    end
    local warned=c and c.warned
    remember(id,rank,kind)
    local nowContext=A.recent[recentKey(id)]
    if nowContext then nowContext.warned=warned end
    A.record(A.sv,id,level)
    if not warned and A.sv.impact and A.allowed(A.sv,rank,kind,level) and A:show(false) then
        count("impact")
        if nowContext then nowContext.warned=true end
    end
end
local function onEffect(_,change,_,_,_,_,_,_,_,_,effectType,abilityType,_,_,_,id,sourceType)
    if change~=EFFECT_RESULT_GAINED or effectType~=BUFF_EFFECT_TYPE_DEBUFF or sourceType~=COMBAT_UNIT_TYPE_NONE
        or not A.sv.enabled or not gameplay() or not valid(id) then return end
    count("debuff")
    local level=ccTypes[abilityType] and 3 or 2
    -- The debuff itself was actually applied to the player, so its exact ID
    -- is valid evidence even if there was no matching cast-start event.
    -- Never associate it with a different cast/ability ID.
    A.record(A.sv,id,level)
    local c=context(id)
    if A.sv.impact and not (c and c.warned) and A.allowed(A.sv,c and c.rank or "unknown",c and c.kind or "unknown",level)
        and A:show(false) then count("impact");if c then c.warned=true end end
end
local function onNativeTip(_,id)
    if not A.sv.enabled or not gameplay() then return end
    count("tips")
    A.lastTip=id
    -- Native active combat tip 1 is the block/incoming heavy cue; its API
    -- supplies no attacker or ability ID, so never claim CC or a rank.
    -- Use only when negative-effect filter is explicitly OFF and the
    -- unknown-rank heavy-attack switch is enabled.
    if id~=1 then return end
    count("heavyTips")
    if not A.sv.nativeHeavy or not A.allowed(A.sv,"unknown","heavy",0) then count("tipFiltered");return end
    if A:show(false) then count("preTip") end
end
function A:register()
    if self.registered then return end
    self.registered=true
    self.eventNames={}
    local function combat(key,result,callback)
        local name=A.name..key
        E:RegisterForEvent(name,EVENT_COMBAT_EVENT,callback)
        E:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER,
            REGISTER_FILTER_COMBAT_RESULT,result,REGISTER_FILTER_IS_ERROR,false)
        self.eventNames[#self.eventNames+1]=name
    end
    -- BEGIN is used by live PvE combat alert addons, but is not listed in the
    -- generated API enum dump. If unavailable, never substitute another event.
    self.beginAvailable=type(ACTION_RESULT_BEGIN)=="number"
    if self.beginAvailable then combat("Begin",ACTION_RESULT_BEGIN,onBegin) end
    if self.sv.learn or self.sv.impact then
        local seen={}
        for i,r in ipairs(damageResults) do
            if not seen[r] then
                seen[r]=true
                combat("Damage"..i,r,function(...) onImpact(1,...) end)
            end
        end
        for i,r in ipairs(ccResults) do
            if not seen[r] then
                seen[r]=true
                combat("CC"..i,r,function(...) onImpact(3,...) end)
            end
        end
        E:RegisterForEvent(self.name.."Effect",EVENT_EFFECT_CHANGED,onEffect)
        E:AddFilterForEvent(self.name.."Effect",EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
        self.effectRegistered=true
    end
    if self.sv.nativeHeavy and not self.sv.onlyDebuff then
        E:RegisterForEvent(self.name.."Tip",EVENT_DISPLAY_ACTIVE_COMBAT_TIP,onNativeTip)
        self.tipRegistered=true
    end
end
function A:unregister()
    if not self.registered then return end
    self.registered=false
    for _,name in ipairs(self.eventNames) do E:UnregisterForEvent(name,EVENT_COMBAT_EVENT) end
    if self.effectRegistered then E:UnregisterForEvent(self.name.."Effect",EVENT_EFFECT_CHANGED);self.effectRegistered=false end
    if self.tipRegistered then E:UnregisterForEvent(self.name.."Tip",EVENT_DISPLAY_ACTIVE_COMBAT_TIP);self.tipRegistered=false end
    self.recent={};self.recentCount=0;self:hide()
end
function A:refresh()
    if self.sv.enabled and IsPlayerActivated() and not pvp() and (self.sv.outside or inInstance()) then
        self:register()
    else
        self:unregister();self:hide()
    end
end
function A:reconfigure()
    self:unregister()
    self:refresh()
end
function A:resetContext()
    self.recent={};self.recentCount=0;self.last=nil;self:hide()
end
local function init(_,name)
    if name~=A.name then return end
    E:UnregisterForEvent(A.name,EVENT_ADD_ON_LOADED)
    -- UI preferences and anonymous game ability IDs are intentionally
    -- account-wide across servers running the same API version (no realm,
    -- character or player-specific combat records). Do not reset existing SVs
    -- on upgrade: LAM's Defaults button applies the new release preferences.
    A.sv=ZO_SavedVars:NewAccountWide("CZDangerAlert_Saved",1,nil,A.defaults)
    if A.sv.learnApi~=GetAPIVersion() then A.sv.learned={};A.sv.learnApi=GetAPIVersion() end
    A.recent={};A.recentCount=0;A.stats={}
    A:createUI();A:setupSettings()
    E:RegisterForEvent(A.name.."Activate",EVENT_PLAYER_ACTIVATED,function() A:resetContext();A:refresh() end)
    E:RegisterForEvent(A.name.."Zone",EVENT_ZONE_CHANGED,function() A:resetContext();A:refresh() end)
    E:RegisterForEvent(A.name.."Deactivate",EVENT_PLAYER_DEACTIVATED,function() A:unregister();A:resetContext() end)
    E:RegisterForEvent(A.name.."Duel",EVENT_DUEL_STARTED,function() A:unregister();A:resetContext() end)
    E:RegisterForEvent(A.name.."DuelEnd",EVENT_DUEL_FINISHED,function() A:resetContext();zo_callLater(function() A:refresh() end,1000) end)
    A:refresh()
    SLASH_COMMANDS["/czdanger"]=function(arg)
        arg=string.lower(arg or "")
        if arg=="preview" or arg=="test" then A:show(true)
        elseif arg=="toggle" then A.sv.enabled=not A.sv.enabled;A:refresh();d("CZ Danger Alert: "..tostring(A.sv.enabled))
        elseif arg=="status" then
            local n=0;for _ in pairs(A.sv.learned) do n=n+1 end
            d("CZ Danger Alert | enabled="..tostring(A.sv.enabled).." | PvP blocked="..tostring(pvp())..
                " | BEGIN="..tostring(type(ACTION_RESULT_BEGIN)=="number").." | learned="..n)
            local rows={}
            for _,k in ipairs({"begin","pre","hit","cc","debuff","invalid","source","unidentified","filtered","cooldown","tips","heavyTips","tipFiltered","preTip","impact"}) do
                rows[#rows+1]=k.."="..tostring(A.stats[k] or 0)
            end
            d(table.concat(rows," | "))
            d("Position="..tostring(A.lastPosition).." | Native tips setting="..tostring(GetSetting(SETTING_TYPE_ACTIVE_COMBAT_TIP,0))..
                " | inside="..tostring(inInstance()).." | outside="..tostring(A.sv.outside)..
                " | listening="..tostring(A.registered).." | native="..tostring(A.tipRegistered==true))
            d("Last raw: "..tostring(A.lastRaw or "-"))
            d("Last accepted source: "..tostring(A.lastCast or "-").." | tip="..tostring(A.lastTip or "-"))
        elseif arg=="debugreset" then A.stats={};A.lastCast=nil;A.lastRaw=nil;A.lastTip=nil;d("CZ Danger Alert: diagnostics cleared.")
        elseif arg=="clear" then A.sv.learned={};d("CZ Danger Alert: learned ability IDs cleared.")
        else LibAddonMenu2:OpenToPanel(A.panel) end
    end
end
E:RegisterForEvent(A.name,EVENT_ADD_ON_LOADED,init)
