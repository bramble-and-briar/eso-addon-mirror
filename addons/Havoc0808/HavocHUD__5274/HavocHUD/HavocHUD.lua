local NAME="HavocHUD"
local em,wm=EVENT_MANAGER,WINDOW_MANAGER
local settings,stats,mirror,activeLabel,activeLine,slots,moving
local syncDragMode
local bars,lastPower={},{}
local xpRow,mountRow,nextXP= nil,nil,0
local mountPower=COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA or POWERTYPE_MOUNT_STAMINA
local originalScale,appliedScale
local nativeAlpha={}
local GOLD={.94,.76,.41,1}
local defaults={scale=100,dual=true,resources=true,x=38,y=240,barX=-1,barY=-1,effectTimers=true,cooldownTimers=true,styleIcons=true,xp=true,mount=true,dragonFrame=true}
local powerTypes={COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH,COMBAT_MECHANIC_FLAGS_MAGICKA or POWERTYPE_MAGICKA,COMBAT_MECHANIC_FLAGS_STAMINA or POWERTYPE_STAMINA}

local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function message(s) if d then d("|cEFD08AHavocHUD|r: "..s) end end
local function text(parent,name,value,font)
    local l=wm:CreateControl(name,parent,CT_LABEL)
    l:SetFont(font or "ZoFontGameSmall")
    l:SetText(value or "")
    l:SetColor(1,1,1,1)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetMouseEnabled(false)
    return l
end
local function backdrop(parent,name,r,g,b,a)
    local c=wm:CreateControl(name,parent,CT_BACKDROP)
    c:SetCenterColor(r,g,b,a); c:SetEdgeTexture("",1,1,1,0);c:SetEdgeColor(unpack(GOLD));c:SetMouseEnabled(false)
    return c
end
local function rect(c,p,x,y,w,h)
    c:ClearAnchors();c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);c:SetDimensions(w,h)
end
local function screen()
    return GuiRoot:GetWidth(),GuiRoot:GetHeight()
end
local function positionStats()
    local w,h=screen()
    settings.x=clamp(settings.x,4,math.max(4,w-268))
    local minY=settings.xp~=false and 28 or 4
    settings.y=clamp(settings.y,minY,math.max(minY,h-132))
    rect(stats,GuiRoot,settings.x,settings.y,264,128)
end
local function nativeHealth()
    return {ZO_PlayerAttributeHealth,ZO_PlayerAttributeMagicka,ZO_PlayerAttributeStamina,ZO_PlayerAttributeMountStamina}
end
local function showNative(hide,hideMount)
    local controls=nativeHealth()
    for i=1,4 do
        local c=controls[i]
        if c and c.SetAlpha and c.GetAlpha then
            if hide and (i~=4 or hideMount) then
                if nativeAlpha[c]==nil then nativeAlpha[c]=c:GetAlpha() end
                if c:GetAlpha()~=0 then c:SetAlpha(0) end
            elseif nativeAlpha[c]~=nil then
                if c:GetAlpha()==0 then c:SetAlpha(nativeAlpha[c]) end
                nativeAlpha[c]=nil
            end
        end
    end
