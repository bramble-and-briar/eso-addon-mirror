-- Lightweight custom-effect tracker. Saved rules are independent of bar position.
-- All durations shown by the HUD use the frame clock (milliseconds).
local ZeraUI = ZeraUI
local pairs, ipairs, type, tonumber, math, string = pairs, ipairs, type, tonumber, math, string
local EVENT_MANAGER, GetFrameTimeMilliseconds, GetGameTimeSeconds = EVENT_MANAGER, GetFrameTimeMilliseconds, GetGameTimeSeconds
local T = {}
ZeraUI.Tracker = T
T.__index = T
local BUILTIN=ZeraUI.SkillRules
local NW_ID,NW_DURATION=263461,12000
local OFF_BALANCE={[39077]=true,[62988]=true}
local NW_SIPHONS={[116445]=true,[118009]=true,[118764]=true,[115924]=true,[118008]=true,[118763]=true,[238126]=true}
local NW_COMBAT,NW_EFFECT="ZeraUINothingWastedCombat","ZeraUINothingWastedEffect"
local POWER_LASH_COMBAT,POWER_LASH_ID="ZeraUIPowerLashCombat",34117
-- Landslide and its mastery upgrade use the same observed stack effect.
local LANDSLIDE=29465
local WHIPS={[23806]=true,[20816]=true,[20805]=true,[256798]=true,[20824]=true}
local FLAME_WHIPS={[20816]=true,[20824]=true}
-- Slot identities are separate from the confirmed self-buff identities.
-- Never start these passive timers simply because a related skill was cast.
local FRENZY_SLOTS={[132141]=true,[134160]=true,[135841]=true}
local FATECARVER_SLOTS={[185805]=true,[193331]=true,[183122]=true,[193397]=true,[186366]=true,[193398]=true,[238174]=true}
local DREAD_SLOTS={[185823]=true}
local PASSIVE_VAMPIRE={[135189]=true,[135190]=true}
local PASSIVE_ARCANIST={[263369]=true,[268372]=true}
local EXTERNAL_COUNTS={[61503]=61504,[61505]=61506,[61504]=61504,[61506]=61506,[40076]=40076,[40079]=40079}
local TAUNT_EFFECT,TAUNT_STEAL_NS=38254,"ZeraUITauntSteal"
local AMBIGUOUS_EXTERNAL={ [38254]=true,[52790]=true,[217353]=true,[217358]=true }
for _,entries in pairs(BUILTIN.shared) do for _,rule in ipairs(entries) do AMBIGUOUS_EXTERNAL[rule.effect]=true end end
for _,entries in pairs(BUILTIN.duration) do for _,rule in ipairs(entries) do if rule.shared then AMBIGUOUS_EXTERNAL[rule.effect]=true end end end

