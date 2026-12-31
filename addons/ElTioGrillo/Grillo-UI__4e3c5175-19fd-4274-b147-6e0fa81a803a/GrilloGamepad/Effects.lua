local runtime=GrilloGamepadRuntime
local wm=WINDOW_MANAGER
local saved
local gold={r=1,g=.76,b=.19}
local function drawWave(t,p)
    if not t.wave then
        -- A sibling of the slot can extend beyond its clipping rectangle.
        local wave=wm:CreateControl(nil,ZO_ActionBar1,CT_TEXTURE)
        wave:SetDrawTier(DT_HIGH)
        wave:SetMouseEnabled(false)
        wave:SetDrawLayer(DL_OVERLAY)
        wave:SetDrawLevel(12)
        wave:SetBlendMode(TEX_BLEND_MODE_ADD)
        wave:SetTexture("GrilloGamepad/textures/rotation.dds")
        wave:SetAnchor(CENTER,t.slot,CENTER)
        t.wave=wave
    end
    local wave=t.wave
    local c=t.flash and (t.flashColor or (saved.themeCast and saved.fxColor) or gold) or saved.fxColor
    local width,height=t.slot:GetWidth(),t.slot:GetHeight()
    -- Peak-to-peak width measured on the central scanline of rotation.dds.
    local scale,opacity
    if t.flash then
        scale=.96+.07*p
        opacity=.85*(1-p)^1.35
    else
        local progress=math.min(1,p/.78)
        scale=1+t.expansion*(1-(1-progress)^3)
        local x=math.max(0,(p-.42)/.58)
        opacity=t.strength*(1-x*x*(3-2*x))
    end
    local factor=scale*128/103
    wave:SetDimensions(width*factor,height*factor)
    local heat=0.52*math.max(0,1-p*5)
    wave:SetColor(c.r+(1-c.r)*heat,c.g+(1-c.g)*heat,c.b+(1-c.b)*heat,
        opacity)
    wave:SetHidden(false)
end

local tracks,presses,running,counts={},{},{},{}
local ticker="GrilloUIRotation"
local ticking=false
local sources={}
local function group(effect,limit,skills)
    for _,id in ipairs(skills) do sources[id]={effect,limit} end
end
group(184220,3,{185805,193331,183122,193397,186366,193398,238174,185823,183261,198282,
    186189,198288,186191,198292,183537,198309,186193,198330,186200,198537,183447,198563,
    186207,198564,186209,198567,183241,184362,185901,238249,238482,185794,188658,185803,188787,182977,188780})
group(203447,4,{24165})
group(122658,3,{20805})
group(122585,5,{61902,61907})
group(122586,5,{61919,61930})
group(122587,4,{61927,61932})
local watched={}
for _,info in pairs(sources) do watched[info[1]]=true end
-- Delayed Warden attacks survive weapon swaps and HUD / chat changes.
local shalkLength={[86009]=9000,[86015]=9000,[86019]=6000}
local casts={}
local assault
local function phaseEvent(_,change,_,_,tag,begin,finish,_,_,_,_,_,_,_,_,id)
    local a=assault
    if not a or tag~="player" or change==EFFECT_RESULT_FADED then return end
    local now=GetFrameTimeMilliseconds()
    local at=(begin or 0)*1000
    local deadline=math.floor((finish or 0)*1000+.5)
    if now>=a.last or at<a.start-250 or deadline<=now then return end
    if id==86019 then
        if a.second or now>=a.first or a.synced or math.abs(deadline-a.first)>600 then return end
        a.first,a.last,a.synced=deadline,deadline+3000,true
    elseif id==146919 then
        if a.confirmed or at<a.first-600 or math.abs(deadline-a.last)>800 then return end
        a.second,a.confirmed,a.last=true,true,deadline
    end
    runtime.Request("row")
end
function runtime.Seconds(ms)
    if ms>0 and ms<=3000 then return string.format("%.1f",math.ceil(ms/100)/10) end
    return tostring(math.ceil(ms/1000))
end
function runtime.SkillTimer(i,cat,now,enabled)
    local id=GetSlotBoundId(i,cat)
    local row=casts[cat]
    local cast=row and row[i]
    if cast and cast.id==id then
        if now>=cast.first then cast.second=true end
        if now<cast.last then
            local deadline=cast.second and cast.last or cast.first
            return deadline-now,id==86019 and (cast.second and 1 or 2) or true,cast.last
        end
        if id==86019 or now-cast.last<500 then return 0,false,cast.last end
        row[i]=nil
    end
    return enabled and GetActionSlotEffectTimeRemaining(i,cat) or 0,false,nil
