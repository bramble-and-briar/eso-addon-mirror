local HavocBigPack, DL_OVERLAY, DT_HIGH, GetAbilityCastInfo, GetActiveHotbarCategory, HOTBAR_CATEGORY_BACKUP, MOUSE_BUTTON_INDEX_LEFT, TOPLEFT = HavocBigPack, DL_OVERLAY, DT_HIGH, GetAbilityCastInfo, GetActiveHotbarCategory, HOTBAR_CATEGORY_BACKUP, MOUSE_BUTTON_INDEX_LEFT, TOPLEFT
local ipairs, math, string, tonumber, type, unpack = ipairs, math, string, tonumber, type, unpack
local NAME="HavocBigPackSkillTimer"
local em,wm=EVENT_MANAGER,WINDOW_MANAGER
local settings,panels,editing,drag,update
local uses,lastUsed={},nil
local effectPeaks={}
-- ESO Crux effect ID 184220; corroborated by public ESOUI Combat Metronome and LUI Extended effect reports. No third-party implementation or art is used.


local GOLD={.94,.76,.41,1}
local defaults={skillX=420,skillY=260,skills=true,skillScale=100,vertical=true}
local function positive(n) return type(n)=="number" and n>0 end
local function clock() return GetFrameTimeMilliseconds() end
local function pos(control,parent,x,y,w,h)
    control:ClearAnchors();if parent==GuiRoot then HavocBigPack.StableUI.Anchor(control,TOPLEFT,parent,TOPLEFT,x,y) else control:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y) end;control:SetDimensions(w,h)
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
            local channel=id and GetAbilityCastInfo(id,nil,"player")
            if id and channel~=true and not (rec and rec.channeled) then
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
                local key=cat..":"..slot
                if positive(effect) then
                    local full=GetActionSlotEffectDuration and GetActionSlotEffectDuration(slot,cat) or 0
                    if rec and rec.channeled and rec.cast>elapsed then full=rec.cast end
                    if not positive(full) and rec then
                        if rec.channeled and rec.cast>elapsed then full=rec.cast else full=rec.duration end
                    end
                    local peak=effectPeaks[key]
                    if not peak or peak.id~=id then peak={id=id,max=effect};effectPeaks[key]=peak end
                    peak.max=math.max(peak.max,effect,positive(full) and full or 0)
                    local fraction=math.max(0,math.min(1,effect/peak.max))
                    local icon=iconFor(slot,cat,id)
                    if type(icon)=="string" and icon~="" then
                        items[#items+1]={icon=icon,main=fmt(effect),second="",id=id,name=GetSlotName(slot,cat),sort=slot+(cat==HOTBAR_CATEGORY_BACKUP and 10 or 0),fraction=fraction}
                    end
                else
                    effectPeaks[key]=nil
                end
            end
        end
    end
    return items,ids
end

local function label(parent,text,r,g,b)
    local l=wm:CreateControl(nil,parent,CT_LABEL)
    l:SetFont("ZoFontGameBold");l:SetText(text or "");l:SetColor(r,g,b,1)
    l:SetHorizontalAlignment(TEXT_ALIGN_CENTER);l:SetVerticalAlignment(TEXT_ALIGN_CENTER);l:SetMouseEnabled(false)
    return l
end
local function frame(parent)
    local c=wm:CreateControl(nil,parent,CT_BACKDROP)
    c:SetCenterColor(.13,.025,.035,.80);c:SetEdgeTexture("",1,1,1,0);c:SetEdgeColor(unpack(GOLD));c:SetMouseEnabled(false)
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
    local cell={bg=bg,icon=icon,main=main,second=second}
    if panel.key=="skill" then
        local function sweepPart()
            local bar=frame(bg)
            bar:SetEdgeColor(0,0,0,0);bar:SetDrawTier(DT_MEDIUM);bar:SetDrawLayer(DL_OVERLAY);bar:SetDrawLevel(2)
            bar:SetHidden(true);return bar
        end
        cell.fill=sweepPart();cell.sweep=sweepPart()
        main:SetDrawTier(DT_HIGH);main:SetDrawLayer(DL_OVERLAY);main:SetDrawLevel(5)
    end
    return cell
end
local function placePanel(panel,w,h)
    local x,y=settings[panel.key.."X"],settings[panel.key.."Y"]
    x=math.max(0,math.min(tonumber(x) or 0,math.max(0,HavocBigPack.StableUI.Width()-w)))
    y=math.max(0,math.min(tonumber(y) or 0,math.max(0,HavocBigPack.StableUI.Height()-h)))
    settings[panel.key.."X"],settings[panel.key.."Y"]=x,y
    pos(panel.win,GuiRoot,x,y,w,h)
end
local function stopDrag() drag=nil;em:UnregisterForUpdate(NAME.."Drag") end
local function mouse()
    if GetUIMousePosition then return HavocBigPack.StableUI.Mouse() end
    if wm.GetMousePosition then return wm:GetMousePosition() end
end
local function startDrag(panel,_,key)
    if not editing or key~=MOUSE_BUTTON_INDEX_LEFT then return end
    stopDrag()
    local x,y=mouse();if not x or not y then return end
    drag={panel=panel,x=x,y=y,left=HavocBigPack.StableUI.Left(panel.win),top=HavocBigPack.StableUI.Top(panel.win)}
    em:RegisterForUpdate(NAME.."Drag",16,function()
        if not drag or not editing or not hud() or IsInGamepadPreferredMode() then stopDrag();return end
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
    p.win=HavocBigPack.StableUI.Create(wm,NAME..key)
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
    local vertical=settings.vertical~=false
    local stepY=48
    if vertical and #items>0 then
        scale=math.min(scale,math.max(.25,HavocBigPack.StableUI.Height()/(stepY*#items)))
    end
    local cols=vertical and 1 or math.max(1,math.min(8,math.floor(HavocBigPack.StableUI.Width()/(56*scale))))
    local columns=math.min(cols,math.max(1,#items))
    local width=columns*56*scale
    local rows=math.max(1,math.ceil(#items/cols))
    local shift=0
    placePanel(panel,width,rows*stepY*scale+shift)
    local headerWidth=math.max(220,width)
    pos(panel.header,panel.win,0,-26,headerWidth,23)
    pos(panel.name,panel.header,0,0,headerWidth-58,23)
    panel.name:SetText(panel.title.."  "..percent.."%")
    panel.header:SetHidden(not editing);panel.header:SetMouseEnabled(editing)
    pos(panel.minus,panel.win,headerWidth-56,-26,27,23);pos(panel.plus,panel.win,headerWidth-28,-26,27,23)
    for _,button in ipairs({panel.minus,panel.plus}) do button:SetHidden(not editing);button:SetMouseEnabled(editing) end
    local font="$(BOLD_FONT)|"..math.floor(16*scale+.5).."|soft-shadow-thick"
    for i,item in ipairs(items) do
        local c=panel.cells[i]
        if not c then c=newCell(panel);panel.cells[i]=c end
        local x,y=((i-1)%cols)*56*scale,math.floor((i-1)/cols)*stepY*scale+shift
        pos(c.bg,panel.win,x,y,50*scale,45*scale)
        if panel.key=="skill" then
            pos(c.main,panel.win,x,y,50*scale,45*scale)
            local fraction=item.fraction or 0
            local innerW,innerH=46*scale,41*scale
            local top=innerH*(1-fraction)
            local visibleFill=fraction>0
            c.fill:SetHidden(not visibleFill);c.sweep:SetHidden(not visibleFill)
            if visibleFill then
                pos(c.fill,c.bg,2*scale,2*scale+top,innerW,math.max(1,innerH-top))
                pos(c.sweep,c.bg,2*scale,2*scale+math.min(top,innerH-1),innerW,math.max(1,2*scale))
                c.fill:SetCenterColor(.70,.06,.09,.43);c.sweep:SetCenterColor(.95,.76,.39,1)
            end
        else
            pos(c.main,panel.win,x,y+44*scale,50*scale,21*scale)
        end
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
    local nextEdit=settings.skills and HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    if editing and not nextEdit then stopDrag() end
    editing=nextEdit
    if not settings.skills or not hud() then panels.skills.win:SetHidden(true);return end
    local items=skillEntries()
    if editing and #items==0 then
        local icon=GetSlotTexture(3,GetActiveHotbarCategory())
        if icon and icon~="" then items[1]={icon=icon,main="12",second="",fraction=.6} end
    end
    render(panels.skills,items)
end
em:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,function(_,addon)
    if addon~="HavocBigPack" then return end
    em:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    settings=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"SkillTimer",defaults)
    local function init()
        if panels then return end
        panels={skills=newPanel("skill","SKILL-TIMER")}
        panels.skills.header:SetHandler("OnMouseWheel",function(_,delta)if editing then resizePanel(panels.skills,delta>0 and 5 or -5)end end)
        em:RegisterForUpdate(NAME,100,update)
        em:RegisterForEvent(NAME,EVENT_ACTION_SLOT_ABILITY_USED,used)
        em:RegisterForEvent(NAME,EVENT_GLOBAL_MOUSE_UP,function(_,key)if key==MOUSE_BUTTON_INDEX_LEFT then stopDrag()end end)
        em:RegisterForEvent(NAME,EVENT_PLAYER_DEAD,function()uses={};effectPeaks={};lastUsed=nil end)
        update()
    end
    em:RegisterForEvent(NAME,EVENT_PLAYER_ACTIVATED,init)
    SLASH_COMMANDS["/havocbigpacktimer"]=function(arg)
        if arg=="an" then settings.skills=true
        elseif arg=="aus" then settings.skills=false
        elseif arg=="horizontal" then settings.vertical=false
        elseif arg=="vertical" then settings.vertical=true
        elseif arg=="reset" then settings.skillX=defaults.skillX;settings.skillY=defaults.skillY;settings.skillScale=defaults.skillScale
        elseif tonumber(arg) then settings.skillScale=math.max(60,math.min(250,tonumber(arg)))end
        if panels then update()end
    end
end)
