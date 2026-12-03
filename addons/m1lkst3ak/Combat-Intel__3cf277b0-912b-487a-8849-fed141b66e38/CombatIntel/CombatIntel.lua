local E,A,B=CombatIntelEngine,CombatIntelAbilities,CombatIntelShared
local sharedClues,sharedSets,sharedUlt,lastSetPoll={},{},{},-100
local EM=EVENT_MANAGER
local NAME='CombatIntel'
local S,session,hud,menu
local tracks,aliases,ids={}, {}, {}
local serial=0
local roster,byname={},{}
local lastRoster,lastDraw=0,0
local selected=1
local about=false
local MENU_COUNT=10
local modes={"AUTO","DPS","HPS"}
local classColors={
 arcanist={.05,.81,.43},
 dragonknight={1,.40,.09},
 nightblade={.95,.12,.25},
 sorcerer={.59,.35,1},
 templar={1,.76,.13},
 warden={.12,.65,1},
 necromancer={.13,.86,.88},
 default={.68,.72,.78},
}
local function cycle(list,v,n) for i,x in ipairs(list) do if x==v then return list[(i-1+n)%#list+1] end end return list[1] end
local preview=false
local HEALTH=COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH
local ULT=COMBAT_MECHANIC_FLAGS_ULTIMATE or POWERTYPE_ULTIMATE
local clues,ultimates,owners={},{},{}
local function safe(fn,...) if type(fn)=='function' then local ok,a,b,c=pcall(fn,...);if ok then return a,b,c end end end
local function now() return safe(GetFrameTimeSeconds) or (safe(GetFrameTimeMilliseconds) or 0)/1000 end
local function same(a,b) return b~=nil and a==b end
local function clean(v) return A.clean(v) end
local function msg(v) if d then d('[Combat Intel] '..v) end end
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
local function active() return safe(IsUnitInCombat,'player')==true end

local function rowColor(className,isSelf,missing)
 local k=clean(className)
 local c=classColors[k] or classColors.default
 return unpack(c)
end
local function exists(t) return safe(DoesUnitExist,t)==true end
local function enemy(t) return exists(t) and safe(IsUnitAttackable,t)==true and safe(IsUnitPlayer,t)~=true end
local function own(st) return same(st,COMBAT_UNIT_TYPE_PLAYER) or same(st,COMBAT_UNIT_TYPE_PLAYER_PET) end
local function rebuildRoster()
 local previous=roster;roster={};byname={}
 local function add(tag,self)
  if not exists(tag) then return end
  local n=safe(GetUnitName,tag) or tag;local display=safe(GetUnitDisplayName,tag)
  local k=self and 'SELF' or (display and display~='' and display or n)
  if not self and (safe(AreUnitsEqual,tag,'player')==true or clean(n)==clean(safe(GetUnitName,'player'))) then return end
  local c=clean(safe(GetUnitClass,tag));local r=safe(GetGroupMemberSelectedRole,tag)
  roster[k]={name=self and 'You' or n,class=c,tag=tag,role=same(r,LFG_ROLE_TANK) and 'TANK' or (same(r,LFG_ROLE_HEAL) or same(r,LFG_ROLE_HEALER)) and 'HEAL' or 'DPS',self=self}
  for _,v in ipairs({n,display or '',safe(GetRawUnitName,tag) or ''}) do local z=clean(v);if z~='' then if byname[z] and byname[z]~=k then byname[z]=false elseif byname[z]~=false then byname[z]=k end end end
 end
 add('player',true)
 for i=1,(safe(GetGroupSize) or 0) do add(safe(GetGroupUnitTagByIndex,i) or 'group'..i,false) end
 for k in pairs(sharedClues) do if not roster[k] then sharedClues[k]=nil end end
 for k in pairs(sharedUlt) do if not roster[k] then sharedUlt[k]=nil end end
 for k,v in pairs(previous) do if not roster[k] or roster[k].tag~=v.tag then sharedSets={};lastSetPoll=-100;break end end
 if session then session.dirty=true;session.current={};for k,v in pairs(roster) do session.players[k]=v;session.current[k]=true end;for k in pairs(session.shared or {}) do if not roster[k] and not session.stop then session.shared[k]=nil end end end
 lastRoster=now()
end
local function reset()
 session=E.new(now());B.new(session);session.gameStart=safe(GetGameTimeMilliseconds);tracks={};aliases={};ids={};clues={};ultimates={};owners={};serial=0;rebuildRoster()
end
local all
local function ensure() if not session or (active() and session.stop) then reset();if active() and all then all(now()) end end;return session end
-- Encounter-local registry: IDs are identities, never passed to unit-tag APIs.
local LIMIT,CACHE_LIMIT=128,512
local function validId(id) return type(id)=='number' and id>0 end
local function party(typ) return own(typ) or same(typ,COMBAT_UNIT_TYPE_GROUP) end
local function count(k,n)
 local q=session.telemetry or {};session.telemetry=q;q[k]=(q[k] or 0)+(n or 1)
end
local function bindPlayer(id,k)
 if not validId(id) or not k or not roster[k] then return end
 local q=session.playerIds or {};session.playerIds=q
 if q[id] and q[id]~=k then q[id]=false elseif q[id]~=false then q[id]=k;E.resolveSource(session,id,k) end
end
local function sourcePlayer(name,typ,id)
 if own(typ) then bindPlayer(id,'SELF');return 'SELF' end
 local n=clean(name);local k=byname[n]
 if not k and n~='' then
  -- A unique partial character/account name is usable evidence, not a rejection.
  local found;for alias,p in pairs(byname) do if p and (alias:find(n,1,true) or n:find(alias,1,true)) then if found and found~=p then found=false;break end;found=p end end;k=found
 end
 if k then bindPlayer(id,k);return k end
 local bound=validId(id) and session.playerIds and session.playerIds[id];if bound and roster[bound] then return bound end
end
local function npc(typ) return not party(typ) end
-- Bounded raw encounter telemetry, retained even when no ownership can be established.
local function remember(kind,t,id,source,st,sid,target,tt,tid,result,amount,details)
 local q=session.raw or {next=1,rows={},overwrites=0};session.raw=q
 if q.rows[q.next] then q.overwrites=q.overwrites+1 end
 local types=q.types or {};q.types=types;local bucket=kind..':'..tostring(st or '?');types[bucket]=(types[bucket] or 0)+1
 q.rows[q.next]={kind=kind,t=t,ability=id,source=source,sourceType=st,sourceId=sid,target=target,targetType=tt,targetId=tid,result=result,amount=amount,details=details}
 q.next=q.next%4096+1
end
local function hostile(name,typ,id)
 if party(typ) or byname[clean(name)] or (validId(id) and session.playerIds and session.playerIds[id]) then return false end
 local e=validId(id) and session.intel and session.intel.byId[id]
 if e and (clean(name)=='' or e.name==clean(name)) then return true end
 for _,x in pairs(tracks) do if x.name==clean(name) then return true end end
 return same(typ,COMBAT_UNIT_TYPE_NONE)
end
local function intel()
 if not session.intel then session.intel={byId={},slots={},tomb={},tombCount=0,serial=0,discovered=0,recovered=0,gaps=0,deaths=0,resets=0,correlations=0,explicit=0,evicted=0,marked=0,cacheHits=0} end
 return session.intel
end
local function discover(id,name,t,reason,ability)
 if not validId(id) then return end
 local n=clean(name);if n=='' then n='unknown:'..tostring(id) end
 local q=intel();if q.tomb[id] then return end
 local e=q.byId[id]
 if e then if e.dead then return end;if e.name:match('^unknown:') and not n:match('^unknown:') then e.name=n end;e.last=t;e.lastAbility=ability or e.lastAbility;if reason=='outgoing' then e.targetAt=t elseif reason=='incoming' then e.lastCast=ability or e.lastCast;e.lastCastAt=t end;return e end
 local slot
 if #q.slots<LIMIT then slot=#q.slots+1 else
  local best
  for i,v in ipairs(q.slots) do if not v.live and (not best or (v.dead and not best.dead) or (v.dead==best.dead and ((not v.marker and best.marker) or ((not v.marker)==(not best.marker) and v.last<best.last)))) then best=v;slot=i end end
  if not slot then return end
  if q.tombCount>=256 then q.tomb={};q.tombCount=0 end
  q.tomb[best.id]=true;q.tombCount=q.tombCount+1;q.byId[best.id]=nil;ids[best.id]=nil;q.evicted=q.evicted+1
 end
 q.serial=q.serial+1;e={id=id,name=n,first=t,last=t,reason=reason,lastAbility=ability,own=0,key='I'..q.serial,dead=false,effects={},effectCount=0,targetAt=reason=='outgoing' and t or nil}
 q.slots[slot]=e;q.byId[id]=e;q.discovered=q.discovered+1;return e
end
local function context(tag,n)
 local z=safe(GetUnitZoneIndex,'player');local zid=z and safe(GetZoneId,z)
 local diff=safe(GetCurrentZoneDungeonDifficulty);local rank=safe(GetUnitDifficulty,tag);local level=safe(GetUnitLevel,tag);local reaction=safe(GetUnitReaction,tag)
 if zid==nil or diff==nil or rank==nil or level==nil then return end
 return table.concat({tostring(zid),tostring(diff),n,tostring(rank),tostring(level),tostring(reaction or '?')},'|')
end
local function cacheHealth(e,tag,m)
 if not S or not S.hpCatalog then return end
 local k=context(tag,e.name);if not k then return end
 local c=S.hpCatalog;local r=c[k];e.catalogKey=k;if r and r.last==m then intel().cacheHits=intel().cacheHits+1;return end
 if not r then
  local count=0;local oldest,stamp
  for key,v in pairs(c) do count=count+1;if not stamp or (v.stamp or 0)<stamp then oldest=key;stamp=v.stamp or 0 end end
  if count>=CACHE_LIMIT and oldest then c[oldest]=nil end
  r={min=m,max=m};c[k]=r
 end
 r.min=math.min(r.min or m,m);r.max=math.max(r.max or m,m);r.last=m;r.stamp=safe(GetTimeStamp) or 0;e.catalogKey=k
end
local function recover(e,h,m,t,kind)
 if not e.checkH or not e.checkT or e.dead or e.resetSuspect or e.checkM~=m then return false end
 if e.immuneAt and e.lastFade and e.immuneAt>=e.checkT and e.lastFade>=e.checkT and math.abs(e.lastFade-e.immuneAt)<=2 then intel().resets=intel().resets+1;return false end
 local delta=e.checkH-h
 if delta<=0 then if delta<0 then intel().resets=intel().resets+1 end;return end
 local personal=math.max(0,e.own-(e.checkOwn or 0))
 E.recover(session,e.key,e.checkT,t,delta,personal,e.gapEvidence)
 local q=intel();q.recovered=q.recovered+delta;q.gaps=q.gaps+1;B.invalidate(session);return true
end
local function retire(tag)
 local old=tracks[tag]
 if old and session and not session.stop then
  B.invalidate(session)
  local e=old.entry
  if e and e.live==old then
   e.live=nil;e.checkH=old.h;e.checkM=old.m;e.checkT=old.t;e.checkOwn=old.ownAt or e.own;e.checkContext=old.context;e.gapEvidence={}
  end
 end
 tracks[tag]=nil;aliases[tag]=nil
end
local function bind(x,e,t,explicit)
 if not x or not e or e.dead or x.name~=e.name or (x.entry and x.entry~=e) or (e.live and e.live~=x) then return false end
 if x.entry==e then if explicit then e.confirmed=true end;return true end
 -- Only recover a gap if no live loss has already been processed on this track.
 if not x.hadLoss and (explicit or e.confirmed) and (not e.checkContext or e.checkContext==x.context) then recover(e,x.h,x.m,t,'reacquire') end
 -- Reuse the persistent ID key so historical and future evidence refer to one enemy.
 if e.key~=x.key then E.rekey(session,x.key,e.key);x.key=e.key end
 ids[e.id]=x.key;x.entry=e;e.live=x;e.checkH=nil;e.checkT=nil;e.gapEvidence=nil;e.resetSuspect=false;x.ownAt=e.own;e.confirmed=e.confirmed or explicit
 local q=intel();if explicit then q.explicit=q.explicit+1 else q.correlations=q.correlations+1 end
 cacheHealth(e,x.tag,x.m);return true
end
local function correlation(x,t)
 if x.entry then return end
 local q=intel();local candidate,count=nil,0
 -- A same-name second live/discovered enemy makes timestamp-only identity unsafe.
 for _,e in ipairs(q.slots) do if not e.dead and e.name==x.name then count=count+1;if not e.live then candidate=e end end end
 for _,other in pairs(tracks) do if other~=x and other.name==x.name then return end end
 if count==1 and candidate then bind(x,candidate,t,false) end
end
local function newTrack(tag,n,h,m,t)
 serial=serial+1;local x={key='T'..serial,tag=tag,name=n,h=h,m=m,t=t,lastSeen=t,anchorT=t,context=context(tag,n)};tracks[tag]=x;B.observe(session,x.key);cacheHealth(x,tag,m);return x
end
local function sample(tag,h,m,t)
 if not session or session.stop or not HEALTH or not enemy(tag) then retire(tag);return end
 if tag=='reticleover' then
  for i=1,6 do local b='boss'..i;if tracks[b] then local eq=safe(AreUnitsEqual,tag,b);if eq==true then retire(tag);aliases[tag]=b;return tracks[b] elseif eq==nil and clean(safe(GetUnitName,tag))==tracks[b].name then retire(tag);return nil end end end
 end
 aliases[tag]=nil
 if not h then h,m=safe(GetUnitPower,tag,HEALTH) end
 if type(h)~='number' or type(m)~='number' or m<=0 or h<0 or h>m then retire(tag);return end
 local n=clean(safe(GetUnitName,tag));if n=='' then retire(tag);return end
 local x=tracks[tag]
 if not x or x.name~=n or x.m~=m then retire(tag);x=newTrack(tag,n,h,m,t) end
 x.lastSeen=t
 if x.entry and x.entry.dead then return x end
 if h>x.h then
  B.invalidate(session)
  if x.entry and (h>=m*.99 or (x.entry.immuneAt and t-x.entry.immuneAt<3)) then x.entry.resetSuspect=true;intel().resets=intel().resets+1 end
 end
 if h<x.h then
  local ambiguous=false
  for other,y in pairs(tracks) do if other~=tag and y.name==n then ambiguous=true;break end end
  E.loss(session,x.key,x.t,t,x.h-h,ambiguous);x.hadLoss=true;if not x.entry and (not x.anchorT or t-x.anchorT>.35) then x.anchorT=t end
 end
 x.h=h;x.t=t
 if x.entry then
  x.ownAt=x.entry.own
  local marker=safe(GetUnitTargetMarkerType,tag);if type(marker)=='number' and marker>0 and not x.entry.marker then intel().marked=intel().marked+1 end
  x.entry.marker=type(marker)=='number' and marker>0 and marker or nil
  if h==0 and not x.entry.dead then x.entry.dead=true;intel().deaths=intel().deaths+1 end
 else correlation(x,t) end
 return x
end
local enemyDeath
all=function(t)
 local q=intel()
 for i=1,6 do local tag='boss'..i;if enemy(tag) then sample(tag,nil,nil,t) else retire(tag) end end
 if enemy('reticleover') then sample('reticleover',nil,nil,t) else retire('reticleover') end
 for _,e in ipairs(q.slots) do if e.pendingDeath then enemyDeath(e,t) end end
end
local function getTrack(tag) return tracks[aliases[tag] or tag] end
local function findTarget(n,id)
 n=clean(n);local e=validId(id) and intel().byId[id]
 if e and (e.name==n or n=='') then
  n=e.name
  if not e.live and not e.dead then
   for _,x in pairs(tracks) do if x.name==n and not x.entry then correlation(x,now()) end end
  end
  if e.live then return e.key end
  -- Preserve ordinary personal-hit matching when exactly one unbound live target and one known ID share a name. Do not establish permanent identity from this.
  local count=0;for _,v in ipairs(intel().slots) do if v.name==n and not v.dead then count=count+1 end end
  local x;for _,v in pairs(tracks) do if v.name==n then if x then return e.key end;x=v end end
  if count==1 and x and not x.entry and not e.checkH then return x.key end
  return e.key
 end
 if n=='' then return nil end
 local out
 for _,x in pairs(tracks) do if x.name==n and (not validId(id) or not x.entry or x.entry.id==id) then if out and out~=x.key then return nil end;out=x.key end end
 return out
end
enemyDeath=function(e,t)
 if not e or e.dead then return end
 e.pendingDeath=nil
 if e.live then
  local x=e.live
  if x.h>0 then E.loss(session,x.key,x.t,t,x.h,true);x.h=0;x.t=t;x.hadLoss=true end
 elseif e.checkH and e.confirmed then
  local conflict=false;for _,x in pairs(tracks) do if x.name==e.name and not x.entry then conflict=true end end
  if not conflict then recover(e,0,e.checkM,t,'death') end
 end
 e.dead=true;e.checkH=nil;e.checkT=nil;intel().deaths=intel().deaths+1
end
local function trackEffect(e,id,change,t)
 if not e or type(id)~='number' then return end
 if same(change,EFFECT_RESULT_FADED) then
  if e.effects[id] then e.effects[id]=nil;e.effectCount=math.max(0,e.effectCount-1) end
  if e.effectCount==0 then e.lastFade=t end
 elseif same(change,EFFECT_RESULT_GAINED) or same(change,EFFECT_RESULT_UPDATED) or same(change,EFFECT_RESULT_FULL_REFRESH) then
  if not e.effects[id] then e.effects[id]=true;e.effectCount=e.effectCount+1 end
 end
end
local function rule(name,id) return A[clean(name)] or (id and A[clean(safe(GetAbilityName,id))]) end
local function dynamicRule(name,id,duration,result)
 local f=validId(id) and tostring(id) or clean(name)
 if f=='' then f='result:'..tostring(result or '?') end
 return {f='ability:'..f,kind=duration and duration>0 and 'dot' or 'pulse',d=duration and math.abs(duration) or 0}
end
local function who(r,t,recipient)
 local out={};local ownership=session.abilityOwners and session.abilityOwners[r.f] or {}
 for k,v in pairs(roster) do if k~='SELF' then
  local w=0;local known=sharedClues[k];local c=clues[k]
  if r.class and (v.class==r.class or (known and known.classes and known.classes[r.class])) then w=w+1 end
  if c and c.f==r.f then w=w+1/(1+math.abs(t-c.t)) end
  if sharedSets[r.f] and sharedSets[r.f][v.tag] then w=w+1 end
  local abilityName=r.name and clean(r.name) or '';if abilityName~='' then for setName,tags in pairs(sharedSets) do if type(setName)=='string' and (setName:find(abilityName,1,true) or abilityName:find(setName,1,true)) and tags[v.tag] then w=w+1 end end end
  if ownership[k] then w=w+ownership[k] end
  if recipient==k then w=w+1 end
  out[#out+1]={p=k,w=w}
 end end
 -- No candidate exclusion: class, ownership, recipient and proc clues change weight only.
 local total=0;for _,v in ipairs(out) do total=total+v.w end
 if total==0 then for _,v in ipairs(out) do v.w=1 end;count('anonymousPool')
 else for _,v in ipairs(out) do v.w=v.w+.1 end;count('informativePool') end
 return out
end
local function activate(p,key,r,t,beg,ending,strong,uncertain,weight)
 if not p or not r then return end
 local a=type(beg)=='number' and beg or t
 local b=type(ending)=='number' and ending or (t+(r.d or 0))
 session.signalCount=(session.signalCount or 0)+1
 E.signal(session,p,key,r.f,a,b,r.kind,(weight or 1)*(strong and 2 or 1),uncertain)
end
local function owner(p,r)
 if not p then return end
 session.abilityOwners=session.abilityOwners or {};local q=session.abilityOwners[r.f] or {};session.abilityOwners[r.f]=q;q[p]=(q[p] or 0)+1
end
local function feed(r,key,t,named,recipient,beg,ending)
 if named then owner(named,r);activate(named,key,r,t,beg,ending,true,false);return end
 local list=who(r,t,recipient);local total=0;for _,x in ipairs(list) do total=total+x.w end
 for _,x in ipairs(list) do activate(x.p,key,r,t,beg,ending,false,true,x.w/math.max(1,total)) end
end
local function sharedKey(tag)
 if not tag or safe(AreUnitsEqual,tag,'player')==true or safe(IsUnitOnline,tag)==false then return nil end
 for k,p in pairs(roster) do if k~='SELF' and p.tag==tag and exists(tag) and (safe(GetUnitDisplayName,tag)==k or clean(safe(GetUnitName,tag))==clean(p.name)) then return k end end
end
local function sharedInit()
 if not S or not S.shared then return end
 B.attach({
 reset=function(tag,stamp) local p=sharedKey(tag);if S.shared and p and session and not session.stop and (not session.gameStart or stamp>=session.gameStart) then local r=session.shared[p];if r and stamp>(r.stamp or 0) then session.shared[p]=nil end end end,
 dps=function(tag,data) local p=sharedKey(tag);if S.shared and p and session and not session.stop and active() then count('sharedDps');B.ingest(session,p,data,now()) end end,
 hps=function(tag,h,oh,stamp) local p=sharedKey(tag);if S.shared and p and session and not session.stop and active() then session.sharedHealing=session.sharedHealing or {};if (not session.gameStart or stamp>=session.gameStart) then session.sharedHealing[p]={hps=h,overheal=oh,stamp=stamp,t=now()} end end end,
 ult=function(tag,data,stamp)
  local p=sharedKey(tag);if not p then return end
  local old=sharedUlt[p];if old and stamp<=old.stamp then return end;sharedUlt[p]={v=data.ultValue,stamp=stamp}
  if S.shared and session and old and old.v~=data.ultValue then
   local t=now();local drop=math.abs(old.v-data.ultValue)
   for _,pair in ipairs({{data.ult1ID,data.ult1Cost},{data.ult2ID,data.ult2Cost}}) do
    local id,cost=pair[1],tonumber(pair[2]) or drop
    local r=rule(nil,id) or dynamicRule(safe(GetAbilityName,id),id)
    activate(p,nil,r,t,nil,nil,false,true,1/(1+math.abs(cost-drop)))
   end
   session.sharedUltClues=(session.sharedUltClues or 0)+1
  end
 end,
 lines=function(tag,data,stamp) local p=sharedKey(tag);if p and S.shared then local c=B.classNames(data);if c then sharedClues[p]={classes=c,stamp=stamp} end end end
 })
end
-- Read only known public combat-result constants. Enumerating _G on console
-- can touch protected APIs even when their values are never called.
-- This classifies amounts, not event intake; unknown results remain evidence.
local damages,heals={},{}
local function registerResults(out,...)
 for i=1,select('#',...) do
  local v=select(i,...)
  if type(v)=='number' then out[v]=true end
 end
end
registerResults(damages,
 ACTION_RESULT_DAMAGE,ACTION_RESULT_CRITICAL_DAMAGE,
 ACTION_RESULT_DOT_TICK,ACTION_RESULT_DOT_TICK_CRITICAL,
 ACTION_RESULT_BLOCKED_DAMAGE,ACTION_RESULT_PRECISE_DAMAGE,
 ACTION_RESULT_WRECKING_DAMAGE,ACTION_RESULT_DAMAGE_SHIELDED,
 ACTION_RESULT_FALL_DAMAGE,ACTION_RESULT_KILLING_BLOW)
registerResults(heals,
 ACTION_RESULT_HEAL,ACTION_RESULT_CRITICAL_HEAL,
 ACTION_RESULT_HOT_TICK,ACTION_RESULT_HOT_TICK_CRITICAL,
 ACTION_RESULT_HEAL_ABSORBED)
local function combat(_,res,err,name,graphic,action,source,st,target,tt,hit,power,dt,log,sid,tid,id,overflow)
 ensure();local t=now();count('combat');if err then count('errorFlag') end
 remember('combat',t,id,source,st,sid,target,tt,tid,res,hit,{name=name,error=err,action=action,power=power,damageType=dt,overflow=overflow})
 if same(st,COMBAT_UNIT_TYPE_GROUP) then count('groupCombat') elseif same(st,COMBAT_UNIT_TYPE_OTHER) then count('otherCombat') end
 local named=sourcePlayer(source,st,sid);local recipient=sourcePlayer(target,tt,tid)
 if named and named~='SELF' then count('namedSource');if not same(st,COMBAT_UNIT_TYPE_GROUP) then count('alternateSource') end end
 local known=rule(name,id);local r=known or dynamicRule(name,id,nil,res);if not known then count('dynamic') end;r.name=name or safe(GetAbilityName,id)
 local e;if not recipient and validId(tid) then e=discover(tid,target,t,'outgoing',id) end
 if not named and validId(sid) then discover(sid,source,t,'incoming',id) end
 local key=findTarget(target,tid) or (e and e.key)
 local amount=tonumber(hit) or 0
 local death=same(res,ACTION_RESULT_DIED) or same(res,ACTION_RESULT_DIED_XP) or same(res,ACTION_RESULT_KILLING_BLOW)
 if death and e and not e.dead then e.pendingDeath=e.pendingDeath or t end
 if e and same(res,ACTION_RESULT_IMMUNE) then e.immuneAt=t end
 if heals[res] and named and amount>0 then
  session.healing=session.healing or {};session.healing[named]=(session.healing[named] or 0)+math.max(0,amount-math.max(0,tonumber(overflow) or 0));session.healSeen=session.healSeen or {};session.healSeen[named]=true
 end
 -- Unknown positive result types are retained as signals, not asserted as measured damage.
 if damages[res] and amount>0 then
  if named=='SELF' then if e then e.own=e.own+amount end;E.hit(session,t,key,amount)
  elseif named then
   E.namedHit(session,named,key,t,amount);if not key then count('namedNoTarget') elseif e and e.checkT and not e.live then count('namedGap') else count('namedLive') end
  elseif validId(sid) then E.unresolvedHit(session,sid,key,t,amount);count('unresolvedDamage')
  end
 end
 -- Every source participates in evidence; SELF is retained separately and never credited to teammates.
 if named~='SELF' then session.groupEvents=(session.groupEvents or 0)+1 end
 count('recognizedCombat');count('combatCandidate');feed(r,key,t,named,recipient)
end
local function effect(_,change,slot,name,tag,beg,ending,stack,icon,buffType,effectType,abilityType,status,unitName,unitId,id,sourceType)
 ensure();tag=type(tag)=='string' and tag or '';local t=now()
 remember('effect',t,id,nil,sourceType,nil,unitName,tag,unitId,change,stack,{name=name,beginTime=beg,endTime=ending,effectType=effectType,buffType=buffType,abilityType=abilityType,status=status});count('effects')
 if same(sourceType,COMBAT_UNIT_TYPE_GROUP) then count('groupEffects') end
 local ptag;for k,v in pairs(roster) do if v.tag==tag then ptag=k;break end end
 ptag=ptag or sourcePlayer(unitName,nil,unitId)
 if ptag then bindPlayer(unitId,ptag) end
 local r=rule(name,id) or dynamicRule(name,id,type(beg)=='number' and type(ending)=='number' and ending-beg or nil,change);r.name=name or safe(GetAbilityName,id)
 if ptag then
  session.proc=session.proc or {};local k=ptag..'|'..r.f;local old=session.proc[k];local v=tonumber(stack) or 0
  if old~=nil and old~=v then clues[ptag]={f=r.f,t=t};count('procClues') end;session.proc[k]=v
  -- Every roster-targeted effect, regardless of name, change type or source enum.
  activate(ptag,nil,r,t,beg,ending,true,true);count('selfAura')
 end
 local x=getTrack(tag);local entry
 if not ptag and validId(unitId) then
  entry=discover(unitId,unitName,t,'effect',id);if entry then trackEffect(entry,id,change,t) end
 end
 if not x and (tag=='reticleover' or tag:match('^boss%d+$')) and enemy(tag) and not session.stop then x=sample(tag,nil,nil,t) end
 if x and entry then if entry.name:match('^unknown:') then entry.name=x.name end;bind(x,entry,t,true) end
 -- No source classification, ability catalog, debuff type or effect-result whitelist.
 if not ptag then feed(r,entry and entry.key or (x and x.key),t,nil,ptag,beg,ending) end
 count('effectCandidate');if not same(sourceType,COMBAT_UNIT_TYPE_GROUP) then count('alternateEffect') end
end
local function power(_,tag,index,typ,h,m)
 if not session or type(tag)~='string' then return end
 if ULT and typ==ULT and tag:match('^group%d+$') then local old=ultimates[tag];ultimates[tag]=h;if type(old)=='number' and type(h)=='number' and old~=h then session.ultimateDrops=(session.ultimateDrops or 0)+1;for k,v in pairs(roster) do if v.tag==tag and k~='SELF' then activate(k,nil,dynamicRule('ultimate change'),now(),nil,nil,false,true) end end end;return end
 if not HEALTH or typ~=HEALTH then return end
 if tag=='reticleover' or tag:match('^boss[1-6]$') then sample(tag,h,m,now()) end
end
local function state(_,isActive)
 if isActive then if not session or session.stop then reset() end;all(now())
 elseif session and not session.stop then local t=now();all(t);for _,e in ipairs(intel().slots) do if e.pendingDeath then enemyDeath(e,t) end end;E.flush(session,t,true);session.stop=t end
end
local function frame(name,w,h,x,y,transparent)
 local p=WINDOW_MANAGER:CreateTopLevelWindow(name);p:SetDimensions(w,h);p:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y);p:SetClampedToScreen(true);p:SetHidden(true);p:SetMouseEnabled(false)
 if transparent then return p end
 local bg=WINDOW_MANAGER:CreateControl(nil,p,CT_BACKDROP);bg:SetAnchorFill();bg:SetCenterColor(.018,.033,.055,.94)
 for _,edge in ipairs({{TOPLEFT,TOPRIGHT,false},{BOTTOMLEFT,BOTTOMRIGHT,false},{TOPLEFT,BOTTOMLEFT,true},{TOPRIGHT,BOTTOMRIGHT,true}}) do local z=WINDOW_MANAGER:CreateControl(nil,p,CT_TEXTURE);z:SetAnchor(edge[1],p,edge[1]);z:SetAnchor(edge[2],p,edge[2]);if edge[3] then z:SetWidth(2) else z:SetHeight(2) end;z:SetColor(.2,.65,.9,1) end
 return p
end
local function label(p,x,y,w,h,font)
 local l=WINDOW_MANAGER:CreateControl(nil,p,CT_LABEL);l:SetAnchor(TOPLEFT,p,TOPLEFT,x,y);l:SetDimensions(w,h);l:SetFont(font or 'ZoFontGame');return l
end
local function layout()
 if not hud then return end
 hud:ClearAnchors();hud:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,S.x,S.y);hud:SetScale(S.scale/100)
