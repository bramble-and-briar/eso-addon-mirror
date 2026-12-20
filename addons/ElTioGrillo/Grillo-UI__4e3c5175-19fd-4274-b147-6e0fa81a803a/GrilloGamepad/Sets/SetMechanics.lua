local runtime=GrilloGamepadRuntime
local S=runtime.Sets
local function clock() return GetFrameTimeMilliseconds()/1000 end
S.spaulderOn=false
function S.SetSpaulder(active)
    S.spaulderOn=active and not IsUnitDead("player")
end
local function stopNotice(t)
    local tile=t.tile
    if tile and tile.setId==t.id and tile.light and tile.light.setId==t.id then
        tile.light.notice.finish=0
        runtime.SetLight(tile,nil)
    end
end
local function activated(t,now)
    stopNotice(t)
    if t.pulseAt and now-t.pulseAt<.25 then return end
    t.pulseAt=now
    runtime.Request("indicators")
    if t.tile and t.tile.setId==t.id and not t.tile.dim then
        runtime.SetPulse(t.tile.box,true,S.cfg.setActive)
    end
end
local function shards(t,now,n,start,finish,live)
    if (t.ready or 0)>now then return end
    if start and start>0 and t.since and start<t.since-.05 then return end
    if n>0 then stopNotice(t) end
    local consumed=n>=t.rule.consume
    if n==0 and (t.stacks or 0)==2 then
        -- Some clients report 2 -> removed without ever showing the third shard.
        consumed=(t.untilTime or 0)>now+.2 and IsUnitInCombat("player") and not IsUnitDead("player")
    end
    if consumed or n==0 then
        t.stacks,t.untilTime,t.since=0,nil,nil
        if consumed and live then t.ready=now+t.rule.cd activated(t,now) end
    elseif not finish or finish==0 or finish>now then
        t.since=start t.started=start
        t.stacks=n
        t.untilTime=finish and finish>now and finish or math.huge
    end
    runtime.Request("indicators")
end

-- A target ID is a combat unit ID, never a display name. Keep the last
-- observed subject for display and expire per-target entries independently.
local function subject(t,uid,now)
    if not uid or uid==0 or uid=="" then return t end
    local map=t.targets
    if not map then map={} t.targets=map end
    local row=map[uid]
    if not row then
        if (t.targetCount or 0)>=32 then
            local oldest,stamp=nil,math.huge
            for key,v in pairs(map) do if v.seen<stamp then oldest,stamp=key,v.seen end end
            map[oldest]=nil
        else t.targetCount=(t.targetCount or 0)+1 end
        row={}
        map[uid]=row
    end
    row.seen=now
    t.lastTarget=uid
    return row
end

function S.View(t,now)
    local map=t.targets
    if not map then return t end
    local selected=map[t.lastTarget]
    local live
    for key,v in pairs(map) do
        if (v.untilTime or 0)>now or (v.ready or 0)>now then
            if not live or v.seen>live.seen or (v.seen==live.seen and key==t.lastTarget) then live=v end
        elseif key~=t.lastTarget then
            map[key]=nil
            t.targetCount=t.targetCount-1
        end
    end
    return live or selected or t
end

local function activate(t,v,now,duration)
    local r=t.rule
    if v.ready and now<v.ready then return end
    if r.cd then v.ready=now+r.cd end
    activated(t,now)
    if duration and duration>0 and (not v.confirmed or v.confirmed<=now) then
        v.started,v.untilTime=now,now+duration
    end
end

function S.GroupStatus(t,now)
    local total=GetGroupSize()
    if total==0 then return end
    local count,earliest=0,nil
    for i=1,total do
        local tag=GetGroupUnitTagByIndex(i)
        local finish=t.members and t.members[tag]
        if tag and t.id==180 and AreUnitsEqual(tag,"player") then finish=t.untilTime end
        if finish and finish>now then
            count=count+1
            earliest=math.min(earliest or finish,finish)
        end
    end
    if count>0 then return count.."/"..total,earliest end
end

local function special(t,id,now,uid,live,finish)
    local r=t.rule
    if id==r.reduce then
        if live and r.reduction and t.ready and t.ready>now and (not t.adjusted or t.adjusted~=now) then
            t.ready=math.max(now,t.ready-r.reduction)
            t.adjusted=now
        end
    elseif id==r.trigger then
        if live then
            if not r.triggerActive then t.untilTime,t.stacks=nil,0 end
            activate(t,t,now,r.triggerActive and r.duration or nil)
        end
    elseif id==r.ghost then
        t.ghostUntil=finish and finish>now and finish or nil
    else return false end
    return true