end
local function isHud()
    -- The same native action bar is used by both input modes.
    return (SCENE_MANAGER and (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui"))) or false
end
local function updateXP()
    xpRow.bg:SetHidden(settings.xp==false)
    if settings.xp==false then return end
    local now=GetFrameTimeMilliseconds()
    if now<nextXP then return end
    nextXP=now+1000
    local level=GetUnitLevel("player")
    local cap,current,title
    if level>=50 then
        local cp=GetPlayerChampionPointsEarned()
        title="CP "..tostring(cp)
        current=GetPlayerChampionXP()
        cap=GetNumChampionXPInChampionPoint(cp)
    else
        title="STUFE "..tostring(level)
        current=GetUnitXP("player")
        cap=GetNumExperiencePointsInLevel(level)
    end
    xpRow.title:SetText(title)
    if type(current)=="number" and type(cap)=="number" and cap>0 then
        local ratio=clamp(current/cap,0,1)
        xpRow.fill:SetWidth(math.max(1,256*ratio));xpRow.fill:SetHidden(ratio<=0)
        xpRow.value:SetText(string.format("XP %.1f%%",ratio*100))
    else
        xpRow.fill:SetHidden(true);xpRow.value:SetText(level>=50 and "MAX" or "")
    end
end
local function updateStats(visible)
    local enabled=visible and settings.resources and GetUnitPower and powerTypes[1] and powerTypes[2] and powerTypes[3]
    local drawn=enabled and not IsUnitDead("player")
    local show=drawn or (enabled and moving)
    stats:SetHidden(not show)
    local mountReady=false
    if drawn and settings.mount~=false and mountPower and IsMounted() then
        local amount,total=GetUnitPower("player",mountPower)
        if type(amount)=="number" and type(total)=="number" and total>0 then
            mountReady=true
            if mountRow.current~=amount or mountRow.maximum~=total then
                mountRow.fill:SetWidth(math.max(1,256*clamp(amount/total,0,1)));mountRow.fill:SetHidden(amount<=0)
                mountRow.value:SetText(string.format("%d / %d",amount,total))
                mountRow.current,mountRow.maximum=amount,total
            end
        end
    end
    mountRow.bg:SetHidden(not mountReady)
    showNative(drawn and true or false,mountReady)
    if not show then return end
    updateXP()
    local ready=true
    for i=1,3 do
        local now,cap=GetUnitPower("player",powerTypes[i])
        if type(now)~="number" or type(cap)~="number" or cap<=0 then ready=false
        else
            local row=bars[i]
            if lastPower[i]~=now or lastPower[i+3]~=cap then
                row.fill:SetWidth(math.max(1,256*clamp(now/cap,0,1)));row.fill:SetHidden(now<=0)
                row.value:SetText(string.format("%d / %d",now,cap));lastPower[i],lastPower[i+3]=now,cap
            end
        end
    end
    if not ready and not moving then stats:SetHidden(true);showNative(false) end
end

local function fourState()
    if not GetActiveHotbarCategory or not HOTBAR_CATEGORY_PRIMARY or not HOTBAR_CATEGORY_BACKUP then return end
    local current=GetActiveHotbarCategory()
    if current==HOTBAR_CATEGORY_PRIMARY then return 1,2,HOTBAR_CATEGORY_BACKUP end
    if current==HOTBAR_CATEGORY_BACKUP then return 2,1,HOTBAR_CATEGORY_PRIMARY end
end
local function layoutBadges(c)
    local height=c.badgeHeight
    local offset=c.bothTimers and (height+1)*.5 or 0
    for _,pair in ipairs({{c.cool,-offset},{c.effect,offset}}) do
        local badge=pair[1]
        badge.bg:ClearAnchors()
        badge.bg:SetAnchor(CENTER,c.bg,CENTER,0,pair[2])
        badge.bg:SetDimensions(c.badgeWidth,height)
    end
end
local function sizeBadges(c,s)
    local font="$(BOLD_FONT)|"..math.floor(16*s+.5).."|soft-shadow-thick"
    for _,badge in ipairs({c.effect,c.cool}) do
        badge.label:SetFont(font)
    end
    c.stack:SetFont("$(BOLD_FONT)|"..math.max(12,math.floor(15*s+.5)).."|soft-shadow-thick")
    c.stack:ClearAnchors()
    c.stack:SetAnchor(TOPRIGHT,c.bg,TOPRIGHT,-2*s,1*s)
    c.stack:SetDimensions(math.floor(22*s+.5),math.floor(16*s+.5))
    c.badgeHeight,c.badgeWidth=math.floor(16*s+.5),math.floor(32*s+.5)
    layoutBadges(c)
end
local function alignMirror()
    local s=settings.scale/100
    local decorated=settings.dragonFrame~=false
    local width,height=decorated and 396 or 360,decorated and 206 or 110
    local padding=decorated and 8 or 4
    if settings.barX>=0 and settings.barY>=0 then
        local w,h=screen()
        settings.barX=clamp(settings.barX,padding,math.max(padding,w-width*s-padding))
        settings.barY=clamp(settings.barY,padding,math.max(padding,h-height*s-padding))
        rect(mirror,GuiRoot,settings.barX,settings.barY,width*s,height*s)
    else
        mirror:ClearAnchors()
        mirror:SetAnchor(BOTTOM,ZO_ActionBar1,BOTTOM,0,decorated and -8*s or 0)
        mirror:SetDimensions(width*s,height*s)
    end
    for n,row in ipairs(slots) do
        local y=((decorated and 94 or 0)+(n-1)*(decorated and 50 or 53))*s
        rect(row.number,mirror,(decorated and 69 or 55)*s,y+1*s,18*s,38*s)
        for i,c in ipairs(row.buttons) do
            local x=((decorated and 97 or 81)+(i-1)*41)*s
            local d=38*s
            rect(c.bg,mirror,x,y,d,d)
            rect(c.key,mirror,x,y+d,d,12*s)
            sizeBadges(c,s)
        end
    end
    mirror.chain:SetHidden(not decorated)
    rect(mirror.chain,mirror,86*s,75*s,224*s,128*s)
    for _,side in ipairs({{mirror.quick,5,0},{mirror.ultimate,295,2}}) do
        local c=side[1]
        local center=side[1]==mirror.quick and 63 or 333
        c.round=decorated
        c.ring:SetHidden(not decorated)
        c.disc:SetHidden(true)
        if decorated then
            rect(c.bg,mirror,(center-19)*s,33*s,38*s,38*s)
            rect(c.disc,mirror,(center-25)*s,26*s,50*s,50*s)
            rect(c.ring,mirror,(center-39)*s,13*s,78*s,78*s)
            rect(c.key,mirror,(center-16)*s,90*s,32*s,14*s)
            c.bg:SetCenterColor(0,0,0,0);c.bg:SetEdgeColor(0,0,0,0)
            if c.icon.SetMaskTexture then c.icon:SetMaskTexture("HavocHUD/Art/CircleMask.dds") end
        else
            rect(c.bg,mirror,side[2]*s,23*s,45*s,45*s)
            rect(c.key,mirror,side[2]*s,68*s,45*s,14*s)
            c.bg:SetCenterColor(.047,.052,.079,.88);c.bg:SetEdgeColor(unpack(GOLD))
            if c.icon.SetMaskTexture then c.icon:SetMaskTexture("") end
        end
        sizeBadges(c,s)
    end
    rect(mirror.ultimate.ready,mirror,(decorated and 293.5 or 278)*s,(decorated and 0 or 4)*s,79*s,18*s)
    mirror.ultimate.ready:SetFont("$(BOLD_FONT)|"..math.floor(13*s+.5).."|soft-shadow-thick")
    rect(mirror.grip,mirror,0,0,width*s,height*s)
end
local function scaleBar(enabled)
    local action=ZO_ActionBar1
    if not action or not action.GetScale or not action.SetScale then return end
    if not originalScale then originalScale=action:GetScale() end
    local desired=enabled and (originalScale*settings.scale/100) or originalScale
    if appliedScale~=desired then
        action:SetScale(desired);appliedScale=desired
        if mirror then alignMirror() end
    end
end
local beforeNativeBar
local function showNativeActionBar(hide)
    local c=ZO_ActionBar1
    if not c or not c.GetAlpha or not c.SetAlpha then return end
    if hide then
        if beforeNativeBar==nil then beforeNativeBar=c:GetAlpha() end
        if c:GetAlpha()~=0 then c:SetAlpha(0) end
    elseif beforeNativeBar~=nil then
        if c:GetAlpha()==0 then c:SetAlpha(beforeNativeBar) end
        beforeNativeBar=nil
    end
end
local function timerText(ms,short)
    if type(ms)~="number" or ms<=0 then return "" end
    if short and ms<1000 then return string.format("%.1f",math.max(.1,ms/1000)) end
    return tostring(math.ceil(ms/1000))
end
local function observedFull(c,left,full,key)
    if type(left)~="number" or left<=0 then c[key]=0;return nil end
    if type(full)=="number" and full>=left then return full end
    c[key]=math.max(c[key] or 0,left)
    return c[key]
end
local function paintTimer(c,fill,sweep,left,full,key,r,g,b,narrow)
    full=observedFull(c,left,full,key)
    local show=full~=nil and full>0
    fill:SetHidden(not show);sweep:SetHidden(not show)
    if not show then return end
    local h,w=c.bg:GetHeight()-4,c.bg:GetWidth()-4
    if h<=0 or w<=0 then return end
    local width=narrow and math.max(4,math.floor(w*.20)) or w
    local x=2+w-width
    local y=h*(1-clamp(left/full,0,1))
    rect(fill,c.bg,x,2+y,width,math.max(1,h-y))
    rect(sweep,c.bg,x,2+math.min(y,h-2),width,2)
    fill:SetCenterColor(r,g,b,narrow and .70 or .35)
    sweep:SetCenterColor(r,g,b,1)
end
-- Only the last ability actually used owns the shared global cooldown display.
-- Keep timers per weapon bar and slot, invalidating them when an ability changes.
local usedSlots,lastUsed={},nil
local function clockMs()
    return GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or GetGameTimeMilliseconds()
end
local function slotAbility(slot,category)
    if not GetSlotType or not GetSlotBoundId then return end
    local kind,id=GetSlotType(slot,category),GetSlotBoundId(slot,category)
    if ACTION_TYPE_CRAFTED_ABILITY and kind==ACTION_TYPE_CRAFTED_ABILITY then
        if not GetAbilityIdForCraftedAbilityId then return end
        id=GetAbilityIdForCraftedAbilityId(id)
    elseif kind~=ACTION_TYPE_ABILITY then return end
    if type(id)=="number" and id>0 then return id end
end
local function onAbilityUsed(_,slot)
    lastUsed=nil
    if type(slot)~="number" or slot<3 or slot>8 or not GetActiveHotbarCategory then return end
    local category=GetActiveHotbarCategory()
    if category~=HOTBAR_CATEGORY_PRIMARY and category~=HOTBAR_CATEGORY_BACKUP then return end
    local id=slotAbility(slot,category)
    if not id then return end
    local now=clockMs()
    local cast,duration=0,0
    if GetAbilityCastInfo then
        local _,ms=GetAbilityCastInfo(id,nil,"player")
        if type(ms)=="number" and ms>0 then cast=ms end
    end
    if GetAbilityDuration then
        local ms=GetAbilityDuration(id,nil,"player")
        if type(ms)=="number" and ms>0 then duration=ms end
    end
    local entry={id=id,at=now,cast=cast,duration=duration}
    usedSlots[category]=usedSlots[category] or {}
    usedSlots[category][slot]=entry
    lastUsed=entry
end
local function renderTimers(c,slot,category,valid,allowEffect)
    local effect,cd="", ""
    local effectLeft,effectFull,cdLeft,cdFull
    if valid and slot and category then
        local entries=usedSlots[category]
        local entry=entries and entries[slot]
        if entry and slotAbility(slot,category)~=entry.id then
            entries[slot]=nil
            if lastUsed==entry then lastUsed=nil end
            entry=nil
        end
        local elapsed=entry and math.max(0,clockMs()-entry.at) or 0
        if allowEffect and settings.effectTimers~=false then
            if GetActionSlotEffectTimeRemaining then
                local remaining=GetActionSlotEffectTimeRemaining(slot,category)
                if type(remaining)=="number" and remaining>0 then
                    effectLeft=remaining
                    if GetActionSlotEffectDuration then effectFull=GetActionSlotEffectDuration(slot,category) end
                    if entry then entry.nativeEffect=true end
                end
            end
            -- Cast/channel countdown, then nominal effect duration only when the
            -- game has not supplied a live effect timer for this use.
            if entry and entry.cast>elapsed then
                effectLeft,effectFull=entry.cast-elapsed,entry.cast
            elseif not effectLeft and entry and not entry.nativeEffect then
                local left=entry.duration-math.max(0,elapsed-entry.cast)
                if left>0 then effectLeft,effectFull=left,entry.duration end
            end
            effect=timerText(effectLeft,true)
        end
        if settings.cooldownTimers~=false and GetSlotCooldownInfo then
            local remaining,duration,global=GetSlotCooldownInfo(slot,category)
            local active=GetActiveHotbarCategory and GetActiveHotbarCategory()
            local ownGlobal=entry and entry==lastUsed and category==active
                and type(duration)=="number" and elapsed<=entry.cast+duration+200
            if (not allowEffect and not global) or (allowEffect and entry and (not global or ownGlobal)) then
                cd=timerText(remaining,true);cdLeft,cdFull=remaining,duration
            end
        end
    end
    c.effect.label:SetText(effect);c.effect.bg:SetHidden(effect=="")
    c.cool.label:SetText(cd);c.cool.bg:SetHidden(cd=="")
    local both=effect~="" and cd~=""
    if both~=c.bothTimers then c.bothTimers=both;layoutBadges(c) end
    paintTimer(c,c.fill,c.sweep,effectLeft,effectFull,"effectPeak",1,.69,.19,false)
    paintTimer(c,c.coolFill,c.coolSweep,cdLeft,cdFull,"coolPeak",.26,.65,1,effect~="")
end

-- ESO supplies the actual skill stack count per slot and per hotbar.
-- Keep it separate from cooldown/effect duration, including after a weapon swap.
-- Crux is a player resource effect, not an ordinary action-slot stack.
-- Effect ID is the same in HavocTimer; no dependency on that addon.
local CRUX_ID=184220
local cruxCount=0
local cruxSkills={}
local buffById,buffByName,stackInfo={},{},{}
local buffDirty,nextBuffScan=true,0
-- Documented game-effect identifiers for the three Focus morphs.
-- Reference: ESOUI Toirealach's 2023-08-21 effect ID report (not addon code).
local FOCUS_EFFECTS={122585,122586,122587}
local function plain(s)
    return (s or ""):gsub("|c%x%x%x%x%x%x",""):gsub("|r",""):lower()
end
local function rememberBuff(map,key,count,showSingle)
    if not key or key=="" then return end
    local old=map[key]
    if not old or count>old.count then map[key]={count=count,showSingle=showSingle} end
end
local function seedCrux()
    cruxCount=0;buffById,buffByName={},{}
    for i=1,GetNumBuffs("player") do
        local name,_,_,_,stack,_,_,_,_,_,id,_,own=GetUnitBuffInfo("player",i)
        local count=math.floor(tonumber(stack) or 0)
        if id==CRUX_ID then cruxCount=math.max(cruxCount,clamp(count,0,3)) end
        if id and count>0 then
            -- Only exact IDs or exact names are eligible for a general stack.
            -- Native stack metadata allows a one-stack display.
            local single=ShouldAbilityShowStacks and ShouldAbilityShowStacks(id)
            rememberBuff(buffById,id,count,single)
            if own or single or count>1 then rememberBuff(buffByName,plain(name),count,single) end
        end
    end
    buffDirty=false;nextBuffScan=clockMs()+200
end
local function refreshBuffStacks()
    if buffDirty and clockMs()>=nextBuffScan then seedCrux() end
end
local function onPlayerBuffChange()
    buffDirty=true
end
local function stackMeta(id)
    if not id then return nil end
    if stackInfo[id] then return stackInfo[id] end
    local name=plain(GetAbilityName(id,"player"))
    local desc=plain(GetAbilityDescription(id,nil,"player"))
    local focus=name:find("grimmiger fokus",1,true) or name:find("unermüdlicher fokus",1,true)
        or name:find("gnadenlose entschlossenheit",1,true) or name:find("grim focus",1,true)
        or name:find("relentless focus",1,true) or name:find("merciless resolve",1,true)
        or id==61902 or id==61919 or id==61927
    local baseName=""
    local skillType,line,index=GetSpecificSkillAbilityKeysByAbilityId(id)
    if type(skillType)=="number" and skillType>0 and type(line)=="number" and line>0 and type(index)=="number" and index>0 then
        baseName=plain(GetSkillAbilityInfo(skillType,line,index))
        if not focus then
            focus=baseName:find("grimmiger fokus",1,true) or baseName:find("grim focus",1,true)
                or baseName:find("unermüdlicher fokus",1,true) or baseName:find("relentless focus",1,true)
                or baseName:find("gnadenlose entschlossenheit",1,true) or baseName:find("merciless resolve",1,true)
        end
    end
    local hasStacks=desc:find("kumulation",1,true)~=nil or desc:find("stack",1,true)~=nil
    local ready=tonumber(desc:match("bei%s+(%d+)%s+oder%s+mehr%s+kumulationen") or desc:match("when at%s+(%d+)%s+or%s+more%s+stacks"))
    if focus and not ready then
        ready=(name:find("unermüdlicher fokus",1,true) or name:find("relentless focus",1,true) or id==61927) and 4 or 5
    end
    local meta={name=name,baseName=baseName,focus=not not focus,hasStacks=hasStacks,ready=ready}
    stackInfo[id]=meta
    return meta
end
local function matchedBuffStack(id,meta)
    if not id or not meta then return 0 end
    local exact=buffById[id]
    local named=buffByName[meta.name]
    local base=buffByName[meta.baseName]
    local n=0
    for _,v in pairs({exact,named,base}) do
        if v.count>1 or v.showSingle or meta.hasStacks or meta.focus then n=math.max(n,v.count) end
    end
    if meta.focus then
        for _,effectId in ipairs(FOCUS_EFFECTS) do
            local buff=buffById[effectId]
            if buff then n=math.max(n,buff.count) end
        end
    end
    return n
end
local function onCruxEffect(_,changeType,_,_,unitTag,_,_,stack,_,_,_,_,_,_,_,abilityId)
    if unitTag~="player" or abilityId~=CRUX_ID then return end
    if changeType==EFFECT_RESULT_FADED then cruxCount=0
    else cruxCount=clamp(tonumber(stack) or 0,0,3) end
end
local function usesCrux(id)
    if not id then return false end
    if cruxSkills[id]~=nil then return cruxSkills[id] end
    local name=(GetAbilityName(id,"player") or ""):lower()
    local desc=(GetAbilityDescription(id,nil,"player") or ""):lower()
    -- Fatecarver and all morphs, plus other skills whose native tooltip
    -- states that Crux is spent or increases their power (DE/EN).
    local found=name:find("fatecarver",1,true)~=nil or name:find("schicksalsschnitzer",1,true)~=nil
    if not found and desc:find("crux",1,true) then
        local phrases={"consumes all crux","consume all crux","consumes up to","consuming crux",
            "per crux","for each active crux","for every crux","for each crux",
            "verbraucht alle crux","verbraucht bis zu","crux verbraucht",
            "pro crux","pro aktiver crux","je crux","für jede aktive crux"}
        for _,phrase in ipairs(phrases) do
            if desc:find(phrase,1,true) then found=true;break end
        end
    end
    cruxSkills[id]=found
    return found
end
local function renderStack(c,slot,category,valid,allowEffect)
    local count,crux,readyAt=0,false,nil
    if valid and allowEffect and slot and category then
        local id=slotAbility(slot,category)
        crux=usesCrux(id)
        if crux then
            count=cruxCount;readyAt=3
        else
            local native=GetActionSlotEffectStackCount and GetActionSlotEffectStackCount(slot,category)
            if type(native)=="number" and native>0 then count=math.floor(native) end
            local meta=stackMeta(id)
            if meta then
                local actual=matchedBuffStack(id,meta)
                count=math.max(count,actual)
                if meta.focus then count=clamp(count,0,10) end
                readyAt=meta.ready
            end
        end
    end
    local colorKey=readyAt and count>=readyAt and "full" or crux and "crux" or "native"
    if c.stackColor~=colorKey then
        c.stackColor=colorKey
        if colorKey=="full" then c.stack:SetColor(.38,1,.48,1)
        elseif colorKey=="crux" then c.stack:SetColor(.68,.95,.70,1)
        else c.stack:SetColor(220/255,216/255,34/255,1) end
    end
    if count~=c.lastStack then
        c.lastStack=count
        c.stack:SetText(count>0 and tostring(count) or "")
        c.stack:SetHidden(count<=0)
    end
end
local function renderSlot(c,icon,live,slot,category,allowEffect)
    if icon~=c.lastIcon or category~=c.lastCategory then
        c.effectPeak,c.coolPeak=0,0;c.lastIcon,c.lastCategory=icon,category
    end
    if type(icon)=="string" and icon~="" then
        c.icon:SetTexture(icon);c.icon:SetHidden(false)
    else c.icon:SetHidden(true) end
    c.icon:SetAlpha(live and 1 or .57)
    if c.icon.SetDesaturation then c.icon:SetDesaturation(live and 0 or .86) end
    if c.round then c.bg:SetEdgeColor(0,0,0,0)
    elseif live then c.bg:SetEdgeColor(unpack(GOLD)) else c.bg:SetEdgeColor(.53,.56,.63,.72) end
    local valid=type(icon)=="string" and icon~=""
    renderTimers(c,slot,category,valid,allowEffect)
    renderStack(c,slot,category,valid,allowEffect)
end
-- Visual skill-style overrides only. The hotbar action, keybind and timers remain unchanged.
local styleCache={}
-- Known weapon-element and resource variants share a skill progression.
-- The primary lookup uses the client's progression API; these IDs are
-- fallbacks for variants which do not resolve directly.
local styleAliases={}
local function alias(base,...)
    for i=1,select("#",...) do styleAliases[select(i,...)]=base end
end
alias(28858,28807,28849,28854)
alias(39011,39012,39028,39018)
alias(39052,39053,39067,39073)
alias(29091,29073,29078,29089)
alias(38937,38944,38970,38978)
alias(38984,38985,38989,38993)
alias(28800,28794,28798,28799)
alias(39143,39145,39146,39147)
alias(39161,39162,39163,39167)
alias(83619,83625,83628,83630)
alias(83642,83682,83684,83686)
alias(84434,85126,85128,85130)
alias(185805,193331);alias(186366,193398);alias(183122,193397)
alias(183261,198282);alias(186189,198288);alias(186191,198292)
alias(185794,188658);alias(182977,188780);alias(185803,188787)
local function validSkillKeys(skillType,line,index)
    return type(skillType)=="number" and type(line)=="number" and line>0 and type(index)=="number" and index>0
end
local function activeStyleForKeys(skillType,line,index)
    if not validSkillKeys(skillType,line,index) then return end
    local progression=GetProgressionSkillProgressionId(skillType,line,index)
    if type(progression)~="number" or progression<=0 then return end
    local collectible=GetActiveProgressionSkillAbilityFxOverrideCollectibleId(progression)
    if type(collectible)=="number" and collectible>0 then
        local texture=GetCollectibleIcon(collectible)
        if type(texture)=="string" and texture~="" then return texture end
    end
end
local function styleForAbility(id)
    local now=GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or 0
    local entry=styleCache[id]
    if entry and now>0 and now>=entry.at and now-entry.at<900 then return entry.texture or nil end
    local function lookup(abilityId)
        local ok,result=pcall(function()
            return activeStyleForKeys(GetSpecificSkillAbilityKeysByAbilityId(abilityId))
        end)
        if ok then return result end
    end
    local texture=lookup(id)
    local base=styleAliases[id]
    if not texture and base then texture=lookup(base) end
    if not texture and GetAbilityProgressionXPInfoFromAbilityId and GetSkillAbilityIndicesFromProgressionIndex then
        local ok,result=pcall(function()
            local has,index=GetAbilityProgressionXPInfoFromAbilityId(id)
            if has and type(index)=="number" and index>0 then
                return activeStyleForKeys(GetSkillAbilityIndicesFromProgressionIndex(index))
            end
        end)
        if ok then texture=result end
    end
    styleCache[id]={at=now,texture=texture or false}
    return texture
end
local function styledSlotTexture(slot,cat)
    local original=GetSlotTexture(slot,cat)
    if not settings or settings.styleIcons==false or not GetSlotBoundId or not GetSlotType
        or not GetSpecificSkillAbilityKeysByAbilityId or not GetProgressionSkillProgressionId
        or not GetActiveProgressionSkillAbilityFxOverrideCollectibleId or not GetCollectibleIcon then return original end
    local action=GetSlotType(slot,cat)
    local id=GetSlotBoundId(slot,cat)
    if ACTION_TYPE_CRAFTED_ABILITY and action==ACTION_TYPE_CRAFTED_ABILITY then
        if GetAbilityIdForCraftedAbilityId then id=GetAbilityIdForCraftedAbilityId(id) else return original end
    elseif action~=ACTION_TYPE_ABILITY then return original end
    if type(id)~="number" or id<=0 then return original end
    return styleForAbility(id) or original
end

local function refreshUltimateReady(category)
    local c=mirror.ultimate
    local power=COMBAT_MECHANIC_FLAGS_ULTIMATE or POWERTYPE_ULTIMATE
    local equipped=power and IsSlotUsed and IsSlotUsed(8,category)
    local cost=equipped and GetSlotAbilityCost and GetSlotAbilityCost(8,power,category)
    local amount=equipped and GetUnitPower("player",power)
    local valid=type(cost)=="number" and cost>0 and type(amount)=="number" and amount>=0
    local ready=valid and amount>=cost
    c.ready:SetHidden(not valid)
    if valid then
        local value=ready and (GetCVar("language.2")=="de" and "BEREIT" or "READY") or string.format("%d/%d",amount,cost)
        if c.lastReadyText~=value then c.lastReadyText=value;c.ready:SetText(value) end
        if ready then
            c.ready:SetColor(1,.84,.30,1)
            if not c.round then c.bg:SetEdgeColor(1,.84,.30,1) end
        else
            c.ready:SetColor(.82,.83,.86,1)
        end
    end
    if c.wasUltimateReady~=ready then
        c.wasUltimateReady=ready
        c.bg:SetEdgeTexture("",1,1,ready and 2 or 1,0)
        if c.ring then
            if ready then c.ring:SetColor(1,.88,.48,1) else c.ring:SetColor(.83,.69,.43,1) end
        end
    end
end
local function refreshIcons(first)
    refreshBuffStacks()
    for n,row in ipairs(slots) do
        local cat=n==1 and HOTBAR_CATEGORY_PRIMARY or HOTBAR_CATEGORY_BACKUP
        local live=n==first
        if live then row.number:SetColor(unpack(GOLD)) else row.number:SetColor(.68,.70,.74,.85) end
        for i,c in ipairs(row.buttons) do
            local icon=styledSlotTexture(i+2,cat)
            renderSlot(c,icon,live,i+2,cat,true)
            c.key:SetHidden(not live)
        end
    end
    local q=GetCurrentQuickslot and GetCurrentQuickslot()
    local qcat=HOTBAR_CATEGORY_QUICKSLOT_WHEEL
    local icon=q and qcat and GetSlotTexture(q,qcat)
    renderSlot(mirror.quick,icon,true,q,qcat,false)
    local current=first==1 and HOTBAR_CATEGORY_PRIMARY or HOTBAR_CATEGORY_BACKUP
    renderSlot(mirror.ultimate,styledSlotTexture(8,current),true,8,current,true)
    refreshUltimateReady(current)
end
local lastBindingMode,nextBindingRefresh
local function refreshBindingLabels(gamepad)
    local now=GetFrameTimeMilliseconds()
    if lastBindingMode==gamepad and nextBindingRefresh and now<nextBindingRefresh then return end
    lastBindingMode,nextBindingRefresh=gamepad,now+500
    local function binding(slot,fallback)
        if not gamepad then return fallback end
        local get=ZO_Keybindings_GetHighestPriorityBindingStringFromAction
        if not get then return "" end
        local ok,value=pcall(get,"GAMEPAD_ACTION_BUTTON_"..slot,KEYBIND_TEXT_OPTIONS_ABBREVIATED_NAME,KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP,true,false,85)
        if not ok or not value or value=="" then
            ok,value=pcall(get,"ACTION_BUTTON_"..slot,KEYBIND_TEXT_OPTIONS_ABBREVIATED_NAME,KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP,true,false,85)
        end
        if ok and type(value)=="string" and value~="" then return value end
        if slot==8 and ZO_Keybindings_GenerateIconKeyMarkup and KEY_GAMEPAD_LEFT_SHOULDER and KEY_GAMEPAD_RIGHT_SHOULDER then
            return ZO_Keybindings_GenerateIconKeyMarkup(KEY_GAMEPAD_LEFT_SHOULDER,70).."+"..ZO_Keybindings_GenerateIconKeyMarkup(KEY_GAMEPAD_RIGHT_SHOULDER,70)
        end
        return ""
    end
    for i=1,5 do
        local value=binding(i+2,tostring(i))
        for _,row in ipairs(slots) do row.buttons[i].key:SetText(value) end
    end
    mirror.quick.key:SetText(binding(9,"Q"))
    mirror.ultimate.key:SetText(binding(8,"R"))
end
-- Only the player's positive effects, never target effects or negative effects.
local nativeBuffAlpha=nil
local function hideNativeGamepadBuffs(hide)
    local selfContainer=ZO_BuffDebuffTopLevel and ZO_BuffDebuffTopLevel:GetNamedChild("SelfContainer")
    local buffs=selfContainer and selfContainer:GetNamedChild("Container1")
    if not buffs then return end
    if hide then
        if nativeBuffAlpha==nil then nativeBuffAlpha=buffs:GetAlpha() end
        if buffs:GetAlpha()~=0 then buffs:SetAlpha(0) end
    elseif nativeBuffAlpha~=nil then
        if buffs:GetAlpha()==0 then buffs:SetAlpha(nativeBuffAlpha) end
        nativeBuffAlpha=nil
    end
end
local function update()
    if not settings then return end
    local hud=isHud()
    local gamepad=IsInGamepadPreferredMode and IsInGamepadPreferredMode() or false
    hideNativeGamepadBuffs(hud and gamepad)
    syncDragMode(hud and not gamepad and SCENE_MANAGER:IsShowing("hudui"))
    scaleBar(hud and not gamepad)
    if mirror then
        local a=fourState()
        local shown=hud and settings.dual and a~=nil and GetSlotTexture and (moving or not ZO_ActionBar1:IsHidden())
        if shown then refreshBindingLabels(gamepad);refreshIcons(a) end
        mirror:SetHidden(not shown);showNativeActionBar(shown and true or false)
    end
    updateStats(hud)
end

local dragX,dragY,dragLeft,dragTop
local function stopDrag()
    dragX,dragY=nil,nil
    if em.UnregisterForUpdate then em:UnregisterForUpdate(NAME.."Drag") end
end
local function mousePosition()
    if GetUIMousePosition then return GetUIMousePosition() end
    if wm.GetMousePosition then return wm:GetMousePosition() end
end
local function startDrag(grip,key)
    if not moving or (key and key~=MOUSE_BUTTON_INDEX_LEFT) then return end
    stopDrag()
    dragX,dragY=mousePosition()
    if not dragX or not dragY then return end
    local isBar=mirror and grip==mirror.grip
    local window=isBar and mirror or stats
    dragLeft,dragTop=window:GetLeft(),window:GetTop()
    em:RegisterForUpdate(NAME.."Drag",16,function()
        if not moving or not dragX or not isHud() or window:IsHidden() then stopDrag();return end
        local x,y=mousePosition()
        if not x or not y then return end
        local left,top=math.max(4,dragLeft+x-dragX),math.max(4,dragTop+y-dragY)
        if isBar then settings.barX,settings.barY=left,top;alignMirror()
        else settings.x,settings.y=left,top;positionStats() end
    end)
end
syncDragMode=function(enabled)
    if moving==enabled then return end
    moving=enabled
    stats:SetMouseEnabled(moving)
    stats.grip:SetMouseEnabled(moving)
    stats.grip:SetHidden(not moving)
    if mirror then
        mirror:SetMouseEnabled(moving)
        mirror.grip:SetMouseEnabled(moving)
        mirror.grip:SetHidden(not moving)
    end
    if not moving then stopDrag() end
end
local function saveScale(n)
    settings.scale=clamp(math.floor(n),70,300)
end
local function reset()
    saveScale(100)
    settings.dual,settings.resources,settings.x,settings.y=true,true,38,240
    settings.barX,settings.barY=-1,-1
    stopDrag()
    positionStats();if mirror then alignMirror() end;update()
end
local function build()
    stats=wm:CreateTopLevelWindow(NAME.."Resources")
    stats:SetDrawLayer(DL_OVERLAY); stats:SetMouseEnabled(false);stats:SetHidden(true)
    local names={"LEBEN","MAGICKA","AUSDAUER"}
    local colors={{.69,.13,.17},{.15,.42,.76},{.24,.58,.23}}
    for i=1,3 do
        local bg=backdrop(stats,NAME.."Resource"..i,.05,.06,.085,.94)
        rect(bg,stats,2,2+(i-1)*31,260,27)
        local fill=wm:CreateControl(nil,bg,CT_TEXTURE)
        fill:SetAnchor(TOPLEFT,bg,TOPLEFT,2,2);fill:SetDimensions(1,23);fill:SetColor(colors[i][1],colors[i][2],colors[i][3],.95)
        fill:SetMouseEnabled(false)
        local t=text(bg,nil,names[i],"ZoFontGameSmall");rect(t,bg,7,0,105,27)
        local value=text(bg,nil,"","ZoFontGameBold");rect(value,bg,110,0,143,27);value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        bars[i]={fill=fill,value=value}
    end
    local function extraRow(key,y,h,r,g,b,title)
        local bg=backdrop(stats,NAME..key,.05,.06,.085,.94)
        rect(bg,stats,2,y,260,h)
        local fill=wm:CreateControl(nil,bg,CT_TEXTURE)
        fill:SetAnchor(TOPLEFT,bg,TOPLEFT,2,2);fill:SetDimensions(1,h-4);fill:SetColor(r,g,b,.95);fill:SetMouseEnabled(false)
        local heading=text(bg,nil,title,"ZoFontGameSmall");rect(heading,bg,7,0,125,h)
        local value=text(bg,nil,"","ZoFontGameBold");rect(value,bg,135,0,118,h);value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        bg:SetHidden(true)
        return {bg=bg,fill=fill,title=heading,value=value}
    end
    xpRow=extraRow("XP",-24,22,.58,.42,.12,"STUFE")
    mountRow=extraRow("Mount",95,27,.62,.40,.18,"REITTIER")
    stats.grip=wm:CreateControl(NAME.."ResourceGrip",stats,CT_CONTROL)
    rect(stats.grip,stats,0,-24,264,150)
    stats.grip:SetMouseEnabled(false)
    stats.grip:SetHidden(true)
    stats.grip:SetHandler("OnMouseDown",startDrag)
    stats.grip:SetHandler("OnMouseUp",stopDrag)
    if EVENT_GLOBAL_MOUSE_UP then
        em:RegisterForEvent(NAME.."Drag",EVENT_GLOBAL_MOUSE_UP,function(_,key)
            if not key or key==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end
        end)
    end
    positionStats()
    if not ZO_ActionBar1 then return end
    mirror=wm:CreateTopLevelWindow(NAME.."Backup")
    mirror:SetDrawLayer(DL_OVERLAY);mirror:SetMouseEnabled(false);mirror:SetHidden(true)
    -- Original procedural chain mesh as a static transparent DDS; no update work.
    mirror.chain=wm:CreateControl(nil,mirror,CT_TEXTURE)
    mirror.chain:SetTexture("HavocHUD/Art/ChainFrame.dds")
    mirror.chain:SetTextureCoords(0,448/512,0,1)
    mirror.chain:SetDrawTier(DT_LOW);mirror.chain:SetDrawLayer(DL_OVERLAY);mirror.chain:SetDrawLevel(1)
    mirror.chain:SetMouseEnabled(false)
    local function cell(key,large)
        local bg=backdrop(mirror,nil,.047,.052,.079,.88)
        local icon=wm:CreateControl(nil,bg,CT_TEXTURE)
        icon:SetAnchor(TOPLEFT,bg,TOPLEFT,2,2);icon:SetAnchor(BOTTOMRIGHT,bg,BOTTOMRIGHT,-2,-2)
        icon:SetMouseEnabled(false)
        local label=text(mirror,nil,key,large and "ZoFontGameBold" or "ZoFontGameSmall")
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        -- Explicit overlay layers: the original blank textures could be
        -- invisible or behind the icon. Backdrops have a real colored fill.
        local function timerOverlay(level)
            local c=wm:CreateControl(nil,bg,CT_BACKDROP)
            c:SetMouseEnabled(false);c:SetHidden(true)
            c:SetEdgeTexture("",1,1,1,0);c:SetEdgeColor(0,0,0,0)
            c:SetDrawTier(DT_MEDIUM);c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(level)
            return c
        end
        local fill,sweep=timerOverlay(2),timerOverlay(3)
        local coolFill,coolSweep=timerOverlay(4),timerOverlay(5)
        local function badge(r,g,b)
            local strip=wm:CreateControl(nil,bg,CT_CONTROL)
            strip:SetMouseEnabled(false)
            strip:SetDrawTier(DT_HIGH);strip:SetDrawLayer(DL_OVERLAY);strip:SetDrawLevel(6);strip:SetHidden(true)
            local number=text(strip,nil,"","ZoFontGameSmall")
            number:SetAnchorFill(strip);number:SetDrawTier(DT_HIGH);number:SetDrawLayer(DL_OVERLAY);number:SetDrawLevel(7);number:SetHorizontalAlignment(TEXT_ALIGN_CENTER);number:SetColor(r,g,b,1)
            return {bg=strip,label=number}
        end
        local stack=text(bg,nil,"","ZoFontGameBold")
        stack:SetDrawTier(DT_HIGH);stack:SetDrawLayer(DL_OVERLAY);stack:SetDrawLevel(9)
        stack:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        stack:SetColor(220/255,216/255,34/255,1)
        stack:SetHidden(true)
        return {bg=bg,icon=icon,key=label,fill=fill,sweep=sweep,coolFill=coolFill,coolSweep=coolSweep,cool=badge(.55,.84,1),effect=badge(1,.82,.39),stack=stack,lastStack=0}
    end
    mirror.quick=cell("Q",true)
    mirror.ultimate=cell("R",true)
    for _,c in ipairs({mirror.quick,mirror.ultimate}) do
        c.disc=wm:CreateControl(nil,mirror,CT_TEXTURE)
        c.disc:SetTexture("EsoUI/Art/Crafting/blackcircle.dds")
        c.disc:SetDrawTier(DT_LOW);c.disc:SetDrawLevel(0);c.disc:SetMouseEnabled(false)
        c.ring=wm:CreateControl(nil,mirror,CT_TEXTURE)
        c.ring:SetTexture("EsoUI/Art/Screens_App/Gamepad/Ouroboros_Loading-128.dds")
        c.ring:SetColor(.83,.69,.43,1)
        c.ring:SetDrawTier(DT_HIGH);c.ring:SetDrawLayer(DL_OVERLAY);c.ring:SetDrawLevel(8)
        c.ring:SetMouseEnabled(false)
    end
    mirror.ultimate.ready=text(mirror,nil,"","ZoFontGameSmall")
    mirror.ultimate.ready:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    mirror.ultimate.ready:SetHidden(true)
    mirror.grip=wm:CreateControl(NAME.."BarGrip",mirror,CT_CONTROL)
    mirror.grip:SetMouseEnabled(false)
    mirror.grip:SetHidden(true)
    mirror.grip:SetHandler("OnMouseDown",startDrag)
    mirror.grip:SetHandler("OnMouseUp",stopDrag)
    slots={}
    for n=1,2 do
        local number=text(mirror,NAME.."BarNumber"..n,tostring(n),"ZoFontGameBold")
        number:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        local row={number=number,buttons={}}
        for i=1,5 do row.buttons[i]=cell(tostring(i),false) end
        slots[n]=row
    end
    alignMirror()

end
local function options()
    local lam=LibAddonMenu2
    if not lam then return end
    lam:RegisterAddonPanel(NAME.."Settings",{type="panel",name="Havoc HUD",displayName="Havoc HUD",author="Havoc",version="0.2.12",registerForRefresh=true})
    lam:RegisterOptionControls(NAME.."Settings",{
        {type="slider",name="Größe der Waffenleisten",min=70,max=300,step=5,default=100,getFunc=function()return settings.scale end,
            setFunc=function(n)saveScale(n);update() end},
        {type="checkbox",name="Effektdauer anzeigen (Gold)",default=true,getFunc=function()return settings.effectTimers end,
            setFunc=function(v)settings.effectTimers=v;update() end},
        {type="checkbox",name="Abklingzeit anzeigen (Blau)",default=true,getFunc=function()return settings.cooldownTimers end,
            setFunc=function(v)settings.cooldownTimers=v;update() end},
        {type="checkbox",name="Aktive Skill-Stile als Symbole anzeigen",default=true,getFunc=function()return settings.styleIcons~=false end,
            setFunc=function(v)settings.styleIcons=v;styleCache={};update()end},
        {type="checkbox",name="Drachenringe und Kettenrahmen",default=true,getFunc=function()return settings.dragonFrame~=false end,
            setFunc=function(v)settings.dragonFrame=v;if mirror then alignMirror() end;update()end},
        {type="checkbox",name="Havoc-Waffenleisten statt ESO anzeigen",default=true,getFunc=function()return settings.dual end,
            setFunc=function(v)settings.dual=v;update()end},
        {type="checkbox",name="Leben, Magicka und Ausdauer als Stapel anzeigen",default=true,getFunc=function()return settings.resources end,
            setFunc=function(v)settings.resources=v;update()end},
        {type="checkbox",name="Erfahrungsleiste anzeigen",default=true,getFunc=function()return settings.xp~=false end,
            setFunc=function(v)settings.xp=v;nextXP=0;positionStats();update()end},
        {type="checkbox",name="Reittier-Ausdauer anzeigen",default=true,getFunc=function()return settings.mount~=false end,
            setFunc=function(v)settings.mount=v;update()end},
        {type="button",name="Position der Waffenleisten zuruecksetzen",func=function()
            settings.barX,settings.barY=-1,-1;if mirror then alignMirror() end end},
        {type="button",name="Position zurücksetzen",func=function()settings.x,settings.y=38,240;positionStats()end},
    })
end
em:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,function(_,addon)
    if addon~=NAME then return end
    em:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    settings=ZO_SavedVars:NewAccountWide("HavocHUDSavedVars",1,nil,defaults)
    -- One-time migration: restore the two timer displays the player requested.
    if not settings.timerRestoreV2 then
        settings.effectTimers=true;settings.cooldownTimers=true;settings.timerRestoreV2=true
    end
    if not settings.ownPreferencesV1 then
        local oldRoot=HavocHUDSettings
        local oldProfile=type(oldRoot)=="table" and oldRoot.Default
        local oldAccount=type(oldProfile)=="table" and oldProfile[GetDisplayName()]
        local own=type(oldAccount)=="table" and oldAccount["$AccountWide"]
        if type(own)=="table" then
            for key in pairs(defaults) do if own[key]~=nil then settings[key]=own[key] end end
        end
        -- Read the legacy account-wide backup without opening or editing another addon's SavedVariables.
        local root=HavocInventarSettings
        local profile=type(root)=="table" and root.Default
        local account=type(profile)=="table" and profile[GetDisplayName()]
        local legacy=type(account)=="table" and account["$AccountWide"]
        if type(legacy)=="table" then
            saveScale(tonumber(legacy.havocHUDScale) or tonumber(settings.scale) or 100)
            local position=legacy.havocHUDPositions
            if type(position)=="table" then
                for _,k in ipairs({"x","y","barX","barY"}) do settings[k]=tonumber(position[k]) or settings[k] end
            end
        end
        settings.ownPreferencesV1=true
    end
    saveScale(tonumber(settings.scale) or 100)
    local function init()
        seedCrux();cruxSkills={};stackInfo={}
        zo_callLater(seedCrux,300)
        if stats then return end
        build();options()
        em:RegisterForUpdate(NAME,90,update)
        em:RegisterForEvent(NAME.."XP",EVENT_EXPERIENCE_UPDATE,function() nextXP=0 end)
        em:RegisterForEvent(NAME,EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED,update)
        em:RegisterForEvent(NAME.."StyleIcons",EVENT_COLLECTIBLE_UPDATED,function() styleCache={};update() end)
        em:RegisterForEvent(NAME.."Used",EVENT_ACTION_SLOT_ABILITY_USED,onAbilityUsed)
        em:RegisterForEvent(NAME.."Effects",EVENT_ACTION_SLOT_EFFECT_UPDATE,update)
        em:RegisterForEvent(NAME.."EffectClear",EVENT_ACTION_SLOT_EFFECTS_CLEARED,update)
        em:RegisterForEvent(NAME.."Crux",EVENT_EFFECT_CHANGED,onCruxEffect)
        em:AddFilterForEvent(NAME.."Crux",EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player",REGISTER_FILTER_ABILITY_ID,CRUX_ID)
        em:RegisterForEvent(NAME.."SkillBuffStacks",EVENT_EFFECT_CHANGED,onPlayerBuffChange)
        em:AddFilterForEvent(NAME.."SkillBuffStacks",EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
        update()
    end
    em:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,init)
    SLASH_COMMANDS["/havocleisten"]=function(arg)
        if not stats then return end
        arg=(arg or ""):lower()
        if arg=="bewegen" then message("Punkt druecken, Block mit links ziehen, loslassen.")
        elseif arg=="reset" then reset()
        elseif arg=="effekte" then settings.effectTimers=not settings.effectTimers;update()
        elseif arg=="cooldowns" then settings.cooldownTimers=not settings.cooldownTimers;update()
        elseif arg=="skillskins" then settings.styleIcons=settings.styleIcons==false;styleCache={};update();message(settings.styleIcons and "Skill-Stile an." or "Skill-Stile aus.")
        elseif arg=="rahmen" then settings.dragonFrame=settings.dragonFrame==false;if mirror then alignMirror() end;update();message(settings.dragonFrame and "Drachenrahmen an." or "Drachenrahmen aus.")
        elseif arg=="xp" then settings.xp=settings.xp==false;nextXP=0;positionStats();update()
        elseif arg=="reittier" then settings.mount=settings.mount==false;update()
        elseif arg=="werte" then settings.resources=not settings.resources;update()
        elseif tonumber(arg) then saveScale(tonumber(arg));update()
        elseif mirror and arg:match("^leiste%s+%d+%s+%d+$") then
            local x,y=arg:match("^leiste%s+(%d+)%s+(%d+)$")
            settings.barX,settings.barY=tonumber(x),tonumber(y);alignMirror()
        elseif arg:match("^pos%s+%d+%s+%d+$") then
            local x,y=arg:match("^pos%s+(%d+)%s+(%d+)$")
            settings.x,settings.y=tonumber(x),tonumber(y);positionStats()
        else message("/havocleisten 100 = Größe · /havocleisten bewegen · /havocleisten werte · /havocleisten reset")
        end
    end
end)
