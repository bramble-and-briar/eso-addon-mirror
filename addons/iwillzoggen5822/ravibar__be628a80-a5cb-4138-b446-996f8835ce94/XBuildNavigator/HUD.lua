local X=XBN
local HEALTH={.90,.125,.18}
local MAGICKA={.12,.46,.91}
local STAMINA={.24,.73,.30}
local palettes={
    Chronik={bg={.055,.035,.021,.97},border={.76,.55,.26,1},accent={1,.87,.61,1}},
    Eclipse={bg={.018,.032,.045,.96},border={.65,.45,.27,1},accent={1,.84,.59,1}},
    Aether={bg={.035,.051,.07,.95},border={.61,.52,.36,1},accent={.99,.89,.69,1}},

    Nexus={bg={.025,.045,.075,.96},border={.20,.36,.45,1},accent={.63,.93,.95,1}},

    Fantasy={bg={.045,.07,.07,.94},border={.69,.55,.31,1},accent={.98,.88,.66,1}},
    Realm={bg={.065,.055,.10,.95},border={.50,.62,.77,1},accent={.84,.90,.98,1}},
    ESO={bg={.05,.05,.05,.90},border={.5,.5,.5,1},accent={1,1,1,1}}
}
local function color(c,v) c:SetColor(unpack(v)) end
local function skinKey() return X.db.theme=="Chronik" and "chronik" or X.db.theme=="Eclipse" and "eclipse" or X.db.theme=="Aether" and "aether" or X.db.theme=="Nexus" and "nexus" or X.db.theme=="Realm" and "realm" or "fantasy" end
local function skinPath(name) return X.art..skinKey().."_"..name..".dds" end
local function drawLayer(c,layer) if layer and c.SetDrawLayer then c:SetDrawLayer(layer) end end
local function setTexture(c,path)
    if c.lastFile~=path then c:SetTexture(path);c.lastFile=path end
end
X.SetTextureCached=setTexture
local function anch(c,parent,x,y)
    c.xbnX=x;c.xbnY=y;c.xbnParent=parent
    c:ClearAnchors(); c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
