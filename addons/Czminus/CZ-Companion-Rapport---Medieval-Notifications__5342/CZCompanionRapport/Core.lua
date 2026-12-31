CZCompanionRapport={name="CZCompanionRapport",version="1.0.9"}
local A=CZCompanionRapport
local N=A.name
local EM=EVENT_MANAGER
local WM=WINDOW_MANAGER
local ART=N.."/Textures/"
local MAX_SLOTS=4
local MAX_QUEUE=20
local function clamp(x,a,b)return math.max(a,math.min(b,x))end
local function smooth(x)x=clamp(x,0,1);return x*x*(3-2*x)end
local function language()
    local l=A.sv and A.sv.language or "auto"
    if l=="auto" then l=GetCVar("language.2"):lower():match("^zh") and "zh" or "en" end
    return l=="zh" and "zh" or "en"
end
A.language=language
function A.tr(en,zh)return language()=="zh" and zh or en end
local function texture(name,parent,level)
    local c=WM:CreateControl(N..name,parent,CT_TEXTURE)
    c:SetDrawTier(DT_HIGH);c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(level)
    c:SetMouseEnabled(false)
    return c
end
local function init()
    if A.root then return end
    local root=WM:CreateTopLevelWindow(N.."Root")
    root:SetAnchorFill(GuiRoot);root:SetDrawTier(DT_HIGH);root:SetDrawLayer(DL_OVERLAY);root:SetDrawLevel(60)
    root:SetMouseEnabled(false);root:SetHidden(true)
    A.root=root;A.slots={};A.queue={}
    for i=1,MAX_SLOTS do
        local parent=WM:CreateControl(N.."Notification"..i,root,CT_CONTROL)
        parent:SetMouseEnabled(false);parent:SetDrawTier(DT_HIGH);parent:SetDrawLayer(DL_OVERLAY);parent:SetDrawLevel(61)
        parent:SetHidden(true)
        local icon=texture("Icon"..i,parent,63)
        local shadow=texture("TextShadow"..i,parent,61)
        local word=texture("Text"..i,parent,62)
        local number=WM:CreateControl(N.."Amount"..i,parent,CT_LABEL)
        number:SetDrawTier(DT_HIGH);number:SetDrawLayer(DL_OVERLAY);number:SetDrawLevel(62)
        number:SetFont("ZoFontGame");number:SetColor(.92,.86,.68,1);number:SetMouseEnabled(false)
        number:SetHorizontalAlignment(TEXT_ALIGN_RIGHT);number:SetHidden(true)
        A.slots[i]={parent=parent,icon=icon,shadow=shadow,word=word,number=number,index=i}
    end
end
-- The same logical text geometry uses the closest prefiltered raster
-- density. This avoids trying to linearly sample a supersampled 4x glyph
-- with a much smaller on-screen texture (which can lose thin strokes).
function A.textVariant(metric,factor,pixelScale,weight)
    local density=factor*pixelScale
    local i=density<=1.15 and 1 or density<=1.75 and 2 or density<=2.5 and 3 or 4
    return (weight=="bold" and metric.variants or metric.thinVariants)[i]
end
local function geometry(s,kind,delta)
    local _,h=GuiRoot:GetDimensions()
    local factor=clamp(h/1080,.6,1.8)*(A.sv.scale/100)
    local iconSize=42*factor
    local rowHeight=50*factor
    local marginX=A.sv.right*factor
    local marginY=A.sv.top*factor
    local key=language()..(A.sv.wording=="reputation" and "_reputation_" or "_")..kind
    local metric=CZCompanionRapportTextMetrics[key]
    local parent=s.parent
    parent:ClearAnchors()
    parent:SetAnchor(TOPRIGHT,A.root,TOPRIGHT,-marginX,marginY+(s.index-1)*rowHeight)
    parent:SetDimensions(360*factor,rowHeight)
    s.icon:ClearAnchors();s.icon:SetAnchor(RIGHT,parent,RIGHT,0,0)
    s.icon:SetDimensions(iconSize,iconSize)
    s.icon:SetTexture(ART..kind..".dds")
    s.icon:SetTextureCoords(0,1,0,1)
    s.word:ClearAnchors();s.word:SetAnchor(RIGHT,s.icon,LEFT,-16*factor,-1*factor)
    s.word:SetDimensions(metric.width/4*factor,metric.height/4*factor)
    local pixelScale=GetUIGlobalScale()
    if type(pixelScale)~="number" or pixelScale<=0 or pixelScale~=pixelScale then pixelScale=1 end
    local variant=A.textVariant(metric,factor,pixelScale,A.sv.fontWeight)
    local path=ART..variant.file..".dds"
    local u1,u2=2/variant.canvasWidth,(2+variant.width)/variant.canvasWidth
    local v1,v2=2/variant.canvasHeight,(2+variant.height)/variant.canvasHeight
    s.word:SetTexture(path);s.word:SetTextureCoords(u1,u2,v1,v2)
    s.word:SetColor(242/255,240/255,198/255,1)
    -- Color is a vertex tint on pure-white BC3 alpha masks. Keep the
    -- dark shadow independent to avoid block-compression color fringes.
    s.shadow:ClearAnchors();s.shadow:SetAnchor(CENTER,s.word,CENTER,.7*factor,.7*factor)
    s.shadow:SetDimensions(metric.width/4*factor,metric.height/4*factor)
    s.shadow:SetTexture(path);s.shadow:SetTextureCoords(u1,u2,v1,v2)
    s.shadow:SetColor(20/255,17/255,12/255,.72)
    s.number:ClearAnchors();s.number:SetAnchor(RIGHT,s.word,LEFT,-8*factor,0)
    s.number:SetDimensions(82*factor,rowHeight);s.number:SetScale(factor)
    s.number:SetText(delta and string.format("%+d",delta) or "");s.number:SetHidden(not A.sv.showAmount or delta==nil)
