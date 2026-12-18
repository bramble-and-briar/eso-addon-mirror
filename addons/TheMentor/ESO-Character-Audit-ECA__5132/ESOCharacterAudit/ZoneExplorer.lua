-- V7.4: exact-name joins of reported zone data. No map changes during scans.
ESOCharacterAudit = ESOCharacterAudit or {}
local ECA = ESOCharacterAudit
ECA.Zones={}
local Z=ECA.Zones
local Q=ECA.Quests
local G=ECA.Goals
local Guide=ECA.Guide
local function text(v) return type(v)=='string' and v:gsub('%^%a+',''):gsub('^%s+',''):gsub('%s+$','') or '' end
local function key(v) return text(v):lower() end
local function positive(v) return type(v)=='number' and v>0 and v%1==0 end
local function counts(a,b) return type(a)=='number' and type(b)=='number' and a>=0 and b>=a and b<=100000 and a%1==0 and b%1==0 end
-- Live ESO DLC gate, not a guarantee of quest/dungeon prerequisites or permanent ownership.
-- Read only; never infer access from a DLC name, set category, or subscription flag.
-- Fixed readers; classify before resolving or invoking a native function.
local accessReaders={IsUnitInCombat=function() return IsUnitInCombat end,GetZoneIndex=function() return GetZoneIndex end,GetZoneId=function() return GetZoneId end,IsZoneCollectibleLocked=function() return IsZoneCollectibleLocked end}
local function accessRead(name,...)
 local resolver=accessReaders[name]
 if not resolver or type(IsPrivateFunction)~='function' or type(IsProtectedFunction)~='function' then return nil end
 local a,private=pcall(IsPrivateFunction,name);local b,protected=pcall(IsProtectedFunction,name)
 if not a or not b or private~=false or protected~=false then
  if ECA.ReportReadFailure then ECA.ReportReadFailure(name,not a and private or not b and protected or "not positively classified as public") end
  return nil
 end
 local resolved,fn=pcall(resolver)
 if not resolved or type(fn)~='function' then
  if ECA.ReportReadFailure then ECA.ReportReadFailure(name,resolved and "unavailable" or fn) end
  return nil
 end
 local ok,v=pcall(fn,...)
 if ok then return v end
 if ECA.ReportReadFailure then ECA.ReportReadFailure(name,v) end
end
function Z.Access(a)
 if type(a)~='table' or a.idConflict or not positive(a.id) then return 'unknown' end
 if accessRead('IsUnitInCombat','player')~=false then return 'unknown' end
 local index=accessRead('GetZoneIndex',a.id);if not positive(index) then return 'unknown' end
 local id=accessRead('GetZoneId',index);if id~=a.id then return 'unknown' end
 local locked=accessRead('IsZoneCollectibleLocked',index);if type(locked)~='boolean' then return 'unknown' end
 return locked and 'locked' or 'not_locked'
end
function Z.AccessLabel(status,manual)
 if status=='locked' then return 'DLC LOCKED' end
 if status=='not_locked' then return 'NO DLC LOCK REPORTED' end
 return manual and 'MANUALLY CONFIRMED (API UNKNOWN)' or 'ACCESS UNKNOWN'
end
function Z.Types()
 return {{'Zone story',ZONE_COMPLETION_TYPE_PRIORITY_QUESTS},{'Skyshards',ZONE_COMPLETION_TYPE_SKYSHARDS},{'Wayshrines',ZONE_COMPLETION_TYPE_WAYSHRINES},{'Delves',ZONE_COMPLETION_TYPE_DELVES},{'World bosses',ZONE_COMPLETION_TYPE_GROUP_BOSSES},{'Public dungeons',ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS},{'Group delves',ZONE_COMPLETION_TYPE_GROUP_DELVES},{'World events',ZONE_COMPLETION_TYPE_WORLD_EVENTS},{'Mages Guild books',ZONE_COMPLETION_TYPE_MAGES_GUILD_BOOKS},{'Mundus stones',ZONE_COMPLETION_TYPE_MUNDUS_STONES},{'Set crafting stations',ZONE_COMPLETION_TYPE_SET_STATIONS},{'Striking locales',ZONE_COMPLETION_TYPE_STRIKING_LOCALES},{'Points of interest',ZONE_COMPLETION_TYPE_POINTS_OF_INTEREST},{'Featured achievements',ZONE_COMPLETION_TYPE_FEATURED_ACHIEVEMENTS}}
