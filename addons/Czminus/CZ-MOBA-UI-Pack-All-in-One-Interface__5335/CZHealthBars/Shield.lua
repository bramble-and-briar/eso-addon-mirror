-- Independent trackers for public native damage absorption and healing absorption.
-- Each follows native aggregate visual lifecycle and sequence; no game frames modified.
local A=CZHealthBars
local function newTracker(visualType,suffix,field)
local S={units={},counts={add=0,update=0,remove=0,ignored=0,empty=0}}
local EM=EVENT_MANAGER
local function number(v)
    return type(v)=="number" and v==v and math.abs(v)<1e12
end
local function amount(v)
    if number(v) then return math.max(0,v) end
end
local function query(tag)
    local v,_,seq=GetUnitAttributeVisualizerEffectInfo(tag,visualType,
        STAT_MITIGATION,ATTRIBUTE_HEALTH,COMBAT_MECHANIC_FLAGS_HEALTH)
    return amount(v),number(seq) and seq or nil
end
local function applySnapshot(tag,state,now)
    local v,seq=query(tag)
    state.lastSample=now
    state.snapshot=v
    if v==nil or (v==0 and (seq==nil or (field=="shield" and state.eventSeen and state.active))) then
        -- A missing transient snapshot is not a removal event. The
        -- last sequence-confirmed shield remains until updated/removed.
        if state.value and state.value>0 then S.counts.empty=S.counts.empty+1 end
        return
    end
    if seq~=nil then
        if state.seq==nil or seq>state.seq then
            state.value=v;state.seq=seq;state.source="snapshot";state.active=v>0
        end
    elseif not state.eventSeen and state.seq==nil then
        -- A positive initial value with no sequence is useful for clients
        -- returning only the aggregate. Never revive a removed event from
        -- an unsequenced snapshot.
        state.value=v;state.active=v>0;state.source="snapshot"
    end
end
local function ensure(tag,id,now,seed)
    local st=S.units[tag]
    if not st or st.id~=id then
        st={id=id,value=0,active=false,source="none",eventSeen=false,lastSample=-1000}
        S.units[tag]=st
        if seed then applySnapshot(tag,st,now) end
    end
    return st
end
function S.get(tag,id,now)
    local st=ensure(tag,id,now,true)
    -- Low-frequency reconciliation may only replace the current state
    -- with a newer sequence. Nil/zero without a sequence never clears an
    -- event-confirmed active shield.
    if now-st.lastSample>=250 then applySnapshot(tag,st,now) end
    return st.value or 0
end
-- Called only from exact-tag engine-filtered events and eligibility gate.
function S.event(tag,id,kind,oldValue,newValue,seq,now)
    local st=ensure(tag,id,now,false)
    if not number(seq) then
        -- Current API provides a sequence for these events; fail closed
        -- rather than applying an unordered delta.
        S.counts.ignored=S.counts.ignored+1;return
    end
    if st.seq~=nil and seq<=st.seq and not (kind=="add" and not st.active) then
        S.counts.ignored=S.counts.ignored+1;return
    end
    if kind=="add" then
        local v=amount(newValue)
        if v==nil then return end
        -- An ADD starts a new aggregate lifecycle. If a snapshot has
        -- already initialized the same active visual, ignore the ADD
        -- rather than counting it twice. After removal the native
        -- sequence may restart; accept the new ADD even with a lower ID.
        if st.active then S.counts.ignored=S.counts.ignored+1;return end
        st.value=v
        st.active=v>0
    elseif kind=="update" then
        local prev,nextValue=amount(oldValue),amount(newValue)
        if prev==nil or nextValue==nil then return end
        -- Native updates are aggregate deltas: retain any initialized
        -- active capacity and apply just the reported difference. If we
        -- missed initialization, the reported new value seeds the cache.
        if st.active then
            st.value=math.max(0,st.value+nextValue-prev)
            -- Do not force zero when a delta represents only part of
            -- a stacked shield; its remaining aggregate stays visible.
        else
            st.value=nextValue
        end
        st.active=st.value>0
    elseif kind=="remove" then
        -- The native REMOVED event reports the removed absorption.
        -- Preserve any other remaining capacity when the reported
        -- removed amount is smaller than the current aggregate.
        local removed=amount(oldValue)
        if removed and removed>0 then st.value=math.max(0,st.value-removed)
        else st.value=0 end
        st.active=st.value>0
    else return end
    st.seq=seq;st.eventSeen=true;st.source=kind;st.snapshot=nil
    st.lastSample=now
    S.counts[kind]=S.counts[kind]+1
