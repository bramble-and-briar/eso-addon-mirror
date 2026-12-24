local NAME="HavocTimer"
local em,wm=EVENT_MANAGER,WINDOW_MANAGER
local settings,panels,editing,drag,update
local uses,lastUsed={},nil
-- ESO Crux effect ID 184220; corroborated by public ESOUI Combat Metronome and LUI Extended effect reports. No third-party implementation or art is used.
local CRUX_ID=184220
local cruxIcon,cruxClass
local GOLD={.94,.76,.41,1}
local defaults={buffX=420,buffY=160,skillX=420,skillY=260,buffs=true,skills=true,mundus=true,buffScale=100,skillScale=100,crux=true,cruxX=510,cruxY=260,cruxScale=100}
local function positive(n) return type(n)=="number" and n>0 end
local function clock() return GetFrameTimeMilliseconds() end
local function pos(control,parent,x,y,w,h)
    control:ClearAnchors();control:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y);control:SetDimensions(w,h)
end
local function hud()
    return SCENE_MANAGER and (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui"))
end
local function fmt(ms)
    if not positive(ms) then return "" end
    if ms<1000 then return string.format("%.1f",math.max(.1,ms/1000)) end
    local sec=math.ceil(ms/1000)
    if sec>=3600 then return string.format("%dh%02d",math.floor(sec/3600),math.floor(sec/60)%60) end
    if sec>=60 then return string.format("%d:%02d",math.floor(sec/60),sec%60) end
    return tostring(sec)
end
local function ability(slot,cat)
    local kind,id=GetSlotType(slot,cat),GetSlotBoundId(slot,cat)
    if ACTION_TYPE_CRAFTED_ABILITY and kind==ACTION_TYPE_CRAFTED_ABILITY then
        if not GetAbilityIdForCraftedAbilityId then return end
        id=GetAbilityIdForCraftedAbilityId(id)
    elseif kind~=ACTION_TYPE_ABILITY then return end
    if positive(id) then return id end
end
local function iconFor(slot,cat,id)
    local icon=GetSlotTexture(slot,cat)
    if GetSpecificSkillAbilityKeysByAbilityId and GetProgressionSkillProgressionId
        and GetActiveProgressionSkillAbilityFxOverrideCollectibleId and GetCollectibleIcon then
        local ok,style=pcall(function()
            local t,l,i=GetSpecificSkillAbilityKeysByAbilityId(id)
            if type(t)~="number" or not positive(l) or not positive(i) then return end
            local progress=GetProgressionSkillProgressionId(t,l,i)
            if not positive(progress) then return end
            local collectible=GetActiveProgressionSkillAbilityFxOverrideCollectibleId(progress)
            if positive(collectible) then return GetCollectibleIcon(collectible) end
        end)
        if ok and type(style)=="string" and style~="" then icon=style end
    end
    return icon
end
local function used(_,slot)
    if type(slot)~="number" or slot<3 or slot>8 then return end
    local cat=GetActiveHotbarCategory()
    if cat~=HOTBAR_CATEGORY_PRIMARY and cat~=HOTBAR_CATEGORY_BACKUP then return end
    local id=ability(slot,cat);if not id then return end
    if lastUsed and lastUsed.channeled and clock()-lastUsed.at<lastUsed.cast then
        lastUsed.cancelled=true
    end
    local cast,duration,channeled=0,0,false
    if GetAbilityCastInfo then
        local channel,ms=GetAbilityCastInfo(id,nil,"player")
        if positive(ms) then cast=ms;channeled=channel==true end
    end
    if GetAbilityDuration then
        local ms=GetAbilityDuration(id,nil,"player")
        if positive(ms) then duration=ms end
    end
    local record={id=id,at=clock(),cast=cast,duration=duration,channeled=channeled}
    uses[cat]=uses[cat] or {};uses[cat][slot]=record;lastUsed=record
end
local function skillEntries()
    local items,ids={},{}
    local now,active=clock(),GetActiveHotbarCategory()
    for _,cat in ipairs({HOTBAR_CATEGORY_PRIMARY,HOTBAR_CATEGORY_BACKUP}) do
        for slot=3,8 do
            local id=ability(slot,cat)
            local rec=uses[cat] and uses[cat][slot]
            if rec and rec.id~=id then uses[cat][slot]=nil;if lastUsed==rec then lastUsed=nil end;rec=nil end
            if id then
                ids[id]=true
                local effect=GetActionSlotEffectTimeRemaining and GetActionSlotEffectTimeRemaining(slot,cat) or 0
                local elapsed=rec and math.max(0,now-rec.at) or 0
                -- Active channels and timed effects only, never a global
                -- cooldown or the wind-up of a non-channeled instant attack.
                if rec and rec.cancelled then
                    effect=0
                elseif rec and rec.channeled and rec.cast>elapsed then
                    if positive(effect) then rec.native=true
                    elseif not rec.native then effect=rec.cast-elapsed end
                elseif rec and not rec.channeled and rec.cast>elapsed then
                    effect=0
                elseif positive(effect) then
                    if rec then rec.native=true end
                elseif rec and not rec.native and positive(rec.duration) then
                    if rec.channeled then
                        -- Channel and tooltip effect may describe the same interval.
                        effect=rec.duration-elapsed
                    else
                        effect=rec.duration-math.max(0,elapsed-rec.cast)
                    end
                end
                if positive(effect) then
                    local icon=iconFor(slot,cat,id)
                    if type(icon)=="string" and icon~="" then
                        items[#items+1]={icon=icon,main=fmt(effect),second="",id=id,name=GetSlotName(slot,cat),sort=slot+(cat==HOTBAR_CATEGORY_BACKUP and 10 or 0)}
                    end
                end
            end
        end
    end
    return items,ids
end
local function buffEntries(skillIds)
    local items,mundus,seen,cruxCount={},{},{},0
    if GetUnitActiveMundusStoneBuffIndices then
        for _,index in ipairs({GetUnitActiveMundusStoneBuffIndices("player")}) do mundus[index]=true end
    end
    local now=GetFrameTimeSeconds()
    local count=GetNumBuffs("player")
    for i=1,count do
        local name,started,ending,_,stack,icon,_,effectType,_,_,id=GetUnitBuffInfo("player",i)
        local left=type(ending)=="number" and (ending-now)*1000 or 0
        local permanent=mundus[i] and settings.mundus
        if id==CRUX_ID then
            cruxCount=math.max(cruxCount,math.max(0,math.min(3,tonumber(stack) or 0)))
            if type(icon)=="string" and icon~="" then cruxIcon=icon end
        elseif (permanent or (effectType==BUFF_EFFECT_TYPE_BUFF and positive(left) and not skillIds[id]))
            and type(icon)=="string" and icon~="" then
            local key=tostring(id)..":"..tostring(name)
            if not seen[key] then
                seen[key]=true
                items[#items+1]={icon=icon,main=permanent and "Aktiv" or fmt(left),second=(type(stack)=="number" and stack>1) and tostring(stack).."x" or "",name=name,sort=permanent and math.huge or left}
            end
        end
    end
    table.sort(items,function(a,b) if a.sort==b.sort then return tostring(a.name)<tostring(b.name) end return a.sort<b.sort end)
    return items,cruxCount
end
local function label(parent,text,r,g,b)
    local l=wm:CreateControl(nil,parent,CT_LABEL)
    l:SetFont("ZoFontGameBold");l:SetText(text or "");l:SetColor(r,g,b,1)
    l:SetHorizontalAlignment(TEXT_ALIGN_CENTER);l:SetVerticalAlignment(TEXT_ALIGN_CENTER);l:SetMouseEnabled(false)
    return l
end
local function frame(parent)
    local c=wm:CreateControl(nil,parent,CT_BACKDROP)
    c:SetCenterColor(.03,.035,.05,.80);c:SetEdgeTexture("",1,1,1,0);c:SetEdgeColor(unpack(GOLD));c:SetMouseEnabled(false)
    return c
end
local function newCell(panel)
    local bg=frame(panel.win)
    local icon=wm:CreateControl(nil,bg,CT_TEXTURE)
    icon:SetAnchor(TOPLEFT,bg,TOPLEFT,2,2);icon:SetAnchor(BOTTOMRIGHT,bg,BOTTOMRIGHT,-2,-2);icon:SetMouseEnabled(false)
    local main=label(panel.win,"",1,.82,.39)
    local second=label(bg,"",.55,.84,1)
    second:SetAnchor(TOP, bg,TOP,0,1);second:SetDimensions(50,17)
    second:SetDrawTier(DT_HIGH);second:SetDrawLayer(DL_OVERLAY);second:SetDrawLevel(3)
    return {bg=bg,icon=icon,main=main,second=second}
end
local function placePanel(panel,w,h)
    local x,y=settings[panel.key.."X"],settings[panel.key.."Y"]
    x=math.max(0,math.min(tonumber(x) or 0,math.max(0,GuiRoot:GetWidth()-w)))
    y=math.max(0,math.min(tonumber(y) or 0,math.max(0,GuiRoot:GetHeight()-h)))
    settings[panel.key.."X"],settings[panel.key.."Y"]=x,y
    pos(panel.win,GuiRoot,x,y,w,h)
end
local function stopDrag() drag=nil;em:UnregisterForUpdate(NAME.."Drag") end
local function mouse()
    if GetUIMousePosition then return GetUIMousePosition() end
    if wm.GetMousePosition then return wm:GetMousePosition() end
end
local function startDrag(panel,_,key)
    if not editing or key~=MOUSE_BUTTON_INDEX_LEFT then return end
    stopDrag()
    local x,y=mouse();if not x or not y then return end
    drag={panel=panel,x=x,y=y,left=panel.win:GetLeft(),top=panel.win:GetTop()}
    em:RegisterForUpdate(NAME.."Drag",16,function()
        if not drag or not editing or not hud() then stopDrag();return end
        local mx,my=mouse();if not mx or not my then return end
        settings[panel.key.."X"]=drag.left+mx-drag.x;settings[panel.key.."Y"]=drag.top+my-drag.y
        placePanel(panel,panel.win:GetWidth(),panel.win:GetHeight())
    end)
end
local function resizePanel(panel,delta)
    local key=panel.key.."Scale"
    settings[key]=math.max(60,math.min(300,(tonumber(settings[key]) or 100)+delta))
    if update then update() end
end
local function newPanel(key,title)
    local p={key=key,cells={},title=title}
    p.win=wm:CreateTopLevelWindow(NAME..key)
    p.win:SetDrawLayer(DL_OVERLAY);p.win:SetMouseEnabled(false);p.win:SetHidden(true)
    p.header=frame(p.win)
    p.name=label(p.header,title,unpack(GOLD))
    p.header:SetHandler("OnMouseDown",function(...) startDrag(p,...) end)
    p.header:SetHandler("OnMouseUp",stopDrag)
    p.minus=label(p.win,"-",unpack(GOLD));p.plus=label(p.win,"+",unpack(GOLD))
    for _,pair in ipairs({{p.minus,-10},{p.plus,10}}) do
        local button,delta=pair[1],pair[2]
        button:SetDrawTier(DT_HIGH);button:SetDrawLayer(DL_OVERLAY);button:SetDrawLevel(4)
        button:SetHandler("OnMouseUp",function(_,key) if editing and key==MOUSE_BUTTON_INDEX_LEFT then resizePanel(p,delta) end end)
        button:SetHidden(true)
    end
    return p
end
local function render(panel,items)
    local visible=(hud() and (#items>0 or editing))
    panel.win:SetHidden(not visible)
    if not visible then return end
    local percent=math.max(60,math.min(300,tonumber(settings[panel.key.."Scale"]) or 100))
    local scale=percent/100
    -- Skill effects grow vertically; buff icons still flow horizontally.
    local vertical=panel.key=="skill"
    if vertical and #items>0 then
        scale=math.min(scale,math.max(.25,(GuiRoot:GetHeight()-(editing and 26 or 0))/(66*#items)))
    end
    local cols=vertical and 1 or math.max(1,math.min(8,math.floor(GuiRoot:GetWidth()/(56*scale))))
    local columns=math.min(cols,math.max(1,#items))
    local width=math.max(editing and 220 or 0,columns*56*scale)
    local rows=math.max(1,math.ceil(#items/cols))
    local shift=editing and 26 or 0
    placePanel(panel,width,rows*66*scale+shift)
    pos(panel.header,panel.win,0,0,width,23)
    pos(panel.name,panel.header,0,0,width-58,23)
    panel.name:SetText(panel.title.."  "..percent.."%")
    panel.header:SetHidden(not editing);panel.header:SetMouseEnabled(editing)
    pos(panel.minus,panel.win,width-56,0,27,23);pos(panel.plus,panel.win,width-28,0,27,23)
    for _,button in ipairs({panel.minus,panel.plus}) do button:SetHidden(not editing);button:SetMouseEnabled(editing) end
    local font="$(BOLD_FONT)|"..math.floor(16*scale+.5).."|soft-shadow-thick"
    for i,item in ipairs(items) do
        local c=panel.cells[i]
        if not c then c=newCell(panel);panel.cells[i]=c end
        local x,y=((i-1)%cols)*56*scale,math.floor((i-1)/cols)*66*scale+shift
        pos(c.bg,panel.win,x,y,50*scale,45*scale)
        pos(c.main,panel.win,x,y+44*scale,50*scale,21*scale)
        c.second:SetDimensions(50*scale,17*scale)
        c.main:SetFont(font);c.second:SetFont(font)
        c.icon:SetTexture(item.icon)
        c.main:SetText(item.main);c.second:SetText(item.second)
        c.bg:SetHidden(false);c.main:SetHidden(item.main=="");c.second:SetHidden(item.second=="")
        if panel.key=="crux" then
            local filled=item.filled
            c.icon:SetColor(filled and .5 or .30,filled and 1 or .30,filled and .55 or .30,filled and 1 or .58)
            c.bg:SetEdgeColor(filled and .32 or .28,filled and .95 or .28,filled and .43 or .28,1)
            c.main:SetColor(.55,1,.62,1)
        end
    end
    for i=#items+1,#panel.cells do
        panel.cells[i].bg:SetHidden(true);panel.cells[i].main:SetHidden(true)
    end
end

update=function()
    if not panels then return end
    if not hud() then panels.buffs.win:SetHidden(true);panels.skills.win:SetHidden(true);panels.crux.win:SetHidden(true);return end
    local skills,ids=skillEntries()
    local buffs,cruxCount=buffEntries(ids)
    render(panels.buffs,settings.buffs and buffs or {})
    render(panels.skills,settings.skills and skills or {})
    if settings.crux and (cruxClass or cruxCount>0 or editing) and cruxIcon and cruxIcon~="" then
        local cruxItems={}
        local shownCount=editing and 3 or cruxCount
        for i=1,3 do
            cruxItems[i]={icon=cruxIcon,main=i==2 and tostring(shownCount).."/3" or "",second="",filled=i<=shownCount}
        end
        render(panels.crux,cruxItems)
    else panels.crux.win:SetHidden(true) end
end
local function message(s) if d then d("|cEFD08AHavocTimer|r: "..s) end end
local function setEdit(v)
    editing=v;stopDrag()
    if editing then
        SCENE_MANAGER:SetInUIMode(true)
        message("Titel ziehen; + und - aendern die Groesse. /havoctimer sperrt die Anzeigen.")
    else message("Positionen gespeichert.") end
    update()
end
em:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,function(_,addon)
    if addon~=NAME then return end
    em:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    settings=ZO_SavedVars:NewAccountWide("HavocTimerSettings",1,nil,defaults)
    local function init()
        if panels then return end
        cruxClass=GetUnitClassId("player")==117
        cruxIcon=GetAbilityIcon(CRUX_ID)
        panels={buffs=newPanel("buff","BUFFS"),skills=newPanel("skill","SKILL-TIMER"),crux=newPanel("crux","CRUX")}
        em:RegisterForUpdate(NAME,100,update)
        em:RegisterForEvent(NAME,EVENT_ACTION_SLOT_ABILITY_USED,used)
        em:RegisterForEvent(NAME,EVENT_GLOBAL_MOUSE_UP,function(_,key) if key==MOUSE_BUTTON_INDEX_LEFT then stopDrag() end end)
        if EVENT_COMBAT_EVENT and ACTION_RESULT_INTERRUPT and COMBAT_UNIT_TYPE_PLAYER then
            em:RegisterForEvent(NAME,EVENT_COMBAT_EVENT,function(_,result,_,_,_,_,_,_,targetType)
                if result==ACTION_RESULT_INTERRUPT and targetType==COMBAT_UNIT_TYPE_PLAYER and lastUsed and lastUsed.channeled and clock()-lastUsed.at<lastUsed.cast then
                    lastUsed.cancelled=true
                end
            end)
            if REGISTER_FILTER_COMBAT_RESULT then em:AddFilterForEvent(NAME,EVENT_COMBAT_EVENT,REGISTER_FILTER_COMBAT_RESULT,ACTION_RESULT_INTERRUPT) end
        end
        em:RegisterForEvent(NAME,EVENT_PLAYER_DEAD,function() uses={};lastUsed=nil end)
        update()
    end
    em:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,init)
    SLASH_COMMANDS["/havoctimer"]=function(arg)
        if not panels then return end
        arg=(arg or ""):lower()
        if arg=="reset" then
            stopDrag();for _,key in ipairs({"buffX","buffY","skillX","skillY","buffScale","skillScale","cruxX","cruxY","cruxScale"}) do settings[key]=defaults[key] end;update();message("Positionen zurueckgesetzt.")
        elseif arg=="buffs" then settings.buffs=not settings.buffs;update();message(settings.buffs and "Buffs an." or "Buffs aus.")
        elseif arg=="skills" then settings.skills=not settings.skills;update();message(settings.skills and "Skills an." or "Skills aus.")
        elseif arg=="crux" then settings.crux=not settings.crux;update();message(settings.crux and "Crux an." or "Crux aus.")
        elseif arg=="mundus" then settings.mundus=not settings.mundus;update();message(settings.mundus and "Mundus an." or "Mundus aus.")
        else setEdit(not editing) end
    end
end)
