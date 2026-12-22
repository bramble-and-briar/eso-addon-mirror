-- Off Balance belongs to the current reticle target only. Never identify it by name.
local M=RamaladniMastery
local O={immunityId=134599}
M.OffBalance=O
local DoesUnitExist,AreUnitsEqual=DoesUnitExist,AreUnitsEqual
local GAIN,FADE=EFFECT_RESULT_GAINED,EFFECT_RESULT_FADED
local type,tonumber,tostring=type,tonumber,tostring
local format=string.format
local tag='reticleover'
local duration,immunity=7,15
local bossTags={}
for i=1,MAX_BOSSES do bossTags[i]='boss'..i end
local function ReticleBoss()
  for i=1,#bossTags do
    local boss=bossTags[i]
    if DoesUnitExist(boss) and AreUnitsEqual(boss,tag) then return boss end
  end
end

function O.Reset(s)
  s.ob=nil
  s.targets.reticleover=nil
  s.untilTime,s.cooldownUntil,s.targetCount=0,0,0
  s.timerEstimated,s.cooldownEstimated=false,false
end

local function Publish(s,r,now)
  local green=r.untilTime>now
  s.targets.reticleover=green and r or nil
  s.targetCount=green and 1 or 0
  s.untilTime=green and r.untilTime or 0
  s.timerEstimated=green and r.estimated or false
  s.cooldownUntil=r.red>now and r.red or 0
  s.cooldownEstimated=s.cooldownUntil>0 and not r.observedRed
end

-- Only stable boss slots may restore a prediction after the reticle moves.
-- Replacement of the boss roster invalidates all bindings.
function O.Focus(s,now)
  O.Reset(s)
  if not s.bossRecords or not DoesUnitExist(tag) then return end
  local slot=ReticleBoss()
  local r=slot and s.bossRecords[slot]
  if r and (r.untilTime>now or r.red>now) then
    s.ob=r
    Publish(s,r,now)
  end
end

local function Observe(r,id,start,finish,change,now,uid)
  local red=id==O.immunityId
  local begin=type(start)=='number' and start>0 and start<=now and start or nil
  local ending=type(finish)=='number' and finish>0 and finish or nil
  local scan=change==nil
  if change==FADE then
    if red then
      if r.untilTime>now and not r.observedRed then return false end
      if begin and r.redStart and begin<r.redStart then return false end
      r.red,r.observedRed,r.redFade=0,false,now
    else
      if id~=r.id or r.untilTime==0 or (begin and begin<r.beginTime) then return false end
      -- Early loss starts the estimate at loss, never at the old predicted end.
      if not r.observedRed and not r.redFade then
        r.red=(r.untilTime<now and r.untilTime or now)+immunity
      end
      r.untilTime,r.fade=0,now
    end
    return true
  end
  if ending and ending<=now then return false end
  if uid then r.uid=uid end
  if red then
    if r.redFade and change~=GAIN and (not begin or begin<=r.redFade) then return false end
    if begin and begin<r.beginTime then return false end
    if not ending then
      if r.observedRed or (r.redStart and r.red>now and change~=GAIN) then return false end
      if not begin and change~=GAIN then return false end
      r.red=(begin or now)+immunity
      r.observedRed=false
    else
      if scan and r.observedRed and r.red>=ending then return false end
      r.red,r.observedRed=ending,true
    end
    r.redStart,r.redFade=begin or r.redStart or now,nil
    r.untilTime,r.fade=0,begin or r.fade or now
  else
    if r.fade and change~=GAIN and (not begin or begin<=r.fade) then return false end
    if r.fade and change==GAIN and begin and begin<r.fade then return false end
    if r.observedRed and r.red>now and change~=GAIN then return false end
    if begin and begin<r.beginTime and change~=GAIN and not r.estimated then return false end
    local estimated=not ending
    if estimated then
      if not begin and change~=GAIN then return false end
      if r.id==id and (not begin or begin==r.beginTime) and r.untilTime>now then return false end
      ending=(begin or now)+duration
      if ending<=now then return false end
    end
    if scan and r.untilTime>now then
      if estimated and not r.estimated then return false end
      if not r.estimated and ending<r.untilTime and (not begin or begin<=r.beginTime) then return false end
    end
    if r.id==id and ending==r.untilTime and estimated==r.estimated then return false end
    r.id,r.beginTime,r.untilTime,r.estimated=id,begin or now,ending,estimated
    r.red,r.observedRed=ending+immunity,false
    r.fade,r.redFade,r.redStart=nil,nil,nil
  end
  return true
end

local function Update(s,id,start,finish,change,now,uid)
  local r=s.ob
  if not r then
    if change==FADE then return false end
    r={untilTime=0,red=0,beginTime=0}
    s.ob=r
    local slot=ReticleBoss()
    if slot then
      s.bossRecords=s.bossRecords or {}
      s.bossRecords[slot]=r
    end
  end
  if Observe(r,id,start,finish,change,now,uid) then
    Publish(s,r,now)
    return true
  end
  return false
end

function O.Event(s,id,start,finish,change,unitTag,unitId,now)
  if not s then return false end
  local uid=tonumber(unitId)
  if uid and uid<=0 then uid=nil end
  -- Background boss events may correct a cached timer, never the visible HUD.
  local saved=s.bossRecords and s.bossRecords[unitTag]
  if saved and saved~=s.ob and (not uid or not saved.uid or saved.uid==uid) then
    Observe(saved,id,start,finish,change,now,uid)
    return false
  end
  if not DoesUnitExist(tag) then return false end
  local current=s.ob and s.ob.uid
  if current and uid and uid~=current then return false end
  if not unitTag or unitTag=='' then
    if not uid or current~=uid then return false end
  elseif unitTag~=tag and not AreUnitsEqual(unitTag,tag) then
    return false
  end
  return Update(s,id,start,finish,change,now,uid)
end

function O.Scan(s,id,start,finish,now)
  if s then Update(s,id,start,finish,nil,now) end
end

function O.Describe(s,now)
  if not s then return M.Locale.pick('Потеря равновесия не выбрана.','Off Balance is not selected.') end
  local r=s.ob
  if not r then return M.Locale.pick('Потеря равновесия: неактивна','Off Balance: idle') end
  if s.untilTime>now then
    return format(M.Locale.pick('Потеря равновесия: ID=%s осталось=%.1f с источник=%s','Off Balance: id=%s green=%.1fs source=%s'),tostring(r.id),s.untilTime-now,
      s.timerEstimated and 'estimate' or 'client')
  end
  if s.cooldownUntil>now then
    return format(M.Locale.pick('Потеря равновесия: откат=%.1f с источник=%s','Off Balance: red=%.1fs source=%s'),s.cooldownUntil-now,
      s.cooldownEstimated and 'estimate' or 'client 134599')
  end
  return M.Locale.pick('Потеря равновесия: неактивна','Off Balance: idle')
end
