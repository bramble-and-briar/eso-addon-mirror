-- Automatic werewolf HUD state, separate from purchased Class Mastery.
-- Effect IDs: client observations, ESO Logs and ESO ID Dictionary.
local M=RamaladniMastery
local EM=EVENT_MANAGER
local EVENT_EFFECT_CHANGED=EVENT_EFFECT_CHANGED
local EVENT_WEREWOLF_STATE_CHANGED=EVENT_WEREWOLF_STATE_CHANGED
local EVENT_PLAYER_ACTIVATED=EVENT_PLAYER_ACTIVATED
local REGISTER_FILTER_ABILITY_ID=REGISTER_FILTER_ABILITY_ID
local REGISTER_FILTER_UNIT_TAG=REGISTER_FILTER_UNIT_TAG
local EFFECT_RESULT_FADED=EFFECT_RESULT_FADED
local GetFrameTimeSeconds=GetFrameTimeSeconds
local IsWerewolf=IsWerewolf
local GetUnitPower,GetUnitPowerInfo=GetUnitPower,GetUnitPowerInfo
local GetActiveHotbarCategory,GetSlotAbilityCost=GetActiveHotbarCategory,GetSlotAbilityCost
local WW_POWER=COMBAT_MECHANIC_FLAGS_WEREWOLF
local ULT_POWER=COMBAT_MECHANIC_FLAGS_ULTIMATE
local WW_BAR=HOTBAR_CATEGORY_WEREWOLF
local ULT_SLOT=ACTION_BAR_ULTIMATE_SLOT_INDEX and (ACTION_BAR_ULTIMATE_SLOT_INDEX+1)
local tostring,math,d=tostring,math,d
local ipairs,pairs,type,tonumber=ipairs,pairs,type,tonumber
local W={effects={
  {key='bloodHunger',name=M.Locale.pick('Кровавый голод','Blood Hunger'),ids={267744},stacks=true},
  {key='feedingFrenzy',name=M.Locale.pick('Безумный пир','Feeding Frenzy'),ids={131353},external=true},
  {key='hircinesRage',name=M.Locale.pick('Ярость Хирсина','Hircine\'s Rage'),ids={137206}},
  {key='rampage',name=M.Locale.pick('Вспышка ярости','Rampage'),ids={267416,267425}},
}}
M.Werewolf=W
local byId,records={},{}
for _,meta in ipairs(W.effects) do
  for _,id in ipairs(meta.ids) do byId[id]=meta end
end
local transformed,started,dirty=false,false,true
local syncEvents=M.NewEventSet()
local function Observe(id,finish,stacks)
  local meta=byId[id]
  if not meta or (not transformed and not meta.external) then return end
  if type(finish)~='number' or finish<=GetFrameTimeSeconds() then return end
  local count=meta.stacks and (tonumber(stacks) or 0) or 0
  local old=records[id]
  if old and old.finish==finish and old.stacks==count then return end
  records[id]={id=id,finish=finish,stacks=count}
  dirty=true
end
local function OnEffect(_,change,_,_,_,_,finish,stacks,_,_,_,_,_,_,_,id)
  -- ID and target are selected by the engine; fade is a state transition.
  if change==EFFECT_RESULT_FADED then
    if records[id] then records[id]=nil;dirty=true end
  else Observe(id,finish,stacks) end
end
local function SyncForm(isWerewolf)
  local nextForm=isWerewolf==true
  if transformed~=nextForm then
    transformed=nextForm;dirty=true
    if not transformed then
      for id in pairs(records) do
        if not byId[id].external then records[id]=nil end
      end
    end
  end
  syncEvents(function(Add)
    for id,meta in pairs(byId) do
      if transformed or meta.external then
        Add('RamaladniWW_Effect_'..id,EVENT_EFFECT_CHANGED,OnEffect,
          REGISTER_FILTER_ABILITY_ID,id,REGISTER_FILTER_UNIT_TAG,'player')
      end
    end
  end)
end
function W.Start()
  if started then return end
  started=true
  EM:RegisterForEvent('RamaladniWW_Form',EVENT_WEREWOLF_STATE_CHANGED,function(_,form) SyncForm(form) end)
  EM:RegisterForEvent('RamaladniWW_Activated',EVENT_PLAYER_ACTIVATED,function() SyncForm(IsWerewolf()) end)
  SyncForm(IsWerewolf())
