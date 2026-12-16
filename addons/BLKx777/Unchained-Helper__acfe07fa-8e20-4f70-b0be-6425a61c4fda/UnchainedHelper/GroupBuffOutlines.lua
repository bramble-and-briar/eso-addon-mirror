-- Unchained Helper | Group Buff Outlines | BLKx777
-- World-space rings are independent of the wave marker and reset modules.
UnchainedGroupBuffOutlines = UnchainedGroupBuffOutlines or {}
local M = UnchainedGroupBuffOutlines
local KEY = "UnchainedHelperGroupBuffOutlines"
local TEXTURE = "UnchainedHelper/icons/group_buff_outline.dds"
local root, fragment, settings, running, updateInterval
local rings, pool, candidates, lastProc = {}, {}, {}, {}
local pendingStandard, lastDiagnostic = {}, {}
local lastUltimate
local traceUntil, traceCount, traceSeen = 0, 0, {}
local SPAULDER_OWNER_ID = 163359 -- wearer activation; not recipient Aura of Pride (163401)
local auraOwners, nextAuraScan = {}, 0
local nextOloScan, lastOloBuffStart = 0, nil
local standardName = "standard of might"
local selfGround = { [standardName]=true, ["dragonknight standard"]=true,
    ["extended ritual"]=true, ["ritual of retribution"]=true,
    ["restoring focus"]=true, ["soul burst"]=true, ["overflowing altar"]=true, ["sanguine altar"]=true, ["blood altar"]=true, ["channeled focus"]=true, ["rune focus"]=true }
local procNames = { ["olorime"]=true, ["vestment of olorime"]=true,
    ["perfected vestment of olorime"]=true, ["olorime cooldown"]=true,
    ["vestment of olorime cooldown"]=true, ["circle of might"]=true }
local definitions = { standard={radius=8, duration=15000, color={1,.75,.20,1}},
    olorime={radius=4, duration=5000, color={.25,1,.35,1}},
    spaulder={radius=12, duration=10000, color={.66,.48,1,1}} }
local function now() return GetGameTimeMilliseconds() end
local function diagnostic(key, msg)
    if not settings or not settings.groupBuffDiagnostics or not d then return end
    local t=now()
    if lastDiagnostic[key] and t-lastDiagnostic[key]<1000 then return end
    lastDiagnostic[key]=t
    d("UH Buff: "..msg)
end
-- Bounded, opt-in diagnostic capture. No saved log and no extra polling.
local function trace(kind, id, name, extra)
    if not settings or not settings.groupBuffDiagnostics or not d or now()>traceUntil or traceCount>=14 then return end
    local key=kind..":"..tostring(id)..":"..tostring(extra)
    if traceSeen[key] then return end
    traceSeen[key]=true; traceCount=traceCount+1
    d("UH Trace "..kind.." "..tostring(id).." "..tostring(name).." "..tostring(extra or ""))
end
local function normalize(s) return string.lower((tostring(s or ""):gsub("%^.*$", ""))) end
local function allowed(kind)
    return running and settings and settings.enabled and settings.groupBuffOutlines and
        UnchainedHelper.IsInBlackrose() and
        ((kind=="standard" and settings.groupBuffStandard) or (kind=="olorime" and settings.groupBuffOlorime) or
         (kind=="spaulder" and settings.groupBuffSpaulder))
end
local function position(tag)
    if not tag or not DoesUnitExist(tag) or IsUnitDead(tag) then return nil end
    local zone,x,y,z = GetUnitWorldPosition(tag)
    local ownZone = GetUnitWorldPosition("player")
    if zone ~= ownZone or not x or not y or not z or (x==0 and y==0 and z==0) then return nil end
    return {x=x,y=y,z=z,zone=zone,at=now()}
end
local function sourceTag(name, sourceType)
    if sourceType==COMBAT_UNIT_TYPE_PLAYER then return "player" end
    if sourceType~=COMBAT_UNIT_TYPE_GROUP or normalize(name)=="" then return nil end
    local n=normalize(name)
    for i=1,GetGroupSize() do
        local tag=GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) and (normalize(GetUnitName(tag))==n or
            (GetUnitDisplayName and normalize(GetUnitDisplayName(tag))==n)) then return tag end
    end
end
local function identity(tag)
    local account=GetUnitDisplayName and GetUnitDisplayName(tag)
    if account and account~="" then return account end
    return GetUnitName(tag)
