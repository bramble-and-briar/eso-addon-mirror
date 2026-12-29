-- Ramaladni Sorcerer mastery runtime.
local M=RamaladniMastery
local TEXT_ALIGN_BOTTOM = TEXT_ALIGN_BOTTOM
local TEXT_ALIGN_LEFT = TEXT_ALIGN_LEFT
local d = d
local ipairs = ipairs
local math = math
local pairs = pairs
local string = string
local tonumber = tonumber
local tostring = tostring
local type = type
local BOTTOMLEFT = BOTTOMLEFT
local COMBAT_MECHANIC_FLAGS_HEALTH = COMBAT_MECHANIC_FLAGS_HEALTH
local COMBAT_MECHANIC_FLAGS_MAGICKA = COMBAT_MECHANIC_FLAGS_MAGICKA
local COMBAT_MECHANIC_FLAGS_STAMINA = COMBAT_MECHANIC_FLAGS_STAMINA
local COMBAT_MECHANIC_FLAGS_ULTIMATE = COMBAT_MECHANIC_FLAGS_ULTIMATE
local COMBAT_UNIT_TYPE_PLAYER = COMBAT_UNIT_TYPE_PLAYER
local CT_LABEL = CT_LABEL
local DoesUnitExist = DoesUnitExist
local EFFECT_RESULT_FADED = EFFECT_RESULT_FADED
local EFFECT_RESULT_FULL_REFRESH = EFFECT_RESULT_FULL_REFRESH
local EFFECT_RESULT_GAINED = EFFECT_RESULT_GAINED
local EFFECT_RESULT_UPDATED = EFFECT_RESULT_UPDATED
local EVENT_ACTION_SLOT_ABILITY_USED = EVENT_ACTION_SLOT_ABILITY_USED
local EVENT_COMBAT_EVENT = EVENT_COMBAT_EVENT
local EVENT_EFFECT_CHANGED = EVENT_EFFECT_CHANGED
local GetAbilityBaseCostInfo = GetAbilityBaseCostInfo
local GetNumSkillAbilities = GetNumSkillAbilities
local GetNumSkillLines = GetNumSkillLines
local GetSkillAbilityId = GetSkillAbilityId
local GetSkillAbilityInfo = GetSkillAbilityInfo
local GetSlotBoundId = GetSlotBoundId
local GetSpecificSkillAbilityKeysByAbilityId = GetSpecificSkillAbilityKeysByAbilityId
local GetUnitName = GetUnitName
local GetUnitPower = GetUnitPower
local REGISTER_FILTER_ABILITY_ID = REGISTER_FILTER_ABILITY_ID
local REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE = REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE
local REGISTER_FILTER_UNIT_TAG = REGISTER_FILTER_UNIT_TAG
local SKILL_TYPE_CLASS = SKILL_TYPE_CLASS
local WINDOW_MANAGER = WINDOW_MANAGER
local shared=M.shared
local SkillState,LeadNow,HideState=shared.SkillState,shared.LeadNow,shared.HideState
local lead=shared.lead
local runtime={}
M.modules["Sorcerer"]=runtime
do
local e={key="Sorcerer:Conservation of Energy",class="Sorcerer",en="Conservation of Energy",title="Сохранение энергии / Conservation of Energy",passiveId=263870,candidateIDs={263877,263901},model="observed_stacks",value=0,cap=0,target=false,kind="instant_proc_counter",mechanic="Rank 2 Blood Magic: any paid non-cost-per-tick ability restores Magicka and Stamina; exact amount scales with maximum resources",durationRule="Instant activation; count observed eligible casts, no invented timer"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end
do
local e={key="Sorcerer:Font of Power",class="Sorcerer",en="Font of Power",title="Источник силы / Font of Power",passiveId=263871,candidateIDs={263878},model="conditional_percent",value=15,cap=0,target=false,kind="dynamic_percent+timer",mechanic="Rank 2 Dark Magic prerequisite: Sorcerer skill grants +15% Weapon/Spell Damage plus 1% per complete 1750 maximum Magicka or Stamina (higher value)",durationRule="10 sec from eligible Sorcerer ability; calculated from actual use, marked estimated unless ESO reports endTime"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end
do
local e={key="Sorcerer:Static Reverberation",class="Sorcerer",en="Static Reverberation",title="Статический резонанс / Static Reverberation",passiveId=263872,candidateIDs={263928},model="observed_stacks",value=5,cap=0,target=false,kind="conditional_chance",mechanic="5% +1% per 1% missing target HP; divided by (1 + own active permanent pets), 1441 Shock Damage",durationRule="Instant damage proc; internal minimum 0.3 sec between procs; no aura timer"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end
do
local e={key="Sorcerer:Calculated Defense",class="Sorcerer",en="Calculated Defense",title="Расчётливая оборона / Calculated Defense",passiveId=263873,candidateIDs={264991,268274},model="timed_percent",value=6,cap=0,target=false,kind="two_phase_timer+percent",mechanic="0.5 sec shield when Sorcerer ability or cast-time skill begins; if shield survives, self/nearby group +6% Weapon/Spell Damage",durationRule="0.5 sec shield; 20 sec bonus ONLY when actual own mastery proc is observed"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end
do
local e={key="Sorcerer:Sphere of Influence",class="Sorcerer",en="Sphere of Influence",title="Сфера влияния / Sphere of Influence",passiveId=263874,candidateIDs={263915,268275},model="observed_stacks",value=225,cap=0,target=false,kind="two_timer+numeric",mechanic="Casting a shield on self/ally: an extra 4 sec shield and +225 Health/Magicka/Stamina Recovery for 12 sec",durationRule="Separate observable 4 sec shield and 12 sec recovery phases"}
e.title=M.Locale.title(e.title)
M.byKey[e.key]=e
M.all[#M.all+1]=e
M.byClass[e.class][#M.byClass[e.class]+1]=e
end

-- SORCERER ONLY. All calculations below are segregated from
-- Warden, DK, Arcanist and other mastery runtimes. Avoid generic group
-- aura IDs: they do not prove this Sorcerer's mastery was responsible.
-- HideState comes from the core shared interface
local SORC_CONSERVATION='Sorcerer:Conservation of Energy'
local SORC_FONT='Sorcerer:Font of Power'
local SORC_STATIC='Sorcerer:Static Reverberation'
local SORC_DEFENSE='Sorcerer:Calculated Defense'
local SORC_SPHERE='Sorcerer:Sphere of Influence'
local SORC_KEYS={SORC_CONSERVATION,SORC_FONT,SORC_STATIC,SORC_DEFENSE,SORC_SPHERE}
local sorc={debug=false,casts=0,paid=0,classCasts=0,
  conservation={at=-100,count=0,lastId=0},font={untilTime=0,observed=false,lastId=0},
  static={at=-100,count=0,lastId=0},
  defense={ [264991]={finish=0}, [268274]={finish=0} },
  sphere={ [263915]={finish=0}, [268275]={finish=0} },
  recentCastAt=-100,unknownPets=nil,
  lastAbility=0,lastCost=0,lastPerTick=nil,lastClass=nil}
local function SorcPrint(message)
  d(M.Locale.pick('|c8AB5FFRamaladni Чародей|r ','|c8AB5FFRamaladni Sorc|r ')..tostring(message))
end
local function SorcLearned(key)
  return SkillState(M.byKey[key])==true
end
local function SorcMaxPower(powerType)
  if not (powerType) then return nil end
  local _,maximum,effective=GetUnitPower('player',powerType)
  if type(effective)=='number' and effective>0 then return effective end
  if type(maximum)=='number' and maximum>0 then return maximum end
  return nil
end
local function SorcRank2(names)

  for line=1,GetNumSkillLines(SKILL_TYPE_CLASS) do
    for i=1,GetNumSkillAbilities(SKILL_TYPE_CLASS,line) do
      local name,_,earnedRank,_,_,purchased,_,rank=
        GetSkillAbilityInfo(SKILL_TYPE_CLASS,line,i)
      if type(name)=='string' then
        local normalized=name:lower():gsub('%^%a+$','')
        for _,wanted in ipairs(names) do
          if normalized==wanted:lower() then
            if purchased~=true then return false end
            local actual=tonumber(rank) or tonumber(earnedRank)
            if actual==nil then return nil end
            return actual>=2
          end
        end
      end
    end
  end
  return nil -- unknown client localization; never pretend rank II was verified
end
local SORC_BLOOD_NAMES={'Blood Magic','Магия крови'}
local SORC_EXPLOIT_NAMES={'Exploitation','Ruthlessness','Беспощадность','Эксплуатация'}
local function SorcClassAbility(id)
  if not (type(id)=='number' and id>0) then return false end
  -- Engine mapping includes the currently morphed spell, not just its base ID.
  do
    local skillType=GetSpecificSkillAbilityKeysByAbilityId(id)
    if type(skillType)=='number' then return skillType==SKILL_TYPE_CLASS end
  end

  for line=1,GetNumSkillLines(SKILL_TYPE_CLASS) do
    for index=1,GetNumSkillAbilities(SKILL_TYPE_CLASS,line) do
      if GetSkillAbilityId(SKILL_TYPE_CLASS,line,index,false)==id then return true end
    end
  end
  return false
end
local function SorcAbilityPaid(id)
  if not (type(id)=='number' and id>0) then
    return false,nil,nil -- No cost API: do not count free or tick casts.
  end
  local cost,flags,perTick=GetAbilityBaseCostInfo(id,nil,'player')
  if type(cost)~='number' or cost<=0 or perTick==true then
    return false,cost,perTick
  end
  -- The base-cost function already excludes free abilities. Require a
  -- resource flag if available, rather than counting an unknown cost type.
  if flags~=nil then
    local recognized=false
    for _,flag in ipairs({COMBAT_MECHANIC_FLAGS_MAGICKA,
        COMBAT_MECHANIC_FLAGS_STAMINA,COMBAT_MECHANIC_FLAGS_HEALTH,
        COMBAT_MECHANIC_FLAGS_ULTIMATE}) do
      if flags==flag then recognized=true end
    end
    if not recognized then
      for _,flag in ipairs({COMBAT_MECHANIC_FLAGS_MAGICKA,
          COMBAT_MECHANIC_FLAGS_STAMINA,COMBAT_MECHANIC_FLAGS_HEALTH,
          COMBAT_MECHANIC_FLAGS_ULTIMATE}) do
        if type(flags)=='number' and flag>0 and
           math.floor(flags/flag)%2==1 then recognized=true end
      end
    end
    if not recognized then return false,cost,perTick end
  end
  return true,cost,perTick
end
local function SorcOwnSource(sourceType)
  return sourceType==nil or sourceType==COMBAT_UNIT_TYPE_PLAYER
end
-- Each personal effect has its own lifetime, independent of casts and other effects.
local personalPhases={}
local function ObservePersonal(id,start,finish,change,now)
  local phase=personalPhases[id]
  local begin=type(start)=='number' and start>0 and start or nil
  if begin and phase.start and begin<phase.start then return end
  if change==EFFECT_RESULT_FADED then
    if not begin and type(finish)=='number' and finish>0 and finish<phase.finish and
       phase.start and finish<=phase.start then return end
    phase.faded=begin or phase.start
    phase.finish=0
    return
  end
  if type(finish)~='number' or finish<=now then return end
  if phase.faded and change~=EFFECT_RESULT_GAINED and (not begin or begin<=phase.faded) then return end
  if not change and phase.finish>finish and (not begin or begin==phase.start) then return end
  phase.start=begin or phase.start
  phase.finish=finish
  phase.faded=nil
end
-- The event manager filters ID, recipient and caster before dispatch.
local function PersonalEvent(_,change,_,_,_,start,finish,_,_,_,_,_,_,_,_,id)
  if change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED or
     change==EFFECT_RESULT_FULL_REFRESH or change==EFFECT_RESULT_FADED then
    ObservePersonal(id,start,finish,change,LeadNow())
  end
end
local personalSets={[SORC_DEFENSE]=sorc.defense,[SORC_SPHERE]=sorc.sphere}
for key,phases in pairs(personalSets) do
  M.byKey[key].ownAuraObserver=ObservePersonal
  for id,phase in pairs(phases) do personalPhases[id]=phase end
end

local function SorcAbilityCast(_,slot)
  if not (type(slot)=='number') then return end
  local id=GetSlotBoundId(slot)
  if type(id)~='number' or id<=0 then return end
  local now=LeadNow()
  sorc.casts=sorc.casts+1
  sorc.lastAbility=id
  sorc.recentCastAt=now
  local classSkill=SorcClassAbility(id)
  sorc.lastClass=classSkill
  if classSkill then sorc.classCasts=sorc.classCasts+1 end
  local paid,cost,perTick=SorcAbilityPaid(id)
  sorc.lastCost=cost or 0;sorc.lastPerTick=perTick
  if paid and SorcLearned(SORC_CONSERVATION) and
      SorcRank2(SORC_BLOOD_NAMES)==true then
    sorc.paid=sorc.paid+1
    local proc=sorc.conservation
    proc.count=proc.count+1;proc.at=now;proc.lastId=id
  end
  if classSkill and SorcLearned(SORC_FONT) and
      SorcRank2(SORC_EXPLOIT_NAMES)==true then
    local proc=sorc.font
    proc.untilTime=now+10;proc.observed=false;proc.lastId=id
  end
  if sorc.debug then
    SorcPrint(string.format('cast id=%s sorc=%s paid=%s cost=%s perTick=%s',
      tostring(id),tostring(classSkill),tostring(paid),tostring(cost),
      tostring(perTick)))
  end
end
-- Known candidate IDs are for event discovery only; do not infer an aura
-- duration from them, and do not treat another player's aura as our mastery.
local SORC_AURA_IDS={
  [263877]=SORC_CONSERVATION,[263901]=SORC_CONSERVATION,
  [263878]=SORC_FONT,
}
local function SorcAura(_,change,_,name,unitTag,start,finish,stacks,
                        icon,buffType,effectType,abilityType,statusType,
                        unitName,unitId,abilityId,sourceType)
  local key=SORC_AURA_IDS[abilityId]
  if not key or not SorcLearned(key) then return end
  local now=LeadNow()
  if not SorcOwnSource(sourceType) then return end
  local gained=change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED or
               change==EFFECT_RESULT_FULL_REFRESH
  if key==SORC_CONSERVATION then
    -- A precise resource restoring proc is instant; if casts were already
    -- counted, do not double count the same action.
    if gained and now-sorc.conservation.at>1.5 then
      local c=sorc.conservation;c.at=now;c.count=c.count+1;c.lastId=abilityId
    end
  elseif key==SORC_FONT then
    if gained and type(finish)=='number' and finish>now and
        now-sorc.recentCastAt<=1.5 and sorc.lastClass==true then
      sorc.font.untilTime=finish;sorc.font.observed=true
      sorc.font.lastId=abilityId
    end
  end
  if sorc.debug then
    SorcPrint(string.format('aura key=%s id=%s change=%s duration=%s finish=%s',
      key,tostring(abilityId),tostring(change),
      tostring(type(finish)=='number' and type(start)=='number' and finish-start or '?'),
      tostring(finish)))
  end
end
local function SorcStaticHit(_,result,isError,abilityName,abilityGraphic,slotType,
                             sourceName,sourceType,targetName,targetType,hitValue,
                             powerType,damageType,log,sourceUnitId,targetUnitId,abilityId)
  if isError or not SorcLearned(SORC_STATIC) or
     not SorcOwnSource(sourceType) then return end
  if type(hitValue)~='number' or hitValue<=0 then return end
  local now=LeadNow()
  -- Multiple log records may describe one hit; this is not an aura timer.
  if now-sorc.static.at>=0.295 then
    sorc.static.at=now;sorc.static.count=sorc.static.count+1
    sorc.static.lastId=abilityId
    if sorc.debug then SorcPrint('static observed Shock proc '..tostring(hitValue)) end
  end
end
-- Only count recognizable permanent Sorcerer combat creatures. ESO also
-- exposes temporary pets, companions and noncombat collectables under pet tags.
local SORC_PET_NAMES={'familiar','clannfear','twilight','volatile','бес','кланнфир',
                      'сумрак','крылат','матриарх','истязатель'}
local function SorcPermanentPets()

  local count,unknown=0,0
  local base='playerpet'
  for i=1,7 do
    local tag=base..i
    if DoesUnitExist(tag) then
      local name=GetUnitName(tag)
      local normal=type(name)=='string' and name:lower() or ''
      local recognized=false
      for _,phrase in ipairs(SORC_PET_NAMES) do
        if normal:find(phrase,1,true) then recognized=true;break end
      end
      if recognized then count=count+1 elseif normal~='' then unknown=unknown+1 end
    end
  end
  sorc.unknownPets=unknown
  -- Unknown pet type: omit chance rather than silently divide by wrong count.
  if unknown>0 then return nil end
  return count
end
local function SorcStaticChance()
  if not DoesUnitExist('reticleover') then return nil end
  local current,maximum=GetUnitPower('reticleover',COMBAT_MECHANIC_FLAGS_HEALTH)
  if type(current)~='number' or type(maximum)~='number' or maximum<=0 then return nil end
  local pets=SorcPermanentPets()
  if pets==nil then return nil end
  local missing=math.max(0,math.min(100,(1-current/maximum)*100))
  return math.min(100,(5+missing)/(1+pets)),pets
end
local function SorcDisplay(key,state,now)
  -- Some game builds expose Class Mastery passives under a separate skill
  -- line; unknown ownership must not silently suppress an observed shield.
  local owned=SkillState(M.byKey[key])
  if owned~=true then
    HideState(state);state.cooldownUntil=0;return true,nil
  end
  state.cooldownUntil=0
  state.timerEstimated=false
  if key==SORC_CONSERVATION then
    local c=sorc.conservation
    state.untilTime=0;state.activeFlag=(now-c.at<0.9)
    if state.activeFlag then return true,'x'..tostring(c.count) end
    return true,nil
  elseif key==SORC_FONT then
    local p=sorc.font
    if SorcRank2(SORC_EXPLOIT_NAMES)~=true then HideState(state);return true,nil end
    if p.untilTime>now then
      state.untilTime=p.untilTime;state.activeFlag=true
      state.timerEstimated=not p.observed
      local m=SorcMaxPower(COMBAT_MECHANIC_FLAGS_MAGICKA)
      local s=SorcMaxPower(COMBAT_MECHANIC_FLAGS_STAMINA)
      if m==nil and s==nil then return true,'15%+' end
      local highest=math.max(m or 0,s or 0)
      return true,tostring(15+math.floor(highest/1750))..'%'
    end
  elseif key==SORC_STATIC then
    state.untilTime=0
    local chance=SorcStaticChance()
    local flashed=now-sorc.static.at<0.9
    state.activeFlag=flashed or chance~=nil
    if flashed then return true,'x'..tostring(sorc.static.count) end
    if chance~=nil then return true,string.format('%.1f%%',chance) end
    return true,nil
  elseif key==SORC_DEFENSE then
    local bonus=sorc.defense[268274].finish
    local shield=sorc.defense[264991].finish
    if bonus>now or shield>now then
      state.untilTime=bonus>now and bonus or shield
      state.activeFlag=true
      return true,bonus>now and '6%' or 'щит'
    end
  elseif key==SORC_SPHERE then
    local regen=sorc.sphere[268275].finish
    local shield=sorc.sphere[263915].finish
    if regen>now or shield>now then
      state.untilTime=regen>now and regen or shield
      state.activeFlag=true
      state.timerEstimated=false
      return true,regen>now and '+225' or 'щит'
    end
  end
  HideState(state)
  return true,nil
end
local function SorcDebug(input)
  local command=(input or ''):lower():match('^%s*(.-)%s*$')
  if command=='defense' then
    local now=LeadNow()
    SorcPrint(string.format(M.Locale.pick('Расчётливая оборона: выбрана=%s щит 264991=%.1f с бонус 268274=%.1f с','Defense: selected=%s shield 264991=%.1fs bonus 268274=%.1fs'),
      tostring(SorcLearned(SORC_DEFENSE)),math.max(0,sorc.defense[264991].finish-now),
      math.max(0,sorc.defense[268274].finish-now)))
    return
  end
  if command=='sphere' or command=='sphere test' then
    local now=LeadNow()
    SorcPrint(string.format(M.Locale.pick('Сфера влияния: выбрана=%s щит 263915=%.1f с восстановление 268275=%.1f с','Sphere: selected=%s shield 263915=%.1fs recovery 268275=%.1fs'),
      tostring(SorcLearned(SORC_SPHERE)),math.max(0,sorc.sphere[263915].finish-now),
      math.max(0,sorc.sphere[268275].finish-now)))
    return
  end
  if command=='debug' then
    sorc.debug=not sorc.debug
    SorcPrint(M.Locale.pick('Диагностика: ','debug ')..(sorc.debug and 'ON' or 'OFF'))
  end
  local m=SorcMaxPower(COMBAT_MECHANIC_FLAGS_MAGICKA)
  local s=SorcMaxPower(COMBAT_MECHANIC_FLAGS_STAMINA)
  local chance,pets=SorcStaticChance()
  SorcPrint(string.format('BloodII=%s ExploitII=%s casts=%d paid=%d sorcCasts=%d lastAbility=%d cost=%s perTick=%s class=%s',
    tostring(SorcRank2(SORC_BLOOD_NAMES)),tostring(SorcRank2(SORC_EXPLOIT_NAMES)),
    sorc.casts,sorc.paid,sorc.classCasts,sorc.lastAbility,tostring(sorc.lastCost),
    tostring(sorc.lastPerTick),tostring(sorc.lastClass)))
  SorcPrint(string.format('masteries: conservation=%s font=%s static=%s defense=%s sphere=%s',
    tostring(SorcLearned(SORC_CONSERVATION)),tostring(SorcLearned(SORC_FONT)),
    tostring(SorcLearned(SORC_STATIC)),tostring(SorcLearned(SORC_DEFENSE)),
    tostring(SorcLearned(SORC_SPHERE))))
  SorcPrint(string.format('maxMag=%s maxStam=%s staticChance=%s pets=%s unknownPets=%s procCount=%d',
    tostring(m),tostring(s),chance and string.format('%.1f%%',chance) or '?',
    tostring(pets),tostring(sorc.unknownPets),sorc.static.count))
  SorcPrint(string.format('fontUntil=%.1f defenseShield=%.1f defenseBonus=%.1f sphereShield=%.1f sphereRegen=%.1f',
    sorc.font.untilTime,sorc.defense[264991].finish,sorc.defense[268274].finish,
    sorc.sphere[263915].finish,sorc.sphere[268275].finish))
end
local syncEvents=M.NewEventSet()
runtime.SyncEvents=function(selected)
  if not selected[SORC_CONSERVATION] then sorc.conservation.at=-100 end
  if not selected[SORC_FONT] then sorc.font.untilTime=0;sorc.font.observed=false end
  if not selected[SORC_STATIC] then sorc.static.at=-100 end
  syncEvents(function(Add)
    if selected[SORC_CONSERVATION] or selected[SORC_FONT] then
      Add('RamaladniSorc_Cast',EVENT_ACTION_SLOT_ABILITY_USED,SorcAbilityCast)
    end
    for key,phases in pairs(personalSets) do
      for id,phase in pairs(phases) do
        if selected[key] then
          Add((key==SORC_SPHERE and 'RamaladniSorc_Sphere_' or 'RamaladniSorc_Defense_')..id,EVENT_EFFECT_CHANGED,PersonalEvent,
            REGISTER_FILTER_ABILITY_ID,id,REGISTER_FILTER_UNIT_TAG,'player',
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER)
        else
          phase.start,phase.finish,phase.faded=nil,0,nil
        end
      end
    end
    for id,key in pairs(SORC_AURA_IDS) do
      if selected[key] then
        Add('RamaladniSorc_Aura_'..id,EVENT_EFFECT_CHANGED,SorcAura,
          REGISTER_FILTER_ABILITY_ID,id,REGISTER_FILTER_UNIT_TAG,'player')
      end
    end
    if selected[SORC_STATIC] then
      Add('RamaladniSorc_Static',EVENT_COMBAT_EVENT,SorcStaticHit,REGISTER_FILTER_ABILITY_ID,263928)
    end
  end)
end


runtime.DebugCommand=SorcDebug
runtime.Display=SorcDisplay
runtime.UpdateWidgetExtras=function(entry,widget,now)
  local active=entry and entry.kind=='mastery' and
               entry.masteryKey==SORC_SPHERE
  if not active then
    if widget.sphereShieldLabel and widget.sphereHidden~=true then
      widget.sphereShieldLabel:SetHidden(true)
      widget.sphereHidden=true
    end
    if widget.sphereSmallFont then
      widget.amount:SetFont('$(BOLD_FONT)|19|soft-shadow-thick')
      widget.sphereSmallFont=false
    end
    return
  end
  if not widget.sphereShieldLabel then
    local label=WINDOW_MANAGER:CreateControl(nil,widget.win,CT_LABEL)
    label:SetAnchor(BOTTOMLEFT,widget.win,BOTTOMLEFT,2,-2)
    label:SetDimensions(27,20)
    label:SetFont('$(BOLD_FONT)|15|soft-shadow-thick')
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_BOTTOM)
    label:SetColor(.40,.85,1,1)
    label:SetMouseEnabled(false)
    widget.sphereShieldLabel=label
  end
  if not widget.sphereSmallFont then
    widget.amount:SetFont('$(BOLD_FONT)|17|soft-shadow-thick')
    widget.sphereSmallFont=true
  end
  local remaining=sorc.sphere[263915].finish-now
  if remaining>0 then
    local value='Щ'..tostring(math.ceil(remaining))
    if widget.sphereLastShieldText~=value then
      widget.sphereShieldLabel:SetText(value)
      widget.sphereLastShieldText=value
    end
    if widget.sphereHidden~=false then
      widget.sphereShieldLabel:SetHidden(false)
      widget.sphereHidden=false
    end
  elseif widget.sphereHidden~=true then
    widget.sphereShieldLabel:SetHidden(true)
    widget.sphereHidden=true
    widget.sphereLastShieldText=nil
  end
end


