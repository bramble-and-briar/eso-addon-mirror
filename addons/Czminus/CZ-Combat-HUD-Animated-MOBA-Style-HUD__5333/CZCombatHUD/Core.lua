CZCombatHUD={}
local A=CZCombatHUD
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local N="CZCombatHUD"
A.version="1.2.4"
A.defaults={enabled=true,language="auto",theme="rift",scale=100,opacity=100,
    offsetX=0,offsetY=0,portraitModes={},showBuffs=true,showPermanentBuffs=false,showStats=true,showGear=true,showKeys=true,
    showEffects=true,showGCD=true,showCompanion=true,showResourceTint=true,showGearCooldown=true,
    showUltimatePoints=false,showUltimateLiquid=true,key1="",key2="",key3="",key4="",key5="",key6="",key7="",key8="",
    gear1="head",gear2="chest",gear3="hands",gear4="neck",gear5="ring1",gear6="ring2",setCDRules="",showShield=true,showTrauma=true,showTraumaBorder=true,showAmounts=true,showRecovery=true,showSkillRanks=true,animateResources=true,statPage=1}
A.themes={rift={en="Rift (MOBA inspired)",zh="峡谷（MOBA 致敬）"},native={en="ESO classic (hide panel)",zh="ESO经典（关闭面板）",native=true}}
A.W,A.H=925,142
A.gearChoices={
    {"empty",nil,"Empty","空"},
    {"head",EQUIP_SLOT_HEAD,"Head","头部"},
    {"shoulders",EQUIP_SLOT_SHOULDERS,"Shoulders","肩部"},
    {"chest",EQUIP_SLOT_CHEST,"Chest","胸部"},
    {"hands",EQUIP_SLOT_HAND,"Hands","手部"},
    {"waist",EQUIP_SLOT_WAIST,"Waist","腰部"},
    {"legs",EQUIP_SLOT_LEGS,"Legs","腿部"},
    {"feet",EQUIP_SLOT_FEET,"Feet","脚部"},
    {"neck",EQUIP_SLOT_NECK,"Neck","项链"},
    {"ring1",EQUIP_SLOT_RING1,"Ring 1","戒指 1"},
    {"ring2",EQUIP_SLOT_RING2,"Ring 2","戒指 2"}
}
A.gearIndex={}
for _,q in ipairs(A.gearChoices)do A.gearIndex[q[1]]=q[2] end
local function finite(v)return type(v)=="number" and v==v and math.abs(v)<1e12 end
local function clamp(v,a,b)return math.min(b,math.max(a,v)) end
local function ratio(a,b)if not finite(a) or not finite(b) or b<=0 then return 0 end;return clamp(a/b,0,1) end
local function num(v)return finite(v) and math.floor(v+.5) or 0 end
local function comma(v)
    if not finite(v) then return "--" end
    local s=tostring(num(v));local n
    repeat s,n=s:gsub("^(-?%d+)(%d%d%d)","%1,%2") until n==0
    return s
end
function A.tr(en,zh)return A.language=="zh" and zh or en end
local ART="CZCombatHUD/Textures/"
-- Native definition IDs, not class/race selection indexes or localized names.
-- GetUnitClassId/GetUnitRaceId are documented public ingame APIs.
-- Arcanist is definition 117, not sequential index 7.
local portraitClasses={[1]="dragonknight",[2]="sorcerer",[3]="nightblade",[4]="warden",
    [5]="necromancer",[6]="templar",[117]="arcanist"}
local portraitRaces={[1]="breton",[2]="redguard",[3]="orc",[4]="dunmer",[5]="nord",
    [6]="argonian",[7]="altmer",[8]="bosmer",[9]="khajiit",[10]="imperial"}
local portraitModes={auto=true,male=true,female=true,native=true}
-- Fixed, local, allowlisted paths only. No directory enumeration, I/O,
-- external URL, shell calls or arbitrary filenames.
A.customSlots={}
A.customPortraitPaths={}
local customSlotByPath={}
for i=1,10 do
    local mode=string.format("custom%02d",i)
    local path=string.format("CZCombatHUD/CustomPortraits/Portrait%02d.dds",i)
    portraitModes[mode]=true
    A.customPortraitPaths[mode]=path
    customSlotByPath[path]=mode
end
function A.getPortraitChoices()
    local choices={A.tr("Automatic (race, class, gender)","自动匹配（种族、职业、性别）"),
        A.tr("Illustrated male variant","原创男性头像"),A.tr("Illustrated female variant","原创女性头像"),
        A.tr("Native class emblem","原生白色职业徽记")}
    local values={"auto","male","female","native"}
    for i=1,10 do
        local mode=string.format("custom%02d",i)
        if A.customSlots[mode] then
            choices[#choices+1]=A.tr("Personal portrait ","自定义头像 ")..string.format("%02d",i)
            values[#values+1]=mode
        end
    end
    return choices,values
end
function A.getPortraitMode()
    local id=GetCurrentCharacterId()
    local modes=A.sv and A.sv.portraitModes
    local value=type(id)=="string" and id~="" and type(modes)=="table" and modes[id]
    return portraitModes[value] and value or "auto"
end
function A.getPortraitMenuMode()
    local mode=A.getPortraitMode()
    if A.customPortraitPaths[mode] and not A.customSlots[mode] then return "native" end
    return mode
end
function A.setPortraitMode(mode)
    if not portraitModes[mode] then mode="auto" end
    if A.customPortraitPaths[mode] and not A.customSlots[mode] then return end
    local id=GetCurrentCharacterId()
    if type(id)~="string" or id=="" then return end
    if type(A.sv.portraitModes)~="table" then A.sv.portraitModes={} end
    A.sv.portraitModes[id]=mode~="auto" and mode or nil
end
function A.portraitPath(classId,raceId,gender,mode)
    if mode=="native" then return nil end
    if A.customPortraitPaths[mode] then return A.customPortraitPaths[mode] end
    local c,r=portraitClasses[classId],portraitRaces[raceId]
    if not c or not r then return nil end
    local sex=mode=="male" and "male" or mode=="female" and "female" or
        (gender==GENDER_MALE and "male" or gender==GENDER_FEMALE and "female" or nil)
    if not sex then return nil end
    return ART.."Portraits/"..c.."_"..r.."_"..sex..".dds"
end
local function rect(p,x,y,w,h,layer,level,tex)
    -- Native backdrops always provide the structural fills. Optional original
    -- material textures lie above them and are never required for visibility.
    local c=WM:CreateControl(nil,p,tex~=nil and CT_TEXTURE or CT_BACKDROP)
    c:SetMouseEnabled(false);c:SetDrawTier(DT_PARENT);c:SetDrawLayer(layer or DL_CONTROLS);c:SetDrawLevel(level or 1)
    if tex~=nil then if tex~="" then c:SetTexture(tex) end
    else c.czSolid=true;c:SetEdgeColor(0,0,0,0);c:SetCenterColor(1,1,1,1) end
    c:SetPixelRoundingEnabled(true);c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);c:SetDimensions(w,h);return c
end
-- A missing texture may be represented by a client placeholder.
-- Require both native successful texture loading and our supported
-- exact square dimensions. This is a texture probe, not a file scan.
local function validCustomTexture(c)
    if not c:IsTextureLoaded() then return false end
    local w,h=c:GetTextureFileDimensions()
    return w==256 and h==256
end
local function announceCustomChoices()
    if A.onCustomPortraitsChanged then A.onCustomPortraitsChanged() end
end
-- Scan using fully visible native texture controls. A 1px, zero-alpha
-- probe can be culled by the renderer before the texture is requested.
-- The panel is temporary, non-interactive, and only shown on user request.
local referencePath=ART.."Portraits/sorcerer_khajiit_male.dds"
local function scanLabel(p,x,y,w,h,text)
    local c=WM:CreateControl(nil,p,CT_LABEL)
    c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);c:SetDimensions(w,h)
    c:SetFont("ZoFontGameSmall");c:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER);c:SetDrawTier(DT_PARENT)
    c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(5);c:SetText(text)
    c:SetColor(.96,.91,.74,1);c:SetMouseEnabled(false)
    return c
end
local function ensureScanPanel()
    if A.customScanPanel then return end
    local p=WM:CreateTopLevelWindow("CZCombatHUDPortraitScan")
    p:SetDimensions(400,252);p:SetAnchor(CENTER,GuiRoot,CENTER,0,0)
    p:SetDrawTier(DT_HIGH);p:SetDrawLayer(DL_OVERLAY)
    p:SetMouseEnabled(false);p:SetHidden(true)
    A.customScanPanel=p
    local bg=rect(p,0,0,400,252,DL_OVERLAY,1,nil)
    bg:SetCenterColor(.025,.065,.075,.98);bg:SetEdgeColor(.70,.56,.32,1)
    scanLabel(p,6,3,388,25,A.tr("Loading personal portrait textures...","正在加载自定义头像贴图…"))
    A.customProbes={}
    for i=1,10 do
        local mode=string.format("custom%02d",i)
        local x=16+((i-1)%5)*76;local y=35+math.floor((i-1)/5)*87
        local tile=rect(p,x-1,y-1,66,66,DL_OVERLAY,2,nil)
        tile:SetCenterColor(.06,.095,.11,1);tile:SetEdgeColor(.37,.31,.20,1)
        local c=rect(p,x,y,64,64,DL_OVERLAY,3,"")
        c:SetAlpha(1);A.customProbes[mode]=c
        scanLabel(p,x,y+64,64,18,string.format("%02d",i))
    end
    A.customReferenceProbe=rect(p,8,211,34,34,DL_OVERLAY,3,"")
    A.customReferenceProbe:SetAlpha(1)
    A.customScanStatus=scanLabel(p,47,210,345,35,A.tr("Built-in reference / loading","内置头像校验 / 加载中"))
end
local function probeStatus(c)
    local loaded=c:IsTextureLoaded()==true
    local w,h=c:GetTextureFileDimensions()
    return (loaded and "loaded" or "not loaded")..", "..tostring(w).."x"..tostring(h)
end
function A.printCustomPortraitDebug()
    if not A.customScanDetails then d(A.tr("Refresh personal portraits first.","请先刷新自定义头像。"));return end
    d("CZ HUD reference: "..A.customScanDetails.reference)
    for i=1,10 do
        local mode=string.format("custom%02d",i)
        d(string.format("CZ HUD Portrait%02d: ",i)..(A.customScanDetails[mode] or "--"))
    end
end
function A.cancelCustomScan()
    EM:UnregisterForUpdate(N.."CustomPortraitScan")
    A.customScanRunning=false
    if A.customScanPanel then A.customScanPanel:SetHidden(true) end
    for _,c in pairs(A.customProbes or {})do c:SetHidden(true);c:SetTexture("") end
    if A.customReferenceProbe then A.customReferenceProbe:SetHidden(true);A.customReferenceProbe:SetTexture("") end
end
function A.scanCustomPortraits()
    if A.customScanRunning then return end
    ensureScanPanel()
    A.customScanRunning=true;A.customScanPanel:SetHidden(false)
    for mode,c in pairs(A.customProbes)do
        c:SetHidden(false);c:SetAlpha(1);c:SetTexture("");c:SetTexture(A.customPortraitPaths[mode])
    end
    local ref=A.customReferenceProbe
    ref:SetHidden(false);ref:SetTexture("");ref:SetTexture(referencePath)
    local started=GetFrameTimeMilliseconds()
    local function finishScan()
        local found,count,details={},0,{}
        for mode,c in pairs(A.customProbes)do
            if validCustomTexture(c) then found[mode]=true;count=count+1 end
            details[mode]=probeStatus(c)
        end
        details.reference=probeStatus(ref)
        A.customScanStatus:SetText(A.tr("Detected ","检测到 ")..count.." / 10   |   "..A.tr("Reference: ","内置校验：")..(validCustomTexture(ref) and "OK" or "..."))
        local now=GetFrameTimeMilliseconds()
        if now>=started and now-started<5000 and (count<10 or not validCustomTexture(ref) or now-started<500) then return end
        A.customScanDetails=details
        A.cancelCustomScan()
        A.customSlots=found
        A.customScanRevision=(A.customScanRevision or 0)+1
        announceCustomChoices()
        A.refresh()
        d(A.tr("CZ HUD: Personal portraits detected: ","CZ HUD：检测到自定义头像：")..tostring(count)..
            A.tr(" / 10. If newly added textures are missing, restart ESO."," / 10。如果新加入的图片未显示，请重启 ESO。"))
        if count==0 then
            d("CZ HUD reference: "..details.reference.." | Portrait01: "..(details.custom01 or "--"))
            d(A.tr("Use /czhud portraitdebug for individual slot status.","使用 /czhud portraitdebug 查看各槽位加载状态。"))
        end
    end
    EM:RegisterForUpdate(N.."CustomPortraitScan",100,finishScan)
end
local function place(c,p,x,y,w,h)
    c:ClearAnchors();c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);c:SetDimensions(math.max(.01,w),math.max(.01,h))
end
local function color(c,r,g,b,a)if c.czSolid then c:SetCenterColor(r,g,b,a or 1) else c:SetColor(r,g,b,a or 1) end end
local function grad(c,t,b)
    if c.czSolid then color(c,(t[1]+b[1])*.5,(t[2]+b[2])*.5,(t[3]+b[3])*.5,1)
    else c:SetColor(1,1,1,1);c:SetGradientColors(ORIENTATION_VERTICAL,t[1],t[2],t[3],1,b[1],b[2],b[3],1) end
