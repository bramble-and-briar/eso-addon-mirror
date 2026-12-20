local runtime=GrilloGamepadRuntime
local S=runtime.Sets
local em=EVENT_MANAGER
local ns="GrilloEquipped"
local bindings={}
local effects={}
S.list={}
local art={
    [767]="justice_stolen_unique_ideal_masters_shard",
    [646]="death_recap_cold_aoe",[780]="u42_dun1_death_challenge",
    [147]="ability_mage_044",[160]="ability_destructionstaff_007",
    [163]="gear_undauntedgargoyle_head_a",[180]="ability_healer_019",
    [232]="gear_dromathra_medium_head_a",[276]="gear_undauntedsuneripper_head_a",
    [331]="ability_buff_major_slayer",[332]="ability_buff_major_slayer",
    [391]="ability_buff_major_courage",[446]="ability_buff_minor_courage",
    [475]="achievement_u25_dun2_flavor_boss_3b",[496]="achievement_vvardenfel_061",
    [585]="ability_buff_major_force",[602]="u29_dun1_ability_a",
    [622]="ability_mage_037",[627]="gear_razorhorndaedric_shoulder_a",
    [633]="gear_undspriggan_head_a",[649]="ability_healer_030",[666]="gear_terrorbear_head_a",
}
local function setIcon(id,link)
    if art[id] then return "/esoui/art/icons/"..art[id]..".dds" end
    local r=S.active[id]
    if not r.legacy and r.icon then return r.icon end
    local icon=GetAbilityIcon(r.ids[1])
    if icon and icon~="" then return icon end
    return GetItemLinkInfo(link)
end
local slots={EQUIP_SLOT_HEAD,EQUIP_SLOT_SHOULDERS,EQUIP_SLOT_CHEST,EQUIP_SLOT_HAND,
    EQUIP_SLOT_WAIST,EQUIP_SLOT_LEGS,EQUIP_SLOT_FEET,EQUIP_SLOT_NECK,EQUIP_SLOT_RING1,
    EQUIP_SLOT_RING2,EQUIP_SLOT_MAIN_HAND,EQUIP_SLOT_OFF_HAND,EQUIP_SLOT_BACKUP_MAIN,EQUIP_SLOT_BACKUP_OFF}

local function clock() return GetFrameTimeMilliseconds()/1000 end
local function suppressed(id)
    if not GetItemSetSuppressionInfo or not ITEM_BONUS_SUPPRESSION_TYPE_NONE then return false end
    local status=GetItemSetSuppressionInfo(id)
    return status~=nil and status~=ITEM_BONUS_SUPPRESSION_TYPE_NONE
end

local function onEffect(_,change,_,_,tag,begin,finish,n,_,_,_,_,_,_,uid,id,source)
    local t=effects[id]
    if t then S.Effect(t,id,tag,begin,finish,n,uid,source==COMBAT_UNIT_TYPE_PLAYER,
        change==EFFECT_RESULT_FADED,true) end
end
local function onCombat(_,result,err,_,_,_,_,_,_,_,_,_,_,_,_,uid,id)
    local t=effects[id]
    if t and not err then S.Combat(t,id,result,uid) end
end
local function onMantle(_,result)
    if result==ACTION_RESULT_EFFECT_GAINED or result==ACTION_RESULT_EFFECT_GAINED_DURATION then
        if not S.spaulderOn then S.Effect(effects[163359],163359,"player",0,0,0,nil,true,false,true) end
    elseif result==ACTION_RESULT_EFFECT_FADED then S.SetSpaulder(false) end
end
local function listen(id,event,fn,...)
    local key=ns..id.."_"..event
    if bindings[key] then return end
    bindings[key]=event
    em:RegisterForEvent(key,event,fn)
    em:AddFilterForEvent(key,event,...)
end
function S.Unlisten()
    for key,event in pairs(bindings) do em:UnregisterForEvent(key,event) end
    bindings,effects={},{}
end

local function watch(t,id)
    local r=t.rule
    effects[id]=t
    local powerOnly=r.power and not r.ultimate and not r.martial
    local signal=id==r.trigger or id==r.reduce or id==r.ghost
    local primary=not signal and id~=r.release and not (r.recipients and id==r.recipients[1])
    local aura=r.effect or r.toggle or r.group or r.ultimate or r.stacks or r.target or r.zen or r.mark
        or (r.accept and r.accept[ACTION_RESULT_EFFECT_GAINED])
    if not powerOnly and (aura or signal or r.recipients) then
        if r.target or r.zen or r.group or r.recipients then
            listen(id,EVENT_EFFECT_CHANGED,onEffect,REGISTER_FILTER_ABILITY_ID,id)
        else
            listen(id,EVENT_EFFECT_CHANGED,onEffect,REGISTER_FILTER_ABILITY_ID,id,REGISTER_FILTER_UNIT_TAG,"player")
        end
    end
    if t.id==627 and primary then
        listen(id,EVENT_COMBAT_EVENT,onMantle,REGISTER_FILTER_ABILITY_ID,id,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER)
    elseif signal or id==r.release or (primary and (r.accept or r.ultimate or r.mark or r.group
        or (r.legacy and t.id==780))) then
        listen(id,EVENT_COMBAT_EVENT,onCombat,REGISTER_FILTER_ABILITY_ID,id,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER)
    end
