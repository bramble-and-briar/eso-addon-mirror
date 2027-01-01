local HavocBigPack, DL_OVERLAY, TOPLEFT, math, unpack = HavocBigPack, DL_OVERLAY, TOPLEFT, math, unpack
-- Havoc BigPack: read-only group health frames, preserving native group menus.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local settings,root,grip,drag
local rows,nativeAlpha={},{}
local WIDTH,ROW,GAP=278,52,5
local layoutWidth,layoutHeight=WIDTH,ROW
local gold={.94,.76,.39,1}

local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function rect(c,p,x,y,w,h)
    c:ClearAnchors();if p==GuiRoot then HavocBigPack.StableUI.Anchor(c,TOPLEFT,p,TOPLEFT,x,y) else c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y) end;c:SetDimensions(w,h)
end
local function box(parent,x,y,w,h,color,edge)
    local c=WM:CreateControl(nil,parent,CT_BACKDROP);rect(c,parent,x,y,w,h)
    c:SetEdgeTexture("",1,1,1,0);c:SetCenterColor(unpack(color));c:SetEdgeColor(unpack(edge or gold));c:SetMouseEnabled(false)
    return c
end
local function label(p,x,y,w,h,font,tint,align)
    local c=WM:CreateControl(nil,p,CT_LABEL);rect(c,p,x,y,w,h)
    c:SetFont(font);c:SetColor(unpack(tint or gold));c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT);c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(3);c:SetMouseEnabled(false)
    return c
end
local function createMember()
    local frame=WM:CreateControl(nil,root,CT_CONTROL);frame:SetDimensions(WIDTH,ROW);frame:SetMouseEnabled(false)
    local name=label(frame,3,0,WIDTH-100,24,"ZoFontGameBold",gold)
    local level=label(frame,WIDTH-98,0,95,24,"ZoFontGameBold",gold,TEXT_ALIGN_RIGHT)
    local bar=box(frame,0,25,WIDTH,25,{.095,.018,.024,.95})
    local fill=box(bar,2,2,WIDTH-4,21,{.62,.075,.09,.96},{0,0,0,0})
    local shield=box(bar,2,2,WIDTH-4,21,{1,.76,.21,.40},{0,0,0,0});shield:SetHidden(true)
    shield:SetDrawLayer(DL_OVERLAY)
    local life=label(bar,6,0,WIDTH-83,25,"ZoFontGameSmall",{1,.96,.89,1})
    local pct=label(bar,WIDTH-76,0,69,25,"ZoFontGameSmall",{1,.96,.89,1},TEXT_ALIGN_RIGHT)
    return {frame=frame,name=name,level=level,bar=bar,fill=fill,shield=shield,life=life,pct=pct}
end
local function position()
    local scale=math.max(.6,math.min(2.5,settings.scale/100))
    local sw,sh=HavocBigPack.StableUI.Width(),HavocBigPack.StableUI.Height()
    settings.x=math.max(0,math.min(settings.x or 34,sw-layoutWidth*scale))
    settings.y=math.max(25,math.min(settings.y or 230,sh-layoutHeight*scale))
    root:ClearAnchors();HavocBigPack.StableUI.Anchor(root,TOPLEFT,GuiRoot,TOPLEFT,settings.x,settings.y);HavocBigPack.StableUI.SetScale(root,scale)
    root:SetDimensions(layoutWidth,layoutHeight)
    rect(grip,root,0,-24,layoutWidth,22)
end
local function render(row,tag,preview)
    local name,level,cp,classId,current,maximum
    if preview then name=tr("Gruppenmitglied","Group member");level=42;cp=0;current=19200;maximum=24000
    else
        name=GetUnitName(tag)
        level=GetUnitLevel(tag);cp=GetUnitChampionPoints(tag);classId=GetUnitClassId(tag)
        current,maximum=GetUnitPower(tag,COMBAT_MECHANIC_FLAGS_HEALTH)
    end
    local texture=classId and classId>0 and ZO_GetClassIcon(classId)
    local title=zo_strformat("<<C:1>>",name or "")
    if texture and texture~="" then title=title.." |t20:20:"..texture.."|t" end
    row.name:SetText(title)
    row.level:SetText(cp and cp>0 and level>=50 and ("CP "..tostring(cp)) or ("LV "..tostring(level or "-")))
    local online=preview or IsUnitOnline(tag)
    local valid=online and current and maximum and maximum>0
    local ratio=valid and math.max(0,math.min(1,current/maximum)) or 0
    row.fill:SetHidden(not valid or ratio<=0);row.fill:SetWidth(math.max(1,(WIDTH-4)*ratio))
    row.fill:SetCenterColor(ratio<=.25 and .92 or .62,ratio<=.25 and .10 or .075,.09,.96)
    row.life:SetText(valid and string.format("%d / %d",current,maximum) or (online and "-" or tr("Offline","Offline")))
    row.pct:SetText(valid and string.format("%.0f%%",ratio*100) or "-")
    local shield=0
    if valid and not preview then shield=GetUnitAttributeVisualizerEffectInfo(tag,ATTRIBUTE_VISUAL_POWER_SHIELDING,STAT_MITIGATION,ATTRIBUTE_HEALTH,COMBAT_MECHANIC_FLAGS_HEALTH) or 0 end
    row.shield:SetHidden(shield<=0)
    if shield>0 then local sw=(WIDTH-4)*math.min(1,shield/maximum);rect(row.shield,row.bar,WIDTH-2-sw,2,math.max(1,sw),21) end
