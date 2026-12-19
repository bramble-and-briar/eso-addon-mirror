local F=FrameSpikeHUD
local M=F.Model
local W,H=560,322
F.defaults={enabled=true,threshold=50,graphMax=100,scale=100,x=.025,y=.18,memory=true,combatOnly=false}
local hud,header,summary,memoryLabel,scaleLabel,locationLabel,hint
local bars,rows={},{}
local lastFrame,lastDraw,lastMemory,previewUntil,combatStart,wasAllowed
local tracking=false
local memoryText="Addon-Speicher: --"
local function safe(fn,...)
    if type(fn)~="function" then return nil end
    local ok,value=pcall(fn,...);if ok then return value end
end
local function clean(s) return tostring(s or ""):gsub("|c%x%x%x%x%x%x",""):gsub("|r",""):sub(1,100) end
local function sceneAllowed()
    if not SCENE_MANAGER then return true end
    local name=SCENE_MANAGER:GetCurrentSceneName()
    return name=="hud" or name=="hudui"
end
function F.IsHUDScene() return sceneAllowed() end
local function label(x,y,w,h,font)
    local c=WINDOW_MANAGER:CreateControl(nil,hud,CT_LABEL)
    c:SetAnchor(TOPLEFT,hud,TOPLEFT,x,y);c:SetDimensions(w,h)
    c:SetFont(font or "ZoFontGamepad22");c:SetColor(.9,.93,.95,1);c:SetMaxLineCount(1)
    return c
end
local function box(x,y,w,h,r,g,b,a)
    local c=WINDOW_MANAGER:CreateControl(nil,hud,CT_BACKDROP)
    c:SetAnchor(TOPLEFT,hud,TOPLEFT,x,y);c:SetDimensions(w,h)
    c:SetCenterColor(r,g,b,a);c:SetEdgeColor(0,0,0,0)
    return c
end
function F.Context(now)
    local ctx={time=clean(safe(GetTimeString)),zone=clean(safe(GetUnitZone,"player")),combat=IsUnitInCombat("player")}
    if ctx.combat and combatStart then ctx.fightMS=math.max(0,now-combatStart) end
    for i=1,6 do
        local tag="boss"..i
        if safe(DoesUnitExist,tag) then ctx.boss=clean(safe(GetUnitName,tag));break end
    end
    -- Only read the current map. Never switch maps to determine a position.
    if type(DoesCurrentMapMatchMapForPlayerLocation)=="function" and DoesCurrentMapMatchMapForPlayerLocation()
        and type(GetMapPlayerPosition)=="function" then
        local ok,x,y,_,shown=pcall(GetMapPlayerPosition,"player")
        if ok and shown and type(x)=="number" and type(y)=="number" and x>0 and y>0 and x<=1 and y<=1 then
            ctx.x,ctx.y=x,y
        end
    end
    return ctx
end
function F.FormatEvent(e,full)
    local c=e.context or {}
    local where=c.zone and c.zone~="" and c.zone or "Gebiet unbekannt"
    local text=string.format("%s  %.0f ms  %s",c.time or "",e.peak,where)
    if full then
        if c.boss and c.boss~="" then text=text.." | "..c.boss end
        text=text..(c.combat and " | Kampf" or " | ausserhalb Kampf")
        if c.fightMS then text=text..string.format(" +%.1f s",c.fightMS/1000) end
        if c.x and c.y then text=text..string.format(" | Karte %.1f / %.1f",c.x*100,c.y*100) end
        text=text..string.format(" | %d auffaellige Frames",e.frames)
    end
    return text
end
function F.ApplyPosition()
    if not hud then return end
    local cfg=F.saved
    local scale=cfg.scale/100
    hud:SetScale(scale)
    -- Anchors are measured in parent space, irrespective of this window's scale.
    hud:ClearAnchors();hud:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,
        math.max(0,math.min(cfg.x*GuiRoot:GetWidth(),GuiRoot:GetWidth()-W*scale)),
        math.max(0,math.min(cfg.y*GuiRoot:GetHeight(),GuiRoot:GetHeight()-H*scale)))
