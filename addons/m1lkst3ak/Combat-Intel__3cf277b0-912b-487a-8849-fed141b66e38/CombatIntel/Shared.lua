-- Optional, read-only subscriptions to documented public library APIs.
-- RegisterAddon with an empty stats list does not activate outgoing stats.
CombatIntelShared={}
local B=CombatIntelShared
local function call(f,...) if type(f)=='function' then local ok,v=pcall(f,...);if ok then return v end end end
local function num(v,lo,hi) return type(v)=='number' and v==v and v>=lo and v<=hi end
local function clean(v) return CombatIntelAbilities.clean(v) end
local function gameMs() return call(GetGameTimeMilliseconds) end
function B.decode(data,lib)
 if type(data)~='table' or not num(data.dps,0,999) or not num(data.dmg,0,9999) then return nil end
 local mode=data.dmgType
 if mode~=lib.DAMAGE_TOTAL and mode~=lib.DAMAGE_BOSS then return nil end
 -- Actual LGCS source: dps is floor(overall DPS / 1000) in both modes.
 -- dmg is floor(total damage / 10000), or floor(boss DPS / 100) in boss mode.
 return {rate=data.dps*1000,total=mode==lib.DAMAGE_TOTAL and data.dmg*10000 or nil,boss=mode==lib.DAMAGE_BOSS and data.dmg*100 or nil,mode=mode,stamp=data._lastUpdated}
end
function B.new(s) s.shared={};s.shareCoverage=true;s.shareKeys={};s.shareCount=0 end
function B.observe(s,key)
 if not s.shareKeys[key] then s.shareKeys[key]=true;s.shareCount=s.shareCount+1 end
 if s.shareCount>1 then s.shareCoverage=false end
end
function B.invalidate(s) if s then s.shareCoverage=false end end
function B.ingest(s,p,d,t)
 if not s or s.stop or not p or p=='SELF' or not s.players[p] or not d then return end
 if s.gameStart and d.stamp and d.stamp<s.gameStart then return end
 local r=s.shared[p] or {};s.shared[p]=r
 if r.stamp and d.stamp and d.stamp<=r.stamp then return end
 -- First packet is a baseline, not damage from this fight. Reset/discontinuity invalidates the counter constraint.
 if d.total~=nil and d.total<99990000 then
  if r.lastTotal==nil or d.total<r.lastTotal or (r.lastAt and t-r.lastAt>8) then r.baseline=d.total;r.baselinePool=math.max(0,s.observed-s.matched);r.lower=0
  else r.lower=math.max(0,d.total-r.baseline-10000) end
  r.lastTotal=d.total
 else r.lastTotal=nil;r.baseline=nil;r.lower=0 end
 r.rate=d.rate;r.boss=d.boss;r.lastAt=t;r.stamp=d.stamp;r.mode=d.mode
end
function B.fresh(s,p,t)
 local r=s.shared and s.shared[p]
 if r and r.lastAt and (s.stop or t)-r.lastAt<=8 then return r end
end
-- Reconcile against the original health ledger without mutating or double-counting its estimates.
-- A shared cumulative lower bound is only a tentative constraint, never per-target ground truth.
function B.reconcile(s,t)
 local est={};for p,v in pairs(s.est) do est[p]=v end
 local pool=math.max(0,s.observed-s.matched)
 if not s.shareCoverage or s.shareCount~=1 or s.unmatched>0 or s.own-s.matched>10000 then return est,s.unknown,0 end
 local fixed,others,totalFixed,totalOther={},{},0,0
 for p in pairs(s.players) do if p~='SELF' then
  local r=B.fresh(s,p,t);local old=est[p] or 0
  if r and (r.lower or 0)>0 and r.lower<=pool-(r.baselinePool or 0) then
   fixed[p]=math.max(old,r.lower);totalFixed=totalFixed+fixed[p]
  else others[p]=old;totalOther=totalOther+old end
 end end
 if totalFixed<=0 or totalFixed>pool then return est,s.unknown,0 end
 local remaining=pool-totalFixed
 local factor=totalOther>0 and math.min(1,remaining/totalOther) or 1
 for p,v in pairs(fixed) do est[p]=v end
 for p,v in pairs(others) do if est[p]~=nil then est[p]=v*factor end end
 return est,math.max(0,remaining-totalOther*factor),totalFixed
