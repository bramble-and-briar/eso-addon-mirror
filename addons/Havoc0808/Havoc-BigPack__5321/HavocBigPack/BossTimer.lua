local HavocBigPack = HavocBigPack
-- Havoc BigPack: local, estimated boss respawn timers. No server spawn information.
local ADDON, NAME = "HavocBigPack", "HavocBigPackBossTimer"
local EM, WM = EVENT_MANAGER, WINDOW_MANAGER
local cfg, win, title, grip, drag
local records, recognised, rows = {}, {}, {}
local zone, active, registered
local SECONDS, KEEP, LIMIT = 300, 720, 10
local GOLD, RED, GREEN = {.94,.76,.39,1}, {1,.42,.33,1}, {.48,.9,.52,1}
local defaults = {enabled=true,x=100,y=250}
-- Public dungeon names explicitly checked in German/English, including its group event.
local names = {
    "Flachzahn","Flat Tooth","Kathner der Gerissene","Kathner the Cunning",
    "Lotsin Ostrala","Pilot Ostrala","Povaren Einauge","Povaren One-Eye",
    "Yiralai die Verruchte","Yiralai the Wicked","Starkkralle der Alte","Old Strongclaw",
    "Rokut der Zermalmer","Rokut the Mauler","Reja Laransdottir","Viro Rothand","Viro Redhands"
}
local known = {}
local function clean(raw)
    if type(raw)~="string" or raw=="" then return "" end
    return zo_strformat(SI_UNIT_NAME,raw):gsub("%^.*$","")
end
for _,name in ipairs(names) do known[name:lower()]=true end
local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function clear()
    records,recognised={},{}
end
local function currentZone()
    local id=GetUnitWorldPosition("player")
    if id~=zone then clear();zone=id end
    return id and id~=0
end
local function hud()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end
local function editing()
    return cfg.enabled and HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
end
local function markDeath(raw,id)
    if not cfg.enabled or not active or not currentZone() then return end
    local name=clean(raw);local k=name:lower()
    if name=="" or not (known[k] or recognised[k]) then return end
    local now=GetFrameTimeSeconds()
    local old=records[k]
    -- ESO may emit DIED, DIED_XP, KILLING_BLOW and a reticle death for one kill.
    if old and old.deadAt and (now-old.deadAt<8 or (id and id~=0 and id==old.id and now-old.deadAt<SECONDS)) then return end
    records[k]={name=name,deadAt=now,id=id,seenAt=now}
end
local function observe(tag,explicitBoss)
    if not cfg.enabled or not active or not currentZone() or not DoesUnitExist(tag) then return end
    if IsUnitPlayer(tag) then return end
    local name=clean(GetUnitName(tag)); local k=name:lower()
    if name=="" then return end
    if explicitBoss or known[k] or recognised[k] or (IsUnitAttackable(tag) and GetUnitDifficulty(tag)==MONSTER_DIFFICULTY_DEADLY) then
        recognised[k]=true
        if not IsUnitDead(tag) then
            local old=records[k]
            if old and old.deadAt then records[k]={name=name,seenAt=GetFrameTimeSeconds(),alive=true} end
        elseif records[k] and records[k].alive then
            markDeath(name)
        end
    end
end
local function combat(_,result,isError,abilityName,abilityGraphic,slotType,sourceName,sourceType,targetName,targetType,hitValue,powerType,damageType,log,sourceId,targetId)
    if isError then return end
    if result~=ACTION_RESULT_DIED and result~=ACTION_RESULT_DIED_XP and result~=ACTION_RESULT_KILLING_BLOW then return end
    if targetType==COMBAT_UNIT_TYPE_PLAYER or targetType==COMBAT_UNIT_TYPE_GROUP or targetType==COMBAT_UNIT_TYPE_PLAYER_COMPANION or targetType==COMBAT_UNIT_TYPE_PLAYER_PET or targetType==COMBAT_UNIT_TYPE_TARGET_DUMMY then return end
    markDeath(targetName,targetId)
end
local function rect(c,p,x,y,w,h)
    c:ClearAnchors()
    if p==GuiRoot then HavocBigPack.StableUI.Anchor(c,TOPLEFT,p,TOPLEFT,x,y)
    else c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y) end
    c:SetDimensions(w,h)