end
local function create()
    hud=WINDOW_MANAGER:CreateTopLevelWindow("FrameSpikeHUDWindow")
    F.window=hud
    hud:SetDimensions(W,H);hud:SetMouseEnabled(false);hud:SetClampedToScreen(true)
    hud:SetDrawLayer(DL_OVERLAY);hud:SetDrawTier(DT_HIGH)
    box(0,0,W,H,.025,.035,.045,.88)
    box(0,0,4,H,.15,.65,.82,1)
    label(16,8,530,28):SetText("FRAME SPIKE HUD  |  LIVE")
    header=label(16,36,530,38,"ZoFontGamepad34")
    summary=label(16,78,530,28)
    box(16,114,500,91,.01,.015,.025,.85)
    -- Reference for 60 FPS; bars display the worst interval in each 300 ms bin.
    F.reference=box(16,190,500,1,.4,.7,.5,.5)
    for i=1,M.size do
        local c=WINDOW_MANAGER:CreateControl(nil,hud,CT_BACKDROP)
        c:SetAnchor(BOTTOMLEFT,hud,TOPLEFT,16+(i-1)*5,205)
        c:SetDimensions(4,1);c:SetCenterColor(.2,.8,.55,1);c:SetEdgeColor(0,0,0,0)
        bars[i]=c
    end
    scaleLabel=label(16,207,530,24,"ZoFontGamepad18")
    for i=1,3 do rows[i]=label(16,232+(i-1)*23,530,24,"ZoFontGamepad18") end
    locationLabel=label(16,302,320,20,"ZoFontGamepad18")
    memoryLabel=label(335,302,210,20,"ZoFontGamepad18")
    memoryLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    hint=label(16,277,530,25,"ZoFontGamepad18");hint:SetColor(1,.85,.35,1);hint:SetHidden(true)
    F.ApplyPosition()