end
local function blocked()
 if not SCENE_MANAGER then return false end
 local sc=safe(SCENE_MANAGER.GetCurrentScene,SCENE_MANAGER);local n=sc and safe(sc.GetName,sc)
 return n and not (n=='hud' or n=='hudui' or n=='hudgamepad' or n=='huduigamepad')
end
local function makeHUD()
 hud=frame('CombatIntelHUD',460,220,200,220,true)
 hud.head=label(hud,0,0,460,32,'$(BOLD_FONT)|24|soft-shadow-thick');hud.head:SetColor(1,1,1,1)
 hud.rows={}
 for i=1,14 do
  local r={};local y=40+(i-1)*40
  r.bar=WINDOW_MANAGER:CreateControl(nil,hud,CT_TEXTURE);r.bar:SetAnchor(TOPLEFT,hud,TOPLEFT,0,y+29);r.bar:SetDimensions(1,5)
  r.name=label(hud,0,y,315,28,'$(BOLD_FONT)|22|soft-shadow-thick')
  r.val=label(hud,320,y,140,28,'$(BOLD_FONT)|24|soft-shadow-thick')
  if TEXT_WRAP_MODE_ELLIPSIS then safe(r.name.SetWrapMode,r.name,TEXT_WRAP_MODE_ELLIPSIS) end
  r.val:SetHorizontalAlignment(TEXT_ALIGN_RIGHT);hud.rows[i]=r
 end
 layout()