end
local hideGlow
local function track(cat,i)
    tracks[cat]=tracks[cat] or {}
    local row=tracks[cat]
    if not row[i] then row[i]={cat=cat,i=i} end
    return row[i]
end
local function cancel(t)
    t.cycle=nil
    t.start=nil
    hideGlow(t)
end
local pulseSlot
function runtime.Cast(i,button)
    local cat=GetActiveHotbarCategory()
    local id=GetSlotBoundId(i,cat)
    local t=track(cat,i)
    local consume=t.beamVisible and t.finish and GetFrameTimeMilliseconds()<t.finish and t.id==id
    cancel(t)
    if id and id>0 then
        local now=GetFrameTimeMilliseconds()
        if shalkLength[id] then
            casts[cat]=casts[cat] or {}
            local cast={id=id,start=now,first=now+3000,last=now+shalkLength[id]}
            if id==86019 then
                if assault then
                    casts[assault.cat][assault.i]=nil
                    if assault.cat~=cat or assault.i~=i then cancel(track(assault.cat,assault.i)) end
                end
                assault=cast
                cast.cat,cast.i=cat,i
            end
            casts[cat][i]=cast
        elseif casts[cat] then casts[cat][i]=nil end
        -- Only a cast can arm a cycle, never a slot refresh or a stack change.
        t.total=nil
        t.cycle={id=id,cast=now}
        local slot=button and button.slot
        if slot and runtime.visible then
            -- A cast that consumes the loop has a single outgoing wave.
            local kind=saved.castFlash and (consume and "exit" or "cast") or nil
            pulseSlot(slot,kind,saved.pressSink and button)
        end
    end
    runtime.StopIdle()
    runtime.Request("row")
end
local function clearCasts()
    casts={} assault=nil
    for _,row in pairs(tracks) do for _,t in pairs(row) do cancel(t) end end
    runtime.StopIdle()
end
local function readStacks()
    counts={}
    for i=1,GetNumBuffs("player") do
        local _,_,_,_,n,_,_,_,_,_,id=GetUnitBuffInfo("player",i)
        if watched[id] then counts[id]=n end
    end
