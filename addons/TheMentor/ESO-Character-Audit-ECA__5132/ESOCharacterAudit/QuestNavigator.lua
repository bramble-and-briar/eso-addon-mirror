-- V7.2: bounded, user-requested quest index. Only documented library fields.
ESOCharacterAudit = ESOCharacterAudit or {}
local ECA = ESOCharacterAudit
ECA.Quests={}
local Q=ECA.Quests
local function validId(x) return type(x)=='number' and x>0 and x%1==0 end
local function coord(x) return type(x)=='number' and x>=0 and x<=1 end
local function txt(s) return type(s)=='string' and s~='' and s:gsub('%^%a+','') or nil end
local function sort(t) table.sort(t,function(a,b) if a.name==b.name then return (a.id or 0)<(b.id or 0) end; return a.name<b.name end) end
local guide={
 ['halt the harrowstorms']={where='Western Skyrim / Solitude, near the wayshrine',who='Swordthane Jylta',requires='Access to Greymoor. Check Soldiers of Fortune and Glory if locked.',reward='Skyrim Daily Reward Coffer; possible Greymoor motif chapter.',task='Disrupt the Harrowstorms specified in the journal and return to Jylta.',kind='Daily',source='ESO Hub Western Skyrim Dailies; Tianlein Greymoor Dailies'},
}
-- Verified Western Skyrim daily routes; exact objectives from journal take precedence.
local dailyRoutes={
 {'Dwemer Disassembly','The Scraps','Tinzen','Use the quest apparatus on Dwemer constructs and recover the Heartcog.'},
 {'Precious Bark','Shadowgreen','Tinzen','Collect spriggan bark.'},
 {'The Preservation of Life','Dragonhome','Tinzen','Collect preserved organs.'},
 {'The Strength of Giants','Frozen Coast','Tinzen','Collect snowberries; avoid the freezing water.'},
 {'Spiritual Release','Midnight Barrow','Tinzen','Break the urns and observe the released spirits.'},
 {'A Trail Gone Cold','Chillwind Depths','Tinzen','Search for tribal artifacts.'},
 {'Circle of Cheaters','Circle of Champions','Hidaver','Defeat Skreg and collect evidence.'},
 {'Feasting in the Dark','Vampire Feeding Grounds','Hidaver','Clear the vampires and cleanse their victims.'},
 {'Lost Along the Shore',"Ysmgar's Beach",'Hidaver','Defeat Ysmgar and retrieve scouting reports.'},
 {'Moonlight Kidnapping',"Hordrek's Hunting Grounds",'Hidaver','Defeat the werewolves and feed the stolen goats.'},
 {'Mother of Shadows',"Shademother's Haven",'Hidaver','Defeat the Shademother and cleanse corruption pools.'},
 {'Problem Growth','Colossus Charging Station','Hidaver','Destroy the colossus and nearby Dwemer scrap.'},
}
for _,v in ipairs(dailyRoutes) do guide[v[1]:lower()]={where='Solitude, south of the wayshrine; objective: '..v[2],who=v[3],task=v[4],requires='Greymoor access. If locked, check Soldiers of Fortune and Glory; guides disagree whether it is mandatory.',reward='Skyrim Daily Reward Coffer; possible Blackreach Vanguard chapter.',kind='Daily',source='ESO Hub Western Skyrim Dailies; BenevolentBowd Western Skyrim Dailies'} end
function Q.Guide(q) return guide[(q.name or ''):lower()] end
function Q.TextureKey(value)
 if type(value)~='string' then return nil end
 return value:lower():gsub('\\','/'):gsub('^/',''):gsub('^esoui/art/maps/',''):gsub('^art/maps/',''):gsub('%.dds$','')
end
-- Map-scoped coordinates from the upstream library; do not mutate its pin tables.
local function validPair(x,y) return coord(x) and coord(y) and not (x==0 and y==0) end
local function finite(x) return type(x)=='number' and x==x and x~=math.huge and x~=-math.huge end
local function globalPair(x,y) return finite(x) and finite(y) and x~=-10 and y~=-10 and not (x==0 and y==0) end
function Q.PinPosition(pin,ix,mapId,mapKey,externalCall)
 local x,y=pin[ix.local_x],pin[ix.local_y]
 local gx,gy=validId(ix.global_x) and pin[ix.global_x],validId(ix.global_y) and pin[ix.global_y]
 local hasGlobal=globalPair(gx,gy)
 -- Never convert using the map of a different quest. No map changes during a scan.
 if mapId and hasGlobal then
  local p=externalCall('GPS.Local',gx,gy,mapId,mapKey)
  if type(p)=='table' and validPair(p[1],p[2]) then return p[1],p[2],'global-to-local',hasGlobal end
 end
 if validPair(x,y) then return x,y,'catalog-local',hasGlobal end
 return nil,nil,'unavailable',hasGlobal
