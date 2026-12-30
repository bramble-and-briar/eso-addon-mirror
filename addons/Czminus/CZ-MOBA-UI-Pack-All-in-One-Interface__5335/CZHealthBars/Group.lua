-- Cosmetic PvE party overlays only, with engine-provided unit tags.
-- No ungrouped units, opponents, combat-event tracking or inferred positions.
-- Optional LibGroupResources is accessed through its published read API.
local A=CZHealthBars
local G={slots={},roster={},lastScan=-1000,visible=0}
A.Group=G
local MAX_GROUP=12
local RESOURCE_MAX_AGE=30000
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local function safeNumber(v)
    return type(v)=="number" and v==v and math.abs(v)<1e12
end
function G.pvp()
    return IsPlayerInAvAWorld() or IsInAvAZone() or IsInImperialCity()
        or IsActiveWorldBattleground() or GetDuelInfo()~=DUEL_STATE_IDLE
end
local function eligible(tag)
    return type(tag)=="string" and tag:match("^group%d+$")~=nil and DoesUnitExist(tag)
        and not AreUnitsEqual(tag,"player") and IsUnitPlayer(tag) and IsUnitGrouped(tag)
        and IsUnitOnline(tag) and not IsUnitAttackable(tag) and IsGroupMemberInSameWorldAsPlayer(tag)
        and IsGroupMemberInSameInstanceAsPlayer(tag) and IsGroupMemberInSameLayerAsPlayer(tag)
        and not IsUnitDead(tag) and GetUnitStealthState(tag)==STEALTH_STATE_NONE
end
local function identity(tag)
    return GetUnitDisplayName(tag).."|"..GetRawUnitName(tag)
end
function G.shieldIdentity(tag)
    if A.activated and A.sv.groupEnabled and not G.pvp() and eligible(tag) then return identity(tag) end
end
local function lib()
    if not LibGroupBroadcast or type(LibGroupBroadcast.GetHandlerApi)~="function" then return nil end
    local l=LibGroupBroadcast:GetHandlerApi("GroupResources")
    if l and type(l.GetMagicka)=="function" and type(l.GetStamina)=="function"
        and type(l.GetLastMagickaUpdateTime)=="function" and type(l.GetLastStaminaUpdateTime)=="function" then return l end
end
function G.sharedPower(l,tag,kind,now)
    if not l then return nil end
    local stamp,current,max,ratio
    if kind==2 then
        stamp=l:GetLastMagickaUpdateTime(tag)
        current,max,ratio=l:GetMagicka(tag)
    else
        stamp=l:GetLastStaminaUpdateTime(tag)
        current,max,ratio=l:GetStamina(tag)
    end
    -- The library's timestamp is GetGameTimeMilliseconds; percentage is
    -- a quantized last-known value. Hide old or missing data, never assume
    -- a full or empty pool. Retain the true received proportion.
    if not safeNumber(stamp) or stamp<0 or now<stamp or now-stamp>RESOURCE_MAX_AGE
        or not safeNumber(ratio) or ratio<0 or ratio>1 then return nil end
    if not safeNumber(max) or max<=0 then max=100 end
    return {current=ratio*max,max=max}
end
local function create(i)
    local root=WM:CreateTopLevelWindow("CZHealthBarsGroup"..i)
    root:SetDrawTier(DT_HIGH);root:SetDrawLayer(DL_CONTROLS)
    root:SetMouseEnabled(false);root:SetMovable(false);root:SetHidden(true)
    local g=A.makeWidget(root);g.group=true;g.idx=i
    G.slots[i]=g
    return g
end
local function hide(g)
    g.root:SetHidden(true);g.lastX,g.lastY=nil,nil
end
-- The game exposes ONE category-wide healthbar setting, not a per-unit
-- nameplate control. Use the explicit non-persistent SetSetting option
-- from API 101051; never change the all-healthbars toggle or nameplates.
-- If this API is missing, keep the game's bars untouched.
local function nativeAvailable()
    return type(GetSetting)=="function" and type(SetSetting)=="function"
        and SETTING_TYPE_NAMEPLATES~=nil and NAMEPLATE_TYPE_GROUP_MEMBER_HEALTHBARS~=nil
        and NAMEPLATE_CHOICE_NEVER~=nil and SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA~=nil
end
local function nativeGet()
    if not nativeAvailable() then return nil end
    local ok,v=pcall(GetSetting,SETTING_TYPE_NAMEPLATES,NAMEPLATE_TYPE_GROUP_MEMBER_HEALTHBARS)
    if ok and tonumber(v) then return tostring(v) end
