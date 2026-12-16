-- Event signatures https://github.com/esoui/esoui/blob/f819c808d57e237707c76e7b52518e2589c9e191/ESOUIDocumentation.txt
local P,E=ParseLens,EVENT_MANAGER
local now=GetGameTimeMilliseconds
local player,pet=COMBAT_UNIT_TYPE_PLAYER,COMBAT_UNIT_TYPE_PLAYER_PET
local damage={
    [ACTION_RESULT_DAMAGE]=true,[ACTION_RESULT_CRITICAL_DAMAGE]=true,
    [ACTION_RESULT_DOT_TICK]=true,[ACTION_RESULT_DOT_TICK_CRITICAL]=true,
    [ACTION_RESULT_BLOCKED_DAMAGE]=true,[ACTION_RESULT_DAMAGE_SHIELDED]=true
}
local heal={
    [ACTION_RESULT_HEAL]=true,[ACTION_RESULT_CRITICAL_HEAL]=true,
    [ACTION_RESULT_HOT_TICK]=true,[ACTION_RESULT_HOT_TICK_CRITICAL]=true
}
local critical={
    [ACTION_RESULT_CRITICAL_DAMAGE]=true,[ACTION_RESULT_DOT_TICK_CRITICAL]=true,
    [ACTION_RESULT_CRITICAL_HEAL]=true,[ACTION_RESULT_HOT_TICK_CRITICAL]=true
}
local pools={[COMBAT_MECHANIC_FLAGS_STAMINA]="Stam",[COMBAT_MECHANIC_FLAGS_MAGICKA]="Mag",[COMBAT_MECHANIC_FLAGS_ULTIMATE]="Ult"}
local inCombat,deadline,pending=false,nil,{}
local gear={"HEAD","SHOULDERS","CHEST","HAND","WAIST","LEGS","FEET","NECK","RING1","RING2","MAIN_HAND","OFF_HAND","BACKUP_MAIN","BACKUP_OFF"}
local function clean(s)
    if not s or s=="" then return "Unknown" end
    return zo_strformat("<<C:1>>",s)
end
local function snapshot(f)
    for _,key in ipairs(gear) do
        local slot=_G["EQUIP_SLOT_"..key]
        local name=slot and GetItemName(BAG_WORN,slot)
        if name and name~="" then
            table.insert(f.setup,{name=clean(name),slot=key:gsub("_"," "),bar=""})
        end
    end
    for i,cat in ipairs({HOTBAR_CATEGORY_PRIMARY,HOTBAR_CATEGORY_BACKUP}) do
        for slot=3,8 do
            local name=GetSlotName(slot,cat)
            if name and name~="" then table.insert(f.setup,{name=clean(name),slot=tostring(slot-2),bar=i==1 and "Front" or "Back"}) end
        end
    end
    local function stat(id) return GetPlayerStat(id,STAT_BONUS_OPTION_APPLY_BONUS) end
    f.stats[1]=string.format("At start    Weapon %d    Spell %d",stat(STAT_POWER),stat(STAT_SPELL_POWER))
    f.stats[2]=string.format("Pen %d / %d    Crit %.1f%% / %.1f%%",stat(STAT_PHYSICAL_PENETRATION),
        stat(STAT_SPELL_PENETRATION),GetCriticalStrikeChance(stat(STAT_CRITICAL_STRIKE)),GetCriticalStrikeChance(stat(STAT_SPELL_CRITICAL)))
    for i=1,GetNumBuffs("player") do
        local name,_,_,slot,stacks,_,_,_,_,_,id=GetUnitBuffInfo("player",i)
        if slot and id then P.effect(f,f.start,slot,id,clean(name),true,stacks) end
    end
end
local function finishFight()
    local f=P.active
    P.active,deadline,pending=nil,nil,{}
    E:UnregisterForUpdate("ParseLensPulse")
    P.live(nil)
    if f and (f.out.sum+f.taken.sum+f.heal.sum+f.received.sum)>0 then
        P.store(f)
        if P.visible then P.fight(-12) end
    end
end
local function pulse()
    if deadline and now()>=deadline then finishFight()
    elseif P.active then P.live(P.active) end
end
local function start(ms)
    if P.active then return P.active end
    local f=P.new(ms)
    P.active=f
    f.time,f.zone=GetTimeString(),clean(GetUnitZone("player"))
    for _,a in ipairs(pending) do
        if ms-a[1]<=1200 then P.cast(f,a[1],a[2],a[3],a[4]) end
    end
    pending={}
    snapshot(f)
    E:RegisterForUpdate("ParseLensPulse",250,pulse)
    if not inCombat then deadline=ms+1600 end
    return f