end
function S.reset()
    S.units={};A[field]=0;S.counts={add=0,update=0,remove=0,ignored=0,empty=0}
end
function S.clearGroup()
    for tag in pairs(S.units) do if tag~="player" then S.units[tag]=nil end end
end
function S.pruneGroup(keep)
    for tag,st in pairs(S.units) do
        if tag~="player" and keep[tag]~=st.id then S.units[tag]=nil end
    end
end
local function eventIdentity(tag)
    if not A.activated then return nil end
    if tag=="player" then return not IsUnitDead("player") and "player" or nil end
    return A.Group.shieldIdentity(tag)
end
local function relevant(visual,stat,attribute,power)
    return visual==visualType and stat==STAT_MITIGATION
        and attribute==ATTRIBUTE_HEALTH and power==COMBAT_MECHANIC_FLAGS_HEALTH
end
local function onAdded(_,tag,visual,stat,attribute,power,value,_,seq)
    if not relevant(visual,stat,attribute,power) then return end
    local id=eventIdentity(tag)
    if id then S.event(tag,id,"add",0,value,seq,GetFrameTimeMilliseconds()) end
end
local function onUpdated(_,tag,visual,stat,attribute,power,oldValue,newValue,_,_,seq)
    if not relevant(visual,stat,attribute,power) then return end
    local id=eventIdentity(tag)
    if id then S.event(tag,id,"update",oldValue,newValue,seq,GetFrameTimeMilliseconds()) end
end
local function onRemoved(_,tag,visual,stat,attribute,power,value,_,seq)
    if not relevant(visual,stat,attribute,power) then return end
    local id=eventIdentity(tag)
    if id then S.event(tag,id,"remove",value,0,seq,GetFrameTimeMilliseconds()) end
end
function S.init()
    -- Same exact unitTag filter used by the native visualizer. Known
    -- group-tag slots only; no combat-event matching or ungrouped units.
    local function register(tag)
        local name="CZHealthBars"..suffix..tag
        for event,callback in pairs({
            [EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED]=onAdded,
            [EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED]=onUpdated,
            [EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED]=onRemoved,
        }) do
            EM:RegisterForEvent(name,event,callback)
            EM:AddFilterForEvent(name,event,REGISTER_FILTER_UNIT_TAG,tag)
        end
        EM:RegisterForEvent(name,EVENT_UNIT_DEATH_STATE_CHANGED,function(_,unitTag,isDead)
            if isDead then S.units[unitTag]=nil end
        end)
        EM:AddFilterForEvent(name,EVENT_UNIT_DEATH_STATE_CHANGED,REGISTER_FILTER_UNIT_TAG,tag)
    end
    register("player")
    for i=1,12 do register("group"..i) end
end
function S.status()
    local st=S.units.player or {}
    d("CZ "..field.." | event="..tostring(st.source or "none").." | seq="..tostring(st.seq or "-")..
        " | last API="..tostring(st.snapshot or "-").." | add="..S.counts.add.." update="..S.counts.update..
        " remove="..S.counts.remove.." missing="..S.counts.empty.." ignored="..S.counts.ignored)
end

return S
end
A.Shield=newTracker(ATTRIBUTE_VISUAL_POWER_SHIELDING,"Shield","shield")
A.Trauma=newTracker(ATTRIBUTE_VISUAL_TRAUMA,"Trauma","trauma")