end
-- Live pin view follows the displayed map texture, not the global texture-to-ID index.
function Q.CurrentPins(mapId,mapKey,pins,ix,read,externalCall)
 if not validId(mapId) or type(mapKey)~='string' or type(pins)~='table' or type(ix)~='table' or not validId(ix.quest_id) or not validId(ix.local_x) or not validId(ix.local_y) then return nil end
 local out,seen,meta={}, {}, {}; local count=0
 for _,pin in pairs(pins) do
  count=count+1; if count>5000 or #out>=1000 then break end
  if type(pin)=='table' and validId(pin[ix.quest_id]) then
   local id=pin[ix.quest_id]; local info=meta[id]
   if not info then
    local done=read('HasCompletedQuest',id); local name=txt(read('GetQuestName',id))
    info={name=name,missing=done==false and name~=nil};meta[id]=info
   end
   if info.missing then
    local x,y,source=Q.PinPosition(pin,ix,mapId,mapKey,externalCall)
    if validPair(x,y) then
     local k=table.concat({id,x,y},':')
     if not seen[k] then seen[k]=true;out[#out+1]={id=id,name=info.name,x=x,y=y,coordinateSource=source} end
    end
   end
  end
 end
 return out
end
-- LibQuestData 2.79 exposes map texture keys through global catalog functions.
-- No map navigation, no calls to UpdatePins, no mutation of the library.
function Q.ScanAll(journal,call,tick,externalCall,selectedKey,selectedId)
 local out={journal=journal or {},items={},maps={},source=selectedKey and 'LibQuestData_GetZoneQuests' or 'LibQuestData_GetAllZones',scope='global',status='unavailable',coverage={maps=0,unresolvedMaps=0,invalidPins=0,pins=0,unsupportedKeys=0}}
 local lib,lmd=LibQuestData,LibMapData; local cov=out.coverage
 if type(lib)~='table' then out.reason='LibQuestData not available.'; return out end
 local ix=lib.quest_map_pin_index
 local data
 if selectedKey then local pins=externalCall('LQD.ZoneQuests',selectedKey); if type(pins)=='table' then data={[selectedKey]=pins} end else data=externalCall('LQD.AllZones') end
 cov.libraryVersion=tostring(lib.libVersion or 'unknown'); cov.catalogType=type(data); cov.globalCoordinateRecords=0;cov.missingLocalWithGlobal=0;cov.gpsRecovered=0;cov.gpsConverted=0;cov.missingCoordinates=0;cov.savedLocations=0;cov.duplicateOrCappedLocations=0
 if type(data)~='table' or type(ix)~='table' or not validId(ix.quest_id) or not validId(ix.local_x) or not validId(ix.local_y) or not validId(ix.quest_giver) then out.reason='LibQuestData catalog function unavailable or returned unsupported data.'; return out end
 local lang=call('GetCVar','language.2'); if type(lang)~='string' or lang=='' then lang='en' end
 local active,meta,givers={}, {}, {}; for _,q in ipairs(out.journal) do if validId(q.id) then active[q.id]=q end end
 local total,unique,limit=0,0,false
 local native={};local tried={};cov.mapResolution={};cov.nativeResolved=0;cov.ambiguousWithOptions=0
 local function addNative(id)
  if not validId(id) or tried[id] then return end;tried[id]=true
  local tex=Q.TextureKey(call('GetMapTileTextureForMapId',id,1));if tex and tex~='' then native[tex]=native[tex] or {};native[tex][id]=true end;tick()
 end
 -- Optional reader only in the actual game runner; existing library resolution remains fallback.
 local nativeAvailable=type(GetMapTileTextureForMapId)=='function'
 if nativeAvailable and not selectedId then
  local n=call('GetNumMaps');if type(n)=='number' and n>=0 and n<=5000 then for i=1,n do addNative(call('GetMapIdByIndex',i)) end end
  addNative(call('GetCurrentMapId'))
  local maximum=type(lmd)=='table' and lmd.MAX_NUM_MAPIDS
  if type(maximum)=='number' and maximum%1==0 and maximum>0 and maximum<=5000 then
   cov.nativeRange=maximum;for i=1,maximum do local name=call('GetMapNameById',i);if type(name)=='string' and name~='' then addNative(i) end;tick() end
  end
 end
 for key,pins in pairs(data) do
  tick(); cov.maps=cov.maps+1
  if cov.maps>5000 then limit=true; break end
  -- Only known texture-key schema; numeric keys might be map IDs OR zone indices.
  if type(key)=='string' and key:match('^[%w_%-]+/[%w_/%-]+$') and type(pins)=='table' then
   local ids=selectedId and {selectedId} or externalCall('LMD.MapIdsByTexture',key); local id,count=nil,0; local seenId={}
   if type(ids)=='table' then for _,v in pairs(ids) do if validId(v) and not seenId[v] then count=count+1; id=v; seenId[v]=true end end end
   local how=selectedId and 'current-map' or 'library';local idsForAudit={};local alternatives={};local originalCount=count
   if not selectedId and nativeAvailable and count~=1 then
    local candidates={};for v in pairs(seenId) do addNative(v);candidates[v]=true end
    local matches=native[Q.TextureKey(key)] or {};local n=0;local chosen
    for v in pairs(matches) do n=n+1;chosen=v;candidates[v]=true end
    -- One proven texture is safe only when the library did not supply multiple alternatives.
    if n==1 and originalCount<=1 then id=chosen;count=1;how='native-texture';cov.nativeResolved=cov.nativeResolved+1
    else
     for v in pairs(matches) do alternatives[#alternatives+1]={id=v,name=txt(call('GetMapNameById',v)) or ('Map '..v)} end
     table.sort(alternatives,function(a,b)return a.id<b.id end)
     if #alternatives>0 then cov.ambiguousWithOptions=cov.ambiguousWithOptions+1 end
    end
    for v in pairs(candidates) do idsForAudit[#idsForAudit+1]=v end;table.sort(idsForAudit)
   else for v in pairs(seenId) do idsForAudit[#idsForAudit+1]=v end;table.sort(idsForAudit) end
   if count~=1 then id=nil; cov.unresolvedMaps=cov.unresolvedMaps+1;how=#alternatives>0 and 'ambiguous-verified-textures' or 'unresolved' end
   cov.mapResolution[key]={mapId=id,method=how,candidates=idsForAudit,libraryCount=originalCount,verifiedOptions=alternatives}
   local name=id and txt(call('GetMapNameById',id)) or nil
   local m={mapId=id,mapKey=key,mapName=name or (#alternatives>0 and alternatives[1].name..' (map variant)' or ('Map texture: '..key)),items={},source=out.source,status='indexed',resolution=how}
   local by,seen={},{}
   for _,pin in pairs(pins) do
    tick(); total=total+1; if total>150000 then limit=true; break end
    if type(pin)=='table' and validId(pin[ix.quest_id]) then
     local qid=pin[ix.quest_id]; local base=meta[qid]
     if not base then
      local a=active[qid]; local completed=call('HasCompletedQuest',qid); local zid=call('GetQuestZoneId',qid)
      base={id=qid,name=(a and txt(a.name)) or txt(call('GetQuestName',qid)) or txt(externalCall('LQD.Name',qid,lang)) or ('Quest '..qid),zone=validId(zid) and txt(call('GetZoneNameById',zid)) or nil,completedBefore=completed,active=a~=nil}
      base.status=a and (a.completed==true and 'TURN IN' or 'ACTIVE') or completed==true and 'COMPLETED BEFORE' or completed==false and 'NOT COMPLETED' or 'UNKNOWN'; meta[qid]=base; unique=unique+1
     end
     local q=by[qid]; if not q then q={}; for k,v in pairs(base) do q[k]=v end; q.locations={}; by[qid]=q; seen[qid]={}; m.items[#m.items+1]=q end
     local gid=pin[ix.quest_giver]
     local x,y,coordinateSource,hasGlobal=Q.PinPosition(pin,ix,selectedId,key,externalCall)
     local gx,gy=validId(ix.global_x) and pin[ix.global_x],validId(ix.global_y) and pin[ix.global_y]
     if hasGlobal then cov.globalCoordinateRecords=cov.globalCoordinateRecords+1; if not validPair(pin[ix.local_x],pin[ix.local_y]) then cov.missingLocalWithGlobal=cov.missingLocalWithGlobal+1 end end
     local sig=table.concat({tostring(gid),tostring(x),tostring(y),hasGlobal and tostring(gx) or '',hasGlobal and tostring(gy) or ''},':')
     if not seen[qid][sig] and #q.locations<30 then
      seen[qid][sig]=true; local giver
      if validId(gid) then if givers[gid]==nil then givers[gid]=txt(externalCall('LQD.Giver',gid,lang)) or false end; giver=givers[gid] or nil end
      local has=validPair(x,y)
      cov.savedLocations=cov.savedLocations+1; if not has then cov.missingCoordinates=cov.missingCoordinates+1 end
      if coordinateSource=='global-to-local' then cov.gpsConverted=cov.gpsConverted+1; if not validPair(pin[ix.local_x],pin[ix.local_y]) then cov.gpsRecovered=cov.gpsRecovered+1 end end
      q.locations[#q.locations+1]={giver=giver,giverId=gid,mapId=id,mapKey=key,mapName=m.mapName,x=has and x or nil,y=has and y or nil, coordinateSource=coordinateSource,globalX=hasGlobal and gx or nil,globalY=hasGlobal and gy or nil, alternatives=#alternatives>0 and alternatives or nil, verifyTexture=true}
     else cov.duplicateOrCappedLocations=cov.duplicateOrCappedLocations+1 end
    else cov.invalidPins=cov.invalidPins+1 end
   end
   if #m.items>0 then sort(m.items); out.maps['texture:'..key]=m end
   if limit then break end
  else cov.unsupportedKeys=cov.unsupportedKeys+1 end
 end
 cov.pins=math.min(total,150000); cov.uniqueQuests=unique; cov.indexedMaps=0; for _ in pairs(out.maps) do cov.indexedMaps=cov.indexedMaps+1 end
 if unique==0 then out.reason='No supported quest location records. Global source schema may have changed.'; return out end
 out.status=(limit or cov.unsupportedKeys>0 or cov.invalidPins>0 or cov.unresolvedMaps>0 or cov.missingCoordinates>0) and 'partial' or 'indexed'
 out.reason=string.format('%d unique quests | %d maps | %d unresolved maps | %d unsupported keys | %d invalid pins%s',unique,cov.indexedMaps,cov.unresolvedMaps,cov.unsupportedKeys,cov.invalidPins,limit and ' | safety limit reached' or '')
 out.reason=out.reason..string.format(' | %d missing coordinates | %d GPS-converted | %d recovered | %d missing local with global',cov.missingCoordinates,cov.gpsConverted,cov.gpsRecovered,cov.missingLocalWithGlobal)
 return out
end
-- Selected-map fallback uses LibMapData's documented texture field, not transient pins.
function Q.Scan(journal,call,tick,externalCall)
 local out={journal=journal or {},items={},source='LibQuestData_GetZoneQuests',status='unavailable'}
 local lmd=LibMapData; local id=call('GetCurrentMapId')
 if type(lmd)~='table' or not validId(id) or lmd.mapId~=id or type(lmd.mapTexture)~='string' or lmd.mapTexture=='' then out.reason='Map context / texture not ready; use global scan or retry.'; return out end
 local key=lmd.mapTexture; local global=Q.ScanAll(journal,call,tick,externalCall,key,id)
 out.mapId=id; out.mapName=txt(call('GetMapNameById',id)) or txt(lmd.mapName) or key
 if call('GetCurrentMapId')~=id or lmd.mapId~=id or lmd.mapTexture~=key then out.reason='Map changed while scanning; retry.'; return out end
 local m=global.maps['texture:'..key]; if not m then out.reason=global.reason; return out end
 m.journal=journal or {}; m.status=global.status; m.reason=global.reason; m.examined=global.coverage.pins; m.invalid=global.coverage.invalidPins; m.coverage=global.coverage; return m
end
-- Live journal overlay: no claim that an abandoned quest is available again.
function Q.Resolve(q,c)
 local v={}; for k,x in pairs(q) do v[k]=x end
 if not validId(q.id) or not c or not c.journal then return v end
 for _,a in ipairs(c.journal) do if a.id==q.id then v.journal=a; v.active=true; v.status=a.completed==true and 'TURN IN' or 'ACTIVE'; return v end end
 v.journal=nil; v.active=false
 local st=(c.statusOverrides or {})[tostring(q.id)]
 if st then v.status=st elseif q.status=='ACTIVE' or q.status=='TURN IN' then v.status='UNKNOWN' end
 return v
end
function Q.All(c,zone)
 local by,items={},{}
 for _,m in pairs(c.maps or {}) do for _,q in ipairs(m.items or {}) do
  if validId(q.id) and (not zone or q.zone==zone) then
   local v=by[q.id]; if not v then v=Q.Resolve(q,c); v.locations={}; by[q.id]=v; items[#items+1]=v end
   local seen={}; for _,a in ipairs(v.locations) do seen[tostring(a.mapId or a.mapKey or a.mapName)..':'..tostring(a.giverId or a.giver)..':'..tostring(a.x)..':'..tostring(a.y)..(not a.x and (':'..tostring(a.globalX)..':'..tostring(a.globalY)) or '')]=true end
   for _,a in ipairs(q.locations or {}) do local key=tostring(a.mapId or a.mapKey or a.mapName)..':'..tostring(a.giverId or a.giver)..':'..tostring(a.x)..':'..tostring(a.y)..(not a.x and (':'..tostring(a.globalX)..':'..tostring(a.globalY)) or ''); if not seen[key] and #v.locations<100 then seen[key]=true; v.locations[#v.locations+1]=a end end
  end
 end end
 sort(items); return items
end
function Q.Status(q) return q.status or (q.completed==true and 'TURN IN' or 'ACTIVE') end
function Q.Color(q) local s=Q.Status(q); return (s=='ACTIVE' or s=='TURN IN') and 'blue' or s=='COMPLETED BEFORE' and 'green' or s=='NOT COMPLETED' and 'amber' or 'muted' end
function Q.Summary(q)
 local p=(q.locations or {})[1] or {}; return table.concat({q.zone or p.mapName or 'Zone unknown',p.giver or 'NPC unknown',p.x and string.format('%.1f, %.1f',p.x*100,p.y*100) or 'No coordinates'},' | ')
end
function Q.Card(q)
 local a=q.journal or q; local g=Q.Guide(q); local t={}
 local function row(name,detail,location) t[#t+1]={name=name,detail=detail,location=location} end
 row('Status at scan',Q.Status(q)..' | Not completed does not prove availability. Repeatable quests may be offered again.')
 row('Quest ID',tostring(q.id or 'Unknown')); row('Region',q.zone or 'Not reported')
 if a.step and a.step~='' then row('Current objective',a.step) elseif Q.Status(q)=='COMPLETED BEFORE' then row('What to do','Already completed at least once; check whether repeatable before returning.') elseif Q.Status(q)=='ACTIVE' or Q.Status(q)=='TURN IN' then row('What to do','Use the current quest journal; the indexed starting NPC may not be the current objective.') elseif g then row('What to do',g.task) else row('What to do','Find the listed quest giver and check eligibility manually.') end
 if g then row('Quest type',g.kind); row('Where to go',g.where); row('Who to talk to',g.who); row('Requirements',g.requires); row('Possible reward',g.reward); row('Guide source',g.source) else row('Prerequisites / chain','Not verified; check dialogue and quest requirements.') end
 if a.repeatType then row('Journal repeat type',a.repeatType) end; if a.questType then row('Journal quest type',a.questType) end
 if #(q.locations or {})>0 then row('Location source','LibQuestData: quest starting pins, not live NPC positions or current objectives.') end
 for i,p in ipairs(q.locations or {}) do
  row('Quest giver '..i,p.giver or 'Unknown NPC'); row('Map / coordinates '..i,(p.mapName or 'Unknown')..(p.x and string.format(' | X %.1f%% / Y %.1f%%',p.x*100,p.y*100) or ' | Coordinates unknown'))
  if p.mapId and p.x and p.y then row('Show on map','Open recorded map and set personal waypoint (replaces existing waypoint).',p) elseif p.x and p.y then
   if #(p.alternatives or {})>0 then
    row('Map variants','Several possible map IDs; choose the appropriate map manually. No automatic selection.')
    for _,v in ipairs(p.alternatives) do row('Choose map '..v.id,v.name..' | Map ID '..v.id..' | Same texture; variant not proven. Confirm in game.',{mapId=v.id,mapKey=p.mapKey,mapName=v.name,x=p.x,y=p.y,verifyTexture=true,giver=p.giver}) end
   else row('Map action','Coordinates available, but map ID not uniquely resolved. No waypoint offered.') end
  end
 end
 for _,v in ipairs(a.rewards or {}) do row('Journal reward',v.name..' x'..tostring(v.amount or '?')) end
 if #(a.rewards or {})==0 and not g then row('Rewards / skill points','Not reported; no reward assumed.') end
 if #(q.locations or {})==0 then row('Map pin','No indexed coordinates. Check catalog coverage or use selected-map scan.') end
 return t
end

-- UI-only helpers: distinguish indexed starting locations from live objectives.
function Q.ValidLocation(p)
 return type(p)=='table' and validId(p.mapId) and coord(p.x) and coord(p.y) and not (p.x==0 and p.y==0)
end
function Q.Locations(q)
 local t={}; for _,p in ipairs(q.locations or {}) do if Q.ValidLocation(p) then t[#t+1]=p end end
 table.sort(t,function(a,b) local x=(a.mapName or '')..(a.giver or ''); local y=(b.mapName or '')..(b.giver or ''); if x~=y then return x<y end; if a.mapId~=b.mapId then return a.mapId<b.mapId end; if a.x~=b.x then return a.x<b.x end; return a.y<b.y end)
 return t
end
function Q.NavigationChoices(q)
 local t=Q.Locations(q);local seen={}
 for _,p in ipairs(t) do seen[table.concat({p.mapId,p.x,p.y,tostring(p.giverId or p.giver)},':')]=true end
 for _,p in ipairs(q.locations or {}) do
  if not p.mapId and coord(p.x) and coord(p.y) and not (p.x==0 and p.y==0) and type(p.mapKey)=='string' then
   for _,v in ipairs(p.alternatives or {}) do if validId(v.id) then
    local k=table.concat({v.id,p.x,p.y,tostring(p.giverId or p.giver)},':')
    if not seen[k] then seen[k]=true;t[#t+1]={mapId=v.id,mapKey=p.mapKey,mapName=v.name,giver=p.giver,giverId=p.giverId,x=p.x,y=p.y,verifyTexture=true,ambiguous=true} end
   end end
  end
 end
 return t
end
function Q.IsActive(q) local s=Q.Status(q); return validId(q.id) and (s=='ACTIVE' or s=='TURN IN') end
function Q.IsSaved(c,q) return validId(q.id) and type((c.myGoals or {})[tostring(q.id)])=='table' end
function Q.ToggleGoal(c,q)
 if not validId(q.id) then return nil end
 c.myGoals=c.myGoals or {}; local id=tostring(q.id)
 if c.myGoals[id] then c.myGoals[id]=nil; return false end
 local count=0; for _ in pairs(c.myGoals) do count=count+1 end; if count>=500 then return nil end
 local g={id=q.id,name=q.name,zone=q.zone,status='UNKNOWN',locations={}}
 for i,p in ipairs(q.locations or {}) do if i>100 then break end; g.locations[i]={mapId=p.mapId,mapKey=p.mapKey,mapName=p.mapName,giver=p.giver,giverId=p.giverId,x=p.x,y=p.y,alternatives=p.alternatives,verifyTexture=p.verifyTexture,coordinateSource=p.coordinateSource,globalX=p.globalX,globalY=p.globalY} end
 c.myGoals[id]=g; return true
end
function Q.Saved(c)
 local index={}; for _,q in ipairs(Q.All(c)) do index[q.id]=q end
 for _,q in ipairs(c.journal or {}) do if validId(q.id) and not index[q.id] then index[q.id]=Q.Resolve(q,c) end end
 local out={}; for _,q in pairs(c.myGoals or {}) do if validId(q.id) then out[#out+1]=index[q.id] or Q.Resolve(q,c) end end; sort(out); return out
end
function Q.MissingPins(c,mapId)
 local out,seen={},{}; if not validId(mapId) then return out end
 for _,m in pairs(c.maps or {}) do if m.mapId==mapId then for _,q in ipairs(m.items or {}) do
  if Q.Status(Q.Resolve(q,c))=='NOT COMPLETED' then for _,p in ipairs(q.locations or {}) do
   if Q.ValidLocation(p) and p.mapId==mapId then local k=tostring(q.id)..':'..p.x..':'..p.y
    if not seen[k] and #out<1000 then seen[k]=true; out[#out+1]={id=q.id,name=q.name,giver=p.giver,x=p.x,y=p.y} end
   end
  end end
 end end end; return out
end
