-- Necromancer Class Mastery
local M=RamaladniMastery
local EFFECT_RESULT_FADED=EFFECT_RESULT_FADED
local HideState=M.shared.HideState
local runtime={}
M.modules["Necromancer"]=runtime
do
local e={key="Necromancer:Nothing Wasted",class="Necromancer",en="Nothing Wasted",title="Бережливость / Nothing Wasted",passiveId=263448,candidateIDs={263461},ownUnit='player',model="stacks_percent",value=2,cap=10,target=false,kind="stacks_percent+timer",mechanic="2% Max Health and Weapon/Spell Damage per stack, max 10 = 20%; decay 2 stacks per interval",durationRule="12 sec per stack duration/decay cycle per Update 51; actual buff endTime if game exposes"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end
do
local e={key="Necromancer:Malevolent Promise",class="Necromancer",en="Malevolent Promise",title="Зловещее обещание / Malevolent Promise",passiveId=263465,candidateIDs={263468},ownUnit='reticleover',model="observed_stacks",value=0,cap=0,target=true,kind="target_mark_timer",mechanic="Marks nearest non-player enemy for corpse-consuming use",durationRule="6 sec mark; once every 2 sec"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end
do
local e={key="Necromancer:Cycle Unending",class="Necromancer",en="Cycle Unending",title="Вечный цикл / Cycle Unending",passiveId=263509,candidateIDs={263532},ownUnit='player',sourceType=COMBAT_UNIT_TYPE_PLAYER_PET,model="target_health_percent",value=1,cap=25,target=false,kind="conditional_percent+timer",mechanic="1% damage per 1% Health advantage versus target, max 25% PvE /10% PvP",durationRule="25 sec"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end
do
local e={key="Necromancer:Pound of Flesh",class="Necromancer",en="Pound of Flesh",title="Кровавая подать / Pound of Flesh",passiveId=263549,candidateIDs={263552,263553},classEvents=true,model="player_missing_health",value=10,cap=0,target=false,kind="conditional_chance+proc_counter",mechanic="10% base chance plus 1% for each missing Health percent, heal based on Max Health and restores 5% missing Stamina",durationRule="Proc at most once per sec, not an ongoing buff"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end
do
local e={key="Necromancer:Veil's Forfeit",class="Necromancer",en="Veil's Forfeit",title="Отречение завесы / Veil's Forfeit",passiveId=263554,candidateIDs={263555,268256},classEvents=true,trackVulnerability=true,model="observed_stacks",value=0,cap=0,target=false,kind="conditional_window_timer+debuff_extension",mechanic="Directly heal target below 66% to allow corpse-consuming use; extends your Major Vulnerability by 50%",durationRule="10 sec special window; Major Vulnerability actual endTime"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end

-- The client reports the count even on FADED. Only a live change starts
-- a new estimate. A first scan after reload cannot tell the age of a stack.
local NOTHING_DURATION=12
M.byKey['Necromancer:Nothing Wasted'].observeOwn=function(state,change,start,finish,stacks,now)
  if not change and state.ignoreFadedScan then return end
  if change then state.ignoreFadedScan=false end
  if change==EFFECT_RESULT_FADED or stacks<=0 then
    state.ignoreFadedScan=true
    HideState(state)
    state.observedId,state.lastBegin,state.eventStacks=nil,nil,nil
    return
  end
  local changed=stacks~=state.stacks
  if finish>now then
    state.untilTime,state.timerEstimated=finish,false
  elseif change and state.eventStacks~=stacks then
    state.untilTime,state.timerEstimated=now+NOTHING_DURATION,true
  elseif changed or state.untilTime<=now then
    state.untilTime,state.timerEstimated=0,false
  end
  if change then state.eventStacks=stacks end
  state.stacks,state.activeFlag=stacks,true
  state.observedId,state.lastBegin=263461,start
end

local promise=M.byKey['Necromancer:Malevolent Promise']
function promise.clearMark(state)
  state.targets.reticleover=nil
  state.observedId,state.lastBegin,state.targetCount=nil,nil,0
  state.fadedBegin=nil
  HideState(state)
end
function promise.observeOwn(state,change,start,finish,stacks,now,unitId)
  local target=state.targets.reticleover
  if target and start>0 and start<target.beginTime then return end
  if change==EFFECT_RESULT_FADED then
    if target and target.unitId and unitId~=0 and unitId~=target.unitId then return end
    local faded=target and target.beginTime or start
    promise.clearMark(state)
    state.fadedBegin=faded
  elseif finish>now then
    -- A scan may briefly contain the previous mark after a fade or refresh.
    if not change and state.fadedBegin and start<=state.fadedBegin then return end
    if target and not change and start==target.beginTime and finish<=target.untilTime then return end
    target=target or {}
    if change or start~=target.beginTime then target.unitId=unitId end
    target.beginTime,target.untilTime=start,finish
    state.targets.reticleover=target
    state.observedId,state.lastBegin,state.targetCount=263468,start,1
    state.untilTime,state.timerEstimated,state.fadedBegin=finish,false,nil
  end
end

-- Cycle Unending is granted to the player by a summoned creature.
local cycle=M.byKey['Necromancer:Cycle Unending']
local EFFECT_RESULT_GAINED=EFFECT_RESULT_GAINED
local DoesUnitExist,IsUnitAttackable,IsUnitPlayer=DoesUnitExist,IsUnitAttackable,IsUnitPlayer
local GetUnitPower,HEALTH=GetUnitPower,COMBAT_MECHANIC_FLAGS_HEALTH
local pairs,min,max,format=pairs,math.min,math.max,string.format

-- Different summons can overlap. A fade belongs to one slot, not the whole buff.
function cycle.observeOwn(state,change,start,finish,stacks,now,unitId,slot)
  local slots=state.cycleSlots
  if not slots then
    slots={}
    state.cycleSlots=slots
  end
  local old=slots[slot]
  if change==EFFECT_RESULT_FADED then
    if not old then return end
    if start>0 and start<old.start then
      old.previousEnd=nil
      return
    end
    -- A reused slot can report the old expiration without its start time.
    if start~=old.start and old.previousEnd and old.previousEnd<=now and old.finish>now then
      old.previousEnd=nil
      return
    end
    slots[slot]=nil
  elseif finish>now then
    if old and finish<=old.finish then return end
    local previousEnd
    if old and change==EFFECT_RESULT_GAINED and old.finish>now then previousEnd=old.finish end
    slots[slot]={start=start,finish=finish,previousEnd=previousEnd}
  else
    return
  end
  local latest
  for index,record in pairs(slots) do
    if record.finish<=now then
      slots[index]=nil
    elseif not latest or record.finish>latest.finish then
      latest=record
    end
  end
  state.untilTime=latest and latest.finish or 0
  state.lastBegin=latest and latest.start
  state.observedId=latest and 263532
  state.timerEstimated=false
end

local flesh=M.byKey['Necromancer:Pound of Flesh']
local veil=M.byKey["Necromancer:Veil's Forfeit"]
local LeadNow=M.shared.LeadNow
local ipairs,tostring,ceil,floor=ipairs,tostring,math.ceil,math.floor
local EVENT_COMBAT_EVENT,EVENT_EFFECT_CHANGED=EVENT_COMBAT_EVENT,EVENT_EFFECT_CHANGED
local ID_FILTER=REGISTER_FILTER_ABILITY_ID
local RESULT_FILTER=REGISTER_FILTER_COMBAT_RESULT
local SOURCE_FILTER=REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE
local TARGET_FILTER=REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE
local PLAYER=COMBAT_UNIT_TYPE_PLAYER
local heals={ACTION_RESULT_HEAL,ACTION_RESULT_CRITICAL_HEAL}
local sync=M.NewEventSet()
local hits,lastHeal=0,-1
local windows={}

function flesh.resetCount()
  hits,lastHeal=0,-1
end

-- Count only the healing half of the proc. Stamina restoration is separate.
local function OnFleshHeal(_,_,err,_,_,_,_,_,_,_,amount)
  if err or amount<=0 then return end
  local now=LeadNow()
  if now-lastHeal<1 then return end
  hits,lastHeal=hits+1,now
end

-- A recipient can be a group member with no stable reticle tag.
local function OnVeil(_,change,slot,_,tag,start,finish,_,_,_,_,_,_,_,uid,id)
  local recipient=uid~=0 and uid or tag
  local key=id..'/'..recipient..'/'..slot
  local old=windows[key]
  if old and start>0 and start<old.start then return end
  if change==EFFECT_RESULT_FADED then
    windows[key]=nil
  elseif finish>LeadNow() then
    windows[key]={start=start,finish=finish}
  end
end

function runtime.SyncEvents(selected)
  if not selected[flesh.key] then flesh.resetCount() end
  if not selected[veil.key] then windows={} end
  sync(function(Add)
    if selected[flesh.key] then
      for _,id in ipairs(flesh.candidateIDs) do
        for _,result in ipairs(heals) do
          Add('RamaladniFlesh_'..id..'_'..result,EVENT_COMBAT_EVENT,OnFleshHeal,
            ID_FILTER,id,RESULT_FILTER,result,TARGET_FILTER,PLAYER,SOURCE_FILTER,PLAYER)
        end
      end
    end
    if selected[veil.key] then
      for _,id in ipairs(veil.candidateIDs) do
        Add('RamaladniVeil_'..id,EVENT_EFFECT_CHANGED,OnVeil,ID_FILTER,id,SOURCE_FILTER,PLAYER)
      end
    end
  end)
end

local function FleshDisplay(state)
  local hp,limit=GetUnitPower('player',HEALTH)
  if not limit or limit<=0 or not hp or hp<=0 then
    state.primaryText=nil
    HideState(state)
    return true,nil
  end
  local chance=min(100,max(10,floor(110.5-100*hp/limit)))
  state.primaryText='x'..hits
  state.activeFlag=true
  return true,chance..'%'
end

local function VeilDisplay(state,now)
  local latest=0
  for key,w in pairs(windows) do
    if w.finish<=now then windows[key]=nil
    elseif w.finish>latest then latest=w.finish end
  end
  state.untilTime=latest
  state.timerEstimated=false
  local remaining=(state.vulnerabilityEnd or 0)-now
  state.activeFlag=remaining>0
  return true,remaining>0 and ('V'..ceil(remaining)) or nil
end

function runtime.Display(key,state,now)
  if key==flesh.key then return FleshDisplay(state) end
  if key==veil.key then return VeilDisplay(state,now) end
  if key~=cycle.key then return false,nil end
  if state.untilTime<=now then
    state.cycleSlots,state.observedId,state.lastBegin=nil,nil,nil
    HideState(state)
    return true,nil
  end
  if not DoesUnitExist('reticleover') or not IsUnitAttackable('reticleover') then return true,nil end
  local hp,cap=GetUnitPower('reticleover',HEALTH)
  if not hp or not cap or hp<=0 or cap<=0 then return true,nil end
  local selfHP,selfCap=GetUnitPower('player',HEALTH)
  if not selfHP or not selfCap or selfHP<=0 or selfCap<=0 then return true,nil end
  local limit=IsUnitPlayer('reticleover') and 10 or cycle.cap
  local bonus=min(limit,max(0,100*(selfHP/selfCap-hp/cap)))
  local text=format('%.1f',bonus):gsub('%.0$','')
  return true,text..'%'
end
