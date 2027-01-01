local HavocBigPack, BOTTOMLEFT, BOTTOMRIGHT, CT_LABEL, DL_OVERLAY, GetFrameTimeMilliseconds, GetSlotBoundId, HOTBAR_CATEGORY_BACKUP = HavocBigPack, BOTTOMLEFT, BOTTOMRIGHT, CT_LABEL, DL_OVERLAY, GetFrameTimeMilliseconds, GetSlotBoundId, HOTBAR_CATEGORY_BACKUP
local HOTBAR_CATEGORY_COMPANION, HOTBAR_CATEGORY_PRIMARY, MOUSE_BUTTON_INDEX_LEFT, TEXT_ALIGN_CENTER, TOPLEFT, TOPRIGHT, ipairs, math = HOTBAR_CATEGORY_COMPANION, HOTBAR_CATEGORY_PRIMARY, MOUSE_BUTTON_INDEX_LEFT, TEXT_ALIGN_CENTER, TOPLEFT, TOPRIGHT, ipairs, math
local type, unpack = type, unpack
-- Havoc BigPack: compact dual action bars. Display only; ESO handles every activation.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local settings,root,dragGrip,quick,ultimate,companion,rows,drag,previousNativeAlpha
local width,height=0,0
local bindingLabels={}
local nativeParts,suppressNative={},false
local nextBuffScan,cruxCount=0,0
local buffById,buffByName,stackMeta={},{},{}
local lastUsedSlot,lastUsedCategory,lastUsedAt
local GOLD={.94,.76,.39,1}
local DIM={.42,.26,.13,.95}
local function clamp(n,a,b) return math.max(a,math.min(b,n)) end
local function rect(c,p,x,y,w,h)
    c:ClearAnchors();if p==GuiRoot then HavocBigPack.StableUI.Anchor(c,TOPLEFT,p,TOPLEFT,x,y) else c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y) end;c:SetDimensions(w,h)
end
local function backdrop(p,body)
    local c=WM:CreateControl(nil,p,CT_BACKDROP)
    c:SetEdgeTexture("",1,1,1,0);c:SetCenterColor(unpack(body))
    c:SetEdgeColor(unpack(GOLD));c:SetMouseEnabled(false)
    return c
