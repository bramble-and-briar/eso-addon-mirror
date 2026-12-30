-- Local read-only native per-item cooldown and explicitly configured
-- internal-set proc timer support. The client exposes no universal ICD
-- getter. Never infer a timer from an unverified set tooltip or generic buff.
local A=CZCombatHUD
local S={rules={},active={},registered={}}
A.SetCD=S
local EM=EVENT_MANAGER
local function finite(v)return type(v)=="number" and v==v and math.abs(v)<1e12 end
function A.equipmentInfo(slot)
    if not slot then return nil end
    local icon,count=GetItemInfo(BAG_WORN,slot)
    if not finite(count) or count<=0 or type(icon)~="string" or icon=="" then return nil end
    local link=GetItemLink(BAG_WORN,slot,LINK_STYLE_DEFAULT)
    local setId,setName
    if type(link)=="string" and link~="" then
        local has,name,_,_,_,id=GetItemLinkSetInfo(link,true)
        if has and finite(id) and id>0 then setId,setName=id,name end
    end
    return {slot=slot,icon=icon,setId=setId,setName=setName}
end
-- For each explicit rule, only start a cooldown when the matching
-- player-generated trigger occurs AND a selected worn item belongs to
-- that exact set. Do not refresh a running timer on ticks/duplicate events.
function S.onProc(id,mode,now)
    if not A.active or not A.sv.enabled or not A.sv.showGearCooldown or IsUnitDead("player") then return end
    local matches=S.rules[id];if not matches then return end
    local selected={}
    for i=1,6 do
        local info=A.equipmentInfo(A.gearIndex[A.sv["gear"..i]])
        if info and info.setId then selected[info.setId]=true end
    end
    for _,rule in ipairs(matches)do
        if rule.mode==mode and selected[rule.setId] then
            local old=S.active[rule.setId]
            if not old or old.ends<=now then S.active[rule.setId]={starts=now,ends=now+rule.ms,duration=rule.ms} end
        end
    end
end
function S.get(id,now)
    local v=id and S.active[id]
    if v and v.ends>now then return v.ends-now,v.duration end
    if v then S.active[id]=nil end
    return 0,0
end
function S.reset()
    S.active={}
    EM:UnregisterForEvent("CZCombatHUDProcDebug",EVENT_EFFECT_CHANGED)
    EM:UnregisterForEvent("CZCombatHUDProcDebug",EVENT_COMBAT_EVENT)
    EM:UnregisterForUpdate("CZCombatHUDProcDebug")
end
function S.reload()
    for _,v in ipairs(S.registered)do EM:UnregisterForEvent(v.name,v.event)end
    S.registered={};S.rules={};S.reset()
    local count=0
    for line in tostring(A.sv.setCDRules or ""):gmatch("[^\r\n]+")do
        local setId,abilityId,seconds,mode=line:match("^%s*(%d+)%s*,%s*(%d+)%s*,%s*([%d%.]+)%s*,%s*(%a+)%s*$")
        setId,abilityId,seconds=tonumber(setId),tonumber(abilityId),tonumber(seconds)
        if count<40 and setId and abilityId and seconds and setId>0 and abilityId>0 and seconds>=.1 and seconds<=600 and (mode=="effect" or mode=="damage") then
            local arr=S.rules[abilityId] or {};S.rules[abilityId]=arr
            arr[#arr+1]={setId=setId,ms=math.floor(seconds*1000+.5),mode=mode};count=count+1
        end
    end
    for id,list in pairs(S.rules)do
        local effect,damage=false,false
        for _,rule in ipairs(list)do if rule.mode=="effect" then effect=true else damage=true end end
        if effect then
            local name="CZCombatHUDSetEffect"..id
            EM:RegisterForEvent(name,EVENT_EFFECT_CHANGED,function(_,change,_,_,tag,_,_,_,_,_,_,_,_,_,_,ability,source)
                if change==EFFECT_RESULT_GAINED and tag=="player" and ability==id and source==COMBAT_UNIT_TYPE_PLAYER then S.onProc(ability,"effect",GetFrameTimeMilliseconds()) end
            end)
            EM:AddFilterForEvent(name,EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
            EM:AddFilterForEvent(name,EVENT_EFFECT_CHANGED,REGISTER_FILTER_ABILITY_ID,id)
            S.registered[#S.registered+1]={name=name,event=EVENT_EFFECT_CHANGED}
        end
        if damage then
            local name="CZCombatHUDSetDamage"..id
            EM:RegisterForEvent(name,EVENT_COMBAT_EVENT,function(_,result,_,_,_,_,_,source,_,_,_,_,_,_,_,_,ability)
                if source==COMBAT_UNIT_TYPE_PLAYER and ability==id and (result==ACTION_RESULT_DAMAGE or result==ACTION_RESULT_CRITICAL_DAMAGE or result==ACTION_RESULT_HEAL or result==ACTION_RESULT_CRITICAL_HEAL) then
                    S.onProc(ability,"damage",GetFrameTimeMilliseconds())
                end
            end)
            EM:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER)
            EM:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_ABILITY_ID,id)
            S.registered[#S.registered+1]={name=name,event=EVENT_COMBAT_EVENT}
        end
    end
end
function S.init()S.reload()end
function S.printSets()
    local seen={}
    for _,q in ipairs(A.gearChoices)do
        local e=A.equipmentInfo(q[2])
        if e and e.setId and not seen[e.setId] then seen[e.setId]=true;d("CZ HUD: "..tostring(e.setName).." | set ID "..tostring(e.setId))end
    end
    d(A.tr("Custom rule format: setID,procAbilityID,seconds,effect/damage. Unknown set ICDs not guessed.","自定义规则：套装ID,触发技能ID,秒数,effect/damage；未知套装内置 CD 不猜测。"))
end

-- Bounded manual diagnostic: list distinct player-origin effect/damage IDs
-- for 15 seconds. Never used by default; do not retain target information.
function S.debug()
    local name="CZCombatHUDProcDebug";local seen={};local n=0
    local function report(id,ability,mode)
        if not finite(id) or id<=0 or seen[id] or n>=35 then return end
        seen[id]=true;n=n+1
        d("CZ proc "..tostring(id).." | "..tostring(ability or "").." | "..mode)
    end
    local function stop()
        EM:UnregisterForEvent(name,EVENT_EFFECT_CHANGED);EM:UnregisterForEvent(name,EVENT_COMBAT_EVENT);EM:UnregisterForUpdate(name)
    end
    stop()
    EM:RegisterForEvent(name,EVENT_EFFECT_CHANGED,function(_,change,_,ability,tag,_,_,_,_,_,_,_,_,_,_,id,source)
        if tag=="player" and change==EFFECT_RESULT_GAINED and source==COMBAT_UNIT_TYPE_PLAYER then report(id,ability,"effect")end
    end)
    EM:AddFilterForEvent(name,EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
    EM:RegisterForEvent(name,EVENT_COMBAT_EVENT,function(_,result,_,ability,_,_,_,source,_,_,_,_,_,_,_,_,id)
        if source==COMBAT_UNIT_TYPE_PLAYER and (result==ACTION_RESULT_DAMAGE or result==ACTION_RESULT_CRITICAL_DAMAGE or result==ACTION_RESULT_HEAL or result==ACTION_RESULT_CRITICAL_HEAL) then report(id,ability,"damage")end
    end)
    EM:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER)
    EM:RegisterForUpdate(name,15000,stop)
    d(A.tr("CZ HUD: own proc diagnostic active for 15 seconds.","CZ HUD：15 秒自身触发 ID 诊断已开启。"))
end