end
local function hideNative(tags)
    local seen={}
    if tags and UNIT_FRAMES and UNIT_FRAMES.GetFrame then
        for _,tag in ipairs(tags) do
            local member=UNIT_FRAMES:GetFrame(tag)
            local ctrl=member and member.frame
            if ctrl then
                seen[ctrl]=true
                if nativeAlpha[ctrl]==nil then nativeAlpha[ctrl]=ctrl:GetAlpha() end
                if ctrl:GetAlpha()~=0 then ctrl:SetAlpha(0) end
            end
        end
    end
    for ctrl,alpha in pairs(nativeAlpha) do
        if not seen[ctrl] then if ctrl:GetAlpha()==0 then ctrl:SetAlpha(alpha) end;nativeAlpha[ctrl]=nil end
    end
end
local function stop(_,key)
    if not key or key==MOUSE_BUTTON_INDEX_LEFT then drag=nil;if grip then grip:SetHandler("OnUpdate",nil) end end
end
local function update()
    local hud=SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    local editing=settings.enabled and HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    local tags,allTags={},{}
    if settings.enabled and hud then
        for i=1,GetGroupSize() do
            local tag=GetGroupUnitTagByIndex(i)
            if tag then
                allTags[#allTags+1]=tag
                if not AreUnitsEqual(tag,"player") then tags[#tags+1]=tag end
            end
        end
    end
    local preview=editing and #tags==0
    local total=preview and 2 or #tags
    local visible=total>0
    local count=math.min(total,12)
    local columns=count>6 and 2 or 1
    local perColumn=columns==2 and math.ceil(count/2) or count
    for i=1,count do
        if not rows[i] then rows[i]=createMember() end
        local c=rows[i]
        rect(c.frame,root,math.floor((i-1)/perColumn)*(WIDTH+GAP),((i-1)%perColumn)*(ROW+GAP),WIDTH,ROW)
        render(c,tags[i],preview);c.frame:SetHidden(false)
    end
    for i=count+1,#rows do rows[i].frame:SetHidden(true) end
    if visible then
        local w,h=columns*WIDTH+(columns-1)*GAP,math.max(ROW,perColumn*(ROW+GAP)-GAP)
        if w~=layoutWidth or h~=layoutHeight then layoutWidth,layoutHeight=w,h;position() end
    end
    root:SetHidden(not visible);grip:SetHidden(not editing);grip:SetMouseEnabled(editing and true or false)
    if not editing then stop() end
    hideNative(visible and not preview and allTags or nil)
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."Group",EVENT_ADD_ON_LOADED)
    settings=HavocBigPack.NewWorldSavedVars("HavocBigPackGroupSettings",1,nil,{enabled=true,scale=100})
    root=HavocBigPack.StableUI.Create(WM,ADDON.."Group")
    root:SetMouseEnabled(false);root:SetHidden(true);root:SetDrawLayer(DL_OVERLAY)
    grip=box(root,0,-24,WIDTH,22,{.14,.026,.032,.97})
    local title=label(grip,5,0,WIDTH-10,22,"ZoFontGameSmall",gold,TEXT_ALIGN_CENTER)
    title:SetAnchorFill(grip);title:SetText(tr("Gruppe – Ziehen / Mausrad","Group – Drag / Mouse wheel"))
    grip:SetHandler("OnMouseDown",function(_,key)
        if key~=MOUSE_BUTTON_INDEX_LEFT then return end
        local x,y=HavocBigPack.StableUI.Mouse();drag={dx=x-HavocBigPack.StableUI.Left(root),dy=y-HavocBigPack.StableUI.Top(root)}
        grip:SetHandler("OnUpdate",function()
            if drag and not IsInGamepadPreferredMode() then local mx,my=HavocBigPack.StableUI.Mouse();settings.x=mx-drag.dx;settings.y=my-drag.dy;position() end
        end)
    end)
    grip:SetHandler("OnMouseUp",stop)
    grip:SetHandler("OnMouseWheel",function(_,delta) settings.scale=math.max(60,math.min(250,settings.scale+(delta>0 and 5 or -5)));position() end)
    EM:RegisterForEvent(ADDON.."GroupDrag",EVENT_GLOBAL_MOUSE_UP,stop)
    position()
    EM:RegisterForEvent(ADDON.."GroupChange",EVENT_GROUP_UPDATE,update)
    EM:RegisterForUpdate(ADDON.."GroupUpdate",150,update)
    SLASH_COMMANDS["/havocbigpackgruppe"]=function(arg)
        local n=tonumber(arg)
        if n then settings.scale=math.max(60,math.min(250,n));position()
        elseif arg=="aus" then settings.enabled=false
        elseif arg=="an" then settings.enabled=true
        elseif arg=="reset" then settings.x=nil;settings.y=nil;settings.scale=100;position()
        else SetGameCameraUIMode(true) end
        update()
    end
    update()
end
EM:RegisterForEvent(ADDON.."Group",EVENT_ADD_ON_LOADED,loaded)
