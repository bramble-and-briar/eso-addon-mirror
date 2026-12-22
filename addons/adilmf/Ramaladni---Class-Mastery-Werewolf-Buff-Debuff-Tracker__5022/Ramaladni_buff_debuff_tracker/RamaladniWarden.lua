-- Warden Class Mastery
local M=RamaladniMastery
local d = d
local ipairs = ipairs
local math = math
local pairs = pairs
local string = string
local tostring = tostring
local ACTION_RESULT_BLOCKED_DAMAGE = ACTION_RESULT_BLOCKED_DAMAGE
local ACTION_RESULT_CRITICAL_DAMAGE = ACTION_RESULT_CRITICAL_DAMAGE
local ACTION_RESULT_DAMAGE = ACTION_RESULT_DAMAGE
local ACTION_RESULT_DAMAGE_SHIELDED = ACTION_RESULT_DAMAGE_SHIELDED
local ACTION_RESULT_DOT_TICK = ACTION_RESULT_DOT_TICK
local ACTION_RESULT_DOT_TICK_CRITICAL = ACTION_RESULT_DOT_TICK_CRITICAL
local ACTION_RESULT_EFFECT_FADED = ACTION_RESULT_EFFECT_FADED
local next = next
local REGISTER_FILTER_UNIT_TAG = REGISTER_FILTER_UNIT_TAG
local ACTION_RESULT_EFFECT_GAINED_DURATION = ACTION_RESULT_EFFECT_GAINED_DURATION
local COMBAT_UNIT_TYPE_PLAYER = COMBAT_UNIT_TYPE_PLAYER
local EFFECT_RESULT_FADED = EFFECT_RESULT_FADED
local EVENT_COMBAT_EVENT = EVENT_COMBAT_EVENT
local EVENT_EFFECT_CHANGED = EVENT_EFFECT_CHANGED
local REGISTER_FILTER_ABILITY_ID = REGISTER_FILTER_ABILITY_ID
local REGISTER_FILTER_COMBAT_RESULT = REGISTER_FILTER_COMBAT_RESULT
local REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE = REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE
local SLASH_COMMANDS = SLASH_COMMANDS
local shared=M.shared
local SkillState,LeadNow,HideState=shared.SkillState,shared.LeadNow,shared.HideState
local runtime={}
M.modules["Warden"]=runtime
do
local e={key="Warden:Tundra's Maw",class="Warden",en="Tundra's Maw",title="Утроба тундры / Tundra's Maw",passiveId=263519,candidateIDs={145977,263825},model="warden_proc",value=20,cap=0,target=true,kind="major_brittle_timer",mechanic="Own Major Brittle on the current reticle target",durationRule="Client endTime regardless of original duration"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end
do
local e={key="Warden:Wild Adaptation",class="Warden",en="Wild Adaptation",title="Приспособляемость леса / Wild Adaptation",passiveId=263520,candidateIDs={263826},model="target_status_number",value=333,cap=5,target=true,kind="target_status_count+numeric",mechanic="333 Weapon/Spell Damage per distinct recognized status effect on the current target, maximum +1665",durationRule="No intrinsic timer; do not count generic debuffs as statuses"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end
do
local e={key="Warden:Glacial Obstinance",class="Warden",en="Glacial Obstinance",title="Ледяная непреклонность / Glacial Obstinance",passiveId=263521,candidateIDs={267305},model="warden_proc",value=15,cap=0,target=false,kind="percent+timer",mechanic="Bond with Nature triggered by Winter Embrace cast + healing at full HP, own mastery proc only",durationRule="Client endTime only"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end
do
local e={key="Warden:Green-Keeper's Hide",class="Warden",en="Green-Keeper's Hide",title="Покров хранителя лесов / Green-Keeper's Hide",passiveId=263522,candidateIDs={263828},model="attacker_status_percent",value=3,cap=5,target=false,kind="attacker_status_count+percent",mechanic="-3% incoming damage per distinct status effect on the attacker, up to -15%; attacker must be identified",durationRule="No intrinsic timer"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end
do
local e={key="Warden:Bountiful Harvest",class="Warden",en="Bountiful Harvest",title="Обильная жатва / Bountiful Harvest",passiveId=263523,candidateIDs={61709,263829,263830,268257,268258},model="warden_proc",value=0,cap=0,target=false,kind="major_heroism_timer",mechanic="Own 3s Major Heroism on player",durationRule="Actual ESO endTime (never infer 3 sec from a generic Major Heroism cast)"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end

local WARDEN_TUNDRA="Warden:Tundra's Maw"
local WARDEN_WILD='Warden:Wild Adaptation'
local WARDEN_GLACIAL='Warden:Glacial Obstinance'
local WARDEN_HIDE="Warden:Green-Keeper's Hide"
local WARDEN_HARVEST='Warden:Bountiful Harvest'
local warden={units={}}
local function WardenLearned(key)
  return SkillState(M.byKey[key])==true
end
-- These two indicators share the regular HUD scans. Candidate IDs alone
-- cannot distinguish a mastery from another source of the same named effect.
local function BindTimedAura(key,tenths)
  local meta=M.byKey[key]
  local ids={}
  for _,id in ipairs(meta.candidateIDs) do ids[id]=true end
  local proc={estimated=false}
  meta.timedAura={ids=ids,tenths=tenths,proc=proc}
end
BindTimedAura(WARDEN_TUNDRA)
BindTimedAura(WARDEN_HARVEST,30)

local glacial=M.byKey[WARDEN_GLACIAL]
glacial.ownUnit='player'
function glacial.observeOwn(state,change,start,finish,_,now,_,slot)
  if change==EFFECT_RESULT_FADED then
    if state.glacialSlot~=slot or (start>0 and start<state.lastBegin) then return end
    state.ignoreFadedScan=state.lastBegin
    state.glacialSlot=nil
    HideState(state)
  elseif finish>now then
    if not change and state.ignoreFadedScan==start then return end
    if state.untilTime>now and state.lastBegin and start<state.lastBegin then return end
    state.lastBegin,state.glacialSlot,state.untilTime=start,slot,finish
    state.activeFlag,state.timerEstimated=true,false
    state.ignoreFadedScan=nil
  end
end

local statusIds={
  [18084]='Burning',[95136]='Chilled',[95134]='Concussed',
  [21929]='Poisoned',[178127]='Diseased',[148801]='Hemorrhaging',
  [178123]='Sundered',[178118]='Overcharged',
}
local focus={visible={},ids=statusIds}
M.byKey[WARDEN_WILD].classEvents=true
M.byKey[WARDEN_WILD].statusFocus=focus
M.byKey[WARDEN_HIDE].classEvents=true

-- The shared reticle scan supplies visible statuses and invalidates the
-- event ID on every target change, including switches between namesakes.
function focus.begin(changed,missing)
  if changed or missing then focus.id=nil end
  focus.present=not missing
  for id in pairs(focus.visible) do focus.visible[id]=nil end
end
local function IdentifyTarget(_,change,_,_,_,_,_,_,_,_,_,_,_,_,unitId)
  if change~=EFFECT_RESULT_FADED and unitId>0 then focus.id=unitId end
end

local function NewBucket(uid,now)
  local count,oldest,at=0,nil,math.huge
  for k,b in pairs(warden.units) do
    if b.latest<=now then
      warden.units[k]=nil
    else
      count=count+1
      if b.latest<at then oldest,at=k,b.latest end
    end
  end
  if count>=64 then warden.units[oldest]=nil end
  local bucket={ends={},latest=now}
  warden.units[uid]=bucket
  return bucket
end
-- Duration is in milliseconds. A tick or a stack count is not a duration.
local function StatusDuration(_,_,err,_,_,_,_,_,targetName,_,ms,_,_,_,_,uid,id)
  if err or uid<=0 or ms<=0 then return end
  local now=LeadNow()
  local b=warden.units[uid] or NewBucket(uid,now)
  b.name=targetName
  local finish=now+ms/1000
  b.ends[id]=finish
  b.latest=math.max(b.latest,finish)
end
local function StatusFade(_,_,err,_,_,_,_,_,_,_,_,_,_,_,_,uid,id)
  if err then return end
  local b=warden.units[uid]
  if b then
    b.ends[id]=nil
    if not next(b.ends) then warden.units[uid]=nil end
  end
  if uid==focus.id then focus.visible[id]=nil end
end
-- On reacquisition a visible status and its deadline can disambiguate
-- units. Never transfer statuses by matching enemy names alone.
local function FocusId(now)
  if focus.id then return focus.id end
  if not next(focus.visible) then return end
  local match
  for uid,b in pairs(warden.units) do
    for id,finish in pairs(focus.visible) do
      local expiry=b.ends[id]
      if b.name==focus.name and expiry and expiry>now and math.abs(expiry-finish)<0.25 then
        if match and match~=uid then return nil end
        match=uid
        break
      end
    end
  end
  return match
end
local function StatusCount(uid,visible,now)
  local b=warden.units[uid]
  local n=0
  for id in pairs(statusIds) do
    if (visible and (visible[id] or 0)>now) or (b and (b.ends[id] or 0)>now) then
      n=n+1
      if n==5 then break end
    end
  end
  return n
end
local function WardenIncoming(_,_,err,_,_,_,_,_,_,_,amount,_,_,_,source,target)
  if err or amount<=0 or source==target then return end
  warden.attackerId=source>0 and source or nil
end
local damageResults={ACTION_RESULT_DAMAGE,ACTION_RESULT_CRITICAL_DAMAGE,
  ACTION_RESULT_DOT_TICK,ACTION_RESULT_DOT_TICK_CRITICAL,
  ACTION_RESULT_BLOCKED_DAMAGE,ACTION_RESULT_DAMAGE_SHIELDED}
local function WardenDebug(input)
  if input=='debug' then warden.debug=not warden.debug end
  local now=LeadNow()
  local id=FocusId(now)
  d(string.format(M.Locale.pick('Хранитель: цель=%s бонус=%d атакующий=%s снижение=%d%%','Warden: focus=%s bonus=%d attacker=%s reduction=%d%%'),
    tostring(id),StatusCount(id,focus.visible,now)*333,tostring(warden.attackerId),
    StatusCount(warden.attackerId,nil,now)*3))
  if warden.debug then
    for uid,b in pairs(warden.units) do
      for ability,finish in pairs(b.ends) do
        if finish>now then d(string.format('%s %s %.1fs',tostring(uid),M.Locale.effect(statusIds[ability]),finish-now)) end
      end
    end
  end
end

local syncEvents=M.NewEventSet()
runtime.SyncEvents=function(selected)
  for _,key in ipairs({WARDEN_TUNDRA,WARDEN_HARVEST}) do
    if not selected[key] then
      local proc=M.byKey[key].timedAura.proc
      proc.untilTime,proc.observedId,proc.active=0,nil,false
    end
  end
  local wild,hide=selected[WARDEN_WILD],selected[WARDEN_HIDE]
  if not wild then focus.begin(true,true) end
  if not hide then warden.attackerId=nil end
  if not wild and not hide then warden.units={} end
  syncEvents(function(Add)
    if wild or hide then
      for id in pairs(statusIds) do
        Add('RamaladniWardenDuration_'..id,EVENT_COMBAT_EVENT,StatusDuration,
          REGISTER_FILTER_ABILITY_ID,id,REGISTER_FILTER_COMBAT_RESULT,ACTION_RESULT_EFFECT_GAINED_DURATION)
        Add('RamaladniWardenFade_'..id,EVENT_COMBAT_EVENT,StatusFade,
          REGISTER_FILTER_ABILITY_ID,id,REGISTER_FILTER_COMBAT_RESULT,ACTION_RESULT_EFFECT_FADED)
      end
    end
    if wild then
      Add('RamaladniWardenFocus',EVENT_EFFECT_CHANGED,IdentifyTarget,REGISTER_FILTER_UNIT_TAG,'reticleover')
    end
    if hide then
      for _,result in ipairs(damageResults) do
        Add('RamaladniWardenIncoming_'..result,EVENT_COMBAT_EVENT,WardenIncoming,
          REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER,REGISTER_FILTER_COMBAT_RESULT,result)
      end
    end
  end)
end
runtime.Init=function()
  SLASH_COMMANDS['/rmwarden']=WardenDebug
end

local function WardenDisplay(key,state,now)
  state.cooldownUntil=0
  if not WardenLearned(key) then HideState(state);return true,nil end
  if key==WARDEN_WILD or key==WARDEN_HIDE then
    HideState(state)
    local wild=key==WARDEN_WILD
    if wild and not focus.present or not wild and not warden.attackerId then return true,nil end
    local n
    if wild then
      n=StatusCount(FocusId(now),focus.visible,now)
    else
      n=StatusCount(warden.attackerId,nil,now)
    end
    state.activeFlag=n>0
    return true,tostring(n*M.byKey[key].value)..(wild and '' or '%')
  end
  if key==WARDEN_GLACIAL then
    if state.untilTime>now then return true,'15%' end
    HideState(state)
    return true,nil
  end
  local proc=M.byKey[key].timedAura.proc
  if proc.active and proc.untilTime>now then
    state.activeFlag=true;state.untilTime=proc.untilTime
    state.timerEstimated=proc.estimated==true
    if key==WARDEN_TUNDRA then return true,'20%' end
    return true,nil
  end
  HideState(state)
  return true,nil
end
runtime.Display=WardenDisplay