end
local object,lib,attached,attempted
local subscriptions={}
function B.attach(handlers)
 if attached then return true end
 lib=LibGroupCombatStats
 if not lib or type(lib.RegisterAddon)~='function' then return false end
 if not object and not attempted then attempted=true;object=call(lib.RegisterAddon,'CombatIntel',{}) end
 if not object or type(object.RegisterForEvent)~='function' then return false end
 local function listen(name,getter,fn,allowOld)
  local ev=lib[name];if not ev then return end
  local function read(tag,data)
   if type(tag)~='string' then return end
   -- Current LGCS callbacks receive backing data without timestamps. Obtain metadata via public getter.
   local meta=call(object[getter],object,tag)
   if type(meta)=='table' then data=meta end
   if type(data)~='table' then return end
   local stamp=data._lastUpdated;local ms=gameMs()
   if not num(stamp,1,1e15) or (ms and (stamp-ms>1000 or (not allowOld and ms-stamp>8000))) then return end
   pcall(fn,tag,data,stamp)
  end
  local ok=pcall(object.RegisterForEvent,object,ev,read)
  if ok then subscriptions[#subscriptions+1]=read end
 end
 listen('EVENT_GROUP_DPS_UPDATE','GetUnitDPS',function(tag,data,stamp)
  local d=B.decode(data,lib);if d then handlers.dps(tag,d) elseif data.dmgType==lib.DAMAGE_UNKNOWN then handlers.reset(tag,stamp) end
 end)
 listen('EVENT_GROUP_HPS_UPDATE','GetUnitHPS',function(tag,data,stamp) if num(data.hps,0,999) and num(data.overheal,0,999) then handlers.hps(tag,data.hps*1000,data.overheal*1000,stamp) end end)
 listen('EVENT_GROUP_ULT_UPDATE','GetUnitULT',function(tag,data,stamp) if num(data.ultValue,0,500) then handlers.ult(tag,data,stamp) end end)
 listen('EVENT_GROUP_SKILLLINES_UPDATE','GetUnitSkillLines',function(tag,data,stamp) handlers.lines(tag,data,stamp) end,true)
 attached=#subscriptions>0;return attached
end
function B.attached() return attached==true end
function B.poll(tag)
 -- Poll current public snapshots infrequently: captures unchanged packets and already-shared skill lines.
 if attached then for _,read in ipairs(subscriptions) do read(tag) end end
end
-- Read shared subclass information only after a genuine update (not the library's default placeholder).
function B.classNames(data)
 if not lib or type(lib.GetClassIdFromSkillLineId)~='function' then return nil end
 local classes={};local count=0
 for _,k in ipairs({'first','second','third'}) do
  local id=data[k]
  if num(id,1,1000000) then
   local class=call(lib.GetClassIdFromSkillLineId,id)
   local name=class and clean(call(GetClassName,GENDER_MALE or 1,class))
   if name and name~='' then classes[name]=true;count=count+1 end
  end
 end
 return count>0 and classes or nil
end
-- LibSetDetection public group-set snapshot. No guessing for incognito/absent data.
function B.sets()
 local l=LibSetDetection
 if not l or type(l.GetGroupSets)~='function' or type(l.GetSetName)~='function' then return nil end
 local g=call(l.GetGroupSets);if type(g)~='table' then return nil end
 local out={}
 for id,tags in pairs(g) do if type(id)=='number' and id>1 and type(tags)=='table' then
  local name=clean(call(l.GetSetName,id,true));local f=name:find('relequen',1,true) and 'relequen' or (name:find('pillar of nirn',1,true) and 'nirn' or (name:find("z'en's redress",1,true) and 'zen'))
  -- All exposed set names become optional fingerprints, in addition to the seed aliases.
  for _,k in ipairs({name,f or name}) do if k~='' then out[k]=out[k] or {};for _,tag in ipairs(tags) do out[k][tag]=true end end end
 end end
 return out
end