end
function F.Render(now)
    if not hud then return end
    local combat=IsUnitInCombat("player")
    local visible=F.moving or now<(previewUntil or 0)
        or (F.saved.enabled and sceneAllowed() and tracking and (not F.saved.combatOnly or combat))
    hud:SetHidden(not visible)
    if not visible then return end
    local peak,count=M.WindowStats(now)
    local event=M.events[#M.events]
    if F.moving then
        header:SetText("MOVE UI: rechter Stick")
        header:SetColor(1,.85,.35,1)
    elseif not tracking or not sceneAllowed() then
        header:SetText("PAUSE  |  Menue / Laden")
        header:SetColor(.65,.7,.75,1)
    elseif event and now-event.last<3000 then
        header:SetText(string.format("SPIKE: %.0f ms",event.peak))
        header:SetColor(1,.25,.25,1)
    else
        local fps=safe(GetFramerate)
        header:SetText(string.format("%.0f ms  |  %s FPS",M.lastMS,fps and string.format("%.0f",fps) or "--"))
        header:SetColor(.55,.95,.75,1)
    end
    summary:SetText(string.format("Max 30s: %.0f ms | Grenze: %d ms | Ereignisse*: %d",peak,F.saved.threshold,count))
    local max=F.saved.graphMax
    F.reference:ClearAnchors();F.reference:SetAnchor(TOPLEFT,hud,TOPLEFT,16,205-90*math.min(1,16.667/max))
    for i,c in ipairs(bars) do
        local dt=M.Value(i,now)
        c:SetHidden(dt<=0)
        if dt>0 then
            c:SetHeight(math.max(1,90*math.min(1,dt/max)))
            if dt>=F.saved.threshold then c:SetCenterColor(1,.2,.2,1)
            elseif dt>=F.saved.threshold*.66 then c:SetCenterColor(1,.72,.2,1)
            else c:SetCenterColor(.2,.8,.55,1) end
        end
    end
    scaleLabel:SetText(string.format("-30 s  |  Spitzen je 0,3 s  |  jetzt  |  Skala 0-%d ms",max))
    for i,c in ipairs(rows) do
        local e=M.events[#M.events-i+1]
        c:SetText(e and F.FormatEvent(e,false) or (i==1 and "Letzte Spikes: noch keine erfasst" or ""))
    end
    locationLabel:SetText("UI-Frameabstand | *max. 40 Ereignisse")
    memoryLabel:SetHidden(not F.saved.memory)
    if F.saved.memory then
        if not lastMemory or now-lastMemory>=1000 then
            lastMemory=now
            local used=safe(GetTotalUserAddOnMemoryPoolUsageMB)
            memoryText=type(used)=="number" and string.format("Addons: %.1f MB",used) or "Addons: -- MB"
        end
        memoryLabel:SetText(memoryText)
    end
    hint:SetHidden(not F.moving)
    if F.moving then hint:SetText("Kreuz: speichern | Kreis: abbrechen | 3 s Stillstand: speichern") end
end
function F.Preview()
    previewUntil=GetFrameTimeMilliseconds()+10000;F.Render(GetFrameTimeMilliseconds())
end
function F.Pause()
    lastFrame=nil;M.Break()
end
function F.OnUpdate()
    local now=GetFrameTimeMilliseconds()
    local allowed=F.saved.enabled and tracking and not F.moving and sceneAllowed()
        and (not F.saved.combatOnly or IsUnitInCombat("player"))
    if allowed~=wasAllowed then lastDraw=nil;wasAllowed=allowed end
    if allowed then
        if lastFrame then
            local dt=now-lastFrame
            if dt<0 then M.Reset() elseif dt>0 then M.Feed(now,dt,F.Context) end
        end
        lastFrame=now
    else F.Pause() end
    local urgent=M.pending and M.pending.last==now
    if not lastDraw or now-lastDraw>=200 or (urgent and now-lastDraw>=100) then lastDraw=now;F.Render(now) end
end
function F.Clear()
    M.Reset();F.Pause();F.Render(GetFrameTimeMilliseconds())
end
function F.SetEnabled(value)
    if not value and F.moving then F.StopMove(false) end
    F.saved.enabled=value==true;F.Pause();F.Render(GetFrameTimeMilliseconds())
end
function F.SetThreshold(value)
    F.saved.threshold=math.max(25,math.min(250,math.floor(tonumber(value) or 50)))
    M.threshold=F.saved.threshold;F.Pause();F.Preview()
end
function F.EventList()
    local lines={}
    for i=#M.events,math.max(1,#M.events-4),-1 do lines[#lines+1]=F.FormatEvent(M.events[i],true) end
    return #lines>0 and table.concat(lines,"\n") or "Noch keine Spikes in dieser Sitzung."
end
local function init(_,name)
    if name~=F.name then return end
    EVENT_MANAGER:UnregisterForEvent(F.name,EVENT_ADD_ON_LOADED)
    F.saved=ZO_SavedVars:NewAccountWide("FrameSpikeHUDSavedVariables",1,nil,F.defaults)
    for key,value in pairs(F.defaults) do
        if type(F.saved[key])~=type(value) then F.saved[key]=value end
    end
    F.saved.scale=math.max(70,math.min(150,F.saved.scale))
    F.saved.x=math.max(0,math.min(1,F.saved.x));F.saved.y=math.max(0,math.min(1,F.saved.y))
    F.saved.graphMax=math.max(50,math.min(500,F.saved.graphMax))
    F.saved.threshold=math.max(25,math.min(250,F.saved.threshold));M.threshold=F.saved.threshold
    create();F.CreateSettings()
    -- The HUD may be hidden in menus. Its sampler must stay visible so it can
    -- notice returning to gameplay; it draws no pixels and catches no input.
    F.sampler=WINDOW_MANAGER:CreateTopLevelWindow("FrameSpikeHUDSampler")
    F.sampler:SetDimensions(1,1);F.sampler:SetMouseEnabled(false)
    F.sampler:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,0,0)
    F.sampler:SetHidden(false);F.sampler:SetHandler("OnUpdate",F.OnUpdate)
    EVENT_MANAGER:RegisterForEvent(F.name,EVENT_PLAYER_ACTIVATED,function()
        tracking=true;F.Pause();combatStart=IsUnitInCombat("player") and GetFrameTimeMilliseconds() or nil
    end)
    EVENT_MANAGER:RegisterForEvent(F.name,EVENT_PLAYER_DEACTIVATED,function()
        tracking=false;F.Pause();if F.moving then F.StopMove(false) end
    end)
    EVENT_MANAGER:RegisterForEvent(F.name,EVENT_PLAYER_COMBAT_STATE,function(_,inCombat)
        combatStart=inCombat and GetFrameTimeMilliseconds() or nil
        if F.moving and inCombat then F.StopMove(false) end
        if F.saved.combatOnly then F.Pause() end
    end)
    if EVENT_SCREEN_RESIZED then EVENT_MANAGER:RegisterForEvent(F.name,EVENT_SCREEN_RESIZED,F.ApplyPosition) end
    SLASH_COMMANDS["/fsh"]=function(command)
        local cmd=(command or ""):match("^%s*(%S*)"):lower()
        if cmd=="clear" then F.Clear()
        elseif cmd=="move" then F.StartMove()
        elseif cmd=="list" then d("Frame Spike HUD:\n"..F.EventList())
        elseif cmd=="on" then F.SetEnabled(true)
        elseif cmd=="off" then F.SetEnabled(false)
        else F.SetEnabled(not F.saved.enabled) end
    end
end
EVENT_MANAGER:RegisterForEvent(F.name,EVENT_ADD_ON_LOADED,init)