end
local function fmt(n) return string.format('%.0f',math.max(0,n)) end
local function render()
 if not hud then return end
 local visible=preview or (S.show and session and (not session.stop or S.keep) and not blocked())
 hud:SetHidden(not visible);if not visible then return end
 local t=session and E.seconds(session,now()) or 0;local denom=math.max(1,t);local rows={};local reserved,unknown=0,0
 local mode=S.mode or 'AUTO'
 if mode=='AUTO' then
  if session then
   local h=(session.healing or {}).SELF or 0;local d=session.own or 0
   if not session.stop or not session.autoMode then
    local old=session.autoMode or 'DPS'
    if h>d*1.15 and h>0 then old='HPS' elseif d>h*1.15 and d>0 then old='DPS' end
    session.autoMode=old
   end
   mode=session.autoMode or 'DPS'
  else mode='DPS' end
 end
 if session then
  if mode=='HPS' then
   rows[1]={name='You',v=((session.healing or {}).SELF or 0)/denom,exact=true,class=(session.players and session.players.SELF and session.players.SELF.class) or (roster.SELF and roster.SELF.class),self=true}
   for k,p in pairs(session.players) do if k~='SELF' then
    local r=S.shared and (session.sharedHealing or {})[k]
    if r and ((session.stop or now())-(r.t or 0)>8) then r=nil end
    local seen=(session.healSeen or {})[k]
    rows[#rows+1]={name=p.name,v=r and r.hps or ((session.healing or {})[k] or 0)/denom,missing=not r and not seen,class=p.class,self=false}
   end end
  else
   rows[1]={name='You',v=session.own/denom,exact=true,class=(session.players and session.players.SELF and session.players.SELF.class) or (roster.SELF and roster.SELF.class),self=true}
   local est=session.est
   -- Direct named damage is never scaled down by the old HP-only shared constraint.
   -- Sender-reported rows still override local estimates below.
   for k,p in pairs(session.players) do if k~='SELF' then
    local r=S.shared and B.fresh(session,k,now());rows[#rows+1]={name=p.name,v=r and r.rate or (est[k] or 0)/denom,missing=not r and est[k]==nil,class=p.class,self=false}
   end end
  end
  table.sort(rows,function(a,b) if a.v==b.v then return a.name<b.name end return a.v>b.v end)
 else rows={{name='You',v=42680,class=(roster.SELF and roster.SELF.class) or 'templar'},{name='Group member 1',v=36240,class='arcanist'},{name='Group member 2',v=18420,class='sorcerer'},{name='Group member 3',v=4320,class='dragonknight'}} end
 local largest=1;for _,r in ipairs(rows) do largest=math.max(largest,r.v) end
 for i,r in ipairs(hud.rows) do local v=rows[i];for _,c in pairs(r) do c:SetHidden(not v) end;if v then local cr,cg,cb=rowColor(v.class,v.self,v.missing);r.name:SetText(v.name);r.name:SetColor(1,1,1,1);r.val:SetText(v.missing and '--' or fmt(v.v));r.val:SetColor(1,1,1,1);r.bar:SetWidth(math.max(1,460*v.v/largest));r.bar:SetColor(cr,cg,cb,1);r.bar:SetHidden(v.v<=0 or v.missing==true) end end
 hud:SetHeight(40+#rows*40)
 hud.head:SetText('COMBAT INTEL - '..(not session and 'Preview' or (not session.stop and 'Current Fight' or 'Last Fight'))..' | '..mode)
end
local function closeMenu() if menu and not menu:IsHidden() then menu:SetHidden(true);preview=false;about=false;if KEYBIND_STRIP then safe(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,menu.keys) end;render() end end
local function menuText()
 if about then
  menu.title:SetText('COMBAT INTEL | RESPONSIBLE USE')
  menu.body:SetText('Experimental damage reconstruction engine.\n\nUses observable game data, enemy health changes and ability timing. Reconstructed DPS can be inaccurate; shared stats are sender-reported. Low-evidence windows use weighted inference, not verified individual damage.\n\nNot intended to circumvent ZOS policy or API restrictions. Designed to help recognize outstanding players and understand group combat.\n\nDo not use estimates as definitive evidence of player performance. Harassment and other behavior prohibited by the ESO Terms of Service and Code of Conduct are not condoned.\n\nIndependent TME project; not endorsed by ZOS.\n\nX / Circle Back')
  return
 end
 menu.title:SetText('COMBAT INTEL | SETTINGS')
 local opts={'Show HUD: '..(S.show and 'ON' or 'OFF'),'Keep last fight: '..(S.keep and 'ON' or 'OFF'),'Horizontal: '..S.x,'Vertical: '..S.y,'Scale: '..S.scale..'%','Reset fight','Reset position','Shared library stats: '..(S.shared and 'ON' or 'OFF'),'Meter mode: '..(S.mode or 'AUTO'),'About & Responsible Use'}
 local a={};for i,v in ipairs(opts) do a[#a+1]=(i==selected and '|c82cfff> '..v..'|r' or '  '..v) end
 menu.body:SetText(table.concat(a,'\n')..'\n\nL1/R1 Select · L2/R2 Adjust · X Apply\nCircle Close')
end
local function pos(k,v) local m=k=='scale' and 200 or ((k=='x' and safe(GuiRoot.GetWidth,GuiRoot) or safe(GuiRoot.GetHeight,GuiRoot)) or 1920);S[k]=math.floor(clamp(v,k=='scale' and 50 or 0,m));layout();render() end
local function adjust(n)
 if about then return end
 if selected==MENU_COUNT then return end
 if selected==1 then S.show=not S.show elseif selected==2 then S.keep=not S.keep elseif selected==3 then pos('x',S.x+n*20) elseif selected==4 then pos('y',S.y+n*20) elseif selected==5 then pos('scale',S.scale+n*5) elseif selected==6 then session=nil;tracks={};aliases={};ids={};if active() then reset() end elseif selected==7 then pos('x',200);pos('y',220);pos('scale',100) elseif selected==8 then S.shared=not S.shared;if not S.shared then sharedClues={};sharedSets={};sharedUlt={};if session then session.shared={};session.sharedHealing={} end else sharedInit() end elseif selected==9 then S.mode=cycle(modes,S.mode,n) end
 menuText();render()
end
local function applyMenu()
 if about then about=false;menuText();return end
 if selected==MENU_COUNT then about=true;menuText();return end
 adjust(1)
end
local function backMenu()
 if about then about=false;menuText() else closeMenu() end
end
local function openMenu()
 if menu and not menu:IsHidden() then closeMenu();return end
 if not menu then menu=frame('CombatIntelSettings',900,740,380,100);menu.title=label(menu,22,16,856,46,'$(BOLD_FONT)|32|soft-shadow-thick');menu.body=label(menu,26,74,848,650,'$(BOLD_FONT)|26|soft-shadow-thick');menu.keys={alignment=KEYBIND_STRIP_ALIGN_CENTER,{name='Previous',keybind='UI_SHORTCUT_LEFT_SHOULDER',callback=function() if not about then selected=(selected-2)%MENU_COUNT+1;menuText() end end},{name='Next',keybind='UI_SHORTCUT_RIGHT_SHOULDER',callback=function() if not about then selected=selected%MENU_COUNT+1;menuText() end end},{name='Decrease',keybind='UI_SHORTCUT_LEFT_TRIGGER',callback=function() adjust(-1) end},{name='Increase',keybind='UI_SHORTCUT_RIGHT_TRIGGER',callback=function() adjust(1) end},{name='Apply',keybind='UI_SHORTCUT_PRIMARY',callback=applyMenu},{name='Close',keybind='UI_SHORTCUT_NEGATIVE',callback=backMenu}} end
 menu:SetHidden(false);preview=true;menuText();render();if KEYBIND_STRIP then safe(KEYBIND_STRIP.AddKeybindButtonGroup,KEYBIND_STRIP,menu.keys) end
end
local function openAbout()
 if not menu or menu:IsHidden() then openMenu() end
 selected=MENU_COUNT;about=true;menuText()
end
function CombatIntel_OpenSettings() openMenu() end
local function command(arg)
 arg=clean(arg);if arg=='' or arg=='settings' then openMenu() elseif arg=='about' or arg=='disclaimer' then openAbout() elseif arg=='reset' then session=nil;tracks={};aliases={};ids={};if active() then reset() end;render() elseif arg=='show' or arg=='hide' then S.show=arg=='show';render() elseif arg=='shared' then msg('Shared stats '..(S.shared and 'ON' or 'OFF')..' | LGCS '..(B.attached() and 'connected' or 'not connected')..' | LibSetDetection '..(LibSetDetection and 'present' or 'absent')) elseif arg=='intel' then local q=session and intel();if q then msg('Enemies '..q.discovered..' | active slots '..#q.slots..' | explicit '..q.explicit..' | correlated '..q.correlations..' | gaps '..q.gaps..' | recovered HP '..fmt(q.recovered)..' | deaths '..q.deaths..' | resets '..q.resets..' | marked '..q.marked..' | cache hits '..q.cacheHits..' | evicted '..q.evicted) else msg('No encounter yet') end elseif arg=='telemetry' or arg=='raw' then if session then local q=session.telemetry or {};local function c(k)return tostring(q[k] or 0)end;msg('v0.2.6 | combat '..c('combat')..' group '..c('groupCombat')..' other '..c('otherCombat')..' named '..c('namedSource')..' alternate '..c('alternateSource'));msg('Group enemy '..c('groupEnemy')..' non-enemy '..c('groupNonEnemy')..' named live '..c('namedLive')..' gap '..c('namedGap')..' no target '..c('namedNoTarget'));msg('Combat recognized '..c('recognizedCombat')..' dynamic '..c('dynamic')..' unknown '..c('unknownGroupAbility')..' candidates '..c('combatCandidate')..' no candidate '..c('noCandidate'));msg('Effects '..c('effects')..' group '..c('groupEffects')..' unknown '..c('unknownGroupEffect')..' source rejected '..c('effectSourceRejected')..' candidates '..c('effectCandidate')..' no candidate '..c('noEffectCandidate'));msg('Proc clues '..c('procClues')..' self aura '..c('selfAura')..' shared DPS callbacks '..c('sharedDps')..' signals '..tostring(session.signalCount or 0));local raw=session.raw or {rows={},overwrites=0};msg('Raw retained '..#raw.rows..' overwrites '..raw.overwrites..' | unresolved source '..c('unresolvedSource')..' alternate effects '..c('alternateEffect')..' unresolved effects '..c('effectUnresolved')..' anonymous pools '..c('anonymousPool')..' informative pools '..c('informativePool'));local types={};for k,v in pairs(raw.types or {}) do types[#types+1]=k..'='..v end;table.sort(types);if #types>0 then msg('Source types '..table.concat(types,' ')) end;for k,p in pairs(session.players) do if k~='SELF' then local v=session.activity[k] or {};msg(p.name..' | signals '..tostring(v.count or 0)..' | evidence weight '..fmt(v.weight or 0)) end end else msg('No encounter yet') end elseif arg=='attribution' or arg=='attrib' then if session then E.flush(session,now(),false);local a=session.attribution;local total=(a.named or 0)+(a.ability or 0)+(a.historical or 0)+(a.fallback or 0);local function pct(v) return string.format('%.1f%%',100*(v or 0)/math.max(1,total)) end;msg('Local allocation | named '..pct(a.named)..' | ability '..pct(a.ability)..' | historical '..pct(a.historical)..' | fallback '..pct(a.fallback)..' | credited '..fmt(total)..' | archive overwrites '..session.historyDropped);msg('Revisions '..session.revisions..' | corrected allocation '..fmt(session.corrected)..' | observed HP '..fmt(session.observed));for k,p in pairs(session.players) do if k~='SELF' then local v=session.byMethod[k] or {};local r=S.shared and B.fresh(session,k,now());msg(p.name..' | '..(r and 'shared displayed' or 'local displayed')..' | named '..fmt(v.named or 0)..' | ability '..fmt(v.ability or 0)..' | historical '..fmt(v.historical or 0)..' | fallback '..fmt(v.fallback or 0)) end end else msg('No encounter yet') end elseif arg=='status' then msg(session and ('HP loss '..fmt(session.observed)..' | matched personal '..fmt(session.matched)..' | fallback estimate '..fmt(session.fallback or 0)..' | windows '..session.windows..' | group events '..(session.groupEvents or 0)..' | signals '..(session.signalCount or 0)..' | ultimate drops '..(session.ultimateDrops or 0)..' | shared ult clues '..(session.sharedUltClues or 0)) or 'No encounter yet') else local k,v=arg:match('^(%a+)%s+(%d+)$');if v and (k=='x' or k=='y' or k=='scale') then pos(k,tonumber(v)) else msg('/ci | reset | show | hide | status | intel | attrib | telemetry | x N | y N | scale N | shared | about') end end
end
local registered,radial=false,false
local function menus()
 if not registered and LibAddonMenu2 then registered=pcall(function() local l=LibAddonMenu2;l:RegisterAddonPanel('CombatIntelOptions',{type='panel',name='Combat Intel',displayName='Combat Intel',author='Trash Man Enterprises',version='0.2.6'});local o={{type='button',name='Open controller settings',func=openMenu},{type='button',name='About & Responsible Use',func=openAbout},{type='checkbox',name='Show HUD',getFunc=function() return S.show end,setFunc=function(v) S.show=v;render() end},{type='checkbox',name='Keep last fight',getFunc=function() return S.keep end,setFunc=function(v) S.keep=v;render() end},{type='checkbox',name='Use shared library stats',getFunc=function() return S.shared end,setFunc=function(v) if v~=S.shared then S.shared=v;if not v then sharedClues={};sharedSets={};sharedUlt={};if session then session.shared={};session.sharedHealing={} end else sharedInit() end;render() end end}};o[#o+1]={type='dropdown',name='Meter mode',choices=modes,getFunc=function() return S.mode end,setFunc=function(v) S.mode=v;render() end};for _,a in ipairs({'x','y','scale'}) do local k=a;o[#o+1]={type='slider',name=k=='x' and 'Horizontal position' or k=='y' and 'Vertical position' or 'Scale (%)',min=k=='scale' and 50 or 0,max=k=='scale' and 200 or ((k=='x' and safe(GuiRoot.GetWidth,GuiRoot) or safe(GuiRoot.GetHeight,GuiRoot)) or 1920),step=5,getFunc=function() return S[k] end,setFunc=function(v) pos(k,v) end} end;l:RegisterOptionControls('CombatIntelOptions',o) end) end
 if not radial and LibRadialMenu then radial=pcall(function() LibRadialMenu:RegisterAddon(NAME,'Combat Intel');LibRadialMenu:RegisterEntry(NAME,'SETTINGS','settings','/esoui/art/icons/achievement_dungeon_001.dds',openMenu,'Open Combat Intel settings') end) end
end
local function tick()
 local t=now();if S.shared and t-lastSetPoll>=3 then lastSetPoll=t;sharedInit();sharedSets=B.sets() or {};for k,p in pairs(roster) do if k~='SELF' then B.poll(p.tag) end end end;if active() then if not session or session.stop then reset() end;if t-lastRoster>=2 then rebuildRoster() end;all(t);E.flush(session,t,false) elseif session and not session.stop then state(nil,false) elseif session then for _,e in ipairs(intel().slots) do if e.pendingDeath then enemyDeath(e,t) end end;E.flush(session,t,false) end
 if t-lastDraw>=.25 then render();lastDraw=t end
end
local function init(_,n)
 if n~=NAME then return end
 S=ZO_SavedVars:NewAccountWide('CombatIntelSaved',1,nil,{show=true,keep=true,shared=true,x=200,y=220,scale=100,mode='AUTO',hpCatalog={}});S.hpCatalog=S.hpCatalog or {};makeHUD();rebuildRoster();sharedInit();SLASH_COMMANDS['/ci']=command;SLASH_COMMANDS['/combatintel']=command
 EM:RegisterForEvent(NAME..'Combat',EVENT_COMBAT_EVENT,combat);EM:RegisterForEvent(NAME..'State',EVENT_PLAYER_COMBAT_STATE,state)
 if EVENT_EFFECT_CHANGED then EM:RegisterForEvent(NAME..'Effect',EVENT_EFFECT_CHANGED,effect) end
 if EVENT_POWER_UPDATE then EM:RegisterForEvent(NAME..'Power',EVENT_POWER_UPDATE,power) end
 if EVENT_RETICLE_TARGET_CHANGED then EM:RegisterForEvent(NAME..'Target',EVENT_RETICLE_TARGET_CHANGED,function() retire('reticleover');if session and not session.stop then sample('reticleover',nil,nil,now()) end end) end
 if EVENT_GROUP_UPDATE then EM:RegisterForEvent(NAME..'Group',EVENT_GROUP_UPDATE,rebuildRoster) end
 if EVENT_PLAYER_DEACTIVATED then EM:RegisterForEvent(NAME..'Leave',EVENT_PLAYER_DEACTIVATED,function() if session and not session.stop then E.flush(session,now(),true);session.stop=now() end;tracks={};aliases={};ids={};sharedClues={};sharedSets={};sharedUlt={};closeMenu() end) end
 EM:RegisterForUpdate(NAME..'Tick',100,tick);menus();local retries=0;EM:RegisterForUpdate(NAME..'MenuRetry',2000,function() menus();retries=retries+1;if retries>=10 or (registered and radial) then EM:UnregisterForUpdate(NAME..'MenuRetry') end end)
end
if ZO_CreateStringId then ZO_CreateStringId('SI_BINDING_NAME_COMBAT_INTEL_SETTINGS','Combat Intel: Settings') end
EM:RegisterForEvent(NAME..'Init',EVENT_ADD_ON_LOADED,init)