end
local function start(s,entry,t)
    s.entry=entry
    s.started=t;s.duration=A.sv.duration
    local kind=entry.kind
    geometry(s,kind,entry.delta)
    s.parent:SetAlpha(.01);s.parent:SetHidden(false)
end
function A.clear()
    if not A.root then return end
    A.queue={}
    for _,s in ipairs(A.slots) do s.entry=nil;s.parent:SetHidden(true) end
    A.root:SetHandler("OnUpdate",nil);A.root:SetHidden(true)
end
function A.tick(_,t)
    -- The same public frame clock starts and advances every toast.
    -- Do not rely on a caller-specific OnUpdate time origin.
    t=GetFrameTimeSeconds()
    local busy=false
    for _,s in ipairs(A.slots) do
        if s.entry then
            local elapsed=math.max(0,t-s.started)
            if elapsed>=s.duration then
                s.entry=nil;s.parent:SetHidden(true)
            else
                -- Smooth opacity only; no pulsating, shaking, or texture-frame swapping.
                local alpha=smooth(elapsed/.20)*(1-smooth((elapsed-s.duration+.46)/.46))
                s.parent:SetAlpha(alpha);busy=true
            end
        end
        if not s.entry and #A.queue>0 then
            start(s,table.remove(A.queue,1),t);busy=true
        end
    end
    if not busy then A.root:SetHandler("OnUpdate",nil);A.root:SetHidden(true) end