end
function Z.Scan(call,tick,external,has)
 local out={status='unavailable',zones={},source='ESO Zone Guide manager',unavailable=0,currentZone=call('GetUnitZone','player')}
 if not has('ZoneGuide.Progress') then out.reason='Zone Guide progress reader unavailable in this client.'; return out end
 local seen,id={},nil; local complete=false
 for i=1,500 do
  local nextId=call('GetNextZoneStoryZoneId',id)
  if nextId==nil or nextId==0 then complete=true;break end
  if not positive(nextId) or seen[nextId] then out.reason='Invalid or repeated zone ID; scan stopped.';break end
  id=nextId;seen[id]=true;local name=text(call('GetZoneNameById',id));local row={id=id,name=name,activities={}}
  if name~='' then
   for _,v in ipairs(Z.Types()) do if type(v[2])=='number' then local p=external('ZoneGuide.Progress',id,v[2]); if type(p)=='table' and counts(p[1],p[2]) then if p[2]>0 then row.activities[#row.activities+1]={name=v[1],type=v[2],done=p[1],total=p[2]} end else out.unavailable=out.unavailable+1 end;tick() end end
   out.zones[#out.zones+1]=row
  else out.unavailable=out.unavailable+1 end
 end
 local available=0;for _,r in ipairs(out.zones) do available=available+#r.activities end
 out.status=available==0 and 'unavailable' or complete and out.unavailable==0 and 'indexed' or 'partial'
 out.reason=out.reason or (#out.zones..' zones | '..available..' reported activity categories | '..out.unavailable..' unavailable reads')
 return out
end
local cachedR,cached
function Z.Build(r)
 if cachedR==r and cached then return cached end
 local b={by={},zones={},current=nil};local c=r.questNavigator or {}
 local function get(name)
  local k=key(name);if k=='' then return end
  if not b.by[k] then b.by[k]={key=k,name=text(name),quests={},sets={},motifs={},activities={},active=0,missing=0,unknown=0,complete=0};b.zones[#b.zones+1]=b.by[k] end;return b.by[k]
 end
 local function identify(a,id)
  if not a or not positive(id) or a.idConflict then return end
  if a.id and a.id~=id then a.id=nil;a.idConflict=true else a.id=id end
 end
 for _,v in ipairs((r.zoneExplorer or {}).zones or {}) do local a=get(v.name);if a then identify(a,v.id);a.activities=v.activities or {} end end
 local qseen={};local function quest(q)
  local a=get(q.zone);if not a or not positive(q.id) then return end
  local k=a.key..':'..q.id;if qseen[k] then return end;qseen[k]=true;a.quests[#a.quests+1]=q
  local st=Q.Status(q);if st=='NOT COMPLETED' then a.missing=a.missing+1 elseif st=='ACTIVE' or st=='TURN IN' then a.active=a.active+1 elseif st=='COMPLETED BEFORE' then a.complete=a.complete+1 else a.unknown=a.unknown+1 end
 end
 for _,q in ipairs(Q.All(c)) do quest(q) end
 for _,q in ipairs(c.journal or r.quests or {}) do quest(Q.Resolve(q,c)) end
 local groups=G.Build(r);local seen={}
 for _,bucket in ipairs({'near','farm','other','nearby'}) do for _,x in ipairs(groups[bucket] or {}) do
  if x.items then
   local names={};if x.kind=='setgroup' then names=Guide.SetSource(x.group).zones or {}; for _,ref in ipairs((x.group.libSource or {}).zoneRefs or {}) do if type(ref)=='table' then for _,nm in ipairs(names) do if key(ref.name)==key(nm) then identify(get(nm),ref.id) end end end end elseif x.kind=='motifgroup' then
    -- Only explicit exact matching zone hints, never infer from partial strings.
    if key(x.zone)~='' and b.by[key(x.zone)] then names={x.zone}
    else
     local src=key(Guide.MotifSource(x.group));local best
     for _,z in ipairs(b.zones) do local k=z.key;if src==k or src:sub(1,#k+1)==k..' ' then if not best or #k>#best.key then best=z end end end
     -- Existing source hint only: no expansion to nearby or parent regions.
     if best then names={best.name} elseif src:match('^reach ') and b.by['the reach'] then names={b.by['the reach'].name} end
    end
   end
   for _,nm in ipairs(names) do local a=get(nm);local k=a and (a.key..':'..x.kind..':'..tostring(x.group.id or x.group.number or x.name));if a and not seen[k] then seen[k]=true;local list=x.kind=='setgroup' and a.sets or a.motifs;list[#list+1]=x end end
  end
 end end
 local current=text(ECA.State.CurrentZone(r)); b.current=get(current)
 table.sort(b.zones,function(a,d)return a.name<d.name end)
 for _,a in ipairs(b.zones) do table.sort(a.quests,function(x,y)return x.name<y.name end);table.sort(a.sets,function(x,y)return x.name<y.name end);table.sort(a.motifs,function(x,y)return x.name<y.name end) end
 cachedR,cached=r,b;return b
end
function Z.Summary(a)
 local s=#a.quests>0 and (a.missing..' indexed unfinished quests | '..a.active..' active') or 'No indexed quests'
 return s..' | '..#a.sets..' set targets | '..#a.motifs..' motif targets | '..(#a.activities>0 and (#a.activities..' exploration categories') or 'Exploration not scanned')
end
