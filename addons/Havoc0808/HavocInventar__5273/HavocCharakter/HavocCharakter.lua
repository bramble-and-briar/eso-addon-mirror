local A = "HavocCharakter"
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local defaults = { enabled = true, panels = {} }
local sv, active, isEnglish
local panels = {}
local sharedBackground, originalBackgroundAlpha
local drag
local function tr(de,en) return isEnglish and en or de end
local function say(msg) if d then d(A..": "..msg) end end
local function settings(key)
    sv.panels = type(sv.panels)=="table" and sv.panels or {}
    local entry=sv.panels[key]
    if type(entry)~="table" then entry={scale=1};sv.panels[key]=entry end
    return entry
end
local function anchorsOf(control)
    local anchors={}
    for i=0,control:GetNumAnchors()-1 do
        local valid,point,relativeTo,relativePoint,x,y,constrains=control:GetAnchor(i)
        if valid then anchors[#anchors+1]={point,relativeTo,relativePoint,x,y,constrains} end
    end
    return anchors
end
local function restoreAnchors(control,anchors)
    control:ClearAnchors()
    for _,a in ipairs(anchors) do control:SetAnchor(a[1],a[2],a[3],a[4],a[5],a[6]) end
end
local function fitDifficulty(p)
    if p.id~="Difficulty" or not p.applied then return end
    local c=p.control
    local desc=c:GetNamedChild("DifficultyDescription")
    local effects=c:GetNamedChild("DifficultyEffects")
    local button=c:GetNamedChild("ChangeDifficultyButton")
    local divider=c:GetNamedChild("MainSectionDivider")
    if not desc or not effects or not button or not divider then return end
    if not p.difficultyAnchors then
        p.difficultyAnchors={button=anchorsOf(button),divider=anchorsOf(divider)}
        button:ClearAnchors()
        button:SetAnchor(TOP,desc,BOTTOM,0,18,ANCHOR_CONSTRAINS_Y)
        button:SetAnchor(CENTER,c,CENTER,0,0,ANCHOR_CONSTRAINS_X)
        divider:ClearAnchors()
        local sidePadding=math.max(0,(c:GetWidth()-button:GetWidth())/2)
        divider:SetAnchor(TOPLEFT,button,BOTTOMLEFT,-sidePadding,16)
        divider:SetAnchor(TOPRIGHT,button,BOTTOMRIGHT,sidePadding,16)
    end
    local required=math.max(p.original.height or 475, (effects:GetBottom()-c:GetTop())/math.max(.1,c:GetScale())+20)
    p.minContentHeight=math.ceil(required)
    if c:GetHeight()<p.minContentHeight then c:SetHeight(p.minContentHeight);p.heightChanged=true end
end
local function capture(p)
    local c=p.control
    p.original={scale=c:GetScale(),height=c:GetHeight(),anchors={}}
    for i=0,c:GetNumAnchors()-1 do
        local valid,point,relativeTo,relativePoint,x,y,constrains=c:GetAnchor(i)
        if valid then p.original.anchors[#p.original.anchors+1]={point,relativeTo,relativePoint,x,y,constrains} end
    end
    p.startX,p.startY=c:GetLeft(),c:GetTop()
    if p.key=="left" then
        local nativeBG=c:GetNamedChild("BG")
        if nativeBG then p.nativeBG=nativeBG;p.nativeBGWasHidden=nativeBG:IsHidden() end
    end
end
local function restore(p)
    if not p.applied then return end
    if drag and drag.panel==p then drag=nil;p.header:SetHandler("OnUpdate",nil);if p.grip then p.grip:SetHandler("OnUpdate",nil) end end
    local c,o=p.control,p.original
    c:SetScale(o.scale or 1)
    if p.difficultyAnchors then
        local button=c:GetNamedChild("ChangeDifficultyButton")
        local divider=c:GetNamedChild("MainSectionDivider")
        -- Remove both custom links before restoring the original dependency order.
        if button then button:ClearAnchors() end
        if divider then divider:ClearAnchors() end
        if divider then restoreAnchors(divider,p.difficultyAnchors.divider) end
        if button then restoreAnchors(button,p.difficultyAnchors.button) end
        p.difficultyAnchors=nil;p.minContentHeight=nil
    end
    if p.heightChanged and o.height then c:SetHeight(o.height) end
    p.heightChanged=false
    c:ClearAnchors()
    for _,a in ipairs(o.anchors) do c:SetAnchor(a[1],a[2],a[3],a[4],a[5],a[6]) end
    if p.nativeBG then p.nativeBG:SetHidden(p.nativeBGWasHidden);p.nativeBG=nil end
    if p.backdrop then p.backdrop:SetHidden(true);p.header:SetHidden(true);if p.grip then p.grip:SetHidden(true) end end
    p.applied=false
end
local function position(p,x,y,factor,save)
    local c=p.control
    local base=p.original.scale or 1
    local w,h=math.max(1,c:GetWidth()),math.max(1,c:GetHeight())
    local sw,sh=GuiRoot:GetWidth(),GuiRoot:GetHeight()
    local cap=math.min(2,math.max(.45,(sw-22)/(w*base)),math.max(.45,(sh-72)/((h+46)*base)))
    factor=math.max(.45,math.min(cap,tonumber(factor) or 1))
    local scale=factor*base
    c:SetScale(scale)
    x=math.max(9,math.min(tonumber(x) or 12,math.max(9,sw-(w+9)*scale)))
    y=math.max(40*scale+36,math.min(tonumber(y) or 110,math.max(40*scale+36,sh-(h+10)*scale)))
    c:ClearAnchors();c:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    p.x,p.y,p.factor=x,y,factor
    if save then local config=settings(p.key);config.x=x;config.y=y;config.scale=factor end
    if p.caption then p.caption:SetText(tr(p.de,p.en).."  |  "..math.floor(factor*100+.5).."%") end
end
local function stopDrag()
    if not drag then return end
    local p,kind=drag.panel,drag.kind
    drag=nil;p.header:SetHandler("OnUpdate",nil)
    if p.grip then p.grip:SetHandler("OnUpdate",nil) end
    if kind=="height" and p.heightChanged then settings(p.id.."_height").height=p.control:GetHeight() end
    if p.applied then position(p,p.x,p.y,p.factor,true) end
end
local function makeFrame(p)
    if p.header then return end
    local c=p.control
    local name=A..p.id
    local border=WM:CreateControl(name.."Frame",c,CT_BACKDROP)
    border:SetAnchor(TOPLEFT,c,TOPLEFT,-9,-35)
    border:SetAnchor(BOTTOMRIGHT,c,BOTTOMRIGHT,9,10)
    border:SetCenterColor(.028,.033,.055,.92)
    border:SetEdgeTexture("",1,1,2,0)
    border:SetEdgeColor(.94,.77,.39,1)
    border:SetDrawLayer(DL_BACKGROUND);border:SetMouseEnabled(false)
    local header=WM:CreateControl(name.."Header",c,CT_BACKDROP)
    header:SetAnchor(TOPLEFT,c,TOPLEFT,-8,-34)
    header:SetAnchor(TOPRIGHT,c,TOPRIGHT,8,-34)
    header:SetHeight(31);header:SetCenterColor(.045,.048,.075,.98)
    header:SetEdgeTexture("",1,1,1,0);header:SetEdgeColor(.94,.77,.39,.85)
    header:SetDrawLayer(DL_OVERLAY);header:SetMouseEnabled(true)
    local label=WM:CreateControl(name.."Title",header,CT_LABEL)
    label:SetAnchor(TOPLEFT,header,TOPLEFT,12,0)
    label:SetAnchor(BOTTOMRIGHT,header,BOTTOMRIGHT,-10,0)
    label:SetFont("ZoFontGameBold");label:SetColor(.94,.77,.39,1)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER);label:SetMouseEnabled(false)
    label:SetDrawLayer(DL_OVERLAY);label:SetDrawLevel(3)
    p.backdrop,p.header,p.caption=border,header,label
    do
        local grip=WM:CreateControl(name.."HeightGrip",c,CT_BACKDROP)
        grip:SetAnchor(TOPLEFT,c,BOTTOMLEFT,5,0)
        grip:SetAnchor(TOPRIGHT,c,BOTTOMRIGHT,-5,0)
        grip:SetHeight(10);grip:SetCenterColor(.14,.11,.06,.98)
        grip:SetEdgeTexture("",1,1,1,0);grip:SetEdgeColor(.94,.77,.39,.85)
        grip:SetDrawLayer(DL_OVERLAY);grip:SetDrawLevel(2);grip:SetMouseEnabled(true)
        p.grip=grip
        grip:SetHandler("OnMouseDown",function(_,button)
            if not active or not p.applied or button~=MOUSE_BUTTON_INDEX_LEFT then return end
            stopDrag()
            local _,my=GetUIMousePosition()
            if not my then return end
            drag={panel=p,kind="height",startY=my,startH=c:GetHeight()}
            grip:SetHandler("OnUpdate",function()
                if not drag or drag.panel~=p or drag.kind~="height" then return end
                local _,y=GetUIMousePosition()
                if not y then return end
                local scale=math.max(.1,c:GetScale())
                local maxH=math.max(200,(GuiRoot:GetHeight()-p.y)/scale-15)
                local minH=math.min(math.max(330,p.minContentHeight or 0),maxH)
                c:SetHeight(math.floor(math.max(minH,math.min(maxH,drag.startH+(y-drag.startY)/scale))+.5))
                p.heightChanged=true
                local pane=c:GetNamedChild("Pane") or c:GetNamedChild("ScrollContainer")
                if pane and ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(pane) end
            end)
        end)
        grip:SetHandler("OnMouseUp",function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
        grip:SetHandler("OnMouseEnter",function(self) if ZO_Tooltips_ShowTextTooltip then ZO_Tooltips_ShowTextTooltip(self,TOP,tr("Ziehen: Fensterhoehe aendern","Drag: change window height")) end end)
        grip:SetHandler("OnMouseExit",function() if ZO_Tooltips_HideTextTooltip then ZO_Tooltips_HideTextTooltip() end end)
    end
    header:SetHandler("OnMouseDown",function(_,button)
        if not active or not p.applied or button~=MOUSE_BUTTON_INDEX_LEFT then return end
        stopDrag()
        local mx,my=GetUIMousePosition()
        if not mx or not my then return end
        drag={panel=p,dx=mx-p.x,dy=my-p.y}
        header:SetHandler("OnUpdate",function()
            if not drag or drag.panel~=p then return end
            local x,y=GetUIMousePosition()
            if x and y then position(p,x-drag.dx,y-drag.dy,p.factor,false) end
        end)
    end)
    header:SetHandler("OnMouseUp",function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
    header:SetHandler("OnMouseWheel",function(_,delta)
        if not active or not p.applied or drag or not delta or delta==0 then return end
        local nextFactor=math.floor(p.factor*20+.5)/20+(delta>0 and .05 or -.05)
        position(p,p.x,p.y,nextFactor,true)
    end)
    header:SetHandler("OnMouseEnter",function(self)
        if ZO_Tooltips_ShowTextTooltip then ZO_Tooltips_ShowTextTooltip(self,TOP,tr("Linke Maustaste: verschieben | Mausrad: skalieren","Left mouse: move | Mouse wheel: resize")) end
    end)
    header:SetHandler("OnMouseExit",function() if ZO_Tooltips_HideTextTooltip then ZO_Tooltips_HideTextTooltip() end end)
end
local function apply(p,force)
    if not active or not sv.enabled or (p.control:IsHidden() and not force) then return end
    if not p.applied then
        capture(p)
        if not p.original.anchors[1] then return end
        makeFrame(p);p.applied=true
    end
    local config=settings(p.key)
    local heightConfig=settings(p.id.."_height")
    if p.grip and type(heightConfig.height)=="number" and heightConfig.height>0 then
        local base=p.original.scale or 1
        local scale=base*(tonumber(config.scale) or 1)
        local maxH=math.max(200,(GuiRoot:GetHeight()-100)/math.max(.1,scale))
        p.control:SetHeight(math.max(p.minContentHeight or 200,math.min(heightConfig.height,maxH)));p.heightChanged=true
    end
    fitDifficulty(p)
    position(p,config.x or p.startX,config.y or p.startY,config.scale,false)
    if p.nativeBG then p.nativeBG:SetHidden(true) end
    p.backdrop:SetHidden(false);p.header:SetHidden(false);if p.grip then p.grip:SetHidden(false) end
end
local function update()
    if not active or not sv.enabled then return end
    for _,p in ipairs(panels) do
        if not p.control:IsHidden() then
            if not drag or drag.panel~=p then apply(p) end
        else
            restore(p)
        end
    end
end
local pending=false
local function queueUpdate()
    if pending or not active then return end
    pending=true
    zo_callLater(function() pending=false;update() end,60)
end
local function restoreAll()
    stopDrag()
    for _,p in ipairs(panels) do restore(p) end
    if sharedBackground and originalBackgroundAlpha~=nil then
        sharedBackground:SetAlpha(originalBackgroundAlpha)
        originalBackgroundAlpha=nil
    end
end
local function enableSkin()
    if not active or not sv.enabled then return end
    if sharedBackground and originalBackgroundAlpha==nil then
        originalBackgroundAlpha=sharedBackground:GetAlpha()
        sharedBackground:SetAlpha(0)
    end
    update();queueUpdate()
end
local function add(id,key,control,fragment,de,en)
    if not control or not fragment then return end
    local p={id=id,key=key,control=control,de=de,en=en}
    panels[#panels+1]=p
    fragment:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_FRAGMENT_SHOWING then
            active=true
            if sv.enabled then apply(p,true) end
        elseif state==SCENE_FRAGMENT_SHOWN then
            if sv.enabled then apply(p);queueUpdate() end
        elseif state==SCENE_FRAGMENT_HIDDEN then restore(p) end
    end)
end
local function initialize(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    isEnglish=GetCVar("language.2")~="de"
    sv=ZO_SavedVars:NewAccountWide("HavocCharakterSavedVars",1,nil,defaults)
    if not STATS_SCENE then say(tr("Charakteransicht nicht verfuegbar.","Character screen unavailable."));return end
    sharedBackground=ZO_SharedStatsBackground and ZO_SharedStatsBackground:GetNamedChild("BG")
    add("Stats","right",ZO_StatsPanel,STATS_FRAGMENT,"HAVOC / CHARAKTER","HAVOC / CHARACTER")
    add("Advanced","advanced",ZO_AdvancedStatsPanel,ADVANCED_STATS_FRAGMENT,"ERWEITERTE WERTE","ADVANCED STATS")
    add("Claim","left",ZO_ClaimLevelUpRewardsScreen_Keyboard,ZO_KEYBOARD_CLAIM_LEVEL_UP_REWARDS_FRAGMENT,"BELOHNUNGEN","REWARDS")
    add("Upcoming","left",ZO_UpcomingLevelUpRewards_Keyboard,ZO_KEYBOARD_UPCOMING_LEVEL_UP_REWARDS_FRAGMENT,"BELOHNUNGEN","REWARDS")
    add("Difficulty","left",ZO_ChallengeDifficultyScreen_KeyboardTL,ZO_CHALLENGE_DIFFICULTY_KEYBOARD_FRAGMENT,"SCHWIERIGKEIT","DIFFICULTY")
    if ZO_PostHook and ZO_CHALLENGE_DIFFICULTY_KEYBOARD and ZO_CHALLENGE_DIFFICULTY_KEYBOARD.RefreshText then
        ZO_PostHook(ZO_CHALLENGE_DIFFICULTY_KEYBOARD,"RefreshText",function() if active and sv.enabled then queueUpdate() end end)
    end
    STATS_SCENE:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_SHOWING or state==SCENE_SHOWN then active=true;enableSkin()
        elseif state==SCENE_HIDING then active=false;stopDrag()
        elseif state==SCENE_HIDDEN then active=false;restoreAll() end
    end)
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A.."Drag",EVENT_GLOBAL_MOUSE_UP,function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end) end
    SLASH_COMMANDS["/havoccharakter"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then restoreAll();sv.panels={};enableSkin();say(tr("Positionen zurueckgesetzt.","Positions reset."))
        elseif input=="off" then sv.enabled=false;restoreAll()
        elseif input=="on" then sv.enabled=true;enableSkin()
        else SCENE_MANAGER:Show("stats") end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,initialize)