end
function A.notify(delta,companionId,preview,direction)
    if type(delta)=="number" then
        if delta==0 or delta~=delta then return false end
        direction=delta>0
    elseif type(direction)~="boolean" then return false end
    if not preview and not A.sv.enabled then return false end
    init()
    local entry={delta=delta,kind=direction and "gain" or "loss",companionId=companionId,preview=preview}
    local now=GetFrameTimeSeconds()
    for _,s in ipairs(A.slots) do
        if not s.entry then
            start(s,entry,now)
            A.root:SetHidden(false);A.root:SetHandler("OnUpdate",A.tick)
            return true,entry
        end
    end
    if #A.queue>=MAX_QUEUE then table.remove(A.queue,1) end
    A.queue[#A.queue+1]=entry
    return true,entry
end
-- The engine event and native loot-history callback can arrive in either
-- order. Consolidate both while preserving the true signed numerical delta.
-- A native toast is suppressed only if the custom notification was accepted.
local RECENT_WINDOW=2
local POLL_NAME=N.."RapportValue"
local recent={}
A.diagnostics={event=0,native=0,entry=0,poll=0,shown=0,dedup=0,errors=0}
local function validNumber(x)return type(x)=="number" and x==x and x~=math.huge and x~=-math.huge end
local function activeValue()
    if not HasActiveCompanion() then return nil end
    local id,value=GetActiveCompanionDefId(),GetActiveCompanionRapport()
    if not validNumber(id) or id<=0 or not validNumber(value) then return nil end
    return id,value
end
local function remember(id,value,now)
    local activeId=activeValue()
    if id==activeId then
        A.baselineId=id;A.baselineValue=value
        A.lastObservedAt=now;A.pollCandidate=nil;A.seedUntil=nil
    end
end
local function registerRecord(record)
    recent[#recent+1]=record
    if #recent>24 then table.remove(recent,1) end
end
local function tryNotify(delta,id,direction)
    if not A.sv.enabled then return false end
    -- This boundary intentionally fails open: a third-party UI conflict
    -- must never hide the game's real notification when our own drawing fails.
    local ok,accepted,entry=pcall(A.notify,delta,id,false,direction)
    if not ok then
        A.diagnostics.errors=A.diagnostics.errors+1
        A.diagnostics.lastError=tostring(accepted)
        A.clear()
        return false
    end
    if accepted then A.diagnostics.shown=A.diagnostics.shown+1 end
    return accepted==true,entry
end
local function matchChange(id,old,new,source,now)
    for i=#recent,1,-1 do
        local r=recent[i]
        if now-r.at>RECENT_WINDOW then break end
        if r.id==id then
            -- Match only the most recent transition for this companion. Do
            -- not swallow a later legitimate gain after a real intervening loss.
            if r.old==old and r.new==new then
                return r
            end
            -- The native entry can lack numbers; match one direction-only
            -- observation to its subsequently arriving exact event once.
            if r.old==nil and r.new==nil and r.direction==(new>old) and source~="entry" then
                r.old=old;r.new=new
                if r.entry then
                    r.entry.delta=new-old
                    for _,slot in ipairs(A.slots) do
                        if slot.entry==r.entry then
                            slot.number:SetText(string.format("%+d",r.entry.delta))
                            slot.number:SetHidden(not A.sv.showAmount)
                        end
                    end
                end
                return r
            end
            break
        end
    end
end
function A.dispatchRapport(id,old,new,source)
    A.diagnostics[source]=A.diagnostics[source]+1
    if not validNumber(id) or id<=0 or not validNumber(old) or not validNumber(new) or old==new then return false end
    local now=GetFrameTimeSeconds()
    remember(id,new,now)
    if not A.sv.enabled then return false end
    local matched=matchChange(id,old,new,source,now)
    if matched then
        A.diagnostics.dedup=A.diagnostics.dedup+1
        -- If the first path failed, retry when the native method runs; do
        -- not suppress the native presentation on a failed custom render.
        if not matched.shown then matched.shown,matched.entry=tryNotify(new-old,id,new>old) end
        return matched.shown
    end
    local accepted,entry=tryNotify(new-old,id,new>old)
    registerRecord({id=id,old=old,new=new,direction=new>old,at=now,shown=accepted,entry=entry})
    return accepted
end
function A.onRapport(_,id,old,new,adjustmentAmountType)
    A.dispatchRapport(id,old,new,"event")
end
function A.onNativeRapport(_,id,old,new,adjustmentAmountType)
    local accepted=A.dispatchRapport(id,old,new,"native")
    return accepted and A.sv.replaceNative
end
function A.onNativeEntry(_,id,isIncrease,adjustmentAmountType)
    A.diagnostics.entry=A.diagnostics.entry+1
    if not A.sv.enabled or not validNumber(id) or id<=0 or type(isIncrease)~="boolean" then return false end
    local now=GetFrameTimeSeconds()
    for i=#recent,1,-1 do
        local r=recent[i]
        if now-r.at>RECENT_WINDOW then break end
        if r.id==id then
            if r.direction==isIncrease and r.shown and not r.entryMatched then
                r.entryMatched=true
                return A.sv.replaceNative
            end
            -- Native OnCompanionRapportUpdate already attempted to draw and
            -- failed. Do not suppress native even if the entry hook can run.
            if r.direction==isIncrease and not r.shown then return false end
            break
        end
    end
    -- Other supported native UI paths may directly add the entry without
    -- the exact previous/current values. Show the correct sign, and hide
    -- the numerical suffix instead of inventing an amount from its enum.
    local accepted,entry=tryNotify(nil,id,isIncrease)
    if accepted then
        registerRecord({id=id,direction=isIncrease,at=now,shown=true,entryMatched=true,entry=entry})
    end
    return accepted and A.sv.replaceNative
end
-- Authoritative fallback for clients where another UI addon prevents the
-- native notification path from running: observe the actual public companion
-- rapport value at low frequency. Baseline is per companion, seeded silently,
-- reset on activation/deactivation and never compared across companions.
function A.seedRapport()
    local id,v=activeValue()
    A.baselineId=id;A.baselineValue=v;A.pollCandidate=nil;A.lastObservedAt=GetFrameTimeSeconds();A.seedUntil=A.lastObservedAt+1.5
end
function A.pollRapport()
    local id,v=activeValue()
    local now=GetFrameTimeSeconds()
    if not id or id~=A.baselineId or A.baselineValue==nil or not A.sv.enabled or (A.seedUntil and now<A.seedUntil) then
        A.baselineId=id;A.baselineValue=v;A.pollCandidate=nil
        return
    end
    if v==A.baselineValue then A.pollCandidate=nil;return end
    -- Direct callbacks normally win. Two consistent reads prevent transient
    -- stale API values just after an engine event from looking like a loss.
    if now-(A.lastObservedAt or 0)<.75 then return end
    if A.pollCandidate~=v then A.pollCandidate=v;return end
    A.dispatchRapport(id,A.baselineValue,v,"poll")
end
function A.startTracking()
    A.seedRapport()
    EM:UnregisterForUpdate(POLL_NAME)
    EM:RegisterForUpdate(POLL_NAME,500,A.pollRapport)
end
function A.stopTracking()
    EM:UnregisterForUpdate(POLL_NAME)
    A.baselineId=nil;A.baselineValue=nil;A.pollCandidate=nil;A.seedUntil=nil
    recent={}
    A.clear()
end
function A.status()
    local id,v=activeValue()
    local d=A.diagnostics
    local status=string.format("CZ Rapport %s | enabled=%s replace=%s | companion=%s rapport=%s | event=%d native=%d entry=%d poll=%d shown=%d dedup=%d errors=%d",A.version,tostring(A.sv.enabled),tostring(A.sv.replaceNative),tostring(id),tostring(v),d.event,d.native,d.entry,d.poll,d.shown,d.dedup,d.errors)
    if d.lastError then status=status.." | "..d.lastError end
    d.lastStatus=status
    if type(d)=="table" and type(_G.d)=="function" then _G.d(status) end
    return status
end
function A.preview(which)
    A.clear()
    if which=="gain" then A.notify(25,nil,true)
    elseif which=="loss" then A.notify(-10,nil,true)
    else A.notify(25,nil,true);A.notify(-10,nil,true) end
end
local defaults={enabled=true,replaceNative=true,language="auto",scale=80,scaleDefaultRevision=0,right=28,top=24,duration=3.3,showAmount=false,wording="rapport",fontWeight="thin"}
local function loaded(_,name)
    if name~=N then return end
    EM:UnregisterForEvent(N,EVENT_ADD_ON_LOADED)
    A.sv=ZO_SavedVars:NewAccountWide("CZCompanionRapport_Saved",1,nil,defaults)
    -- Migrate the old factory default only; previously chosen sizes remain.
    if A.sv.scaleDefaultRevision~=1 then
        if A.sv.scale==100 then A.sv.scale=80 end
        A.sv.scaleDefaultRevision=1
    end
    A.sv.scale=clamp(tonumber(A.sv.scale) or 80,60,160)
    if A.sv.wording~="reputation" then A.sv.wording="rapport" end
    if A.sv.fontWeight~="bold" then A.sv.fontWeight="thin" end
    A.sv.right=clamp(tonumber(A.sv.right) or 28,0,600)
    A.sv.top=clamp(tonumber(A.sv.top) or 24,0,600)
    A.sv.duration=clamp(tonumber(A.sv.duration) or 3.3,1.5,8)
    init()
    -- Intercept the exact native callback (full delta) as well as the raw
    -- event. The direct-entry hook is a fail-open fallback for other native
    -- callers. Replacing native text is conditional on custom acceptance.
    if type(ZO_LootHistory_Shared)=="table" then
        if type(ZO_LootHistory_Shared.OnCompanionRapportUpdate)=="function" then
            ZO_PreHook(ZO_LootHistory_Shared,"OnCompanionRapportUpdate",A.onNativeRapport)
        end
        if type(ZO_LootHistory_Shared.AddCompanionRapportEntry)=="function" then
            ZO_PreHook(ZO_LootHistory_Shared,"AddCompanionRapportEntry",A.onNativeEntry)
        end
    end
    EM:RegisterForEvent(N,EVENT_COMPANION_RAPPORT_UPDATE,A.onRapport)
    EM:RegisterForEvent(N,EVENT_PLAYER_ACTIVATED,A.startTracking)
    EM:RegisterForEvent(N,EVENT_PLAYER_DEACTIVATED,A.stopTracking)
    EM:RegisterForEvent(N,EVENT_COMPANION_ACTIVATED,A.seedRapport)
    EM:RegisterForEvent(N,EVENT_COMPANION_DEACTIVATED,A.seedRapport)
    A.startTracking()
    A.initSettings(defaults)
    local function slash(arg)
        arg=string.lower(arg or "")
        if arg=="gain" then A.preview("gain")
        elseif arg=="loss" then A.preview("loss")
        elseif arg=="status" then A.status()
        elseif arg=="off" then A.sv.enabled=false;A.clear();A.seedRapport()
        elseif arg=="on" then A.sv.enabled=true;A.seedRapport()
        else A.preview() end
    end
    SLASH_COMMANDS["/czrapport"]=slash
end
EM:RegisterForEvent(N,EVENT_ADD_ON_LOADED,loaded)