end
local function recover(tag)
    for i=1,GetNumBuffs(tag) do
        local _,begin,finish,_,n,_,_,_,_,_,id,_,mine=GetUnitBuffInfo(tag,i)
        local t=effects[id]
        if t and not (t.rule.power and not t.rule.ultimate and not t.rule.martial)
            and t.id~=103 and (not t.rule.accept or t.rule.accept[ACTION_RESULT_EFFECT_GAINED]) then
            S.Effect(t,id,tag,begin,finish,n,nil,mine,false,false)
        end
    end
end
local function onPower(_,tag,_,kind,value)
    if tag~="player" or kind~=COMBAT_MECHANIC_FLAGS_ULTIMATE then return end
    for _,t in ipairs(S.list) do if t.rule.ultimate then S.Power(t,value,clock()) end end
end

function S.Scan(now)
    S.Unlisten()
    local previous={}
    for _,t in ipairs(S.list) do previous[t.id]=t end
    local found,list={},{}
    S.list=list
    for i,slot in ipairs(slots) do
        local link=GetItemLink(BAG_WORN,slot)
        if link and link~="" then
            local has,name,_,_,need,id=GetItemLinkSetInfo(link,false)
            if has and id and id>0 and need and need>0 and not suppressed(id) then
                local base=GetItemSetUnperfectedSetId and GetItemSetUnperfectedSetId(id)
                if base and base>0 then id=base end
                local rule=S.active[id]
                if id==346 or (rule and not S.cfg.hiddenSets[tostring(id)]) then
                    local t=found[id]
                    if not t then
                        t={id=id,rule=rule,front=0,back=0,need=need}
                        found[id]=t
                        if rule then
                            t.item=setIcon(id,link)
                            list[#list+1]=t
                            local old=previous[id]
                            if old then
                                t.ready,t.pulseAt,t.procs=old.ready,old.pulseAt,old.procs
                                t.targets,t.targetCount,t.lastTarget=old.targets,old.targetCount,old.lastTarget
                                t.before,t.spentAt=old.before,old.spentAt
                                t.ghostUntil=old.ghostUntil
                                if not old.confirmed and (old.untilTime or 0)>now and id~=767 then
                                    t.started,t.untilTime=old.started,old.untilTime
                                end
                            end
                        end
                    end
                    local count=GetItemLinkEquipType(link)==EQUIP_TYPE_TWO_HAND and 2 or 1
                    if i<=12 then t.front=t.front+count end
                    if i<=10 or i>12 then t.back=t.back+count end
                end
            end
        end
    end
    S.jorvuld=found[346]
    local group,mantle=false,false
    for i=#list,1,-1 do
        local t=list[i]
        local r=t.rule
        if math.max(t.front,t.back)<t.need then table.remove(list,i)
        else
            if r.ultimate then
                t.power=GetUnitPower("player",COMBAT_MECHANIC_FLAGS_ULTIMATE)
                listen("Ult",EVENT_POWER_UPDATE,onPower,REGISTER_FILTER_UNIT_TAG,"player",
                    REGISTER_FILTER_POWER_TYPE,COMBAT_MECHANIC_FLAGS_ULTIMATE)
            end
            if t.id==627 then mantle=true end
            if r.group or r.recipients then group=true end
            for _,id in ipairs(r.ids) do watch(t,id) end
            if r.recipients then for _,id in ipairs(r.recipients) do watch(t,id) end end
            if r.trigger then watch(t,r.trigger) end
            if r.reduce then watch(t,r.reduce) end
            if r.release then watch(t,r.release) end
            if r.ghost then watch(t,r.ghost) end
        end
    end
    if not mantle then S.SetSpaulder(false) end
    if #list>0 then recover("player") end
    if group then
        for i=1,GetGroupSize() do
            local tag=GetGroupUnitTagByIndex(i)
            if tag then recover(tag) end
        end
    end
end
function S.Reset()
    S.Unlisten()
    S.SetSpaulder(false)
    S.list={}
    S.jorvuld=nil
end
