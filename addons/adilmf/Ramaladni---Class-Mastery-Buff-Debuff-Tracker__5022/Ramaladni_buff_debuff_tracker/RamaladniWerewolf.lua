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
local ipairs,pairs,type,tonumber=ipairs,pairs,type,tonumber
local W={effects={
  {key='bloodHunger',name='Кровавый голод / Blood Hunger',ids={267744},stacks=true},
  {key='feedingFrenzy',name='Безумный пир / Feeding Frenzy',ids={131353},external=true},
  {key='hircinesRage',name='Ярость Хирсина / Hircine\'s Rage',ids={137206}},
  {key='rampage',name='Вспышка ярости / Rampage',ids={267416,267425}},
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