end
function W.IsTransformed() return transformed end
function W.RefreshForm()
  -- Safety net for missed or reordered form events; only resubscribe on a change.
  local form=IsWerewolf()==true
  if transformed~=form then SyncForm(form) end
end
local function IsFuryValue(value,maximum,effective)
  return type(value)=='number' and value>=0 and value<=1000 and
    (maximum==1000 or effective==1000)
end
function W.GetFury()
  if not transformed then return nil end
  if WW_POWER and GetUnitPower then
    local v,m,e=GetUnitPower('player',WW_POWER)
    if IsFuryValue(v,m,e) then return math.floor(v),'werewolf' end
  end
  -- Alternative documented pool query, only accept the explicit werewolf type.
  if WW_POWER and GetUnitPowerInfo then
    for i=1,16 do
      local t,v,m,e=GetUnitPowerInfo('player',i)
      if t==nil then break end
      if t==WW_POWER and IsFuryValue(v,m,e) then return math.floor(v),'pool' end
    end
  end
  -- The transformed ultimate slot may expose Fury as the ultimate resource.
  -- Only accept the 1000-point pool on the actual werewolf hotbar and with a
  -- 1000-point slot cost; never display a normal ultimate count as Fury.
  if ULT_POWER and WW_BAR and ULT_SLOT and GetUnitPower and GetActiveHotbarCategory and GetSlotAbilityCost and GetActiveHotbarCategory()==WW_BAR then
    if GetSlotAbilityCost(ULT_SLOT,ULT_POWER,WW_BAR)==1000 then
      local v,m,e=GetUnitPower('player',ULT_POWER)
      if IsFuryValue(v,m,e) then return math.floor(v),'werewolf ultimate' end
    end
  end
  return nil
end
function W.DebugFury()
  d(M.Locale.pick('Ramaladni — ярость: форма=','Ramaladni Fury: form=')..tostring(IsWerewolf())..M.Locale.pick(' отслеживается=',' tracked=')..tostring(transformed)..M.Locale.pick(' панель=',' hotbar=')..tostring(GetActiveHotbarCategory and GetActiveHotbarCategory())..M.Locale.pick(' панель оборотня=',' WWbar=')..tostring(WW_BAR))
  if GetUnitPower then
    if WW_POWER then local a,b,c=GetUnitPower('player',WW_POWER);d(M.Locale.pick('Ярость: ','WW power: ')..tostring(a)..' / '..tostring(b)..' / '..tostring(c)) end
    if ULT_POWER then local a,b,c=GetUnitPower('player',ULT_POWER);d(M.Locale.pick('Суперспособность: ','ULT power: ')..tostring(a)..' / '..tostring(b)..' / '..tostring(c)) end
  end
  if GetSlotAbilityCost and ULT_SLOT and WW_BAR and transformed then
    if WW_POWER then d(M.Locale.pick('Стоимость в ярости: ','WW slot cost: ')..tostring(GetSlotAbilityCost(ULT_SLOT,WW_POWER,WW_BAR))) end
    if ULT_POWER then d(M.Locale.pick('Стоимость суперспособности: ','ULT slot cost: ')..tostring(GetSlotAbilityCost(ULT_SLOT,ULT_POWER,WW_BAR))) end
  end
  if GetUnitPowerInfo then
    for i=1,16 do
      local t,v,m,e=GetUnitPowerInfo('player',i)
      if t==nil then break end
      d(M.Locale.pick('Ресурс ','Pool ')..i..' type='..tostring(t)..': '..tostring(v)..' / '..tostring(m)..' / '..tostring(e))
    end
  end
  local v,source=W.GetFury();d(M.Locale.pick('Выбранная ярость: ','Fury selected: ')..tostring(v)..M.Locale.pick(' источник=',' source=')..tostring(source))
end
function W.ObserveScan(id,_,finish,stacks)
  -- No extra GetNumBuffs loop. Do not treat a missing scan entry as a fade:
  -- some effects are exposed by the effect event but not by the buff list.
  if byId[id] then Observe(id,finish,stacks) end
end
function W.GetActive(meta,now)
  local best
  for _,id in ipairs(meta.ids) do
    local record=records[id]
    if record and record.finish>now and (not best or record.finish>best.finish) then best=record end
  end
  return best
end
function W.ConsumeChanges(now)
  for id,record in pairs(records) do
    if record.finish<=now then records[id]=nil;dirty=true end
  end
  local changed=dirty
  dirty=false
  return changed
end
