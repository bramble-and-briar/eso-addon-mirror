-- TCD2. Opt-in, one target dummy, one in-memory report. No SavedVariables.
local T,EM=TamrielChronicleSync,EVENT_MANAGER
local NS=T.name.."Dummy"
local floor,min,max=math.floor,math.min,math.max
local current,report
local function clock() return GetFrameTimeMilliseconds() end
local function safe(f,...)
    if not f then return end
    local ok,a,b,c=pcall(f,...)
    if ok then return a,b,c end
end
local function clean(s)
    if type(s)~="string" then return "" end
    s=s:gsub("|[cC]%x%x%x%x%x%x",""):gsub("|[rR]",""):gsub("%^[a-zA-Z]+",""):gsub("[%c|]"," ")
    if #s>96 then return "" end
    return s
end
local function mark(f,bit)
    if floor(f.flags/bit)%2==0 then f.flags=f.flags+bit end
end
local function bar()
    local cat=safe(GetActiveHotbarCategory)
    if cat and cat==HOTBAR_CATEGORY_PRIMARY then return 1,cat end
    if cat and cat==HOTBAR_CATEGORY_BACKUP then return 2,cat end
    return 0
end
local function release(f)
    current=nil
    for _,event in ipairs(f.events) do EM:UnregisterForEvent(NS,event) end
    EM:UnregisterForUpdate(NS)