end
local function label(parent,col,align)
    local c=WM:CreateControl(nil,parent,CT_LABEL)
    c:SetFont("ZoFontGame");c:SetColor(unpack(col));c:SetMouseEnabled(false)
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER);c:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(3)
    return c
end
local function frame(parent,body)
    local c=WM:CreateControl(nil,parent,CT_BACKDROP)
    c:SetCenterColor(unpack(body));c:SetEdgeTexture("",1,1,1,0);c:SetEdgeColor(unpack(GOLD));c:SetMouseEnabled(false)
    return c
end
local function stopDrag() drag=nil;EM:UnregisterForUpdate(NAME.."Drag") end
local function layout(height)
    local w=310
    cfg.x=math.max(0,math.min(tonumber(cfg.x) or defaults.x,math.max(0,HavocBigPack.StableUI.Width()-w)))
    cfg.y=math.max(0,math.min(tonumber(cfg.y) or defaults.y,math.max(0,HavocBigPack.StableUI.Height()-height)))
    rect(win,GuiRoot,cfg.x,cfg.y,w,height)
end
local function create()
    win=HavocBigPack.StableUI.Create(WM,NAME)
    win:SetHidden(true);win:SetMouseEnabled(false);win:SetDrawLayer(DL_OVERLAY)
    local bg=frame(win,{.07,.014,.02,.9});bg:SetAnchorFill(win)
    grip=frame(win,{.14,.026,.032,.96});rect(grip,win,0,0,310,25)
    title=label(grip,GOLD,TEXT_ALIGN_CENTER);title:SetAnchorFill(grip)
    for i=1,LIMIT do
        local row=WM:CreateControl(nil,win,CT_CONTROL)
        rect(row,win,5,25+(i-1)*23,300,23)
        local left=label(row,GOLD);rect(left,row,2,0,192,23);left:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        local right=label(row,RED,TEXT_ALIGN_RIGHT);rect(right,row,196,0,102,23)
        rows[i]={row=row,left=left,right=right}
        row:SetHidden(true)
    end
    grip:SetHandler("OnMouseDown",function(_,button)
        if button~=MOUSE_BUTTON_INDEX_LEFT or not editing() then return end
        local x,y=HavocBigPack.StableUI.Mouse()
        drag={dx=x-HavocBigPack.StableUI.Left(win),dy=y-HavocBigPack.StableUI.Top(win)}
        EM:RegisterForUpdate(NAME.."Drag",16,function()
            if not drag or not editing() then stopDrag();return end
            local mx,my=HavocBigPack.StableUI.Mouse();cfg.x,cfg.y=mx-drag.dx,my-drag.dy;layout(win:GetHeight())
        end)
    end)
    grip:SetHandler("OnMouseUp",function(_,button)if button==MOUSE_BUTTON_INDEX_LEFT then stopDrag()end end)