T.presets = {
    martial = { effect=217358, duration=5, mode="auto" }, -- Opportunistic Knife (Warrior's Opportunity, 5s)
    status = { effect=217353, duration=10, mode="auto" }, -- Misery Knife (Assassin's Misery, 10s)
}
-- Independent script rules. Never infer a Knife effect from the slot timer:
-- the engine may report its Affix buff instead of the Signature debuff.
local KNIFE_RULES={martial={T.presets.martial},status={T.presets.status}}
local KNIFE_EFFECTS={[217358]=true,[217353]=true}
local BOSS_TAGS={"boss1","boss2","boss3","boss4","boss5","boss6"}
local function isHostileReticle()
    return (DoesUnitExist and DoesUnitExist("reticleover")
        and not (IsUnitDead and IsUnitDead("reticleover"))
        and (not IsUnitAttackable or IsUnitAttackable("reticleover"))) and true or false
end
local function unitHasEffect(unitTag,effectId,gameNow,ownOnly)
    if not unitTag or unitTag=="" or not GetNumBuffs or not GetUnitBuffInfo then return false end
    if DoesUnitExist and not DoesUnitExist(unitTag) then return false end
    if IsUnitDead and IsUnitDead(unitTag) then return false end
    for i=1,GetNumBuffs(unitTag) do
        local _,_,bEnd,_,_,_,_,_,_,_,ability,_,castByPlayer=GetUnitBuffInfo(unitTag,i)
        if ability==effectId and (not ownOnly or castByPlayer) and (not bEnd or bEnd==0 or bEnd>gameNow+.05) then return true end
    end
    return false
end
local function knifeOverwritten(unitTag,effectId,gameNow)
    if unitTag and unitTag~="" then return unitHasEffect(unitTag,effectId,gameNow) end
    if unitHasEffect("reticleover",effectId,gameNow) then return true end
    for i=1,6 do
        if unitHasEffect(BOSS_TAGS[i],effectId,gameNow) then return true end
    end
    return false
end
-- True for a gain/update that belongs to an older application than the one
-- held (game times oldBegin/oldEnd): it ends earlier and did not start later.
-- Such a delayed event must not shorten a refreshed timer or lower stacks.
local function olderApplication(oldBegin,oldEnd,beginTime,endTime)
    return type(oldEnd)=="number" and type(endTime)=="number" and endTime>0 and endTime<oldEnd-.05 and
        (type(beginTime)~="number" or type(oldBegin)~="number" or beginTime<=oldBegin+.05)
end
-- True for a zero-clock (0/0) replacement FADED emitted on recast while the
-- refreshed record is still fresh (<300 ms) or live on the unit.
local function isZeroClockRecastFade(rec,beginTime,endTime,unitTag,effectId,now,gameNow,checkUnit)
    if (endTime and endTime~=0) or (beginTime and beginTime~=0) or not (rec and rec.finish) then return false end
    now=now or GetFrameTimeMilliseconds()
    if rec.finish<=now+300 then return false end
    if rec.gainAt and now-rec.gainAt<300 then return true end
    if checkUnit and (unitTag=="player" or unitTag=="reticleover") then
        return unitHasEffect(unitTag,effectId,gameNow or GetGameTimeSeconds(),true)
    end
    return false
end
local function bindFollowEffect(followExact,freeLists,id,slot)
    if not id then return end
    local list=followExact[id]
    if not list then
        local n=freeLists and #freeLists or 0
        if n>0 then list=freeLists[n]; freeLists[n]=nil else list={} end
        followExact[id]=list
    else
        for i=1,#list do if list[i]==slot then return end end
    end
    list[#list+1]=slot
end
local function normalizedName(name)
    return type(name)=="string" and name:lower():gsub("’","'") or ""
end
local function siphonSlot(id,index,category)
    if NW_SIPHONS[id] then return true end
    local name=normalizedName(GetSlotName and GetSlotName(index,category))
    if name=="" and GetAbilityName then name=normalizedName(GetAbilityName(id)) end
    if name=="detonating siphon" or name=="shocking siphon" or name=="mystic siphon" then return true end
    if GetAbilityName and name~="" then
        for _,known in ipairs({115924,118008,118763,238126,116445,118009,118764}) do if name==normalizedName(GetAbilityName(known)) then return true end end
    end
    return false
end
-- Arena-weapon-specific nativeFallback effect IDs (SkillRules.lua:77-80).
-- After one recovery scan finds no equipped proc, skip repeat scans until gear/rules reset.
local ARENA_NATIVE_FALLBACK={[99806]=true,[100474]=true,[100306]=true,[113627]=true,[140334]=true,[115003]=true}
local UNIT_NAME_CACHE,unitNameCacheCount={},0
local function unitNameKey(name)
    if type(name)~="string" or name=="" then return "" end
    local clean=UNIT_NAME_CACHE[name]
    if clean~=nil then return clean end
    if unitNameCacheCount>=256 then
        for k in pairs(UNIT_NAME_CACHE) do UNIT_NAME_CACHE[k]=nil end
        unitNameCacheCount=0
    end
    clean=name:gsub("%^.*$","")
    UNIT_NAME_CACHE[name]=clean; unitNameCacheCount=unitNameCacheCount+1
    return clean
end
local cachedPlayerRaw,cachedPlayerClean
local function selfName(name,cleanName)
    if not GetUnitName then return false end
    local clean=cleanName~=nil and cleanName or unitNameKey(name)
    if clean=="" then return false end
    local raw=GetUnitName("player")
    if raw~=cachedPlayerRaw then
        cachedPlayerRaw=raw
        cachedPlayerClean=unitNameKey(raw)
    end
    return clean==cachedPlayerClean
end
local function unknownSource(source)
    return source==nil or source==0 or source==COMBAT_UNIT_TYPE_NONE
end
-- Traveling Knife grimoire and its signature scripts (IDs read in a live
-- client). Names are only a fallback: a translated client reports other names.
local KNIFE_GRIMOIRE=7
local KNIFE_SCRIPTS={[41]="martial",[29]="status"}
local function automaticRules(key,ability)
    if not key or key:byte(1)~=99 then return end
    local crafted,_,signature=key:match("^c:(%d+):(%d+):(%d+):%d+$")
    if not crafted then return end
    local craftedId=tonumber(crafted)
    if craftedId==KNIFE_GRIMOIRE then
        local kind=KNIFE_SCRIPTS[tonumber(signature)]
        if kind then return KNIFE_RULES[kind],key end
    else
        return
    end
    if not GetCraftedAbilityScriptDisplayName then return end
    local script=normalizedName(GetCraftedAbilityScriptDisplayName(tonumber(signature)))
    if script:find("warrior's opportunity",1,true) then return KNIFE_RULES.martial,key end
    if script:find("assassin's misery",1,true) then return KNIFE_RULES.status,key end
end

local function isCraftedTaunt(key,id)
    if BUILTIN.craftedTaunt[id] then return true end
    if not key or key:byte(1)~=99 then return false end
    local focus=tonumber(key:match("^c:%d+:(%d+):%d+:%d+$"))
    if focus and GetCraftedAbilityScriptDisplayName then
        return normalizedName(GetCraftedAbilityScriptDisplayName(focus))=="taunt"
    end
    return false
end

-- Separate stack sources from duration sources (consolidated in SkillRules.lua).
local STACK_SOURCES=BUILTIN.stacks
-- Observation-only fallback effect mapping when a primary timer is disabled:
-- reuse non-shared built-in duration rules plus the four hostile shared debuffs
-- that were explicitly mapped (never expose personal/group shared buffs).
local HOSTILE_SHARED_TARGETS={[29173]=61743,[122174]=106754,[122388]=106754,[122391]=106754}
local function builtinTargetEffect(id)
    local d=BUILTIN.duration["a:"..id]
    local e=d and d[1]
    if e and not e.shared and e.mode~="cast" and e.mode~="off" and e.effect and e.effect>0 then return e.effect end
    return HOSTILE_SHARED_TARGETS[id]
end
-- Friendly recipient counts are explicit opt-ins, not every player buff.
-- Resolving Vigor is self-only and deliberately excluded.
local ALLY_COUNT_EFFECTS=BUILTIN.allyCounts

-- Player buff IDs for toggles whose native slot flag can lag until a swap.
local TOGGLE_GROUPS={
    frenzy={132141,172418},simmering={134160,134166},sated={135841,172648},
    mend={103543},mendspirit={103747},symbiosis={103755},
    meditate={103492},deepthoughts={103652},introspection={103665},
    guard={61511,61536,61529,78338,81415,80923,80947,80983,81420},
    overload={24785,24806,24804},cloak={25375,25380},
}
T.TOGGLE_GROUPS=TOGGLE_GROUPS
local TOGGLE_KEYS={}
for group,ids in pairs(TOGGLE_GROUPS) do for _,id in ipairs(ids) do TOGGLE_KEYS[id]=group end end
local function bumpRev(map,key)
    if key~=nil then map[key]=(map[key] or 0)+1 end
end

-- Estimate key of a rule: fixed (cast) timers are keyed by position.
local function fallbackKey(rule,index) return rule.mode=="cast" and -index or rule.effect end
local function positive(value)
    local n=tonumber(value)
    return n and n>0 and n<math.huge and n or nil
end
local function integer(value)
    local n=positive(value)
    return n and n==math.floor(n) and n or nil
end

-- Phase chains: one skill, several timed effects started together. The
-- soonest phase is shown in the centre, the next one in the lower-left
-- corner, and it moves to the centre when the first phase ends. Durations
-- are read once per binding from the game's own (localised) tooltip text.
local SECOND_UNITS={"second","sekunde","seconde","segundo","сек","秒"}
local resolvedSecondUnits
local function resolveSecondUnits()
    if resolvedSecondUnits then return resolvedSecondUnits end
    local units,raw={},{}
    for i=1,#SECOND_UNITS do units[i]=SECOND_UNITS[i]; raw[i]=SECOND_UNITS[i] end
    if type(GetString)=="function" and SI_TIME_FORMAT_SECONDS_DESC~=nil and type(zo_strformat)=="function" then
        local fmt=GetString(SI_TIME_FORMAT_SECONDS_DESC)
        if type(fmt)=="string" and fmt~="" then
            for _,sample in ipairs({1,2,5}) do
                local text=zo_strformat(fmt,sample)
                if type(text)=="string" and text~="" and not text:find("<<",1,true) and not text:find("$d",1,true) then
                    text=text:gsub("|c%x%x%x%x%x%x",""):gsub("|r",""):lower()
                    text=text:gsub("[%d%.,]+",""):gsub("\194\160"," "):match("^%s*(.-)%s*$") or ""
                    if text~="" then
                        local covered=false
                        for i=1,#raw do
                            if text==raw[i] or text:sub(1,#raw[i])==raw[i] then covered=true; break end
                        end
                        if not covered then
                            raw[#raw+1]=text
                            units[#units+1]=text:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])","%%%1")
                        end
                    end
                end
            end
        end
    end
    resolvedSecondUnits=units
    return units
end
local function durationsIn(text,limit)
    if type(text)~="string" or text=="" then return nil end
    text=text:gsub("|c%x%x%x%x%x%x",""):gsub("|r",""):lower()
    local units=resolveSecondUnits()
    local found,pos={},1
    while #found<(limit or 4) do
        local best,stop,value
        for _,unit in ipairs(units) do
            local s,e,num=text:find("(%d+[%.,]?%d*)[%s\194\160]*"..unit,pos)
            if s and (not best or s<best) then best,stop,value=s,e,num end
        end
        if not best then break end
        local n=tonumber((value:gsub(",",".")))
        -- "every 1 second" style tick rates are not effect durations.
        if n and n>=1.5 and n<=600 then found[#found+1]=math.floor(n*1000+.5) end
        pos=stop+1
    end
    return found
end
-- Entries are {ms,name}; returns parallel duration and name lists.
local function sortedPhases(list)
    table.sort(list,function(x,y) return x[1]<y[1] end)
    local ms,names={},{}
    for _,e in ipairs(list) do
        -- Effects ending within the same moment read as one timer.
        if not ms[#ms] or e[1]-ms[#ms]>600 then ms[#ms+1]=e[1]; names[#names+1]=e[2] or ""
        elseif e[2] and e[2]~="" then names[#names]=names[#names]~="" and names[#names].." + "..e[2] or e[2] end
    end
    if #ms==0 then return nil end
    return ms,names
end
local contingencyCraftedId
local function isContingency(key,id)
    if BUILTIN.contingency[id] then return true end
    local crafted=key and tonumber(key:match("^c:(%d+):"))
    if not crafted then return false end
    if contingencyCraftedId==nil then
        contingencyCraftedId=GetAbilityCraftedAbilityId and (integer(GetAbilityCraftedAbilityId(217528)) or integer(GetAbilityCraftedAbilityId(222678))) or false
    end
    return contingencyCraftedId~=false and crafted==contingencyCraftedId
end
local function scriptName(id)
    local n=GetCraftedAbilityScriptDisplayName and GetCraftedAbilityScriptDisplayName(id) or ""
    return type(n)=="string" and n:gsub("%^.*$","") or ""
end
local SCRIBING_SLOTS={SCRIBING_SLOT_PRIMARY or 1,SCRIBING_SLOT_SECONDARY or 2,SCRIBING_SLOT_TERTIARY or 3}
local function contingencyPhases(key,id)
    local crafted,a,b,c=key:match("^c:(%d+):(%d+):(%d+):(%d+)$")
    local scripts=crafted and {tonumber(a),tonumber(b),tonumber(c)} or nil
    local list={}
    if id and GenerateCraftedAbilityScriptSlotDescriptionForAbilityDescription then
        for i=1,3 do
            local script=scripts and scripts[i]
            local desc=GenerateCraftedAbilityScriptSlotDescriptionForAbilityDescription(id,SCRIBING_SLOTS[i],"player")
            local d=durationsIn(desc,1)
            if d and d[1] then list[#list+1]={d[1],script and script>0 and scriptName(script) or ""} end
        end
    end
    if #list==0 and crafted and GetCraftedAbilityScriptDescription then
        for i=1,3 do
            local script=scripts[i]
            if script and script>0 then
                local d=durationsIn(GetCraftedAbilityScriptDescription(tonumber(crafted),script),1)
                if d and d[1] then list[#list+1]={d[1],scriptName(script)} end
            end
        end
    end
    if #list==0 and id and GetAbilityDescription then
        -- The first duration of the full tooltip is the rune itself.
        local all=durationsIn(GetAbilityDescription(id,nil,"player"),5) or {}
        for i=2,#all do list[#list+1]={all[i],""} end
    end
    return sortedPhases(list)
end
-- Resolving Vigor: heal over time, then Minor Resolve.
local CAST_CHAINS={[61507]={{5000,"Heal over time"},{20000,"Minor Resolve"}}}
local function castPhases(id)
    local fallback=CAST_CHAINS[id]
    local found=GetAbilityDescription and durationsIn(GetAbilityDescription(id),#fallback) or nil
    local list={}
    for i,e in ipairs(fallback) do list[i]={found and #found==#fallback and found[i] or e[1],e[2]} end
    return sortedPhases(list)
end

function T.New(rules,procRules)
    -- Preserve saved v0.3/v0.4 single-effect mappings on upgrade.
    for key,value in pairs(rules) do
        if type(value)=="table" and value.effect then rules[key]={value} end
    end
    local tracker=setmetatable({rules=rules,procRules=procRules or {},procState={},procWanted={},stackWanted={},stackSeen={},stackZeroUntil={},permanentStacks={},snapshotStacks={},toggleWanted={},toggleBuffs={},toggleObserved={},toggleState={},toggleRetry={},watched={}, requested={}, real={}, scan={}, fallback={}, bindings={}, effectSeen={}, phaseSeen={}, sharedRecords={},sharedCast={},chargeState={},targetBlacklist={},trackingPolicies={},chainState={},chainSpecs={},targetLearn={},lastTarget={},procGame={},toggleGame={},auxWanted={},auxWatched={},passiveWanted={},passiveEffects={},external={},reticle={},enabled=true,targetsEnabled=true,procEnabled=true,retVersion=1,targetRev=1},T)
    tracker.stackGame={}
    tracker.nativeFallbackScanned={}
    tracker.passiveTextCache={count=0,text=""}
    tracker.effectRev={}
    tracker.sharedRev={}
    tracker.fallbackRev={}
    tracker.stateGen=1
    tracker.watchedMode={}
    -- Reuse callbacks across ability namespaces; the engine still filters
    -- each registration independently, with no broad combat-event handler.
    tracker.effectCallback=function(...) tracker:OnEffect(...) end
    tracker.reticleEffectCallback=function(...) tracker:OnReticleEffect(...) end
    tracker.auxCallback=function(...) tracker:OnAuxEffect(...) end
    tracker.specialCallback=function(...) tracker:OnSpecialCombat(...) end
    tracker.nwCombatCallback=function(...) tracker:OnNWCombat(...) end
    tracker.nwEffectCallback=function(...) tracker:OnNWEffect(...) end
    tracker.powerLashCallback=function(...) tracker:OnPowerLashCombat(...) end
    return tracker
end

function T:Policy(slot)
    return self.trackingPolicies[slot.abilityKey] or self.trackingPolicies[slot.visualKey]
end
local function resolveTimerPolicy(p,rule)
    return p and ((rule and p.effects and p.effects[rule.effect]) or p.timer)
end
function T:TimerPolicy(slot,rule)
    return resolveTimerPolicy(self:Policy(slot),rule)
end
function T:Soonest(slot,rule)
    local mode=self:TimerPolicy(slot,rule)
    if mode=="first" then return true end
    if mode=="last" then return false end
    return self.soonest
end
function T:ExternalEligible(slot,rule)
    return not slot.isKnife and not rule.shared and rule.mode~="cast" and not AMBIGUOUS_EXTERNAL[rule.effect]
end

-- Weapon-variant resolution (no ability IDs listed; works for any skill ESO
-- marks as chaining). Observed in the 2026-11-21 diagnostic: on the INACTIVE
-- bar GetSlotBoundId reports the variant of the ACTIVE weapon (both bars'
-- Blockade flipped Frost<->Storms on every swap). ESO's own action bar
-- resolves the variant from the morph instead:
--   SKILLS_DATA_MANAGER:GetProgressionDataByAbilityId(raw):GetEffectiveAbilityId(bar)
-- (actionbarassignmentmanager.lua ResetSlot, playerskillsdata.lua).
-- The resolved form is used ONLY when all of these hold, otherwise the slot
-- keeps the previous raw behaviour (unverified transforms stay untouched):
--   * the slot is on the inactive PRIMARY/BACKUP bar, skills data is ready,
--     and ESO marks the morph as chaining;
--   * the raw ID equals ESO's form for the ACTIVE bar (i.e. it really is the
--     active weapon's variant), and ESO's form for this bar differs from it;
--   * the two bars hold different main-hand weapon types (a weapon variant
--     can only differ when the weapons differ);
--   * this morph has not repeatedly disagreed with the raw ID on the active
--     bar. That negative state is the only memory kept, and it is cleared on
--     skill, equipment and Armory changes (T.ResetFormTrust).
-- No positive trust is cached: agreement is re-checked live on every call.
-- The raw ID is never overwritten; callers receive both.
local FORM_DISTRUST_AFTER=3
local formDistrust={}  -- morph base ability -> active-bar disagreements (sticky after the limit)
local function barsHoldDifferentWeapons()
    if not (GetItemWeaponType and BAG_WORN~=nil and EQUIP_SLOT_MAIN_HAND~=nil and EQUIP_SLOT_BACKUP_MAIN~=nil) then return false end
    return GetItemWeaponType(BAG_WORN,EQUIP_SLOT_MAIN_HAND)~=GetItemWeaponType(BAG_WORN,EQUIP_SLOT_BACKUP_MAIN)
end
local function chainedProgression(raw,category)
    if category~=HOTBAR_CATEGORY_PRIMARY and category~=HOTBAR_CATEGORY_BACKUP then return nil end
    local m=SKILLS_DATA_MANAGER
    if not (m and m.GetProgressionDataByAbilityId and m.IsDataReady and m:IsDataReady()) then return nil end
    local pd=m:GetProgressionDataByAbilityId(raw)
    if not (pd and pd.IsChainingAbility and pd.GetEffectiveAbilityId and pd:IsChainingAbility()) then return nil end
    return pd,pd.GetAbilityId and pd:GetAbilityId() or raw
end
-- Returns: resolved form (or nil to keep raw), chained (ESO chaining morph).
local function weaponVariantForm(raw,category)
    local pd,base=chainedProgression(raw,category)
    if not pd then return nil,false end
    local active=GetActiveHotbarCategory and GetActiveHotbarCategory()
    local form=integer(pd:GetEffectiveAbilityId(category))
    local distrusted=(formDistrust[base] or 0)>=FORM_DISTRUST_AFTER
    if category==active then
        -- Active bar: raw is authoritative. Use it, and check ESO against it.
        if form and not distrusted then
            if form==raw then formDistrust[base]=nil
            else formDistrust[base]=(formDistrust[base] or 0)+1 end
        end
        return nil,true
    end
    if not form or form==raw or distrusted then return nil,true end
    if active~=HOTBAR_CATEGORY_PRIMARY and active~=HOTBAR_CATEGORY_BACKUP then return nil,true end
    -- Live agreement: the reported raw must be ESO's form for the active bar.
    if integer(pd:GetEffectiveAbilityId(active))~=raw then return nil,true end
    if not barsHoldDifferentWeapons() then return nil,true end
    return form,true
end
function T.ResetFormTrust()
    for k in pairs(formDistrust) do formDistrust[k]=nil end
    if T.ResetTargetDescriptionCache then T.ResetTargetDescriptionCache() end
end
-- The slot's display name follows the same active-weapon variant as the raw
-- ID, so chained slots use the resolved ability's name on both bars.
local function bindingNames(index,category,id,chained)
    if not id then return nil,nil end
    if chained and GetAbilityName then
        local name=GetAbilityName(id)
        return name,name
    end
    local slotName=GetSlotName and GetSlotName(index,category)
    return slotName,GetAbilityName and GetAbilityName(id)
end

-- Returns key, ability (resolved), raw (as reported by GetSlotBoundId),
-- chained, resolved. noVariant: skip weapon-variant resolution (per-tick use).
function T.IdentifySlot(index,category,sampledRaw,noVariant)
    local raw=integer(sampledRaw or GetSlotBoundId(index,category))
    if not raw then return nil,nil end
    local ability,crafted=raw,nil
    if ACTION_TYPE_CRAFTED_ABILITY and type(GetSlotType)=="function" and GetSlotType(index,category)==ACTION_TYPE_CRAFTED_ABILITY then
        crafted=raw
        if type(GetAbilityIdForCraftedAbilityId)=="function" then ability=integer(GetAbilityIdForCraftedAbilityId(raw)) or raw end
    elseif type(GetAbilityCraftedAbilityId)=="function" then
        crafted=integer(GetAbilityCraftedAbilityId(ability))
    end
    if crafted and type(GetCraftedAbilityActiveScriptIds)=="function" then
        local a,b,c=GetCraftedAbilityActiveScriptIds(crafted)
        return string.format("c:%d:%d:%d:%d",crafted,a or 0,b or 0,c or 0),ability,raw
    end
    if noVariant then return "a:"..ability,ability,raw,false,false end
    local form,chained=weaponVariantForm(raw,category)
    if form then ability=form end
    return "a:"..ability,ability,raw,chained,form~=nil
end
-- Change detection for chained slots follows the resolved ability, so a raw
-- ID that only mirrors the active weapon does not count as a binding change.
local function identityRaw(id,raw,chained) if chained then return id end return raw end

-- Banner Bearer has the same grimoire ID across Scribing combinations.
local BANNER_GRIMOIRE=12
local function toggleGroupFor(key,id)
    if TOGGLE_KEYS[id] then return TOGGLE_KEYS[id] end
    if not id then return end
    local crafted=key and key:byte(1)==99 and tonumber(key:match("^c:(%d+):")) or nil
    if crafted then return crafted==BANNER_GRIMOIRE and "banner" or nil end
    if GetAbilityCraftedAbilityId then
        local g=integer(GetAbilityCraftedAbilityId(id))
        return g==BANNER_GRIMOIRE and "banner" or nil
    end
end

local function isKnife(key,id)
    if not id then return false end
    local crafted=key and key:byte(1)==99 and tonumber(key:match("^c:(%d+):")) or nil
    if crafted then return crafted==KNIFE_GRIMOIRE end
    if GetAbilityCraftedAbilityId then
        return integer(GetAbilityCraftedAbilityId(id))==KNIFE_GRIMOIRE
    end
    return false
end

-- Visual preferences follow explicitly known forms of the same skill. Do not
-- group all skills sharing a stack effect (e.g. Arcanist Crux) or all morphs.
local VISUAL_ALIASES={
    ["a:123699"]="a:117624",["a:123704"]="a:117624", -- Venom Skull
    ["a:123718"]="a:117637",["a:123719"]="a:117637", -- Ricochet Skull
    ["a:61907"]="a:61902",["a:61930"]="a:61919",["a:61932"]="a:61927", -- Focus proc forms
    ["a:137156"]="a:32632",["a:137164"]="a:39104",["a:137184"]="a:39105", -- Werewolf Pounce -> Carnage forms
}
function T.VisualKey(key) return VISUAL_ALIASES[key] or key end
function T.IdentifyVisualSlot(index,category)
    local key,id=T.IdentifySlot(index,category)
    return T.VisualKey(key),id
end

function T:RulesFor(key,ability,ignoreCustom)
    if not ignoreCustom and key and self.rules[key] then return self.rules[key],key end
    local base=ability and "a:"..ability
    if not ignoreCustom and base and self.rules[base] then return self.rules[base],base end
    if self.wardMasteryOwned and BUILTIN.wardMastery[ability] then return BUILTIN.wardMastery[ability],base end
    local auto,autoKey=automaticRules(key,ability)
    if auto then return auto,autoKey end
    local variants=BUILTIN.racialDuration[ability]
    if variants then
        local race=GetUnitRaceId and GetUnitRaceId("player")
        return variants[race==9 and 2 or race==6 and 3 or 1],base
    end
    -- Never attach a base-skill rule to an unrecognized crafted script set.
    if BUILTIN.duration[key] then return BUILTIN.duration[key],key end
    if isCraftedTaunt(key,ability) then return BUILTIN.tauntRule,key end
    if base==key and BUILTIN.shared[ability] then return BUILTIN.shared[ability],key end
end
function T:RuleFor(key,ability,index)
    local list,ruleKey=self:RulesFor(key,ability)
    return list and list[index or 1],ruleKey
end

function T.Validate(effect,duration,mode)
    effect=integer(effect); duration=positive(duration); mode=mode or "auto"
    if not effect then return nil,"Effect ID must be a positive integer." end
    if mode~="auto" and mode~="effect" and mode~="cast" then return nil,"Mode: auto, effect, or cast." end
    if mode~="effect" and (not duration or duration>3600) then return nil,"Enter a fallback duration greater than 0 and at most 3600 seconds." end
    return {effect=effect,duration=duration or 0,mode=mode}
end

function T:SetRule(key,effect,duration,mode,index)
    if not key then return false,"No skill in that slot." end
    local rule,problem=T.Validate(effect,duration,mode)
    if not rule then return false,problem end
    local ability=tonumber(key:match("^a:(%d+)$"))
    local crafted=tonumber(key:match("^c:(%d+):"))
    if crafted and GetAbilityIdForCraftedAbilityId then ability=GetAbilityIdForCraftedAbilityId(crafted) end
    local list=self:RulesFor(key,ability) or {}
    index=index or 1
    if index<1 or index>3 or index>#list+1 then return false,"Add effect entries in order (1-3)." end
    for i,r in ipairs(list) do
        if i~=index and r.effect==rule.effect then return false,"This effect ID is already tracked on the skill." end
    end
    -- Replace list identity so the HUD invalidates its cached fill.
    local copy={}
    for i,r in ipairs(list) do copy[i]=r end
    copy[index]=rule; self.rules[key]=copy; self.chainSpecs[key]=nil
    -- Running timers of this position stop: effect timers are stored under
    -- their ID, fixed timers under -position.
    local bucket=self.fallback[key]
    if bucket then
        local old=list[index]
        if old then bucket[fallbackKey(old,index)]=nil; bucket[old.effect]=nil end
        bucket[rule.effect]=nil; bucket[-index]=nil
    end
    self.targetLearn[key]=nil; self.lastTarget[key]=nil
    self.nativeFallbackScanned={}
    self.retVersion=(self.retVersion or 0)+1; self.targetRev=(self.targetRev or 0)+1
    self.stateGen=(self.stateGen or 1)+1
    return true,rule
end

-- Replace every timer of a skill at once (the tracking window's Save).
function T:SetRules(key,list)
    if not key then return false,"No skill in that slot." end
    -- Positions are kept: an empty middle stays the game's own timer and a
    -- lower-left timer stays lower left ({mode="off"} fills the gap).
    local copy,seen,promoted,last={},{},false,0
    for i=1,3 do if list[i] then last=i end end
    for i=1,last do
        local r=list[i]
        if r then
            local rule,problem
            if r.keep then
                -- An unchanged row keeps every field of its rule (placement,
                -- follow-up, fallback mode/seconds of built-in rules). It was
                -- valid when saved, so it is copied, not validated again.
                rule={}
                for k,v in pairs(r.keep) do rule[k]=v end
                rule.promote=nil
            else
                rule,problem=T.Validate(r.effect,r.duration,r.mode)
                if not rule then return false,problem end
            end
            if rule.mode~="cast" then
                if seen[rule.effect] then return false,"This effect ID is already tracked on the skill." end
                seen[rule.effect]=true
            end
            copy[i]=rule
            -- One corner timer may move to the middle when the middle ends.
            if r.promote and i>=2 and not promoted then rule.promote=true; promoted=true end
        else copy[i]={effect=0,duration=0,mode="off"} end
    end
    self.rules[key]=last>0 and copy or nil
    self.fallback[key]=nil; self.chainSpecs[key]=nil; self.targetLearn[key]=nil; self.lastTarget[key]=nil
    self.nativeFallbackScanned={}
    self.retVersion=(self.retVersion or 0)+1; self.targetRev=(self.targetRev or 0)+1
    self.stateGen=(self.stateGen or 1)+1
    return true,#copy
end
function T:ClearRule(key,index)
    if not key then return end
    self.chainSpecs[key]=nil; self.targetLearn[key]=nil; self.lastTarget[key]=nil
    self.nativeFallbackScanned={}
    self.retVersion=(self.retVersion or 0)+1; self.targetRev=(self.targetRev or 0)+1
    self.stateGen=(self.stateGen or 1)+1
    local list=self.rules[key]
    if not index then self.rules[key]=nil; self.fallback[key]=nil
    elseif list and list[index] then
        local copy={}
        local bucket=self.fallback[key]
        local moved={}
        for i,r in ipairs(list) do
            if i~=index then
                copy[#copy+1]=r
                -- Fixed timers are keyed by position: follow the shift.
                if bucket and r.mode=="cast" then moved[#copy]=bucket[-i] or false end
            end
        end
        self.rules[key]=#copy>0 and copy or nil
        if bucket then
            if list[index].mode~="cast" then bucket[list[index].effect]=nil end
            for i=1,#list do bucket[-i]=nil end
            for i,v in pairs(moved) do if v then bucket[-i]=v end end
        end
        self.lastTarget[key]=nil
    end
end

-- Classify the actual slot target at bind time. Prefer ESO's native localized
-- target-type string constants and fall back to anchor skills when unavailable.
local targetEnemyDescription,targetSelfDescription,targetGroundDescription,targetAreaDescription,targetConeDescription
local targetDescCache,targetDescCount={},0
local function clearTargetDescCache()
    for k in pairs(targetDescCache) do targetDescCache[k]=nil end
    targetDescCount=0
    targetEnemyDescription,targetSelfDescription,targetGroundDescription,targetAreaDescription,targetConeDescription=nil,nil,nil,nil,nil
    resolvedSecondUnits=nil
end
T.ResetTargetDescriptionCache=clearTargetDescCache
local function timerTargetDescription(ability,skipCache)
    if not ability or not GetAbilityTargetDescription then return "" end
    if not skipCache then
        local cached=targetDescCache[ability]
        if cached~=nil then return cached end
    end
    local raw=GetAbilityTargetDescription(ability,nil,"player")
    local value=normalizedName(raw):match("^%s*(.-)%s*$") or ""
    if not skipCache and type(ability)=="number" and ability>0 then
        if targetDescCount>=256 then clearTargetDescCache() end
        targetDescCache[ability]=value; targetDescCount=targetDescCount+1
    end
    return value
end
T.TargetDescription=timerTargetDescription
local function nativeTargetLabel(siConst,fallbackId)
    if type(GetString)=="function" and siConst~=nil then
        local raw=GetString(siConst)
        if type(raw)=="string" and raw~="" then
            local value=normalizedName(raw):match("^%s*(.-)%s*$") or ""
            if value~="" then return value end
        end
    end
    return fallbackId and timerTargetDescription(fallbackId) or ""
end
T.TargetLabel=nativeTargetLabel
local function timerTargetScope(id,category,effective,isCrafted)
    if not id then return nil end
    if BUILTIN.groundTimers[id] then return "ground" end
    if BUILTIN.selfTimers and BUILTIN.selfTimers[id] then return "self" end
    if not GetAbilityTargetDescription then return nil end
    if effective==nil then effective=GetEffectiveAbilityIdForAbilityOnHotbar and GetEffectiveAbilityIdForAbilityOnHotbar(id,category) end
    if BUILTIN.groundTimers[effective] then return "ground" end
    if BUILTIN.selfTimers and BUILTIN.selfTimers[effective] then return "self" end
    local value=timerTargetDescription(effective and effective>0 and effective or id,isCrafted)
    if value=="" and effective and effective~=id then value=timerTargetDescription(id,isCrafted) end
    if value=="" then return nil,value end
    if not targetEnemyDescription then local enemy=nativeTargetLabel(SI_TARGETTYPE0,117624); if enemy~="" then targetEnemyDescription=enemy end end
    if value=="enemy" or value==targetEnemyDescription then return "enemy",value end
    if not targetSelfDescription then local own=nativeTargetLabel(SI_TARGETTYPE2,61507); if own~="" then targetSelfDescription=own end end
    if value=="self" or value==targetSelfDescription then return "self",value end
    -- Prefer ESO's native localized target-type constants (falling back to
    -- Caltrops / Vigor / Fiery Breath anchors). Never equate a ground label
    -- with area/cone if a client reports identical descriptions for both.
    if not targetGroundDescription then local v=nativeTargetLabel(SI_ABILITY_TOOLTIP_TARGET_TYPE_GROUND,33376); if v~="" then targetGroundDescription=v end end
    if not targetAreaDescription then local v=nativeTargetLabel(SI_ABILITY_TOOLTIP_TARGET_TYPE_AREA,61503); if v~="" then targetAreaDescription=v end end
    if not targetConeDescription then local v=nativeTargetLabel(SI_ABILITY_TOOLTIP_TARGET_TYPE_CONE,20917); if v~="" then targetConeDescription=v end end
    if value=="ground" or (value==targetGroundDescription and value~=targetAreaDescription and value~=targetConeDescription) then return "ground",value end
    if value=="area" or value=="cone" or value==targetAreaDescription or value==targetConeDescription then return "area",value end
    return "other",value
end
local selfTargetEffects,selfTargetCount={},0
local function isSelfTargetEffect(id)
    if not id or not GetAbilityTargetDescription then return false end
    local cached=selfTargetEffects[id]
    if cached~=nil then return cached end
    local value=timerTargetDescription(id)
    if value=="" then return false end
    if not targetSelfDescription then local own=nativeTargetLabel(SI_TARGETTYPE2,61507); if own~="" then targetSelfDescription=own end end
    local result=(value=="self" or value==targetSelfDescription)
    if selfTargetCount>=256 then
        for k in pairs(selfTargetEffects) do selfTargetEffects[k]=nil end
        selfTargetCount=0
    end
    selfTargetEffects[id]=result; selfTargetCount=selfTargetCount+1
    return result
end

-- A broad runtime ability-list notification is not a character respec.
-- Verify native identity of ordinary, already resolved slots without
-- resolving their rules again. Crafted/custom/locked and racial rules
-- retain the full binding path (their metadata can have other inputs).
function T:NativeBindingUnchanged(slot,index,category,sampledRaw)
    if slot.bindingOwner~=self or slot.bindingIndex~=index or slot.bindingCategory~=category
        or slot.ruleLock or slot.customTimer then return false end
    local previous=slot.abilityKey
    if previous and (previous:sub(1,2)=="c:" or self.rules[previous] or BUILTIN.racialDuration[slot.abilityId]) then return false end
    local key,id,raw,chained=T.IdentifySlot(index,category,sampledRaw)
    if key~=slot.abilityKey or id~=slot.abilityId or identityRaw(id,raw,chained)~=slot.bindingIdentityRaw then return false end
    if not id then return slot.bindingEffective==nil and slot.bindingName==nil and slot.bindingAbilityName==nil end
    local effective=GetEffectiveAbilityIdForAbilityOnHotbar and GetEffectiveAbilityIdForAbilityOnHotbar(id,category) or id
    if effective~=slot.bindingEffective then return false end
    local name,abilityName=bindingNames(index,category,id,chained)
    return name and name~="" and abilityName and abilityName~=""
        and name==slot.bindingName and abilityName==slot.bindingAbilityName
end

function T:Bind(slot,index,category,reuse,lockMode,sampledRaw)
    local key,id,raw,chained=T.IdentifySlot(index,category,sampledRaw)
    local idRaw=identityRaw(id,raw,chained)
    -- The binding owns the effective rule, not the account-wide saved rule.
    -- Retain a resolved lock on unchanged identities until the owner
    -- revalidates it after allocation/equipment/settings changes.
    if lockMode==nil then lockMode=slot.abilityKey==key and slot.ruleLock or false end
    local rule,ruleKey=self:RulesFor(key,id)
    local custom=ruleKey and self.rules[ruleKey]==rule and rule~=nil
    if lockMode and custom then
        if lockMode=="middle" and rule[1] and rule[1].mode~="off" then
            local any=false
            for i=2,#rule do if rule[i].mode~="off" then any=true; break end end
            if any then
                if slot.maskedRuleSource~=rule then
                    local copy={}
                    for i,r in ipairs(rule) do copy[i]=r end
                    copy[1]={effect=0,duration=0,mode="off"}
                    slot.maskedRuleSource,slot.maskedRule=rule,copy
                end
                rule=slot.maskedRule
                ruleKey=ruleKey.."#middle"
            else
                rule,ruleKey=self:RulesFor(key,id,true); custom=false
                if ruleKey then ruleKey=ruleKey.."#locked" end
            end
        elseif lockMode=="all" then
            rule,ruleKey=self:RulesFor(key,id,true); custom=false
            if ruleKey then ruleKey=ruleKey.."#locked" end
        end
    else lockMode=false end
    slot.ruleLock=lockMode
    -- Only the incremental hotbar path may reuse metadata. Explicit skill,
    -- settings, passive and lifecycle invalidations still run a full bind.
    local effective=id and GetEffectiveAbilityIdForAbilityOnHotbar and GetEffectiveAbilityIdForAbilityOnHotbar(id,category) or id
    local name,abilityName=bindingNames(index,category,id,chained)
    if reuse and slot.bindingOwner==self and slot.bindingIndex==index and slot.bindingCategory==category
        and slot.abilityKey==key and slot.abilityId==id and slot.bindingIdentityRaw==idRaw and slot.bindingEffective==effective
        and slot.bindingName==name and slot.bindingAbilityName==abilityName and slot.track==rule and slot.trackKey==ruleKey
        and (not id or (name and name~="" and abilityName and abilityName~="")) then
        return false,false
    end
    local oldCategory,oldKey,oldVisualKey,oldId=slot.bindingCategory,slot.abilityKey,slot.visualKey,slot.abilityId
    local oldTrack,oldTrackKey,oldScope,oldCustom=slot.track,slot.trackKey,slot.timerTargetScope,slot.customTimer
    local oldTargetEff,oldProcEff,oldHasReady,oldToggle=slot.targetEffect,slot.procEffect,slot.readyEffects~=nil,slot.toggleGroup
    local oldPrimary=oldTrack and oldTrack[1]
    if oldPrimary and oldPrimary.mode=="off" then oldPrimary=nil end
    local oldWasArea=(oldScope=="area" and not oldCustom and not oldPrimary and oldTargetEff~=nil and oldTargetEff==oldId)
    local oldRecipEff,oldRecipAliases,oldSharedEff=slot.recipientEffect,slot.recipientAliases,slot.sharedEffect
    local oldChargeId,oldChain,oldStackEff,oldTargetStackEff=slot.chargeId,slot.chain,slot.stackEffect,slot.targetStackEffect
    local oldDevice,oldShield,oldCombatTimer=slot.deviceParent,slot.shieldCharges,slot.combatTimer
    local oldNw,oldFlame,oldLandslide,oldExt=slot.nwSlot,slot.flameSlot,slot.landslideSlot,slot.externalCountEffect
    local oldVamp,oldArc,oldFollow=slot.vampirePassiveSlot,slot.arcanistPassiveSlot,slot.followTargetEligible
    local oldGroupBuff=slot.groupBuffCount
    slot.ttRetVer=nil; slot.tcGen=nil; slot.stGen=nil; slot.getCache=nil
    slot.bindingOwner,slot.bindingIndex,slot.bindingCategory=self,index,category
    slot.bindingIdentityRaw,slot.bindingEffective,slot.bindingName,slot.bindingAbilityName=idRaw,effective,name,abilityName
    local changed=oldKey~=key or oldId~=id or oldTrack~=rule or oldTrackKey~=ruleKey
    if changed then
        slot.effectEnd=nil; slot.lastHeight=nil
        slot.expiryActive={}
    end
    slot.abilityKey,slot.abilityId=key,id
    slot.visualKey=T.VisualKey(key)
    slot.track,slot.trackKey=rule,ruleKey
    local targetScope,targetText=timerTargetScope(id,category,effective,key and key:byte(1)==99)
    slot.timerTargetScope=targetScope
    slot.customTimer=not not custom
    local primary=rule and rule[1]
    if primary and primary.mode=="off" then primary=nil end
    local targetEffect=primary and (primary.mode~="cast" and primary.effect or nil) or (not primary and id and (builtinTargetEffect(id) or id) or nil)
    if id==39113 and primary and primary.mode=="cast" and primary.effect==109966 then targetEffect=109966 end
    local procEffect=key and self:GetProcRule(key,id) or nil
    local readyEffects=self.procRules[key]==nil and (BUILTIN.contingency[id] and BUILTIN.contingencyProcs or BUILTIN.readyProcs[id] and {BUILTIN.readyProcs[id]}) or nil
    local toggleGroup=toggleGroupFor(key,id)
    -- Instant proc-transform skills without a custom primary rule (Power Lash,
    -- Grim Focus/Merciless Resolve, Banner) have no per-target DoT count;
    -- leaving targetEffect nil prevents morph flips from churning event
    -- subscriptions and full buff recovery mid-combat.
    if toggleGroup=="banner" or (not primary and id and (FLAME_WHIPS[id] or BUILTIN.focusRequired[id])) then
        targetEffect=nil
    end
    slot.targetEffect=targetEffect
    slot.recipientEffect=BUILTIN.sharedRecipients[id]
    slot.recipientAliases=BUILTIN.groupRecipientAliases[id]
    slot.groupBuffCount=slot.recipientEffect~=nil or slot.recipientAliases~=nil or (not (primary and primary.shared) and (primary~=nil or not BUILTIN.shared[id]) and BUILTIN.groupBuffEffects[targetEffect]==true)
    slot.sharedEffect=primary and primary.shared and primary.effect or nil
    slot.chargeId=BUILTIN.chargeAliases[id] or (BUILTIN.chargeSkills[id]~=nil and id or nil)
    slot.chain=self:ChainSpec(key,id,lockMode and not custom)
    slot.matchName=id and GetAbilityName and normalizedName(abilityName):gsub("%^.*$","") or nil
    slot.readyEffects=readyEffects
    slot.procEffect=procEffect
    slot.toggleGroup=toggleGroup
    slot.isKnife=isKnife(key,id)
    -- A taunt (38254) shows its duration and taunted-enemy count, never a stack badge.
    slot.suppressStack=toggleGroup=="banner" or EXTERNAL_COUNTS[id]~=nil or slot.isKnife or BUILTIN.phaseBadge[id] or BUILTIN.topRightTimer[id]
        or targetEffect==TAUNT_EFFECT
    slot.stackEffect=not slot.suppressStack and STACK_SOURCES[id] or nil
    slot.stackOnlyPrimary=(primary and BUILTIN.stackOnlyEffects[primary.effect]) or
        (not primary and BUILTIN.stackOnlyEffects[slot.stackEffect]) or false
    slot.targetStackEffect=BUILTIN.targetStacks[id]
    slot.phaseStack=BUILTIN.phaseInfo[id] and id or nil
    slot.phaseBadge=BUILTIN.phaseBadge[id] or false
    slot.topRightTimer=BUILTIN.topRightTimer[id] or false
    slot.noStackGlow=BUILTIN.noStackGlow[id] or false
    slot.noStackLoop=BUILTIN.noStackLoop and BUILTIN.noStackLoop[id] or false
    slot.stackReadyAt=BUILTIN.stackReadyAt[id]
    slot.fragProc=BUILTIN.fragProc[id] or false
    slot.noExpiryGlow=BUILTIN.noExpiryGlow[targetEffect] or (targetEffect and self:IsOffBalance(targetEffect,targetEffect==id and abilityName or GetAbilityName and GetAbilityName(targetEffect))) or false
    if not slot.noExpiryGlow and rule then
        for _,entry in ipairs(rule) do
            local effect=entry.effect
            if effect and effect>0 and (BUILTIN.noExpiryGlow[effect] or self:IsOffBalance(effect,effect==id and abilityName or GetAbilityName and GetAbilityName(effect))) then
                slot.noExpiryGlow=true; break
            end
        end
    end
    slot.focusRequired=BUILTIN.focusRequired[id]
    -- Active proc glows already suppress the fill dynamically via procActive
    -- (ZeraUI.lua); do not lock Contingency or Fetcher Infection out of green
    -- duration fills once triggered into their active countdown phase.
    slot.noDurationFill=BUILTIN.noDurationFill[id] or slot.noExpiryGlow or slot.stackEffect==267744 or false
    slot.focusTarget=BUILTIN.focusTarget[id] or false
    slot.noNativeTimer=BUILTIN.noNativeTimer[id] or BUILTIN.topRightTimer[id] or slot.stackOnlyPrimary or
        BUILTIN.stackOnlyEffects[slot.stackEffect] or false
    slot.deviceParent=BUILTIN.devices[id] and id or nil
    slot.shieldCharges=BUILTIN.shieldCharges[id] and id or nil
    slot.combatTimer=BUILTIN.combatTimers[id] and id or nil
    slot.nwSlot=id and siphonSlot(id,index,category)
    slot.skullSlot=id and BUILTIN.skullSlots and BUILTIN.skullSlots[id] or false
    slot.corpseSummon=id and BUILTIN.corpseSummons and BUILTIN.corpseSummons[id] or nil
    slot.corpseSummonCombatOnly=id and BUILTIN.corpseSummonCombatOnly and BUILTIN.corpseSummonCombatOnly[id] or false
    slot.landslideSlot=WHIPS[id]
    slot.flameSlot=FLAME_WHIPS[id]
    slot.externalCountEffect=EXTERNAL_COUNTS[id]
    slot.vampirePassiveSlot=FRENZY_SLOTS[id] or false
    slot.arcanistPassiveSlot=FATECARVER_SLOTS[id] and "Fatecarver" or DREAD_SLOTS[id] and "Tentacular Dread" or nil
    -- Precompute bind-time capability gates so UpdateSkillTimers avoids
    -- invoking Tracker helpers on ineligible slots every 100 ms tick.
    slot.groundTimer=slot.timerTargetScope=="ground" and not (primary and primary.placement)
    slot.groundNoTargetCount=slot.groundTimer and not slot.customTimer and not slot.groupBuffCount
    slot.hasTrackerPrimary=id~=nil and not slot.flameSlot and (slot.stackOnlyPrimary or slot.chain~=nil
        or slot.deviceParent~=nil or slot.combatTimer~=nil or slot.chargeId==46331 or primary~=nil)
    slot.canProc=slot.readyEffects~=nil or slot.procEffect~=nil or (slot.chain~=nil and slot.chain.trigger=="contingency")
    local customPrimary=slot.customTimer and primary~=nil
    local knifeUnique=primary~=nil and KNIFE_EFFECTS[primary.effect]==true
    slot.followTargetEligible=id~=nil and not (slot.chain or slot.toggleGroup or slot.deviceParent or slot.combatTimer
        or slot.chargeId or slot.phaseStack or slot.groupBuffCount or slot.sharedEffect or slot.noNativeTimer or slot.focusRequired)
        and not knifeUnique
        and not (primary and primary.mode=="cast")
        and (slot.timerTargetScope~="self" or customPrimary)
        and (not slot.groundTimer or customPrimary)
        and ((slot.timerTargetScope~=nil and slot.timerTargetScope~="other") or primary~=nil or (targetEffect~=nil and targetEffect~=id))
    -- Only mark syncDirty when an input consumed by T:Sync actually changed
    -- (avoids full 12-slot sync + buff recovery on Flame Lash / Focus proc flips).
    if oldCategory~=category or oldTrack~=rule or oldTrackKey~=ruleKey
        or ((targetEffect~=nil or rule~=nil) and oldScope~=slot.timerTargetScope)
        or oldTargetEff~=targetEffect or oldProcEff~=procEffect or oldHasReady~=(readyEffects~=nil) or oldToggle~=toggleGroup
        or oldRecipEff~=slot.recipientEffect or oldRecipAliases~=slot.recipientAliases or oldSharedEff~=slot.sharedEffect
        or oldChargeId~=slot.chargeId or oldChain~=slot.chain or oldStackEff~=slot.stackEffect or oldTargetStackEff~=slot.targetStackEffect
        or oldDevice~=slot.deviceParent or oldShield~=slot.shieldCharges or oldCombatTimer~=slot.combatTimer
        or oldNw~=slot.nwSlot or oldFlame~=slot.flameSlot or oldLandslide~=slot.landslideSlot or oldExt~=slot.externalCountEffect
        or oldVamp~=slot.vampirePassiveSlot or oldArc~=slot.arcanistPassiveSlot or oldFollow~=slot.followTargetEligible
        or oldGroupBuff~=slot.groupBuffCount
        or (oldKey~=key and (oldWasArea or (self.trackingPolicies[key] or self.trackingPolicies[slot.visualKey])~=(oldKey and (self.trackingPolicies[oldKey] or self.trackingPolicies[oldVisualKey])) or slot.track~=nil or slot.sharedEffect~=nil or slot.recipientAliases~=nil or slot.recipientEffect~=nil or slot.chain~=nil or (slot.timerTargetScope=="area" and not slot.customTimer and not primary and targetEffect==id))) then
        self.syncDirty=true
    end
    return changed,true,targetText
end
function T:ChainSpec(key,id,ignoreCustom)
    if not key or not id then return nil end
    -- A user-defined effect list for the skill always wins.
    if not ignoreCustom and (self.rules[key] or self.rules["a:"..id]) then return nil end
    local cached=self.chainSpecs[key]
    if cached~=nil then return cached or nil end
    local spec=false
    if isContingency(key,id) then
        -- No readable script durations: leave the skill to the game timer.
        local phases,names=contingencyPhases(key,id)
        local rune=GetAbilityDuration and positive(GetAbilityDuration(id,nil,"player"))
        if phases then spec={trigger="contingency",phases=phases,names=names,rune=rune and rune>=5000 and rune<=60000 and rune or 22000} end
    elseif CAST_CHAINS[id] then
        local phases,names=castPhases(id)
        spec={trigger="cast",phases=phases,names=names}
    end
    self.chainSpecs[key]=spec
    return spec or nil
end
function T:ResetChainSpecs()
    self.chainSpecs={}
end
function T:RefreshSlotChain(slot)
    if not slot or not slot.abilityKey or not slot.abilityId then return end
    slot.chain=self:ChainSpec(slot.abilityKey,slot.abilityId,slot.ruleLock and not slot.customTimer)
end
function T:StartChain(key,spec,at)
    if not key or not spec or #spec.phases==0 then return end
    local state=self.chainState[key] or {}
    for i,ms in ipairs(spec.phases) do
        local r=state[i] or {}; r.finish=at+ms; r.duration=ms; state[i]=r
    end
    for i=#spec.phases+1,#state do state[i]=nil end
    self.chainState[key]=state
end
-- Ulfsild's rune triggers on the next ability cast with a cost or a dodge.
-- A dodge shows only as a fade of the rune buff, even 190 ms after the cast
-- when the dodge cancels the cast animation. The fade is held briefly: a
-- recast of the rune reports fade and gain in the same frame, and that gain
-- clears the hold so the recast never counts as a trigger.
function T:TriggerPrimed(at)
    local p=self.primed
    self.primed=nil
    if p then
        local spec=self.chainSpecs[p.key]
        if spec==nil and p.id then spec=self:ChainSpec(p.key,p.id) end
        if not spec then spec=p.spec end
        self:StartChain(p.key,spec or nil,at)
    end
end
function T:ObserveCast(key,now)
    local p=self.primed
    if not self.enabled or not p or key==p.key then return end
    if now>p.untilTime then self.primed=nil; return end
    if now-p.castAt>100 then self:TriggerPrimed(now) end
end
function T:ObservePrime(change,endTime)
    local now=GetFrameTimeMilliseconds()
    local p=self.primed
    if change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED then
        if not p and self.contingencyKey then
            p={key=self.contingencyKey,castAt=now,untilTime=now+22000}; self.primed=p
        end
        if p and type(endTime)=="number" and endTime>0 then
            local left=(endTime-GetGameTimeSeconds())*1000
            if left>0 then p.untilTime=now+left; p.gameEnd=endTime; p.fadeAt=nil end
        end
    elseif change==EFFECT_RESULT_FADED and p and p.replacedEnd and type(endTime)=="number" and math.abs(endTime-p.replacedEnd)<=.05 then
        p.replacedEnd=nil
    elseif change==EFFECT_RESULT_FADED and p and not p.fadeAt then
        local early=p.gameEnd and GetGameTimeSeconds()<p.gameEnd-.4 or (not p.gameEnd and now<p.untilTime-400)
        if not early then self.primed=nil else p.fadeAt=now end
    end
end
function T:ChainGet(slot,now,index)
    local p=self.primed
    if p and p.fadeAt and now-p.fadeAt>=300 then self:TriggerPrimed(p.fadeAt)
    elseif p and now>p.untilTime+500 then self.primed=nil end
    local state=self.chainState[slot.abilityKey]
    local k=0
    if state then for i=1,#state do
        local r=state[i]
        if r.finish>now then k=k+1; if k==index then return r.finish-now,r.duration,0,false end end
    end end
    if index==1 then return 0,0,0,false end
    return nil
end
function T:ChainRemaining(slot,now)
    local state=self.chainState[slot.abilityKey]
    local last=state and state[#state]
    return last and last.finish>now and last.finish-now or 0
end
-- Debuff timers follow the enemy you look at (like a target frame): your
-- own debuffs on the reticle target are read once per change, and a skill
-- whose debuff was seen on an enemy shows that target's time, 0 if the
-- target lacks it, and keeps the last target's time while you look away.
local RETICLE_NS="ZeraUIFollowTarget"
function T:SyncFollowTarget(enabled)
    enabled=enabled and true or false
    -- followRegistered starts as nil. Compare it as a boolean, otherwise a
    -- disabled follow mode never reaches its steady state and every slot
    -- refresh wipes target memory and forces a full Sync rebuild.
    if self.followTarget==enabled and (self.followRegistered or false)==enabled then return end
    local wasEnabled=self.followTarget==true
    self.followTarget=enabled
    self.retVersion=(self.retVersion or 0)+1
    if enabled and not self.followRegistered and EVENT_EFFECT_CHANGED then
        EVENT_MANAGER:RegisterForEvent(RETICLE_NS,EVENT_EFFECT_CHANGED,self.reticleEffectCallback)
        EVENT_MANAGER:AddFilterForEvent(RETICLE_NS,EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"reticleover")
        EVENT_MANAGER:AddFilterForEvent(RETICLE_NS,EVENT_EFFECT_CHANGED,REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER)
        self.followRegistered=true; self.retDirty=true
    elseif not enabled and self.followRegistered then
        EVENT_MANAGER:UnregisterForEvent(RETICLE_NS,EVENT_EFFECT_CHANGED)
        self.followRegistered=false; self.retMine=nil; self.retHostile=false
    end
    if not enabled then
        self.followRegistered=false
        self.retMine=nil; self.retHostile=false
        -- Only a real ON->OFF transition invalidates learned targets/bindings.
        if wasEnabled then self.targetLearn={}; self.lastTarget={}; self.syncDirty=true; self.targetRev=(self.targetRev or 0)+1; self.stateGen=(self.stateGen or 1)+1 end
    end
end
function T:ReticleChanged() self.retDirty=true end
-- Lowercased, color-free names of reticle effects. Effect names repeat all
-- fight long, so each is converted once; the cache is wiped if it ever
-- grows large (strings are never collected from weak tables).
local reticleNames,reticleNameCount={},0
local function reticleName(name)
    if type(name)~="string" then return "" end
    local clean=reticleNames[name]
    if clean then return clean end
    if reticleNameCount>=256 then
        for k in pairs(reticleNames) do reticleNames[k]=nil end
        reticleNameCount=0
    end
    clean=normalizedName(name):gsub("%^.*$","")
    reticleNames[name]=clean; reticleNameCount=reticleNameCount+1
    return clean
end
local function recomputeReticleKey(m,targetId,targetLname)
    local bestId,bestName,bestDmg
    local checkName=targetLname and targetLname~=""
    for _,r in pairs(m.bySlot) do
        if targetId and r.id==targetId then
            if not bestId or r.finish>bestId.finish then bestId=r end
        end
        if checkName and r.lname==targetLname then
            if not bestName or r.finish>bestName.finish then bestName=r end
            if r.damage then
                if bestDmg==nil then bestDmg=r
                elseif bestDmg and bestDmg.id~=r.id then bestDmg=false
                elseif bestDmg and r.finish>bestDmg.finish then bestDmg=r end
            end
        end
    end
    if targetId then m.byId[targetId]=bestId end
    if checkName then
        m.byName[targetLname]=bestName
        m.byDamageName[targetLname]=bestDmg
    end
end
function T:OnReticleEffect(_,change,effectSlot,name,_,beginTime,endTime,stackCount,_,_,effectType,abilityType,_,_,_,id)
    if change==EFFECT_RESULT_FULL_REFRESH then self.retDirty=true; return end
    if BUFF_EFFECT_TYPE_BUFF and effectType==BUFF_EFFECT_TYPE_BUFF then return end
    if not effectSlot or effectSlot<=0 or type(id)~="number" then self.retDirty=true; return end
    local m=self.retMine
    if self.retDirty or not self.retHostile or not m or not m.bySlot then self.retDirty=true; return end
    if change==EFFECT_RESULT_FADED then
        local old=m.bySlot[effectSlot]
        if not old then return end
        local now=GetFrameTimeMilliseconds()
        local game=GetGameTimeSeconds()
        if (type(endTime)=="number" and endTime>0 and old.gameEnd and endTime<old.gameEnd-.05)
            or (old.gameBegin and type(beginTime)=="number" and beginTime>0 and beginTime<old.gameBegin-.05) then return end
        -- Zero-clock replacement FADED on recast while our debuff is still live
        -- on the reticle: resync from the live snapshot instead of zeroing.
        if isZeroClockRecastFade(old,beginTime,endTime,"reticleover",old.id,now,game,true) then
            self.retDirty=true
            return
        end
        m.bySlot[effectSlot]=nil
        local free=m.free
        if #free<32 then free[#free+1]=old end
        recomputeReticleKey(m,old.id,old.lname)
        if m.idRev then bumpRev(m.idRev,old.id) end
        self.retVersion=(self.retVersion or 0)+1
        return
    elseif change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED then
        local game=GetGameTimeSeconds()
        local old=m.bySlot[effectSlot]
        if old and old.id==id and olderApplication(old.gameBegin,old.gameEnd,beginTime,endTime) then return end
        if type(endTime)~="number" or endTime<=game then
            if old then
                local now=GetFrameTimeMilliseconds()
                if old.id==id and old.finish and old.finish>now+300
                    and ((old.gainAt and now-old.gainAt<300) or unitHasEffect("reticleover",old.id,game,true)) then
                    self.retDirty=true
                    return
                end
                m.bySlot[effectSlot]=nil
                local free=m.free
                if #free<32 then free[#free+1]=old end
                recomputeReticleKey(m,old.id,old.lname)
                if m.idRev then bumpRev(m.idRev,old.id) end
                self.retVersion=(self.retVersion or 0)+1
            end
            return
        end
        local frame=GetFrameTimeMilliseconds()
        local lname=reticleName(name)
        local dmg=ABILITY_TYPE_DAMAGE~=nil and abilityType==ABILITY_TYPE_DAMAGE
        local finish=frame+(endTime-game)*1000
        local duration=(endTime-(tonumber(beginTime) or game))*1000
        local stacks=tonumber(stackCount) or 0
        local gameBegin=type(beginTime)=="number" and beginTime>0 and beginTime or nil
        local pureRefresh=false
        if old then
            local oldId,oldLname,oldFinish,oldDmg,oldDur,oldStacks=old.id,old.lname,old.finish,old.damage,old.duration,old.stacks
            old.id=id; old.finish=finish; old.duration=duration; old.damage=dmg; old.lname=lname; old.stacks=stacks
            old.gameEnd=endTime; old.gameBegin=gameBegin; old.gainAt=frame
            if oldId==id and oldLname==lname and finish>=oldFinish and dmg==oldDmg then
                pureRefresh=(oldDur==duration and oldStacks==stacks)
                local curId=m.byId[id]
                if not curId or finish>curId.finish then m.byId[id]=old end
                if lname~="" then
                    local curName=m.byName[lname]
                    if not curName or finish>curName.finish then m.byName[lname]=old end
                    if dmg then
                        local curDmg=m.byDamageName[lname]
                        if curDmg==nil then m.byDamageName[lname]=old
                        elseif curDmg and curDmg.id~=id then m.byDamageName[lname]=false
                        elseif curDmg and finish>curDmg.finish then m.byDamageName[lname]=old end
                    end
                end
            else
                recomputeReticleKey(m,oldId,oldLname)
                if oldId~=id or oldLname~=lname then recomputeReticleKey(m,id,lname) end
                if m.idRev and oldId~=id then bumpRev(m.idRev,oldId) end
            end
        else
            local free=m.free
            local freeN=#free
            local r
            if freeN>0 then r=free[freeN]; free[freeN]=nil else r={} end
            r.id=id; r.finish=finish; r.duration=duration; r.damage=dmg; r.lname=lname; r.stacks=stacks
            r.gameEnd=endTime; r.gameBegin=gameBegin; r.gainAt=frame
            m.bySlot[effectSlot]=r
            local curId=m.byId[id]
            if not curId or finish>curId.finish then m.byId[id]=r end
            if lname~="" then
                local curName=m.byName[lname]
                if not curName or finish>curName.finish then m.byName[lname]=r end
                if dmg then
                    local curDmg=m.byDamageName[lname]
                    if curDmg==nil then m.byDamageName[lname]=r
                    elseif curDmg and curDmg.id~=id then m.byDamageName[lname]=false
                    elseif curDmg and finish>curDmg.finish then m.byDamageName[lname]=r end
                end
            end
        end
        if m.idRev then bumpRev(m.idRev,id) end
        m.refreshRev=(m.refreshRev or 0)+1
        if not pureRefresh then self.retVersion=(self.retVersion or 0)+1 end
    end
end
function T:RefreshReticle(snapshot)
    if not self.followTarget then return end
    local tag="reticleover"
    local hostile=isHostileReticle()
    if hostile~=self.retHostile then self.retDirty=true end
    if not self.retDirty then return end
    self.retDirty=false
    if not hostile then
        if self.retHostile then
            local m=self.retMine
            -- Flush live reticle debuffs/stacks into lastTarget before clearing so
            -- looking away into empty space within 100 ms of a cast keeps the
            -- latest stacks and timer (e.g. Magma Fist, Carve).
            if self.keepLastTarget~=false and self.followExact and m and m.byId then
                for effectId,r in pairs(m.byId) do
                    local list=self.followExact[effectId]
                    if list then
                        for i=1,#list do
                            local s=list[i]
                            local key=s and s.abilityKey
                            if key and s.followTargetEligible then
                                self.targetLearn[key]=effectId
                                local last=self.lastTarget[key] or {}; self.lastTarget[key]=last
                                if not last.finish or math.abs(last.finish-r.finish)>150 then last.unitId=nil end
                                last.finish,last.duration,last.stacks=r.finish,r.duration,r.stacks or 0
                            end
                        end
                    end
                end
            end
            self.retHostile=false
            self.retVersion=(self.retVersion or 0)+1
            if m then
                local free=m.free
                local freeN=free and #free or 0
                if m.bySlot then
                    for sk,rec in pairs(m.bySlot) do
                        m.bySlot[sk]=nil
                        if free and freeN<32 then freeN=freeN+1; free[freeN]=rec end
                    end
                end
                for k in pairs(m.byId) do m.byId[k]=nil end
                for k in pairs(m.byName) do m.byName[k]=nil end
                if m.byDamageName then for k in pairs(m.byDamageName) do m.byDamageName[k]=nil end end
                if m.idRev then for k in pairs(m.idRev) do m.idRev[k]=nil end end
            end
        end
        return
    end
    self.retVersion=(self.retVersion or 0)+1
    local m=self.retMine
    if not m then m={byId={},byName={},byDamageName={},bySlot={},free={},idRev={}}; self.retMine=m end
    local free=m.free
    local freeN=#free
    for sk,rec in pairs(m.bySlot) do
        m.bySlot[sk]=nil
        if freeN<32 then freeN=freeN+1; free[freeN]=rec end
    end
    for k in pairs(m.byId) do m.byId[k]=nil end
    for k in pairs(m.byName) do m.byName[k]=nil end
    for k in pairs(m.byDamageName) do m.byDamageName[k]=nil end
    for k in pairs(m.idRev) do m.idRev[k]=nil end
    self.retHostile=true
    if not GetNumBuffs or not GetUnitBuffInfo then return end
    local frame,game=GetFrameTimeMilliseconds(),GetGameTimeSeconds()
    -- One reused record per matching effect: nothing outside this cache
    -- keeps a record (TargetTimer copies the numbers it needs).
    local count,info=GetNumBuffs,GetUnitBuffInfo
    if snapshot then count,info=snapshot:Readers(tag) end
    for i=1,count(tag) or 0 do
        local name,start,finish,effectSlot,stacks,_,_,kind,abilityType,_,id,_,mine=info(tag,i)
        -- A known buff is not a hostile debuff even when cast by us.
        if mine and (not BUFF_EFFECT_TYPE_BUFF or kind~=BUFF_EFFECT_TYPE_BUFF) and type(finish)=="number" and finish>game and type(id)=="number" then
            local r
            if freeN>0 then r=free[freeN]; free[freeN]=nil; freeN=freeN-1 else r={} end
            local lname=reticleName(name)
            r.id=id
            r.finish=frame+(finish-game)*1000; r.duration=(finish-(tonumber(start) or game))*1000
            r.stacks=tonumber(stacks) or 0
            r.gameEnd=finish; r.gameBegin=type(start)=="number" and start>0 and start or nil; r.gainAt=nil
            r.damage=ABILITY_TYPE_DAMAGE~=nil and abilityType==ABILITY_TYPE_DAMAGE
            r.lname=lname
            m.bySlot[effectSlot and effectSlot>0 and effectSlot or -i]=r
            local old=m.byId[id]
            if not old or r.finish>old.finish then m.byId[id]=r end
            local byName=m.byName[lname]
            if lname~="" and (not byName or r.finish>byName.finish) then m.byName[lname]=r end
            if r.damage and lname~="" then
                local damage=m.byDamageName[lname]
                -- Two different damage IDs of the same name are ambiguous.
                -- A curated ID can still select the correct one explicitly.
                if damage==nil then m.byDamageName[lname]=r
                elseif damage and damage.id~=id then m.byDamageName[lname]=false
                elseif damage and r.finish>damage.finish then m.byDamageName[lname]=r end
            end
        end
    end
end
-- An area/cone cast can either leave a placed object or attach a DoT to
-- each enemy. Without an explicit rule, only a confirmed own timed damage
-- effect of the same skill and duration may establish target ownership.
local function areaProbe(slot)
    local primary=slot.track and slot.track[1]
    return slot.timerTargetScope=="area" and not slot.customTimer and not primary and slot.targetEffect==slot.abilityId
end
local function groundTimer(slot)
    local primary=slot.track and slot.track[1]
    -- A triggered trap can attach a DoT after its placement phase.
    return slot.timerTargetScope=="ground" and not (primary and primary.placement)
end
local function matchingAreaDamage(slot,r)
    local span=slot.skillDuration
    return r and r.damage and span and span>1500 and math.abs(r.duration-span)<=math.max(500,span*.15)
end
-- Plain lookups (a nil key reads as nil): no closure or helper call per
-- slot on the HUD tick.
function T:MatchReticle(slot)
    local m=self.retMine
    if not m then return nil end
    local byId=m.byId
    local best,r
    -- Only the middle timer follows the target; corner timers keep theirs.
    local primary=slot.track and slot.track[1]
    if primary and primary.mode~="cast" and primary.mode~="off" and not primary.shared then
        best=byId[primary.effect]
        r=byId[primary.followup]; if r and (not best or r.finish>best.finish) then best=r end
        -- Curated/custom effect IDs are authoritative. A same-name side
        -- effect or the initial hit may have a completely different timer.
        return best
    end
    if slot.targetEffect and slot.targetEffect~=slot.abilityId then return byId[slot.targetEffect] end
    if areaProbe(slot) then
        local learned=self.targetLearn[slot.abilityKey]
        if learned then return byId[learned] end
        local exact=byId[slot.abilityId]
        if matchingAreaDamage(slot,exact) then return exact end
        local candidate=m.byDamageName and m.byDamageName[slot.matchName]
        if matchingAreaDamage(slot,candidate) then return candidate end
        return nil
    end
    best=byId[self.targetLearn[slot.abilityKey]]
    r=byId[slot.targetEffect]; if r and (not best or r.finish>best.finish) then best=r end
    r=byId[slot.abilityId]; if r and (not best or r.finish>best.finish) then best=r end
    if not best and slot.matchName and slot.matchName~="" and slot.timerTargetScope=="enemy" then
        -- A name alone is ambiguous (hit, interrupt, status effect, DoT).
        -- Only learn it if the game's own tooltip duration corroborates it.
        local candidate=m.byName[slot.matchName]
        local span=slot.skillDuration
        if candidate and span and span>1500 and math.abs(candidate.duration-span)<=math.max(500,span*.15) then best=candidate end
    end
    return best
end
function T:CanFollowTarget(slot,probe)
    if not self.followTarget or not slot.abilityKey then return false end
    if slot.chain or slot.toggleGroup or slot.deviceParent or slot.combatTimer or slot.chargeId or slot.phaseStack or slot.groupBuffCount or slot.sharedEffect or slot.noNativeTimer then return false end
    local p=self:Policy(slot)
    if p and (p.timer=="first" or p.timer=="last") then return false end
    local primary=slot.track and slot.track[1]
    if primary and (primary.mode=="cast" or KNIFE_EFFECTS[primary.effect]) then return false end
    if slot.timerTargetScope=="self" and not (slot.customTimer and primary and primary.mode~="off") then return false end
    if groundTimer(slot) and not (slot.customTimer and primary and primary.mode~="off") then return false end
    if areaProbe(slot) then return probe==true or self.targetLearn[slot.abilityKey]~=nil end
    -- An unconfigured area/ground/ally skill keeps its native timer. Its
    -- secondary enemy effect is not evidence of the cast's own duration.
    if (slot.timerTargetScope==nil or slot.timerTargetScope=="other") and not (primary and primary.mode~="off") and not (slot.targetEffect and slot.targetEffect~=slot.abilityId) then return false end
    return true
end
local function isSingleReticleId(self,slot)
    local primary=slot.track and slot.track[1]
    if primary and primary.mode~="off" then return primary.followup==nil end
    if slot.targetEffect and slot.targetEffect~=slot.abilityId then return true end
    if areaProbe(slot) and slot.abilityKey and self.targetLearn[slot.abilityKey]~=nil then return true end
    return false
end
local function cacheTargetTimer(self,slot,retVer,key,kind,finish,duration,matchedId,stacks)
    slot.ttRetVer=retVer; slot.ttKey=key; slot.ttSkillDur=slot.skillDuration
    slot.ttTrack=slot.track
    slot.ttRetHostile=self.retHostile; slot.ttKeepLast=self.keepLastTarget; slot.ttFollow=self.followTarget
    slot.ttKind=kind; slot.ttFinish=finish; slot.ttDuration=duration; slot.ttStacks=stacks or 0
    slot.ttMatchedId=matchedId
    local m=self.retMine
    if kind=="match" and matchedId then
        local single=isSingleReticleId(self,slot)
        slot.ttSingleId=single
        if single then
            local idRev=m and m.idRev
            slot.ttIdRev=idRev and (idRev[matchedId] or 0) or 0
        else
            slot.ttRefreshRev=m and (m.refreshRev or 0) or 0
        end
    else
        slot.ttSingleId=false; slot.ttIdRev=0; slot.ttRefreshRev=0
    end
end
function T:TargetTimer(slot,now)
    local retVer=self.retVersion or 1
    local key=slot.abilityKey
    if slot.ttRetVer==retVer and slot.ttKey==key and slot.ttSkillDur==slot.skillDuration
        and slot.ttTrack==slot.track
        and slot.ttRetHostile==self.retHostile and slot.ttKeepLast==self.keepLastTarget and slot.ttFollow==self.followTarget then
        local kind=slot.ttKind
        if kind=="match" then
            local m=self.retMine
            if slot.ttSingleId then
                local idRev=m and m.idRev
                if (idRev and (idRev[slot.ttMatchedId] or 0) or 0)==slot.ttIdRev then
                    local rem=math.max(0,slot.ttFinish-now)
                    return rem,rem>0 and slot.ttDuration or 0,rem>0 and (slot.ttStacks or 0) or 0
                end
            elseif (m and (m.refreshRev or 0) or 0)==slot.ttRefreshRev then
                local rem=math.max(0,slot.ttFinish-now)
                return rem,rem>0 and slot.ttDuration or 0,rem>0 and (slot.ttStacks or 0) or 0
            end
        elseif kind=="last" then
            local rem=math.max(0,slot.ttFinish-now)
            return rem,rem>0 and slot.ttDuration or 0,rem>0 and (slot.ttStacks or 0) or 0
        elseif kind=="zero" then return 0,0,0
        else return nil end
    end
    local learned=key and self.targetLearn[key] or nil
    if not self.retHostile and not (key and self.lastTarget[key]) then
        cacheTargetTimer(self,slot,retVer,key,"none",0,0)
        return nil
    end
    if not self:CanFollowTarget(slot,true) then
        cacheTargetTimer(self,slot,retVer,key,"none",0,0)
        return nil
    end
    if self.retHostile then
        local r=self:MatchReticle(slot)
        if r then
            if learned~=r.id then
                self.targetLearn[key]=r.id
                self.targetRev=(self.targetRev or 0)+1
                self.stateGen=(self.stateGen or 1)+1
                self.retVersion=(self.retVersion or 0)+1
                retVer=self.retVersion
                if areaProbe(slot) or (not (slot.track and slot.track[1]) and r.id~=slot.targetEffect) then
                    -- Subscribe only to positively identified IDs; no broad
                    -- combat listener or extra periodic scan for learned DoTs.
                    self.requested[r.id]=true
                    if self.targetsEnabled then self.targetWanted=self.targetWanted or {}; self.targetWanted[r.id]=true end
                    self:RegisterWatchedEffect(r.id)
                    if self.followExact then bindFollowEffect(self.followExact,self.syncPool and self.syncPool.followListFree,r.id,slot) end
                end
            end
            local last=self.lastTarget[key] or {}; self.lastTarget[key]=last
            if not last.finish or math.abs(last.finish-r.finish)>150 then last.unitId=nil end
            last.finish,last.duration,last.stacks=r.finish,r.duration,r.stacks or 0
            local rem=math.max(0,r.finish-now)
            cacheTargetTimer(self,slot,retVer,key,"match",r.finish,r.duration,r.id,r.stacks or 0)
            return rem,rem>0 and r.duration or 0,rem>0 and (r.stacks or 0) or 0
        end
        if learned then
            -- Forget the time but keep the table: switching between
            -- enemies with and without the DoT then allocates nothing.
            local last=self.lastTarget[key] or {}; self.lastTarget[key]=last
            last.finish=0; last.duration=0; last.stacks=0; last.unitId=nil
            cacheTargetTimer(self,slot,retVer,key,"zero",0,0,nil,0)
            return 0,0,0
        end
        cacheTargetTimer(self,slot,retVer,key,"none",0,0)
        return nil
    end
    -- Remembered per skill, so a slot that changed skills never shows the
    -- other skill's last target.
    local last=self.lastTarget[key]
    if self.keepLastTarget~=false and learned and last then
        -- Keep zero too. Otherwise looking away from an unaffected enemy
        -- resurrects the native timer or a different enemy's old DoT.
        local rem=math.max(0,last.finish-now)
        cacheTargetTimer(self,slot,retVer,key,"last",last.finish,last.duration,nil,last.stacks or 0)
        return rem,rem>0 and last.duration or 0,rem>0 and (last.stacks or 0) or 0
    end
    cacheTargetTimer(self,slot,retVer,key,"none",0,0)
    return nil
end
function T:RefreshToggleGroup(group)
    local active=false
    for _,id in ipairs(TOGGLE_GROUPS[group]) do if self.toggleBuffs[id] then active=true; break end end
    self.toggleState[group]=active
end
function T:RefreshBannerToggle(activeSlots,category)
    -- Only the settled active bar supplies the toggle shared by both rows.
    for i=1,5 do
        local s=activeSlots[i]
        if s.toggleGroup=="banner" and s.boundCategory==category and s.boundRaw==GetSlotBoundId(i+2,category) then
            self.toggleState.banner=not IsUnitDead("player") and IsSlotToggled(i+2,category)==true
            return
        end
    end
    self.toggleState.banner=nil
end
function T:ToggleActive(slot,index,category)
    local group=slot.toggleGroup
    if group=="banner" then return self.toggleState.banner==true end
    if group and self.toggleObserved[group] then return self.toggleState[group]==true end
    return IsSlotToggled(index,category)==true
end

function T:GetProcRule(key,id)
    local value=self.procRules[key]
    if value==false then return nil end
    return value or (BUILTIN.fragProc[id] and 46327 or nil)
end
function T:SetProcRule(key,value)
    if not key then return false,"No skill in that slot." end
    local id=integer(value)
    if not id then return false,"Proc effect ID must be a positive integer." end
    self.procRules[key]=id
    return true,"Proc effect saved: "..id
end
function T:ClearProcRule(key,disableDefault)
    if key then
        if disableDefault then self.procRules[key]=false else self.procRules[key]=nil end
        self.syncDirty=true
    end
end
function T:ProcActive(slot,now)
    if self.procEnabled and slot.readyEffects then
        for _,id in ipairs(slot.readyEffects) do
            local bucket=self.real[id]
            if bucket then for _,r in pairs(bucket) do if r.finish>now then return true end end end
            bucket=self.scan[id]
            if bucket then for _,r in pairs(bucket) do if r.finish>now then return true end end end
            local ready=self.readyPermanent and self.readyPermanent[id]
            if ready and next(ready) then return true end
        end
    end
    local p=self.primed
    if self.procEnabled and p and p.key==slot.abilityKey and now<p.untilTime and not p.fadeAt then return true end
    local state=self.procEnabled and slot.procEffect and self.procState[slot.procEffect]
    if state and state>now then return true end
    if state then self.procState[slot.procEffect]=nil end
    return false
end
local function cacheTargetCount(self,slot,gen,key,targetId,followId,sharedId,count,minExpiry)
    local er,sr=self.effectRev,self.sharedRev
    slot.tcGen=gen; slot.tcTargetRev=self.targetRev or 1
    slot.tcKey=key; slot.tcTargetEff=slot.targetEffect; slot.tcTrack=slot.track
    slot.tcGroupOnly=self.groupOnly; slot.tcTargetsEnabled=self.targetsEnabled; slot.tcBlacklist=self.targetBlacklist
    slot.tcTargetId=targetId; slot.tcFollowId=followId; slot.tcSharedId=sharedId
    slot.tcEffRev=targetId and (er[targetId] or 0) or 0
    slot.tcFollowRev=followId and (er[followId] or 0) or 0
    slot.tcSharedRev=sharedId and (sr[sharedId] or 0) or 0
    local aliases=slot.recipientAliases
    if aliases then
        local aRev=0
        for i=1,#aliases do aRev=aRev+(sr[aliases[i]] or 0) end
        slot.tcAliasRev=aRev
    else
        slot.tcAliasRev=0
    end
    slot.tcCount=count; slot.tcMinExpiry=minExpiry
    return count
end
function T:TargetCount(slot,now)
    local gen=self.stateGen or 1
    local key=slot.abilityKey
    if slot.tcGen==gen and slot.tcKey==key and slot.tcTargetEff==slot.targetEffect and slot.tcTrack==slot.track
        and slot.tcGroupOnly==self.groupOnly and slot.tcTargetsEnabled==self.targetsEnabled and slot.tcBlacklist==self.targetBlacklist
        and (not slot.tcMinExpiry or now<slot.tcMinExpiry) then
        local targetRev=self.targetRev or 1
        if slot.tcTargetRev==targetRev then return slot.tcCount end
        local er,sr=self.effectRev,self.sharedRev
        local tId,fId,sId=slot.tcTargetId,slot.tcFollowId,slot.tcSharedId
        if (tId and (er[tId] or 0) or 0)==slot.tcEffRev
            and (fId and (er[fId] or 0) or 0)==slot.tcFollowRev
            and (sId and (sr[sId] or 0) or 0)==slot.tcSharedRev then
            local aliases=slot.recipientAliases
            if not aliases then slot.tcTargetRev=targetRev; return slot.tcCount end
            local aRev=0
            for i=1,#aliases do aRev=aRev+(sr[aliases[i]] or 0) end
            if aRev==slot.tcAliasRev then slot.tcTargetRev=targetRev; return slot.tcCount end
        end
    end
    if slot.toggleGroup=="banner" or not self.targetsEnabled or not slot.targetEffect then return cacheTargetCount(self,slot,gen,key,nil,nil,nil,0,nil) end
    -- A ground instance has a duration, not a number of victims. Preserve
    -- intentional overrides and explicit friendly recipient displays.
    if groundTimer(slot) and not slot.customTimer and not slot.groupBuffCount then return cacheTargetCount(self,slot,gen,key,nil,nil,nil,0,nil) end
    local targetId=areaProbe(slot) and self.targetLearn[key] or slot.targetEffect
    if self.targetBlacklist[key] or self.targetBlacklist[slot.visualKey] or self.targetBlacklist[slot.targetEffect] or (slot.recipientEffect and self.targetBlacklist[slot.recipientEffect]) then return cacheTargetCount(self,slot,gen,key,nil,nil,nil,0,nil) end
    if self.targetBlacklist[targetId] then return cacheTargetCount(self,slot,gen,key,nil,nil,nil,0,nil) end
    local minExpiry=nil
    if slot.recipientAliases then
        -- Union direct morph records and attributed stat-buff records.
        -- No temporary recipient table allocated on the HUD tick.
        local buckets=self.sharedRecords[key]
        -- Freedom's shared Minor Protection is personal, so never count
        -- its timer as a group Minor Resolve recipient.
        local direct=not slot.sharedEffect and self.real[slot.targetEffect] or nil
        local n=0
        local groupOnly=self.groupOnly
        if direct then for _,r in pairs(direct) do
            if r.finish>now and r.isTarget then
                if not minExpiry or r.finish<minExpiry then minExpiry=r.finish end
                if not groupOnly or self:IsGroupRecipient(r) then n=n+1 end
            end
        end end
        if buckets then for i,id in ipairs(slot.recipientAliases) do
            local bucket=buckets[id]
            if bucket then for rkey,r in pairs(bucket) do
                if r.finish>now and r.isTarget then
                    if not minExpiry or r.finish<minExpiry then minExpiry=r.finish end
                    if self:IsGroupRecipient(r) then
                        local previous=direct and direct[rkey]
                        local seen=previous and previous.finish>now and previous.isTarget
                        if not seen then for j=1,i-1 do
                            local earlier=buckets[slot.recipientAliases[j]]
                            local old=earlier and earlier[rkey]
                            if old and old.finish>now and old.isTarget then seen=true; break end
                        end end
                        if not seen then n=n+1 end
                    end
                end
            end end
        end end
        return cacheTargetCount(self,slot,gen,key,not slot.sharedEffect and slot.targetEffect or nil,nil,nil,n,minExpiry)
    end
    local follow=BUILTIN.nextPhase[targetId]
    local sharedId=slot.recipientEffect or slot.sharedEffect
    local bucket
    if sharedId then
        local records=self.sharedRecords[key]
        bucket=records and records[sharedId]
    else bucket=(follow and self.real[follow]) or self.real[targetId] end
    if not bucket and not (slot.recipientEffect and not slot.sharedEffect) then return cacheTargetCount(self,slot,gen,key,targetId,follow,sharedId,0,nil) end
    local n=0
    local groupOnly=self.groupOnly
    if bucket then
        for k,r in pairs(bucket) do
            if r.finish<=now then bucket[k]=nil
            elseif r.isTarget then
                if not minExpiry or r.finish<minExpiry then minExpiry=r.finish end
                if not groupOnly or r.isDebuff or self:IsGroupRecipient(r) then n=n+1 end
            end
        end
    end
    -- A unique primary effect and a shared recipient effect may both
    -- report a member. Deduplicate the recipients of both.
    if slot.recipientEffect and not slot.sharedEffect and slot.targetEffect~=slot.recipientEffect then
        local direct=self.real[slot.targetEffect]
        if direct then for k,r in pairs(direct) do
            if r.finish<=now then direct[k]=nil
            elseif r.isTarget then
                if not minExpiry or r.finish<minExpiry then minExpiry=r.finish end
                if (not groupOnly or r.isDebuff or self:IsGroupRecipient(r)) and not (bucket and bucket[k] and bucket[k].isTarget) then n=n+1 end
            end
        end end
    end
    return cacheTargetCount(self,slot,gen,key,targetId,follow,sharedId,n,minExpiry)
end

function T:ClearEstimate(effectId,fadeNow,fadedGainAt,fadedBegin)
    if not next(self.fallback) then return end
    for key,bucket in pairs(self.fallback) do
        local rec=bucket[effectId]
        if rec~=nil then
            local entries=self.bindings[key]
            if entries then
                for _,rule in ipairs(entries) do
                    if rule.effect==effectId and rule.mode=="auto" then
                        -- A fade from an earlier target/application or within a
                        -- fresh cast's flight window must not erase a newly cast estimate.
                        local keep=fadeNow and rec.castAt and (
                            (fadedGainAt and fadedGainAt<rec.castAt)
                            or (fadedBegin and fadedBegin>0 and rec.gameCast and fadedBegin<rec.gameCast-.05)
                            or fadeNow-rec.castAt<1000
                        )
                        if not keep then
                            bucket[effectId]=nil
                            bumpRev(self.fallbackRev,key)
                        end
                        break
                    end
                end
            end
        end
    end
end

local function targetKey(unitId,unitTag,unitName,effectSlot)
    if unitId and unitId>0 then return unitId end
    if unitTag and unitTag~="" then return "tag:"..unitTag..":"..tostring(unitName or "")..":"..tostring(effectSlot or 0) end
    return "unknown:"..tostring(unitName or "")..":"..tostring(effectSlot or 0)
end

local function recordFields(beginTime,endTime,gameNow,frameNow)
    gameNow=gameNow or GetGameTimeSeconds()
    if type(endTime)~="number" or endTime<=gameNow then return nil end
    local left=(endTime-gameNow)*1000
    local span=(endTime-(beginTime or gameNow))*1000
    -- The server's begin time can sit slightly ahead of the client clock.
    -- Keep the effect's own length for such a small offset, so the countdown
    -- opens on its nominal number; a genuinely longer remainder still wins.
    local duration=span
    if span<=0 or left-span>500 then duration=math.max(left,span) end
    return (frameNow or GetFrameTimeMilliseconds())+left,duration,endTime,type(beginTime)=="number" and beginTime or nil
end

local function record(beginTime,endTime,stackCount,gameNow,frameNow)
    local finish,duration,gameEnd,gameBegin=recordFields(beginTime,endTime,gameNow,frameNow)
    if not finish then return nil end
    return {finish=finish,duration=duration,stacks=stackCount or 0,gameEnd=gameEnd,gameBegin=gameBegin}
end

-- Shared effects are attached only to the most recent matching successful
-- cast. Refreshes from unrelated skills must not extend that skill's timer.
function T:RefreshGroupNames()
    self.targetRev=(self.targetRev or 0)+1
    self.stateGen=(self.stateGen or 1)+1
    self.groupRosterKnown=false
    self.groupAliases=nil; self.playerDisplayName=nil
    if not self.enabled or (not self.groupOnly and not self.groupBuffWanted and (not self.sharedWanted or not next(self.sharedWanted))) then self.groupNames=nil; self.groupKeyByName=nil; self.playerName=nil; return end
    self.groupNames={}; self.groupKeyByName={}
    if not GetUnitName then return end
    self.playerName=unitNameKey(GetUnitName("player"))
    self.playerDisplayName=GetUnitDisplayName and unitNameKey(GetUnitDisplayName("player")) or ""
    if not GetGroupSize or not GetGroupUnitTagByIndex then return end
    self.groupRosterKnown=true
    self.groupAliases={}
    for i=1,GetGroupSize() do
        local tag=GetGroupUnitTagByIndex(i)
        if tag and tag~="" then
            local name=unitNameKey(GetUnitName(tag))
            if name=="" then self.groupRosterKnown=false end
            if name~="" and name~=self.playerName then
                self.groupNames[name]=true
                self.groupKeyByName[name]="name:"..name
                local display=GetUnitDisplayName and unitNameKey(GetUnitDisplayName(tag)) or ""
                if display~="" and display~=self.playerDisplayName then self.groupAliases[display]=name end
            end
        else self.groupRosterKnown=false end
    end
end
function T:IsGroupRecipient(r)
    if self.groupRosterKnown and r.groupName and r.groupName~="" then return self.groupNames and self.groupNames[r.groupName] or false end
    return r.isGroup
end
local function groupBuffIdentity(self,id,unitTag,unitName,cleanName)
    if not BUILTIN.groupBuffEffects[id] or unitTag=="player" then return nil end
    local name=cleanName~=nil and cleanName or unitNameKey(unitName)
    if name~="" and name==self.playerDisplayName then return nil end
    if self.groupAliases and self.groupAliases[name] then name=self.groupAliases[name] end
    local tagged=unitTag and unitTag:match("^group%d+$")~=nil
    if not tagged and not (self.groupNames and self.groupNames[name]) then return nil end
    if self.playerName and self.playerName~="" and name==self.playerName then return nil end
    if tagged and AreUnitsEqual and AreUnitsEqual("player",unitTag) then return nil end
    -- A native recipient name survives a group-tag change, even while the
    -- roster is incomplete. Do not switch a named recipient to a tag key
    -- just because the roster has not caught up with the effect event.
    if self.groupNames and self.groupNames[name] then return (self.groupKeyByName and self.groupKeyByName[name]) or ("name:"..name),name end
    if tagged then
        local rosterName=GetUnitName and unitNameKey(GetUnitName(unitTag)) or ""
        if rosterName~="" and rosterName==self.playerName then return nil end
        if rosterName~="" then return (self.groupKeyByName and self.groupKeyByName[rosterName]) or ("name:"..rosterName),rosterName end
        if name~="" then return "name:"..name,name end
        return "group:"..unitTag,name
    end
    return (self.groupKeyByName and self.groupKeyByName[name]) or ("name:"..name),name
end
local function playerHasBuff(effectId,snapshot)
    local count,info=GetNumBuffs,GetUnitBuffInfo
    if snapshot then count,info=snapshot:Readers("player") end
    if not count or not info then return false end
    local nowSec=GetGameTimeSeconds()
    for i=1,(count("player") or 0) do
        local _,_,buffEnd,_,_,_,_,_,_,_,abId=info("player",i)
        if abId==effectId and (not buffEnd or buffEnd==0 or buffEnd>nowSec) then return true end
    end
    return false
end
-- A group member still carries the named buff (from any source).
local function groupMemberHasBuff(unitTag,effectId,expectedName)
    if not (GetNumBuffs and GetUnitBuffInfo) then return false end
    local tag=unitTag
    if expectedName and expectedName~="" and GetUnitName then
        local current=tag and DoesUnitExist and DoesUnitExist(tag) and unitNameKey(GetUnitName(tag)) or ""
        if current~=expectedName and GetGroupSize and GetGroupUnitTagByIndex then
            tag=nil
            for gi=1,(GetGroupSize() or 0) do
                local candidate=GetGroupUnitTagByIndex(gi)
                if candidate and unitNameKey(GetUnitName(candidate))==expectedName then tag=candidate; break end
            end
        end
    end
    if not tag or not (DoesUnitExist and DoesUnitExist(tag)) or (IsUnitDead and IsUnitDead(tag)) then return false end
    local nowSec=GetGameTimeSeconds()
    for i=1,(GetNumBuffs(tag) or 0) do
        local _,_,buffEnd,_,_,_,_,_,_,_,abId=GetUnitBuffInfo(tag,i)
        if abId==effectId and (not buffEnd or buffEnd==0 or buffEnd>nowSec) then return true end
    end
    return false
end
function T:ObserveShared(change,id,key,beginTime,endTime,unitTag,unitId,debuff,abilityType,unitName,cleanName,effectSlot)
    if not self.sharedWanted or not self.sharedWanted[id] then return end
    if change==EFFECT_RESULT_FADED then
        local removed=false
        local isSelf=unitTag=="player" or (unitTag and unitTag~="" and AreUnitsEqual and AreUnitsEqual("player",unitTag))
            or (self.playerName and self.playerName~="" and (cleanName~=nil and cleanName or unitNameKey(unitName))==self.playerName)
        local now,gameNow
        for _,byEffect in pairs(self.sharedRecords) do
            local bucket=byEffect[id]; local old=bucket and bucket[key]
            if old and not (old.effectSlot and effectSlot and effectSlot>0 and effectSlot~=old.effectSlot)
                and (not endTime or endTime==0 or endTime>=old.gameEnd-.05)
                and (not old.gameBegin or type(beginTime)~="number" or beginTime<=0 or beginTime>=old.gameBegin-.05) then
                if isZeroClockRecastFade(old,beginTime,endTime,unitTag,id,now,gameNow,true) then
                    old=nil
                end
                -- The same override FADED reaches buffed group members; verify them too.
                if old then
                    if (isSelf and not old.isTarget) or (old.isGroup and old.groupTag) then
                        if now==nil then now=GetFrameTimeMilliseconds() end
                        if old.finish>now+500 then
                            -- External Major/Minor buff overrides (Frost Cloak, Combat Prayer,
                            -- potions, etc.) emit a player-sourced FADED while the named buff
                            -- remains active on the player. Defer deletion to the next Tick so
                            -- same-frame remove+add pairs settle before checking player buffs.
                            old.fadeVerifyAt=now+80
                            self.sharedFadeVerify=self.sharedFadeVerify or {}
                            self.sharedFadeVerify[id]=true
                            old=nil
                        end
                    end
                    if old then bucket[key]=nil; removed=true end
                end
            end
        end
        if removed then self.targetRev=(self.targetRev or 0)+1; bumpRev(self.sharedRev,id) end
        return
    elseif change~=EFFECT_RESULT_GAINED and change~=EFFECT_RESULT_UPDATED then
        return
    end
    local cast=self.sharedCast[id]
    local now=GetFrameTimeMilliseconds()
    if not cast or now>cast.untilTime then return end
    local finish,duration,gameEnd,gameBegin=recordFields(beginTime,endTime)
    if not finish then return end
    local byEffect=self.sharedRecords[cast.key] or {}; self.sharedRecords[cast.key]=byEffect
    local bucket=byEffect[id] or {}; byEffect[id]=bucket
    local name=cleanName~=nil and cleanName or unitNameKey(unitName)
    local ally=cast.recipient and ((unitTag and unitTag:match("^group%d+$")~=nil) or (self.groupNames and self.groupNames[name]))
    if self.playerName and self.playerName~="" and name==self.playerName then ally=false end
    if ally and AreUnitsEqual and AreUnitsEqual("player",unitTag) then ally=false end
    local groupIdentity,groupName=groupBuffIdentity(self,id,unitTag,unitName,name)
    if cast.recipient and BUILTIN.groupBuffEffects[id] then ally=groupIdentity~=nil; name=groupName or name end
    if ABILITY_TYPE_AREAEFFECT and abilityType==ABILITY_TYPE_AREAEFFECT and not groupIdentity then ally=false end
    -- Keep timer observations for self or hostile targets, but only count
    -- group members for recipient rules. Never count the caster as an ally.
    if cast.recipient and unitTag~="player" and not ally then return end
    -- A delayed update of an older application keeps the newer timer.
    local old=bucket[key]
    if old and olderApplication(old.gameBegin,old.gameEnd,gameBegin,gameEnd) then return end
    local isTarget=((unitId and unitId>0) or groupIdentity~=nil) and unitTag~="player" and (ally or (not cast.recipient and debuff)) or false
    local groupTag=ally and type(unitTag)=="string" and unitTag:match("^group%d+$") and unitTag or nil
    local slotId=effectSlot and effectSlot>0 and effectSlot or nil
    if old then
        old.finish=finish; old.duration=duration; old.gameEnd=gameEnd; old.gameBegin=gameBegin
        old.stacks=0; old.isGroup=ally; old.isDebuff=debuff; old.groupName=name; old.isTarget=isTarget
        old.groupTag=groupTag; old.fadeVerifyAt=nil; old.effectSlot=slotId; old.gainAt=now
    else
        bucket[key]={finish=finish,duration=duration,gameEnd=gameEnd,gameBegin=gameBegin,stacks=0,
            isGroup=ally,isDebuff=debuff,groupName=name,isTarget=isTarget,groupTag=groupTag,
            effectSlot=slotId,gainAt=now}
    end
    self.targetRev=(self.targetRev or 0)+1
    bumpRev(self.sharedRev,id)
end

function T:OnDeviceEffect(parent,id,change,effectSlot,beginTime,endTime,unitId)
    self.deviceState=self.deviceState or {}
    local state=self.deviceState[parent]
    local isParent=id==parent and BUILTIN.devices[parent][1]~=parent
    if not state then state={}; self.deviceState[parent]=state end
    if isParent then
        if change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED then
            local r=record(beginTime,endTime,0)
            local old=state.parent
            if r and not (old and olderApplication(old.gameBegin,old.gameEnd,beginTime,endTime)) then
                if old and r.gameBegin and old.gameBegin and r.gameBegin>old.gameBegin+.3 then
                    for k,child in pairs(state) do
                        if k~="parent" and child.gameBegin and child.gameBegin<r.gameBegin-.3 then state[k]=nil end
                    end
                end
                state.parent=r
            end
        elseif change==EFFECT_RESULT_FADED then
            local old=state.parent
            if old and endTime and endTime>0 and endTime<old.gameEnd-.05 then return end
            if old and (not endTime or endTime==0) and old.gameBegin and GetGameTimeSeconds()-old.gameBegin<.3 then return end
            if old then
                for k,child in pairs(state) do
                    if k~="parent" and child.gameBegin and old.gameBegin and child.gameBegin<=old.gameBegin+.3 then state[k]=nil end
                end
            end
            state.parent=nil
        end
        return
    end
    -- Mines have unique child IDs. Frozen Gate/Device/Retreat portals share
    -- both abilityId and effectSlot (e.g. slot 75) across separate ground
    -- entities, so unitId distinguishes each active portal instance.
    local key=id==parent and ((unitId and unitId>0) and ("u:"..unitId..":"..tostring(effectSlot or 0)) or tostring(effectSlot or 0)) or id
    local prior=state[key]
    if change==EFFECT_RESULT_FADED then
        if prior and (not endTime or endTime==0) and prior.gameBegin and GetGameTimeSeconds()-prior.gameBegin<.3 then return end
        if prior and (not endTime or endTime==0 or endTime>=prior.gameEnd-.05) then state[key]=nil end
    elseif (change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED) and (id~=parent or BUILTIN.devices[parent][1]==parent) then
        local r=record(beginTime,endTime,0)
        if r and not (prior and olderApplication(prior.gameBegin,prior.gameEnd,beginTime,endTime)) then state[key]=r end
    end
end

function T:DeviceState(slot,now)
    local state=self.deviceState and self.deviceState[slot.deviceParent]
    if not state then return nil end
    local count,best=0,nil
    local soonest=self:Soonest(slot)
    for key,r in pairs(state) do
        if r.finish<=now then state[key]=nil
        elseif key~="parent" then count=count+1; if not best or (soonest and r.finish<best.finish) or (not soonest and r.finish>best.finish) then best=r end end
    end
    best=best or state.parent
    return count,best and best.finish-now or 0,best and best.duration or 0
end

function T:OnEffect(_,change,effectSlot,_,unitTag,beginTime,endTime,stackCount,_,buffType,effectType,abilityType,_,unitName,unitId,effectId,sourceType)
    if not self.enabled or not self.watched[effectId] then return end
    local authoritative=BUILTIN.authoritativeStacks[effectId] and self.stackWanted[effectId]
    if authoritative and unitTag~="player" then return end
    if sourceType and COMBAT_UNIT_TYPE_PLAYER and sourceType~=COMBAT_UNIT_TYPE_PLAYER and not (authoritative and unitTag=="player" and unknownSource(sourceType)) then return end
    -- Our own copy of this effect arrived: a cast expecting it needs no
    -- recovery scan for it.
    if change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED then
        local seen=self.effectAt or {}; self.effectAt=seen
        seen[effectId]=GetFrameTimeMilliseconds()
        local pending=self.recoveryPending
        if pending then pending[effectId]=nil end
    end
    -- Permanent stack effects have no timed record to compare against on
    -- fade. Remember the observed application start independently, so a
    -- delayed old fade cannot erase a newly gained Blood Hunger/Crux/etc.
    if authoritative and type(beginTime)=="number" and beginTime>0 then
        local known=self.stackGame[effectId]
        if known and beginTime<known-.05 then return end
        if (change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED) and (not known or beginTime>known) then
            self.stackGame[effectId]=beginTime
        end
    end
    if self.primeWanted and self.primeWanted[effectId] and unitTag=="player" then self:ObservePrime(change,endTime) end
    if self.reticleWanted and self.reticleWanted[effectId] and unitTag~="reticleover" and unitTag~="player" and (not unitTag or unitTag=="") then
        -- Some enemy events omit a unit tag. Recover the selected reticle
        -- once, without scanning other enemies or adding an update loop.
        self.reticleStackRecovery=self.reticleStackRecovery or GetFrameTimeMilliseconds()+100
    end
    local chargeParent=self.chargeWanted and self.chargeWanted[effectId]
    if chargeParent then
        local now=GetFrameTimeMilliseconds()
        local state=self.chargeState[chargeParent]
        if BUILTIN.chargeTrigger[effectId] then
            if change==EFFECT_RESULT_GAINED and state and state.count>0 and (not state.hit or now-state.hit>500) then
                state.count=state.count-1; state.hit=now
            end
            return
        elseif chargeParent==46331 then
            if unitTag~="player" then return end
            if change==EFFECT_RESULT_FADED then
                -- Recasting while still buffed emits a replacement FADED for the
                -- outgoing instance (often with beginTime == 0); do not wipe a
                -- fresh cast/gain received within the last 300 ms.
                local recastFade=(not beginTime or beginTime==0) and state and
                    ((state.gainAt and now-state.gainAt<300) or (state.castAt and now-state.castAt<300))
                if not recastFade and (not state or not state.gameBegin or not beginTime or beginTime==0 or beginTime>=state.gameBegin-.05) then
                    if not state then state={}; self.chargeState[chargeParent]=state end
                    state.count=0; state.finish=now; state.gameBegin=state.gameBegin or beginTime
                    state.gainAt=nil; state.castAt=nil; state.hit=nil; state.duration=nil
                end
            elseif change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED then
                local count=tonumber(stackCount) or 0
                local gameNow=GetGameTimeSeconds()
                local left=type(endTime)=="number" and (endTime-gameNow)*1000 or 0
                local span=type(beginTime)=="number" and type(endTime)=="number" and (endTime-beginTime)*1000 or 0
                local fresh=not state or change==EFFECT_RESULT_GAINED and
                    (not state.gameBegin or beginTime and beginTime>state.gameBegin+.05)
                if state and state.gameBegin and beginTime and beginTime>0 and beginTime<state.gameBegin-.05 then return end
                if left>0 then
                    if fresh then
                        if not state then state={}; self.chargeState[chargeParent]=state end
                        state.count=count>0 and count or BUILTIN.chargeSkills[46331]
                        state.finish=now+left; state.duration=span>0 and span or 6000
                        state.gameBegin=beginTime; state.gainAt=change==EFFECT_RESULT_GAINED and now or nil
                        state.castAt=nil; state.hit=nil
                    else
                        if count>0 and count<state.count then state.hit=now; state.count=count end
                        state.finish=now+left; state.duration=span>0 and span or state.duration
                        state.gameBegin=beginTime
                    end
                end
            end
        elseif BUILTIN.trapEffects[chargeParent] then
            if effectId==BUILTIN.trapEffects[chargeParent] and change==EFFECT_RESULT_GAINED then
                if not state then state={}; self.chargeState[chargeParent]=state end
                state.count=0; state.untilTime=nil; state.finish=nil
            elseif effectId==chargeParent and change==EFFECT_RESULT_GAINED then
                if not state then state={}; self.chargeState[chargeParent]=state end
                state.count=1; state.untilTime=nil; state.finish=nil
            elseif effectId==chargeParent and change==EFFECT_RESULT_FADED then
                if not state then state={}; self.chargeState[chargeParent]=state end
                state.count=0; state.untilTime=nil; state.finish=nil
            end
        elseif change==EFFECT_RESULT_FADED then
            if not state then state={}; self.chargeState[chargeParent]=state end
            state.count=0; state.finish=nil; state.untilTime=nil
        elseif change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED then
            local count=tonumber(stackCount) or 0
            local gameNow=GetGameTimeSeconds()
            local finish=type(endTime)=="number" and endTime>gameNow and now+(endTime-gameNow)*1000 or nil
            if count>0 then
                if not state then state={}; self.chargeState[chargeParent]=state end
                state.count=count; state.finish=finish; state.untilTime=nil
            elseif change==EFFECT_RESULT_GAINED and not state then self.chargeState[chargeParent]={count=BUILTIN.chargeSkills[chargeParent] or 0} end
        end
    end
    local deviceParent=self.deviceWanted and self.deviceWanted[effectId]
    if deviceParent then self:OnDeviceEffect(deviceParent,effectId,change,effectSlot,beginTime,endTime,unitId); return end
    local gained=change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED
    local group=self.toggleWanted[effectId]
    if group and unitTag=="player" then
        -- Toggles have no end time. An event of an earlier activation (older
        -- start) arrives late and must neither switch the current one off
        -- nor bring a switched-off one back.
        local known=self.toggleGame[effectId]
        local started=type(beginTime)=="number" and beginTime>0 and beginTime or nil
        if known and started and started<known-.05 then return end
        if started and (not known or started>known) then self.toggleGame[effectId]=started end
        if change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED or change==EFFECT_RESULT_FADED then
            self.toggleBuffs[effectId]=change~=EFFECT_RESULT_FADED or nil
            self.toggleRetry[group]=nil
            self.toggleObserved[group]=true; self:RefreshToggleGroup(group)
        end
    end
    if self.procWanted[effectId] and unitTag=="player" then
        local known=self.procGame[effectId]
        local older=known and type(endTime)=="number" and endTime>0 and endTime<known.finish-.05 and
            (type(beginTime)~="number" or not known.begin or beginTime<=known.begin+.05)
        if change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED then
            if not older then
                local left=type(endTime)=="number" and endTime-GetGameTimeSeconds() or 0
                self.procState[effectId]=left>0 and GetFrameTimeMilliseconds()+left*1000 or
                    ((not endTime or endTime==0) and math.huge or nil)
                if type(endTime)=="number" and endTime>0 then
                    local pg=known or {}
                    pg.finish=endTime; pg.begin=type(beginTime)=="number" and beginTime or nil
                    self.procGame[effectId]=pg
                else
                    self.procGame[effectId]=nil
                end
            end
        elseif change==EFFECT_RESULT_FADED and not older then self.procState[effectId]=nil; self.procGame[effectId]=nil end
    end
    local cleanName=unitNameKey(unitName)
    local groupIdentity,groupName=groupBuffIdentity(self,effectId,unitTag,unitName,cleanName)
    -- A confirmed group member is not a ground-area object. Use a stable
    -- key even when the engine reports a missing/zero runtime unit ID.
    local key=authoritative and "player" or groupIdentity or targetKey(unitId,unitTag,unitName,effectSlot)
    if self.readyWanted and self.readyWanted[effectId] then
        self.readyPermanent=self.readyPermanent or {}
        local bucket=self.readyPermanent[effectId] or {}; self.readyPermanent[effectId]=bucket
        if gained and (not endTime or endTime==0) then bucket[key]=true
        else bucket[key]=nil end
    end
    if self.sharedWanted and self.sharedWanted[effectId] then
        local debuff=BUFF_EFFECT_TYPE_DEBUFF and (effectType==BUFF_EFFECT_TYPE_DEBUFF or buffType==BUFF_EFFECT_TYPE_DEBUFF)
        self:ObserveShared(change,effectId,key,beginTime,endTime,unitTag,unitId,debuff,abilityType,unitName,cleanName,effectSlot)
    end
    local bucket=self.real[effectId] or {}; self.real[effectId]=bucket
    local prior=bucket[key]
    -- Ignore delayed or cross-slot replacement fades for a refreshed effect
    -- before touching its stacks or timer record.
    if change==EFFECT_RESULT_FADED and prior then
        -- Stampede's sundered ground (38791) is reported by ESO as a debuff on
        -- the struck unit; target death or recast must not erase the remaining
        -- ground AoE countdown before its observed expiration.
        if effectId==38791 and prior.finish and prior.finish>GetFrameTimeMilliseconds() then return end
        if prior.effectSlot and effectSlot and effectSlot>0 and effectSlot~=prior.effectSlot then return end
        if (endTime and endTime~=0 and endTime<prior.gameEnd-.05)
            or (prior.gameBegin and type(beginTime)=="number" and beginTime>0 and beginTime<prior.gameBegin-.05) then return end
        if isZeroClockRecastFade(prior,beginTime,endTime,unitTag,effectId,nil,nil,true) then return end
    end
    -- Traveling Knife debuffs (217358/217353) are unique per target: if another
    -- player overwrites our copy early, keep our remaining countdown while the
    -- debuff is still active on that live target.
    if change==EFFECT_RESULT_FADED and KNIFE_EFFECTS[effectId] and prior and prior.finish
        and prior.finish>GetFrameTimeMilliseconds()+300 and knifeOverwritten(unitTag,effectId,GetGameTimeSeconds()) then return end
    -- A delayed gain/update of an older application must not shorten the
    -- current timer or lower its stacks.
    if gained and prior and olderApplication(prior.gameBegin,prior.gameEnd,beginTime,endTime) then return end
    -- A watched debuff update can arrive without a unit tag. When the
    -- selected reticle already has that effect, invalidate its snapshot;
    -- never assign the tagless event's end time to the selected enemy.
    if self.followTarget and (gained or change==EFFECT_RESULT_FADED) and sourceType==COMBAT_UNIT_TYPE_PLAYER and (not unitTag or unitTag=="") and self.retHostile and self.retMine and self.retMine.byId[effectId] then
        local slots=self.followExact and self.followExact[effectId]
        if slots then for _,slot in ipairs(slots) do
            if self.targetLearn[slot.abilityKey]==effectId and self:CanFollowTarget(slot,false) then self.retDirty=true; break end
        end end
    end
    if self.stackWanted[effectId] then
        local count=tonumber(stackCount) or 0
        local stackMutated=false
        if authoritative and (gained or change==EFFECT_RESULT_FADED) then
            self.stackSeen[effectId]=true
            self.permanentStacks[effectId]=gained and count or 0
            self.snapshotStacks[effectId]=nil
            if not self.stackEventAt then self.stackEventAt={} end
            self.stackEventAt[effectId]=GetFrameTimeMilliseconds()
            stackMutated=true
        end
        if gained and count>0 then
            self.stackSeen[effectId]=true; self.stackZeroUntil[effectId]=nil
            if self.stackSpent then self.stackSpent[effectId]=nil end
            if unitTag=="player" then
                self.permanentStacks[effectId]=(not endTime or endTime<=GetGameTimeSeconds()) and count or nil
                self.snapshotStacks[effectId]=nil
            end
            stackMutated=true
        elseif change==EFFECT_RESULT_FADED or (change==EFFECT_RESULT_UPDATED and self.stackSeen[effectId] and count==0) then
            -- A real reset wins over a stale native count briefly, not for
            -- the rest of the session. Unrelated zero-stack gain events
            -- must never shut down native stack tracking permanently.
            self.stackZeroUntil[effectId]=GetFrameTimeMilliseconds()+350
            -- Remember the spent application: a later player buff snapshot can
            -- still list its old count. Only a new positive event clears this.
            if unitTag=="player" and type(beginTime)=="number" and beginTime>0 then
                self.stackSpent=self.stackSpent or {}; self.stackSpent[effectId]=beginTime
            end
            if unitTag=="player" then self.permanentStacks[effectId]=authoritative and 0 or nil; self.snapshotStacks[effectId]=nil end
            if authoritative then
                for k in pairs(bucket) do bucket[k]=nil end
                self.scan[effectId]=nil
                self.targetRev=(self.targetRev or 0)+1
            end
            if self.scan[effectId] then
                if self.scan[effectId][unitTag]~=nil then self.targetRev=(self.targetRev or 0)+1 end
                self.scan[effectId][unitTag]=nil
            end
            stackMutated=true
        end
        if stackMutated then bumpRev(self.effectRev,effectId) end
    end
    if gained then
        local phase=BUILTIN.phaseInfo[effectId]
        local fixed=BUILTIN.fixedObservedDuration[effectId]
        local recBegin,recEnd,recStacks=beginTime,endTime,phase and phase.count or stackCount
        if fixed and abilityType==ABILITY_TYPE_AREAEFFECT then
            local clock=GetGameTimeSeconds()
            local started=type(beginTime)=="number" and beginTime>0 and beginTime or clock
            recBegin,recEnd,recStacks=started,started+fixed,stackCount
        elseif phase then
            local clock=GetGameTimeSeconds()
            local started=type(beginTime)=="number" and beginTime>0 and beginTime or clock
            recBegin,recEnd,recStacks=started,started+phase.duration,phase.count
            -- A delayed first-phase update must not undo the second proc.
            local second=BUILTIN.nextPhase[effectId]
            local later=second and self.real[second] and self.real[second][key]
            if later and later.gameBegin and started<=later.gameBegin then return end
            local first=BUILTIN.previousPhase[effectId]
            local newer=first and self.real[first] and self.real[first][key]
            if newer and newer.gameBegin and started<newer.gameBegin then return end
        end
        local finish,duration,gameEnd,gameBegin=recordFields(recBegin,recEnd)
        if finish then
            -- Only trustworthy, unique runtime unit IDs contribute to counts.
            -- Selected AoE heals count other recipients (not the caster).
            -- All other buffs, reticle snapshots and estimates are excluded.
            local debuff=BUFF_EFFECT_TYPE_DEBUFF and (effectType==BUFF_EFFECT_TYPE_DEBUFF or buffType==BUFF_EFFECT_TYPE_DEBUFF)
            local ally=ALLY_COUNT_EFFECTS[effectId]
            -- For any other slotted effect, count a real, identified friendly
            -- player rather than requiring a hard-coded heal ID. Unknown
            -- unit tags are accepted only for the audited recipient IDs.
            if not ally and self.targetWanted and self.targetWanted[effectId] and unitTag and unitTag~="" and unitTag~="player" and not debuff then
                local friendlyPlayer=unitTag:match("^group%d+$")~=nil or
                    (IsUnitPlayer and DoesUnitExist and DoesUnitExist(unitTag) and IsUnitPlayer(unitTag) and (not IsUnitAttackable or not IsUnitAttackable(unitTag)))
                ally=friendlyPlayer and not isSelfTargetEffect(effectId)
            end
            if groupIdentity and not debuff then ally=true end
            -- Stampede's sundered ground (38791) is cast directly onto the
            -- reticle target and flagged as a debuff rather than AREAEFFECT;
            -- own player-sourced 38791 is always the placed ground AoE.
            local areaGround=((ABILITY_TYPE_AREAEFFECT and abilityType==ABILITY_TYPE_AREAEFFECT and unitTag~="player" and unitTag~="reticleover")
                or effectId==38791)
                and not groupIdentity or false
            if ABILITY_TYPE_AREAEFFECT and abilityType==ABILITY_TYPE_AREAEFFECT and not groupIdentity then ally=false end
            if ally and not groupIdentity and unitTag and unitTag~="" and IsUnitPlayer and DoesUnitExist and DoesUnitExist(unitTag) and not IsUnitPlayer(unitTag) then ally=false end
            if ally and unitTag and unitTag~="" and AreUnitsEqual and AreUnitsEqual("player",unitTag) then ally=false end
            if ally and selfName(unitName,cleanName) then ally=false end
            local isTarget=not areaGround and ((unitId and unitId>0) or groupIdentity~=nil) and unitTag~="player" and
                (ally or debuff or (not BUFF_EFFECT_TYPE_DEBUFF and unitTag=="reticleover")) or false
            if BUILTIN.singleTarget[effectId] and isTarget then
                -- A transfer replaces the earlier target; a delayed fade of
                -- that earlier target must not erase the new one. A delayed
                -- update of the earlier application must not take it back.
                if gameBegin then
                    for old,o in pairs(bucket) do
                        if old~=key and o.gameBegin and o.gameBegin>gameBegin+.05 then return end
                    end
                end
                for old in pairs(bucket) do if old~=key then bucket[old]=nil end end
                self.scan[effectId]=nil
            end
            local other=BUILTIN.nextPhase[effectId] or BUILTIN.previousPhase[effectId]
            if other then self.real[other]=nil; self.scan[other]=nil; self.reticle[other]=nil; bumpRev(self.effectRev,other) end
            -- Update existing bucket[key] in-place when exclusively owned by this
            -- unit (never mutate a table aliased by self.reticle for a different tag).
            local r=(prior and (self.reticle[effectId]~=prior or unitTag=="reticleover")) and prior or {}
            r.finish=finish; r.duration=duration; r.stacks=recStacks or 0; r.gameEnd=gameEnd; r.gameBegin=gameBegin
            r.effectSlot=effectSlot and effectSlot>0 and effectSlot or nil
            r.gainAt=GetFrameTimeMilliseconds()
            r.isTarget=isTarget
            r.isArea=areaGround
            r.isDebuff=not areaGround and unitTag~="player" and (debuff or (not BUFF_EFFECT_TYPE_DEBUFF and unitTag=="reticleover"))
            r.isGroup=(unitTag and unitTag:match("^group%d+$")~=nil) or (self.groupNames and self.groupNames[cleanName])
            r.groupName=groupName or cleanName
            bucket[key]=r
            self.targetRev=(self.targetRev or 0)+1
            bumpRev(self.effectRev,effectId)
            -- An exact own debuff gain on the hostile reticle—or landing on a
            -- target while looking into empty space with keepLastTarget enabled—
            -- proves ownership and updates lastTarget immediately (so looking
            -- away within 100 ms or before a projectile lands still shows the
            -- last target's timer and stacks, matching Fancy Action Bar).
            if self.followTarget and debuff and not areaGround and sourceType==COMBAT_UNIT_TYPE_PLAYER then
                local hostile=isHostileReticle()
                local onReticleHostile=unitTag=="reticleover" and hostile
                local offReticleKeep=self.keepLastTarget~=false and not self.retHostile and unitTag~="player" and not hostile
                if onReticleHostile or offReticleKeep then
                    local slots=self.followExact and self.followExact[effectId]
                    if slots then
                        for _,slot in ipairs(slots) do
                            local skey=slot.abilityKey
                            if skey and self:CanFollowTarget(slot,false) then
                                if self.targetLearn[skey]~=effectId then
                                    self.targetLearn[skey]=effectId
                                    self.stateGen=(self.stateGen or 1)+1
                                end
                                local last=self.lastTarget[skey] or {}; self.lastTarget[skey]=last
                                last.finish,last.duration,last.stacks=finish,duration,recStacks or 0
                                if unitId and unitId>0 then last.unitId=unitId end
                                self.retVersion=(self.retVersion or 0)+1
                            end
                        end
                    end
                end
            end
            if unitTag=="reticleover" and self.reticleWanted and self.reticleWanted[effectId] then self.reticle[effectId]=r end
            self.effectSeen[effectId]=true
            local prev=BUILTIN.previousPhase[effectId]
            if prev then self.effectSeen[prev]=true; bumpRev(self.effectRev,prev) end
            self.phaseSeen[effectId]=true
            -- Real observations supersede any estimates for this effect.
            self:ClearEstimate(effectId)
        end
    elseif change==EFFECT_RESULT_FADED then
        local mutated=false
        if prior then bucket[key]=nil; mutated=true end
        local wasSeen=self.effectSeen[effectId]
        self.effectSeen[effectId]=true
        local rr=self.reticle[effectId]
        if unitTag=="reticleover" and rr then
            local keep=(rr.effectSlot and effectSlot and effectSlot>0 and effectSlot~=rr.effectSlot)
                or isZeroClockRecastFade(rr,beginTime,endTime,"reticleover",effectId,nil,nil,true)
            if not keep and (not endTime or endTime==0 or endTime>=rr.gameEnd-.05) then self.reticle[effectId]=nil; mutated=true end
        end
        -- A reticle snapshot can otherwise outlive an observed early fade.
        if self.scan[effectId] then
            local snapshot=self.scan[effectId][unitTag]
            if snapshot then
                local keep=(snapshot.effectSlot and effectSlot and effectSlot>0 and effectSlot~=snapshot.effectSlot)
                    or isZeroClockRecastFade(snapshot,beginTime,endTime,unitTag,effectId,nil,nil,true)
                if not keep and (not endTime or endTime==0 or endTime>=snapshot.gameEnd-.05) then self.scan[effectId][unitTag]=nil; mutated=true end
            end
        end
        if mutated and self.followTarget and not self.retHostile and unitId and unitId>0 and self.followExact and self.followExact[effectId] then
            for _,slot in ipairs(self.followExact[effectId]) do
                local last=slot.abilityKey and self.lastTarget[slot.abilityKey]
                if last and last.unitId==unitId and last.finish and last.finish>0 then
                    last.finish=0; last.duration=0; last.stacks=0
                    self.retVersion=(self.retVersion or 0)+1
                end
            end
        end
        if mutated then self.targetRev=(self.targetRev or 0)+1 end
        if mutated or not wasSeen then bumpRev(self.effectRev,effectId) end
        -- If no matching observed gain, still stop an estimate for a known fade,
        -- unless the fade belongs to an older application or arrives during a fresh cast.
        self:ClearEstimate(effectId,GetFrameTimeMilliseconds(),prior and prior.gainAt or nil,type(beginTime)=="number" and beginTime or nil)
    end
end

-- Nothing Wasted: prefer actual effect counts. Some clients expose a
-- small integer on the combat gain instead of an effect stack update.
local function nwStackCount(value)
    local n=integer(value)
    return n and n<=10 and n or nil
end
function T:ClearNothingWasted()
    self.nwFinish,self.nwCount,self.nwFadeAt,self.nwObserved,self.nwRecoverAt=nil,nil,nil,nil,nil
    self.nwCountSource,self.nwCountAt,self.nwGameEnd,self.nwGainAt,self.nwGameBegin=nil,nil,nil,nil,nil
end
function T:ObserveNothingWasted(beginTime,endTime,count,snapshot)
    local now,gameNow=GetFrameTimeMilliseconds(),GetGameTimeSeconds()
    local actual=nwStackCount(count)
    local changed=actual and self.nwCount and actual~=self.nwCount
    if actual then
        self.nwCount,self.nwCountSource,self.nwCountAt=actual,snapshot and "snapshot" or "effect",now
    elseif snapshot then return end
    -- Zero on a hidden-effect gain/update is often absent stack metadata,
    -- not a fade. Only actual fade or expiry should remove a live count.
    self.nwFadeAt=nil
    local left=type(endTime)=="number" and (endTime-gameNow)*1000 or 0
    if not snapshot then self.nwGainAt=now end
    if left>0 and left<=NW_DURATION+500 then
        self.nwFinish=now+left; self.nwObserved=true; self.nwGameEnd=endTime
        self.nwGameBegin=type(beginTime)=="number" and beginTime or nil
    elseif not snapshot then
        self.nwFinish=now+NW_DURATION; self.nwObserved=true
    elseif not self.nwObserved and type(beginTime)=="number" and beginTime>0 then
        local age=(gameNow-beginTime)*1000
        if age>=0 and age<NW_DURATION then self.nwFinish=now+NW_DURATION-age; self.nwObserved=true end
    end
    if snapshot and actual and (not self.nwFinish or (changed and left<=0)) then self.nwFinish=now+NW_DURATION; self.nwObserved=true end
end
function T:OnNWCombat(_,result,isError,_,_,_,sourceName,sourceType,targetName,targetType,hitValue,_,_,_,_,_,ability)
    if not self.nwListening or isError or ability~=NW_ID then return end
    local selfTarget=targetType==COMBAT_UNIT_TYPE_PLAYER or selfName(targetName)
    local ownSource=sourceType==COMBAT_UNIT_TYPE_PLAYER or selfName(sourceName)
    if not ownSource and not (unknownSource(sourceType) and selfTarget) then return end
    if not selfTarget and not (ownSource and unknownSource(targetType)) then return end
    local now=GetFrameTimeMilliseconds()
    if result==ACTION_RESULT_EFFECT_FADED then
        -- A fade right after a new gain belongs to the replaced application.
        if not (self.nwGainAt and now-self.nwGainAt<400) then self.nwFadeAt=now+200 end
    elseif result~=nil then
        -- Any successful combat result counts for
        -- this exact hidden passive ID, including its refresh/decay events.
        self.nwFadeAt=nil; self.nwFinish=now+NW_DURATION; self.nwObserved=true; self.nwGainAt=now
        local candidate=nwStackCount(hitValue)
        if candidate and selfTarget and
            (result==ACTION_RESULT_EFFECT_GAINED or result==ACTION_RESULT_EFFECT_GAINED_DURATION) and
            (not self.nwCountAt or self.nwCountSource=="combat" or now-self.nwCountAt>200) then
            self.nwCount,self.nwCountSource,self.nwCountAt=candidate,"combat",now
        end
        -- If the hidden buff's stack update is missing, recover once after
        -- the matched event. No periodic player buff polling.
        self.nwRecoverAt=now+150
    end
end
function T:OnNWEffect(_,change,_,_,unitTag,beginTime,endTime,count,_,_,_,_,_,unitName,_,ability,sourceType)
    if not self.nwListening or ability~=NW_ID then return end
    local namedSelf=(unitTag==nil or unitTag=="") and (selfName(unitName) or ((not unitName or unitName=="") and sourceType==COMBAT_UNIT_TYPE_PLAYER))
    if unitTag~="player" and not namedSelf then return end
    if change==EFFECT_RESULT_FADED then
        -- Ignore the delayed fade of an older application (earlier end).
        if type(endTime)=="number" and endTime>0 and self.nwGameEnd and endTime<self.nwGameEnd-.05 then return end
        self.nwFadeAt=GetFrameTimeMilliseconds()+200
    elseif change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED then
        -- A delayed update of the previous application must not roll the
        -- live count and time back (e.g. 4 stacks / 11 s to 3 / 6 s).
        if olderApplication(self.nwGameBegin,self.nwGameEnd,beginTime,endTime) then return end
        if nwStackCount(count) then self.nwRecoverAt=nil end
        -- Only a changed count / new gain restarts an inferred clock.
        -- Duplicate same-count effect updates must not extend it forever,
        -- but a real, later end time from the game is always taken.
        local gameNow=GetGameTimeSeconds()
        local newEnd=type(endTime)=="number" and endTime>gameNow and (not self.nwGameEnd or endTime>self.nwGameEnd+.05)
        if change==EFFECT_RESULT_GAINED or newEnd or (nwStackCount(count) and (count~=self.nwCount or self.nwCountSource=="combat")) or self.nwFadeAt or not self.nwFinish then
            self:ObserveNothingWasted(beginTime,endTime,count,false)
        end
    end
end
-- Subscription changes in a single Sync/SetEnabled transaction can request
-- recovery independently. Finish all registrations first and read each unit
-- once, synchronously. Standalone callers retain immediate recovery.
local function recoverUnits(self,plan,player,reticle,snapshot)
    if plan then
        if player then plan.player=true end
        if reticle then plan.reticle=true end
    else
        if player then self:ScanUnit("player",snapshot) end
        if reticle then self:ScanUnit("reticleover",snapshot) end
    end
end
function T:ReconcileNothingWasted(plan)
    local wanted=self.enabled and self.nwWanted and EVENT_COMBAT_EVENT and EVENT_EFFECT_CHANGED and
        REGISTER_FILTER_ABILITY_ID and COMBAT_UNIT_TYPE_PLAYER
    if wanted and not self.nwListening then
        self.nwListening=true
        EVENT_MANAGER:RegisterForEvent(NW_COMBAT,EVENT_COMBAT_EVENT,self.nwCombatCallback)
        EVENT_MANAGER:AddFilterForEvent(NW_COMBAT,EVENT_COMBAT_EVENT,REGISTER_FILTER_ABILITY_ID,NW_ID)
        if REGISTER_FILTER_IS_ERROR then EVENT_MANAGER:AddFilterForEvent(NW_COMBAT,EVENT_COMBAT_EVENT,REGISTER_FILTER_IS_ERROR,false) end
        -- Hidden buff combat events may have source NONE. Exact ability ID
        -- remains engine-filtered; verify the local source/recipient in Lua.
        EVENT_MANAGER:RegisterForEvent(NW_EFFECT,EVENT_EFFECT_CHANGED,self.nwEffectCallback)
        EVENT_MANAGER:AddFilterForEvent(NW_EFFECT,EVENT_EFFECT_CHANGED,REGISTER_FILTER_ABILITY_ID,NW_ID)
        -- Exact ID filter stays in the engine. Hidden player effects may
        -- lack a unit tag; verify their player name and source in Lua.
        recoverUnits(self,plan,true,false)
    elseif not wanted and self.nwListening then
        EVENT_MANAGER:UnregisterForEvent(NW_COMBAT,EVENT_COMBAT_EVENT)
        EVENT_MANAGER:UnregisterForEvent(NW_EFFECT,EVENT_EFFECT_CHANGED)
        self.nwListening=nil; self:ClearNothingWasted()
    end
end
function T:GetNothingWasted(slot,now)
    if not self.nwListening or not slot.nwSlot then return 0,nil end
    if self.nwFadeAt and now>=self.nwFadeAt then self:ClearNothingWasted() end
    local left=self.nwFinish and math.max(0,self.nwFinish-now) or 0
    -- Do not show an old count indefinitely if the game never supplied the
    -- next decay event. Allow a short grace for asynchronous event delivery.
    if self.nwFinish and now>self.nwFinish+250 then self:ClearNothingWasted() end
    return left,self.nwCount
end

function T:ObserveLandslide(change,beginTime,endTime,count)
    if change==EFFECT_RESULT_FADED then
        local old=self.landslide
        if not old or not endTime or endTime==0 or not old.gameEnd or endTime>=old.gameEnd-.05 then self.landslide=nil end
    elseif change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED then
        local old=self.landslide
        if old and olderApplication(old.gameBegin,old.gameEnd,beginTime,endTime) then return end
        count=tonumber(count) or 0
        if count<=0 then self.landslide=nil; return end
        local r=record(beginTime,endTime,count)
        self.landslide=r or {stacks=count,finish=math.huge}
    end
end

function T:ObservePassiveEffect(id,change,beginTime,endTime)
    local old=self.passiveEffects[id]
    if change==EFFECT_RESULT_FADED then
        -- A delayed fade belonging to the previous application must not
        -- erase a newer refresh of the same passive.
        if old and (not endTime or endTime==0 or endTime>=old.gameEnd-.05) then self.passiveEffects[id]=nil end
    elseif change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED then
        if old and olderApplication(old.gameBegin,old.gameEnd,beginTime,endTime) then return end
        local observed=record(beginTime,endTime,0)
        if observed then self.passiveEffects[id]=observed end
    end
end
function T:GetPassiveBadges(slot,now)
    if not self.enabled or not self.passiveEffects then return 0,0,0,0,nil end
    if self.vampirePassiveEnabled and slot.vampirePassiveSlot then
        local first,second=self.passiveEffects[135189],self.passiveEffects[135190]
        local best=first and second and (first.finish>=second.finish and first or second) or first or second
        return best and math.max(0,best.finish-now) or 0,best and best.duration or 0,0,0,"vampire"
    end
    local mode=self.arcanistPassiveMode
    local family=slot.arcanistPassiveSlot
    if family and (mode==family or mode=="Both") then
        local abyss,fate=self.passiveEffects[263369],self.passiveEffects[268372]
        return abyss and math.max(0,abyss.finish-now) or 0,abyss and abyss.duration or 0,
            fate and math.max(0,fate.finish-now) or 0,fate and fate.duration or 0,"arcanist"
    end
    return 0,0,0,0,nil
end
function T:OnAuxEffect(_,change,effectSlot,_,unitTag,beginTime,endTime,stacks,_,_,_,_,_,_,_,id,sourceType)
    if not self.enabled or unitTag~="player" or not self.auxWanted[id] then return end
    if self.passiveWanted[id] then self:ObservePassiveEffect(id,change,beginTime,endTime); return end
    if id==LANDSLIDE then
        -- This self-only passive cannot be applied by another player. Some
        -- passive effects report an unclassified source, so do not drop it.
        self:ObserveLandslide(change,beginTime,endTime,stacks)
        return
    end
    if sourceType==nil or sourceType==0 or sourceType==COMBAT_UNIT_TYPE_NONE or sourceType==COMBAT_UNIT_TYPE_PLAYER or sourceType==COMBAT_UNIT_TYPE_PLAYER_PET then return end
    local bucket=self.external[id] or {}; self.external[id]=bucket
    local old=bucket[effectSlot]
    if change==EFFECT_RESULT_FADED then
        if old and (not endTime or endTime==0) and (not beginTime or beginTime==0) and old.gainAt and GetFrameTimeMilliseconds()-old.gainAt<300 then return end
        if old and (not endTime or endTime==0 or endTime>=old.gameEnd-.05)
            and (not old.gameBegin or type(beginTime)~="number" or beginTime<=0 or beginTime>=old.gameBegin-.05) then
            bucket[effectSlot]=nil; bumpRev(self.effectRev,id)
        end
    elseif change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED then
        if old and olderApplication(old.gameBegin,old.gameEnd,beginTime,endTime) then return end
        if effectSlot and effectSlot>0 then
            local r=record(beginTime,endTime,0)
            if r then r.gainAt=GetFrameTimeMilliseconds() end
            bucket[effectSlot]=r; bumpRev(self.effectRev,id)
        end
    end
end

function T:ReconcileAux(plan)
    local wanted=self.enabled and self.auxWanted or {}
    local changed=false
    for id,ns in pairs(self.auxWatched) do
        if not wanted[id] then
            EVENT_MANAGER:UnregisterForEvent(ns,EVENT_EFFECT_CHANGED)
            self.auxWatched[id]=nil; self.external[id]=nil; self.passiveEffects[id]=nil; changed=true
            bumpRev(self.effectRev,id)
            if id==LANDSLIDE then self.landslide=nil end
        end
    end
    if not EVENT_EFFECT_CHANGED or not REGISTER_FILTER_ABILITY_ID or not REGISTER_FILTER_UNIT_TAG then return end
    for id in pairs(wanted) do
        if not self.auxWatched[id] then
            local ns="ZeraUIAuxEffect_"..id
            EVENT_MANAGER:RegisterForEvent(ns,EVENT_EFFECT_CHANGED,self.auxCallback)
            EVENT_MANAGER:AddFilterForEvent(ns,EVENT_EFFECT_CHANGED,REGISTER_FILTER_ABILITY_ID,id)
            EVENT_MANAGER:AddFilterForEvent(ns,EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
            self.auxWatched[id]=ns; changed=true
        end
    end
    if changed then recoverUnits(self,plan,true,false) end
end

local LANDSLIDE_TEXT,EXTERNAL_TEXT={},{}
function T:AuxCount(slot,now)
    if slot.landslideSlot and self.landslideEnabled and self.landslide and self.landslide.finish>now then
        local n=self.landslide.stacks
        local s=LANDSLIDE_TEXT[n]
        if not s then s="L:"..n; LANDSLIDE_TEXT[n]=s end
        return s
    end
    local id=slot.externalCountEffect
    if self.externalCountsEnabled and id then
        local ext=self.external[id]
        if ext then
            local count=0
            for _,r in pairs(ext) do if r.finish>now then count=count+1 end end
            if count>0 then
                local s=EXTERNAL_TEXT[count]
                if not s then s="E:"..count; EXTERNAL_TEXT[count]=s end
                return s
            end
        end
    end
    return ""
end

-- Off Balance can be reported with different effect IDs; also match the
-- localized name of the canonical ability (resolved once, on first use).
-- Used to keep Off Balance target effects free of the expiry glow.
local function offBalanceKey(name) return normalizedName(name):gsub("%^.*$","") end
function T:IsOffBalance(id,name)
    if OFF_BALANCE[id] then return true end
    if not self.offBalanceNameKey then
        local own=GetAbilityName and GetAbilityName(62988)
        own=type(own)=="string" and own~="" and own or "Off Balance"
        self.offBalanceNameKey=offBalanceKey(own)
        self.offBalanceCleanKey=offBalanceKey(zo_strformat and zo_strformat("<<1>>",own) or own)
    end
    local cache=self.offBalanceIdCache
    local known=id and cache and cache[id]
    if known and known.name==name then return known.result end
    local n=offBalanceKey(name)
    local result=n~="" and (n==self.offBalanceNameKey or n==self.offBalanceCleanKey or n=="off balance")
    -- Do not cache absent names or invalid IDs. Include the reported name so
    -- a transient or reused ID cannot poison a later valid name match.
    if type(id)=="number" and id>0 and n~="" then
        if not cache then cache={}; self.offBalanceIdCache=cache end
        cache[id]={name=name,result=result}
    end
    return result
end
-- Power Lash:
--   Active stacks (5..1->0) and remaining window are read directly from the
--   native Action Slot Effect API on EVENT_ACTION_SLOT_EFFECT_UPDATE and
--   slot bind/transform/swap-settle (mirroring ESOUI HandleSlotEffectUpdated).
--   Hidden combat event 34117 (2245/2250, targetType==PLAYER) is retained only
--   to anchor the authoritative 20 s cooldown (cdFinish/cdDuration) so early
--   5-stack consumption counts down the remaining cooldown in red instead of
--   exposing green Off Balance early. 262658 (45 s passive) is never tracked.
local function powerLashState(self)
    local state=self.chargeState[20824]
    if not state then
        state={count=0}
        self.chargeState[20824]=state
    end
    return state
end
function T:ObservePowerLashSlot(slotIndex,category,now,isActiveBar,boundId)
    local bound=boundId
    if bound==nil then bound=GetSlotBoundId and GetSlotBoundId(slotIndex,category) or 0 end
    local state=self.chargeState[20824]
    if bound~=20824 then
        -- Reverted to 20816 (final stack spent or expired): clear active
        -- charges only and preserve cdFinish/cdDuration.
        if state then state.count=0; state.finish=nil end
        return
    end
    local stacks=GetActionSlotEffectStackCount and (GetActionSlotEffectStackCount(slotIndex,category) or 0) or 0
    local remain=GetActionSlotEffectTimeRemaining and (GetActionSlotEffectTimeRemaining(slotIndex,category) or 0) or 0
    if remain>0 then
        -- ESOUI actionbar.lua only queries GetActionSlotEffectStackCount on
        -- the active bar; preserve a known positive count if an inactive bar
        -- reports 0 while remaining time is still >0 on bound 20824.
        if stacks==0 and not isActiveBar and state and (state.count or 0)>0 then
            stacks=state.count
        end
        if stacks>0 then
            state=powerLashState(self)
            state.count=stacks
            state.finish=now+remain
            local freshWindow=not state.cdFinish or now>=state.cdFinish or (now+remain)>state.cdFinish+1000
            local duration=state.cdDuration
            if freshWindow or not duration then
                local dur=GetActionSlotEffectDuration and (GetActionSlotEffectDuration(slotIndex,category) or 0) or 0
                duration=dur>0 and dur or 20000
            end
            if freshWindow then
                state.cdFinish=now+remain
                state.cdDuration=duration
            end
            state.duration=duration
            return
        end
    end
    if state then state.count=0; state.finish=nil end
end
function T:OnPowerLashCombat(_,result,isError,_,_,_,_,sourceType,_,targetType,hitValue,_,_,_,_,_,ability)
    if not self.flameListening or isError or ability~=POWER_LASH_ID or targetType~=COMBAT_UNIT_TYPE_PLAYER then return end
    local state=self.chargeState[20824]
    local now=GetFrameTimeMilliseconds()
    if result==ACTION_RESULT_EFFECT_FADED then
        if state and state.procAt and now-state.procAt<300 then return end
        if state then state.count=0; state.finish=nil end
        return
    end
    if result~=ACTION_RESULT_EFFECT_GAINED_DURATION or sourceType~=COMBAT_UNIT_TYPE_PLAYER then return end
    -- Reject duplicate GAINED_DURATION within an active 20 s window while
    -- allowing a back-to-back re-proc at the 20 s boundary despite RTT skew.
    if state and state.cdFinish and (state.cdFinish-now)>1000 then return end
    local dur=tonumber(hitValue) or 20000
    if dur<1000 or dur>60000 then dur=20000 end
    state=powerLashState(self)
    state.cdDuration=dur
    state.cdFinish=now+dur
    state.procAt=now
end
function T:ReconcilePowerLash()
    local wanted=self.enabled and self.flameWanted and EVENT_COMBAT_EVENT and REGISTER_FILTER_ABILITY_ID and COMBAT_UNIT_TYPE_PLAYER
    if wanted and not self.flameListening then
        self.flameListening=true
        EVENT_MANAGER:RegisterForEvent(POWER_LASH_COMBAT,EVENT_COMBAT_EVENT,self.powerLashCallback)
        EVENT_MANAGER:AddFilterForEvent(POWER_LASH_COMBAT,EVENT_COMBAT_EVENT,REGISTER_FILTER_ABILITY_ID,POWER_LASH_ID)
        EVENT_MANAGER:AddFilterForEvent(POWER_LASH_COMBAT,EVENT_COMBAT_EVENT,REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER)
        if REGISTER_FILTER_IS_ERROR then EVENT_MANAGER:AddFilterForEvent(POWER_LASH_COMBAT,EVENT_COMBAT_EVENT,REGISTER_FILTER_IS_ERROR,false) end
    elseif not wanted and self.flameListening then
        EVENT_MANAGER:UnregisterForEvent(POWER_LASH_COMBAT,EVENT_COMBAT_EVENT)
        self.flameListening=nil
        if not self.tempBarActive then self.chargeState[20824]=nil end
    end
end
-- Flame Lash / Power Lash middle timer priority:
--   1. "charges"  : Power Lash active stacks (>0) and 20 s window remaining.
--   2. "cooldown" : stacks spent early, 20 s Power Lash cooldown still active (red).
--   3. "flame"    : cooldown ready; ZeraUI falls through to target Off Balance / immunity.
function T:WhipTimer(slot,now)
    if not slot.flameSlot then return nil end
    local state=self.chargeState[20824]
    if state then
        if state.count>0 and state.finish and state.finish>now then
            return state.finish-now,state.duration or 20000,false,"charges"
        end
        if state.cdFinish and state.cdFinish>now then
            return state.cdFinish-now,state.cdDuration or 20000,false,"cooldown"
        end
    end
    return 0,0,false,"flame"
end

function T:ScanUnit(unitTag,snapshot)
    local reticle=unitTag=="reticleover"
    if reticle then
        if self.reticle then for k in pairs(self.reticle) do self.reticle[k]=nil end else self.reticle={} end
        self.targetRev=(self.targetRev or 0)+1; self.stateGen=(self.stateGen or 1)+1
    end
    if not self.enabled or (not next(self.watched) and not self.nwListening and not next(self.auxWatched)) or type(GetNumBuffs)~="function" or type(GetUnitBuffInfo)~="function" then return end
    if not reticle then
        self.targetRev=(self.targetRev or 0)+1; self.stateGen=(self.stateGen or 1)+1
    end
    local scanPool=self.scanPool
    if not scanPool then scanPool={}; self.scanPool=scanPool end
    local scanPoolN=#scanPool
    for _,bucket in pairs(self.scan) do
        local rec=bucket[unitTag]
        if rec then
            bucket[unitTag]=nil
            if scanPoolN<32 then scanPoolN=scanPoolN+1; scanPool[scanPoolN]=rec end
        end
    end
    local seenProcs=unitTag=="player" and {} or nil
    local authoritativeSnapshot=unitTag=="player" and self.stackRecoveryScan and {} or nil
    local seenToggles=unitTag=="player" and {} or nil
    local nwName=self.nwListening and unitTag=="player" and GetAbilityName and normalizedName(GetAbilityName(NW_ID)) or ""
    if unitTag=="player" then
        for id in pairs(self.snapshotStacks) do self.snapshotStacks[id]=nil end
        for id in pairs(self.external) do self.external[id]=nil end
    end
    local count,info=GetNumBuffs,GetUnitBuffInfo
    if snapshot then count,info=snapshot:Readers(unitTag) end
    local gameNow,frameNow=GetGameTimeSeconds(),GetFrameTimeMilliseconds()
    if unitTag=="player" and self.primeRecover and self.primeWanted and next(self.primeWanted) then
        self.primeRecover=nil; self.primeRecoverScan=true
    end
    for i=1,(count(unitTag) or 0) do
        local name,beginTime,endTime,effectSlot,stacks,_,_,_,_,_,ability,_,castByPlayer=info(unitTag,i)
        local spent=unitTag=="player" and self.stackSpent and self.stackSpent[ability]
        if spent and (stacks or 0)>0 and type(beginTime)=="number" and math.abs(beginTime-spent)<=.05 and self.stackWanted[ability] then
            stacks=0 -- stale count of an application whose stacks were already spent
        end
        -- A rune still on the player after a reload or zone change is primed.
        -- Only the first scan after a reset: in play the rune can still be
        -- listed for a moment after it has already triggered.
        if unitTag=="player" and self.primeRecoverScan and not self.primed and self.primeWanted[ability] then
            self:ObservePrime(EFFECT_RESULT_UPDATED,endTime)
        end
        if unitTag=="player" and self.auxWatched[ability] then
            if self.passiveWanted[ability] then self:ObservePassiveEffect(ability,EFFECT_RESULT_UPDATED,beginTime,endTime)
            elseif ability==LANDSLIDE then self:ObserveLandslide(EFFECT_RESULT_UPDATED,beginTime,endTime,stacks)
            elseif ability~=LANDSLIDE and castByPlayer==false then
                local bucket=self.external[ability] or {}; self.external[ability]=bucket
                bucket[effectSlot or i]=record(beginTime,endTime,0,gameNow,frameNow)
            end
        end
        if self.nwListening and unitTag=="player" and not self.nwFadeAt then
            if ability==NW_ID or (nwName~="" and normalizedName(name)==nwName) then self:ObserveNothingWasted(beginTime,endTime,stacks,true) end
        end
        if self.watched[ability] and (castByPlayer or (unitTag=="player" and BUILTIN.authoritativeStacks[ability])) then
            if unitTag=="player" and ability==46331 and self.chargeWanted and self.chargeWanted[ability] then
                local state=self.chargeState[ability]
                if not state or (not state.gameBegin and (stacks or 0)>0) or
                    (beginTime and state.gameBegin and beginTime>state.gameBegin+.25) then
                    self:OnEffect(nil,EFFECT_RESULT_GAINED,effectSlot,nil,unitTag,beginTime,endTime,stacks,nil,nil,nil,nil,nil,nil,nil,ability,COMBAT_UNIT_TYPE_PLAYER)
                end
            end
            if unitTag=="player" and self.deviceWanted and self.deviceWanted[ability] then
                self:OnDeviceEffect(self.deviceWanted[ability],ability,EFFECT_RESULT_UPDATED,effectSlot,beginTime,endTime)
            end
            if self.stackWanted[ability] and (stacks or 0)>0 then
                self.stackSeen[ability]=true
                if unitTag=="player" and (not endTime or endTime<=gameNow) then self.snapshotStacks[ability]=stacks end
            end
            if authoritativeSnapshot and self.stackRecoveryIds and self.stackRecoveryIds[ability] then
                authoritativeSnapshot[ability]={count=tonumber(stacks) or 0,timed=type(endTime)=="number" and endTime>gameNow}
            end
            if seenToggles and self.toggleWanted[ability] then seenToggles[ability]=true end
            if unitTag=="player" and self.procWanted[ability] then
                seenProcs[ability]=true
                local left=type(endTime)=="number" and endTime-gameNow or 0
                self.procState[ability]=left>0 and frameNow+left*1000 or
                    ((not endTime or endTime==0) and math.huge or nil)
            end
            local phase=BUILTIN.phaseInfo[ability]
            local finish,duration,gameEnd,gameBegin=recordFields(beginTime,phase and type(beginTime)=="number" and beginTime+phase.duration or endTime,gameNow,frameNow)
            if finish then
                local recStacks=(phase and phase.count or stacks) or 0
                self.effectSeen[ability]=true
                if BUILTIN.previousPhase[ability] then self.effectSeen[BUILTIN.previousPhase[ability]]=true end
                self.phaseSeen[ability]=true
                local bucket=self.scan[ability]
                if not bucket then bucket={}; self.scan[ability]=bucket end
                local old=bucket[unitTag]
                if not old then
                    local r
                    if scanPoolN>0 then r=scanPool[scanPoolN]; scanPool[scanPoolN]=nil; scanPoolN=scanPoolN-1
                    else r={} end
                    r.finish=finish; r.duration=duration; r.stacks=recStacks; r.gameEnd=gameEnd; r.gameBegin=gameBegin
                    r.effectSlot=effectSlot and effectSlot>0 and effectSlot or nil
                    bucket[unitTag]=r
                    old=r
                elseif finish>old.finish then
                    old.finish=finish; old.duration=duration; old.stacks=recStacks; old.gameEnd=gameEnd; old.gameBegin=gameBegin
                    old.effectSlot=effectSlot and effectSlot>0 and effectSlot or nil
                end
                if unitTag=="reticleover" and self.reticleWanted and self.reticleWanted[ability] then self.reticle[ability]=old end
            end
        end
    end
    self.primeRecoverScan=nil
    -- Recover a missed consumption only after a confirmed cast and on the
    -- real player snapshot. Do not let a near-simultaneous stale snapshot
    -- replace an observed stack update.
    if authoritativeSnapshot then
        local now=GetFrameTimeMilliseconds()
        for id in pairs(self.stackRecoveryIds or {}) do
            if self.stackWanted[id] and (not self.stackEventAt or now-(self.stackEventAt[id] or -10000)>350) and
                (authoritativeSnapshot[id]~=nil or self.stackSeen[id]) then
                local observed=authoritativeSnapshot[id]
                self.stackSeen[id]=true
                self.permanentStacks[id]=observed and not observed.timed and observed.count or (not observed and 0 or nil)
                self.real[id]=nil; self.snapshotStacks[id]=nil
            end
        end
    end
    if seenProcs then for id in pairs(self.procState) do if not seenProcs[id] then self.procState[id]=nil end end end
    if seenToggles then
        for id,group in pairs(self.toggleWanted) do
            if seenToggles[id] then self.toggleBuffs[id]=true; self.toggleObserved[group]=true
            else self.toggleBuffs[id]=nil end
        end
        for group in pairs(self.toggleObserved) do
            self:RefreshToggleGroup(group)
        end
    end
end

local function desiredWatchedMode(self,id)
    if not REGISTER_FILTER_UNIT_TAG or id==52790 or id==143808 then return "source" end
    if BUILTIN.authoritativeStacks[id] then return "player" end
    if (self.targetWanted and self.targetWanted[id]) or (self.sharedWanted and self.sharedWanted[id]) then return "source" end
    if (self.primeWanted and self.primeWanted[id]) or id==46331
        or (self.toggleWanted and self.toggleWanted[id] and self.toggleWanted[id]~="guard") then
        return "player"
    end
    return "source"
end

function T:RegisterWatchedEffect(id)
    if not self.enabled or not EVENT_MANAGER or not EVENT_EFFECT_CHANGED or not REGISTER_FILTER_ABILITY_ID or not REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE or not COMBAT_UNIT_TYPE_PLAYER then return false end
    local desired=desiredWatchedMode(self,id)
    local existing=self.watched[id]
    if existing then
        if self.watchedMode[id]==desired then return false end
        EVENT_MANAGER:UnregisterForEvent(existing,EVENT_EFFECT_CHANGED)
        self.watched[id]=nil; self.watchedMode[id]=nil
    end
    local ns="ZeraUIEffect_"..id
    EVENT_MANAGER:RegisterForEvent(ns,EVENT_EFFECT_CHANGED,self.effectCallback)
    EVENT_MANAGER:AddFilterForEvent(ns,EVENT_EFFECT_CHANGED,REGISTER_FILTER_ABILITY_ID,id)
    if desired=="player" then
        EVENT_MANAGER:AddFilterForEvent(ns,EVENT_EFFECT_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
        if not BUILTIN.authoritativeStacks[id] then
            EVENT_MANAGER:AddFilterForEvent(ns,EVENT_EFFECT_CHANGED,REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER)
        end
    elseif id~=52790 then
        EVENT_MANAGER:AddFilterForEvent(ns,EVENT_EFFECT_CHANGED,REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER)
    end
    self.watched[id]=ns
    self.watchedMode[id]=desired
    return true
end

function T:Reconcile(plan,preserveTimed)
    local wanted=self.enabled and self.requested or {}
    local addedPlayer,addedReticle=false,false
    for id,ns in pairs(self.watched) do
        if not wanted[id] then
            EVENT_MANAGER:UnregisterForEvent(ns,EVENT_EFFECT_CHANGED)
            self.watched[id]=nil; self.watchedMode[id]=nil; self.procState[id]=nil
            if not preserveTimed then
                self.real[id]=nil; self.scan[id]=nil
                self.effectSeen[id]=nil; self.phaseSeen[id]=nil
                self.targetRev=(self.targetRev or 0)+1
                bumpRev(self.effectRev,id)
            end
        end
    end
    if not EVENT_EFFECT_CHANGED or not REGISTER_FILTER_ABILITY_ID or not REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE or not COMBAT_UNIT_TYPE_PLAYER then return end
    for id in pairs(wanted) do
        if self:RegisterWatchedEffect(id) then
            addedPlayer=true
            if self.watchedMode[id]~="player" then addedReticle=true end
        end
    end
    if addedPlayer or addedReticle then recoverUnits(self,plan,addedPlayer,addedReticle) end
    self:ReconcileSpecialCombat()
    self:ReconcileTauntSteal(wanted[TAUNT_EFFECT]~=nil)
end

-- A confirmed cast that spends its own stacks: show zero now. The record keeps
-- its timer; the spent marker stops an older buff snapshot bringing them back
-- and a new positive stack event clears it (see OnEffect / ScanUnit).
function T:SpendStacks(id)
    local begin
    local realBucket=self.real[id]
    if realBucket then
        for _,r in pairs(realBucket) do
            if (r.stacks or 0)>0 then begin=begin or r.gameBegin; r.stacks=0 end
        end
    end
    local scanBucket=self.scan[id]
    if scanBucket then
        for _,r in pairs(scanBucket) do
            if (r.stacks or 0)>0 then begin=begin or r.gameBegin; r.stacks=0 end
        end
    end
    if not begin and not self.permanentStacks[id] and not self.snapshotStacks[id] then return end
    if begin then self.stackSpent=self.stackSpent or {}; self.stackSpent[id]=begin end
    self.permanentStacks[id]=nil; self.snapshotStacks[id]=nil
    self.stackZeroUntil[id]=GetFrameTimeMilliseconds()+350
    bumpRev(self.effectRev,id)
end

-- Taunt (38254) is exclusive per enemy: another player's taunt replaces ours.
-- That replacement is invisible to the player-source filtered effect watch,
-- so one engine-filtered (ability id only) listener drops our record for
-- that enemy at once. Our own events keep their normal path untouched.
function T:ReconcileTauntSteal(want)
    want=want and self.enabled and EVENT_EFFECT_CHANGED~=nil and REGISTER_FILTER_ABILITY_ID~=nil or false
    if want==(self.tauntStealActive==true) then return end
    self.tauntStealActive=want
    if want then
        if not self.tauntStealCallback then self.tauntStealCallback=function(...) self:OnTauntChanged(...) end end
        EVENT_MANAGER:RegisterForEvent(TAUNT_STEAL_NS,EVENT_EFFECT_CHANGED,self.tauntStealCallback)
        EVENT_MANAGER:AddFilterForEvent(TAUNT_STEAL_NS,EVENT_EFFECT_CHANGED,REGISTER_FILTER_ABILITY_ID,TAUNT_EFFECT)
    else
        EVENT_MANAGER:UnregisterForEvent(TAUNT_STEAL_NS,EVENT_EFFECT_CHANGED)
        self.tauntStolenAt=nil; self.tauntOwnEnd=nil; self.tauntOwnBegin=nil; self.tauntOwnSlot=nil; self.tauntOwnGainAt=nil
    end
end

-- The listener keeps its own start/end times per taunted enemy, so the result
-- does not depend on which EVENT_EFFECT_CHANGED namespace the engine calls first.
function T:OnTauntChanged(_,change,effectSlot,_,_,beginTime,endTime,_,_,_,_,_,_,_,unitId,_,sourceType)
    if type(unitId)~="number" or unitId<=0 then return end
    local own=self.tauntOwnEnd or {}; self.tauntOwnEnd=own
    local ownBegin=self.tauntOwnBegin or {}; self.tauntOwnBegin=ownBegin
    local ownSlot=self.tauntOwnSlot or {}; self.tauntOwnSlot=ownSlot
    local ownGainAt=self.tauntOwnGainAt or {}; self.tauntOwnGainAt=ownGainAt
    if change==EFFECT_RESULT_GAINED or change==EFFECT_RESULT_UPDATED then
        if sourceType==COMBAT_UNIT_TYPE_PLAYER then
            if type(endTime)=="number" and endTime>0 then
                own[unitId]=endTime
                ownBegin[unitId]=(type(beginTime)=="number" and beginTime>0) and beginTime or nil
                ownSlot[unitId]=(effectSlot and effectSlot>0) and effectSlot or nil
                ownGainAt[unitId]=GetFrameTimeMilliseconds()
            end
        elseif own[unitId] then
            own[unitId]=nil; ownBegin[unitId]=nil; ownSlot[unitId]=nil; ownGainAt[unitId]=nil
            self:DropStolenTaunt(unitId) -- another player's taunt replaced ours
        end
    elseif change==EFFECT_RESULT_FADED then
        -- Another player's taunt fading (e.g. when we steal aggro from them) never drops ours.
        if sourceType~=nil and sourceType~=0 and sourceType~=COMBAT_UNIT_TYPE_NONE and sourceType~=COMBAT_UNIT_TYPE_PLAYER then return end
        local ownEnd=own[unitId]
        if not ownEnd then return end
        if ownSlot[unitId] and effectSlot and effectSlot>0 and effectSlot~=ownSlot[unitId] then return end
        -- A delayed fade of an older application (our own recast or a replaced off-tank taunt) is ignored.
        if type(endTime)=="number" and endTime>0 and endTime<ownEnd-.05 then return end
        local ob=ownBegin[unitId]
        if ob and type(beginTime)=="number" and beginTime>0 and beginTime<ob-.05 then return end
        if (not endTime or endTime==0) and (not beginTime or beginTime==0) and ownGainAt[unitId] and GetFrameTimeMilliseconds()-ownGainAt[unitId]<300 then return end
        own[unitId]=nil; ownBegin[unitId]=nil; ownSlot[unitId]=nil; ownGainAt[unitId]=nil
        -- Well before its end (taken over, enemy died): end silently.
        if ownEnd-GetGameTimeSeconds()>.5 then self:DropStolenTaunt(unitId) end
    end
end

function T:DropStolenTaunt(unitId)
    local bucket=self.real[TAUNT_EFFECT]
    if bucket then bucket[unitId]=nil end
    for _,byEffect in pairs(self.sharedRecords) do
        local shared=byEffect[TAUNT_EFFECT]
        if shared then shared[unitId]=nil end
    end
    -- The reticle snapshot may still hold our replaced copy; read it again.
    if self.scan[TAUNT_EFFECT] then self.scan[TAUNT_EFFECT]=nil; self.retDirty=true end
    self.tauntStolenAt=GetFrameTimeMilliseconds()
    bumpRev(self.effectRev,TAUNT_EFFECT); bumpRev(self.sharedRev,TAUNT_EFFECT)
    self.targetRev=(self.targetRev or 0)+1
end

-- Register combat events only for specific slotted mechanics. Everything
-- else remains on the engine-filtered effect callbacks used by the HUD.
function T:ReconcileSpecialCombat()
    if not EVENT_COMBAT_EVENT or not REGISTER_FILTER_ABILITY_ID then return end
    self.specialCombatListeners=self.specialCombatListeners or {}
    self.specialCombatState=self.specialCombatState or {}
    local wanted=(self.enabled and self.specialCombatWanted) or {}
    for id,mode in pairs(self.specialCombatListeners) do
        if not wanted[id] then
            local ns="ZeraUISpecialCombat_"..id
            EVENT_MANAGER:UnregisterForEvent(ns,EVENT_COMBAT_EVENT)
            if mode=="split" then EVENT_MANAGER:UnregisterForEvent(ns.."Fade",EVENT_COMBAT_EVENT) end
            self.specialCombatListeners[id]=nil
        end
    end
    for id,spec in pairs(wanted) do
        if not self.specialCombatListeners[id] then
            local ns="ZeraUISpecialCombat_"..id
            local source=not spec.shield and (spec.pet and COMBAT_UNIT_TYPE_PLAYER_PET or COMBAT_UNIT_TYPE_PLAYER) or nil
            local function registerFiltered(name,resultCode)
                EVENT_MANAGER:RegisterForEvent(name,EVENT_COMBAT_EVENT,self.specialCallback)
                EVENT_MANAGER:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_ABILITY_ID,id)
                if spec.shield and REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE then
                    EVENT_MANAGER:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER)
                elseif source and REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE then
                    EVENT_MANAGER:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,source)
                end
                if resultCode and REGISTER_FILTER_COMBAT_RESULT then
                    EVENT_MANAGER:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_COMBAT_RESULT,resultCode)
                end
                if REGISTER_FILTER_IS_ERROR then
                    EVENT_MANAGER:AddFilterForEvent(name,EVENT_COMBAT_EVENT,REGISTER_FILTER_IS_ERROR,false)
                end
            end
            local resultCode=spec.result and _G[spec.result] or nil
            if (spec.passive or spec.result=="ACTION_RESULT_POWER_ENERGIZE") and resultCode then
                registerFiltered(ns,resultCode)
                self.specialCombatListeners[id]=true
            elseif resultCode and ACTION_RESULT_EFFECT_FADED and REGISTER_FILTER_COMBAT_RESULT then
                -- Split timed combat buffs into separate gain and fade C-side
                -- filtered listeners so unrelated HoT ticks/heals stay in C++.
                registerFiltered(ns,resultCode)
                registerFiltered(ns.."Fade",ACTION_RESULT_EFFECT_FADED)
                self.specialCombatListeners[id]="split"
            else
                registerFiltered(ns,nil)
                self.specialCombatListeners[id]=true
            end
        end
    end
end

function T:OnSpecialCombat(_,result,isError,_,_,_,_,sourceType,_,targetType,_,_,_,_,_,_,id)
    local spec=self.enabled and self.specialCombatWanted and self.specialCombatWanted[id]
    if not spec or isError then return end
    local now=GetFrameTimeMilliseconds()
    local state=self.specialCombatState[spec.parent]
    if spec.passive then
        if sourceType==COMBAT_UNIT_TYPE_PLAYER and result==ACTION_RESULT_POWER_ENERGIZE then
            if not state then state={}; self.specialCombatState[spec.parent]=state end
            local dur=spec.duration*1000
            state.finish=now+dur; state.duration=dur
        end
        return
    end
    if spec.shield then
        if targetType~=COMBAT_UNIT_TYPE_PLAYER then return end
        if result==ACTION_RESULT_EFFECT_FADED then
            if state and state.gained and now-state.gained<300 then return end
            if not state then state={}; self.specialCombatState[spec.parent]=state end
            state.count=0; state.gained=nil; state.finish=nil; return
        end
        if result==ACTION_RESULT_EFFECT_GAINED or result==ACTION_RESULT_EFFECT_GAINED_DURATION or (ACTION_RESULT_BEGIN and result==ACTION_RESULT_BEGIN) then
            if state and state.gained and now-state.gained<300 then return end
            local duration=GetAbilityDuration and positive(GetAbilityDuration(spec.parent,nil,"player")) or nil
            if not state then state={}; self.specialCombatState[spec.parent]=state end
            state.count=spec.shield; state.gained=now; state.finish=now+(duration or 30000)
        elseif ACTION_RESULT_DAMAGE_SHIELDED and result==ACTION_RESULT_DAMAGE_SHIELDED and state then
            state.count=math.max(0,(state.count or 0)-1)
        end
    else
        local source=spec.pet and COMBAT_UNIT_TYPE_PLAYER_PET or COMBAT_UNIT_TYPE_PLAYER
        if not source or sourceType~=source then return end
        if result==ACTION_RESULT_EFFECT_FADED then
            if state and state.gained and now-state.gained<300 then return end
            if not state then state={}; self.specialCombatState[spec.parent]=state end
            state.finish=0; state.duration=0; state.gained=nil; return
        end
        if not result then return end
        if spec.result and result~=_G[spec.result] then return end
        local duration=spec.duration and spec.duration*1000 or GetAbilityDuration and positive(GetAbilityDuration(spec.parent,nil,"player"))
        if duration then
            if not state then state={}; self.specialCombatState[spec.parent]=state end
            state.finish=now+duration; state.duration=duration; state.gained=now
        end
    end
end

function T:ActivePassiveLines(lines)
    lines=lines or {}
    local manager=SKILLS_DATA_MANAGER
    if self.passivesEnabled and manager and manager.GetActiveClassSkillLine then
        if not manager.IsDataReady or manager:IsDataReady() then
            for i=1,3 do
                local line=manager:GetActiveClassSkillLine(i)
                local lineId=line and (line.GetId and line:GetId() or line.id)
                if lineId and BUILTIN.ultPassives[lineId] then lines[lineId]=true end
            end
        end
    end
    return lines
end

local PASSIVE_LABELS={}
local ULT_PASSIVE_KEYS={}
for line in pairs(BUILTIN.ultPassives) do ULT_PASSIVE_KEYS[line]="ult:"..line end
function T:PassiveText(now)
    if not self.enabled or not self.passivesEnabled then return "" end
    local lines=self.passiveLines
    if not lines or #lines==0 then return "" end
    local cache=self.passiveTextCache
    local count,changed=0,false
    for _,line in ipairs(lines) do
        local state=self.specialCombatState and self.specialCombatState[ULT_PASSIVE_KEYS[line] or ("ult:"..line)]
        if state and state.finish>now then
            count=count+1
            local sec=math.ceil((state.finish-now)/1000)
            local base=count*2
            if cache[base-1]~=line or cache[base]~=sec then
                cache[base-1],cache[base]=line,sec
                changed=true
            end
        end
    end
    if count==0 then
        if cache.count~=0 then cache.count=0; cache.text="" end
        return ""
    end
    if changed or cache.count~=count then
        cache.count=count
        for i=1,count do
            local base=i*2
            PASSIVE_LABELS[i]=BUILTIN.ultPassives[cache[base-1]].name.." "..cache[base].."s"
        end
        cache.text=table.concat(PASSIVE_LABELS,"  ·  ",1,count)
    end
    return cache.text
end

local function hasPassive(self,kind)
    return not self.passiveCheck or self.passiveCheck(kind)~=false
end

local function wipeTable(t)
    for k in pairs(t) do t[k]=nil end
    return t
end

function T:Sync(slots,categories,snapshot)
    local nwAllowed=self.nwEnabled and hasPassive(self,"nw")
    local vampAllowed=self.vampirePassiveEnabled and hasPassive(self,"vampire")
    local arcAllowed=hasPassive(self,"arcanist")
    local landAllowed=self.landslideEnabled and hasPassive(self,"landslide")
    if not self.syncDirty and self.syncedCat1==categories[1] and self.syncedCat2==categories[2]
        and self.syncedTargets==self.targetsEnabled and self.syncedProcs==self.procEnabled and self.syncedNW==nwAllowed and self.syncedPassives==self.passivesEnabled
        and self.syncedVampirePassive==vampAllowed and self.syncedArcanistPassive==self.arcanistPassiveMode
        and self.syncedArcAllowed==arcAllowed and self.syncedLandslide==landAllowed then return end
    self.syncDirty=false
    self.retVersion=(self.retVersion or 0)+1; self.targetRev=(self.targetRev or 0)+1
    self.stateGen=(self.stateGen or 1)+1
    self.syncedCat1,self.syncedCat2=categories[1],categories[2]
    self.syncedTargets,self.syncedProcs=self.targetsEnabled,self.procEnabled
    self.syncedNW=nwAllowed
    self.syncedPassives=self.passivesEnabled
    self.syncedVampirePassive,self.syncedArcanistPassive=vampAllowed,self.arcanistPassiveMode
    self.syncedArcAllowed,self.syncedLandslide=arcAllowed,landAllowed
    local nwWanted,flameWanted=false,false
    local vampireWanted,arcanistWanted=false,false
    -- Reuse plan tables across Sync passes. Keep two buffers for sets that
    -- must still be compared with the previous plan.
    local pool=self.syncPool
    if not pool then
        pool={
            aux={},followExact={},followListFree={},specCache={},bindings={},wanted={},procs={},toggles={},groups={},
            devices={},specialCombat={},targetWanted={},specialParents={},
            sharedWanted={},sharedKeys={},chargeWanted={},chargeParents={},readyWanted={},
            primeWanted={},passiveWanted={},recovery={},passiveLines={},activePassiveLines={},
            retA={},retB={},stkA={},stkB={},trfA={},trfB={},
        }
        self.syncPool=pool
    end
    local aux=wipeTable(pool.aux)
    local followListFree,specCache=pool.followListFree,pool.specCache
    local followExact=pool.followExact
    for _,list in pairs(followExact) do wipeTable(list) end
    local reticleWanted=wipeTable(self.reticleWanted==pool.retA and pool.retB or pool.retA)
    local bindings,wanted,procs,toggles,groups=wipeTable(pool.bindings),wipeTable(pool.wanted),wipeTable(pool.procs),wipeTable(pool.toggles),wipeTable(pool.groups)
    local stacks=wipeTable(self.stackWanted==pool.stkA and pool.stkB or pool.stkA)
    local devices,specialCombat,targetWanted=wipeTable(pool.devices),wipeTable(pool.specialCombat),wipeTable(pool.targetWanted)
    local specialParents=wipeTable(pool.specialParents)
    local sharedWanted,sharedKeys,chargeWanted,chargeParents=wipeTable(pool.sharedWanted),wipeTable(pool.sharedKeys),wipeTable(pool.chargeWanted),wipeTable(pool.chargeParents)
    local transformed=wipeTable(self.transformed==pool.trfA and pool.trfB or pool.trfA)
    local readyWanted,primeWanted,contingencyKey=wipeTable(pool.readyWanted),wipeTable(pool.primeWanted),nil
    for r=1,2 do
        if categories[r] then for i=1,6 do
            local s=slots[r][i]
            if nwAllowed and s and s.nwSlot then nwWanted=true end
            if i<=5 and s and s.abilityKey then
                if vampAllowed and s.vampirePassiveSlot then vampireWanted=true end
                if arcAllowed and s.arcanistPassiveSlot and (self.arcanistPassiveMode==s.arcanistPassiveSlot or self.arcanistPassiveMode=="Both") then arcanistWanted=true end
            end
            if s and s.abilityKey then
                if s.flameSlot then flameWanted=true end
                if landAllowed and s.landslideSlot then aux[LANDSLIDE]=true end
                if self.externalCountsEnabled and s.externalCountEffect then aux[s.externalCountEffect]=true end
                local p=self:Policy(s)
                if p and p.external and s.track then
                    for _,rule in ipairs(s.track) do
                        if rule.mode~="off" and self:ExternalEligible(s,rule) then aux[rule.effect]=true end
                    end
                end
            end
            if s and s.track then
                bindings[s.trackKey]=s.track
                for _,rule in ipairs(s.track) do
                    if rule.mode~="cast" and rule.mode~="off" then wanted[rule.effect]=true end
                    if not rule.shared and rule.mode~="cast" and rule.mode~="off" and self:TimerPolicy(s,rule)=="target" then
                        reticleWanted[rule.effect]=true
                        if rule.followup then reticleWanted[rule.followup]=true end
                    end
                    if rule.shared then sharedWanted[rule.effect]=true; sharedKeys[s.abilityKey]=true end
                    if rule.placement then wanted[rule.placement]=true end
                    if rule.followup then wanted[rule.followup]=true end
                end
            end
            -- Index only the middle timer's exact identities. Undeclared
            -- area damage still needs the duration/name proof from MatchReticle.
            if s and s.abilityKey and not areaProbe(s) then
                local primary=s.track and s.track[1]
                if primary and primary.mode~="cast" and primary.mode~="off" and not primary.shared and not KNIFE_EFFECTS[primary.effect] then
                    bindFollowEffect(followExact,followListFree,primary.effect,s); bindFollowEffect(followExact,followListFree,primary.followup,s)
                elseif not primary and (s.timerTargetScope=="enemy" or s.targetEffect~=s.abilityId) then
                    bindFollowEffect(followExact,followListFree,s.targetEffect,s)
                end
            end
            if s and self.targetsEnabled and s.targetEffect then wanted[s.targetEffect]=true; targetWanted[s.targetEffect]=true end
            if s and s.groundTimer and not s.hasTrackerPrimary and not s.noNativeTimer and s.abilityId then
                wanted[s.abilityId]=true
                if s.bindingEffective and s.bindingEffective~=s.abilityId then wanted[s.bindingEffective]=true end
            end
            if s and self.followTarget and s.abilityKey then
                local learned=self.targetLearn[s.abilityKey]
                if learned and (areaProbe(s) or (not (s.track and s.track[1]) and learned~=s.targetEffect)) then
                    wanted[learned]=true
                    if self.targetsEnabled then targetWanted[learned]=true end
                    bindFollowEffect(followExact,followListFree,learned,s)
                end
            end
            if s and s.abilityKey then
                if s.sharedEffect then wanted[s.sharedEffect]=true; sharedWanted[s.sharedEffect]=true; sharedKeys[s.abilityKey]=true end
                if s.recipientEffect then wanted[s.recipientEffect]=true; sharedWanted[s.recipientEffect]=true; sharedKeys[s.abilityKey]=true end
                if self.targetsEnabled and s.recipientAliases then
                    sharedKeys[s.abilityKey]=true
                    for _,effectId in ipairs(s.recipientAliases) do wanted[effectId]=true; sharedWanted[effectId]=true end
                end
                if s.readyEffects and self.procEnabled then for _,id in ipairs(s.readyEffects) do wanted[id]=true; readyWanted[id]=true end end
                if s.chain and s.chain.trigger=="contingency" then
                    contingencyKey=contingencyKey or s.abilityKey
                    for _,id in ipairs(BUILTIN.contingencyProcs) do wanted[id]=true; primeWanted[id]=true end
                end
                local parent=s.chargeId
                if parent then
                    chargeParents[parent]=true
                    if parent~=20824 then
                        wanted[parent]=true; chargeWanted[parent]=parent
                        local trigger=BUILTIN.trapEffects[parent]
                        if trigger then wanted[trigger]=true; chargeWanted[trigger]=parent end
                        if parent==46331 then wanted[143808]=true; chargeWanted[143808]=parent end
                        if s.abilityId==256798 then transformed[parent]=true end
                    end
                end
            end
            if s and s.stackEffect then wanted[s.stackEffect]=true; stacks[s.stackEffect]=true end
            if s and s.targetStackEffect then wanted[s.targetStackEffect]=true end
            if s and s.deviceParent then
                wanted[s.deviceParent]=true; devices[s.deviceParent]=s.deviceParent
                for _,id in ipairs(BUILTIN.devices[s.deviceParent]) do wanted[id]=true; devices[id]=s.deviceParent end
            end
            if s and s.shieldCharges then
                local parent=s.shieldCharges; local spec=BUILTIN.shieldCharges[parent]
                specialParents[parent]=true
                for j=2,#spec do
                    local evId=spec[j]
                    local cached=specCache[evId]
                    if not cached or cached.parent~=parent or cached.shield~=spec[1] then
                        cached={parent=parent,shield=spec[1]}; specCache[evId]=cached
                    end
                    specialCombat[evId]=cached
                end
            end
            if s and s.combatTimer then
                local parent=s.combatTimer; local spec=BUILTIN.combatTimers[parent]
                specialParents[parent]=true
                local evId=spec.event
                local cached=specCache[evId]
                if not cached or cached.parent~=parent or cached.result~=spec.result or cached.pet~=spec.pet or cached.duration~=spec.duration then
                    cached={parent=parent,result=spec.result,pet=spec.pet,duration=spec.duration}; specCache[evId]=cached
                end
                specialCombat[evId]=cached
            end
            if s and self.procEnabled and s.procEffect then wanted[s.procEffect]=true; procs[s.procEffect]=true end
            if s and s.toggleGroup then
                local ids=TOGGLE_GROUPS[s.toggleGroup]
                if ids then
                    groups[s.toggleGroup]=true
                    for _,id in ipairs(ids) do wanted[id]=true; toggles[id]=s.toggleGroup end
                end
            end
        end end
    end
    local passiveLines=wipeTable(pool.passiveLines)
    self.passiveLines=passiveLines
    for line in pairs(self:ActivePassiveLines(wipeTable(pool.activePassiveLines))) do
        passiveLines[#passiveLines+1]=line
        local spec=BUILTIN.ultPassives[line]; local parent=ULT_PASSIVE_KEYS[line] or ("ult:"..line)
        specialParents[parent]=true
        for _,id in ipairs(spec.ids) do
            local cached=specCache[id]
            if not cached or cached.parent~=parent or not cached.passive or cached.duration~=spec.duration then
                cached={parent=parent,passive=true,duration=spec.duration,result="ACTION_RESULT_POWER_ENERGIZE"}
                specCache[id]=cached
            end
            specialCombat[id]=cached
        end
    end
    table.sort(passiveLines)
    self.sharedWanted,self.chargeWanted=sharedWanted,chargeWanted
    self.groupBuffWanted=false
    for id in pairs(BUILTIN.groupBuffEffects) do if wanted[id] then self.groupBuffWanted=true; break end end
    if next(sharedWanted) or self.groupOnly or self.groupBuffWanted then
        if not self.groupNames then self:RefreshGroupNames() end
    else self.groupNames=nil; self.playerName=nil; self.groupAliases=nil; self.playerDisplayName=nil; self.groupRosterKnown=false; self.groupKeyByName=nil end
    self.readyWanted=readyWanted
    self.primeWanted,self.contingencyKey=primeWanted,contingencyKey
    if self.primed and self.primed.key~=contingencyKey then self.primed=nil end
    -- Brief switches to temporary/special bars (e.g. Lucent Citadel puzzle,
    -- Overload, Siege) must not wipe live timed records or stacks from the
    -- player's primary/backup bars; Prune(now) expires them naturally when they end.
    local tempBar=categories[2]==nil and categories[1]~=nil and categories[1]~=HOTBAR_CATEGORY_PRIMARY and categories[1]~=HOTBAR_CATEGORY_BACKUP
    self.tempBarActive=tempBar
    if self.readyPermanent then for id in pairs(self.readyPermanent) do if not readyWanted[id] then self.readyPermanent[id]=nil end end end
    if transformed[256798] and not (self.transformed and self.transformed[256798]) then
        self.chargeState[256798]={count=5}
    elseif not transformed[256798] and self.transformed and self.transformed[256798] then
        self.chargeState[256798]={count=0}
    end
    self.transformed=transformed
    self.bindings,self.requested,self.procWanted=bindings,wanted,procs
    for id,list in pairs(followExact) do
        if #list==0 then
            followExact[id]=nil
            if #followListFree<24 then followListFree[#followListFree+1]=list end
        end
    end
    self.followExact=followExact
    local reticleAdded=false
    if self.reticleWanted then
        for id in pairs(self.reticleWanted) do if not reticleWanted[id] then self.reticle[id]=nil end end
    end
    for id in pairs(reticleWanted) do if not (self.reticleWanted and self.reticleWanted[id]) then reticleAdded=true end end
    self.reticleWanted=reticleWanted
    if not tempBar then
        for key in pairs(self.chainState) do
            local bound=false
            for r=1,2 do for i=1,6 do local s=slots[r] and slots[r][i]; if s and s.abilityKey==key and s.chain then bound=true end end end
            if not bound then self.chainState[key]=nil end
        end
        for key in pairs(self.sharedRecords) do if not sharedKeys[key] then self.sharedRecords[key]=nil end end
        for id,cast in pairs(self.sharedCast) do if not sharedKeys[cast.key] then self.sharedCast[id]=nil end end
        if self.sharedFadeVerify then for id in pairs(self.sharedFadeVerify) do if not sharedWanted[id] then self.sharedFadeVerify[id]=nil end end end
        for parent in pairs(self.chargeState) do if not chargeParents[parent] then self.chargeState[parent]=nil end end
        for id in pairs(self.stackWanted) do if not stacks[id] then self.stackSeen[id]=nil; self.permanentStacks[id]=nil; self.snapshotStacks[id]=nil; self.stackZeroUntil[id]=nil; self.stackGame[id]=nil end end
        if self.specialCombatState then for parent in pairs(self.specialCombatState) do if not specialParents[parent] then self.specialCombatState[parent]=nil end end end
        if self.deviceState then for parent in pairs(self.deviceState) do if not devices[parent] then self.deviceState[parent]=nil end end end
        for key in pairs(self.fallback) do if not bindings[key] then self.fallback[key]=nil end end
    end
    self.stackWanted=stacks
    self.targetWanted=targetWanted
    self.deviceWanted=devices
    self.specialCombatWanted=specialCombat
    self.toggleWanted=toggles
    for id in pairs(self.toggleBuffs) do if not toggles[id] then self.toggleBuffs[id]=nil end end
    for group in pairs(self.toggleObserved) do if not groups[group] then self.toggleObserved[group]=nil; self.toggleState[group]=nil end end
    for group in pairs(self.toggleRetry) do if not groups[group] then self.toggleRetry[group]=nil end end
    for id in pairs(self.procState) do if not procs[id] then self.procState[id]=nil end end
    local recovery=wipeTable(pool.recovery)
    if reticleAdded then recovery.reticle=true end
    self:Reconcile(recovery,tempBar)
    local passiveWanted=wipeTable(pool.passiveWanted)
    if vampireWanted then for id in pairs(PASSIVE_VAMPIRE) do passiveWanted[id]=true; aux[id]=true end end
    if arcanistWanted then for id in pairs(PASSIVE_ARCANIST) do passiveWanted[id]=true; aux[id]=true end end
    self.passiveWanted=passiveWanted
    self.auxWanted=aux; self:ReconcileAux(recovery)
    self.nwWanted=nwWanted; self:ReconcileNothingWasted(recovery)
    self.flameWanted=flameWanted; self:ReconcilePowerLash()
    recoverUnits(self,nil,recovery.player,recovery.reticle,snapshot)
end

local function resetTrackingState(self,full)
    self.stateGen=(self.stateGen or 1)+1
    self.sharedRecords={}; self.sharedCast={}; self.sharedFadeVerify=nil; self.chargeState={}; self.transformed=nil; self.readyPermanent={}
    self.chainState={}; self.primed=nil; self.stackRecoveryIds=nil; self.stackRecoveryAt=nil; self.stackEventAt=nil; self.stackGame={}
    self.fallback={}; self.toggleBuffs={}; self.toggleObserved={}; self.toggleState={}; self.toggleRetry={}
    self.stackSeen={}; self.permanentStacks={}; self.snapshotStacks={}; self.stackZeroUntil={}
    self.deviceState={}; self.specialCombatState={}; self.reticleStackRecovery=nil; self.tempBarActive=nil
    self.targetLearn={}; self.lastTarget={}; self.retMine=nil; self.retHostile=false; self.retDirty=true
    if not full then return end
    self.real={}; self.scan={}; self.procState={}
    self.tauntStolenAt=nil; self.tauntOwnEnd=nil; self.tauntOwnBegin=nil; self.tauntOwnSlot=nil; self.tauntOwnGainAt=nil; self.stackSpent=nil
    self.effectSeen={}; self.nativeFallbackScanned={}; self.phaseSeen={}; self.recoveryAt=nil; self.recoveryPending=nil; self.effectAt=nil
    self.primeRecover=true; self.syncDirty=true
    -- Skill data and player duration modifiers may have changed.
    self.chainSpecs={}
    self.toggleGame={}; self.procGame={}
    self.groupNames=nil; self.playerName=nil; self.groupAliases=nil; self.playerDisplayName=nil; self.groupRosterKnown=false; self.groupKeyByName=nil
    self:ClearNothingWasted()
    self.external={}; self.landslide=nil; self.reticle={}
    self.passiveEffects={}
end

function T:SetEnabled(enabled)
    if self.enabled==enabled then return end
    self.enabled=enabled
    self.syncDirty=true
    self.retVersion=(self.retVersion or 0)+1; self.targetRev=(self.targetRev or 0)+1
    self.stateGen=(self.stateGen or 1)+1
    if not enabled then resetTrackingState(self,false) end
    local recovery={}
    self:Reconcile(recovery)
    self:ReconcileAux(recovery)
    self:ReconcileNothingWasted(recovery)
    self:ReconcilePowerLash()
    recoverUnits(self,nil,recovery.player,recovery.reticle)
end

-- An effect seen once (e.g. an arena weapon's) may never fire with the new
-- gear. Forget that, so its skill falls back to the native timer again.
function T:GearChanged()
    self.effectSeen={}
    self.nativeFallbackScanned={}
    self.chainSpecs={}
    self.stateGen=(self.stateGen or 1)+1
end
function T:ResetRuntime()
    self.retVersion=(self.retVersion or 0)+1; self.targetRev=(self.targetRev or 0)+1
    self.stateGen=(self.stateGen or 1)+1
    resetTrackingState(self,true)
end

-- Bound retained target data even for effects observed but not currently
-- displayed. No full buff scan or per-tick allocation in the hot path.
local function pruneCollection(collection,now,revMap)
    local pruned=false
    for id,bucket in pairs(collection) do
        local idPruned=false
        for key,r in pairs(bucket) do if r.finish<=now then bucket[key]=nil; idPruned=true end end
        if not next(bucket) then collection[id]=nil; idPruned=true end
        if idPruned then
            pruned=true
            if revMap then bumpRev(revMap,id) end
        end
    end
    return pruned
end
function T:Prune(now)
    if self.nextPrune and now<self.nextPrune then return end
    self.nextPrune=now+1000
    local pruned=pruneCollection(self.real,now,self.effectRev)
    if pruneCollection(self.scan,now,self.effectRev) then pruned=true end
    pruneCollection(self.fallback,now,self.fallbackRev)
    for _,byEffect in pairs(self.sharedRecords) do
        for id,bucket in pairs(byEffect) do
            local idPruned=false
            for key,r in pairs(bucket) do if r.finish<=now then bucket[key]=nil; idPruned=true end end
            if idPruned then pruned=true; bumpRev(self.sharedRev,id) end
            -- Keep the empty container until unbinding: after an observed
            -- fade, a stale native timer must not resurrect the effect.
        end
    end
    if pruned then self.targetRev=(self.targetRev or 0)+1 end
    for id,cast in pairs(self.sharedCast) do if now>cast.untilTime then self.sharedCast[id]=nil end end
    for id,bucket in pairs(self.external) do
        local idPruned=false
        for k,r in pairs(bucket) do if r.finish<=now then bucket[k]=nil; idPruned=true end end
        if idPruned then bumpRev(self.effectRev,id) end
    end
    if self.landslide and self.landslide.finish<=now then self.landslide=nil end
    if self.tauntOwnEnd then
        local cutoff=GetGameTimeSeconds()-1
        for uid,endTime in pairs(self.tauntOwnEnd) do
            if endTime<cutoff then
                self.tauntOwnEnd[uid]=nil
                if self.tauntOwnBegin then self.tauntOwnBegin[uid]=nil end
                if self.tauntOwnSlot then self.tauntOwnSlot[uid]=nil end
                if self.tauntOwnGainAt then self.tauntOwnGainAt[uid]=nil end
            end
        end
    end
end

-- Recover once after a confirmed toggle cast if the buff event was missed.
-- No additional recurring scan or update registration.
function T:UpdateToggleRecovery(now,snapshot)
    local scan=false
    if next(self.toggleRetry) then
        for group,at in pairs(self.toggleRetry) do
            if now>=at then self.toggleRetry[group]=nil; scan=true end
        end
    end
    if self.sharedFadeVerify and next(self.sharedFadeVerify) then
        local changedAny=false
        for id in pairs(self.sharedFadeVerify) do
            local hasPending,stillPresent,idCleared=false,nil,false
            for _,byEffect in pairs(self.sharedRecords) do
                local bucket=byEffect[id]
                if bucket then
                    for k,r in pairs(bucket) do
                        if r.fadeVerifyAt then
                            if now>=r.fadeVerifyAt then
                                local present
                                if r.groupTag then present=groupMemberHasBuff(r.groupTag,id,r.groupName)
                                else
                                    if stillPresent==nil then stillPresent=playerHasBuff(id,snapshot) end
                                    present=stillPresent
                                end
                                if present and r.finish>now then
                                    r.fadeVerifyAt=nil
                                else
                                    bucket[k]=nil; idCleared=true
                                end
                            else
                                hasPending=true
                            end
                        end
                    end
                end
            end
            if idCleared then changedAny=true; bumpRev(self.sharedRev,id) end
            if not hasPending then self.sharedFadeVerify[id]=nil end
        end
        if changedAny then self.targetRev=(self.targetRev or 0)+1 end
    end
    local recover=self.recoveryAt and now>=self.recoveryAt
    local pendingRecover
    if recover then
        self.recoveryAt=nil
        pendingRecover=self.recoveryPending
        local missing=pendingRecover and next(pendingRecover)~=nil
        self.recoveryPending=nil
        if missing then self:ScanUnit("reticleover",snapshot) else recover=false; pendingRecover=nil end
    end
    local nwRecover=self.nwRecoverAt and now>=self.nwRecoverAt
    if nwRecover then self.nwRecoverAt=nil end
    local stackRecover=self.stackRecoveryAt and now>=self.stackRecoveryAt
    if stackRecover then
        self.stackRecoveryAt=nil
        -- Mirror ScanUnit's 350 ms event freshness check before scanning player
        -- buffs so recent EVENT_EFFECT_CHANGED updates skip a wasted scan while
        -- preserving LA-weave recovery semantics.
        local needsStackScan=false
        if self.stackRecoveryIds then
            local stackEventAt=self.stackEventAt
            for id in pairs(self.stackRecoveryIds) do
                if self.stackWanted[id] and (not stackEventAt or now-(stackEventAt[id] or -10000)>350) then
                    needsStackScan=true; break
                end
            end
        end
        if needsStackScan then self.stackRecoveryScan=true
        else self.stackRecoveryIds=nil; stackRecover=false end
    end
    if scan or recover or nwRecover or stackRecover then self:ScanUnit("player",snapshot) end
    if pendingRecover then
        for id in pairs(pendingRecover) do
            if ARENA_NATIVE_FALLBACK[id] and not self.effectSeen[id] then
                self.nativeFallbackScanned=self.nativeFallbackScanned or {}
                self.nativeFallbackScanned[id]=true
            end
        end
    end
    self.stackRecoveryScan=nil
    if stackRecover then self.stackRecoveryIds=nil end
    if self.reticleStackRecovery and now>=self.reticleStackRecovery then
        self.reticleStackRecovery=nil
        -- The general recovery above already read the same live reticle.
        -- Player-only authoritative stack recovery does not change it.
        if not recover then self:ScanUnit("reticleover",snapshot) end
    end
end

local function setSharedCast(sharedCast,pool,id,key,untilTime,recipient)
    local entry=sharedCast[id]
    if not entry then
        local n=#pool
        if n>0 then entry=pool[n]; pool[n]=nil
        else entry={} end
        sharedCast[id]=entry
    end
    entry.key=key; entry.untilTime=untilTime; entry.recipient=recipient
end

function T:OnCast(slot,now)
    local spent=BUILTIN.consumeStackOnCast[slot.abilityId]
    if self.enabled and spent and slot.stackEffect==spent then self:SpendStacks(spent) end
    if self.enabled and BUILTIN.fragProc[slot.abilityId] then
        self.real[46327]=nil; self.scan[46327]=nil; self.procState[46327]=nil; self.effectSeen[46327]=true
        self.targetRev=(self.targetRev or 0)+1
        bumpRev(self.effectRev,46327)
    end
    if self.enabled and slot.stackEffect and BUILTIN.authoritativeStacks[slot.stackEffect] then
        self.stackRecoveryIds=self.stackRecoveryIds or {}
        self.stackRecoveryIds[slot.stackEffect]=true
        self.stackRecoveryAt=now+450
    end
    if self.enabled and slot.toggleGroup and TOGGLE_GROUPS[slot.toggleGroup] then self.toggleRetry[slot.toggleGroup]=now+300 end
    if self.enabled then
        local sharedCast=self.sharedCast
        local pool=self.sharedCastPool
        if not pool then pool={}; self.sharedCastPool=pool end
        local poolN=#pool
        for id,entry in pairs(sharedCast) do
            -- Colossus Major Vulnerability (106754) lands 1.5-3.5 s after cast,
            -- across subsequent GCD skills; keep it until expiry or replacement.
            if id~=106754 or now>entry.untilTime then
                sharedCast[id]=nil
                if poolN<8 then poolN=poolN+1; pool[poolN]=entry end
            end
        end
        local sharedId=slot.sharedEffect
        local recipId=slot.recipientEffect
        local untilTime=now+(sharedId==106754 and 4000 or 1200)
        local sharedRecs=self.sharedRecords[slot.abilityKey]
        if sharedRecs then
            local cleared=false
            local b=sharedId and sharedRecs[sharedId]
            if b and not next(b) then sharedRecs[sharedId]=nil; cleared=true; bumpRev(self.sharedRev,sharedId) end
            if slot.track then
                for _,rule in ipairs(slot.track) do
                    if rule.shared then
                        local rb=sharedRecs[rule.effect]
                        if rb and not next(rb) then sharedRecs[rule.effect]=nil; cleared=true; bumpRev(self.sharedRev,rule.effect) end
                    end
                end
            end
            if cleared then self.targetRev=(self.targetRev or 0)+1 end
        end
        if sharedId then setSharedCast(sharedCast,pool,sharedId,slot.abilityKey,untilTime,recipId==sharedId) end
        if recipId and recipId~=sharedId then setSharedCast(sharedCast,pool,recipId,slot.abilityKey,untilTime,true) end
        if self.targetsEnabled and slot.recipientAliases then
            for _,id in ipairs(slot.recipientAliases) do setSharedCast(sharedCast,pool,id,slot.abilityKey,untilTime,true) end
        end
        if slot.track then
            for _,rule in ipairs(slot.track) do
                if rule.shared and not sharedCast[rule.effect] then setSharedCast(sharedCast,pool,rule.effect,slot.abilityKey,untilTime,nil) end
            end
        end
        local parent=slot.chargeId
        if parent then
            local state=self.chargeState[parent]
            if BUILTIN.trapEffects[parent] then self.chargeState[parent]={count=1,untilTime=now+30000}
            elseif parent==46331 then
                -- The gain can arrive before the slot-use event. Preserve a
                -- fresh observed stack count, otherwise initialize on cast.
                if not (state and state.gainAt and now-state.gainAt<=300 and state.count>0) then
                    local duration=GetAbilityDuration and tonumber(GetAbilityDuration(46331,nil,"player")) or 0
                    if duration<2000 or duration>15000 then duration=6000 end
                    self.chargeState[parent]={count=BUILTIN.chargeSkills[parent],finish=now+duration,duration=duration,castAt=now,gameBegin=GetGameTimeSeconds()}
                end
            elseif state and slot.abilityId==256798 then state.count=math.max(0,state.count-1) end
        end
    end
    local chain=self.enabled and slot.chain
    if chain and chain.trigger=="cast" then self:StartChain(slot.abilityKey,chain,now)
    elseif chain and chain.trigger=="contingency" then
        -- Ulfsild itself costs resources: recasting it while a rune is
        -- primed sets that rune off (its phases start) and places a new one.
        local old=self.primed
        local consumed=old and old.key==slot.abilityKey and now-old.castAt>100 and now<=old.untilTime
        if consumed then self:TriggerPrimed(now) end
        -- The replaced rune's fade arrives late; it must not end the new one.
        self.primed={key=slot.abilityKey,id=slot.abilityId,spec=chain,castAt=now,untilTime=now+(chain.rune or 22000),replacedEnd=consumed and old.gameEnd or nil}
    end
    local entries,key=slot.track,slot.trackKey
    if not self.enabled or not entries then return end
    local bucket
    local scan=false
    local gameNow
    for index,rule in ipairs(entries) do
        local duration=rule.duration*1000
        if rule.castDurationAPI and GetAbilityDuration then duration=positive(GetAbilityDuration(slot.abilityId,nil,"player")) or 0 end
        local at=rule.mode~="cast" and rule.mode~="off" and self.effectAt and self.effectAt[rule.effect] or nil
        local recentEffect=at~=nil and now-at>=0 and now-at<=150
        -- Only explicit fixed-duration own casts; observed effect endpoints
        -- already include game-side modifiers and must not be multiplied.
        -- Skip creating an auto estimate if our own effect gain already arrived
        -- just before the slot-use event.
        if rule.mode~="effect" and rule.mode~="off" and duration>0 and not (rule.mode=="auto" and recentEffect) then
            if not bucket then
                bucket=self.fallback[key]
                if not bucket then bucket={}; self.fallback[key]=bucket end
            end
            if not gameNow then gameNow=GetGameTimeSeconds() end
            local fk=fallbackKey(rule,index)
            local rec=bucket[fk]
            if rec then rec.finish=now+duration; rec.duration=duration; rec.stacks=0; rec.castAt=now; rec.gameCast=gameNow
            else bucket[fk]={finish=now+duration,duration=duration,stacks=0,castAt=now,gameCast=gameNow} end
            bumpRev(self.fallbackRev,key)
        end
        if rule.placement then
            self.phaseSeen[rule.effect]=nil
            self.real[rule.placement]=nil; self.scan[rule.placement]=nil
            self.targetRev=(self.targetRev or 0)+1
            bumpRev(self.effectRev,rule.effect)
            bumpRev(self.effectRev,rule.placement)
        end
        if rule.mode~="cast" and rule.mode~="off" and (not rule.nativeFallback or (not self.effectSeen[rule.effect] and not (ARENA_NATIVE_FALLBACK[rule.effect] and self.nativeFallbackScanned and self.nativeFallbackScanned[rule.effect]))) then
            -- Expect this effect unless our own copy of it was just handled
            -- (the effect event can come just before the slot-use event).
            if not recentEffect then
                self.recoveryPending=self.recoveryPending or {}
                self.recoveryPending[rule.effect]=true
                scan=true
            end
        end
    end
    -- A brief reticle snapshot can recover real effects missed by the event
    -- API; it runs only if an expected effect is still missing by then.
    -- No continuous combat-log scan is performed.
    if scan and not self.recoveryAt then self.recoveryAt=now+250 end
end

local function longest(bucket,now,best,soonest,targetsOnly,nonVictimsOnly)
    if bucket then
        for k,r in pairs(bucket) do
            if r.finish<=now then bucket[k]=nil
            elseif (not targetsOnly or r.isTarget) and (not nonVictimsOnly or not r.isTarget and not r.isDebuff) and (not best or (soonest and r.finish<best.finish) or (not soonest and r.finish>best.finish)) then best=r end
        end
    end
    return best
end
-- Target records take precedence over self/other records, even when the
-- latter expire earlier/later. Resolve both priorities in one traversal;
-- the old target-only search followed by a full search repeated the work
-- on every self-only effect. Prune expired records identically.
local function preferredReal(bucket,now,soonest)
    local target,other
    if bucket then
        for k,r in pairs(bucket) do
            if r.finish<=now then bucket[k]=nil
            elseif r.isTarget then
                if not target or (soonest and r.finish<target.finish) or (not soonest and r.finish>target.finish) then target=r end
            elseif not target and (not other or (soonest and r.finish<other.finish) or (not soonest and r.finish>other.finish)) then other=r end
        end
    end
    return target or other
end
function T:Get(slot,now,index)
    local idx=index or 1
    local rule=slot.track and slot.track[idx]
    -- Keep Blood Hunger's real effect/stack state intact, but never turn it
    -- into a central or corner countdown (including the native fallback).
    if (idx==1 and slot.stackOnlyPrimary) or
        (rule and BUILTIN.stackOnlyEffects[rule.effect]) then return 0,0,0,false end
    if slot.chargeId==46331 and idx==1 and slot.track==BUILTIN.duration["a:46331"] then
        local state=self.chargeState[46331]
        if state and state.count>0 and state.finish and state.finish>now then
            return state.finish-now,state.duration or 6000,state.count,false
        end
        if state then return 0,0,0,false end
        -- Login/reload recovery may still have a native slot duration.
        return nil
    end
    if slot.chain then
        if idx<=2 then return self:ChainGet(slot,now,idx) end
        return nil
    end
    if slot.combatTimer and idx==1 and not slot.track then
        local state=self.specialCombatState and self.specialCombatState[slot.combatTimer]
        if state and state.finish then return math.max(0,state.finish-now),state.duration,0,false end
    end
    if slot.deviceParent and idx==1 then
        local count,left,duration=self:DeviceState(slot,now)
        if count~=nil then return left,duration,count,false end
    end
    local key=slot.trackKey
    if not rule or rule.mode=="off" then return nil end
    local policy=self:Policy(slot)
    local timerPolicy=resolveTimerPolicy(policy,rule)
    -- Explicit target mode never borrows another enemy's timer or uses
    -- a native/estimated countdown when the reticle has no matching effect.
    if not rule.shared and rule.mode~="cast" and timerPolicy=="target" then
        local best=self.reticle[rule.effect]
        local follow=rule.followup and self.reticle[rule.followup]
        if follow and follow.finish>now and (not best or best.finish<follow.finish) then best=follow end
        if best and best.finish>now then return best.finish-now,best.duration,best.stacks,false end
        return 0,0,0,false
    end
    local soonest=(timerPolicy=="first" or (timerPolicy~="last" and self.soonest)) and true or false
    local ext=(policy and policy.external) and true or false
    local gen=self.stateGen or 1
    local r1,r2,r3,r4
    if rule.shared then
        r1=self.sharedRev[rule.effect] or 0; r2,r3,r4=0,0,0
    else
        local er=self.effectRev
        r1=er[rule.effect] or 0
        r2=rule.followup and (er[rule.followup] or 0) or 0
        r3=rule.placement and (er[rule.placement] or 0) or 0
        r4=key and (self.fallbackRev[key] or 0) or 0
    end
    local cache=slot.getCache
    local c=cache and cache[idx]
    if c and c.gen==gen and c.rule==rule and c.key==key and c.soonest==soonest and c.ext==ext
        and c.r1==r1 and c.r2==r2 and c.r3==r3 and c.r4==r4
        and (c.finish==nil or now<c.finish) then
        if c.kind=="hit" then return c.finish-now,c.duration,c.stacks,c.est end
        if c.kind=="zero" then return 0,0,0,false end
        return nil
    end
    if not cache then cache={}; slot.getCache=cache end
    if not c then c={}; cache[idx]=c end
    c.gen=gen; c.rule=rule; c.key=key; c.soonest=soonest; c.ext=ext
    c.r1=r1; c.r2=r2; c.r3=r3; c.r4=r4
    local best
    if rule.shared then
        local byEffect=self.sharedRecords[slot.abilityKey]
        local bucket=byEffect and byEffect[rule.effect]
        if not bucket then
            if slot.noNativeTimer then c.kind="zero"; c.finish=nil; return 0,0,0,false end
            c.kind="nil"; c.finish=nil; return nil
        end
        best=preferredReal(bucket,now,soonest)
        if best then
            c.kind="hit"; c.finish=best.finish; c.duration=best.duration; c.stacks=0; c.est=false
            return best.finish-now,best.duration,0,false
        end
        c.kind="zero"; c.finish=nil; return 0,0,0,false
    end
    if rule.mode~="cast" then
        if (slot.groundTimer~=nil and slot.groundTimer or groundTimer(slot)) and not slot.customTimer and idx==1 and rule.nativeFallback then
            -- A curated placed-area effect can also emit per-victim records.
            -- Own placement/player records or the game's native cast timer
            -- are authoritative; a victim entering later cannot extend it.
            best=longest(self.real[rule.effect],now,nil,false,false,true)
            local own=self.scan[rule.effect] and self.scan[rule.effect].player
            if own and own.finish>now and (not best or own.finish>best.finish) then best=own end
            if not best and rule.mode=="effect" then
                c.kind="nil"; c.finish=nil; return nil
            end
        else
            best=preferredReal(self.real[rule.effect],now,soonest)
            if not best then
                -- A scan can be stale relative to the actual per-target records.
                best=longest(self.scan[rule.effect],now,nil,soonest)
            end
            if rule.followup then
                best=longest(self.real[rule.followup],now,best,soonest)
                best=longest(self.scan[rule.followup],now,best,soonest)
            end
            if not best and ext and self:ExternalEligible(slot,rule) then
                best=longest(self.external[rule.effect],now,nil,soonest)
            end
        end
    end
    local bucket=self.fallback[key]
    local fk=bucket and fallbackKey(rule,idx) or nil
    local estimated=rule.mode~="effect" and bucket and bucket[fk] or nil
    if estimated and estimated.finish<=now then
        bucket[fk]=nil
        bumpRev(self.fallbackRev,key)
        c.r4=self.fallbackRev[key] or 0
        estimated=nil
    end
    if best then
        local priorReal=estimated~=nil and estimated.castAt~=nil
            and ((best.gainAt and best.gainAt+150<estimated.castAt)
                or (not best.gainAt and best.gameBegin and estimated.gameCast and best.gameBegin<estimated.gameCast-.15))
        if rule.mode=="auto" and KNIFE_EFFECTS[rule.effect] and priorReal and estimated.finish>best.finish then
            c.kind="hit"; c.finish=estimated.finish; c.duration=estimated.duration; c.stacks=0; c.est=true
            return estimated.finish-now,estimated.duration,0,true
        end
        if rule.mode=="auto" and estimated~=nil and not (priorReal and estimated.finish>best.finish) then
            bucket[fk]=nil
            bumpRev(self.fallbackRev,key)
            c.r4=self.fallbackRev[key] or 0
        end
        c.kind="hit"; c.finish=best.finish; c.duration=best.duration; c.stacks=best.stacks; c.est=false
        return best.finish-now,best.duration,best.stacks,false
    end
    if rule.placement and not self.phaseSeen[rule.effect] then
        best=longest(self.real[rule.placement],now,nil)
        best=longest(self.scan[rule.placement],now,best)
        if best then
            c.kind="hit"; c.finish=best.finish; c.duration=best.duration; c.stacks=best.stacks; c.est=false
            return best.finish-now,best.duration,best.stacks,false
        end
        -- The engine can report the placed trap before the DOT is applied.
        if rule.nativeFallback then c.kind="nil"; c.finish=nil; return nil end
    end
    if estimated then
        local isEst=rule.mode~="cast"
        c.kind="hit"; c.finish=estimated.finish; c.duration=estimated.duration; c.stacks=0; c.est=isEst
        return estimated.finish-now,estimated.duration,0,isEst
    end
    if rule.nativeFallback and not self.effectSeen[rule.effect] then c.kind="nil"; c.finish=nil; return nil end
    c.kind="zero"; c.finish=nil; return 0,0,0,false
end

-- Fallback for ground-placed skills when the native action-slot timer reports 0
-- (e.g. Wall of Elements / Unnerving or Avid Boneyard / ground AoEs whose
-- ABILITY_TYPE_AREAEFFECT instance arrived via EVENT_EFFECT_CHANGED). Only
-- accepts confirmed own ground-area records, never per-victim debuffs.
function T:GroundAreaTimer(slot,now)
    if not self.enabled or not slot.groundTimer then return 0,0 end
    local best
    local id=slot.abilityId
    local b=id and self.real[id]
    if b then
        for k,r in pairs(b) do
            if r.finish<=now then b[k]=nil
            elseif r.isArea and (not best or r.finish>best.finish) then best=r end
        end
    end
    local eff=slot.bindingEffective
    if eff and eff~=id then
        local be=self.real[eff]
        if be then
            for k,r in pairs(be) do
                if r.finish<=now then be[k]=nil
                elseif r.isArea and (not best or r.finish>best.finish) then best=r end
            end
        end
    end
    if best then return best.finish-now,best.duration end
    return 0,0
end

function T:PhaseBadge(slot,now)
    if not slot.phaseBadge then return nil end
    local first=slot.abilityId
    local second=BUILTIN.nextPhase[first]
    if longest(self.real[second],now,nil) or longest(self.scan[second],now,nil) then return "[2/2]" end
    if longest(self.real[first],now,nil) or longest(self.scan[first],now,nil) then return "[1/2]" end
end

local function positiveStackRecord(bucket,now)
    local best
    if bucket then for k,r in pairs(bucket) do
        if r.finish<=now then bucket[k]=nil
        elseif r.stacks>0 and (not best or r.stacks>best.stacks or (r.stacks==best.stacks and r.finish>best.finish)) then best=r end
    end end
    return best and best.stacks,best and best.finish
end
-- Keep the feature gate in A:UpdateSkillTimers aligned with these charge
-- sources whenever another charge-bearing slot type is introduced.
function T:GetCharge(slot,now)
    if slot.chargeId then
        local id=slot.chargeId
        local state=self.chargeState[id]
        if state then
            if state.finish and now>=state.finish then state.count=0 end
            if state.untilTime and now>=state.untilTime then state.count=0 end
            if BUILTIN.trapEffects[id] then
                local active=self.real[id]; local best=longest(active,now,nil)
                if state.count>0 and not state.untilTime and not best then state.count=0 end
            end
            return state.count
        end
        return 0
    end
    if slot.shieldCharges then
        local state=self.specialCombatState and self.specialCombatState[slot.shieldCharges]
        if state then return state.finish and state.finish>now and state.count or 0 end
        return nil
    end
    if slot.deviceParent then return self:DeviceState(slot,now) or 0 end
    if slot.targetStackEffect then
        local id=slot.targetStackEffect
        return positiveStackRecord(self.real[id],now) or positiveStackRecord(self.scan[id],now) or 0
    end
    if slot.phaseStack then
        local nextId=BUILTIN.nextPhase[slot.phaseStack]
        local best=positiveStackRecord(self.real[nextId],now) or positiveStackRecord(self.real[slot.phaseStack],now)
        return best or 0
    end
end
function T:GetStack(slot,now)
    local id=slot.stackEffect
    if not id then return nil end
    local gen=self.stateGen or 1
    local rev=self.effectRev[id] or 0
    if slot.stGen==gen and slot.stId==id and slot.stRev==rev and (not slot.stUntil or now<slot.stUntil) then
        return slot.stVal
    end
    local zeroUntil=self.stackZeroUntil[id]
    if zeroUntil and now>=zeroUntil then zeroUntil=nil end
    local val,untilTime
    local perm=self.permanentStacks[id]
    if perm then
        val=perm
    else
        local observed,obsFinish=positiveStackRecord(self.real[id],now)
        if observed then
            val=observed
            untilTime=(zeroUntil and zeroUntil<obsFinish) and zeroUntil or obsFinish
        elseif zeroUntil then
            val=0; untilTime=zeroUntil
        else
            local snap=self.snapshotStacks[id]
            if snap then
                val=snap
            else
                local scanned,scanFinish=positiveStackRecord(self.scan[id],now)
                if scanned~=nil then
                    val=scanned; untilTime=scanFinish
                elseif BUILTIN.authoritativeStacks[id] then
                    val=0
                end
            end
        end
    end
    slot.stGen=gen; slot.stId=id; slot.stRev=rev; slot.stVal=val; slot.stUntil=untilTime
    return val
end
