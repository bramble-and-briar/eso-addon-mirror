-- Saved-snapshot planning with read-only LibTreasure lookups. No transactions or map changes during planning.
ESOCharacterAudit = ESOCharacterAudit or {}
local ECA = ESOCharacterAudit
ECA.Farming={}
local F=ECA.Farming
local Z,Q,S,Guide=ECA.Zones,ECA.Quests,ECA.Shopping,ECA.Guide
local function norm(v) return type(v)=='string' and v:gsub('%^%a+',''):gsub('^%s+',''):gsub('%s+$',''):lower() or '' end
local function settings(r) local t=r.shopping or {}; return S.Settings({budget=t.budget,ceiling=t.ceiling,tolerance=t.tolerance,saved=t.saved or {}}) end
local function add(t,x) t[#t+1]=x end
-- LibTreasure consumer contract verified in LostTreasure source (item ID lookup,
-- map ID + local coordinates). Never copy the catalog or infer coordinates from names.
local Storage=ECA.Storage
local function validId(v) return type(v)=='number' and v>0 and v<math.huge and v%1==0 end
local function coordinate(v) return type(v)=='number' and v==v and v>=0 and v<=1 end
function F.LookupMap(id)
 if type(LibTreasure_GetItemIdData)~='function' then return nil,'LibTreasure unavailable' end
 if not validId(id) then return nil,'Invalid item ID' end
 local ok,p=pcall(LibTreasure_GetItemIdData,id)
 if not ok then if ECA.ReportReadFailure then ECA.ReportReadFailure('LibTreasure_GetItemIdData',p) end; return nil,'LibTreasure lookup failed' end
 if p==nil or p==false then return nil,'Not in LibTreasure' end
 if type(p)~='table' or p.itemId~=id then return nil,'Unrecognized LibTreasure record' end
 if p.pinType~='treasure' and p.pinType~='survey' then return nil,'Not a treasure map or survey' end
 if not validId(p.mapId) or not coordinate(p.x) or not coordinate(p.y) or p.x==0 and p.y==0 then return nil,'Invalid library coordinates',p.pinType end
 return {itemId=id,mapId=p.mapId,x=p.x,y=p.y,kind=p.pinType,source='LibTreasure'}
end
local function candidate(x)
 local t=x.specializedType
 if type(t)=='number' then
  if t==SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP then return 'treasure' end
  if t==SPECIALIZED_ITEMTYPE_TROPHY_SURVEY_REPORT then return 'survey' end
  if type(SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP)=='number' and type(SPECIALIZED_ITEMTYPE_TROPHY_SURVEY_REPORT)=='number' then return nil end
 end
 -- Older snapshots and IIfA entries can lack a specialized type; names only
 -- identify unresolved candidates, never a destination or confirmed coordinates.
 local name=norm(x.name)
 if name:find('treasure map',1,true) then return 'treasure' end
 if name:find(' survey:',1,true) then return 'survey' end
end
local function maps(r,b)
 local by,unknown,verify,lookup,mapNames={},{},{},{},{}
 local has=type(LibTreasure_GetItemIdData)=='function'
 for _,x in ipairs(Storage.Build(r).all) do
  local id=x.id; local p=x.location; local match=validId(id) and lookup[id] or nil
  if not match and has and validId(id) then local loc,reason,kind=F.LookupMap(id);match={loc=loc,reason=reason,kind=kind};lookup[id]=match end
  local loc=match and match.loc;local kind=loc and loc.kind or match and match.kind or candidate(x)
  if kind then
   local row={name=x.name,id=id,link=x.link,qty=x.qty,slots=x.slots,location=Storage.Label(p),kind=kind,waypoint=loc,carried=p.direct==true and p.key=='char:'..tostring(r.characterId or (r.profile or {}).name or r.character or '?')..':pack'}
   if loc then
    local mapName=mapNames[loc.mapId];if mapName==nil then local v=F.ReadMapName and F.ReadMapName(loc.mapId);mapName=type(v)=='string' and v or false;mapNames[loc.mapId]=mapName end
    row.mapName=mapName or ('Map ID '..loc.mapId)
   end
   if p.category=='guild' or p.category=='unknown' then row.reason='Permission / ownership unverified';row.waypoint=nil;add(verify,row)
   elseif not loc then row.reason=match and match.reason or 'LibTreasure unavailable';add(unknown,row)
   else
    local zone=b.by[norm(row.mapName)]
    if zone then by[zone.key]=by[zone.key] or {};add(by[zone.key],row)
    else row.reason='Map not matched to a recorded region';add(unknown,row) end
   end
  end
 end
 local function sort(rows) table.sort(rows,function(a,b) if a.name~=b.name then return a.name<b.name end;return a.location<b.location end) end
 sort(unknown);sort(verify);for _,rows in pairs(by) do sort(rows) end
 return by,unknown,verify,has
end
function F.MapSummary(x)
 local loc=x.waypoint
 return (x.carried and 'Carried' or 'Retrieve / verify first')..' | '..x.location..' | Qty '..tostring(x.qty)..(loc and (' | '..x.mapName..string.format(' | X %.2f%% Y %.2f%%',loc.x*100,loc.y*100)) or '')..(x.reason and (' | '..x.reason) or '')
end
local cachedR,cachedCeiling,cachedTolerance,cachedResult
function F.Build(r)
 local st=settings(r);if cachedR==r and cachedCeiling==st.ceiling and cachedTolerance==st.tolerance then return cachedResult end
 local b=Z.Build(r);local result={zones={},by={},unassigned={}};local mapBy,unassigned,verifyMaps,hasLibrary=maps(r,b); result.unassigned=unassigned;result.verifyMaps=verifyMaps;result.hasMapLibrary=hasLibrary
 for _,a in ipairs(b.zones) do
  local p={zone=a,active={},saved={},quests={},activities={},farm={},buy={},storage={},verify={},maps={},storedMaps={},unknown=a.unknown or 0,seen={}}
  for _,row in ipairs(mapBy[a.key] or {}) do add(row.carried and p.maps or p.storedMaps,row) end
  local c=r.questNavigator or {}
  for _,q in ipairs(a.quests) do
   local status=Q.Status(q)
   if Q.IsActive(q) then add(p.active,q)
   elseif status=='NOT COMPLETED' then if Q.IsSaved(c,q) then add(p.saved,q) else add(p.quests,q) end end
  end
  for _,v in ipairs(a.activities) do if v.total>v.done then add(p.activities,v) end end
  local function group(g)
   local kind=g.kind=='setgroup' and Guide.SetSource(g.group).kind or nil
   local knownSource=kind=='Overland' or kind=='Dungeon' or kind=='Monster' or kind=='Trial' or kind=='Arena' or kind=='Class' or g.kind=='motifgroup' and not g.group.crown
   for _,x in ipairs(g.items or {}) do
    local k=S.Key(x); if k and not p.seen[k] then
     p.seen[k]=true
     local status=S.Recommend(x,st)
     -- Monster shoulders and ambiguous/unsupported acquisition families are not local farm targets.
     local hint=S.Farm(x)
     if S.Owned(x) then add(p.storage,x)
     elseif S.Shared(x) then add(p.verify,x)
     elseif not knownSource or kind=='Monster' and not hint:find('Veteran final boss',1,true) then add(p.verify,x)
     elseif status=='BUY CANDIDATE' or status=='NEAR LIMIT' then add(p.buy,x)
     else add(p.farm,x) end
    end
   end
  end
  for _,g in ipairs(a.sets) do group(g) end;for _,g in ipairs(a.motifs) do group(g) end
  p.breadth=0
  for _,k in ipairs({'active','saved','quests','activities','farm','maps'}) do if #p[k]>0 then p.breadth=p.breadth+1 end end
  result.by[a.key]=p
  if p.breadth>0 or #p.buy+#p.storage+#p.verify+#p.storedMaps>0 then add(result.zones,p) end
 end
 result.rankedCount=0;result.checkCount=0;for _,p in ipairs(result.zones) do if p.breadth>0 then result.rankedCount=result.rankedCount+1 else result.checkCount=result.checkCount+1 end end
 result.current=b.current and result.by[b.current.key] or nil
 table.sort(result.zones,function(a,b)
  -- Explicit priorities, not expected loot, time or profit estimates.
  local as,bs=#a.saved>0,#b.saved>0;if as~=bs then return as end
  local aa,ba=#a.active>0,#b.active>0;if aa~=ba then return aa end
  if a.breadth~=b.breadth then return a.breadth>b.breadth end
  return a.zone.name<b.zone.name
 end)
 cachedR,cachedCeiling,cachedTolerance,cachedResult=r,st.ceiling,st.tolerance,result
 return result
end
function F.Summary(p)
 return (p.access and (Z.AccessLabel(p.access,p.manualAccess)..' | ') or '')..#p.active..' active | '..#p.saved..' saved | '..#p.quests..' quests | '..#p.activities..' activity types | '..#p.farm..' farm | '..#p.maps..' carried map/survey records | '..#p.storedMaps..' stored'
end

-- Access scope combines live ESO DLC gate with manual fallback for unknown status.
F.Categories={{'quests','Quests'},{'sets','Missing set items'},{'motifs','Missing motifs'},{'exploration','Exploration & skyshards'},{'maps','Treasure maps & surveys'}}
F.Modes={{'all','All zones'},{'current','Current recorded zone only'},{'accessible','DLC-unlocked / manually confirmed zones'},{'selected','Selected zones'}}
function F.Settings(st)
 st=type(st)=='table' and st or {}
 if st.mode~='current' and st.mode~='accessible' and st.mode~='selected' then st.mode='all' end
 for _,k in ipairs({'selected','accessible','categories'}) do if type(st[k])~='table' then st[k]={} end end
 for _,v in ipairs(F.Categories) do if type(st.categories[v[1]])~='boolean' then st.categories[v[1]]=true end end
 return st
end
function F.ModeLabel(st)
 for _,v in ipairs(F.Modes) do if v[1]==st.mode then return v[2] end end
 return 'All zones'
end
function F.Change(r,act)
 if type(r.farming)~='table' then return false end
 local st=F.Settings(r.farming)
 if act.field=='mode' then for _,v in ipairs(F.Modes) do if act.value==v[1] then st.mode=v[1];return true end end
 elseif act.field=='categories' then for _,v in ipairs(F.Categories) do if act.value==v[1] then st.categories[v[1]]=not st.categories[v[1]];return true end end
 elseif act.field=='selected' or act.field=='accessible' then
  if Z.Build(r).by[act.value] then st[act.field][act.value]=not st[act.field][act.value] or nil;return true end
 elseif act.field=='reset' then st.mode='all';st.categories={};F.Settings(st);return true end
 return false
end
function F.Filter(r)
 local base=F.Build(r);local st=F.Settings(r.farming);local c=st.categories
 local result={zones={},by={},unassigned={},rankedCount=0,checkCount=0,scopeCount=0,locked={},access={},unknownCount=0}
 result.hasMapLibrary=base.hasMapLibrary;result.verifyMaps={}
 if c.maps and st.mode=='all' then result.unassigned=base.unassigned;result.verifyMaps=base.verifyMaps end
 for k,p in pairs(base.by) do
  local access=Z.Access(p.zone);result.access[k]=access
  local manual=st.accessible[k]==true
  local inScope=st.mode=='all' or st.mode=='current' and base.current==p or st.mode=='selected' and st.selected[k]==true or st.mode=='accessible' and (access=='not_locked' or access=='unknown' and manual)
  if access=='locked' then
   if st.mode=='all' or st.mode=='accessible' or inScope then add(result.locked,p.zone) end
  elseif inScope then
   if access=='unknown' then result.unknownCount=result.unknownCount+1 end
   local q={zone=p.zone,access=access,manualAccess=manual,active=c.quests and p.active or {},saved=c.quests and p.saved or {},quests=c.quests and p.quests or {},activities=c.exploration and p.activities or {},maps=c.maps and p.maps or {},storedMaps=c.maps and p.storedMaps or {},unknown=c.quests and p.unknown or 0,storage={},buy={},farm={},verify={}}
   for _,bucket in ipairs({'storage','buy','farm','verify'}) do for _,x in ipairs(p[bucket]) do if x.kind=='set' and c.sets or x.kind=='motif' and c.motifs then add(q[bucket],x) end end end
   q.breadth=0;for _,b in ipairs({'active','saved','quests','activities','farm','maps'}) do if #q[b]>0 then q.breadth=q.breadth+1 end end
   result.by[k]=q;result.scopeCount=result.scopeCount+1
   if base.current==p then result.current=q end
   if q.breadth>0 then result.rankedCount=result.rankedCount+1;add(result.zones,q) elseif #q.buy+#q.storage+#q.verify+#q.storedMaps>0 then result.checkCount=result.checkCount+1;add(result.zones,q) end
  end
 end
 table.sort(result.zones,function(a,b)
  local as,bs=#a.saved>0,#b.saved>0;if as~=bs then return as end
  local aa,ba=#a.active>0,#b.active>0;if aa~=ba then return aa end
  if a.breadth~=b.breadth then return a.breadth>b.breadth end
  return a.zone.name<b.zone.name
 end)
 table.sort(result.locked,function(a,b) return a.name<b.name end)
 return result
end