end

-- Recovered auras never flash. Only a real transition can begin a cooldown.
function S.Effect(t,id,tag,begin,finish,n,uid,mine,fade,live)
    local now=clock()
    local r=t.rule
    begin,finish,n=begin or 0,finish or 0,n or 0
    if live then runtime.Request("indicators") end
    if tag and tag:match("^group%d+$") and (r.group or r.recipients) then
        if not mine or (r.recipients and id~=r.recipients[1]) then return end
        t.members=t.members or {}
        if fade then t.members[tag]=nil else t.members[tag]=finish>0 and finish or math.huge end
        return
    end
    if r.recipients and id==r.recipients[1] then return end
    local self=tag=="player"
    local targeted=r.target or r.zen
    if not self and (not targeted or not mine or not uid or uid==0) then return end
    if r.mark and id==r.ids[2] then
        if self then t.selfUntil=not fade and finish>now and finish or nil end
        return
    end
    if id==167350 then return end
    if t.id==627 then
        if live and not fade and not S.spaulderOn then activated(t,now) end
        S.SetSpaulder(not fade)
        return
    end
    if t.id==767 then shards(t,now,fade and 0 or n,begin,finish,live) return end
    if id==r.release then return end
    if id==r.trigger or id==r.reduce or id==r.ghost then
        if not fade then special(t,id,now,uid,live,finish)
        elseif id==r.ghost then t.ghostUntil=nil end
        return
    end
    local v=t
    if targeted and not self then
        if fade and not (t.targets and t.targets[uid]) then return end
        v=subject(t,uid,now)
    end
    if fade then
        if v.started and begin>0 and begin<v.started-.05 then return end
        v.untilTime,v.confirmed,v.stacks=nil,nil,0
        return
    end
    if finish>0 and finish<=now then return end
    if r.consume and n>=r.consume then
        v.untilTime,v.stacks=nil,0
        if live then activate(t,v,now,nil) end
        return
    end
    if r.consume and (v.ready or 0)>now then return end
    local fresh=not v.untilTime or v.untilTime<=now or (not r.stacks and v.started~=begin)
    if live and fresh and not r.trigger and not r.consume then activated(t,now) end
    v.started,v.stacks=begin,n
    v.untilTime=finish>now and finish or math.huge
    v.confirmed=v.untilTime
    if r.cd and not r.trigger and not r.consume and begin>0 and (not r.onGain or fresh) then
        local deadline=begin+r.cd
        if (live and fresh) or deadline>now and not live then v.ready=math.max(v.ready or 0,deadline) end
    end
end

function S.Power(t,value,now)
    if t.power and value<t.power then t.before,t.spentAt=t.power,now end
    t.power=value
end

function S.Combat(t,id,result,uid)
    local now=clock()
    local r=t.rule
    local gain=result==ACTION_RESULT_EFFECT_GAINED or result==ACTION_RESULT_EFFECT_GAINED_DURATION
    if id==r.reduce or id==r.trigger or id==r.ghost then
        if gain then special(t,id,now,uid,true) runtime.Request("indicators") end
        return
    end
    if r.mark and id==r.ids[2] then return end
    if id==r.release then
        if result~=ACTION_RESULT_DAMAGE and result~=ACTION_RESULT_CRITICAL_DAMAGE and
            result~=ACTION_RESULT_BLOCKED_DAMAGE and result~=ACTION_RESULT_DAMAGE_SHIELDED then return end
    elseif not ((r.accept and r.accept[result]) or (gain and (r.ultimate or r.mark or r.group
        or (r.legacy and t.id~=103 and not r.count)))) then return end
    if r.count then
        t.procs=(t.procs or 0)+1
        activated(t,now)
        return
    end
    local v=t
    if r.toggle=="target" then return end -- rely on observed gain/fade, no assumed lifetime
    if r.target then v=subject(t,uid,now) end
    if v.ready and now<v.ready then return end
    local length=r.duration
    if id==r.release then length=r.releaseDuration end
    if r.api and GetAbilityDuration then
        local duration=GetAbilityDuration(id)
        if duration and duration>0 then length=duration/1000 end
    end
    if r.ultimate and t.spentAt and now-t.spentAt<2 and t.before then
        local j=S.jorvuld
        local back=GetActiveHotbarCategory()==HOTBAR_CATEGORY_BACKUP
        local boosted=j and (back and j.back or j.front)>=j.need
        length=math.max(1,math.floor(t.before/r.ultimate))*(boosted and 1+S.passive[346].modifier/100 or 1)
    end
    activate(t,v,now,length)
end
