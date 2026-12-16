-- Timing reference https://github.com/Solinur/LibCombat/blob/master/LibCombat.lua
-- Report reference https://github.com/Solinur/CombatMetrics/tree/6ec1deea4ef8801800dfe88ec79b1f94d0d6303b/CombatMetrics
ParseLens = {history={}, name="ParseLens"}
local P=ParseLens
local max,min,floor=math.max,math.min,math.floor

function P.span(first,last)
    return max(1,((last or 0)-(first or 0))/1000)
end

local function stat(name,id)
    return {name=name,id=id,sum=0,hits=0,crit=0,max=0,extra=0,pet=0,dot=0}
end
local function group(name,id)
    local t=stat(name,id)
    t.rows,t.count={},0
    return t
end

function P.new(ms)
    return {start=ms,last=ms,out=group(),taken=group(),heal=group(),received=group(),
        targets={},targetCount=0,log={},logIndex=0,series={},step=1000,
        effects={},slots={},effectCount=0,skills=0,paired=0,light=0,casts={},resources={},
        setup={},stats={},deaths=0}
end

local function add(r,v,crit,extra,pet,dot)
    r.sum=r.sum+v
    r.hits=r.hits+1
    if crit then r.crit=r.crit+1 end
    r.extra=r.extra+(extra or 0)
    if pet then r.pet=r.pet+v end
    if dot then r.dot=r.dot+v end
    r.min=min(r.min or v,v)
    r.max=max(r.max,v)
end

local function credit(g,id,name,v,crit,extra,pet,dot,limit)
    add(g,v,crit,extra,pet,dot)
    if not g.rows[id] then
        if g.count>=limit then id,name=-1,"Other abilities" end
        if not g.rows[id] then
            g.rows[id]=stat(name,id)
            g.count=g.count+1
        end
    end
    add(g.rows[id],v,crit,extra,pet,dot)
end

local function bin(f,ms,v)
    local dt=ms-f.out.first
    while dt>=f.step*600 do
        local s={}
        for i,n in pairs(f.series) do
            local k=floor((i+1)/2)
            s[k]=(s[k] or 0)+n
        end
        f.series,f.step=s,f.step*2
    end
    local i=1+floor(dt/f.step)
    f.series[i]=(f.series[i] or 0)+v
end

function P.hit(f,ms,kind,id,name,v,crit,extra,unit,label,pet,dot)
    local g=f[kind]
    f.last=ms
    g.first,g.last=g.first or ms,ms
    credit(g,id,name,v,crit,extra,pet,dot,160)
    if kind=="out" then
        bin(f,ms,v)
        if not f.targets[unit] then
            if f.targetCount>=32 then unit,label=-1,"Other targets" end
            if not f.targets[unit] then
                f.targets[unit]=group(label,unit)
                f.targetCount=f.targetCount+1
            end
        end
        local target=f.targets[unit]
        target.first,target.last=target.first or ms,ms
        credit(target,id,name,v,crit,extra,pet,dot,64)
        if not f.main or target.sum>f.main.sum then f.main=target end
    end
    f.logIndex=f.logIndex%80+1
    f.log[f.logIndex]={ms=ms-f.start,kind=kind,id=id,name=name,v=v,crit=crit,label=label}
end

local function release(f,slot,ms)
    local e=f.slots[slot]
    if not e then return end
    f.slots[slot]=nil
    e.active=e.active-1
    if e.active==0 then e.up=e.up+max(0,ms-e.since) end
end

function P.effect(f,ms,slot,id,name,gained,stacks)
    local prev=f.slots[slot]
    if not gained then
        if prev and prev.id==id then release(f,slot,ms) end
        return
    end
    if prev and prev.id~=id then release(f,slot,ms) end
    local e=f.effects[id]
    if not e then
        if f.effectCount>=160 then return end
        f.effectCount=f.effectCount+1
        e={id=id,name=name,active=0,up=0,max=0,count=0}
        f.effects[id]=e
    end
    if not f.slots[slot] then
        if e.active==0 then e.since=ms end
        e.active=e.active+1
        f.slots[slot]=e
    end
    e.max=max(e.max,stacks or 1)
    e.count=e.count+1
end

function P.cast(f,ms,slot,name,bar)
    if slot==1 then
        f.light=f.light+1
        f.lastLight=ms
    elseif slot>=3 and slot<=8 then
        f.skills=f.skills+1
        local key=bar..slot
        local a=f.casts[key] or {name=name,bar=bar,slot=slot,count=0,paired=0,delay=0}
        f.casts[key]=a
        a.count=a.count+1
        if f.lastLight and ms-f.lastLight<=1000 then
            f.paired=f.paired+1
            a.paired=a.paired+1
            a.delay=a.delay+ms-f.lastLight
        end
        f.lastLight=nil
    end
end

function P.finish(f)
    f.seconds=P.span(f.out.first,f.out.last)
    f.duration=P.span(f.start,f.last)
    f.dps=f.out.sum/f.seconds
    f.title=f.main and f.main.name or (f.heal.sum>0 and "Healing" or "Damage taken")
    for slot in pairs(f.slots) do release(f,slot,f.last) end
    return f
end

function P.store(f)
    table.insert(P.history,1,P.finish(f))
    if #P.history>12 then table.remove(P.history) end
end