end
local function bind(f,event,handler,flag)
    if not event then mark(f,flag) return false end
    local function onEvent(...)
        if f~=current then return end
        local ok=pcall(handler,f,...)
        if not ok then mark(f,flag) end
    end
    local ok,registered=pcall(EM.RegisterForEvent,EM,NS,event,onEvent)
    if not ok or registered==false then mark(f,flag) return false end
    f.events[#f.events+1]=event
    return true
end
local function ability(f,id,name)
    id=id or 0
    local known=f.ids[id]
    if known then return known end
    if #f.skills==200 then mark(f,1) return 0 end
    name=clean(name)
    if name=="" and id>0 then name=clean(safe(GetAbilityName,id,"player")) end
    local index=#f.skills+1
    f.skills[index]={id,name}
    f.ids[id]=index
    return index
end
local function activity(f,ms,kind,key)
    if #f.actions>=2400 then mark(f,2) return end
    f.actions[#f.actions+1]={max(0,ms),8*key+kind}
end
local function use(f,_,slot)
    if slot<3 or slot>8 then return end
    local b,cat=bar()
    local id=safe(GetSlotBoundId,slot,cat)
    if not id or id<=0 then mark(f,4) return end
    local now=clock()
    if not f.start then
        f.opener={now,b,id}
    else
        activity(f,now-f.start,b,ability(f,id))
    end
end
local function swap(f,_,pair)
    if not f.start then return end
    local b=bar()
    if pair and pair==ACTIVE_WEAPON_PAIR_MAIN then b=1
    elseif pair and pair==ACTIVE_WEAPON_PAIR_BACKUP then b=2 end
    if b~=0 and b~=f.bar then
        f.bar=b
        activity(f,clock()-f.start,b+4,0)
    end
end
local function sample(f,ms)
    local idx=floor(ms/2000)+1
    if idx>450 or f.samples[idx] then return end
    local function power(code)
        if not code then return 0 end
        local v,limit,effective=safe(GetUnitPower,"player",code)
        if not v then return 0 end
        if code==COMBAT_MECHANIC_FLAGS_ULTIMATE then return min(10000,max(0,floor(v)))+1 end
        limit=effective and effective>0 and effective or limit
        if not limit or limit<=0 then return 0 end
        return min(100,max(0,floor(100*v/limit+0.5)))+1
    end
    f.samples[idx]={power(COMBAT_MECHANIC_FLAGS_HEALTH),power(COMBAT_MECHANIC_FLAGS_MAGICKA),
                    power(COMBAT_MECHANIC_FLAGS_STAMINA),power(COMBAT_MECHANIC_FLAGS_ULTIMATE)}
end
-- Each effect is the union of observed intervals, even when stacks overlap.
-- Never extend timers past the last damage event or a reported expiration.
local function effects(f,ms)
    local now=ms or clock()-f.start
    local reticle=clean(safe(GetUnitName,"reticleover"))
    if reticle~="" and reticle==f.name and not safe(IsUnitPlayer,"reticleover") then
        local hp,limit,eff=safe(GetUnitPower,"reticleover",COMBAT_MECHANIC_FLAGS_HEALTH)
        if hp then
            if (eff or 0)>0 then limit=eff end
            if (limit or 0)>0 then
                f.hp=limit
                if hp==0 then f.dead=true end
            end
        end
    end
    sample(f,now)
end
local function track(f,at,gained,side,slot,ending,id,name)
    if not id or id<=0 then return end
    local key=side..":"..id
    local row=f.fx[key]
    if not row then
        if not gained then return end
        if #f.fxRows>=100 then mark(f,8) return end
        row={key=ability(f,id,name)*2+side,instances={},elapsed=0,last=0,peak=0}
        f.fx[key]=row
        f.fxRows[#f.fxRows+1]=row
    end
    local untilAt=0
    for n,v in pairs(row.instances) do
        untilAt=max(untilAt,v)
        if v<=at then row.instances[n]=nil end
    end
    row.elapsed=row.elapsed+max(0,min(at,untilAt)-row.last)
    row.last=at
    local expiry=at
    if gained then
        local left=ending and ending>0 and ending-GetFrameTimeSeconds()
        expiry=left and at+max(0,floor(left*1000+0.5)) or 900000
    end
    row.instances[slot or 0]=gained and expiry or nil
    row.peak=0
    for _,v in pairs(row.instances) do row.peak=max(row.peak,v) end
end
-- TCD2, one bit per damage status. Damage and hidden debuff IDs can
-- describe the same status. A tick alone never starts a duration.
local statusBit={
    [18084]=1,[21929]=2,[148801]=4,[21481]=8,[95136]=8,
    [21487]=16,[95134]=16,[21925]=32,[178127]=32,
    [148800]=64,[178123]=64,[148797]=128,[178118]=128,
}
local function status(f,at,id,key,gain,ttl)
    local bit=statusBit[id]
    if not bit or at<0 then return end
    local prev=f.open[key]
    if prev then
        if not prev[2] and gain then
            -- Missing end: a new gain alone cannot prove continuity.
            f.uncertain=true
            prev[2]=prev[1]
        else
            prev[2]=min(prev[2] or at,at)
        end
        f.open[key]=nil
    end
    if not gain then return end
    if floor(f.seen/bit)%2==0 then f.seen=f.seen+bit end
    if #f.spans>=4096 then f.uncertain=true return end
    local span={at,ttl and at+ttl or nil,bit}
    f.spans[#f.spans+1]=span
    f.open[key]=span
end
-- Sweep all start/end boundaries once after combat. Save only the time
-- spent in each combination. Multiple stacks and reporting channels
-- share one bit, and expiry cannot add time after the last damage event.
local function combinations(f)
    local edges,totals,active={},{},{}
    for _,span in ipairs(f.spans) do
        local a,b,bit=span[1],span[2],span[3]
        if a<f.last then
            if not b then f.uncertain=true
            elseif b>a then
                edges[#edges+1]={a,bit,1}
                edges[#edges+1]={min(b,f.last),bit,-1}
            end
        end
    end
    table.sort(edges,function(a,b) return a[1]<b[1] end)
    local last,mask=0,0
    for _,edge in ipairs(edges) do
        local at,bit= edge[1],edge[2]
        if at>last and mask~=0 then totals[mask]=(totals[mask] or 0)+(at-last) end
        last=at
        local count=active[bit] or 0
        if count==0 then mask=mask+bit end
        count=count+edge[3]
        if count==0 then mask=mask-bit end
        active[bit]=count
    end
    return totals
end
local function change(f,_,what,slot,name,tag,_,ending,_,_,_,kind,_,_,_,unit,id,source)
    if not f.start then return end
    local side
    if tag=="player" and kind==BUFF_EFFECT_TYPE_BUFF then side=0
    elseif unit==f.target and kind==BUFF_EFFECT_TYPE_DEBUFF then side=1
    else return end
    if what~=EFFECT_RESULT_GAINED and what~=EFFECT_RESULT_UPDATED and what~=EFFECT_RESULT_FADED then return end
    local at,gain=clock()-f.start,what~=EFFECT_RESULT_FADED
    if side==1 and statusBit[id] then
        local ttl=ending and ending>0 and max(0,floor((ending-GetFrameTimeSeconds())*1000+0.5)) or nil
        status(f,at,id,"e"..id..":"..(slot or 0),gain,ttl)
    end
    track(f,at,gain,side,slot,ending,id,name)
end
local function buffs(f)
    local count=safe(GetNumBuffs,"player")
    if not count or not GetUnitBuffInfo then mark(f,8) return end
    if count>100 then mark(f,8) end
    for i=1,min(count,100) do
        local name,_,ending,slot,_,_,_,kind,_,_,id=GetUnitBuffInfo("player",i)
        if kind==BUFF_EFFECT_TYPE_BUFF then track(f,0,true,0,slot,ending,id,name) end
    end
end
-- Freeze the effect durations *at the last hit*, not at the later timeout.
local function freeze(f,ms)
    for _,row in ipairs(f.fxRows) do
        row.atHit=row.elapsed+max(0,min(ms,row.peak)-row.last)
    end
end
local function hit(f,_,result,err,name,_,slot,_,src,target,dst,value,_,_,_,sourceId,unit,id,overflow)
    if err then return end
    if f.start and unit==f.target and (result==ACTION_RESULT_DIED or result==ACTION_RESULT_KILLING_BLOW) then
        f.dead=true
        return
    end
    -- Hidden debuffs (chilled, sundered, etc.) may only arrive here.
    if f.start and unit==f.target and statusBit[id] and result and
        (result==ACTION_RESULT_EFFECT_GAINED_DURATION or result==ACTION_RESULT_EFFECT_GAINED or result==ACTION_RESULT_EFFECT_FADED) then
        -- Only duration events carry a usable duration in milliseconds.
        -- For a simple gain require a paired fade, never assume four seconds.
        local ttl=result==ACTION_RESULT_EFFECT_GAINED_DURATION and value and value>=100 and value<=60000 and value or nil
        status(f,clock()-f.start,id,"c"..id..":"..(sourceId or 0),result~=ACTION_RESULT_EFFECT_FADED,ttl)
        return
    end
    local critical=result==ACTION_RESULT_CRITICAL_DAMAGE or result==ACTION_RESULT_DOT_TICK_CRITICAL
    local dot=result==ACTION_RESULT_DOT_TICK or result==ACTION_RESULT_DOT_TICK_CRITICAL
    if not critical and not dot and result~=ACTION_RESULT_DAMAGE and result~=ACTION_RESULT_PRECISE_DAMAGE then return end
    if not value or value<=0 then return end
    local origin
    if src==COMBAT_UNIT_TYPE_PLAYER then origin=0
    elseif src==COMBAT_UNIT_TYPE_PLAYER_PET then origin=1
    elseif src==COMBAT_UNIT_TYPE_PLAYER_COMPANION then origin=2
    elseif f.start and unit==f.target then mark(f,16) return
    else return end
    if not unit or unit==0 then
        f.noId=true
        if f.start and dst==COMBAT_UNIT_TYPE_TARGET_DUMMY then mark(f,256) end
        return
    end
    if f.start and unit~=f.target then mark(f,32) return end
    if not f.start and dst~=COMBAT_UNIT_TYPE_TARGET_DUMMY then f.other=true return end
    local now=clock()
    if not f.start then
        f.start,f.target,f.name,f.stamp=now,unit,clean(target),GetTimeStamp()
        f.bar=bar()
        f.initial=f.bar
        if f.opener and now-f.opener[1]<=1000 then activity(f,0,f.opener[2],ability(f,f.opener[3])) end
        if not pcall(buffs,f) then mark(f,8) end
        if not pcall(effects,f,0) then mark(f,64) end
        f.chat("Messung gestartet · nur die erste Puppe zählt.")
    end
    local ms=now-f.start
    if ms<0 or ms>=900000 then return end
    f.last=ms
    local kind=slot==ACTION_SLOT_TYPE_LIGHT_ATTACK and 1 or slot==ACTION_SLOT_TYPE_HEAVY_ATTACK and 2 or 0
    local skill=ability(f,id,name)
    local key=skill*16+origin*4+kind
    if not f.damage[key] and #f.rows>=179 then mark(f,1) key=12 end
    local row=f.damage[key]
    if not row then
        row={key,0,0,0,0}
        f.damage[key]=row
        f.rows[#f.rows+1]=row
    end
    row[2]=row[2]+value
    row[3]=row[3]+1
    if critical then row[4]=row[4]+1 end
    if dot then row[5]=row[5]+value end
    if origin==0 and kind~=0 then activity(f,ms,kind+2,skill) end
    local idx=floor(ms/2000)+1
    f.bins[idx]=(f.bins[idx] or 0)+value
    f.total=f.total+value
    if overflow and overflow>0 then f.overflow=f.overflow+min(value,overflow) end
    freeze(f,ms)
end
local function write(f,labels,limit)
    local data={}
    local function num(v)
        v=floor(v)
        while v>=128 do data[#data+1]=string.char(128+v%128) v=floor(v/128) end
        data[#data+1]=string.char(v)
    end
    local function text(s) num(#s) data[#data+1]=s end
    num(f.stamp) num(GetAPIVersion()) num(f.last) num(f.reason) num(f.flags)
    text(f.name) num(f.hp) num(f.initial) num(f.total) num(f.overflow)
    num(#f.skills)
    for _,v in ipairs(f.skills) do num(v[1]) text(labels and v[2] or "") end
    num(#f.rows)
    for _,r in ipairs(f.rows) do for j=1,5 do num(r[j]) end end
    local count=0
    for _,r in ipairs(f.fxRows) do if (r.atHit or 0)>0 then count=count+1 end end
    num(count)
    for _,r in ipairs(f.fxRows) do if (r.atHit or 0)>0 then num(r.key) num(min(f.last,r.atHit)) end end
    for i=1,floor(f.last/2000)+1 do
        num(f.bins[i] or 0)
        local values=f.samples[i]
        for j=1,4 do num(values and values[j] or 0) end
    end
    local n=min(limit,#f.actions)
    while n>0 and f.actions[n][1]>f.last do n=n-1 end
    num(n)
    local prev=0
    for i=1,n do
        local at=floor(f.actions[i][1]/20)
        num(at-prev) num(f.actions[i][2]) prev=at
    end
    num(f.seen) num(f.uncertain and 1 or 0)
    local pairsCount=0
    for _ in pairs(f.combos) do pairsCount=pairsCount+1 end
    num(pairsCount)
    for mask=1,255 do
        if f.combos[mask] then
            data[#data+1]=string.char(mask)
            num(f.combos[mask])
        end
    end
    return table.concat(data)
end
local function encode(f)
    local ok,totals=pcall(combinations,f)
    if ok then f.combos=totals else f.uncertain=true f.combos={} end
    local bytes=write(f,true,2400)
    if #bytes>15360 then mark(f,128) bytes=write(f,false,2400) end
    if #bytes>15360 then mark(f,2) bytes=write(f,false,840) end
    if #bytes>15360 then mark(f,2) bytes=write(f,false,0) end
    if #bytes>15360 then return nil end
    local n=math.ceil(#bytes/384)
    local total=T.Pack(#bytes)
    local words={}
    for i=1,n*384,2 do words[#words+1]=T.Pack((bytes:byte(i) or 0)*256+(bytes:byte(i+1) or 0)) end
    local raw=table.concat(words)
    local stamp=T.Check(total..raw)
    local codes={}
    for i=1,n do
        local part="TCD2-"..stamp..T.Digit(i)..T.Digit(n)..total.."-"..raw:sub((i-1)*576+1,i*576)
        codes[i]=part..T.Check(part)
    end
    return {codes=codes,done=true,dummy=true,damage=f.total,ms=f.last,reason=f.reason,
        dps=f.last>=1000 and floor(1000*f.total/f.last+0.5) or 0}
end
local function finish(f,reason)
    release(f)
    if not f.start then
        local why=f.noId and "Ziel-ID fehlt." or f.other and "Kein Ziel mit Puppenkennung." or "Kein Puppentreffer gemeldet."
        f.chat(why.." Kein neuer Bericht. /tcsync battle für neuen Versuch.")
        return
    end
    f.reason=f.dead and 1 or reason
    local ok,data=pcall(encode,f)
    if not ok or not data then f.chat("Export fehlgeschlagen. Kein neuer Bericht.") return end
    report=data
    f.chat("Puppentest · "..data.damage.." Schaden · "..(data.dps>0 and (data.dps.." DPS") or "unter 1 s")..
        " · "..#data.codes.." QR. Nach Kampfende /tcsync battle qr")
end
local function tick()
    local f=current
    if not f then return end
    local now=clock()
    if not f.start then
        if now-f.ready>120000 then finish(f,3) end
        return
    end
    local elapsed=now-f.start
    local idle=elapsed-f.last
    if elapsed>=900000 or elapsed<0 then finish(f,5) return end
    if f.dead and idle>=1000 then finish(f,1) return end
    if idle>=15000 then finish(f,3) return end
    if idle>=4000 and not IsUnitInCombat("player") then finish(f,2) return end
    if not pcall(effects,f,elapsed) then mark(f,64) end
end
function T.AbortDummy()
    if current then release(current) end
end
function T.DummyCommand(action,chat)
    if action=="aus" then T.AbortDummy() report=nil chat("Puppentest und QR-Speicher geleert.") return end
    if action=="stop" then
        if current then finish(current,4) else chat("Keine Messung aktiv. Letzter Test mit /tcsync battle qr.") end
        return
    end
    if current then
        local f=current
        chat(f.start and ("Aktuell "..f.total.." Schaden · /tcsync battle stop zum Beenden.") or
            ("Warte auf Übungspuppe. "..(f.noId and "Ziel-ID fehlt. " or f.other and "Keine Puppenkennung. " or "").."/tcsync battle aus zum Abbrechen."))
        return
    end
    if action=="qr" then
        if not report then chat("Kein Bericht vorhanden. Zuerst /tcsync battle vor dem Kampf.") return end
        if IsUnitInCombat("player") then chat("QR erst nach dem Kampf öffnen.") return end
        return report
    end
    if action~="" then chat("Nutze /tcsync battle, battle stop, battle qr oder battle aus.") return end
    if IsUnitInCombat("player") then chat("Bitte den Test vor dem Kampf starten.") return end
    if not EVENT_COMBAT_EVENT or not COMBAT_UNIT_TYPE_TARGET_DUMMY or not GetFrameTimeMilliseconds then
        chat("Diese ESO-Version bietet keine Puppenmessung an.") return
    end
    local f={ready=clock(),flags=0,chat=chat,total=0,hp=0,overflow=0,events={},samples={},actions={},
        skills={},ids={},damage={},rows={},bins={},fx={},fxRows={},seen=0,spans={},open={}}
    current=f
    if not bind(f,EVENT_COMBAT_EVENT,hit,256) then
        release(f) chat("ESO hat die Schadensabfrage nicht angenommen.") return
    end
    bind(f,EVENT_ACTION_SLOT_ABILITY_USED,use,4)
    bind(f,EVENT_ACTIVE_WEAPON_PAIR_CHANGED,swap,512)
    bind(f,EVENT_EFFECT_CHANGED,change,8)
    EM:RegisterForUpdate(NS,250,tick)
    report=nil
    chat("Bereit · in 2 Minuten die Puppe angreifen. Die Messung endet automatisch.")
end