end
local function nativeSet(v)
    if not nativeAvailable() then return false end
    local ok,err=pcall(SetSetting,SETTING_TYPE_NAMEPLATES,NAMEPLATE_TYPE_GROUP_MEMBER_HEALTHBARS,tostring(v),
        SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA)
    if not ok then G.nativeError=tostring(err);return false end
    -- Never hold ownership after a rejected or ignored settings change.
    if nativeGet()~=tostring(v) then G.nativeError="setting not applied";return false end
    G.nativeError=nil;return true
end
local function nativeRestore()
    if G.nativeOriginal~=nil then
        local current=nativeGet()
        -- If another add-on/user chose a different value, don't overwrite it.
        if current and current~=tostring(NAMEPLATE_CHOICE_NEVER) then G.nativeOriginal=nil
        elseif current and nativeSet(G.nativeOriginal) then G.nativeOriginal=nil end
    end
    G.nativeSince=nil
end
function G.nativeSync(shown,complete,now)
    local mode=A.sv.groupNativeMode
    local want=shown>0 and (mode=="auto" or (mode=="complete" and complete))
    if not want then
        nativeRestore();G.nativePaused=nil;return
    end
    if not nativeAvailable() then G.nativeError="temporary setting API unavailable";return end
    if G.nativeOriginal~=nil then
        local current=nativeGet()
        if current and current~=tostring(NAMEPLATE_CHOICE_NEVER) then
            G.nativeOriginal=nil;G.nativePaused=true
        end
        return
    end
    if G.nativePaused then return end
    -- Require stable overlay visibility before hiding native bars so brief
    -- camera-edge jitter does not repeatedly toggle the engine setting.
    if not G.nativeSince then G.nativeSince=now;return end
    if now-G.nativeSince<200 then return end
    if G.nativeTried and now-G.nativeTried<1000 then return end
    G.nativeTried=now
    local original=nativeGet()
    if original and original~=tostring(NAMEPLATE_CHOICE_NEVER) then
        -- Keep the actual prior mode (always/injured/targeted/etc.).
        -- Record it before SetSetting so even a failed read-back can restore.
        G.nativeOriginal=original
        if not nativeSet(NAMEPLATE_CHOICE_NEVER) then
            if nativeGet()==original then G.nativeOriginal=nil end
        end
    end
end
-- Conservative mode counts all online, same-instance/layer allies; if
-- even one does not get a custom bar, don't suppress the whole category.
local function localAllies()
    local count=0
    for i=1,GetGroupSize() do
        local tag=GetGroupUnitTagByIndex(i)
        if type(tag)=="string" and DoesUnitExist(tag) and not AreUnitsEqual(tag,"player")
            and IsUnitOnline(tag) and IsGroupMemberInSameWorldAsPlayer(tag)
            and IsGroupMemberInSameInstanceAsPlayer(tag) and IsGroupMemberInSameLayerAsPlayer(tag) then
            count=count+1
        end
    end
    return count
end
function G.hideAll()
    for _,g in pairs(G.slots) do hide(g) end
    G.visible,G.resourceRows=0,0
    G.nativeSync(0,false,GetGameTimeMilliseconds())
end
function G.reset()
    G.hideAll();G.roster={};G.lastScan=-1000;A.Shield.clearGroup();A.Trauma.clearGroup()
    for _,g in pairs(G.slots) do g.tag=nil;g.identity=nil;g.layoutDirty=true end
end
function G.refresh()
    for _,g in pairs(G.slots) do g.layoutDirty=true end
    G.lastScan=-1000
    if not A.sv.groupEnabled or A.theme().native then G.hideAll() end
end
local function scan(now)
    local sv=A.sv
    local roster={}
    local shared=sv.groupResources and lib() or nil
    G.libReady=shared~=nil
    for i=1,math.min(MAX_GROUP,GetGroupSize()) do
        local tag=GetGroupUnitTagByIndex(i)
        if eligible(tag) then
            local hp,m=GetUnitPower(tag,COMBAT_MECHANIC_FLAGS_HEALTH)
            if safeNumber(hp) and safeNumber(m) and m>0 and hp>0 then
                local id=identity(tag)
                local powers={{current=A.clamp(hp,0,m),max=m}}
                powers[2]=G.sharedPower(shared,tag,2,now)
                powers[3]=G.sharedPower(shared,tag,3,now)
                local level=GetUnitLevel(tag)
                local cp=GetUnitChampionPoints(tag)
                local badge
                if safeNumber(level) and level>0 then
                    badge=tostring(level>=50 and safeNumber(cp) and cp>0 and cp or level)
                end
                roster[i]={tag=tag,id=id,powers=powers,badge=badge,shield=sv.showShield and A.Shield.get(tag,id,GetFrameTimeMilliseconds()) or 0,trauma=sv.showTrauma and A.Trauma.get(tag,id,GetFrameTimeMilliseconds()) or 0}
            end
        end
    end
    -- Drop departed or newly ineligible tags; never carry a shield over
    -- a roster change. An eligible unit with temporarily unavailable HP
    -- also starts from a fresh native snapshot when it returns.
    local keep={}
    for _,entry in pairs(roster) do keep[entry.tag]=entry.id end
    A.Shield.pruneGroup(keep);A.Trauma.pruneGroup(keep)
    G.roster=roster;G.lastScan=now