end
X.labels={};X.previewNodes={}
local function register(c,parent,kind)
    if not parent.xbnFrameId then return end
    c.xbnKind=kind;c.xbnFrameId=parent.xbnFrameId
    local list=X.previewNodes[c.xbnFrameId] or {};X.previewNodes[c.xbnFrameId]=list;list[#list+1]=c
end
function X.ApplyControlFont(c)
    local p=c.xbnFrameId and X.Layout()[c.xbnFrameId]
    local size=math.floor(c.baseFont*X.Clamp(X.db.fontScale,80,150)*X.Clamp(p and p.font or 100,80,150)/10000+.5)
    if c.fontHeight then size=math.min(size,math.max(12,c.fontHeight-2)) end
    if c.maxFont then size=math.min(size,c.maxFont) end
    local face=X.db.fontStyle=="Klassisch" and "$(ANTIQUE_FONT)" or "$(GAMEPAD_BOLD_FONT)"
    if c.isNumber then face="$(GAMEPAD_BOLD_FONT)" end
    local ok,result=pcall(c.SetFont,c,face.."|"..size.."|soft-shadow-thick")
    if not ok or result==false then c:SetFont("ZoFontGamepadBold34") end
end
function X.RefreshFonts()
    for _,c in ipairs(X.labels) do X.ApplyControlFont(c) end
end
local function label(parent,x,y,w,h,size)
    local c=WINDOW_MANAGER:CreateControl(nil,parent,CT_LABEL)
    register(c,parent,CT_LABEL)
    c.xbnFrameId=parent.xbnFrameId;c:SetDimensions(w,h);anch(c,parent,x,y)
    c.baseFont=type(size)=="number" and size or 26;c.xbnFrameId=parent.xbnFrameId;c.fontHeight=h
    c:SetColor(1,1,1,1); X.labels[#X.labels+1]=c;X.ApplyControlFont(c)
    drawLayer(c,DL_OVERLAY or DL_TEXT)
    if c.SetDrawLevel then c:SetDrawLevel(50) end
    if c.SetVerticalAlignment then c:SetVerticalAlignment(TEXT_ALIGN_CENTER) end
    if h<=45 and c.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
    return c
end
local function texture(parent,x,y,w,h,path)
    local c=WINDOW_MANAGER:CreateControl(nil,parent,CT_TEXTURE)
    register(c,parent,CT_TEXTURE)
    c.xbnFrameId=parent.xbnFrameId;c:SetDimensions(w,h);anch(c,parent,x,y)
    if path then c:SetTexture(path);c.xbnTexture=path end
    return c
end
local function backdrop(parent,x,y,w,h)
    local c=WINDOW_MANAGER:CreateControl(nil,parent,CT_BACKDROP)
    register(c,parent,CT_BACKDROP)
    c.xbnFrameId=parent.xbnFrameId;c:SetDimensions(w,h);anch(c,parent,x,y)
    c.xbnSurface={.055,.075,.08,.92};c:SetCenterColor(.055,.075,.08,.92); c:SetEdgeColor(.6,.65,.59,1);c:SetEdgeTexture("",1,1,1)
    return c
end
local function rect(parent,x,y,w,h,r,g,b,a)
    local c=WINDOW_MANAGER:CreateControl(nil,parent,CT_BACKDROP)
    register(c,parent,CT_BACKDROP)
    c.xbnFrameId=parent.xbnFrameId;c:SetDimensions(w,h);anch(c,parent,x,y);c.xbnSurface={r,g,b,a};c:SetCenterColor(r,g,b,a);c:SetEdgeColor(0,0,0,0)
    return c
end
local function makeFrame(def)
    local id,title,w,h=def[1],def[2],def[3],def[4]
    local root=WINDOW_MANAGER:CreateTopLevelWindow("XBN_"..id)
    root.xbnFrameId=id;root:SetDimensions(w,h);root:SetHidden(true);root:SetMouseEnabled(false)
    local bg=backdrop(root,0,0,w,h);bg:SetHidden(true)
    local artPath
    if id~="mini" and id~="damage" then artPath=skinPath(id) end
    local skin=texture(root,0,0,w,h,artPath)
    drawLayer(skin,DL_BACKGROUND)
    if id=="damage" or id=="mini" then skin:SetHidden(true) end
    local titleLabel=label(root,15,7,w-30,32,28)
    titleLabel:SetText(title)
    local f={id=id,root=root,bg=bg,skin=skin,title=titleLabel,w=w,h=h,titleText=title}
    X.frames[id]=f
    return f
end
X.bars={};X.animating={}
local function bar(parent,x,y,w,h,r,g,b,kind)
    local base=backdrop(parent,x,y,w,h)
    base:SetCenterColor(.016,.027,.039,.98);base:SetEdgeColor(.16,.27,.34,1)
    local trail=texture(base,2,2,w-4,h-4,X.art.."nexus_resource.dds")
    trail:SetColor(.94,.69,.27,.88);drawLayer(trail,DL_CONTROLS)
    if trail.SetDrawLevel then trail:SetDrawLevel(1) end
    local fill=texture(base,2,2,w-4,h-4,X.art.."nexus_resource.dds")
    fill:SetColor(r,g,b,1);drawLayer(fill,DL_CONTROLS)
    if fill.SetDrawLevel then fill:SetDrawLevel(3) end
    local split=w>=320 and h>=32
    local left=kind and split and 53 or 5
    local t=label(parent,x+left,y,split and w-left-80 or w-10,h,math.min(27,h-3))
    t.isNumber=true;t.maxFont=h-2;X.ApplyControlFont(t);t:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    local o={parent=parent,base=base,fill=fill,trail=trail,text=t,w=w,h=h,kind=kind,split=split,rgb={r,g,b},shown=0,ghost=0}
    if split then
        local pct=label(parent,x+w-78,y,73,h,math.min(27,h-2));pct.isNumber=true;pct.maxFont=h-1;X.ApplyControlFont(pct)
        pct:SetHorizontalAlignment(TEXT_ALIGN_RIGHT);o.pct=pct
        if kind then
            local typeLabel=label(parent,x+7,y,48,h,18);typeLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER);typeLabel.maxFont=23;o.typeLabel=typeLabel
            typeLabel:SetText(kind)
        end
    end
    X.bars[#X.bars+1]=o
    return o
end
function X.Number(n)
    local num=math.floor(tonumber(n) or 0)
    local s=tostring(math.abs(num))
    local a=s:reverse():gsub("(%d%d%d)","%1."):reverse()
    return (num<0 and "-" or "")..(a:gsub("^%.",""))
end
local function textOnce(c,v)
    if c and c._resourceText~=v then c:SetText(v);c._resourceText=v end
end
local function sizeFill(b,ctrl,v)
    local px=math.max(1,math.floor((b.w-4)*v+.5))
    if ctrl._fillW~=px then ctrl:SetDimensions(px,b.h-4);ctrl._fillW=px end
    local hide=v<=0
    if ctrl._resourceHidden~=hide then ctrl:SetHidden(hide);ctrl._resourceHidden=hide end
end
local function renderBar(b)
    sizeFill(b,b.fill,b.shown);sizeFill(b,b.trail,X.db.damageTrail and b.ghost or 0)
end
local function updateBar(b,current,max,r,g,blue)
    current=math.max(0,tonumber(current) or 0);max=math.max(0,tonumber(max) or 0)
    local ratio=max>0 and X.Clamp(current/max,0,1) or 0
    local now=X.Now()
    if r~=nil and g~=nil and blue~=nil then b.rgb={r,g,blue} end
    local cr,cg,cb=unpack(b.rgb)
    local tint=string.format("%.3f/%.3f/%.3f",cr,cg,cb)
    if b.tint~=tint then b.fill:SetColor(cr,cg,cb,1);b.tint=tint end
    if b.max~=max or b.current==nil or not X.db.barAnimation then
        b.shown=ratio;b.ghost=ratio;b.target=ratio;X.animating[b]=nil
    elseif b.target~=ratio then
        local old=b.target or ratio
        b.from=b.shown;b.target=ratio;b.start=now
        if ratio<old then b.ghost=math.max(b.ghost,old,b.shown);b.ghostStart=now+.16;b.ghostFrom=b.ghost
        else b.ghost=ratio;b.ghostStart=now;b.ghostFrom=ratio end
        X.animating[b]=true
    end
    if b.current~=current or b.max~=max or b.textMode~=X.db.resourceText then
        b.textMode=X.db.resourceText
        if b.current~=nil and b.max==max then
            b.lastDelta=current-b.current;b.deltaAt=now
            if X.db.barDeltas and b.lastDelta~=0 then
                if b.lastDelta<0 then b.text:SetColor(1,.78,.62,1) else b.text:SetColor(.86,1,.91,1) end
            end
        end
        local pct=max>0 and tostring(math.floor(ratio*100+.5)).."%" or "—"
        local val=max>0 and X.Number(current).." / "..X.Number(max) or "—"
        if b.prefix then val=b.prefix.."  "..val end
        local mode=X.db.resourceText
        if mode=="Nur Zahlen" then textOnce(b.text,val)
        elseif mode=="Nur Prozent" then textOnce(b.text,pct)
        else textOnce(b.text,b.split and val or max>0 and val.."  "..pct or val) end
        if b.pct then textOnce(b.pct,(mode=="Wert + Prozent" or mode==nil) and pct or "");b.pct:SetColor(1,1,1,1) end
        b.current=current;b.max=max
    elseif b.deltaAt and now-b.deltaAt>.45 then b.text:SetColor(1,1,1,1);b.deltaAt=nil end
    renderBar(b)
end
function X.UpdateBarAnimations()
    if not X.hudReady then return end
    local now=X.Now()
    for b in pairs(X.animating) do
        if not X.db.barAnimation or b.parent:IsHidden() then b.shown=b.target;b.ghost=b.target;X.animating[b]=nil
        else
            local duration=X.db.barSpeed=="Schnell" and .09 or X.db.barSpeed=="Ruhig" and .32 or .18
            local t=X.Clamp((now-b.start)/duration,0,1)
            local ease=1-(1-t)^3
            b.shown=b.from+(b.target-b.from)*ease
            if b.ghostStart and now>b.ghostStart then
                local gt=X.Clamp((now-b.ghostStart)/.65,0,1)
                b.ghost=b.ghostFrom+(b.target-b.ghostFrom)*gt
            end
            if t>=1 and math.abs(b.ghost-b.target)<.002 then b.shown=b.target;b.ghost=b.target;X.animating[b]=nil end
        end
        renderBar(b)
    end
end
local function powers(unit,constant,barObj,r,g,b)
    if not GetUnitPower or not constant then updateBar(barObj,0,0);return end
    local v,m=GetUnitPower(unit,constant);updateBar(barObj,v,m,r,g,b)
end
local function setText(control,s) s=tostring(s or ""); if control.lastText~=s then control:SetText(s); control.lastText=s end end
function X.CreateHUD()
    if not WINDOW_MANAGER or not GuiRoot then return end
    for _,def in ipairs(X.frameDefs) do makeFrame(def) end
    local function portrait(f,x,y,size,unit)
        local disk=texture(f.root,x+size*.12,y+size*.12,size*.76,size*.76,skinPath("portrait_fallback"))
        drawLayer(disk,DL_CONTROLS)
        local ring=texture(f.root,x,y,size,size,skinPath("portrait_ring"));drawLayer(ring,DL_OVERLAY)
        local level=label(f.root,x-5,y+size-3,size+10,28,21)
        drawLayer(level,DL_OVERLAY);level:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        f.portrait={image=disk,ring=ring,level=level,unit=unit}
    end
    local player=X.frames.player
    portrait(player,12,32,104,"player")
    player.title:SetDimensions(342,35);anch(player.title,player.root,124,9)
    player.hp=bar(player.root,124,47,341,40,HEALTH[1],HEALTH[2],HEALTH[3],"LP")
    player.mp=bar(player.root,124,94,341,40,MAGICKA[1],MAGICKA[2],MAGICKA[3],"MAG")
    player.sp=bar(player.root,124,141,341,40,STAMINA[1],STAMINA[2],STAMINA[3],"AUS")
    player.status=label(player.root,8,165,112,25,18);player.status:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    local target=X.frames.target
    portrait(target,12,32,104,"reticleover")
    target.title:SetDimensions(342,35);anch(target.title,target.root,124,9)
    target.hp=bar(target.root,124,47,341,40,HEALTH[1],HEALTH[2],HEALTH[3],"LP")
    target.mp=bar(target.root,124,94,341,29,MAGICKA[1],MAGICKA[2],MAGICKA[3])
    target.sp=bar(target.root,124,129,341,29,STAMINA[1],STAMINA[2],STAMINA[3])
    target.mp.prefix="MAG";target.sp.prefix="AUS"
    for _,b in ipairs({target.mp,target.sp})do b.text.baseFont=22;b.text.maxFont=23;X.ApplyControlFont(b.text)end
    target.detail=label(target.root,124,161,341,26,21)
    for _,id in ipairs({"front","back","buffs","debuffs"}) do
        local f=X.frames[id];f.cells={}
        local action=id=="front" or id=="back"
        local n=action and 6 or 8
        local size=action and 72 or 43
        local gap=action and 17 or 8
        local left=action and 25 or 13
        local top=action and 34 or 35
        for i=1,n do
            local x=left+(i-1)*(size+gap)
            local box=backdrop(f.root,x,top,size,size)
            box:SetCenterColor(.025,.027,.028,1)
            local image=texture(box,4,4,size-8,size-8);drawLayer(image,DL_CONTROLS)
            local shade=rect(box,4,4,size-8,size-8,0,0,0,.76);drawLayer(shade,DL_CONTROLS)
            if shade.SetDrawLevel then shade:SetDrawLevel(5) end
            local border=texture(box,0,0,size,size,skinPath(action and i==6 and "ultimate" or "slot"));drawLayer(border,DL_OVERLAY)
            local timer=label(box,-3,0,size+6,size-13,action and 31 or 24)
            local progress=rect(box,3,size-5,size-6,3,.28,.93,.84,1);drawLayer(progress,DL_OVERLAY)
            if progress.SetDrawLevel then progress:SetDrawLevel(40) end
            progress:SetHidden(true)
            local stack=label(box,size-23,1,21,23,17);stack:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            local keyPlate=rect(box,2,size-23,size-4,19,.015,.025,.04,.86);drawLayer(keyPlate,DL_OVERLAY)
            if keyPlate.SetDrawLevel then keyPlate:SetDrawLevel(10) end
            keyPlate:SetHidden(not action)
            timer.isNumber=true;X.ApplyControlFont(timer);timer:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            local key=label(box,-1,size-24,size+2,24,action and 18 or 16)
            key:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            local cost
            if action and i<6 then cost=label(box,3,0,size-6,19,17);cost:SetHorizontalAlignment(TEXT_ALIGN_CENTER);cost.isNumber=true;cost:SetHidden(true) end
            f.cells[i]={box=box,image=image,shade=shade,border=border,timer=timer,key=key,stack=stack,progress=progress,cost=cost,size=size,ultimate=action and i==6}
        end
    end
    local group=X.frames.group;group.members={}
    for i=1,6 do
        group.members[i]={name=label(group.root,15,43+(i-1)*55,330,25,24),
            hp=bar(group.root,15,69+(i-1)*55,330,24,HEALTH[1],HEALTH[2],HEALTH[3])}
    end
    X.frames.quest.body=label(X.frames.quest.root,16,43,388,218,23);if X.frames.quest.body.SetVerticalAlignment then X.frames.quest.body:SetVerticalAlignment(TEXT_ALIGN_TOP or 0) end
    X.frames.npc.body=label(X.frames.npc.root,16,43,328,33,23)
    X.frames.npc.questIcon=texture(X.frames.npc.root,11,6,36,36,X.art.."quest_offer.dds");drawLayer(X.frames.npc.questIcon,DL_OVERLAY);X.frames.npc.questIcon:SetHidden(true)
    X.frames.plan.body=label(X.frames.plan.root,16,43,348,114,23)
    local mini=X.frames.mini
    mini.bg:SetHidden(true);mini.skin:SetHidden(true)
    mini.title:SetHidden(true)
    mini.mapSize=266
    mini.canvas=rect(mini.root,27,42,mini.mapSize,mini.mapSize,.015,.025,.035,0)
    mini.tiles={};mini.mapMarkers={}
    mini.ring=texture(mini.root,6,21,308,308,skinPath("ring"));drawLayer(mini.ring,DL_OVERLAY)
    -- Arrow is a top-level sibling of map tiles, never a clipped map child.
    mini.pointerHalo=texture(mini.root,132,147,56,56,X.art.."player_halo.dds");drawLayer(mini.pointerHalo,DL_OVERLAY)
    mini.pointer=texture(mini.root,136,151,48,48,X.art.."player_arrow.dds");drawLayer(mini.pointer,DL_OVERLAY)
    if mini.pointerHalo.SetDrawLevel then mini.pointerHalo:SetDrawLevel(90);mini.pointer:SetDrawLevel(100) end
    mini.directions={}
    for _,v in ipairs({{"N",145,25},{"O",283,163},{"S",145,298},{"W",7,163}}) do
        local c=label(mini.root,v[2],v[3],30,28,22);c:SetText(v[1])
        c:SetHorizontalAlignment(TEXT_ALIGN_CENTER);mini.directions[#mini.directions+1]=c
    end
    mini.plate=texture(mini.root,9,326,302,54,skinPath("mapplate"));drawLayer(mini.plate,DL_BACKGROUND)
    mini.zone=label(mini.root,16,328,288,26,23);mini.zone:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    mini.coords=label(mini.root,16,354,288,24,20);mini.coords:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    mini.clockPlate=texture(mini.root,9,383,302,36,X.art.."clock_plate.dds");drawLayer(mini.clockPlate,DL_BACKGROUND)
    mini.clock=label(mini.root,16,383,288,36,28);mini.clock:SetHorizontalAlignment(TEXT_ALIGN_CENTER);mini.clock.isNumber=true;X.ApplyControlFont(mini.clock)
    if X.CreateExtras then X.CreateExtras(label,texture,rect,anch,bar,updateBar) end
    if X.CreateModern then X.CreateModern(label,texture,rect,anch,bar,updateBar) end
    if X.CreateAdvanced then X.CreateAdvanced(label,texture,rect,anch,bar,updateBar) end
    if X.CreateOverhaul then X.CreateOverhaul(label,texture,rect,anch,bar,updateBar) end
    if X.CreateVanguard then X.CreateVanguard(label,texture,rect,anch,bar,updateBar)end
    if X.CreateScenes then X.CreateScenes(label,texture,rect,anch) end
    X.PaintTheme();X.ApplyLayout();X.hudReady=true
end
function X.Surface(c,r,g,b,a)
    c.xbnSurface={r,g,b,a}
    if X.db.theme=="Chronik" and r<.19 and g<.24 and b<.29 and a>.35 then
        local strength=math.max(r,g,b);c:SetCenterColor(strength*.95+.012,strength*.64+.012,strength*.36+.009,a)
    else c:SetCenterColor(r,g,b,a) end
end
function X.PaintTheme()
    local p=palettes[X.db.theme] or palettes.Fantasy
    local res=X.art..(X.db.theme=="Chronik" and "chronik_resource.dds" or X.db.theme=="Eclipse" and "eclipse_resource.dds" or X.db.theme=="Aether" and "aether_resource.dds" or "nexus_resource.dds")
    for _,b in ipairs(X.bars) do setTexture(b.fill,res);setTexture(b.trail,res) end
    for _,nodes in pairs(X.previewNodes) do for _,c in ipairs(nodes)do if c.xbnSurface then X.Surface(c,unpack(c.xbnSurface)) end end end
    for _,f in pairs(X.frames) do
        f.bg:SetCenterColor(unpack(p.bg)); f.bg:SetEdgeColor(unpack(p.border)); color(f.title,p.accent)
        if f.id~="mini" and f.id~="damage" then setTexture(f.skin,skinPath(f.id));f.skin:SetHidden(false) end
        if f.portrait then
            setTexture(f.portrait.ring,skinPath("portrait_ring"))
            f.portrait.image.lastFile=nil;setTexture(f.portrait.image,skinPath("portrait_fallback"))
            color(f.portrait.level,p.accent)
        end
        if f.cells then for _,c in ipairs(f.cells) do
            c.box:SetEdgeColor(unpack(p.border));setTexture(c.border,skinPath(c.ultimate and "ultimate" or "slot"))
            color(c.key,p.accent)
        end end
    end
    if X.frames.mini then
        local m=X.frames.mini
        setTexture(m.ring,skinPath("ring"));setTexture(m.plate,skinPath("mapplate"))
        for _,c in ipairs(m.directions) do color(c,p.accent) end
        color(m.zone,p.accent)
    end
end
-- Shared pure geometry: live controls, editor copies, and QA all call
-- the exact same calculation. Uniform fit keeps the UI proportional on TV,
-- 4K, tablet, ultrawide and narrower displays.
function X.FrameGeometry(f,p,sw,sh)
    if type(sw)~="number" or type(sh)~="number" or sw<1 or sh<1 or not f or not p then return end
    local h=f.liveH or f.h
    if f.w<=0 or h<=0 then return end
    local base=math.min(sw/1920,sh/1080)
    local scale=math.min(X.Clamp(p.scale,.4,2.4)*base,3.5,sw/f.w,sh/h)
    local x=X.Clamp(p.x,0,1)*math.max(0,sw-f.w*scale)
    local y=X.Clamp(p.y,0,1)*math.max(0,sh-f.h*scale)
    return x,y,scale
end
function X.PositionFrame(f,p,sw,sh)
    local x,y,scale=X.FrameGeometry(f,p,sw,sh)
    if not scale then return end
    f.root:SetScale(scale)
    anch(f.root,GuiRoot,x,y);f.root:SetAlpha(X.Clamp(p.opacity,15,100)/100)
    f.skin:SetAlpha(X.Clamp(p.skinOpacity or 100,0,100)/100)
    if f.id=="mini" then
        local alpha=X.Clamp(p.skinOpacity or 100,0,100)/100
        f.ring:SetAlpha(alpha);f.plate:SetAlpha(alpha);f.clockPlate:SetAlpha(alpha)
    end
end
function X.ResizeFrame(id,h)
    local f=X.frames[id];if not f then return end
    h=X.Clamp(h,80,f.h)
    if f.liveH==h then return end
    f.liveH=h;f.root:SetDimensions(f.w,h);f.bg:SetDimensions(f.w,h);f.skin:SetDimensions(f.w,h)
    local sw,sh=GuiRoot:GetDimensions();X.PositionFrame(f,X.Layout()[id],sw,sh)
end
function X.ApplyElementLayout(id,key)
    local f=X.frames[id];if not f then return end
    local sw,sh=GuiRoot:GetDimensions();X.PositionFrame(f,X.Layout()[id],sw,sh)
    if key=="font" then for _,c in ipairs(X.labels)do if c.xbnFrameId==id then X.ApplyControlFont(c)end end end
    if X.RefreshPreviewLayout then X.RefreshPreviewLayout(id,key=="font")end
end
function X.ApplyLayout()
    if not GuiRoot then return end
    local l=X.Layout();local sw,sh=GuiRoot:GetDimensions()
    if not sw or not sh or sw<1 or sh<1 then return end
    X.layoutScreenW=sw;X.layoutScreenH=sh
    for id,f in pairs(X.frames) do X.PositionFrame(f,l[id],sw,sh) end
    X.RefreshFonts()
    if X.RefreshPreviewLayout then X.RefreshPreviewLayout() end
end
function X.CheckResolution()
    if not X.hudReady or not GuiRoot then return end
    local sw,sh=GuiRoot:GetDimensions()
    if sw and sh and sw>0 and sh>0 and (sw~=X.layoutScreenW or sh~=X.layoutScreenH) then X.ApplyLayout()end
end
local function setFrameVisible(id,valid,preview)
    local f=X.frames[id]
    local show=not not (X.db.hud and X.db.theme~="ESO" and X.FrameAllowed(id) and (valid or preview))
    if f.root:IsHidden()==show then f.root:SetHidden(not show)end
end
local buffWarnings={}
local function showIcons(f,unit)
    local count=GetNumBuffs and GetNumBuffs(unit) or 0
    local now=GetFrameTimeSeconds and GetFrameTimeSeconds() or 0
    local rows={}
    for i=1,math.min(count,128)do
        local name,start,finish,_,stack,path,_,effectType=GetUnitBuffInfo(unit,i)
        if name and path and path~="" and (not finish or finish==0 or finish>now) then
            rows[#rows+1]={index=i,name=name,start=start,finish=finish,stack=stack,path=path,negative=BUFF_EFFECT_TYPE_DEBUFF~=nil and effectType==BUFF_EFFECT_TYPE_DEBUFF}
        end
    end
    if X.db.buffSort then table.sort(rows,function(a,b)local af=a.finish and a.finish>0 and a.finish or math.huge;local bf=b.finish and b.finish>0 and b.finish or math.huge;return af==bf and a.index<b.index or af<bf end)end
    if unit=="player" then for k,expiry in pairs(buffWarnings)do if expiry<=now then buffWarnings[k]=nil end end end
    local display=math.min(#rows,#f.cells)
    for i=1,display do
        local v,c=rows[i],f.cells[i];c.box:SetHidden(false);setTexture(c.image,v.path)
        local remaining=v.finish and v.finish>0 and math.max(0,v.finish-now) or 0
        local expiring=remaining>0 and remaining<=X.db.buffExpiry
        if expiring and not v.negative and unit=="player" and X.playerCombat then
            local k=v.name..":"..tostring(v.finish)
            if not buffWarnings[k] then buffWarnings[k]=v.finish;if X.PlayCue then X.PlayCue("buff")end end
        end
        local r,g,b=expiring and 1 or v.negative and .98 or .51,expiring and .52 or v.negative and .35 or .93,expiring and .22 or v.negative and .39 or .70
        c.shade:SetHidden(true)
        setText(c.timer,remaining>0 and (remaining>=60 and math.floor(remaining/60).."m" or math.ceil(remaining).."s") or "")
        c.timer:SetColor(r,g,b,1);c.box:SetEdgeColor(r,g,b,1)
        setText(c.key,v.stack and v.stack>1 and v.stack or "")
        local duration=v.start and v.finish and v.finish>v.start and v.finish-v.start or 0
        local ratio=duration>0 and X.Clamp(remaining/duration,0,1) or 0
        c.progress:SetHidden(ratio<=0)
        if ratio>0 then c.progress:SetCenterColor(r,g,b,1)end
        X.SetAnimatedRatio(c,"progress",ratio,f.root)
    end
    for i=display+1,#f.cells do f.cells[i].box:SetHidden(true) end
    f.renderedBuffs=display;f.empty=display==0;if f.empty then f.root:SetHidden(true) end
end
local controllerKeys={"X","Y","B","LB","RB","LB+RB"};local keyboardKeys={"1","2","3","4","5","R"}
local function actionBar(f,cat,active)
    f.renderedGood=false;f.renderedCategory=cat;local all=true
    local keys=(not IsInGamepadPreferredMode or IsInGamepadPreferredMode()) and controllerKeys or keyboardKeys
    -- Display slot indices; real input bindings remain controlled by ESO.
    for i,c in ipairs(f.cells) do
        local slot=i+2
        local used=cat and IsSlotUsed and IsSlotUsed(slot,cat)
        if i==6 and not used and f.ultimateValue then setText(f.ultimateValue,"") end
        c.box:SetHidden(false)
        local path=used and GetSlotTexture and GetSlotTexture(slot,cat)
        c.image:SetHidden(not path or path=="")
        if used and (type(path)~="string" or path=="")then all=false end
        if path and path~="" then setTexture(c.image,path) end
        local remain,duration=0,0
        if used and GetSlotCooldownInfo then remain,duration=GetSlotCooldownInfo(slot,cat);remain=remain or 0;duration=duration or 0 end
        local isUsable=not used or not IsSlotUsable or IsSlotUsable(slot,cat)
        c.shade:SetHidden(not used or (remain<=0 and isUsable))
        X.SetAnimatedRatio(c,"shade",remain>0 and duration>0 and X.Clamp(remain/duration,0,1) or 1,f.root)
        local effect=used and GetActionSlotEffectTimeRemaining and GetActionSlotEffectTimeRemaining(slot,cat) or 0
        local totalEffect=used and GetActionSlotEffectDuration and GetActionSlotEffectDuration(slot,cat) or 0
        local countdown=""
        local progress=0
        if remain>0 then
            countdown=remain<3000 and string.format("%.1f",remain/1000) or tostring(math.ceil(remain/1000))
            c.timer:SetColor(1,.87,.61,1);progress=duration>0 and X.Clamp(remain/duration,0,1) or 0
            c.progress:SetCenterColor(1,.64,.27,1)
        elseif effect and effect>0 then
            countdown=effect<3000 and string.format("%.1f",effect/1000) or tostring(math.ceil(effect/1000))
            c.timer:SetColor(.59,1,.82,1);progress=totalEffect>0 and X.Clamp(effect/totalEffect,0,1) or 0
            c.progress:SetCenterColor(.25,.91,.65,1)
        else c.timer:SetColor(1,1,1,1) end
        if i==6 and used and GetUnitPower and (COMBAT_MECHANIC_FLAGS_ULTIMATE or POWERTYPE_ULTIMATE) then
            local flag=COMBAT_MECHANIC_FLAGS_ULTIMATE or POWERTYPE_ULTIMATE
            local ult=GetUnitPower("player",flag)
            local cost=GetSlotAbilityCost and X.Try("Ultimate-Kosten",GetSlotAbilityCost,slot,flag,cat) or nil
            if type(cost)=="number" and cost>0 then
                local charge=X.Clamp((ult or 0)/cost,0,1)
                if f.ultimateValue then setText(f.ultimateValue,"ULT "..X.Number(ult).."/"..X.Number(cost).." · "..math.floor(charge*100+.5).."%") end
                if remain<=0 then progress=charge;countdown=X.Number(ult);c.timer:SetColor(progress>=1 and .40 or 1,progress>=1 and 1 or .89,.51,1);c.progress:SetCenterColor(.96,.75,.23,1) end
            elseif remain<=0 then countdown=X.Number(ult);if f.ultimateValue then setText(f.ultimateValue,"ULT "..X.Number(ult)) end end
        end
        c.progress:SetHidden(progress<=0)
        X.SetAnimatedRatio(c,"progress",progress,f.root)
        setText(c.timer,countdown)
        local rec=X.rotationRecommendation
        local recommended=active and rec and rec.ready and rec.slot==slot and X.rotationCategory==cat and X.db.rotationEnabled
        if recommended then c.box:SetEdgeColor(1,.79,.29,1)
        elseif active and used and isUsable and remain<=0 then c.box:SetEdgeColor(.25,.72,.69,1)
        else c.box:SetEdgeColor(.18,.28,.35,1) end
        local stack=used and GetActionSlotEffectStackCount and GetActionSlotEffectStackCount(slot,cat) or 0
        setText(c.stack,stack and stack>1 and tostring(stack) or "")
        setText(c.key,keys[i])
        if c.cost then
            local costs={}
            if X.db.actionCosts and used and cat and X.SlotResourceCosts then
                local stamp=X.Now()
                if c.costCat~=cat or c.costName~=path or not c.costAt or stamp-c.costAt>.6 then
                    c.costs=X.SlotResourceCosts(slot,cat);c.costCat=cat;c.costName=path;c.costAt=stamp
                end
                costs=c.costs or {}
            end
            local v=costs[1]
            c.cost:SetHidden(not v or remain>0 or effect and effect>0 or stack and stack>1)
            if v then setText(c.cost,v.kind.." "..X.Number(v.cost));c.cost:SetColor(v.r,v.g,v.b,1)end
        end
        c.box:SetAlpha(active and 1 or .57)
    end
    f.renderedGood=all
end
local function updatePortrait(f,unit)
    if not f.portrait then return end
    local path
    if X.db.portraitMode~="Silhouette" and GetUnitClassId and GetNumClasses and GetClassInfo then
        local classId=GetUnitClassId(unit)
        if classId and classId>0 then
            if not X.classIcons then
                X.classIcons={}
                for i=1,GetNumClasses() do
                    local id,_,normal,_,_,_,keyboard,gamepad=GetClassInfo(i)
                    if id then X.classIcons[id]=gamepad or keyboard or normal end
                end
            end
            path=X.classIcons[classId]
        end
    end
    if (not path or path=="") and type(GetUnitSilhouetteTexture)=="function" then
        path=X.Try("Silhouette",GetUnitSilhouetteTexture,unit)
    end
    if type(path)~="string" or path=="" then path=skinPath("portrait_fallback") end
    setTexture(f.portrait.image,path)
    local lvl=type(GetUnitLevel)=="function" and GetUnitLevel(unit) or 0
    local cp=type(GetUnitChampionPoints)=="function" and GetUnitChampionPoints(unit) or 0
    setText(f.portrait.level,(cp or 0)>0 and "CP "..tostring(cp) or (lvl or 0)>0 and tostring(lvl) or "")
end
function X.UpdateCombat()
    if not X.hudReady then return end
    local preview=X.db.preview and not X.HudShowing()
    local hud=X.HudShowing()
    if not hud and not preview then for id,f in pairs(X.frames) do if id~="dialog" and id~="sceneinfo" then f.root:SetHidden(true) end end;return end
    if X.db.theme=="ESO" or not X.db.hud then for _,f in pairs(X.frames) do f.root:SetHidden(true) end;return end
    local p=palettes[X.db.theme] or palettes.Fantasy
    local exists=DoesUnitExist and DoesUnitExist("reticleover")
    setFrameVisible("player",hud,preview); setFrameVisible("target",hud and exists,preview)
    setFrameVisible("front",hud,preview);setFrameVisible("back",hud,preview)
    setFrameVisible("buffs",hud,preview);setFrameVisible("debuffs",hud and exists,preview)
    X.RenderPart("resources",function()
    local me=X.frames.player;if me.root:IsHidden()then return end;setText(me.title,(GetUnitName and X.Clean(GetUnitName("player")) or "Spieler"));updatePortrait(me,"player")
    powers("player",COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH,me.hp,HEALTH[1],HEALTH[2],HEALTH[3])
    powers("player",COMBAT_MECHANIC_FLAGS_MAGICKA or POWERTYPE_MAGICKA,me.mp)
    powers("player",COMBAT_MECHANIC_FLAGS_STAMINA or POWERTYPE_STAMINA,me.sp)
    local delta=me.hp.lastDelta
    if X.db.barDeltas and delta and delta~=0 and X.Now()-(me.hp.deltaAt or -100)<1 then
        setText(me.status,(delta>0 and "+" or "")..X.Number(delta));me.status:SetColor(delta>0 and .35 or 1,delta>0 and 1 or .61,.45,1)
    else
        setText(me.status,X.InCombat() and "KAMPF" or "BEREIT");me.status:SetColor(X.InCombat() and 1 or .53,X.InCombat() and .52 or .95,.69,1)
    end
    end)
    X.RenderPart("target",function()
    local t=X.frames.target
    if not exists then t.prevName=nil end
    if exists and not t.root:IsHidden() then
        local n=X.Clean(GetUnitName("reticleover"))
        if t.prevName~=n then t.hp.current=nil;t.mp.current=nil;t.sp.current=nil;t.prevName=n end
        local lvl=GetUnitLevel and GetUnitLevel("reticleover") or 0
        local cp=GetUnitChampionPoints and GetUnitChampionPoints("reticleover") or 0
        setText(t.title,n);updatePortrait(t,"reticleover")
        powers("reticleover",COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH,t.hp,HEALTH[1],HEALTH[2],HEALTH[3])
        if X.UpdateTargetResources then X.UpdateTargetResources(t,true) end
        local hostile=IsUnitAttackable and IsUnitAttackable("reticleover")
        setText(t.detail,(hostile and "Feindlich" or "Neutral").." · "..((cp or 0)>0 and "CP "..cp or "Stufe "..(lvl or 0)))
    elseif preview then updateBar(t.hp,0,0);if X.UpdateTargetResources then X.UpdateTargetResources(t,false) end;setText(t.title,"Zielposition");setText(t.detail,"Vorschau");setTexture(t.portrait.image,skinPath("portrait_fallback"));setText(t.portrait.level,"") end
    end)
    X.RenderPart("action",function()
    local active=GetActiveHotbarCategory and GetActiveHotbarCategory()
    local primary=HOTBAR_CATEGORY_PRIMARY;local backup=HOTBAR_CATEGORY_BACKUP
    local standard=active~=nil and (active==primary or active==backup)
    if not standard then
        X.frames.front.root:SetHidden(true);X.frames.back.root:SetHidden(true)
    elseif X.db.hotbarMode=="Aktiv" then
        X.frames.back.root:SetHidden(true)
        setText(X.frames.front.title,active==backup and "WAFFE 2  •  AKTIV" or "WAFFE 1  •  AKTIV")
        if not X.frames.front.root:IsHidden() then actionBar(X.frames.front,active,true)end
    else
        setText(X.frames.front.title,active==primary and "WAFFE 1  •  AKTIV" or "Waffe 1")
        setText(X.frames.back.title,active==backup and "WAFFE 2  •  AKTIV" or "Waffe 2")
        if not X.frames.front.root:IsHidden() then actionBar(X.frames.front,primary,active==primary) end
        if not X.frames.back.root:IsHidden() then actionBar(X.frames.back,backup,active==backup) end
    end
    end)
    if GetUnitBuffInfo then
        local now=X.Now()
        if not X.lastBuffs or now-X.lastBuffs>=.35 then
            X.lastBuffs=now
            X.RenderPart("buffs",function()if not X.frames.buffs.root:IsHidden()then showIcons(X.frames.buffs,"player")end end)
            X.RenderPart("debuffs",function()if exists and not X.frames.debuffs.root:IsHidden()then showIcons(X.frames.debuffs,"reticleover")end end)
        else
            if X.frames.buffs.empty then X.frames.buffs.root:SetHidden(true) end
            if X.frames.debuffs.empty then X.frames.debuffs.root:SetHidden(true) end
        end
    end
    X.frames.npc.root:SetHidden(true)
end
function X.UpdateSlowHUD()
    if not X.hudReady then return end
    local hud=X.HudShowing();local preview=X.db.preview and not hud
    if not hud and not preview then return end
    X.RenderPart("group",function()
    local group=X.frames.group;local num=GetGroupSize and GetGroupSize() or 0
    setFrameVisible("group",hud and num>0,preview)
    if group.root:IsHidden()then return end
    local j=0
    setText(group.title,"Gruppe · "..num)
    for i=1,num do
        local tag=GetGroupUnitTagByIndex and GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist and DoesUnitExist(tag) and j<X.Clamp(X.db.groupLimit,1,6) then
            j=j+1; local row=group.members[j]
            row.name:SetHidden(false);row.hp.base:SetHidden(false);row.hp.text:SetHidden(false)
            local state=IsUnitDead and IsUnitDead(tag) and " · TOT" or IsUnitOnline and not IsUnitOnline(tag) and " · OFFLINE" or ""
            setText(row.name,X.Clean(GetUnitName(tag))..state); powers(tag,COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH,row.hp)
        end
    end
    for i=j+1,#group.members do group.members[i].name:SetHidden(true);group.members[i].hp.base:SetHidden(true);group.members[i].hp.text:SetHidden(true) end
    X.ResizeFrame("group",X.db.compactLists and not preview and (45+math.max(1,j)*55) or group.h)
    end)
    if X.UpdateQuestTracker then X.UpdateQuestTracker(hud,preview) end
    X.RenderPart("plan",function()
    setFrameVisible("plan",hud and not (X.db.combatFocus and X.InCombat()),preview)
    local plan=X.frames.plan
    if plan.root:IsHidden()then return end
    local done,total,materials,missing=X.Progress()
    if plan.gearBar then
        setText(plan.title,"Build · "..X.db.active)
        updateBar(plan.gearBar,done,total)
        updateBar(plan.materialBar,materials-missing,materials)
    else setText(plan.body,X.db.active..": "..done.."/"..total.." Ausrüstung\n"..(materials-missing).."/"..materials.." Materialziele") end
    end)
end
-- Crop a true tiled ESO map into an original circular viewport.
-- 32 horizontal bands are intersected with each game's map tile; no fake coordinates.
function X.CircleSegments(mapX,mapY,zoom,nx,ny,bands)
    local out={}; local radius=.5; local width=1/zoom
    local left=mapX-width/2;local top=mapY-width/2
    bands=bands or 32
    for i=0,bands-1 do
        local sy0=i/bands;local sy1=(i+1)/bands
        local dist=math.max(math.abs(sy0-radius),math.abs(sy1-radius))
        local half=math.sqrt(math.max(0,radius^2-dist^2))
        local x0=math.max(0,left+(radius-half)*width);local x1=math.min(1,left+(radius+half)*width)
        local y0=math.max(0,top+sy0*width);local y1=math.min(1,top+sy1*width)
        if x1>x0 and y1>y0 then
            local tx0=math.floor(x0*nx);local tx1=math.min(nx-1,math.ceil(x1*nx)-1)
            local ty0=math.floor(y0*ny);local ty1=math.min(ny-1,math.ceil(y1*ny)-1)
            for ty=ty0,ty1 do for tx=tx0,tx1 do
                local a=math.max(x0,tx/nx);local b=math.min(x1,(tx+1)/nx)
                local c=math.max(y0,ty/ny);local d=math.min(y1,(ty+1)/ny)
                if b>a and d>c then out[#out+1]={tile=ty*nx+tx+1,x=(a-left)/width,y=(c-top)/width,w=(b-a)/width,h=(d-c)/width,
                    u0=a*nx-tx,u1=b*nx-tx,v0=c*ny-ty,v1=d*ny-ty} end
            end end
        end
    end
    return out
end
function X.UpdateMiniPointer(f,heading,valid)
    local size=X.Clamp(X.db.miniPointerSize,32,72)
    local on=valid and X.db.miniPointer~=false
    f.pointer:SetHidden(not on);f.pointerHalo:SetHidden(not on)
    if not on then X.SetAnimatedHeading(f.pointer,f.root,0,false);return end
    if f.pointerLastSize~=size then
        local cx=27+f.mapSize/2;local cy=42+f.mapSize/2
        f.pointer:SetDimensions(size,size);anch(f.pointer,f.root,cx-size/2,cy-size/2)
        f.pointerHalo:SetDimensions(size+12,size+12);anch(f.pointerHalo,f.root,cx-(size+12)/2,cy-(size+12)/2)
        if f.pointer.SetDrawLevel then f.pointerHalo:SetDrawLevel(90);f.pointer:SetDrawLevel(100) end
        f.pointerLastSize=size
    end
    if X.db.miniHeading=="Kamera" and GetPlayerCameraHeading then
        local h=GetPlayerCameraHeading();if type(h)=="number" then heading=h end
    end
    X.SetAnimatedHeading(f.pointer,f.root,-(tonumber(heading) or 0),true)
end
function X.UpdateMini()
    local f=X.frames.mini; if not X.hudReady or not f then return end
    local hud=X.HudShowing();local preview=X.db.preview and not hud
    setFrameVisible("mini",hud,preview)
    if f.root:IsHidden() then return end
    for _,c in ipairs(f.directions) do c:SetHidden(not X.db.miniCompass) end
    f.zone:SetHidden(not X.db.miniZone);f.coords:SetHidden(not X.db.miniCoordinates)
    local map,x,y,heading=X.Position()
    X.UpdateMiniPointer(f,heading,map~=nil)
    if not map or not GetMapNumTilesForMapId or not GetMapTileTextureForMapId then
        f.tileCache=nil
        for _,c in ipairs(f.tiles) do c:SetHidden(true) end
        for _,c in ipairs(f.mapMarkers) do c:SetHidden(true) end
        setText(f.zone,"Karte nicht verfügbar");setText(f.coords,"");return
    end
    local zoom=X.Clamp(X.db.miniZoom,1,12)
    local nx,ny=GetMapNumTilesForMapId(map)
    if not nx or not ny or nx<1 or ny<1 then f.tileCache=nil;for _,c in ipairs(f.tiles)do c:SetHidden(true) end;for _,c in ipairs(f.mapMarkers)do c:SetHidden(true)end;return end
    local bands=(X.db.mapQuality==16 or X.db.mapQuality==24 or X.db.mapQuality==32) and X.db.mapQuality or 24
    local cache=f.tileCache
    if not cache or cache.map~=map then cache={map=map,files={}};f.tileCache=cache end
    local moved=cache.incomplete or not cache.x or math.abs(cache.x-x)>.00025 or math.abs(cache.y-y)>.00025 or cache.zoom~=zoom or cache.nx~=nx or cache.ny~=ny or cache.bands~=bands
    local segs
    if moved then
        cache.x=x;cache.y=y;cache.zoom=zoom;cache.nx=nx;cache.ny=ny;cache.bands=bands
        segs=X.CircleSegments(x,y,zoom,nx,ny,bands)
    else segs=nil end
    if segs then
    cache.incomplete=false
    for i,s in ipairs(segs) do
        local c=f.tiles[i]
        if not c then c=texture(f.canvas,0,0,1,1);c:SetDrawLayer(DL_CONTROLS);f.tiles[i]=c end
        local file=cache.files[s.tile]
        if not file or file=="" then file=GetMapTileTextureForMapId(map,s.tile);if file and file~="" then cache.files[s.tile]=file else cache.incomplete=true end end
        c:SetHidden(not file or file=="")
        if file and file~="" then
            if c.lastFile~=file then c:SetTexture(file);c.lastFile=file end
            c:SetTextureCoords(s.u0,s.u1,s.v0,s.v1);c:SetDimensions(s.w*f.mapSize,s.h*f.mapSize);anch(c,f.canvas,s.x*f.mapSize,s.y*f.mapSize)
        end
    end
    for i=#segs+1,#f.tiles do f.tiles[i]:SetHidden(true) end
    end
    local points=X.GetPoints(map); local shown=0
    local function marker(px,py,path,isFocus)
        local dx=(px-x)*zoom;local dy=(py-y)*zoom
        if dx*dx+dy*dy>.215 or shown>=60 then return end
        shown=shown+1;local c=f.mapMarkers[shown]
        if not c then c=texture(f.canvas,0,0,18,18);c:SetDrawLayer(DL_OVERLAY);f.mapMarkers[shown]=c end
        setTexture(c,path);local size=(isFocus and 36 or 22)*X.Clamp(X.db.pinScale,50,175)/100;c:SetDimensions(size,size)
        if c.SetDrawLevel then c:SetDrawLevel(isFocus and 25 or 5) end
        anch(c,f.canvas,(.5+dx)*f.mapSize-size/2,(.5+dy)*f.mapSize-size/2);c:SetHidden(false)
    end
    if X.PollQuestPins then for _,p in ipairs(X.PollQuestPins(map))do marker(p.x,p.y,X.art..p.texture,true)end end
    if GetGroupSize and GetMapPlayerPosition then
        for i=1,math.min(GetGroupSize() or 0,12)do
            local gx,gy,_,visible,symbolic=GetMapPlayerPosition("group"..i)
            if visible and not symbolic and X.ValidPosition(gx,gy) and (gx~=0 or gy~=0) and X.Distance2(gx,gy,x,y)>.0000001 then marker(gx,gy,X.art.."chronik_group_pin.dds")end
        end
    end
    local focus=X.db.pins and X.FarmTarget and X.FarmTarget(map)
    if focus then marker(focus.x,focus.y,X.art.."pin_focus.dds",true) end
    if X.db.miniWaypoint and GetMapPlayerWaypoint then
        local wx,wy=GetMapPlayerWaypoint()
        if X.ValidPosition(wx,wy) and not (wx==0 and wy==0) then marker(wx,wy,X.art.."travel.dds") end
    end
    for _,p in ipairs(points) do
        if shown>=60 then break end
        if not focus or X.Distance2(focus.x,focus.y,p.x,p.y)>.0000001 then marker(p.x,p.y,X.PinTexture and X.PinTexture(p.category) or X.art..X.icons[p.category]) end
    end
    -- Also display discovered ESO points of interest from the actual game map.
    if X.db.miniPOI and GetCurrentMapZoneIndex and GetNumPOIs and GetPOIMapInfo then
        local zi=GetCurrentMapZoneIndex()
        if zi and zi>0 then
            for i=1,GetNumPOIs(zi) do
                local px,py,_,icon,shown,_,discovered=GetPOIMapInfo(zi,i)
                if shown and discovered and X.ValidPosition(px,py) and icon and icon~="" then marker(px,py,icon) end
            end
        end
    end
    for i=shown+1,#f.mapMarkers do f.mapMarkers[i]:SetHidden(true) end
    setText(f.zone,X.Clean(GetMapNameById and GetMapNameById(map) or GetMapName()))
    setText(f.coords,string.format("%.1f / %.1f · %d Pins",x*100,y*100,shown))
end
