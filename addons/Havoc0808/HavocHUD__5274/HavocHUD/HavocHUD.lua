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
local defaults={scale=100,dual=true,resources=true,x=38,y=240,barX=-1,barY=-1,effectTimers=true,cooldownTimers=true,styleIcons=true,xp=true,mount=true}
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
    if IsInGamepadPreferredMode and IsInGamepadPreferredMode() then return false end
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
    c.badgeHeight,c.badgeWidth=math.floor(16*s+.5),math.floor(32*s+.5)
    layoutBadges(c)
end
local function alignMirror()
    local s=settings.scale/100
    if settings.barX>=0 and settings.barY>=0 then
        local w,h=screen()
        settings.barX=clamp(settings.barX,4,math.max(4,w-360*s-4))
        settings.barY=clamp(settings.barY,4,math.max(4,h-110*s-4))
        rect(mirror,GuiRoot,settings.barX,settings.barY,360*s,110*s)
    else
        mirror:ClearAnchors()
        mirror:SetAnchor(BOTTOM,ZO_ActionBar1,BOTTOM,0,0)
        mirror:SetDimensions(360*s,110*s)
    end
    for n,row in ipairs(slots) do
        local y=(n-1)*53*s
        rect(row.number,mirror,55*s,y+1*s,25*s,38*s)
        for i,c in ipairs(row.buttons) do
            local x=(81+(i-1)*41)*s
            local d=38*s
            rect(c.bg,mirror,x,y,d,d)
            rect(c.key,mirror,x,y+d,d,12*s)
            sizeBadges(c,s)
        end
    end
    local sideY=23*s
    for _,side in ipairs({{mirror.quick,5},{mirror.ultimate,295}}) do
        rect(side[1].bg,mirror,side[2]*s,sideY,45*s,45*s)
        rect(side[1].key,mirror,side[2]*s,sideY+45*s,45*s,14*s)
        sizeBadges(side[1],s)
    end
    rect(mirror.grip,mirror,0,0,360*s,110*s)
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

local function renderSlot(c,icon,live,slot,category,allowEffect)
    if icon~=c.lastIcon or category~=c.lastCategory then
        c.effectPeak,c.coolPeak=0,0;c.lastIcon,c.lastCategory=icon,category
    end
    if type(icon)=="string" and icon~="" then
        c.icon:SetTexture(icon);c.icon:SetHidden(false)
    else c.icon:SetHidden(true) end
    c.icon:SetAlpha(live and 1 or .57)
    if c.icon.SetDesaturation then c.icon:SetDesaturation(live and 0 or .86) end
    if live then c.bg:SetEdgeColor(unpack(GOLD)) else c.bg:SetEdgeColor(.53,.56,.63,.72) end
    renderTimers(c,slot,category,type(icon)=="string" and icon~="",allowEffect)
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

local function refreshIcons(first)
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
end
local function update()
    if not settings then return end
    local hud=isHud()
    syncDragMode(hud and SCENE_MANAGER:IsShowing("hudui"))
    scaleBar(hud)
    if mirror then
        local a=fourState()
        local shown=hud and settings.dual and a~=nil and GetSlotTexture and (moving or not ZO_ActionBar1:IsHidden())
        if shown then refreshIcons(a) end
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
        return {bg=bg,icon=icon,key=label,fill=fill,sweep=sweep,coolFill=coolFill,coolSweep=coolSweep,cool=badge(.55,.84,1),effect=badge(1,.82,.39)}
    end
    mirror.quick=cell("Q",true)
    mirror.ultimate=cell("R",true)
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
    lam:RegisterAddonPanel(NAME.."Settings",{type="panel",name="Havoc HUD",displayName="Havoc HUD",author="Havoc",version="0.1.9",registerForRefresh=true})
    lam:RegisterOptionControls(NAME.."Settings",{
        {type="slider",name="Größe der Waffenleisten",min=70,max=300,step=5,default=100,getFunc=function()return settings.scale end,
            setFunc=function(n)saveScale(n);update() end},
        {type="checkbox",name="Effektdauer anzeigen (Gold)",default=true,getFunc=function()return settings.effectTimers end,
            setFunc=function(v)settings.effectTimers=v;update() end},
        {type="checkbox",name="Abklingzeit anzeigen (Blau)",default=true,getFunc=function()return settings.cooldownTimers end,
            setFunc=function(v)settings.cooldownTimers=v;update() end},
        {type="checkbox",name="Aktive Skill-Stile als Symbole anzeigen",default=true,getFunc=function()return settings.styleIcons~=false end,
            setFunc=function(v)settings.styleIcons=v;styleCache={};update()end},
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
        if stats then return end
        build();options()
        em:RegisterForUpdate(NAME,90,update)
        em:RegisterForEvent(NAME.."XP",EVENT_EXPERIENCE_UPDATE,function() nextXP=0 end)
        em:RegisterForEvent(NAME,EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED,update)
        em:RegisterForEvent(NAME.."StyleIcons",EVENT_COLLECTIBLE_UPDATED,function() styleCache={};update() end)
        em:RegisterForEvent(NAME.."Used",EVENT_ACTION_SLOT_ABILITY_USED,onAbilityUsed)
        em:RegisterForEvent(NAME.."Effects",EVENT_ACTION_SLOT_EFFECT_UPDATE,update)
        em:RegisterForEvent(NAME.."EffectClear",EVENT_ACTION_SLOT_EFFECTS_CLEARED,update)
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