end
local function polygon(p,x,y,w,h,points,col,layer,level)
    local c=WM:CreateControl(nil,p,CT_POLYGON)
    c:SetMouseEnabled(false);c:SetDrawTier(DT_PARENT);c:SetDrawLayer(layer or DL_CONTROLS);c:SetDrawLevel(level or 1)
    c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);c:SetDimensions(w,h)
    c:SetPointLayout(POLYGON_POINT_LAYOUT_CLOCKWISE)
    c:SetSmoothingEnabled(true)
    c:SetBorderColor(0,0,0,0);c:SetCenterColor(col[1],col[2],col[3],col[4] or 1)
    local area=0
    for j,q in ipairs(points) do local r=points[j%#points+1];area=area+q[1]*r[2]-r[1]*q[2] end
    if area<0 then for j=#points,1,-1 do c:AddPoint(points[j][1],points[j][2]) end
    else for _,q in ipairs(points)do c:AddPoint(q[1],q[2])end end
    return c
end
local function circle(p,cx,cy,r,col,layer,level)
    local pts={}
    for j=0,47 do local a=j*math.pi/24;pts[#pts+1]={.5+.5*math.cos(a),.5+.5*math.sin(a)}end
    return polygon(p,cx-r,cy-r,2*r,2*r,pts,col,layer,level)
end
-- The live ESO polygon renderer produced jagged corner spikes. Every
-- plate edge is now a pixel-rounded native backdrop, with only tiny inset
-- stepped corner details. No smoothed polygon is used on any outer plate.
local function textureReady(c)
    local visible=c:IsTextureLoaded()
    if c.czMaterialReady~=visible then
        c.czMaterialReady=visible;c:SetAlpha(visible and 1 or 0)
    end
end
local function beveledPanel(p,x,y,w,h,notch,field,frameArt)
    local group={}
    local function rail(xx,yy,ww,hh,c,lev)
        local q=rect(p,xx,yy,ww,hh,DL_BACKGROUND,lev);color(q,c[1],c[2],c[3],c[4]);group[#group+1]=q;return q
    end
    local function chamfer(inset,c,lev)
        local xx,yy,ww,hh=x+inset,y+inset,w-2*inset,h-2*inset
        local n=math.max(0,math.min(notch-inset,math.floor((hh-2)/2),math.floor((ww-2)/2)))
        if n==0 then rail(xx,yy,ww,hh,c,lev);return end
        for i=0,n-1 do
            local cut=n-i
            rail(xx+cut,yy+i,ww-2*cut,1,c,lev)
            rail(xx+cut,yy+hh-i-1,ww-2*cut,1,c,lev)
        end
        rail(xx,yy+n,ww,hh-2*n,c,lev)
    end
    chamfer(0,{.030,.045,.043,1},0)
    local statsFrame=frameArt=="StatsFrame.dds"
    chamfer(1,statsFrame and {.57,.49,.30,1} or {.45,.39,.245,1},1)
    chamfer(2,{.11,.15,.12,1},2)
    local f=field or {.029,.085,.087,1}
    chamfer(3,f,3)
    -- Native fallback: subdued vertical enamel gradient, no jagged facets.
    local inset=math.max(4,notch)
    local innerH=h-2*inset
    if innerH>0 then
        for j=1,8 do
            local v=1-(j-1)*.053
            rail(x+4,y+inset+(j-1)*innerH/8,w-8,innerH/8,{f[1]*v,f[2]*v,f[3]*v,1},4)
        end
        local mat=rect(p,x+4,y+inset,w-8,innerH,DL_BACKGROUND,5,ART..(field and "PanelGreen.dds" or "PanelTeal.dds"))
        mat.czMaterial=true;mat:SetAlpha(0);group[#group+1]=mat
    end
    rail(x+notch+1,y+1,w-2*notch-2,1,{.69,.60,.40,.94},6)
    rail(x+notch+1,y+h-2,w-2*notch-2,1,statsFrame and {.53,.45,.28,1} or {.34,.29,.19,1},6)
    rail(x+1,y+notch+1,1,h-2*notch-2,statsFrame and {.70,.59,.37,1} or {.53,.46,.30,1},6)
    rail(x+w-2,y+notch+1,1,h-2*notch-2,statsFrame and {.55,.47,.29,1} or {.35,.32,.20,1},6)
    -- Inside ornamental diagonal inlay, rendered as 1px stepped edge.
    for i=1,notch-2 do
        rail(x+notch-i,y+i+1,2,1,{.56,.48,.31,1},6)
        rail(x+w-notch+i-2,y+i+1,2,1,{.48,.40,.27,1},6)
    end
    if frameArt then
        group.frameArt=rect(p,x,y,w,h,DL_BACKGROUND,7,ART..frameArt)
        group.frameArt:SetAlpha(0)
    end
    return group
end
local function showPanel(group,show)
    local loaded=false
    if group.frameArt then
        group.frameArt:SetHidden(not show)
        if show then textureReady(group.frameArt);loaded=group.frameArt.czMaterialReady end
    end
    for _,c in ipairs(group)do
        c:SetHidden(not show or loaded)
        if show and not loaded and c.czMaterial then textureReady(c) end
    end
end
local function glyph(p,x,y,size,kind)
    local pieces={}
    local warm={.86,.68,.32,1};local cold={.34,.77,.83,1};local silver={.85,.77,.59,1};local violet={.68,.38,.92,1}
    local function shape(points,c)pieces[#pieces+1]=polygon(p,x,y,size,size,points,c,DL_CONTROLS,4)end
    if kind==1 then -- attack: sword and cross-guard
        shape({{.16,.78},{.65,.22},{.94,.05},{.83,.37},{.27,.89}},warm)
        shape({{.13,.49},{.52,.80},{.45,.90},{.06,.59}},silver)
        shape({{.10,.94},{.22,.76},{.32,.86},{.17,1}},warm)
    elseif kind==2 then
        shape({{.12,.89},{.57,.39},{.68,.47},{.25,.98}},violet)
        shape({{.62,.05},{.94,.26},{.78,.54},{.45,.33}},violet)
        shape({{.63,.15},{.82,.29},{.69,.42},{.54,.31}},{.82,.67,1,1})
    elseif kind==3 or kind==4 then
        local c=kind==3 and warm or cold
        shape({{.1,.16},{.5,.04},{.9,.16},{.83,.62},{.5,.96},{.17,.62}},c)
        shape({{.24,.26},{.5,.17},{.76,.26},{.71,.59},{.5,.79},{.29,.59}},{.12,.18,.20,1})
        shape({{.46,.2},{.54,.2},{.54,.79},{.46,.79}},c)
    elseif kind==5 then
        shape({{.66,.02},{.15,.56},{.46,.57},{.32,.98},{.88,.37},{.56,.37}},{.91,.75,.40,1})
    elseif kind==6 then
        -- angular radiating crest: independently authored critical-damage glyph
        for j=0,5 do local a=j*math.pi/3;local b=a+.16;local d=a-.16
            shape({{.5+.09*math.cos(d),.5+.09*math.sin(d)},{.5+.48*math.cos(a),.5+.48*math.sin(a)},{.5+.09*math.cos(b),.5+.09*math.sin(b)}},{.82,.29,.30,1})
        end
        shape({{.5,.35},{.65,.5},{.5,.65},{.35,.5}},silver)
    elseif kind==7 or kind==8 then -- physical / spell penetration: double arrow
        local c=kind==7 and warm or violet
        shape({{.08,.78},{.63,.18},{.63,.40},{.94,.04},{.81,.61},{.65,.49},{.22,.96}},c)
    elseif kind==9 then -- health recovery: plus
        shape({{.36,.08},{.64,.08},{.64,.36},{.92,.36},{.92,.64},{.64,.64},{.64,.92},{.36,.92},{.36,.64},{.08,.64},{.08,.36},{.36,.36}},{.42,.88,.44,1})
    elseif kind==10 then -- magicka recovery: tear
        shape({{.50,.02},{.78,.40},{.88,.62},{.79,.85},{.50,.98},{.21,.85},{.12,.62},{.22,.40}},cold)
        shape({{.34,.50},{.28,.65},{.38,.78},{.44,.69}},{.85,.96,1,1})
    elseif kind==11 then -- stamina recovery: spark
        shape({{.66,.02},{.15,.56},{.46,.57},{.32,.98},{.88,.37},{.56,.37}},{.79,.69,.32,1})
    elseif kind==12 then -- critical resistance: shield + jewel
        shape({{.10,.16},{.50,.04},{.90,.16},{.83,.62},{.50,.96},{.17,.62}},{.78,.61,.42,1})
        shape({{.50,.25},{.70,.49},{.50,.73},{.30,.49}},{.70,.31,.36,1})
    end
    return pieces
end
local function xpSegment(p,cx,cy,r0,r1,a,b,c)
    local r=r1
    local function pt(rad,t)return {.5+rad*math.cos(t)/(r*2),.5+rad*math.sin(t)/(r*2)}end
    return polygon(p,cx-r,cy-r,2*r,2*r,{pt(r0,a),pt(r1,a),pt(r1,b),pt(r0,b)},c,DL_CONTROLS,5)
end
local function label(p,x,y,w,h,font,align)
    local l=WM:CreateControl(nil,p,CT_LABEL)
    l:SetMouseEnabled(false);l:SetDrawTier(DT_PARENT);l:SetDrawLayer(DL_TEXT);l:SetDrawLevel(8)
    l:SetFont(font or "ZoFontGameSmall");l:SetHorizontalAlignment(align or TEXT_ALIGN_CENTER);l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);l:SetDimensions(w,h);l:SetColor(.92,.90,.80,1)
    return l
end
function A.cleanKeyLabel(text)
    if type(text)~="string" then return "" end
    text=text:gsub("%c",""):gsub("|",""):match("^%s*(.-)%s*$") or ""
    local chars={}
    for ch in text:gmatch("[^\128-\191][\128-\191]*") do
        chars[#chars+1]=ch;if #chars>=12 then break end
    end
    return table.concat(chars)
end
local function displayKey(c,native,index)
    local text=A.sv.showKeys and (native or "") or ""
    if A.sv.showKeys and index then
        local custom=A.cleanKeyLabel(A.sv["key"..index])
        if custom~="" then text=custom end
    end
    -- Fit the printed label into its own slot, never into the next icon.
    -- Retain the full custom value in SavedVariables.
    if c.czRequestedKey~=text then
        local chars={}
        for ch in text:gmatch("[^\128-\191][\128-\191]*") do
            local nextText=table.concat(chars)..ch
            if c:GetStringWidth(nextText)>c:GetWidth()-1 then break end
            chars[#chars+1]=ch
        end
        c.czRequestedKey=text;c.czFittedKey=table.concat(chars)
    end
    return c.czFittedKey or ""
end
local function keyed(c,v)
    if c.czText~=v then c:SetText(v);c.czText=v end
end
local function setIcon(c,tex)
    if type(tex)~="string" or tex=="" then c:SetHidden(true);return end
    if c.czTex~=tex then c:SetTexture(tex);c.czTex=tex end;c:SetHidden(false)
end
-- One texture control only, loaded on demand. The white native emblem
-- remains visible during initial load, on missing portrait assets, and
-- when the current player has a new/unknown class, race or gender.
local function paintPortrait(g)
    local c=g.customPortrait
    local loaded=g.portraitPath~=nil and c:IsTextureLoaded()
    local customMode=customSlotByPath[g.portraitPath]
    if customMode then
        loaded=validCustomTexture(c)
        -- Recover the saved slot on login without scanning empty slots.
        -- No menu entry is offered until its texture is validated.
        if loaded and not A.customSlots[customMode] and not A.customScanRunning then
            A.customSlots[customMode]=true
            announceCustomChoices()
        end
    end
    c:SetAlpha(loaded and 1 or 0)
    c:SetHidden(g.portraitPath==nil)
    g.class:SetHidden(loaded or not g.nativeClassAvailable)
end
local function updatePortrait(g,d)
    setIcon(g.class,d.classIcon)
    g.nativeClassAvailable=type(d.classIcon)=="string" and d.classIcon~=""
    local localMode=customSlotByPath[d.portraitTexture]
    local revision=A.customScanRevision or 0
    local retry=localMode and g.customScanRevision~=revision
    if g.portraitPath~=d.portraitTexture or retry then
        g.portraitPath=d.portraitTexture
        g.customScanRevision=revision
        g.customPortrait:SetAlpha(0)
        -- Public ESO control mask, original circular DDS. Ordinary square
        -- personal pictures are clipped without modifying or reading files.
        g.customPortrait:SetMaskMode(customSlotByPath[g.portraitPath] and CONTROL_MASK_MODE_BASIC or CONTROL_MASK_MODE_NONE)
        if g.portraitPath then
            g.customPortrait:SetHidden(false)
            if retry then g.customPortrait:SetTexture("") end
            g.customPortrait:SetTexture(g.portraitPath)
        end
    end
    paintPortrait(g)
end
local function box(p,x,y,size,skill,style)
    local c={x=x,y=y,size=size,root=p,skill=skill,style=style}
    c.frame=rect(p,x-1,y-1,size+2,size+2,DL_CONTROLS,1);color(c.frame,.47,.39,.235,1)
    c.bg=rect(p,x+1,y+1,size-2,size-2,DL_CONTROLS,2);color(c.bg,.009,.019,.023,1)
    c.icon=rect(p,x+2,y+2,size-4,size-4,DL_CONTROLS,3,"");c.icon:SetHidden(true)
    c.edge=rect(p,x+1,y+1,size-2,1,DL_CONTROLS,6);color(c.edge,.73,.62,.38,.8)
    c.edgeLeft=rect(p,x+1,y+2,1,size-3,DL_CONTROLS,6);color(c.edgeLeft,.40,.34,.21,.9)
    c.edgeBottom=rect(p,x+1,y+size-2,size-2,1,DL_CONTROLS,6);color(c.edgeBottom,.13,.14,.11,1)
    if skill then
        c.low=rect(p,x+2,y+2,size-4,size-4,DL_CONTROLS,7);c.low:SetHidden(true)
        c.cooldown=WM:CreateControl(nil,p,CT_COOLDOWN)
        c.cooldown:SetMouseEnabled(false);c.cooldown:SetDrawTier(DT_PARENT);c.cooldown:SetDrawLayer(DL_CONTROLS);c.cooldown:SetDrawLevel(5)
        c.cooldown:SetAnchor(TOPLEFT,p,TOPLEFT,x+2,y+2);c.cooldown:SetDimensions(size-4,size-4)
        c.cooldown:SetFillColor(.006,.012,.018,.79)
        c.cooldown:SetRadialCooldownClockwise(true);c.cooldown:SetHidden(true)
        c.key=label(p,x-2,y+size-5,size+2,10,"ZoFontGameSmall",TEXT_ALIGN_LEFT);c.key:SetMaxLineCount(1)
        if style=="ability" then
            local dw=size*.42;local dx=x+(size-dw)/2;local dy=y+(size-dw)/2
            c.dropFallback=polygon(p,dx,dy,dw,dw,{{.5,.01},{.77,.36},{.93,.62},{.86,.83},{.67,.97},{.33,.97},{.14,.83},{.07,.62},{.23,.36}},{.90,.97,.98,1},DL_CONTROLS,8)
            c.drop=rect(p,dx,dy,dw,dw,DL_CONTROLS,9,ART.."ResourceDrop.dds");c.drop:SetAlpha(0)
            c.dropFallback:SetHidden(true);c.drop:SetHidden(true)
            c.timer=label(p,x+2,y+1,size-4,15,"ZoFontWinT2",TEXT_ALIGN_RIGHT)
            c.extra=label(p,x+2,y+size-14,size-4,13,"ZoFontGameSmall",TEXT_ALIGN_RIGHT)
            c.pips={};c.pipArt={}
            for j=1,4 do
                local px=x+10.5+(j-1)*8;local py=y+size+9
                local dot=circle(p,px,py,3.1,{.73,.59,.31,1},DL_CONTROLS,6)
                local art=rect(p,px-4.1,py-4.1,8.2,8.2,DL_CONTROLS,7,ART.."RankOrbOff.dds")
                art:SetAlpha(0);art:SetHidden(true)
                dot:SetHidden(true);c.pips[j]=dot;c.pipArt[j]=art
            end
        else
            c.timer=label(p,x,y,size,size,"ZoFontWinT2")
            c.extra=label(p,x+1,y+1,size-3,14,"ZoFontGameSmall",TEXT_ALIGN_RIGHT)
        end
        c.key:SetColor(.92,.90,.84,1);c.timer:SetColor(1,1,1,1);c.extra:SetColor(.85,.93,1,1)
    end
    return c
end
local function bar(p,x,y,w,h,t,b,material,lossColor,gainColor)
    local q={x=x,y=y,w=w,h=h,root=p,lossColor=lossColor,gainColor=gainColor}
    q.frame=rect(p,x-1,y-1,w+2,h+2,DL_CONTROLS,1);color(q.frame,.29,.30,.19,1)
    q.bg=rect(p,x,y,w,h,DL_CONTROLS,2);color(q.bg,.008,.023,.021,1)
    q.fill=rect(p,x,y,w,h,DL_CONTROLS,3);color(q.fill,b[1],b[2],b[3],1)
    q.shades={}
    for j=1,8 do
        local f=(j-.5)/8
        -- Broad central highlight and darker bottom, resembling polished glass.
        local m=.16+.78*math.exp(-((f-.32)/.37)^2)
        local qy=y+(j-1)*h/8
        local c=rect(p,x,qy,w,h/8+.05,DL_CONTROLS,4)
        color(c,b[1]+(t[1]-b[1])*m,b[2]+(t[2]-b[2])*m,b[3]+(t[3]-b[3])*m,1)
        q.shades[j]=c
    end
    q.skin=rect(p,x,y,w,h,DL_CONTROLS,5,ART..material);q.skin:SetAlpha(0)
    q.flow=rect(p,x,y,w,h,DL_CONTROLS,6,ART.."ResourceFlow.dds");q.flow:SetAlpha(0)
    q.flow:SetColor(gainColor[1],gainColor[2],gainColor[3],1)
    q.flowFallback={}
    for i=1,7 do local c=rect(p,x,y,1,h,DL_CONTROLS,6);c:SetHidden(true);q.flowFallback[i]=c end
    q.gloss=rect(p,x,y,w,1,DL_CONTROLS,6);color(q.gloss,1,1,1,.12)
    q.glint=rect(p,x+w-1,y,1,h,DL_CONTROLS,6);color(q.glint,1,1,1,.36)
    q.loss=rect(p,x,y,1,h,DL_CONTROLS,6);q.loss:SetHidden(true)
    q.gain=rect(p,x,y,1,h,DL_CONTROLS,6);q.gain:SetHidden(true)
    q.value=label(p,x+17,y,w-52,h,h>=14 and "ZoFontWinT2" or "ZoFontGameSmall")
    q.value:SetColor(1,.98,.90,1)
    q.recovery=label(p,x+w-70,y,68,h,"ZoFontGameSmall",TEXT_ALIGN_RIGHT);q.recovery:SetColor(.98,.95,.84,1)
    -- Bronzed terminal covers sit OUTSIDE the real resource fill, including
    -- full and zero values; no cap hides shield, Trauma or resource pixels.
    q.caps={};q.capFallback={}
    for i,xx in ipairs({x-6,x+w})do
        local back=rect(p,xx,y-1,6,h+2,DL_CONTROLS,7);color(back,.18,.17,.11,1)
        local face=rect(p,xx+1,y,4,h,DL_CONTROLS,8);color(face,.14,.24,.20,1)
        local hi=rect(p,xx+1,y,4,1,DL_CONTROLS,9);color(hi,.69,.59,.34,1)
        local side=i==1 and "Left" or "Right"
        local art=rect(p,xx,y-1,6,h+2,DL_CONTROLS,10,ART.."BarCap"..side..".dds");art:SetAlpha(0)
        q.caps[i]=art;q.capFallback[i]={back,face,hi}
    end
    return q
end
local function showRect(c,p,x,y,w,h)
    if w<=0 or h<=0 then c:SetHidden(true) else
        c:SetHidden(false)
        if c.czX~=x or c.czY~=y or c.czW~=w or c.czH~=h then
            place(c,p,x,y,w,h);c.czX,c.czY,c.czW,c.czH=x,y,w,h
        end
    end
end
-- All actual fills and numbers remain exact. Animations are transient
-- overlays only, using elapsed time (not frame counting) and are clamped
-- to the actual bar. No predicted health or healing is rendered.
-- Scroll a seamless two-copy directional alpha material over actual fill.
-- The phase uses absolute game time, so wrapping never jumps or flashes.
local function paintFlow(q,now)
    local r=q.flowRatio or 0
    if not A.sv.animateResources or r<=0 then
        q.flow:SetHidden(true);for _,c in ipairs(q.flowFallback)do c:SetHidden(true)end;return
    end
    showRect(q.flow,q.root,q.x,q.y,q.w*r,q.h)
    local phase=(now/5400+q.y*.013)%1
    local start=(1-phase)*.5
    q.flow:SetTextureCoords(start,start+.5*r,0,1)
    textureReady(q.flow)
    if q.flow.czMaterialReady then
        for _,c in ipairs(q.flowFallback)do c:SetHidden(true)end
    else
        -- A subtle, clipped soft light sweep when original DDS cannot load.
        local center=(phase*1.24-.12)*q.w
        for i,c in ipairs(q.flowFallback)do
            local dx=(i-4)*q.w*.015
            local lo=math.max(0,center+dx-q.w*.0075)
            local hi=math.min(q.w*r,center+dx+q.w*.0075)
            showRect(c,q.root,q.x+lo,q.y,hi-lo,q.h)
            local g=q.gainColor;color(c,g[1],g[2],g[3],.13*math.exp(-((i-4)/2.0)^2))
        end
    end
end
local function renderTransition(q,now)
    local a=q.animation
    if not a or not A.sv.animateResources then
        q.loss:SetHidden(true);q.gain:SetHidden(true);return
    end
    local r=a.r
    local t=a.lossStart and (now-a.lossStart)/420 or 1
    if t<1 and a.lossFrom>r then
        local extent=(a.lossFrom-r)*(1-t*t)
        showRect(q.loss,q.root,q.x+q.w*r,q.y,q.w*extent,q.h)
        local c=q.lossColor;color(q.loss,c[1],c[2],c[3],.70*(1-t))
    else q.loss:SetHidden(true);a.lossStart=nil;a.lossFrom=nil end
    local u=a.gainStart and (now-a.gainStart)/300 or 1
    if u<1 and r>a.gainFrom then
        local from=a.gainFrom+(r-a.gainFrom)*u
        showRect(q.gain,q.root,q.x+q.w*from,q.y,q.w*(r-from),q.h)
        local c=q.gainColor;color(q.gain,c[1],c[2],c[3],.49*(1-u))
    else q.gain:SetHidden(true);a.gainStart=nil end
end
local function transition(q,r,current,den,now)
    current=finite(current) and current or 0;den=finite(den) and den or 0
    local a=q.animation
    if not A.sv.animateResources or not a or a.den~=den or now<a.time or now-a.time>1000 then
        q.animation={r=r,current=current,den=den,time=now}
        q.loss:SetHidden(true);q.gain:SetHidden(true)
        return
    end
    if current<a.current then
        a.lossStart=now;a.lossFrom=math.max(a.r,a.lossFrom or 0);a.gainStart=nil
    elseif current>a.current then
        a.gainStart=now;a.gainFrom=a.r;a.lossStart=nil;a.lossFrom=nil
    end
    a.r=r;a.current=current;a.den=den;a.time=now
    renderTransition(q,now)
end
local function fillBar(q,r,current,den)
    local w=q.w*r
    for i,c in ipairs(q.caps)do
        textureReady(c)
        for _,f in ipairs(q.capFallback[i])do f:SetHidden(c.czMaterialReady)end
    end
    showRect(q.fill,q.root,q.x,q.y,w,q.h)
    for i,c in ipairs(q.shades)do showRect(c,q.root,q.x,q.y+(i-1)*q.h/8,w,q.h/8+.05)end
    showRect(q.skin,q.root,q.x,q.y,w,q.h)
    if r>0 then
        if q.skin.czR~=r then q.skin:SetTextureCoords(0,r,0,1);q.skin.czR=r end
        textureReady(q.skin)
    end
    showRect(q.gloss,q.root,q.x,q.y,w,1)
    showRect(q.glint,q.root,q.x+math.max(0,w-1),q.y,math.min(w,1),q.h)
    q.flowRatio=r
    local now=GetFrameTimeMilliseconds()
    paintFlow(q,now);transition(q,r,current,den,now)
end
local function regenLabel(q,v)
    keyed(q.recovery,A.sv.showRecovery and finite(v) and ("+"..string.format("%.1f",math.max(v,0)/2)) or "")
end
local function addUltimateVisuals(p,u)
    u.ultimate=true
    -- Read-only liquid mask, made from narrow native texture slices.
    -- Native ability texture plus two narrow cyan surface accents, no
    -- imported artwork or dependency. Draw all beneath actual cooldowns.
    u.liquid={}
    local inner=u.size-4;local columns=24
    for i=1,columns do
        local x=u.x+2+(i-1)*inner/columns
        local fill=rect(p,x,u.y+2,inner/columns,inner,DL_CONTROLS,4,"")
        local glow=rect(p,x,u.y+2,inner/columns,1,DL_CONTROLS,4)
        local shoulder=rect(p,x,u.y+2,inner/columns,1,DL_CONTROLS,4)
        local crest=rect(p,x,u.y+2,inner/columns,1,DL_CONTROLS,4)
        for _,q in ipairs({fill,glow,shoulder,crest})do
            q:SetPixelRoundingEnabled(false);q:SetHidden(true)
        end
        u.liquid[i]={fill=fill,glow=glow,shoulder=shoulder,crest=crest,x=x,w=inner/columns,
            left=(i-1)/columns,right=i/columns}
    end
    u.readyArt=rect(p,u.x-4.5,u.y-4.5,u.size+9,u.size+9,DL_CONTROLS,10,ART.."UltimateReady.dds")
    u.readyArt:SetAlpha(0);u.readyArt:SetHidden(true)
    u.readyRails={}
    for _,r in ipairs({{u.x-1,u.y-1,u.size+2,2},{u.x+u.size-1,u.y-1,2,u.size+2},{u.x-1,u.y+u.size-1,u.size+2,2},{u.x-1,u.y-1,2,u.size+2}})do
        local l=rect(p,r[1],r[2],r[3],r[4],DL_CONTROLS,10);color(l,.95,.70,.28,.9);l:SetHidden(true);u.readyRails[#u.readyRails+1]=l
    end
    u.readySpark=rect(p,u.x,u.y,3,3,DL_CONTROLS,11);color(u.readySpark,1,.96,.75,1);u.readySpark:SetHidden(true)
end
function A.make(p)
    local g={root=p,skills={},gear={},weapons={},stats={}}
    p:SetDimensions(A.W,A.H);p:SetMouseEnabled(false)
    -- Three stepped, separate beveled plates; no rectangular enclosing slab.
    local statX,statY,statW,statH=4,29,171,111
    g.statPanel=beveledPanel(p,statX,statY,statW,statH,4,{.034,.087,.059,1},"StatsFrame.dds")
    -- The left shoulder extends beneath the medallion; the artwork follows
    -- an oblique bronze collar into the main top rail, not an isolated
    -- squared-off box. Right edge remains exactly x=751.
    g.centerPanel=beveledPanel(p,238,12,513,128,14,nil,"CenterFrame.dds")
    local itemX,itemY,itemW,itemH=752,12,127,128
    local weaponX,weaponY,weaponW,weaponH=879,30,46,108
    g.itemPanel=beveledPanel(p,itemX,itemY,itemW,itemH,8,nil,"GearFrame.dds")
    g.weaponPanel=beveledPanel(p,weaponX,weaponY,weaponW,weaponH,6,nil,"WeaponFrame.dds")
    -- Distinct dark seam with tiny inlaid upper transition, no flat merger.
    g.join=rect(p,749,22,2,109,DL_BACKGROUND,7);color(g.join,.045,.072,.065,1)
    g.joinGold=rect(p,751,19,1,113,DL_BACKGROUND,7);color(g.joinGold,.50,.43,.27,1)
    g.joinArt=rect(p,737,12,32,128,DL_BACKGROUND,8,ART.."PanelJoint.dds")
    g.joinArt:SetAlpha(0)
    -- Three rows evenly distributed within the inner plate: equal top,
    -- inter-row and bottom spacing, without changing the safe columns.
    local rowH,inset=23,4
    local rowGap=(statH-2*inset-3*rowH)/4
    for i=1,6 do
        local col=(i-1)%2;local row=math.floor((i-1)/2)
        -- Reserve a dedicated clear column before the curved page controls.
        -- The stat label boxes end before even the furthest left tab edge.
        local x=statX+9+col*69
        local y=statY+inset+rowGap+row*(rowH+rowGap)
        local q={glyph=glyph(p,x,y+4.5,14,i),glyph2=glyph(p,x,y+4.5,14,i+6),value=label(p,x+19,y,col==0 and 46 or 50,rowH,"ZoFontWinT2",TEXT_ALIGN_LEFT)}
        q.value:SetMaxLineCount(1);q.value:SetColor(.96,.92,.72,1);g.stats[i]=q
    end
    -- The native class emblem is set on an original layered medallion.
    -- Real player face render targets are not exposed to ordinary add-ons.
    local cx,cy=217,73
    g.portraitOuter=circle(p,cx,cy,58,{.041,.055,.050,1},DL_CONTROLS,1)
    g.portraitGold=circle(p,cx,cy,56,{.53,.46,.29,1},DL_CONTROLS,2)
    g.portraitInner=circle(p,cx,cy,53,{.205,.20,.13,1},DL_CONTROLS,3)
    g.portraitField=circle(p,cx,cy,51,{.022,.063,.078,1},DL_CONTROLS,4)
    g.portraitHalo=circle(p,cx,cy,46,{.047,.069,.112,1},DL_CONTROLS,4)
    g.portraitArt=rect(p,cx-58,cy-58,116,116,DL_CONTROLS,4,ART.."Medallion.dds");g.portraitArt:SetAlpha(0)
    g.class=rect(p,cx-35,cy-35,70,70,DL_CONTROLS,5,"")
    -- Original artwork is alpha-masked at the inner rim, not over its
    -- gold band, XP arc, level badge or stat-page tabs.
    g.customPortrait=rect(p,cx-47,cy-47,94,94,DL_CONTROLS,5,"")
    g.customPortrait:SetAlpha(0);g.customPortrait:SetHidden(true)
    g.customPortrait:SetMaskTexture(ART.."PortraitMask.dds")
    g.customPortrait:SetMaskMode(CONTROL_MASK_MODE_NONE)
    g.customPortrait:SetHandler("OnTextureLoaded",function()paintPortrait(g)end)
    -- Native decorative round ring, runtime reference only.
    g.roundRim=rect(p,cx-54,cy-54,108,108,DL_CONTROLS,6,"EsoUI/Art/ActionBar/passiveAbilityFrame_round_up.dds")
    g.roundRim:SetColor(.72,.65,.43,.3)
    g.xpSegments={};g.xpTracks={};g.xpHighlights={};g.xpRims={};g.xpCaps={};g.portraitNotches={}
    -- A raised, luminous purple XP ring running clockwise from the lower
    -- right to the upper right (64 tiny native segments, double bevel).
    for i=1,64 do
        local a=(64.3-(i-1)*127.6/64)*math.pi/180
        local b=(64.3-i*127.6/64-.15)*math.pi/180
        local rim=xpSegment(p,cx,cy,54,63,a,b,{.53,.43,.26,1});rim:SetDrawLevel(6);g.xpRims[i]=rim
        g.xpTracks[i]=xpSegment(p,cx,cy,55,60.7,a,b,{.18,.08,.27,1})
        g.xpTracks[i]:SetDrawLevel(7)
        local seg=xpSegment(p,cx,cy,55,60.7,a,b,{.59,.21,.85,1})
        seg:SetDrawLevel(8);seg:SetHidden(true);g.xpSegments[i]=seg
        local hi=xpSegment(p,cx,cy,58.8,60.0,a,b,{.85,.49,.99,1})
        hi:SetDrawLevel(9);hi:SetHidden(true);g.xpHighlights[i]=hi
    end
    -- Close both channel ends with low-profile bevels. These native
    -- fallbacks occupy the same angular range as the high-resolution art.
    for _,range in ipairs({{-67,-63.3},{64.3,67}})do
        local a,b=math.rad(range[1]),math.rad(range[2])
        local c=xpSegment(p,cx,cy,53.8,63.3,a,b,{.47,.38,.23,1});c:SetDrawLevel(9);g.xpCaps[#g.xpCaps+1]=c
        c=xpSegment(p,cx,cy,55.2,62.4,a,b,{.70,.58,.35,1});c:SetDrawLevel(10);g.xpCaps[#g.xpCaps+1]=c
    end
    -- Smooth circular crown without protruding clasp. Texture art only
    -- has subtle inset radial seams, and fallback is an unbroken rim.
    g.xpArt=rect(p,cx-64,cy-64,128,128,DL_CONTROLS,9,ART.."ExperienceArc.dds");g.xpArt:SetAlpha(0)
    g.badgeOuter=circle(p,254,117,17,{.18,.13,.075,1},DL_CONTROLS,9)
    g.badgeRim=circle(p,254,117,15.5,{.63,.50,.29,1},DL_CONTROLS,10)
    g.badgeInner=circle(p,254,117,13,{.035,.026,.055,1},DL_CONTROLS,11)
    g.badgeArt=rect(p,237,100,34,34,DL_CONTROLS,11,ART.."LevelMedallion.dds");g.badgeArt:SetAlpha(0)
    g.level=label(p,237,100,34,34,"ZoFontWinT2");g.level:SetColor(.96,.91,.74,1)
    g.level:SetDrawLevel(15)
    -- Lower-left fan tabs switch displayed stats only. The actual weapon
    -- swap remains exclusively on ESO's existing key binding.
    g.pageTabs={}
    for j=1,2 do
        local x,y,w,h,amin,amax,lx,ly
        if j==1 then x,y,w,h,amin,amax,lx,ly=154,73,31,38,145,179,166,89
        else x,y,w,h,amin,amax,lx,ly=165,98,39,36,110,145,185,115 end
        local function sector(r0,r1,a0,a1)
            local points={}
            local function add(r,a)
                local t=math.rad(a)
                points[#points+1]={clamp((cx+r*math.cos(t)-x)/w,0,1),clamp((cy+r*math.sin(t)-y)/h,0,1)}
            end
            for i=0,12 do add(r1,a0+(a1-a0)*i/12) end
            for i=12,0,-1 do add(r0,a0+(a1-a0)*i/12) end
            return points
        end
        local edge=polygon(p,x,y,w,h,sector(45,62,amin,amax),{.51,.43,.26,1},DL_CONTROLS,10)
        local fill=polygon(p,x,y,w,h,sector(47,60,amin+2,amax-2),{.08,.14,.15,1},DL_CONTROLS,11)
        local art=rect(p,x,y,w,h,DL_CONTROLS,12,ART.."Page"..j.."Off.dds");art:SetAlpha(0)
        local q=label(p,lx-10,ly-10,20,20,"ZoFontGameSmall")
        q:SetDrawLevel(15);keyed(q,tostring(j))
        g.pageTabs[j]={edge=edge,fill=fill,art=art,label=q,x=lx-12,y=ly-11}
    end
    -- Keep utility information discreet above the skill row.
    g.mode=label(p,286,13,245,15,"ZoFontGameSmall",TEXT_ALIGN_LEFT);g.mode:SetHidden(true)
    g.ult=label(p,584,13,53,13,"ZoFontGameSmall",TEXT_ALIGN_RIGHT);g.ult:SetColor(.92,.80,.48,1)
    g.gcd=box(p,290,30,38,true)
    g.gcdGlyph={}
    local function dial(cx,cy,r,c,level)
        g.gcdGlyph[#g.gcdGlyph+1]=circle(p,cx,cy,r,c,DL_CONTROLS,level or 4)
    end
    local function clockRect(x,y,w,h,c)
        local q=rect(p,x,y,w,h,DL_CONTROLS,4);color(q,c[1],c[2],c[3],1);g.gcdGlyph[#g.gcdGlyph+1]=q
    end
    -- Original GCD stopwatch dial with gold trim and teal face, no hero icon.
    dial(309,49,13,{.12,.17,.16,1});dial(309,49,11.5,{.66,.60,.38,1})
    dial(309,49,9.5,{.06,.19,.21,1})
    clockRect(308,35,3,3,{.81,.73,.48})
    clockRect(308.5,41,1.5,8,{.90,.88,.65})
    clockRect(309,48,6,1.5,{.90,.88,.65})
    clockRect(308.5,57,1.5,1.5,{.57,.76,.72})
    clockRect(300,48,1.5,1.5,{.57,.76,.72})
    clockRect(317,48,1.5,1.5,{.57,.76,.72})
    for i=1,5 do g.skills[i]=box(p,332+(i-1)*52,25,45,true,"ability") end
    g.skills[6]=box(p,592,25,45,true,"ability")
    addUltimateVisuals(p,g.skills[6])
    g.quick=box(p,648,28,39,true)
    g.companion=box(p,697,28,39,true)
    addUltimateVisuals(p,g.companion)
    g.ultimateMeter=rect(p,592,83,45,1,DL_CONTROLS,6);color(g.ultimateMeter,.79,.62,.20,1)
    g.companionMeter=rect(p,697,82,40,1,DL_CONTROLS,6);color(g.companionMeter,.64,.56,.89,1)
    g.hp=bar(p,286,89,452,14,{.22,.74,.26},{.018,.22,.075},"HealthGlass.dds",{.84,.40,.12},{.57,1,.55})
    g.mp=bar(p,286,106,452,12,{.16,.57,.90},{.02,.15,.39},"MagickaGlass.dds",{.37,.64,.88},{.62,.87,1})
    g.sp=bar(p,286,121,452,12,{.80,.65,.22},{.32,.19,.035},"StaminaGlass.dds",{.78,.53,.16},{1,.87,.55})
    g.hp.shield=rect(p,286,89,1,14,DL_CONTROLS,7);grad(g.hp.shield,{.97,.98,.99},{.72,.76,.80})
    g.hp.trauma=rect(p,286,89,1,14,DL_CONTROLS,7);grad(g.hp.trauma,{.53,.53,.53},{.30,.31,.31})
    g.hp.shield:SetHidden(true);g.hp.trauma:SetHidden(true)
    g.hp.border={}
    for i=1,4 do local c=rect(p,286,89,1,1,DL_CONTROLS,8);color(c,.87,.23,.20,.95);c:SetHidden(true);c:SetPixelRoundingEnabled(true);g.hp.border[i]=c end
    -- Inset the gold plate symmetrically in the gear panel. Its top and
    -- bottom remain seven units away from the gear bezels and outer base.
    local goldW,goldH=117,25
    local goldX=itemX+(itemW-goldW)/2
    local goldY=itemY+itemH-goldH-7
    g.goldPlate=beveledPanel(p,goldX,goldY,goldW,goldH,5,nil,"GoldFrame.dds")
    g.goldCoin=circle(p,goldX+15,goldY+12,7,{.72,.53,.22,1},DL_CONTROLS,6)
    g.goldCoinInner=circle(p,goldX+15,goldY+12,4,{.93,.76,.34,1},DL_CONTROLS,7)
    g.goldTexture=GetCurrencyKeyboardIcon(CURT_MONEY) or ""
    g.goldIcon=rect(p,goldX+4,goldY+1,22,22,DL_CONTROLS,8,g.goldTexture)
    g.gold=label(p,goldX+25,goldY+1,goldW-26,23,"ZoFontWinH3SoftShadowThin");g.gold:SetColor(.98,.89,.50,1)
    -- Right edge compact weapon return/trinket positions.
    g.itemDivider=rect(p,878,36,1,96,DL_BACKGROUND,7);color(g.itemDivider,.38,.33,.20,.75)
    for i=1,6 do g.gear[i]=box(p,762+((i-1)%3)*37,27+math.floor((i-1)/3)*39,34,true) end
    -- Include the one-unit exterior bezel on every side when calculating
    -- three equal vertical gaps (top, between the two slots, bottom).
    local weaponSize=31
    local bezelSize=weaponSize+2
    local gap=(weaponH-2*bezelSize)/3
    local slotX=weaponX+(weaponW-weaponSize)/2
    g.weapons[1]=box(p,slotX,weaponY+gap+1,weaponSize,false)
    g.weapons[2]=box(p,slotX,weaponY+2*gap+bezelSize+1,weaponSize,false)
    local function bezel(c)
        c.bezel=rect(p,c.x-1,c.y-1,c.size+2,c.size+2,DL_CONTROLS,6,ART.."SlotBezel.dds")
        c.bezel:SetAlpha(0);c.bezel.czTex=ART.."SlotBezel.dds"
    end
    bezel(g.gcd);bezel(g.quick);bezel(g.companion)
    for _,c in ipairs(g.skills)do bezel(c)end
    for _,c in ipairs(g.gear)do bezel(c)end
    for _,c in ipairs(g.weapons)do bezel(c)end
    g.buffs={}
    for i=1,36 do
        local col,row=(i-1)%12,math.floor((i-1)/12)
        local x,y=266+col*32,-19-row*33
        local b=box(p,x,y,29,true)
        b.key:SetHidden(true);b.timer:SetFont("ZoFontGameSmall")
        g.buffs[i]=b
    end
    g.buffOverflow=label(p,651,-19,60,29,"ZoFontGameSmall",TEXT_ALIGN_LEFT)
    if p==A.root then
        local function hit(x,y,w,h,action)
            local c=WM:CreateControl(nil,p,CT_CONTROL)
            c:SetDrawTier(DT_PARENT);c:SetDrawLayer(DL_TEXT);c:SetDrawLevel(20)
            c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);c:SetDimensions(w,h);c:SetMouseEnabled(false)
            c:SetHandler("OnMouseUp",function(control,button,upInside)
                if button==MOUSE_BUTTON_INDEX_LEFT and upInside and not control:IsControlHidden()
                    and not p:IsControlHidden() and SCENE_MANAGER:IsShowing("hudui") and A.active
                    and A.sv.enabled and A.sv.theme~="native" and not IsUnitDeadOrReincarnating("player")
                    and not IsInGamepadPreferredMode() then action() end
            end)
            return c
        end
        for j,t in ipairs(g.pageTabs)do
            local page=j
            t.hit=hit(t.x,t.y,24,22,function()if A.sv.showStats then A.sv.statPage=page;A.tick() end end)
        end
        g.goldHit=hit(goldX,goldY,goldW,goldH,function()
            if A.sv.showGear then MAIN_MENU_KEYBOARD:ToggleCategory(MENU_CATEGORY_INVENTORY) end
        end)
    end
    return g
end
local function resource(q,current,max,show,regen)
    local r=ratio(current,max);fillBar(q,r,current,max);regenLabel(q,regen)
    keyed(q.value,show and comma(current).." / "..comma(max) or "")
end
local function health(q,current,max,shield,trauma,regen)
    current=finite(current) and finite(max) and max>0 and clamp(current,0,max) or 0
    max=finite(max) and math.max(0,max) or 0
    shield=A.sv.showShield and finite(shield) and math.max(0,shield) or 0
    trauma=A.sv.showTrauma and finite(trauma) and math.max(0,trauma) or 0
    local den=math.max(max,current+shield);local hr,sr=ratio(current,den),ratio(shield,den)
    local tw=q.w*math.min(hr,ratio(trauma,den));local tx=q.x+q.w*hr-tw
    fillBar(q,hr,current,den);regenLabel(q,regen)
    showRect(q.shield,q.root,q.x+q.w*hr,q.y,q.w*sr,q.h)
    showRect(q.trauma,q.root,tx,q.y,tw,q.h)
    local ps=GetUIGlobalScale()*q.root:GetScale()
    if not finite(ps) or ps<=0 then ps=1 end
    local x0,y0=math.ceil(tx*ps-1e-7),math.ceil(q.y*ps-1e-7)
    local x1,y1=math.floor((tx+tw)*ps+1e-7),math.floor((q.y+q.h)*ps+1e-7)
    local bw,bh=x1-x0,y1-y0;local parts={}
    if A.sv.showTraumaBorder and bw>=1 and bh>=1 then
        parts[1]={x0/ps,y0/ps,bw/ps,1/ps}
        if bh>=2 then parts[2]={x0/ps,(y1-1)/ps,bw/ps,1/ps}end
        if bh>2 then parts[3]={x0/ps,(y0+1)/ps,1/ps,(bh-2)/ps};if bw>=2 then parts[4]={(x1-1)/ps,(y0+1)/ps,1/ps,(bh-2)/ps}end end
    end
    for i,c in ipairs(q.border) do local part=parts[i];c:SetHidden(not part);if part then place(c,q.root,part[1],part[2],part[3],part[4]) end end
    keyed(q.value,A.sv.showAmounts and comma(current).." / "..comma(max) or "")
end
-- The wave is sampled by the existing 16ms animation callback, not
-- the slower gameplay poll. Avoid redundant visibility/dimension calls
-- (the refraction bands normally keep a constant size).
local function liquidHide(c)
    if c.czLiquidShown then c:SetHidden(true);c.czLiquidShown=false end
end
local function liquidRect(c,p,x,y,w,h)
    if h<=0 or w<=0 then liquidHide(c);return end
    if not c.czLiquidShown then c:SetHidden(false);c.czLiquidShown=true end
    if c.czLiquidX~=x or c.czLiquidY~=y then
        c:ClearAnchors();c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y)
        c.czLiquidX,c.czLiquidY=x,y
    end
    if c.czLiquidW~=w or c.czLiquidH~=h then
        c:SetDimensions(math.max(.01,w),math.max(.01,h))
        c.czLiquidW,c.czLiquidH=w,h
    end
end
local function clearLiquid(c)
    if not c.liquid then return end
    if c.liquidState then
        for _,q in ipairs(c.liquid)do liquidHide(q.fill);liquidHide(q.glow);liquidHide(q.shoulder);liquidHide(q.crest)end
        c.liquidState=nil
    end
end
local function paintLiquid(c,now)
    local a=c.liquidState
    if not a then return end
    -- Rising gains ease over a short interval. Spending, bar changes,
    -- zero, and full charge always take effect immediately.
    if a.lastPaint==now then return end
    a.lastPaint=now
    local blend=clamp((now-a.start)/150,0,1)
    local r=a.from+(a.target-a.from)*(1-(1-blend)^3)
    a.display=r
    local h=c.size-4;local top=c.y+2
    -- Waves have zero mean across the icon and vanish at the endpoints;
    -- their motion is cosmetic and never changes reported charge.
    local amp=math.min(1.65/h,r*.55,(1-r)*.55)
    local phase=now/290
    for i,q in ipairs(c.liquid)do
        local t=(q.left+q.right)*.5*2*math.pi
        local wave=.78*math.sin(t-phase)+.22*math.sin(2*t+phase*.73)
        local v=clamp(1-r+amp*wave,0,1)
        local depth=h*(1-v)
        if depth>.001 then
            liquidRect(q.fill,c.root,q.x,top+h*v,q.w,depth)
            if q.lastV~=v then q.fill:SetTextureCoords(q.left,q.right,v,1);q.lastV=v end
            -- Seen from the side of a glass: a bright thin waterline,
            -- a tighter blue refraction just below it and a softer
            -- reflected halo beneath. No blue wash across the skill art.
            -- Geometry stays strictly inside the actual liquid.
            local surface=top+h*v
            local crestH=math.min(depth,1.25)
            local shoulderH=math.min(math.max(0,depth-crestH),.85)
            local glowH=math.min(math.max(0,depth-crestH-shoulderH),1.15)
            liquidRect(q.glow,c.root,q.x,surface+crestH+shoulderH,q.w,glowH)
            liquidRect(q.shoulder,c.root,q.x,surface+crestH,q.w,shoulderH)
            liquidRect(q.crest,c.root,q.x,surface,q.w,crestH)
            -- Brightness changes are imperceptibly small between bins;
            -- cache them while keeping the wave position fully continuous.
            local shimmer=math.floor((.5+.5*math.sin(t-phase+.7))*24+.5)/24
            if q.shimmer~=shimmer then
                q.shimmer=shimmer
                color(q.glow,.18,.53,.90,.13+.07*shimmer)
                color(q.shoulder,.12,.64,1,.36+.10*shimmer)
                color(q.crest,.49+.14*shimmer,.85+.12*shimmer,1,.78+.13*shimmer)
            end
        else liquidHide(q.fill);liquidHide(q.glow);liquidHide(q.shoulder);liquidHide(q.crest)end
    end
end
local function updateLiquid(c,s,now)
    if not c.liquid or not A.sv.showUltimateLiquid or not s.ultInsufficient
        or not finite(s.charge) or s.charge<=0 or s.charge>=1
        or type(s.icon)~="string" or s.icon=="" then
        clearLiquid(c);return
    end
    local a=c.liquidState
    if not a or a.identity~=s.chargeKey or a.icon~=s.icon or now<a.start or now-(a.lastPaint or now)>1000 then
        a={identity=s.chargeKey,icon=s.icon,target=s.charge,from=s.charge,display=s.charge,start=now}
        c.liquidState=a
        for _,q in ipairs(c.liquid)do
            setIcon(q.fill,s.icon);q.fill.czLiquidShown=true;q.fill:SetColor(1,1,1,1);q.lastV=nil
        end
        paintLiquid(c,now)
    elseif a.target~=s.charge then
        local current=a.display or a.target
        a.from=s.charge< a.target and s.charge or math.min(current,s.charge)
        a.target=s.charge;a.start=now;a.lastPaint=nil
        paintLiquid(c,now)
    end
end
local function paintUltimate(c,now)
    if not c.readyArt then return end
    local ready=c.czReady==true
    c.readyArt:SetHidden(not ready)
    if ready then textureReady(c.readyArt) end
    local loaded=ready and c.readyArt.czMaterialReady
    for _,v in ipairs(c.readyRails)do v:SetHidden(not ready or loaded)end
    c.readySpark:SetHidden(not ready or loaded)
    if not ready then c.readyFrame=nil;return end
    local frame=math.floor((now%1600)/1600*64)
    if loaded then
        if frame~=c.readyFrame then
            local col,row=frame%8,math.floor(frame/8)
            c.readyArt:SetTextureCoords((col*128+.5)/1024,((col+1)*128-.5)/1024,(row*128+.5)/1024,((row+1)*128-.5)/1024)
            c.readyFrame=frame
        end
    else
        c.readyFrame=nil
        local p=(now%1600)/400;local j=math.floor(p);local t=p-j
        local x,y=c.x-1.5,c.y-1.5;local d=c.size
        if j==0 then x=x+d*t elseif j==1 then x=x+d;y=y+d*t elseif j==2 then x=x+d*(1-t);y=y+d else y=y+d*(1-t)end
        place(c.readySpark,c.root,x,y,3,3)
    end
end
local function showBox(c,show)
    for _,k in ipairs({"frame","bg","edge","edgeLeft","edgeBottom"})do c[k]:SetHidden(not show)end
    if c.bezel then
        c.bezel:SetHidden(not show)
        if show then textureReady(c.bezel) end
        if show and c.bezel.czMaterialReady then
            c.edge:SetHidden(true);c.edgeLeft:SetHidden(true);c.edgeBottom:SetHidden(true)
        end
    end
    if not show then
        c.icon:SetHidden(true)
        if c.pips then for j,q in ipairs(c.pips)do q:SetHidden(true);c.pipArt[j]:SetHidden(true)end end
        if c.ultimate then c.czReady=false;paintUltimate(c,0);clearLiquid(c) end
        if c.skill then c.low:SetHidden(true);if c.drop then c.drop:SetHidden(true);c.dropFallback:SetHidden(true)end;c.cooldown:SetHidden(true);if c.cdEnd then c.cooldown:ResetCooldown();c.cdEnd=nil end
            c.key:SetHidden(true);c.timer:SetHidden(true);c.extra:SetHidden(true)end
    elseif c.skill then c.key:SetHidden(false);c.timer:SetHidden(false);c.extra:SetHidden(false) end
end
local function skillCooldown(c,s,now)
    local cd=finite(s.cooldown) and s.cooldown or 0
    local dur=finite(s.duration) and s.duration or 0
    if cd>0 and dur>0 then
        local endpoint=now+cd
        if not c.cdEnd or math.abs(endpoint-c.cdEnd)>100 or c.cdDuration~=dur or c.cdMode~=s.timerMode then
            c.cooldown:StartCooldown(math.floor(cd),math.floor(dur),CD_TYPE_RADIAL,CD_TIME_TYPE_TIME_UNTIL,false)
            c.cdEnd,c.cdDuration,c.cdMode=endpoint,dur,s.timerMode
            if s.timerMode=="effect" then c.cooldown:SetFillColor(.04,.12,.14,.62)
            else c.cooldown:SetFillColor(.006,.012,.018,.79) end
        end
        c.cooldown:SetHidden(false)
    else
        if c.cdEnd then c.cooldown:ResetCooldown();c.cdEnd=nil end
        c.cooldown:SetHidden(true)
    end
end
local function drawSlot(c,s,now,keyIndex)
    showBox(c,true);setIcon(c.icon,s.icon)
    local low=A.sv.showResourceTint and not s.ultInsufficient and s.low or nil
    c.icon:SetAlpha(s.ultInsufficient and .68 or ((s.usable or low) and 1 or .48))
    if c.ultimate then
        c.icon:SetDesaturation(s.ultInsufficient and 1 or 0)
        c.czReady=s.ready==true and not s.ultInsufficient and type(s.icon)=="string" and s.icon~=""
        updateLiquid(c,s,now)
        paintUltimate(c,now)
    end
    if low=="magicka" then color(c.low,.37,.72,.96,.74);c.low:SetHidden(false)
    elseif low=="stamina" then color(c.low,1,.88,.53,.74);c.low:SetHidden(false)
    else c.low:SetHidden(true)end
    if c.drop then
        c.drop:SetHidden(not low)
        if low then textureReady(c.drop);c.dropFallback:SetHidden(c.drop.czMaterialReady)
        else c.dropFallback:SetHidden(true) end
    end
    skillCooldown(c,s,now)
    -- Player ultimate's normal brass frame never desaturates; only its
    -- image does. The separate animation supplies the ready highlight.
    if c.ultimate then color(c.frame,.47,.39,.235,1)
    elseif s.ready then color(c.frame,.89,.74,.28,1)
    elseif s.toggle then color(c.frame,.32,.76,.82,1)
    else color(c.frame,.47,.39,.235,1) end
    keyed(c.key,displayKey(c.key,s.key,keyIndex))
    local cd=finite(s.cooldown) and s.cooldown or 0
    local secs=math.max(1,math.ceil(cd/1000))
    local formatted=secs>=60 and string.format("%d:%02d",math.floor(secs/60),secs%60) or tostring(secs)
    local timer=cd>0 and (s.gcd and string.format("%.1f",math.ceil(cd/100)/10) or formatted) or (s.effectText or "")
    keyed(c.timer,timer or "")
    keyed(c.extra,s.extra or "")
    if c.pips then
        for j,dot in ipairs(c.pips)do
            local show=A.sv.showSkillRanks and finite(s.rank) and s.rank>=1
            local on=show and j<=s.rank
            local art=c.pipArt[j];local file=ART.."RankOrb"..(on and "On" or "Off")..".dds"
            if art.czTex~=file then art:SetTexture(file);art.czTex=file;art.czMaterialReady=nil;art:SetAlpha(0) end
            if show then textureReady(art) end
            art:SetHidden(not show)
            dot:SetHidden(not show or art.czMaterialReady)
            if on then dot:SetCenterColor(.86,.72,.39,1)
            else dot:SetCenterColor(.17,.19,.15,1)end
        end
    end
end
local function equipment(c,entry,show,highlight,now)
    if c.skill then
        if show then
            entry=entry or {};drawSlot(c,{icon=entry.icon,usable=true,cooldown=entry.cooldown,duration=entry.duration},now)
        else showBox(c,false) end
    else
        showBox(c,show)
        if show then setIcon(c.icon,entry and entry.icon);c.icon:SetAlpha(1)
            if c.bezel then
                local file=ART..(highlight and "SlotBezelActive.dds" or "SlotBezel.dds")
                if c.bezel.czTex~=file then
                    c.bezel:SetTexture(file);c.bezel.czTex=file;c.bezel.czMaterialReady=nil;c.bezel:SetAlpha(0)
                    textureReady(c.bezel)
                end
            end
            if highlight then color(c.frame,.89,.74,.28,1) else color(c.frame,.47,.39,.235,1) end
        end
    end
end
function A.draw(g,d)
    local now=GetFrameTimeMilliseconds()
    updatePortrait(g,d);keyed(g.level,d.badge or "")
    local page=A.sv.statPage==2 and 2 or 1
    for j,w in ipairs(g.pageTabs)do
        local active=page==j
        local file=ART.."Page"..j..(active and "On" or "Off")..".dds"
        if w.art.czTex~=file then w.art:SetTexture(file);w.art.czTex=file;w.art.czMaterialReady=nil;w.art:SetAlpha(0) end
        textureReady(w.art)
        w.art:SetHidden(not A.sv.showStats)
        w.edge:SetHidden(not A.sv.showStats or w.art.czMaterialReady)
        w.fill:SetHidden(not A.sv.showStats or w.art.czMaterialReady)
        w.fill:SetCenterColor(active and .10 or .06,active and .31 or .12,active and .29 or .14,1)
        w.label:SetHidden(not A.sv.showStats)
        w.label:SetColor(active and .96 or .68,active and .94 or .70,active and .78 or .61,1)
        if w.hit then w.hit:SetHidden(not A.sv.showStats);w.hit:SetMouseEnabled(A.sv.showStats and SCENE_MANAGER:IsShowing("hudui")) end
    end
    textureReady(g.portraitArt);textureReady(g.badgeArt)
    local portraitLoaded=g.portraitArt.czMaterialReady
    if g.portraitLoaded~=portraitLoaded then
        g.portraitLoaded=portraitLoaded
        for _,c in ipairs({g.portraitOuter,g.portraitGold,g.portraitInner,g.portraitField,g.portraitHalo,g.roundRim})do c:SetHidden(portraitLoaded) end
        for _,c in ipairs(g.portraitNotches)do c:SetHidden(portraitLoaded)end
    end
    local badgeLoaded=g.badgeArt.czMaterialReady
    if g.badgeLoaded~=badgeLoaded then
        g.badgeLoaded=badgeLoaded
        for _,c in ipairs({g.badgeOuter,g.badgeRim,g.badgeInner})do c:SetHidden(badgeLoaded)end
    end
    -- The level/CP medallion covers the first quarter of the original
    -- bottom-to-top XP arc. Scale real XP over the visible sweep, rather
    -- than spending the first 25% of XP underneath the badge. Keep zero
    -- empty and 100% full; ensure a positive value reaches a visible tile.
    local progress=finite(d.progress) and clamp(d.progress,0,1) or 0
    local frame=progress>0 and math.max(17,math.floor(16+48*progress+.5)) or 0
    local f=math.floor(frame*63/64+.5);local sheet=math.floor(f/16)
    local file=ART.."ExperienceArc"..(sheet==0 and "" or tostring(sheet+1))..".dds"
    if g.xpArt.czTex~=file then
        g.xpArt:SetTexture(file);g.xpArt.czTex=file;g.xpArt.czMaterialReady=nil;g.xpArt:SetAlpha(0)
        g.arcLoaded=nil
    end
    textureReady(g.xpArt)
    local loaded=g.xpArt.czMaterialReady
    if g.arcFrame~=frame or g.arcLoaded~=loaded then
        if loaded then
            local j=f%16;local col,row=j%4,math.floor(j/4)
            g.xpArt:SetTextureCoords((col*512+.5)/2048,((col+1)*512-.5)/2048,(row*512+.5)/2048,((row+1)*512-.5)/2048)
        end
        for i,c in ipairs(g.xpSegments)do
            g.xpRims[i]:SetHidden(loaded);g.xpTracks[i]:SetHidden(loaded)
            c:SetHidden(loaded or i>frame);g.xpHighlights[i]:SetHidden(loaded or i>frame)
        end
        for _,c in ipairs(g.xpCaps)do c:SetHidden(loaded)end
        g.arcFrame=frame;g.arcLoaded=loaded
    end
    keyed(g.mode,d.mode or "")
    g.ult:SetHidden(not A.sv.showUltimatePoints)
    keyed(g.ult,A.sv.showUltimatePoints and (d.ultimate or "") or "")
    if A.sv.showGCD then drawSlot(g.gcd,d.gcd,now) else showBox(g.gcd,false)end
    for _,c in ipairs(g.gcdGlyph)do c:SetHidden(not A.sv.showGCD)end
    for i,s in ipairs(d.skills) do drawSlot(g.skills[i],s,now,i) end
    drawSlot(g.quick,d.quick,now,7)
    if A.sv.showCompanion then drawSlot(g.companion,d.companion,now,8) else showBox(g.companion,false)end
    showRect(g.ultimateMeter,g.root,592,83,A.sv.showUltimatePoints and 45*(d.ultRatio or 0) or 0,1)
    showRect(g.companionMeter,g.root,697,82,A.sv.showUltimatePoints and A.sv.showCompanion and 40*(d.companionRatio or 0) or 0,1)
    health(g.hp,d.hp[1],d.hp[2],d.shield,d.trauma,d.recovery and d.recovery[1])
    resource(g.mp,d.mp[1],d.mp[2],A.sv.showAmounts,d.recovery and d.recovery[2])
    resource(g.sp,d.sp[1],d.sp[2],A.sv.showAmounts,d.recovery and d.recovery[3])
    showPanel(g.statPanel,A.sv.showStats);showPanel(g.centerPanel,true)
    for i,q in ipairs(g.stats)do
        for _,c in ipairs(q.glyph)do c:SetHidden(not A.sv.showStats or page~=1)end
        for _,c in ipairs(q.glyph2)do c:SetHidden(not A.sv.showStats or page~=2)end
        q.value:SetHidden(not A.sv.showStats)
        local list=page==2 and d.stats2 or d.stats
        local v=list and list[i];local text=type(v)=="string" and v or comma(v)
        if q.czValue~=text then
            q.value:SetFont("ZoFontWinT2")
            if q.value:GetStringWidth(text)>q.value:GetWidth()-1 then q.value:SetFont("ZoFontGameSmall") end
            q.czValue=text
        end
        keyed(q.value,text)
    end
    showPanel(g.itemPanel,A.sv.showGear);showPanel(g.weaponPanel,A.sv.showGear);showPanel(g.goldPlate,A.sv.showGear)
    g.joinArt:SetHidden(not A.sv.showGear)
    if A.sv.showGear then textureReady(g.joinArt)end
    local fallback=A.sv.showGear and not g.joinArt.czMaterialReady
    g.join:SetHidden(not fallback);g.joinGold:SetHidden(not fallback)
    if g.goldHit then g.goldHit:SetHidden(not A.sv.showGear);g.goldHit:SetMouseEnabled(A.sv.showGear and SCENE_MANAGER:IsShowing("hudui"))end
    g.gold:SetHidden(not A.sv.showGear);g.goldIcon:SetHidden(not A.sv.showGear or g.goldTexture=="");g.itemDivider:SetHidden(not A.sv.showGear)
    local nativeGold=g.goldTexture~="" and g.goldIcon:IsTextureLoaded()
    g.goldCoin:SetHidden(not A.sv.showGear or nativeGold);g.goldCoinInner:SetHidden(not A.sv.showGear or nativeGold)
    local goldText=comma(d.gold)
    local goldFont=#goldText<=6 and "ZoFontWinH3SoftShadowThin" or #goldText<=9 and "ZoFontWinT2" or "ZoFontGameSmall"
    if g.goldFont~=goldFont then g.gold:SetFont(goldFont);g.goldFont=goldFont end
    keyed(g.gold,goldText)
    for i,b in ipairs(g.gear)do equipment(b,d.gear[i],A.sv.showGear,false,now) end
    for i,b in ipairs(g.weapons)do equipment(b,d.weapons[i],A.sv.showGear,true,now) end
    for i,b in ipairs(g.buffs) do
        local e=A.sv.showBuffs and d.buffs and d.buffs[i]
        if e then
            drawSlot(b,{icon=e.icon,usable=true,cooldown=e.remaining,duration=e.duration,timerMode="effect",extra=e.stacks>1 and tostring(e.stacks) or ""},now)
            color(b.frame,e.harmful and .73 or .50,e.harmful and .13 or .44,e.harmful and .16 or .28,1)
            b.key:SetHidden(true);b.czBuffShown=true
            local seconds=e.remaining/1000
            keyed(b.timer,seconds>=3600 and (math.ceil(seconds/3600).."h") or seconds>=60 and (math.ceil(seconds/60).."m") or seconds>0 and tostring(math.ceil(seconds)) or "")
        elseif b.czBuffShown~=false then showBox(b,false);b.czBuffShown=false end
    end
    local overflow=A.sv.showBuffs and math.max(0,(d.buffCount or 0)-#g.buffs) or 0
    g.buffOverflow:SetHidden(overflow==0);keyed(g.buffOverflow,overflow>0 and "+"..overflow or "")
end
-- Read only native player data. No input simulation, no combat automation.
local function keyName(action)
    local key,m1,m2,m3,m4=GetHighestPriorityActionBindingInfoFromName(action,false)
    if not key or key==KEY_INVALID then return "" end
    local parts={}
    for _,m in ipairs({m1,m2,m3,m4})do if m and m~=KEY_INVALID then local text=GetKeyName(m);if text and text~="" then parts[#parts+1]=text end end end
    local name=GetKeyName(key) or ""
    name=name:gsub("鼠标按钮%s*(%d+)","M%1"):gsub("鼠标按键%s*(%d+)","M%1"):gsub("鼠标%s*(%d+)","M%1")
    name=name:gsub("[Mm]ouse%s*[Bb]utton%s*(%d+)","M%1"):gsub("[Mm]ouse%s*(%d+)","M%1")
    parts[#parts+1]=name
    return table.concat(parts,"+")
end
local function slot(index,category,action,quick,mp,sp,bind)
    local key=bind or keyName(action)
    if not IsSlotUsed(index,category) then return {key=key,usable=false} end
    local tex=GetSlotTexture(index,category)
    local cd,duration,global=GetSlotCooldownInfo(index,category)
    local rawGlobal=global==true and finite(cd) and cd>0 and cd or 0
    local gcdDuration=rawGlobal>0 and duration or 0
    if global then cd,duration=0,0 end
    local extra, effectText,timerMode="",nil,nil
    if quick then
        local count=GetSlotItemCount(index,category);extra=finite(count) and tostring(count) or ""
    elseif A.sv.showEffects then
        local remaining=GetActionSlotEffectTimeRemaining(index,category)
        if finite(remaining) and remaining>0 then
            local effectDuration=GetActionSlotEffectDuration(index,category)
            if not finite(cd) or cd<=0 then
                timerMode="effect"
                if finite(effectDuration) and effectDuration>0 then cd,duration=remaining,math.max(remaining,effectDuration)
                else effectText=tostring(math.ceil(remaining/1000)) end
            else extra=tostring(math.ceil(remaining/1000)).."s" end
        end
    end
    local low
    local usable=IsSlotUsable(index,category)
    if not quick and category~=HOTBAR_CATEGORY_COMPANION and finite(mp) and finite(sp)
        and GetSlotType(index,category)==ACTION_TYPE_ABILITY then
        local id=GetSlotBoundId(index,category)
        if finite(id) and id>0 then
            local chained=GetCurrentChainedAbility(id,"player")
            if finite(chained) and chained>0 then id=chained end
            local base,flags,perTick=GetAbilityBaseCostInfo(id,nil,"player")
            -- Identical cost-mechanic mask used by the native ability tooltip.
            -- Do not treat a positive scalar returned for an unrelated flag
            -- as a second cost (or guess when the real mechanic is unknown).
            if finite(flags) and flags>0 and base~=0 then
                local m=COMBAT_MECHANIC_FLAGS_MAGICKA;local st=COMBAT_MECHANIC_FLAGS_STAMINA
                local hasM=BitAnd(flags,m)~=0;local hasS=BitAnd(flags,st)~=0
                local failure=ActionSlotHasCostFailure(index,category)
                local function cost(flag,declared)
                    if not declared then return 0 end
                    local v=GetSlotAbilityCost(index,flag,category)
                    if finite(v) and v>0 then return v end
                    if failure then
                        if perTick==true then v=GetAbilityCostPerTick(id,flag,nil)
                        else v=GetAbilityCost(id,flag,nil,"player") end
                        if finite(v) and v>0 then return v end
                    end
                    return 0
                end
                local mc,sc=cost(m,hasM),cost(st,hasS)
                local ml,sl=mc>0 and mp<mc,sc>0 and sp<sc
                if ml and sl then low=(1-mp/mc)>=(1-sp/sc) and "magicka" or "stamina"
                elseif ml then low="magicka" elseif sl then low="stamina" end
            end
        end
    end
    return {icon=tex,cooldown=cd,duration=duration,globalRemaining=rawGlobal,globalDuration=gcdDuration,
        key=key,usable=usable or (rawGlobal>0 and not low),toggle=not quick and IsSlotToggled(index,category),
        extra=extra,low=low,effectText=effectText,timerMode=timerMode}
end
local visuals={}
local function nativeAmount(kind)
    local s=visuals[kind] or {value=0};visuals[kind]=s
    local now=GetFrameTimeMilliseconds()
    if s.checked and now-s.checked<250 then return s.value end
    s.checked=now
    local v,_,seq=GetUnitAttributeVisualizerEffectInfo("player",kind,STAT_MITIGATION,ATTRIBUTE_HEALTH,COMBAT_MECHANIC_FLAGS_HEALTH)
    if finite(v) and finite(seq) and (s.seq==nil or seq>s.seq) then s.value=math.max(v,0);s.seq=seq
    elseif finite(v) and v>0 and s.seq==nil then s.value=v end
    return s.value
end
local function visualEvent(kind,tag,vis,stat,attr,power,old,new,seq)
    if tag~="player" or (vis~=ATTRIBUTE_VISUAL_POWER_SHIELDING and vis~=ATTRIBUTE_VISUAL_TRAUMA) or stat~=STAT_MITIGATION or attr~=ATTRIBUTE_HEALTH or power~=COMBAT_MECHANIC_FLAGS_HEALTH or not finite(seq) then return end
    local s=visuals[vis] or {value=0};visuals[vis]=s
    if s.seq and seq<=s.seq and not(kind=="add" and s.value==0) then return end
    if kind=="add" then if s.value>0 then return end;s.value=finite(new) and math.max(new,0) or 0
    elseif kind=="update" and finite(old) and finite(new) then s.value=math.max(0,s.value>0 and s.value+new-old or new)
    elseif kind=="remove" then s.value=finite(old) and math.max(0,s.value-old) or 0 else return end
    s.seq=seq;s.checked=GetFrameTimeMilliseconds()
end
local SKILLSTART=ACTION_BAR_FIRST_NORMAL_SLOT_INDEX+1
local ULT=ACTION_BAR_ULTIMATE_SLOT_INDEX+1
-- Slow-changing native data is sampled at 100ms (stats/buffs), and
-- equipment/keybind/class/currency at 300ms. Action cooldowns are sampled
-- at 33ms, with native radial animation between samples.
local cache={};local cacheAt=-1000;local statAt=-1000;local buffAt=-1000
local function criticalStats()
    local function chance(rating)
        if not finite(rating) then return nil end
        local p=GetCriticalStrikeChance(rating)
        return finite(p) and p or nil
    end
    local w=chance(GetPlayerStat(STAT_CRITICAL_STRIKE,STAT_BONUS_OPTION_APPLY_BONUS))
    local m=chance(GetPlayerStat(STAT_SPELL_CRITICAL,STAT_BONUS_OPTION_APPLY_BONUS))
    local rate=w and m and math.max(w,m) or w or m
    local _,_,bonus=GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_CRITICAL_DAMAGE)
    local total=finite(bonus) and 50+bonus or nil
    return rate,total,w,m,bonus
end
local function formatPercent(p)
    return finite(p) and zo_strformat(SI_STAT_VALUE_PERCENT,p) or "--"
end
local function slowData(now,pair)
    if now-cacheAt>=300 or cache.pair~=pair then
        cacheAt=now;cache.pair=pair
        local classId=GetUnitClassId("player")
        local classIndex=GetClassIndexById(classId)
        cache.classIcon=nil
        if finite(classIndex) and classIndex>0 then
            local actualId,_,normal,_,_,_,ingame=GetClassInfo(classIndex)
            if actualId==classId then
                cache.classIcon=type(ingame)=="string" and ingame~="" and ingame or normal
            end
        end
        cache.className=GetUnitClass("player")
        cache.portraitTexture=A.portraitPath(classId,GetUnitRaceId("player"),GetUnitGender("player"),A.getPortraitMode())
        local level=GetUnitLevel("player");local cp=GetPlayerChampionPointsEarned()
        cache.badge=tostring(level>=50 and cp>0 and cp or level)
        if level<50 then cache.progress=ratio(GetUnitXP("player"),GetUnitXPMax("player")) else cache.progress=ratio(GetPlayerChampionXP(),GetNumChampionXPInChampionPoint(cp))end
        cache.gear={};cache.weapons={}
        for i=1,6 do
            local e=A.gearIndex[A.sv["gear"..i]]
            local info=A.equipmentInfo(e)
            if info then cache.gear[i]=info end
        end
        local main,off=EQUIP_SLOT_MAIN_HAND,EQUIP_SLOT_OFF_HAND
        if pair==ACTIVE_WEAPON_PAIR_BACKUP then main,off=EQUIP_SLOT_BACKUP_MAIN,EQUIP_SLOT_BACKUP_OFF end
        cache.weapons[1]=A.equipmentInfo(main);cache.weapons[2]=A.equipmentInfo(off)
        cache.gold=GetCurrencyAmount(CURT_MONEY,CURRENCY_LOCATION_CHARACTER)
        cache.keys={};cache.ranks={}
        local cat=GetActiveHotbarCategory()
        for i=1,6 do
            local ix=(i==6 and ULT or SKILLSTART+i-1)
            cache.keys[i]=keyName("ACTION_BUTTON_"..ix)
            if IsSlotUsed(ix,cat) and GetSlotType(ix,cat)==ACTION_TYPE_ABILITY then
                local id=GetSlotBoundId(ix,cat)
                if finite(id) and id>0 then
                    local rank=GetAbilityProgressionRankFromAbilityId(id)
                    if finite(rank) and rank>=1 and rank<=4 then cache.ranks[i]=rank end
                end
            end
        end
        cache.keys[6]=keyName("ACTION_BUTTON_"..ULT);cache.keys[7]=keyName("ACTION_BUTTON_9");cache.keys[8]=keyName("COMMAND_PET")
    end
    if now-statAt>=100 or not cache.stats then
        statAt=now;cache.stats={}
        for i,s in ipairs({STAT_POWER,STAT_SPELL_POWER,STAT_PHYSICAL_RESIST,STAT_SPELL_RESIST}) do cache.stats[i]=GetPlayerStat(s,STAT_BONUS_OPTION_APPLY_BONUS) end
        local rate,total=criticalStats()
        cache.stats[5]=formatPercent(rate)
        cache.stats[6]=formatPercent(total)
        cache.stats2={}
        for i,stat in ipairs({STAT_PHYSICAL_PENETRATION,STAT_SPELL_PENETRATION,STAT_HEALTH_REGEN_COMBAT,STAT_MAGICKA_REGEN_COMBAT,STAT_STAMINA_REGEN_COMBAT,STAT_CRITICAL_RESISTANCE})do
            cache.stats2[i]=GetPlayerStat(stat,STAT_BONUS_OPTION_APPLY_BONUS)
        end
        cache.recovery={}
        for i,stat in ipairs({STAT_HEALTH_REGEN_COMBAT,STAT_MAGICKA_REGEN_COMBAT,STAT_STAMINA_REGEN_COMBAT})do
            cache.recovery[i]=GetPlayerStat(stat,STAT_BONUS_OPTION_APPLY_BONUS)
        end
    end
end
local function readBuffs(now)
    if not A.sv.showBuffs then return {},0 end
    local seconds=GetFrameTimeSeconds()
    if now-buffAt>=100 or not cache.buffs then
        buffAt=now;cache.buffs={}
        for i=1,GetNumBuffs("player") do
            local name,start,ending,_,stacks,icon,_,effectType=GetUnitBuffInfo("player",i)
            if type(icon)=="string" and icon~="" and finite(start) and finite(ending) then
                local timed=ending>start and ending>0
                if (timed and ending>seconds) or (not timed and A.sv.showPermanentBuffs) then
                    cache.buffs[#cache.buffs+1]={icon=icon,ending=ending,duration=timed and (ending-start)*1000 or 0,
                        harmful=effectType==BUFF_EFFECT_TYPE_DEBUFF,stacks=finite(stacks) and stacks or 0,timed=timed}
                end
            end
        end
        table.sort(cache.buffs,function(a,b)
            if a.harmful~=b.harmful then return a.harmful end
            if a.timed~=b.timed then return a.timed end
            return a.ending<b.ending
        end)
    end
    local out={}
    for _,b in ipairs(cache.buffs) do
        local remain=b.timed and (b.ending-seconds)*1000 or 0
        if not b.timed or remain>0 then
            out[#out+1]={icon=b.icon,duration=b.duration,remaining=math.max(0,remain),harmful=b.harmful,stacks=b.stacks}
        end
    end
    return out,#out
end
function A.read()
    local data={skills={}}
    local category=GetActiveHotbarCategory()
    local pair,locked=GetActiveWeaponPairInfo()
    local primary=category==HOTBAR_CATEGORY_PRIMARY
    local backup=category==HOTBAR_CATEGORY_BACKUP
    data.normal=primary or backup;data.primary=pair==ACTIVE_WEAPON_PAIR_MAIN;data.backup=pair==ACTIVE_WEAPON_PAIR_BACKUP
    data.mode=(primary and A.tr("FRONT BAR","主手技能栏") or backup and A.tr("BACK BAR","副手技能栏") or A.tr("SPECIAL BAR","特殊技能栏"))..(locked and A.tr("  |  LOCKED","  |  锁定") or "")
    local now=GetFrameTimeMilliseconds()
    slowData(now,pair)
    data.buffs,data.buffCount=readBuffs(now)
    data.recovery=cache.recovery
    data.hp={GetUnitPower("player",COMBAT_MECHANIC_FLAGS_HEALTH)}
    data.mp={GetUnitPower("player",COMBAT_MECHANIC_FLAGS_MAGICKA)}
    data.sp={GetUnitPower("player",COMBAT_MECHANIC_FLAGS_STAMINA)}
    local mp,sp=data.mp[1],data.sp[1]
    for i=1,5 do local index=SKILLSTART+i-1;data.skills[i]=slot(index,category,"ACTION_BUTTON_"..index,false,mp,sp,cache.keys[i]) end
    data.skills[6]=slot(ULT,category,"ACTION_BUTTON_"..ULT,false,mp,sp,cache.keys[6])
    for i=1,6 do data.skills[i].rank=cache.ranks and cache.ranks[i] end
    local u=GetUnitPower("player",COMBAT_MECHANIC_FLAGS_ULTIMATE)
    local cost=GetSlotAbilityCost(ULT,COMBAT_MECHANIC_FLAGS_ULTIMATE,category)
    local ultSlot=data.skills[6]
    local id=GetSlotBoundId(ULT,category)
    local known=finite(cost) and cost>0 and finite(u) and finite(id) and id>0
        and type(ultSlot.icon)=="string" and ultSlot.icon~=""
    data.ultRatio=known and ratio(u,cost) or 0
    ultSlot.charge=known and data.ultRatio or nil
    ultSlot.chargeKey=known and (tostring(category)..":"..tostring(id)..":"..tostring(cost)) or nil
    ultSlot.ultInsufficient=known and u<cost
    ultSlot.ready=known and u>=cost and ultSlot.usable and
        (not finite(ultSlot.cooldown) or ultSlot.cooldown<=0 or ultSlot.timerMode=="effect")
    data.ultimate=finite(cost) and cost>0 and tostring(num(u)).." / "..tostring(num(cost)) or tostring(num(u))
    local qs=GetCurrentQuickslot()
    data.quick=qs and qs>0 and slot(qs,HOTBAR_CATEGORY_QUICKSLOT_WHEEL,"ACTION_BUTTON_9",true,nil,nil,cache.keys[7]) or {key=cache.keys[7]}
    -- Native slot global cooldown, not a hard-coded 0.8s prediction.
    local longest,maxDuration=0,0
    for _,s in ipairs(data.skills) do
        if finite(s.globalRemaining) and finite(s.globalDuration) and s.globalRemaining>longest and s.globalDuration>0 then
            longest,maxDuration=s.globalRemaining,s.globalDuration
        end
    end
    data.gcd={usable=true,cooldown=longest,duration=maxDuration,gcd=true}
    -- Same companion category, native command-pet key, and resource used by ESO's action bar.
    data.companion={key=cache.keys[8],usable=false}
    if HasActiveCompanion() and DoesUnitExist("companion") then
        local c=slot(ULT,HOTBAR_CATEGORY_COMPANION,"COMMAND_PET",false,nil,nil,cache.keys[8])
        local cu=GetUnitPower("companion",COMBAT_MECHANIC_FLAGS_ULTIMATE)
        local cc=GetSlotAbilityCost(ULT,COMBAT_MECHANIC_FLAGS_ULTIMATE,HOTBAR_CATEGORY_COMPANION)
        -- Same public resource/cost getters as ESO's native companion
        -- ActionButton. Feed the companion's own charge into the same
        -- read-only liquid/ready renderer, independent of player ultimate.
        local companionId=GetActiveCompanionDefId()
        local abilityId=GetSlotBoundId(ULT,HOTBAR_CATEGORY_COMPANION)
        local known=finite(cc) and cc>0 and finite(cu) and cu>=0
            and finite(abilityId) and abilityId>0 and type(c.icon)=="string" and c.icon~=""
        data.companionRatio=known and ratio(cu,cc) or 0
        c.charge=known and data.companionRatio or nil
        c.chargeKey=known and ("companion:"..tostring(companionId)..":"..tostring(abilityId)..":"..tostring(cc)) or nil
        c.ultInsufficient=known and cu<cc
        c.ready=known and cu>=cc and c.usable and
            (not finite(c.cooldown) or c.cooldown<=0 or c.timerMode=="effect")
        c.extra=A.sv.showUltimatePoints and known and tostring(num(cu)).."/"..tostring(num(cc)) or ""
        data.companion=c
    end
    data.shield=not IsUnitDead("player") and nativeAmount(ATTRIBUTE_VISUAL_POWER_SHIELDING) or 0
    data.trauma=not IsUnitDead("player") and nativeAmount(ATTRIBUTE_VISUAL_TRAUMA) or 0
    for _,k in ipairs({"classIcon","className","portraitTexture","badge","progress","weapons","stats","stats2","gold"}) do data[k]=cache[k] end
    data.gear={}
    for i=1,6 do
        local e=cache.gear[i]
        if e then
            local cd,dur=0,0
            if A.sv.showGearCooldown then
                local rem,nativeDur=GetItemCooldownInfo(BAG_WORN,e.slot)
                if finite(rem) and rem>0 and finite(nativeDur) and nativeDur>0 then cd,dur=rem,nativeDur end
                local sr,sd=A.SetCD.get(e.setId,now)
                if sr>cd then cd,dur=sr,sd end
            end
            data.gear[i]={icon=e.icon,cooldown=cd,duration=dur,setId=e.setId}
        end
    end
    return data
end
-- Scene fragment hide reasons cooperate with other add-ons and ESO's UI
-- visibility rules; unlike raw alpha they survive native fade animations.
local REASON="CZCombatHUD_Replacement"
local ownedFragments={}
local directHidden={}
local function releaseNative()
    for f in pairs(ownedFragments)do
        f:SetHiddenForReason(REASON,false,0,0)
        ownedFragments[f]=nil
    end
    for c,prior in pairs(directHidden)do
        if c:IsControlHidden() then c:SetHidden(prior) end
        directHidden[c]=nil
    end
    A.nativeReplaced=false
end
local function hideControl(c)
    if not c then return end
    local hidden=c:IsControlHidden()
    if directHidden[c]==nil or not hidden then directHidden[c]=hidden end
    if not hidden then c:SetHidden(true)end
end
local function hideFragment(fragment,control)
    if fragment and type(fragment.SetHiddenForReason)=="function" then
        if not ownedFragments[fragment] or (type(fragment.IsHiddenForReason)=="function" and not fragment:IsHiddenForReason(REASON)) then
            -- Record ownership first so an error restores only our reason.
            ownedFragments[fragment]=true
            fragment:SetHiddenForReason(REASON,true,0,0)
        end
    else hideControl(control) end
end
local function suppressNative()
    hideFragment(ACTION_BAR_FRAGMENT,ZO_ActionBar1)
    hideFragment(PLAYER_ATTRIBUTE_BARS_FRAGMENT,ZO_PlayerAttribute)
    -- The shared native buff fragment also holds enemy/target effects.
    -- Only hide its player container, never the shared fragment.
    hideControl(ZO_BuffDebuffTopLevelSelfContainer)
    A.nativeReplaced=true
end
-- ESO opens a separate keyboard "loot" scene for corpses and searched
-- containers. It still displays the native combat HUD, so keep our
-- replacement active there, without touching the loot controls or bindings.
local combatScenes={hud=true,hudui=true,loot=true}
local function isCombatScene()
    local current=SCENE_MANAGER:GetCurrentSceneName()
    if not combatScenes[current] then return false end
    if SCENE_MANAGER:IsShowing(current) then return true end
    -- Avoid returning to the native HUD during the HIDING interval between
    -- two permitted scenes; the engine queues the next scene before hiding.
    for name in pairs(combatScenes)do
        if SCENE_MANAGER:IsShowingNext(name) then return true end
    end
    return false
end
local function valid()
    return A.active and A.sv.enabled and A.sv.theme~="native" and not IsInGamepadPreferredMode()
        and isCombatScene()
end
-- Lightweight ~60Hz animation pass: no combat/stat reads, no per-frame
-- work unless a resource actually changed recently.
local function animateTick()
    if not A.root or A.root:IsControlHidden() then return end
    local now=GetFrameTimeMilliseconds()
    paintLiquid(A.widget.skills[6],now)
    paintUltimate(A.widget.skills[6],now)
    paintLiquid(A.widget.companion,now)
    if A.widget.companion.czReady then paintUltimate(A.widget.companion,now) end
    if not A.sv.animateResources then return end
    for _,q in ipairs({A.widget.hp,A.widget.mp,A.widget.sp})do
        paintFlow(q,now)
        local a=q.animation
        if a and (a.lossStart or a.gainStart)then renderTransition(q,now) end
    end
end
function A.stop()
    if A.running then EM:UnregisterForUpdate(N.."Tick");EM:UnregisterForUpdate(N.."Anim");A.running=false end
    releaseNative();if A.root then A.root:SetHidden(true) end
    if A.widget then clearLiquid(A.widget.skills[6]);clearLiquid(A.widget.companion);for _,q in ipairs({A.widget.hp,A.widget.mp,A.widget.sp})do q.animation=nil end end
end
local function paintTick()
    if not valid() then A.stop();return end
    -- Death does not necessarily leave the hud/hudui scene. Hide the entire
    -- top-level window (including buffs) before reading or painting anything.
    -- Keep our native replacement reasons in ordinary gameplay so the stock
    -- HUD cannot flash back underneath a death-screen overlay. Keep a cheap
    -- state check running until the player is genuinely alive again.
    if IsUnitDeadOrReincarnating("player") then
        A.root:SetHidden(true)
        clearLiquid(A.widget.skills[6]);clearLiquid(A.widget.companion)
        for _,q in ipairs({A.widget.hp,A.widget.mp,A.widget.sp})do q.animation=nil end
        suppressNative()
        return
    end
    -- Special action bars cannot all be mirrored faithfully. Keep original
    -- controls for those, as well as gamepad, loading, and menus.
    local cat=GetActiveHotbarCategory()
    if cat~=HOTBAR_CATEGORY_PRIMARY and cat~=HOTBAR_CATEGORY_BACKUP then releaseNative();A.root:SetHidden(true);return end
    local d=A.read()
    local s=math.min(A.sv.scale/100,(GuiRoot:GetWidth()-12)/A.W)
    A.root:SetScale(s);A.root:SetAlpha(A.sv.opacity/100)
    A.draw(A.widget,d)
    suppressNative()
    local y=-1+A.sv.offsetY
    if A.lastY~=y or A.lastX~=A.sv.offsetX or A.lastScale~=s then
        A.root:ClearAnchors();A.root:SetAnchor(BOTTOM,GuiRoot,BOTTOM,A.sv.offsetX,y)
        A.lastY,A.lastX,A.lastScale=y,A.sv.offsetX,s
    end
    A.root:SetHidden(false)
end
function A.tick()
    local ok,err=pcall(paintTick)
    if not ok then
        A.stop()
        if not A.renderFault then A.renderFault=tostring(err);d("CZ Combat HUD: "..A.renderFault.." | native HUD restored. /czhud to retry.") end
    end
end
function A.refresh()
    A.renderFault=nil
    cacheAt=-1000;statAt=-1000;buffAt=-1000
    if valid() then
        if not A.running then A.running=true;EM:RegisterForUpdate(N.."Tick",33,A.tick);EM:RegisterForUpdate(N.."Anim",16,animateTick) end
        A.tick()
    else A.stop() end
    if A.preview then A.preview() end
end
local function loaded(_,name)
    if name~=N then return end
    EM:UnregisterForEvent(N,EVENT_ADD_ON_LOADED)
    A.sv=ZO_SavedVars:NewAccountWide("CZCombatHUD_Saved",1,nil,A.defaults,GetWorldName())
    -- Remove the legacy second toggle, including persisted old values.
    A.sv.replaceNative=nil;A.sv.replacementDefault111=nil
    if A.sv.statPage~=2 then A.sv.statPage=1 end
    if not A.themes[A.sv.theme] then A.sv.theme="rift" end
    local lang=A.sv.language=="auto" and tostring(GetCVar("language.2") or "en"):lower() or tostring(A.sv.language or "en")
    A.language=lang:sub(1,2)=="zh" and "zh" or "en"
    A.root=WM:CreateTopLevelWindow("CZCombatHUDPanel")
    A.root:SetDrawLayer(DL_CONTROLS);A.root:SetDrawTier(DT_HIGH);A.root:SetMouseEnabled(false);A.root:SetHidden(true)
    A.widget=A.make(A.root)
    A.SetCD.init();A.initSettings()
    EM:RegisterForEvent(N,EVENT_PLAYER_ACTIVATED,function()visuals={};cache={};cacheAt=-1000;statAt=-1000;buffAt=-1000;A.SetCD.reset();A.active=true;A.refresh()end)
    EM:RegisterForEvent(N,EVENT_PLAYER_DEACTIVATED,function()
        A.cancelCustomScan()
        A.active=false;visuals={};A.SetCD.reset();A.stop()
    end)
    EM:RegisterForEvent(N,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,function(_,bag) if bag==BAG_WORN then cacheAt=-1000 end end)
    EM:AddFilterForEvent(N,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,REGISTER_FILTER_BAG_ID,BAG_WORN)
    EM:RegisterForEvent(N,EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED,function()cacheAt=-1000;if A.running then A.tick()end end)
    EM:RegisterForEvent(N,EVENT_ACTION_SLOT_ABILITY_USED,function()if A.running then A.tick()end end)
    EM:RegisterForEvent(N,EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,function()A.refresh()end)
    EM:RegisterForEvent(N,EVENT_SCREEN_RESIZED,function()if A.running then A.tick()end end)
    local function scene() if A.active then A.refresh() end end
    for name in pairs(combatScenes)do
        local combatScene=SCENE_MANAGER:GetScene(name)
        if combatScene then combatScene:RegisterCallback("StateChange",scene) end
    end
    EM:RegisterForEvent(N,EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED,function(_,tag,vis,stat,attr,power,v,_,seq)visualEvent("add",tag,vis,stat,attr,power,0,v,seq)end)
    EM:RegisterForEvent(N,EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED,function(_,tag,vis,stat,attr,power,old,new,_,_,seq)visualEvent("update",tag,vis,stat,attr,power,old,new,seq)end)
    EM:RegisterForEvent(N,EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED,function(_,tag,vis,stat,attr,power,v,_,seq)visualEvent("remove",tag,vis,stat,attr,power,v,0,seq)end)
    for _,event in ipairs({EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED,EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED,EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED})do EM:AddFilterForEvent(N,event,REGISTER_FILTER_UNIT_TAG,"player")end
    local function hideOnDeath()
        visuals={}
        A.root:SetHidden(true)
        clearLiquid(A.widget.skills[6]);clearLiquid(A.widget.companion)
        for _,q in ipairs({A.widget.hp,A.widget.mp,A.widget.sp})do q.animation=nil end
    end
    local function resumeAfterDeath()
        if A.active then A.refresh() end
    end
    EM:RegisterForEvent(N,EVENT_PLAYER_DEAD,hideOnDeath)
    EM:RegisterForEvent(N,EVENT_PLAYER_ALIVE,resumeAfterDeath)
    EM:RegisterForEvent(N,EVENT_PLAYER_REINCARNATED,resumeAfterDeath)
    EM:RegisterForEvent(N,EVENT_UNIT_DEATH_STATE_CHANGED,function(_,tag,dead)
        if tag=="player" then
            if dead then hideOnDeath() else resumeAfterDeath() end
        end
    end)
    EM:AddFilterForEvent(N,EVENT_UNIT_DEATH_STATE_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
    SLASH_COMMANDS["/czhud"]=function(arg)
        if arg=="toggle" then A.sv.enabled=not A.sv.enabled;A.refresh()
        elseif arg=="restore" then A.sv.enabled=false;A.refresh()
        elseif arg=="page1" or arg=="page2" then
            A.sv.statPage=arg=="page2" and 2 or 1;A.refresh()
        elseif arg=="stats" then
            local rate,total,w,m,bonus=criticalStats()
            d("CZ HUD | Weapon crit: "..formatPercent(w).." | Spell crit: "..formatPercent(m)..
              " | Crit shown (higher): "..formatPercent(rate).." | Crit damage bonus: "..formatPercent(bonus)..
              " | Total crit damage: "..formatPercent(total))
        elseif arg=="portraitdebug" then A.printCustomPortraitDebug()
        elseif arg=="sets" then A.SetCD.printSets()
        elseif arg=="procdebug" then A.SetCD.debug()
        elseif arg=="status" then d("CZ HUD "..A.version.." | active="..tostring(A.running).." | native replacement="..tostring(A.nativeReplaced).." | buffs="..tostring(A.sv.showBuffs))
        else A.openSettings()end
    end
end
EM:RegisterForEvent(N,EVENT_ADD_ON_LOADED,loaded)