end
function runtime.ConfigureEffects(config)
    saved=config
    if not saved.enabled or FancyActionBar then return end
    EVENT_MANAGER:RegisterForEvent(ticker,EVENT_PLAYER_DEACTIVATED,clearCasts)
    EVENT_MANAGER:RegisterForEvent(ticker,EVENT_PLAYER_DEAD,clearCasts)
    EVENT_MANAGER:RegisterForEvent(ticker,EVENT_PLAYER_ACTIVATED,readStacks)
    for _,id in ipairs({86019,146919}) do
        local key=ticker.."Phase"..id
        EVENT_MANAGER:RegisterForEvent(key,EVENT_EFFECT_CHANGED,phaseEvent)
        EVENT_MANAGER:AddFilterForEvent(key,EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player",REGISTER_FILTER_ABILITY_ID,id)
    end
    local function stackChanged(_,change,_,_,tag,_,_,n,_,_,_,_,_,_,_,id)
        if tag=="player" and watched[id] then
            counts[id]=change==EFFECT_RESULT_FADED and 0 or n
            runtime.Request("row")
        end
    end
    for id in pairs(watched) do
        local key=ticker..id
        EVENT_MANAGER:RegisterForEvent(key,EVENT_EFFECT_CHANGED,stackChanged)
        EVENT_MANAGER:AddFilterForEvent(key,EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player",
            REGISTER_FILTER_ABILITY_ID,id)
    end
    readStacks()
end
local function node(t,key,kind,level)
    if t[key] then return t[key] end
    local c=wm:CreateControl(nil,t.slot,kind)
    c:SetMouseEnabled(false)
    c:SetDrawLayer(DL_OVERLAY)
    c:SetDrawLevel(level)
    t[key]=c
    if kind==CT_BACKDROP then
        c:SetEdgeTexture("",1,1,2)
    end
    return c
end

-- One stationary border per physical icon, shared by both weapon bars.
local atlasBySlot={}
local function conceal(t)
    if t.circular then
        t.image:SetHidden(true)
        return
    end
    local entry=atlasBySlot[t.slot]
    if entry and entry.owner==t then
        runtime.GoldFrame(t.slot,0)
        entry.image:SetHidden(true)
        entry.owner=nil
    end
    t.beamVisible=false
end
hideGlow=function(t)
    conceal(t)
    running[t]=nil
end
-- ESO can restore its own timer alpha between two row updates.
-- Guard only the explicit timer and phase-count labels, never keybinds.
local muted={}
local function unmute(t,label)
    local current=label and muted[label]
    if current and current.owner==t then
        muted[label]=nil
        label:SetAlpha(current.alpha)
    end
end
local function silence(t,label)
    if not label then return end
    local current=muted[label]
    if not current then
        current={alpha=label:GetAlpha()}
        muted[label]=current
    end
    current.owner=t
    if label:GetAlpha()~=0 then label:SetAlpha(0) end
end
local function clearTimer(t)
    if t.timer then
        t.timer:SetHidden(true)
        t.timer:SetHandler("OnUpdate",nil)
    end
    unmute(t,t.originalTimer)
    unmute(t,t.phaseCount)
    unmute(t,t.charge)
    t.originalTimer,t.phaseCount,t.charge=nil,nil,nil
end
local function barTimer(t,native,ms,stack,charge,back)
    if not t.timer then
        local c=node(t,"timer",CT_LABEL,6)
        runtime.BarFont(c,30)
        c:SetAnchor(CENTER,t.slot,CENTER,0,(not runtime.font or runtime.font=="Rajdhani Bold") and 30*.07 or 0)
        t.guard=function()
            if t.originalTimer and t.originalTimer:GetAlpha()~=0 then silence(t,t.originalTimer) end
            if t.phaseCount and t.phaseCount:GetAlpha()~=0 then silence(t,t.phaseCount) end
            if t.charge and t.charge:GetAlpha()~=0 then silence(t,t.charge) end
        end
    end
    if t.originalTimer~=native or t.phaseCount~=stack or t.charge~=charge then
        clearTimer(t)
        t.originalTimer,t.phaseCount,t.charge=native,stack,charge
        if native or stack or charge then t.timer:SetHandler("OnUpdate",t.guard) end
    end
    silence(t,native)
    silence(t,stack)
    silence(t,charge)
    local text=saved.timers and ms>0 and runtime.Seconds(ms) or ""
    if text~=t.text then runtime.NumberText(t.timer,text) t.text=text end
    local band=ms<=1000 and 1 or ms<=3000 and 2 or 3
    if t.band~=band then
        if band==1 then t.timer:SetColor(1,.08,.05,1)
        elseif band==2 then t.timer:SetColor(1,.59,.04,1)
        else t.timer:SetColor(1,1,1,1) end
        t.band=band
    end
    local alpha=back and saved.timerOpacity/100 or 1
    if t.alpha~=alpha then t.timer:SetAlpha(alpha) t.alpha=alpha end
    t.timer:SetHidden(false)
end
local function release(t)
    clearTimer(t)
    t.stackFull=nil
    hideGlow(t)
    if t.badge then t.badge:SetHidden(true) t.number:SetHidden(true) end
    t.start=nil
end
local function atlas(slot)
    local entry=atlasBySlot[slot]
    if entry then return entry end
    local c=wm:CreateControl(nil,ZO_ActionBar1,CT_TEXTURE)
    c:SetHidden(true)
    c:SetMouseEnabled(false)
    c:SetDrawTier(DT_HIGH)
    c:SetDrawLayer(DL_OVERLAY)
    c:SetDrawLevel(13)
    c:SetAnchor(CENTER,slot,CENTER,0,0)
    c:SetTexture("GrilloGamepad/textures/borderloop.dds")
    c:SetBlendMode(TEX_BLEND_MODE_ADD)
    c:SetAlpha(1)
    entry={image=c}
    atlasBySlot[slot]=entry
    return entry
end

local NOTICE_MS=2000
local function loopFrame(entry,c,elapsed)
    local frame=math.floor(elapsed*128/1000)%128
    if frame~=entry.frame then
        local u=(frame%16)*.0625
        local v=math.floor(frame/16)*.125
        c:SetTextureCoords(u,u+.0625,v,v+.125)
        entry.frame=frame
    end
end
local function beam(t,elapsed,fade)
    if t.circular then
        local image=t.image
        if t.slot:IsHidden() or t.parent:IsHidden() then hideGlow(t) return end
        if not t.loaded then
            if not image:IsTextureLoaded() then return end
            t.loaded=true
        end
        loopFrame(t,image,elapsed)
        local color=saved and saved.beamColor
        if color and t.loopColor~=color then
            image:SetColor(color.r,color.g,color.b,1)
            t.loopColor=color
        end
        image:SetAlpha(fade)
        image:SetHidden(false)
        return
    end
    local slot=t.slot
    local w,h=slot:GetWidth(),slot:GetHeight()
    if w<=0 or h<=0 or slot:IsHidden() then conceal(t) return end
    local entry=atlas(slot)
    local c=entry.image
    if entry.owner~=t then
        entry.owner=t
        c:SetHidden(true)
    end
    runtime.GoldFrame(slot,fade)
    t.beamVisible=true
    if not entry.loaded then
        if not c:IsTextureLoaded() then return end
        local tw,th=c:GetTextureFileDimensions()
        if tw~=2048 or th~=1024 then return end
        entry.loaded=true
    end
    if entry.w~=w or entry.h~=h then
        -- The perimeter spans 102 pixels of each 128-pixel cell.
        c:SetDimensions(w*128/102,h*128/102)
        entry.w,entry.h=w,h
    end
    loopFrame(entry,c,elapsed)
    local tint=saved.beamColor
    local intensity=0.90*fade
    if entry.tint~=tint or entry.intensity~=intensity then
        c:SetColor(tint.r,tint.g,tint.b,intensity)
        entry.tint,entry.intensity=tint,intensity
    end
    if c:IsHidden() then c:SetHidden(false) end
end

local function restoreIcon(t)
    if t.icon then
        t.icon:SetScale(t.baseScale)
        t.icon=nil
    end
end
local function stopPulse(t)
    restoreIcon(t)
    if t.wave then t.wave:SetHidden(true) end
    running[t]=nil
end
local function nativePlaying(b)
    return (b.bounceAnimation and b.bounceAnimation:IsPlaying())
        or (b.iconBounceAnimation and b.iconBounceAnimation:IsPlaying())
        or (b.hotbarSwapAnimation and b.hotbarSwapAnimation:IsPlaying())
end
local function render(t,now)
    if t.press then
        local age=now-t.press
        if age>=t.span or not runtime.visible or t.slot:IsHidden() then stopPulse(t) return end
        if t.icon then
            if age>=160 or nativePlaying(t.button) then restoreIcon(t)
            else t.icon:SetScale(t.baseScale*(1-.085*math.sin(math.pi*age/160))) end
        end
        if t.draw then drawWave(t,age/t.span) end
        return
    end
    if not t.start or not runtime.visible then hideGlow(t) return end
    local left=t.finish-now
    if left<=0 then
        t.start=nil
        hideGlow(t)
        return
    end
    local x=math.min(1,left/250)
    beam(t,now-t.start,x*x*(3-2*x))
end
function runtime.StopIdle()
    if ticking and not next(running) then EVENT_MANAGER:UnregisterForUpdate(ticker) ticking=false end
end
local function tick()
    local now=GetFrameTimeMilliseconds()
    for t in pairs(running) do render(t,now) end
    runtime.StopIdle()
end
local function animate(t,now)
    running[t]=true
    render(t,now)
    if not ticking and next(running) then
        ticking=true
        EVENT_MANAGER:RegisterForUpdate(ticker,16,tick)
    end
end
-- One overlay per physical ring. Start time belongs to the logical weapon bar.
function runtime.CircleLoop(slot,start)
    local t=slot.circleLoop
    if not start and not t then return end
    local now=GetFrameTimeMilliseconds()
    if not start or not runtime.visible or now>=start+NOTICE_MS then
        if t and t.start then t.start=nil hideGlow(t) runtime.StopIdle() end
        return
    end
    if not t then
        local c=wm:CreateControl(nil,slot.ring,CT_TEXTURE)
        c:SetHidden(true)
        c:SetMouseEnabled(false)
        c:SetDrawLayer(DL_OVERLAY)
        c:SetDrawLevel(6)
        c:SetTexture("GrilloGamepad/textures/circleloop.dds")
        c:SetAnchor(CENTER,slot.ring,CENTER)
        -- The existing ring spans radii 33..43 in an 88 px cell.
        local size=slot.arcSize*128/102
        c:SetDimensions(size,size)
        t={circular=true,slot=slot.ring,parent=slot.frame,image=c}
        slot.circleLoop=t
    end
    if t.start==start and running[t] then return end
    t.start,t.finish=start,start+NOTICE_MS
    animate(t,now)
end
runtime.CircleLifetime=NOTICE_MS

-- A cooldown belongs to a set, not to a position in the equipment list.
local notices={}
function runtime.SetLight(tile,mode,setId,deadline,available)
    local t=tile.light
    local now=GetFrameTimeMilliseconds()
    local notice=setId and notices[setId]
    if available and deadline and (not notice or deadline>notice.deadline) then
        notice={deadline=deadline,start=now,finish=now+NOTICE_MS}
        notices[setId]=notice
        if mode~="ready" then notice.finish=now end
    end
    if mode~="ready" or not notice or notice.deadline~=deadline or now>=notice.finish
        or not runtime.visible or not saved.setGlow then
        if t and t.start then
            t.start=nil
            hideGlow(t)
            runtime.StopIdle()
        end
        return
    end
    if not t then
        t={slot=tile.box}
        tile.light=t
    end
    if t.notice==notice and running[t] then return end
    t.notice=notice
    t.setId=setId
    t.start,t.finish=notice.start,notice.finish
    animate(t,now)
end
pulseSlot=function(slot,kind,button,flashColor)
    if not slot or not runtime.visible then return end
    local t=presses[slot] or {slot=slot}
    local now=GetFrameTimeMilliseconds()
    if running[t] and t.press==now and (not button or t.button==button) then return end
    presses[slot]=t
    stopPulse(t)
    if not kind and not button then runtime.StopIdle() return end
    t.press=now
    t.button=button
    t.flash=kind=="flash"
    t.flashColor=flashColor
    t.draw=kind
    t.span=kind and not t.flash and (saved.waveDuration or 500) or 180
    t.expansion=(saved.waveExpansion or 65)/100
    t.strength=(saved.waveIntensity or 90)/100
    if button and button.icon then
        -- Only yield to a weapon swap. Stop the two native bounce tracks first.
        if button.bounceAnimation and button.bounceAnimation:IsPlaying() then button.bounceAnimation:Stop() end
        if button.iconBounceAnimation and button.iconBounceAnimation:IsPlaying() then button.iconBounceAnimation:Stop() end
    end
    if button and button.icon and not nativePlaying(button) then
        t.icon=button.icon
        t.baseScale=t.icon:GetScale()
    end
    animate(t,t.press)
end
function runtime.SetPulse(slot,enabled,color)
    if enabled and saved and saved.setFlash then pulseSlot(slot,"flash",nil,color)
    elseif presses[slot] then stopPulse(presses[slot]) runtime.StopIdle() end
end
function runtime.ResetEffects()
    for _,row in pairs(tracks) do for _,t in pairs(row) do release(t) runtime.Icon(t.slot,0) end end
    for _,t in pairs(presses) do stopPulse(t) end
    runtime.StopIdle()
end
local function badge(t,n,kind)
    if n<=0 then
        if t.badge then t.badge:SetHidden(true) t.number:SetHidden(true) end
        return
    end
    local box=node(t,"badge",CT_BACKDROP,7)
    local text=node(t,"number",CT_LABEL,8)
    local size=math.min(17,math.max(12,math.floor(t.slot:GetWidth()*.3)))
    if not t.placed then
        box:SetAnchor(TOPRIGHT,t.slot,TOPRIGHT,-3,3)
        box:SetCenterColor(.015,.022,.035,.96)
        t.placed=true
    end
    if t.badgeFont~=size then
        runtime.BarFont(text,size)
        text:ClearAnchors()
        text:SetAnchor(CENTER,box,CENTER,0,size*.07)
        t.badgeFont=size
        t.lastNumber=nil
    end
    if t.lastNumber~=n then
        local s=tostring(n)
        runtime.NumberText(text,s)
        local width=text.GetTextWidth and text:GetTextWidth() or #s*size*.6
        box:SetDimensions(math.min(t.slot:GetWidth()-6,math.max(size+1,width+7)),size+3)
        t.lastNumber=n
    end
    local c=saved.stackColor
    local r,g,b=c.r,c.g,c.b
    if kind=="phase" then r,g,b=.26,.84,1
    elseif kind=="charge" then r,g,b=.72,.9,1
    elseif t.stackFull then r,g,b=1,.77,.15 end
    text:SetColor(1,1,1,1)
    box:SetEdgeColor(r,g,b,1)
    box:SetHidden(false) text:SetHidden(false)
end
local function countValue(label)
    if label and label.GetText and not label:IsHidden() then
        return tonumber(label:GetText()) or 0
    end
    return 0
end
function runtime.TrackEffect(cat,i,slot,ms,now,native,phase,final,timerLabel,swapping,charge,back)
    local t=track(cat,i)
    local id=GetSlotBoundId(i,cat)
    if swapping and (not id or id==0) then release(t) runtime.Icon(slot,0) return end
    local row=casts[cat]
    if not swapping and row and row[i] and row[i].id~=id then
        if assault==row[i] then assault=nil end
        row[i]=nil
    end
    if t.cycle and (t.cycle.id~=id or not (saved.expiryFlash or saved.readyWave)) then cancel(t) end
    if not slot then if not swapping then cancel(t) end release(t) return end
    if t.slot~=slot then
        conceal(t)
        clearTimer(t)
        t.slot=slot
        if t.timer then t.timer:ClearAnchors() t.timer:SetParent(slot) t.timer:SetAnchor(CENTER,slot,CENTER,0,(not runtime.font or runtime.font=="Rajdhani Bold") and 30*.07 or 0) end
        for _,key in ipairs({"badge","number"}) do
            local c=t[key]
            if c then c:SetParent(slot) c:ClearAnchors() end
        end
        t.placed,t.badgeFont=nil,nil
    end
    if t.id~=id then release(t) t.id=id t.total=nil end

    local remain=ms
    if final and final>now then
        remain=final-now
        t.total=shalkLength[id]
    elseif ms>0 and saved.durationFill then
        local length=GetActionSlotEffectDuration and GetActionSlotEffectDuration(i,cat)
        t.total=length and length>0 and length or math.max(t.total or 0,ms)
    else t.total=nil end
    runtime.Icon(slot,remain,t.total,saved.durationFill)
    local source=sources[id]
    local n=source and counts[source[1]]
    if not n then n=GetActionSlotEffectStackCount and GetActionSlotEffectStackCount(i,cat) or 0 end
    local kind="stack"
    if shalkLength[id] then
        n=type(phase)=="number" and phase or 0
        kind="phase"
    elseif n<=0 then
        n=countValue(native)
        if n<=0 then n=countValue(charge) kind="charge" end
    end
    t.stackFull=source and n>=source[2] or false
    badge(t,n,kind)
    local ownedCharge=not back and (shalkLength[id] or countValue(charge)>0) and charge or nil
    barTimer(t,timerLabel,ms,native,ownedCharge,back)
    local cycle=t.cycle
    if not cycle then return end
    if cycle.finish and now>=cycle.finish then cancel(t) return end
    if ms>0 then
        if cycle.lit then cancel(t) return end
        cycle.deadline=final or now+ms
        cycle.waiting=nil
        return
    end
    if not cycle.deadline then
        -- A cast with no observed effect must not arm a later unrelated timer.
        if now-cycle.cast>2500 then cancel(t) end
        return
    end
    if not cycle.waiting then
        -- An early zero during a swap is not a completed effect.
        if now<cycle.deadline then return end
        cycle.waiting=true
    end
    local cd,_,global=GetSlotCooldownInfo(i,cat)
    if not cd or cd>0 or not IsSlotUsable(i,cat) then
        if cycle.lit then
            -- A shared cooldown must not discard another skill's completed cycle.
            if swapping or (global and cd and cd>0) then hideGlow(t) else cancel(t) end
        end
        return
    end
    if not cycle.lit then
        cycle.lit=now
        cycle.finish=now+NOTICE_MS
        if saved.readyWave then pulseSlot(slot,"wave") end
    end
    if saved.expiryFlash then
        t.start,t.finish=cycle.lit,cycle.finish
        if not running[t] then animate(t,now) end
    elseif t.start then
        t.start=nil
        hideGlow(t)
    end
end