end
local function cell(key,isUltimate,bindingAction,gamepadAction)
    local frame=backdrop(root,{.095,.018,.024,.98})
    local icon=WM:CreateControl(nil,frame,CT_TEXTURE)
    icon:SetAnchor(TOPLEFT,frame,TOPLEFT,2,2);icon:SetAnchor(BOTTOMRIGHT,frame,BOTTOMRIGHT,-2,-2)
    icon:SetMouseEnabled(false)
    local shade=backdrop(frame,{.72,.035,.065,.58});shade:SetEdgeColor(0,0,0,0)
    shade:SetAnchorFill(frame);shade:SetDrawLayer(DL_OVERLAY);shade:SetHidden(true)
    local timer=WM:CreateControl(nil,frame,CT_LABEL)
    timer:SetAnchorFill(frame);timer:SetFont("ZoFontGameBold");timer:SetColor(.98,.85,.53,1)
    timer:SetHorizontalAlignment(TEXT_ALIGN_CENTER);timer:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    timer:SetDrawLayer(DL_OVERLAY);timer:SetDrawLevel(3);timer:SetMouseEnabled(false);timer:SetHidden(true)
    local edge=backdrop(frame,{1,.16,.18,.95});edge:SetEdgeColor(0,0,0,0);edge:SetDrawLayer(DL_OVERLAY);edge:SetDrawLevel(2);edge:SetHidden(true)
    local stack=WM:CreateControl(nil,frame,CT_LABEL)
    stack:SetAnchor(TOPRIGHT,frame,TOPRIGHT,key=="Q" and -4 or -9,key=="Q" and 3 or 2);stack:SetDimensions(27,22);stack:SetFont("$(BOLD_FONT)|20|soft-shadow-thick");stack:SetVerticalAlignment(TEXT_ALIGN_CENTER);stack:SetHorizontalAlignment(TEXT_ALIGN_RIGHT);stack:SetColor(1,.82,.39,1);stack:SetMouseEnabled(false);stack:SetDrawLayer(DL_OVERLAY);stack:SetDrawLevel(4);stack:SetHidden(true)
    if bindingAction then
        local keyLabel=WM:CreateControl(nil,frame,CT_LABEL)
        keyLabel:SetAnchor(BOTTOMLEFT,frame,TOPLEFT,0,-1)
        keyLabel:SetAnchor(BOTTOMRIGHT,frame,TOPRIGHT,0,-1)
        keyLabel:SetHeight(17);keyLabel:SetFont("$(BOLD_FONT)|14|soft-shadow-thick")
        keyLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER);keyLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        keyLabel:SetColor(.98,.85,.53,1);keyLabel:SetDrawLayer(DL_OVERLAY);keyLabel:SetDrawLevel(5)
        keyLabel:SetMouseEnabled(false);keyLabel:SetHidden(true)
        bindingLabels[#bindingLabels+1]={label=keyLabel,action=bindingAction,gamepad=gamepadAction}
    end
    local charge,chargeFill,chargeBg
    if isUltimate then
        local chargePlate=backdrop(frame,{.025,.01,.015,.90})
        chargePlate:SetAnchor(TOPLEFT,frame,TOPLEFT,2,2);chargePlate:SetAnchor(TOPRIGHT,frame,TOPRIGHT,-2,2)
        chargePlate:SetHeight(19);chargePlate:SetEdgeColor(0,0,0,0);chargePlate:SetDrawLayer(DL_OVERLAY);chargePlate:SetDrawLevel(3)
        charge=WM:CreateControl(nil,chargePlate,CT_LABEL)
        charge:SetAnchorFill(chargePlate);charge:SetFont("$(BOLD_FONT)|16|soft-shadow-thick")
        charge:SetHorizontalAlignment(TEXT_ALIGN_CENTER);charge:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        charge:SetDrawLayer(DL_OVERLAY);charge:SetDrawLevel(5);charge:SetMouseEnabled(false)
        charge.plate=chargePlate;chargePlate:SetHidden(true)
        chargeBg=backdrop(frame,{.02,.01,.015,.95});chargeBg:SetEdgeColor(0,0,0,0)
        chargeBg:SetAnchor(BOTTOMLEFT,frame,BOTTOMLEFT,2,-2);chargeBg:SetAnchor(BOTTOMRIGHT,frame,BOTTOMRIGHT,-2,-2)
        chargeBg:SetHeight(4);chargeBg:SetDrawLayer(DL_OVERLAY);chargeBg:SetDrawLevel(5);chargeBg:SetHidden(true)
        chargeFill=backdrop(chargeBg,{.94,.76,.39,1});chargeFill:SetEdgeColor(0,0,0,0)
        chargeFill:SetAnchor(TOPLEFT,chargeBg,TOPLEFT,0,0);chargeFill:SetHeight(4);chargeFill:SetDrawLayer(DL_OVERLAY);chargeFill:SetDrawLevel(6)
    end
    return {frame=frame,icon=icon,shade=shade,timer=timer,edge=edge,stack=stack,peak=0,charge=charge,chargeBg=chargeBg,chargeFill=chargeFill}
end
-- ESO's own binding helper resolves the current key, mouse button and modifiers.
-- Recompute only on binding/input events, not during the 60ms ability timer.
local function refreshBindings()
    local visible=settings.showBindings~=false
    local gamepad=ZO_Keybindings_ShouldUseGamepadAction()
    for _,entry in ipairs(bindingLabels) do
        local value
        if visible then
            local texture=gamepad and KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP or KEYBIND_TEXTURE_OPTIONS_NONE
            if gamepad and entry.gamepad then
                value=ZO_Keybindings_GetHighestPriorityBindingStringFromAction(entry.gamepad,KEYBIND_TEXT_OPTIONS_ABBREVIATED_NAME,texture,nil,nil,70)
            end
            if not value or value=="" then
                value=ZO_Keybindings_GetHighestPriorityBindingStringFromAction(entry.action,KEYBIND_TEXT_OPTIONS_ABBREVIATED_NAME,texture,nil,nil,70)
            end
        end
        entry.label:SetText(value or "")
        entry.label:SetHidden(not visible or not value or value=="")
    end
end
local function position()
    local scale=clamp(settings.scale,70,250)/100
    local sw,sh=HavocBigPack.StableUI.Width(),HavocBigPack.StableUI.Height()
    local w,h=width*scale,height*scale
    local x=settings.x or (sw-w)/2
    local y=settings.y or (sh-h-22)
    x=clamp(x,0,math.max(0,sw-w));y=clamp(y,0,math.max(0,sh-h))
    root:ClearAnchors();HavocBigPack.StableUI.Anchor(root,TOPLEFT,GuiRoot,TOPLEFT,x,y);HavocBigPack.StableUI.SetScale(root,scale)
    root:SetDimensions(width,height)
    settings.x,settings.y=x,y
end
local function layout()
    local size,gap=47,2
    local side=64
    local y=settings.showBindings~=false and 19 or 0
    local gx=side+7
    local totalHeight=2*size+gap
    quick.logicalSize=side;ultimate.logicalSize=side;companion.logicalSize=side
    rect(quick.frame,root,0,y+(totalHeight-side)/2,side,side)
    for n,row in ipairs(rows) do
        for i,c in ipairs(row) do c.logicalSize=size;rect(c.frame,root,gx+(i-1)*(size+gap),y+(n-1)*(size+gap),size,size) end
    end
    local rx=gx+5*(size+gap)+5
    rect(ultimate.frame,root,rx,y+(totalHeight-side)/2,side,side)
    rect(companion.frame,root,rx+side+6,y+(totalHeight-side)/2,side,side)
    width=rx+2*side+6;height=totalHeight+y
    dragGrip:ClearAnchors();dragGrip:SetAnchor(TOPLEFT,root,TOPLEFT,-4,-27)
    dragGrip:SetAnchor(TOPRIGHT,root,TOPRIGHT,4,-27);dragGrip:SetHeight(24)
    position()
end
local styleCache={}
local styleAliases={ [193331]=185805,[193398]=186366,[193397]=183122,[198282]=183261,[198288]=186189,[198292]=186191,[188658]=185794,[188780]=182977,[188787]=185803 }
local function fromSkillKeys(skillType,line,index)
    if type(skillType)~="number" or type(line)~="number" or line<=0 or type(index)~="number" or index<=0 then return end
    local progression=GetProgressionSkillProgressionId(skillType,line,index)
    if not progression or progression<=0 then return end
    local collectible=GetActiveProgressionSkillAbilityFxOverrideCollectibleId(progression)
    if collectible and collectible>0 then
        local texture=GetCollectibleIcon(collectible)
        if texture and texture~="" then return texture end
    end
end
local function styledTexture(slot,category)
    local original=GetSlotTexture(slot,category)
    if category~=HOTBAR_CATEGORY_PRIMARY and category~=HOTBAR_CATEGORY_BACKUP then return original end
    local kind,id=GetSlotType(slot,category),GetSlotBoundId(slot,category)
    if kind==ACTION_TYPE_CRAFTED_ABILITY and GetAbilityIdForCraftedAbilityId then id=GetAbilityIdForCraftedAbilityId(id)
    elseif kind~=ACTION_TYPE_ABILITY then return original end
    if not id or id<=0 then return original end
    local now=GetFrameTimeMilliseconds()
    local cached=styleCache[id]
    if cached and now-cached.at<900 then return cached.texture or original end
    local texture
    local ok,result=pcall(function()
        local selected=fromSkillKeys(GetSpecificSkillAbilityKeysByAbilityId(id))
        if not selected and styleAliases[id] then selected=fromSkillKeys(GetSpecificSkillAbilityKeysByAbilityId(styleAliases[id])) end
        if not selected then
            local has,index=GetAbilityProgressionXPInfoFromAbilityId(id)
            if has and index and index>0 then selected=fromSkillKeys(GetSkillAbilityIndicesFromProgressionIndex(index)) end
        end
        return selected
    end)
    if ok then texture=result end
    styleCache[id]={at=now,texture=texture or false}
    return texture or original
end
local function cleanName(v) return zo_strlower((v or ""):gsub("|c%x%x%x%x%x%x",""):gsub("|r","")) end
local function readStacks()
    local now=GetFrameTimeMilliseconds()
    if now<nextBuffScan then return end
    nextBuffScan=now+200
    cruxCount=0;buffById={};buffByName={}
    for i=1,GetNumBuffs("player") do
        local name,_,_,_,stack,_,_,_,_,_,id=GetUnitBuffInfo("player",i)
        local count=math.max(0,tonumber(stack) or 0)
        if id==184220 then cruxCount=clamp(count,0,3) end
        if id and count>0 then
            buffById[id]=math.max(buffById[id] or 0,count)
            local key=cleanName(name)
            if key~="" then buffByName[key]=math.max(buffByName[key] or 0,count) end
        end
    end
end
local function skillStack(slot,category)
    if not slot then return 0,nil end
    local id=GetSlotBoundId(slot,category)
    local kind=GetSlotType(slot,category)
    if kind~=ACTION_TYPE_ABILITY or not id or id<=0 then return 0,nil end
    local meta=stackMeta[id]
    if not meta then
        local name=cleanName(GetAbilityName(id,"player"))
        local desc=cleanName(GetAbilityDescription(id,nil,"player"))
        local isCrux=name:find("fatecarver",1,true) or name:find("schicksalsschnitzer",1,true)
        if not isCrux then
            for _,phrase in ipairs({"consumes all crux","consume all crux","consuming crux","per crux","for each crux","verbraucht alle krux","verbraucht alle crux","pro krux","pro crux","je krux","je crux","krux verbraucht","crux verbraucht"}) do
                if desc:find(phrase,1,true) then isCrux=true;break end
            end
        end
        local focus=id==61902 or id==61919 or id==61927 or name:find("grim focus",1,true) or name:find("relentless focus",1,true) or name:find("merciless resolve",1,true) or name:find("grimmiger fokus",1,true) or name:find("unermüdlicher fokus",1,true) or name:find("gnadenlose entschlossenheit",1,true)
        meta={name=name,crux=not not isCrux,focus=not not focus,stacked=desc:find("kumulation",1,true) or desc:find("stack",1,true)}
        stackMeta[id]=meta
    end
    if meta.crux then return cruxCount,3 end
    local count=GetActionSlotEffectStackCount(slot,category)
    local named=buffByName[meta.name] or 0
    local exact=buffById[id] or 0
    if named>1 or meta.stacked or meta.focus then count=math.max(count,named) end
    if exact>1 or meta.stacked or meta.focus then count=math.max(count,exact) end
    if meta.focus then
        for _,fx in ipairs({122585,122586,122587}) do count=math.max(count,buffById[fx] or 0) end
        return count,(id==61927 or meta.name:find("relentless",1,true) or meta.name:find("unermüdlich",1,true)) and 4 or 5
    end
    return count,nil
end
local function updateUltimateCharge(c,slot,category,cooling)
    if not c.charge then return end
    local hasAbility=slot and (GetSlotBoundId(slot,category) or 0)>0
    local cost=hasAbility and GetSlotAbilityCost(slot,COMBAT_MECHANIC_FLAGS_ULTIMATE,category) or 0
    local visible=type(cost)=="number" and cost>0
    c.charge.plate:SetHidden(not visible);c.chargeBg:SetHidden(not visible)
    if not visible then return end
    local unit=category==HOTBAR_CATEGORY_COMPANION and "companion" or "player"
    local current=math.max(0,(GetUnitPower(unit,COMBAT_MECHANIC_FLAGS_ULTIMATE)))
    local charged=current>=cost
    local available=charged and not cooling
    c.charge:SetText(string.format("%d/%d",current,cost))
    c.charge:SetColor(unpack(available and {.38,1,.48,1} or GOLD))
    c.frame:SetEdgeColor(unpack(available and {.38,1,.48,1} or GOLD))
    c.icon:SetAlpha(charged and 1 or .72)
    c.chargeFill:SetWidth(math.max(1,(c.logicalSize-4)*clamp(current/cost,0,1)))
    c.chargeFill:SetHidden(current<=0)
    c.chargeFill:SetCenterColor(unpack(available and {.38,1,.48,1} or GOLD))
end
local function draw(c,slot,category,active,showCooldown)
    local texture=slot and styledTexture(slot,category)
    c.icon:SetTexture(texture or "")
    c.icon:SetHidden(not texture or texture=="")
    c.icon:SetAlpha(active and 1 or .59)
    c.frame:SetEdgeColor(unpack(active and GOLD or DIM))
    c.frame:SetCenterColor(active and .20 or .095,active and .032 or .018,active and .035 or .024,.98)
    local remaining,duration,global=0,0,false
    if showCooldown and slot then remaining,duration,global=GetSlotCooldownInfo(slot,category) end
    local now=GetFrameTimeMilliseconds()
    local ownGlobal=slot==lastUsedSlot and category==lastUsedCategory and lastUsedAt and now-lastUsedAt<2000
    local cooling=type(remaining)=="number" and remaining>0 and (not global or ownGlobal)
    local skill=category==HOTBAR_CATEGORY_PRIMARY or category==HOTBAR_CATEGORY_BACKUP or category==HOTBAR_CATEGORY_COMPANION
    local effectLeft,effectFull=0,0
    if skill and slot and GetActionSlotEffectTimeRemaining then
        effectLeft=GetActionSlotEffectTimeRemaining(slot,category)
        effectFull=GetActionSlotEffectDuration(slot,category)
    end
    local left,full=0,0
    if effectLeft>0 then left,full=effectLeft,effectFull
    elseif cooling then left,full=remaining,duration or 0 end
    if texture~=c.lastIcon or category~=c.lastCategory then c.peak=0;c.lastIcon=texture;c.lastCategory=category end
    local timed=left>0 and texture and texture~=""
    c.shade:SetHidden(not timed);c.edge:SetHidden(not timed);c.timer:SetHidden(not timed)
    if timed then
        c.peak=math.max(c.peak,full,left)
        local h,w=c.logicalSize-4,c.logicalSize-4
        local y=h*(1-clamp(left/c.peak,0,1))
        rect(c.shade,c.frame,2,2+math.min(y,h-1),w,math.max(1,h-y))
        rect(c.edge,c.frame,2,2+math.min(y,h-2),w,2)
        c.timer:SetText(left>=1000 and tostring(math.ceil(left/1000)) or string.format("%.1f",left/1000))
    else c.peak=0 end
    local count,readyAt=0,nil
    if skill and slot and GetActionSlotEffectStackCount then count,readyAt=skillStack(slot,category)
    elseif slot and category==HOTBAR_CATEGORY_QUICKSLOT_WHEEL then count=GetSlotItemCount(slot,category) or 0 end
    c.stack:SetHidden(count<=0)
    local timerInset=(count>0 and skill) and 10 or 0
    if timerInset~=c.timerInset then
        c.timerInset=timerInset
        c.timer:ClearAnchors();c.timer:SetAnchor(TOPLEFT,c.frame,TOPLEFT,0,timerInset);c.timer:SetAnchor(BOTTOMRIGHT,c.frame,BOTTOMRIGHT,0,0)
    end
    if count>0 then c.stack:SetText(tostring(count));if readyAt and count>=readyAt then c.stack:SetColor(.38,1,.48,1) else c.stack:SetColor(1,.82,.39,1) end end
    if c.charge then
        c.stack:SetHidden(true)
        updateUltimateCharge(c,slot,category,cooling)
    end
end
local function hideNative(hide)
    local native=ZO_ActionBar1
    if not native then return end
    suppressNative=hide and true or false
    if hide then
        if previousNativeAlpha==nil then
            previousNativeAlpha=native:GetAlpha()
            for i=1,native:GetNumChildren() do
                local c=native:GetChild(i)
                if c and c.SetAlpha and c.GetAlpha then nativeParts[c]=c:GetAlpha();c:SetAlpha(0) end
            end
        end
        if native:GetAlpha()~=0 then native:SetAlpha(0) end
        for c in pairs(nativeParts) do if c:GetAlpha()~=0 then c:SetAlpha(0) end end
    elseif previousNativeAlpha~=nil then
        for c,alpha in pairs(nativeParts) do if c:GetAlpha()==0 then c:SetAlpha(alpha) end end
        nativeParts={}
        if native:GetAlpha()==0 then native:SetAlpha(previousNativeAlpha) end
        previousNativeAlpha=nil
    end
end
local function stopDrag()
    if not drag then return end
    drag=nil;dragGrip:SetHandler("OnUpdate",nil)
end
local function update()
    local native=ZO_ActionBar1
    local active=GetActiveHotbarCategory()
    local primary=HOTBAR_CATEGORY_PRIMARY
    local backup=HOTBAR_CATEGORY_BACKUP
    local function transitioning(name)
        local scene=SCENE_MANAGER:GetScene(name)
        return scene and scene:GetState()~=SCENE_HIDDEN
    end
    local hud=SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    local managed=transitioning("hud") or transitioning("hudui") or transitioning("havocBigPackInventory")
    local standard=active==primary or active==backup
    -- Keep native alpha suppressed even while ESO is fading its own fragment in.
    -- Other menus and special hotbars get the original alpha back.
    local suppress=settings.enabled and managed and standard
    local showing=settings.enabled and hud and native and not native:IsHidden() and (active==primary or active==backup)
    local editing=showing and HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    dragGrip:SetHidden(not editing);dragGrip:SetMouseEnabled(editing and true or false)
    if not editing then stopDrag() end
    root:SetHidden(not showing)
    hideNative(suppress)
    if not showing then return end
    readStacks()
    for n,row in ipairs(rows) do
        local cat=n==1 and primary or backup
        for i,c in ipairs(row) do draw(c,i+2,cat,active==cat,active==cat) end
    end
    draw(quick,GetCurrentQuickslot(),HOTBAR_CATEGORY_QUICKSLOT_WHEEL,true,true)
    draw(ultimate,ACTION_BAR_ULTIMATE_SLOT_INDEX+1,active,true,true)
    local hasCompanion=DoesUnitExist("companion") and HasActiveCompanion()
    companion.frame:SetHidden(not hasCompanion)
    if hasCompanion then draw(companion,ACTION_BAR_ULTIMATE_SLOT_INDEX+1,HOTBAR_CATEGORY_COMPANION,true,true) end
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."ActionBar",EVENT_ADD_ON_LOADED)
    settings=HavocBigPack.NewWorldSavedVars("HavocBigPackBarSettings",1,nil,{scale=100,enabled=true,showBindings=true})
    root=HavocBigPack.StableUI.Create(WM,ADDON.."DualBar")
    root:SetMouseEnabled(false);root:SetHidden(true)
    root:SetDrawLayer(DL_OVERLAY)
    quick=cell("Q",false,"ACTION_BUTTON_9","GAMEPAD_ACTION_BUTTON_9")
    ultimate=cell("R",true,"ACTION_BUTTON_"..(ACTION_BAR_ULTIMATE_SLOT_INDEX+1),"GAMEPAD_ACTION_BUTTON_"..(ACTION_BAR_ULTIMATE_SLOT_INDEX+1))
    companion=cell(nil,true,"COMMAND_PET","COMMAND_PET")
    rows={{},{}}
    -- Both weapon bars use the same five bindings; one row of labels avoids duplication.
    for n,row in ipairs(rows) do
        for i=1,5 do
            local action=n==1 and "ACTION_BUTTON_"..(i+2) or nil
            row[i]=cell(nil,false,action,action and "GAMEPAD_"..action or nil)
        end
    end
    dragGrip=backdrop(root,{.14,.026,.032,.97})
    local title=WM:CreateControl(nil,dragGrip,CT_LABEL)
    title:SetAnchorFill(dragGrip);title:SetFont("ZoFontGameSmall");title:SetColor(unpack(GOLD))
    title:SetText(HavocBigPack.Locale.IsGerman() and "Ziehen: Position  |  Mausrad: Größe" or "Drag: position  |  Mouse wheel: scale")
    title:SetHorizontalAlignment(TEXT_ALIGN_CENTER);title:SetVerticalAlignment(TEXT_ALIGN_CENTER);title:SetMouseEnabled(false)
    dragGrip:SetHidden(true)
    dragGrip:SetHandler("OnMouseDown",function(_,key)
        if key~=MOUSE_BUTTON_INDEX_LEFT then return end
        local mx,my=HavocBigPack.StableUI.Mouse()
        drag={dx=mx-HavocBigPack.StableUI.Left(root),dy=my-HavocBigPack.StableUI.Top(root)}
        dragGrip:SetHandler("OnUpdate",function()
            if not drag or IsInGamepadPreferredMode() then return end
            local x,y=HavocBigPack.StableUI.Mouse()
            settings.x,settings.y=x-drag.dx,y-drag.dy;position()
        end)
    end)
    dragGrip:SetHandler("OnMouseUp",function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
    dragGrip:SetHandler("OnMouseWheel",function(_,delta) settings.scale=clamp(settings.scale+(delta>0 and 5 or -5),70,250);position() end)
    EM:RegisterForEvent(ADDON.."BarDrag",EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
    layout()
    refreshBindings()
    for i,event in ipairs({EVENT_KEYBINDING_SET,EVENT_KEYBINDING_CLEARED,EVENT_KEYBINDINGS_LOADED,EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,EVENT_INPUT_TYPE_CHANGED,EVENT_KEYBIND_DISPLAY_MODE_CHANGED}) do
        EM:RegisterForEvent(ADDON.."BarBinding"..i,event,refreshBindings)
    end
    SLASH_COMMANDS["/havocbigpackbar"]=function(arg)
        local n=tonumber(arg)
        if n then settings.scale=clamp(n,70,250);position()
        elseif arg=="reset" then settings.x=nil;settings.y=nil;settings.scale=100;position()
        elseif arg=="tastenan" then settings.showBindings=true;layout();refreshBindings()
        elseif arg=="tastenaus" then settings.showBindings=false;layout();refreshBindings()
        elseif arg=="aus" then settings.enabled=false
        elseif arg=="an" then settings.enabled=true
        else SetGameCameraUIMode(true) end
        update()
    end
    for _,sceneName in ipairs({"hud","hudui","havocBigPackInventory","inventory","skills"}) do
        local watched=SCENE_MANAGER:GetScene(sceneName)
        if watched then watched:RegisterCallback("StateChange",function() update() end) end
    end
    EM:RegisterForUpdate(ADDON.."BarUpdate",60,update)
    -- ESO fades the parent control in during scene transitions; hold alpha only while managed.
    EM:RegisterForUpdate(ADDON.."BarVisibility",0,function() if suppressNative then hideNative(true) end end)
    EM:RegisterForEvent(ADDON.."BarStacks",EVENT_EFFECT_CHANGED,function(_,_,_,_,unitTag) if unitTag=="player" then nextBuffScan=0 end end)
    EM:AddFilterForEvent(ADDON.."BarStacks",EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
    EM:RegisterForEvent(ADDON.."BarUsed",EVENT_ACTION_SLOT_ABILITY_USED,function(_,slot) lastUsedSlot=slot;lastUsedCategory=GetActiveHotbarCategory();lastUsedAt=GetFrameTimeMilliseconds();update() end)
    EM:RegisterForEvent(ADDON.."BarStyle",EVENT_COLLECTIBLE_UPDATED,function() styleCache={};update() end)
    EM:RegisterForEvent(ADDON.."BarSlot",EVENT_ACTION_SLOT_UPDATED,update)
    EM:RegisterForEvent(ADDON.."BarSwap",EVENT_ACTIVE_WEAPON_PAIR_CHANGED,update)
    EM:RegisterForEvent(ADDON.."BarActive",EVENT_PLAYER_ACTIVATED,update)
    update()
end
EM:RegisterForEvent(ADDON.."ActionBar",EVENT_ADD_ON_LOADED,loaded)