end
function G.tick()
    local sv=A.sv
    if not sv.groupEnabled or G.pvp() or not IsUnitGrouped("player")
        or (sv.combatOnly and not IsUnitInCombat("player")) then
        G.hideAll();G.lastScan=-1000;A.Shield.clearGroup();A.Trauma.clearGroup();return
    end
    local now=GetGameTimeMilliseconds()
    if now-G.lastScan>=100 then scan(now) end
    local frame=A.Position.capture()
    if not frame then G.hideAll();return end
    local shown,resourceRows=0,0
    for i=1,MAX_GROUP do
        local entry=G.roster[i]
        local g=G.slots[i]
        local x,y
        if entry and eligible(entry.tag) and identity(entry.tag)==entry.id then
            local zone,wx,wy,wz=GetUnitRawWorldPosition(entry.tag)
            if zone==frame.zone and safeNumber(wx) and safeNumber(wy) and safeNumber(wz)
                and (wx~=0 or wy~=0 or wz~=0) then
                local dx,dy,dz=wx-frame.x,wy-frame.y,wz-frame.z
                if dx*dx+dy*dy+dz*dz<=(sv.groupRange*100)^2 then
                    x,y=A.Position.projectPosition(frame,wx,wy,wz,sv.groupHeadHeight)
                end
            end
        end
        if x then
            g=g or create(i)
            local hasMana,hasStamina=entry.powers[2]~=nil,entry.powers[3]~=nil
            local hasLevel=entry.badge~=nil
            if g.identity~=entry.id or g.tag~=entry.tag or g.layoutDirty
                or g.hasMana~=hasMana or g.hasStamina~=hasStamina or g.hasLevel~=hasLevel then
                g.identity,g.tag=entry.id,entry.tag
                g.hasMana,g.hasStamina,g.hasLevel=hasMana,hasStamina,hasLevel
                A.layout(g);g.root:SetScale(sv.groupScale/100)
                g.layoutDirty=false;g.lastX,g.lastY=nil,nil
            end
            x,y=x+sv.offsetX,y+sv.offsetY
            local scale=sv.groupScale/100
            if x>=g.width*scale/2 and x<=frame.w-g.width*scale/2 and y>=g.height*scale and y<=frame.h then
                local left,top=A.pixelAnchor(g,x,y,scale)
                if left~=g.lastX or top~=g.lastY then
                    g.root:ClearAnchors();g.root:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,left,top)
                    g.lastX,g.lastY=left,top
                end
                A.draw(g,entry.powers,entry.badge,GetFrameTimeMilliseconds(),entry.shield,entry.trauma);g.root:SetHidden(false)
                shown=shown+1
                if hasMana and sv.showMana then resourceRows=resourceRows+1 end
                if hasStamina and sv.showStamina then resourceRows=resourceRows+1 end
            else hide(g) end
        elseif g then hide(g) end
    end
    G.visible,G.resourceRows=shown,resourceRows
    local complete=false
    if sv.groupNativeMode=="complete" and shown>0 then complete=shown>=localAllies() end
    G.nativeSync(shown,complete,now)
    G.error=nil
    return frame
end
function G.init()
    EM:RegisterForEvent("CZHealthBarsGroupRoster",EVENT_GROUP_MEMBER_JOINED,function() G.reset() end)
    EM:RegisterForEvent("CZHealthBarsGroupRoster",EVENT_GROUP_MEMBER_LEFT,function() G.reset() end)
end
function G.status()
    d("CZ party | bars="..G.visible.." | shared rows="..tostring(G.resourceRows or 0)..
        " | LibGroupResources="..tostring(G.libReady==true).." | PvP block="..tostring(G.pvp())..
        " | native group mode="..tostring(A.sv.groupNativeMode).." | temporarily hidden="..tostring(G.nativeOriginal~=nil))
    if G.nativeError then d("CZ native group healthbar: "..G.nativeError) end
    if G.error then d("CZ party overlay: "..G.error) end
end