end
local function update()
    if not cfg.enabled or not active or not hud() or not currentZone() then win:SetHidden(true);stopDrag();return end
    local edit=editing()
    if not edit then stopDrag() end
    local now=GetFrameTimeSeconds()
    local list={}
    for k,item in pairs(records) do
        if now-item.seenAt>KEEP then records[k]=nil
        else
            local left=item.deadAt and math.max(0,math.ceil(SECONDS-(now-item.deadAt))) or 0
            list[#list+1]={item=item,left=left,key=k}
        end
    end
    table.sort(list,function(a,b)
        if (a.left>0)~=(b.left>0) then return a.left>0 end
        if a.left~=b.left then return a.left<b.left end
        return a.key<b.key
    end)
    if #list==0 and edit then list[1]={item={name=tr("Beispiel-Boss","Example boss")},left=183} end
    local n=math.min(#list,LIMIT)
    win:SetHidden(n==0)
    if n==0 then return end
    layout(29+n*23);grip:SetMouseEnabled(edit)
    title:SetText(tr("BOSS-RESPAWN (ca.)","BOSS RESPAWN (est.)"))
    for i,row in ipairs(rows) do
        local entry=list[i]
        row.row:SetHidden(entry==nil)
        if entry then
            row.left:SetText(entry.item.name)
            if entry.left>0 then
                row.right:SetColor(unpack(RED));row.right:SetText(string.format("~ %02d:%02d",math.floor(entry.left/60),entry.left%60))
            else
                row.right:SetColor(unpack(GREEN));row.right:SetText(entry.item.alive and tr("lebt (gesehen)","seen alive") or tr("vermutlich da","likely up"))
            end
        end
    end
end
local function reticle() observe("reticleover",false) end
local function bosses() for i=1,6 do observe("boss"..i,true) end end
local function eventDeath(_,tag,dead)
    if not dead then return end
    if tag=="reticleover" then
        local name=GetUnitName(tag);observe(tag,false);markDeath(name)
    elseif tag and tag:match("^boss%d+$") then
        local name=GetUnitName(tag);observe(tag,true);markDeath(name)
    end
end
local function activate()
    clear();zone=GetUnitWorldPosition("player");active=true;reticle();bosses();update()
end
local function deactivate()
    active=false;clear();zone=nil;win:SetHidden(true);stopDrag()
end
local function configure(enabled)
    cfg.enabled=enabled
    if enabled and not registered then
        registered=true;active=true;zone=GetUnitWorldPosition("player");clear()
        for i,result in ipairs({ACTION_RESULT_DIED,ACTION_RESULT_DIED_XP,ACTION_RESULT_KILLING_BLOW}) do
            local ns=NAME.."Combat"..i
            EM:RegisterForEvent(ns,EVENT_COMBAT_EVENT,combat)
            EM:AddFilterForEvent(ns,EVENT_COMBAT_EVENT,REGISTER_FILTER_COMBAT_RESULT,result)
        end
        EM:RegisterForEvent(NAME.."Reticle",EVENT_RETICLE_TARGET_CHANGED,reticle)
        EM:RegisterForEvent(NAME.."Bosses",EVENT_BOSSES_CHANGED,bosses)
        EM:RegisterForEvent(NAME.."Death",EVENT_UNIT_DEATH_STATE_CHANGED,eventDeath)
        EM:RegisterForEvent(NAME.."Activate",EVENT_PLAYER_ACTIVATED,activate)
        EM:RegisterForEvent(NAME.."Deactivate",EVENT_PLAYER_DEACTIVATED,deactivate)
        EM:RegisterForEvent(NAME.."Mouse",EVENT_GLOBAL_MOUSE_UP,function(_,button)if button==MOUSE_BUTTON_INDEX_LEFT then stopDrag()end end)
        EM:RegisterForUpdate(NAME.."Tick",500,update)
        reticle();bosses();update()
    elseif not enabled and registered then
        registered=false
        for i=1,3 do EM:UnregisterForEvent(NAME.."Combat"..i,EVENT_COMBAT_EVENT) end
        for _,pair in ipairs({{"Reticle",EVENT_RETICLE_TARGET_CHANGED},{"Bosses",EVENT_BOSSES_CHANGED},{"Death",EVENT_UNIT_DEATH_STATE_CHANGED},{"Activate",EVENT_PLAYER_ACTIVATED},{"Deactivate",EVENT_PLAYER_DEACTIVATED},{"Mouse",EVENT_GLOBAL_MOUSE_UP}}) do EM:UnregisterForEvent(NAME..pair[1],pair[2]) end
        EM:UnregisterForUpdate(NAME.."Tick");deactivate()
    elseif not enabled then win:SetHidden(true) end
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(NAME,EVENT_ADD_ON_LOADED)
    cfg=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"BossTimer",defaults)
    create();configure(cfg.enabled~=false)
    SLASH_COMMANDS["/havocbosstimer"]=function(arg)
        arg=(arg or ""):lower()
        if arg=="aus" or arg=="off" then configure(false)
        elseif arg=="an" or arg=="on" then configure(true)
        elseif arg=="reset" then cfg.x,cfg.y=defaults.x,defaults.y;update()
        else configure(true);SetGameCameraUIMode(true);update() end
    end
end
EM:RegisterForEvent(NAME,EVENT_ADD_ON_LOADED,loaded)