end
local function ensureRoot()
    if root then return end
    root=WINDOW_MANAGER:CreateTopLevelWindow(KEY.."Root")
    root:SetMouseEnabled(false)
    root:SetAnchor(CENTER,GuiRoot,CENTER)
    root:Create3DRenderSpace()
    root:Set3DRenderSpaceOrigin(0,0,0)
    if ZO_SimpleSceneFragment and HUD_SCENE and HUD_UI_SCENE then
        fragment=ZO_SimpleSceneFragment:New(root)
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
    else root:SetHidden(false) end
end
local function getControl()
    for _, entry in ipairs(pool) do if not entry.used then entry.used=true; return entry end end
    -- Three rings per player plus three preview rings.
    if #pool>=15 then return nil end
    ensureRoot()
    local c=WINDOW_MANAGER:CreateControlFromVirtual(KEY.."Ring"..(#pool+1),root,"UnchainedHelperSpaceMarkerTextureTemplate")
    c:SetHidden(true)
    c:SetMouseEnabled(false)
    c:SetTexture(TEXTURE)
    c:Create3DRenderSpace()
    c:Set3DRenderSpaceOrientation(math.pi/2,0,0)
    if c.Set3DRenderSpaceUsesDepthBuffer then c:Set3DRenderSpaceUsesDepthBuffer(true) end
    if c.SetBlendMode and TEX_BLEND_MODE_ALPHA then c:SetBlendMode(TEX_BLEND_MODE_ALPHA) end
    local entry={control=c,used=true}
    pool[#pool+1]=entry
    return entry
end
local function remove(key)
    local r=rings[key]
    if r then r.entry.control:SetHidden(true); r.entry.used=false; rings[key]=nil end
end
local function draw(r)
    local x,y,z=WorldPositionToGuiRender3DPosition(r.p.x,r.p.y+(r.kind=="standard" and 20 or 8),r.p.z)
    if not x or not y or not z then return end -- retain last valid render position until next update
    local c=r.entry.control
    -- The horizontal orientation is set once, when the pooled control is created.
    if x~=r.gx or y~=r.gy or z~=r.gz then
        c:Set3DRenderSpaceOrigin(x,y,z)
        r.gx,r.gy,r.gz=x,y,z
    end
    if not r.visible then c:SetHidden(false); r.visible=true end
end
local refreshAuraOwners, scanOlorime, guarded, scheduleUpdate
local function tick()
    local t=now()
    local zone=GetUnitWorldPosition("player")
    for key,c in pairs(candidates) do if t-c.at>2500 then candidates[key]=nil end end
    for key,c in pairs(pendingStandard) do if t-c.at>2200 then pendingStandard[key]=nil end end
    if allowed("spaulder") and t>=nextAuraScan then
        nextAuraScan=t+500
        refreshAuraOwners()
    end
    if allowed("olorime") and t>=nextOloScan then
        nextOloScan=t+250
        if scanOlorime then scanOlorime(t) end
    end
    for key,r in pairs(rings) do
        if not allowed(r.kind) or (zone and zone~=0 and zone~=r.p.zone) or (not r.follow and t>=r.expires) then
            remove(key)
        elseif r.follow then
            -- No table allocation, buff scans, or display-name lookups on the fast path.
            local tag=r.follow
            local zId,x,y,z=GetUnitWorldPosition(tag)
            if not DoesUnitExist(tag) or IsUnitDead(tag) or zId~=zone or not x or not y or not z or (x==0 and y==0 and z==0) then
                remove(key)
            else
                if tag=="player" then r.p.x,r.p.y,r.p.z=x,y,z
                else
                    local dt=math.max(1,math.min(100,t-(r.lastFrame or t-16)))
                    local dx,dy,dz=x-r.p.x,y-r.p.y,z-r.p.z
                    local a=(dx*dx+dy*dy+dz*dz>250000) and 1 or (1-math.exp(-dt/45))
                    r.p.x,r.p.y,r.p.z=r.p.x+dx*a,r.p.y+dy*a,r.p.z+dz*a
                end
                r.lastFrame=t
                draw(r)
            end
        elseif not r.lastDraw or t-r.lastDraw>=33 then
            r.lastDraw=t
            draw(r)
        end
    end
    scheduleUpdate()
end
guarded=function(fn,...)
    local ok,err=pcall(fn,...)
    if not ok then
        M.Stop()
        if d then d("Unchained Helper: Group Buff Outlines stopped ("..tostring(err).."). Reset systems unaffected.") end
    end
    return ok
end
local function updateCallback() guarded(tick) end
scheduleUpdate=function()
    if not running then return end
    local interval
    for _,r in pairs(rings) do
        if r.follow then interval=16; break end
        interval=33
    end
    -- Only scan idle Spaulder owners twice per second. Olorime gets a short
    -- 250 ms scan window after a supported cast, not a permanent fast poll.
    if not interval and allowed("olorime") then
        for _,c in pairs(candidates) do if now()-c.at<=2500 then interval=250; break end end
    end
    if not interval and allowed("spaulder") then interval=500 end
    if interval==updateInterval then return end
    if updateInterval then EVENT_MANAGER:UnregisterForUpdate(KEY) end
    updateInterval=interval
    if interval then EVENT_MANAGER:RegisterForUpdate(KEY,interval,updateCallback) end
end
local function applyRadius(r)
    local kind=r.kind
    local def=definitions[kind]
    local radius=kind=="olorime" and math.max(2,math.min(6,tonumber(settings.groupBuffOlorimeRadius) or 4)) or (kind=="standard" and math.max(4,math.min(10,tonumber(settings.groupBuffStandardRadius) or 6.5)) or def.radius)
    r.entry.control:Set3DLocalDimensions(2*radius,2*radius)
    if r.entry.control.Set3DRenderSpaceUsesDepthBuffer then
        -- Set this on every reuse: controls are shared between ring types.
        r.entry.control:Set3DRenderSpaceUsesDepthBuffer(kind~="standard" or settings.groupBuffStandardDepth==true)
    end
end
local function place(kind,key,p,preview,follow)
    if not allowed(kind) or not p then return end
    local def=definitions[kind]
    local id=kind..":"..key
    -- Duplicate cast / buff events must not move or extend an existing ring.
    if rings[id] and not preview and now()-rings[id].created < def.duration-500 then return end
    remove(id)
    local entry=getControl(); if not entry then return end
    local r={kind=kind,p=p,entry=entry,created=now(),expires=now()+def.duration,follow=follow,owner=key}
    rings[id]=r
    applyRadius(r)
    entry.control:SetColor(unpack(def.color))
    entry.control:SetAlpha(math.max(.2,math.min(1,(tonumber(settings.groupBuffOutlineOpacity) or 100)/100)))
    draw(r)
    scheduleUpdate()
end
-- Scan only the wearer-specific activation ID, never recipient buff IDs.
local function ownerBuff(tag)
    if not GetNumBuffs or not GetUnitBuffInfo then return false end
    local ok,found=pcall(function()
        for i=1,GetNumBuffs(tag) do
            local _,_,_,_,_,_,_,_,_,_,id=GetUnitBuffInfo(tag,i)
            if id==SPAULDER_OWNER_ID then return true end
        end
        return false
    end)
    return ok and found
end
refreshAuraOwners=function()
    local seen={}
    local function check(tag)
        local p=position(tag)
        if not p then return end
        local key=identity(tag)
        if not key or key=="" or seen[key] then return end
        seen[key]=true
        if auraOwners[key]==true or (auraOwners[key]==nil and ownerBuff(tag)) then
            local id="spaulder:"..key
            if rings[id] then rings[id].follow=tag
            else place("spaulder",key,p,false,tag) end
        else remove("spaulder:"..key) end
    end
    check("player")
    for i=1,GetGroupSize() do check(GetGroupUnitTagByIndex(i)) end
    for key in pairs(auraOwners) do if not seen[key] then auraOwners[key]=nil end end
    for id,r in pairs(rings) do
        if r.kind=="spaulder" and r.follow and not seen[r.owner] then remove(id) end
    end
end
local function onAuraCombat(_,result,isError,_,_,_,sourceName,sourceType,targetName,targetType,_,_,_,_,sourceId,targetId,abilityId)
    if isError or abilityId~=SPAULDER_OWNER_ID or not allowed("spaulder") then return end
    local tag=sourceTag(targetName,targetType)
    if not tag then return end
    local key=identity(tag)
    if not key or key=="" then return end
    if result==ACTION_RESULT_EFFECT_FADED then
        auraOwners[key]=false
        remove("spaulder:"..key)
        scheduleUpdate()
    elseif result==ACTION_RESULT_EFFECT_GAINED or result==ACTION_RESULT_EFFECT_GAINED_DURATION then
        auraOwners[key]=true
        local p=position(tag)
        if p then place("spaulder",key,p,false,tag) end
    end
end
local function abilityName(name,id)
    local n=normalize(name)
    if n=="" and id and GetAbilityName then n=normalize(GetAbilityName(id)) end
    return n
end
local function isProc(name,id)
    return procNames[name] or name:find("olorime",1,true)~=nil
end
local function procName(name,id)
    if isProc(name,id) then return name end
    local resolved=abilityName(nil,id)
    if isProc(resolved,id) then return resolved end
end
local function candidate(tag,name)
    local key=identity(tag)
    if not key or key=="" then return end
    if selfGround[name] then
        local p=position(tag)
        if p and allowed("olorime") then candidates[key]={p=p,name=name,at=now()}; scheduleUpdate() end
    else
        -- Ignore secondary combat effects; only the action slot path invalidates a local candidate.
    end
    if name==standardName then pendingStandard[key]={at=now(),p=position(tag)} end
end
local function onSlot(_,slot)
    if not running then return end
    local category=GetActiveHotbarCategory and GetActiveHotbarCategory()
    local id=category and GetSlotBoundId(slot,category) or GetSlotBoundId(slot)
    if not id or id==0 then return end
    local name=abilityName(nil,id)
    local key=identity("player")
    candidates[key]=nil
    -- Keep pending Standard through normal skills; another ultimate invalidates it.
    if name~=standardName and slot==8 then pendingStandard[key]=nil end
    candidate("player",name)
    if settings.groupBuffDiagnostics and allowed("olorime") then
        -- Capture a single cast window, not a continuous combat log.
        if now()>traceUntil then
            traceUntil=now()+3000; traceCount=0; traceSeen={}
            trace("slot",id,name,selfGround[name] and "self-centred" or "unsupported/ranged")
        end
    end
    if allowed("olorime") or name==standardName then diagnostic("slot", (selfGround[name] and "supported cast " or "unsupported cast ")..name.." ("..tostring(id)..")") end
end
local function confirmStandard(tag)
    if not tag or not allowed("standard") then return end
    local key=identity(tag)
    local t=now()
    local pending=pendingStandard[key]
    -- A real combat effect is required; a button press alone never places a ring.
    if not pending or t-pending.at>2200 or t-pending.at<0 then return end
    pendingStandard[key]=nil
    local p=position(tag) or pending.p
    if p then place("standard",key,p); diagnostic("standard", "Standard confirmed") end
end
local function onPower(_,unitTag,_,powerType,powerValue)
    if unitTag~="player" or powerType~=POWERTYPE_ULTIMATE or type(powerValue)~="number" then return end
    local previous=lastUltimate
    lastUltimate=powerValue
    -- A substantial debit after a matching slot event confirms the local cast.
    if previous and previous-powerValue>=50 then confirmStandard("player") end
end
local function onProc(tag)
    if not tag or not allowed("olorime") then return end
    local key=identity(tag)
    local c=candidates[key]
    local t=now()
    if lastProc[key] and t-lastProc[key]<9500 then return end
    if not c or t-c.at>2500 or t-c.at<0 then
        diagnostic("olo_missing", "Olorime proc observed; no supported ground placement (ranged or unknown).")
        return
    end
    lastProc[key]=t
    candidates[key]=nil
    place("olorime",key,c.p)
    diagnostic("olo_draw", "Olorime outline placed from "..c.name)
end
local function onCombat(_,result,isError,rawName,_,_,sourceName,sourceType,targetName,targetType,_,_,_,_,sourceId,targetId,id)
    if isError or not running then return end
    local name=abilityName(rawName,id)
    local proc
    if allowed("olorime") and result~=ACTION_RESULT_BEGIN and (next(candidates) or settings.groupBuffDiagnostics) then proc=procName(name,id) end
    if settings.groupBuffDiagnostics and now()<=traceUntil and (sourceType==COMBAT_UNIT_TYPE_PLAYER or targetType==COMBAT_UNIT_TYPE_PLAYER) then
        trace("combat",id,name,result)
    end
    if result~=ACTION_RESULT_BEGIN and name~=standardName and not proc then return end
    local tag=sourceTag(sourceName,sourceType)
    if result==ACTION_RESULT_BEGIN then
        if tag and selfGround[name] then candidate(tag,name)
        elseif tag and tag~="player" then candidates[identity(tag)]=nil end
        return
    end
    local gain=result==ACTION_RESULT_EFFECT_GAINED or result==ACTION_RESULT_EFFECT_GAINED_DURATION
    if name==standardName and tag and (gain or result==ACTION_RESULT_DAMAGE or result==ACTION_RESULT_CRITICAL_DAMAGE or result==ACTION_RESULT_DOT_TICK or result==ACTION_RESULT_DOT_TICK_CRITICAL) then
        confirmStandard(tag)
    elseif proc and gain then
        name=proc
        diagnostic("olo_event", "Olorime event "..name.." ID "..tostring(id))
        -- Only the wearer-specific cooldown or self proc, never Major Courage on recipients.
        if name:find("cooldown",1,true) then
            onProc(sourceTag(targetName,targetType) or tag)
        elseif tag and (targetName==nil or targetName=="" or (sourceId and sourceId~=0 and sourceId==targetId)
            or normalize(targetName)==normalize(sourceName)) then onProc(tag) end
    end
end
local function onEffect(_,change,_,effectName,unitTag,beginTime,endTime,_,_,_,_,_,_,_,_,id,sourceType)
    if change~=EFFECT_RESULT_GAINED and change~=EFFECT_RESULT_UPDATED then return end
    if not unitTag or (unitTag~="player" and unitTag:sub(1,5)~="group") then return end
    local name=abilityName(effectName,id)
    if name==standardName and unitTag=="player" and sourceType==COMBAT_UNIT_TYPE_PLAYER then confirmStandard("player") end
    if not allowed("olorime") then return end
    if unitTag=="player" then trace("effect",id,name,change) end
    if not next(candidates) and not settings.groupBuffDiagnostics then return end
    local resolved=procName(name,id)
    if not resolved then return end
    name=resolved
    diagnostic("olo_effect", "Olorime effect "..name.." ID "..tostring(id).." tag "..tostring(unitTag))
    if not unitTag or (unitTag~="player" and unitTag:sub(1,5)~="group") then return end
    local duration=(beginTime and endTime) and endTime-beginTime or 0
    -- The wearer cooldown is a stronger signal than a Courage recipient buff.
    if name:find("cooldown",1,true) then
        if unitTag=="player" then lastOloBuffStart=beginTime end
        onProc(unitTag)
    elseif duration>=4 and duration<=12 and unitTag=="player" and sourceType==COMBAT_UNIT_TYPE_PLAYER then
        onProc(unitTag)
    end
end
scanOlorime=function(t)
    local key=identity("player")
    local c=key and candidates[key]
    if not c or t-c.at>2500 or not GetNumBuffs or not GetUnitBuffInfo then return end
    -- Catch a hidden wearer cooldown missed by EFFECT_CHANGED. Only inspect
    -- during a recent supported self-centred placement; never guess a ranged centre.
    for i=1,GetNumBuffs("player") do
        local name,started,ends,_,_,_,_,_,_,_,id=GetUnitBuffInfo("player",i)
        local n=abilityName(name,id)
        local idName=abilityName(nil,id)
        if (isProc(n,id) and n:find("cooldown",1,true)) or (isProc(idName,id) and idName:find("cooldown",1,true)) then
            if started and started~=lastOloBuffStart and ends and GetFrameTimeSeconds then
                local age=GetFrameTimeSeconds()-started
                if age>=0 and age<=2.5 and math.abs(t-c.at-age*1000)<=2500 then
                    lastOloBuffStart=started
                    onProc("player")
                end
            end
        end
    end
end
function M.Stop()
    running=false
    if EVENT_MANAGER then
        EVENT_MANAGER:UnregisterForUpdate(KEY)
        if EVENT_ACTION_SLOT_ABILITY_USED then EVENT_MANAGER:UnregisterForEvent(KEY.."Slot",EVENT_ACTION_SLOT_ABILITY_USED) end
        if EVENT_POWER_UPDATE then EVENT_MANAGER:UnregisterForEvent(KEY.."Ultimate",EVENT_POWER_UPDATE) end
        if EVENT_COMBAT_EVENT then for _,suffix in ipairs({"Begin","Gain","Duration","Damage","CritDamage","Dot","CritDot"}) do EVENT_MANAGER:UnregisterForEvent(KEY..suffix,EVENT_COMBAT_EVENT) end end
        if EVENT_EFFECT_CHANGED then
            EVENT_MANAGER:UnregisterForEvent(KEY.."Effect",EVENT_EFFECT_CHANGED)
            EVENT_MANAGER:UnregisterForEvent(KEY.."EffectGroup",EVENT_EFFECT_CHANGED)
        end
        if EVENT_COMBAT_EVENT then EVENT_MANAGER:UnregisterForEvent(KEY.."Spaulder",EVENT_COMBAT_EVENT) end
    end
    updateInterval=nil
    for _,entry in ipairs(pool) do pcall(function() entry.control:SetHidden(true) end); entry.used=false end
    rings,candidates,lastProc={},{},{}
    pendingStandard,lastDiagnostic={},{}
    lastUltimate=nil
    auraOwners,nextAuraScan={},0
    nextOloScan,lastOloBuffStart=0,nil
    traceUntil,traceCount,traceSeen=0,0,{}
end
function M.Start(s)
    M.Stop(); settings=s
    if not s or not s.enabled or not s.groupBuffOutlines or not UnchainedHelper.IsInBlackrose() then return end
    if not WINDOW_MANAGER or not WorldPositionToGuiRender3DPosition or not GetUnitWorldPosition then return end
    guarded(function()
        running=true
        if (allowed("standard") or allowed("olorime")) and EVENT_ACTION_SLOT_ABILITY_USED then EVENT_MANAGER:RegisterForEvent(KEY.."Slot",EVENT_ACTION_SLOT_ABILITY_USED,function(...) guarded(onSlot,...) end) end
        if allowed("standard") and EVENT_POWER_UPDATE and POWERTYPE_ULTIMATE and GetUnitPower then
            lastUltimate=GetUnitPower("player",POWERTYPE_ULTIMATE)
            EVENT_MANAGER:RegisterForEvent(KEY.."Ultimate",EVENT_POWER_UPDATE,function(...) guarded(onPower,...) end)
            if REGISTER_FILTER_UNIT_TAG then EVENT_MANAGER:AddFilterForEvent(KEY.."Ultimate",EVENT_POWER_UPDATE,REGISTER_FILTER_UNIT_TAG,"player") end
            if REGISTER_FILTER_POWER_TYPE then EVENT_MANAGER:AddFilterForEvent(KEY.."Ultimate",EVENT_POWER_UPDATE,REGISTER_FILTER_POWER_TYPE,POWERTYPE_ULTIMATE) end
        end
        local filters={{"Begin",ACTION_RESULT_BEGIN},{"Gain",ACTION_RESULT_EFFECT_GAINED},{"Duration",ACTION_RESULT_EFFECT_GAINED_DURATION}}
        for _,f in ipairs(filters) do
            if (allowed("standard") or allowed("olorime")) and f[2] then
                local name=KEY..f[1]
                EVENT_MANAGER:RegisterForEvent(name,EVENT_COMBAT_EVENT,function(...) guarded(onCombat,...) end)
                EVENT_MANAGER:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_COMBAT_RESULT,f[2])
                if REGISTER_FILTER_IS_ERROR then EVENT_MANAGER:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_IS_ERROR,false) end

            end
        end
        if (allowed("standard") or allowed("olorime")) and EVENT_EFFECT_CHANGED then
            local function effectCallback(...) guarded(onEffect,...) end
            EVENT_MANAGER:RegisterForEvent(KEY.."Effect",EVENT_EFFECT_CHANGED,effectCallback)
            if REGISTER_FILTER_UNIT_TAG_PREFIX then
                EVENT_MANAGER:AddFilterForEvent(KEY.."Effect",EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG_PREFIX,"player")
                EVENT_MANAGER:RegisterForEvent(KEY.."EffectGroup",EVENT_EFFECT_CHANGED,effectCallback)
                EVENT_MANAGER:AddFilterForEvent(KEY.."EffectGroup",EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG_PREFIX,"group")
            end
        end
        if allowed("spaulder") then
            EVENT_MANAGER:RegisterForEvent(KEY.."Spaulder",EVENT_COMBAT_EVENT,function(...) guarded(onAuraCombat,...) end)
            EVENT_MANAGER:AddFilterForEvent(KEY.."Spaulder",EVENT_COMBAT_EVENT,REGISTER_FILTER_ABILITY_ID,SPAULDER_OWNER_ID)
            refreshAuraOwners()
            scheduleUpdate()
        end
    end)
end
function M.UpdateStandardVisual()
    if not running then return end
    guarded(function()
        for _,r in pairs(rings) do if r.kind=="standard" then applyRadius(r); draw(r) end end
    end)
end
function M.Refresh()
    M.Start(UnchainedHelper.savedVars)
end
function M.Preview()
    if not running or IsUnitInCombat("player") then return end
    guarded(function()
        local p=position("player")
        place("standard","preview",p,true)
        place("olorime","preview",p,true)
        place("spaulder","preview",p,true)
    end)
end