end
local function combat(_,value)
    if value and deadline and P.active and now()>=deadline then finishFight() end
    inCombat=value
    if value then
        deadline=nil
        start(now())
    elseif P.active then deadline=now()+600 end
end
local function action(_,slot)
    if slot~=1 and (slot<3 or slot>8) then return end
    local ms=now()
    local name=clean(GetSlotName(slot))
    local bar=GetActiveHotbarCategory()==HOTBAR_CATEGORY_BACKUP and "Back" or "Front"
    if P.active then P.cast(P.active,ms,slot,name,bar)
    else
        if #pending>=6 then table.remove(pending,1) end
        table.insert(pending,{ms,slot,name,bar})
    end
end
local function effect(_,change,slot,name,tag,_,_,stacks,_,_,_,_,_,_,_,id)
    if P.active and tag=="player" and slot and id then
        P.effect(P.active,now(),slot,id,clean(name),change~=EFFECT_RESULT_FADED,stacks)
    end
end
local function event(_,result,err,ability,_,_,sourceName,source,targetName,target,value,pool,_,_,sourceId,targetId,id,overflow)
    if err or target==pet then return end
    local mine=source==player or source==pet
    local incoming=target==player
    if not (mine or incoming) then return end
    id=id or 0
    local f=P.active
    if result==ACTION_RESULT_POWER_ENERGIZE or result==ACTION_RESULT_POWER_DRAIN then
        if not (f and incoming and pools[pool] and value>0) then return end
        local flow=result==ACTION_RESULT_POWER_ENERGIZE and "Gain" or "Drain"
        local key=flow..pools[pool]..id
        local a=f.resources[key]
        if not a then
            if (f.resourceCount or 0)>=100 then return end
            f.resourceCount=(f.resourceCount or 0)+1
            a={name=clean(ability),pool=pools[pool],flow=flow,sum=0,hits=0,id=id}
            f.resources[key]=a
        end
        a.sum,a.hits=a.sum+value,a.hits+1
        return
    end
    if not (damage[result] or heal[result]) then return end
    local extra=heal[result] and (overflow or 0) or 0
    if value+extra<=0 or targetId==0 or sourceId==0 then return end
    local ms=now()
    if deadline and ms>=deadline then finishFight() f=nil end
    if not f and heal[result] then return end
    f=f or start(ms)
    local name=f.names and f.names[id]
    if not name then
        f.names=f.names or {}
        name=clean(ability~="" and ability or GetAbilityName(id))
        if f.out.count+f.heal.count+f.taken.count+f.received.count<240 then f.names[id]=name end
    end
    local crit=critical[result]
    local dot=result==ACTION_RESULT_DOT_TICK or result==ACTION_RESULT_DOT_TICK_CRITICAL
    local function record(kind,unit,label)
        P.hit(f,ms,kind,id,name,value,crit,extra,unit,clean(label),source==pet,dot)
    end
    if damage[result] then
        if incoming then record("taken",sourceId,sourceName)
        elseif mine and target~=COMBAT_UNIT_TYPE_GROUP then record("out",targetId,targetName) end
    else
        if mine then record("heal",targetId,targetName) end
        if incoming then record("received",sourceId,sourceName) end
    end
end
local function incomingOnly(code,r,err,a,b,c,sourceName,source,...)
    if source~=player and source~=pet then event(code,r,err,a,b,c,sourceName,source,...) end
end
function P.resumeCombat()
    combat(nil,IsUnitInCombat("player"))
end

function P.listen()
    local function filtered(suffix,code,fn,filter,value)
        local n="ParseLens"..suffix
        E:RegisterForEvent(n,code,fn)
        E:AddFilterForEvent(n,code,filter,value)
    end
    filtered("Player",EVENT_COMBAT_EVENT,event,REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,player)
    filtered("Pet",EVENT_COMBAT_EVENT,event,REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,pet)
    filtered("Incoming",EVENT_COMBAT_EVENT,incomingOnly,REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE,player)
    filtered("Effect",EVENT_EFFECT_CHANGED,effect,REGISTER_FILTER_UNIT_TAG,"player")
    E:RegisterForEvent(P.name,EVENT_ACTION_SLOT_ABILITY_USED,action)
    E:RegisterForEvent(P.name,EVENT_PLAYER_COMBAT_STATE,combat)
    E:RegisterForEvent(P.name,EVENT_PLAYER_ACTIVATED,function() P.resumeCombat() P.menu() end)
    E:RegisterForEvent(P.name,EVENT_PLAYER_DEACTIVATED,function() inCombat=false finishFight() end)
end

