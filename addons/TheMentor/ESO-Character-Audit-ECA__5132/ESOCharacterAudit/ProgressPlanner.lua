-- Read-only progress projections; live Antiquities adapter, no new SavedVariables.
ESOCharacterAudit = ESOCharacterAudit or {}
local ECA = ESOCharacterAudit
ECA.Progress={}
local P=ECA.Progress
local function text(x) return type(x)=='string' and x:gsub('%^%a+','') or '' end
local function label(x,fallback) local s=text(x);return s~='' and s or fallback end
local function integer(x) return type(x)=='number' and x>=0 and x%1==0 end
local function bool(x) if type(x)=='boolean' then return x end end
local function count(rows) local c={known=0,missing=0,unknown=0}; for _,x in ipairs(rows) do local k=x.unlocked==true and 'known' or x.unlocked==false and 'missing' or 'unknown';c[k]=c[k]+1 end;return c end
local function sortName(a,b) return a.name<b.name end
-- Antiquity set IDs are NOT equipment set IDs. Resolve via the actual reward link.
-- Session-only index: no copied library catalog and no SavedVariables duplication.
local function positive(v) return integer(v) and v>0 end
local function api(name,...) if type(P.ReadAntiquity)=='function' then return P.ReadAntiquity(name,...) end end
local function library(name,...) local l=LibLeadDrop;local f=type(l)=='table' and l[name];if type(f)~='function' then return nil end;local ok,v=pcall(f,...);if ok then return v end; if ECA.ReportReadFailure then ECA.ReportReadFailure("LibLeadDrop."..name,v) end end
local function available() return api('IsUnitInCombat','player')==false end
local index
local function catalog()
 if index then return index end
 if not available() then return nil end
 local result,seen,sets={}, {}, {};local last=nil
 for i=1,10000 do
  local id,valid=api('GetNextAntiquityId',last)
  if valid~=true then return nil end
  if id==nil or id==0 then if last==nil then return nil end;index=result;return index end
  if not positive(id) or seen[id] then return nil end
  seen[id]=true;last=id
  local aid,ok=api('GetAntiquitySetId',id);if ok~=true then return nil end
  if positive(aid) and not sets[aid] then
   sets[aid]=true
   local reward=api('GetAntiquitySetRewardId',aid)
   if positive(reward) and REWARD_ENTRY_TYPE_ITEM~=nil and api('GetRewardType',reward)==REWARD_ENTRY_TYPE_ITEM then
    local link=api('GetItemRewardItemLink',reward,1,0,LINK_STYLE_DEFAULT or 0)
    if type(link)=='string' and link~='' then
     local sid=api('EquipmentSetId',link)
     if positive(sid) then if result[sid]~=nil and result[sid]~=aid then result[sid]=false else result[sid]=aid end end
    end
   end
  end
 end
 return nil -- no partial index if iteration is invalid or capped
end
function P.MythicLeads(equipmentId)
 local out={items={},status='Antiquity mapping unavailable',hintCount=0}
 if not available() then out.status='Live Antiquities unavailable or paused in combat';return out end
 local idx=catalog();local aid=idx and idx[equipmentId]
 if not positive(aid) then return out end
 out.antiquitySetId=aid
 local ids=library('getAntiquityIdsForSet',aid);local libSeen={}
 if type(ids)=='table' then for _,id in ipairs(ids) do if positive(id) then libSeen[id]=true end end end
 local total=api('GetNumAntiquitySetAntiquities',aid)
 if not positive(total) or total>100 then out.status='Native set members unavailable';return out end
 local seen={}
 for i=1,total do
  local id=api('GetAntiquitySetAntiquityId',aid,i)
  if positive(id) and not seen[id] and api('GetAntiquitySetId',id)==aid then
   seen[id]=true
   local have=bool(api('DoesAntiquityHaveLead',id));local requireLead=bool(api('DoesAntiquityRequireLead',id))
   local timeLeft=have==true and api('GetAntiquityLeadTimeRemainingSeconds',id) or nil
   local recovered=api('GetNumAntiquitiesRecovered',id);local digs=api('GetNumAntiquityDigSites',id)
   local zone=api('GetAntiquityZoneId',id);local zoneName=positive(zone) and api('GetZoneNameById',zone) or nil
   local hint=library('getLeadDropHint',id);local source=library('getLeadDropHintLink',id)
   if type(hint)~='string' or hint=='' then hint=nil else out.hintCount=out.hintCount+1 end
   if type(source)~='string' then source=nil end
   local state=have==true and 'Lead held' or have==false and (requireLead==false and 'No lead required' or requireLead==true and 'No active lead' or 'Lead requirement unknown') or 'Lead status unknown'
   if positive(digs) then state=state..' | Dig sites: '..digs end
   out.items[#out.items+1]={id=id,name=label(api('GetAntiquityName',id),'Antiquity '..id),state=state,have=have,remaining=integer(timeLeft) and timeLeft or nil,recovered=integer(recovered) and recovered or nil,zone=label(zoneName,'Unknown'),hint=hint,source=source,libraryMember=libSeen[id]==true}
  end
 end
 out.status=#out.items==total and 'Native set members verified' or 'Partial native set members'
 out.expected=total
 return out
end
function P.Mythics(r)
 local out={items={},guideCount=0};local seen={}
 local idx=catalog()
 for _,s in ipairs((r.stickerBook or {}).sets or {}) do
  local a=ECA.Guide.SetSource(s);local id=s.id
  if a.kind=='Mythic' and id~=nil and not seen[id] then
   seen[id]=true;local name=label(s.name,'Set '..tostring(id));local c=count(s.pieces or {});local known
   if c.missing>0 then known=false elseif c.known>0 and c.unknown==0 then known=true end
   local aid=idx and idx[id];if positive(aid) then out.guideCount=out.guideCount+1 end
   out.items[#out.items+1]={id=id,name=name,unlocked=known,set=s,counts=c,antiquitySetId=positive(aid) and aid or nil}
  end
 end
 table.sort(out.items,sortName);out.counts=count(out.items);return out
end
-- USPF 7.5.4 runtime schema (not a public API). Read only; never invoke its GUI or refresh.
local skillCategories={{'ZQTot','Zone quest rewards','zones','ZQ'},{'GDTot','Group / solo dungeon quest rewards','GD','GD'},{'PDTot','Public dungeon group events','PD','PD'},{'SSTot','Skyshard skill points'},{'Level','Level rewards'},{'MainQ','Main story quests','MQ'},{'PvPRank','Alliance War rank'},{'MaelAr','Maelstrom Arena'},{'EndlArch','Infinite Archive quest','EA'},{'FolDis','Folium Discognitum'},{'tutorial','Tutorial reward'}}
local function skillRead(name,...) if type(P.ReadSkill)=='function' then return P.ReadSkill(name,...) end end
local function validCount(v,total) return integer(v) and integer(total) and v<=total and total<=10000 end
function P.SkillSources(r)
 local out={status='USPF unavailable or not initialized',categories={},by={}}
 local u=USPF;local data=type(u)=='table' and u.data;local sv=type(u)=='table' and u.sVar;local tots=type(u)=='table' and u.ptsTots
 if type(data)~='table' or type(sv)~='table' or type(sv.ptsData)~='table' or type(tots)~='table' then return out end
 local cid=skillRead('GetCurrentCharacterId');if cid==nil or r.characterId==nil or tostring(cid)~=tostring(r.characterId) then out.status='USPF character identity unavailable or differs';return out end
 local pts=sv.ptsData[cid];if type(pts)~='table' then out.status='USPF has no data for current character';return out end
 if not integer(pts.Unassigned) or not validCount(pts.Tot,tots.Tot) or not validCount(pts.GenTot,tots.GenTot) then out.status='USPF schema or totals invalid';return out end
 local sum,total=0,0
 for _,spec in ipairs(skillCategories) do
  local k=spec[1];local maximum=k=='tutorial' and 1 or tots[k];local earned=pts[k]
  if not validCount(earned,maximum) then out.status='USPF category invalid: '..k;return out end
  sum=sum+earned;total=total+maximum
 end
 if sum~=pts.Tot or total~=tots.Tot or sum-pts.ZQTot-pts.GDTot-pts.PDTot-pts.SSTot~=pts.GenTot or total-tots.ZQTot-tots.GDTot-tots.PDTot-tots.SSTot~=tots.GenTot then out.status='USPF totals not reconciled; wait for its refresh';return out end
 out.status='USPF reported character progress';out.earned=sum;out.total=total;out.remaining=total-sum
 for _,spec in ipairs(skillCategories) do
  local k=spec[1];local maximum=k=='tutorial' and 1 or tots[k];local c={key=k,name=spec[2],earned=pts[k],total=maximum,remaining=maximum-pts[k],groups={},caution=(k=='PDTot' or k=='MaelAr') and 'Achievement-based; verify character reward in game' or (k=='FolDis' or k=='tutorial') and 'May use inferred status or manual override' or nil}
  if spec[3] and type(data[spec[3]])=='table' then
   if spec[4] and type(pts[spec[4]])=='table' then
    local groupSum,groupTotal,seen=0,0,{};local valid=true
    for _,g in ipairs(data[spec[3]]) do
     if type(g)~='table' or type(g.key)~='string' or seen[g.key] then valid=false;break end;seen[g.key]=true
     local max=k=='PDTot' and 1 or type(g.quests)=='table' and #g.quests or nil;local e=pts[spec[4]][g.key]
     if not validCount(e,max) then valid=false;break end
     local zones=type(data.ZId)=='table' and data.ZId.ZN;local zid=g.id or type(zones)=='table' and zones[g.key] or nil
     local group={key=g.key,zoneId=positive(zid) and zid or nil,earned=e,total=max,remaining=max-e,questIds=g.quests,achievement=g.achievement}
     if max>0 then c.groups[#c.groups+1]=group end;groupSum=groupSum+e;groupTotal=groupTotal+max
    end
    if not valid or groupSum~=c.earned or groupTotal~=c.total then c.groups={};c.detailStatus='USPF group totals unavailable or inconsistent' end
   elseif not spec[4] then
    if #data[spec[3]]==c.total then c.groups[1]={key=k,earned=c.earned,total=c.total,remaining=c.remaining,questIds=data[spec[3]]} end
   end
  end
  out.categories[#out.categories+1]=c;out.by[k]=c
 end
 return out
end
function P.SkillGroupName(g)
 return g.zoneId and label(skillRead('GetZoneNameById',g.zoneId),'Zone '..g.zoneId) or g.key
end
function P.SkillQuests(r,g)
 local items={};local seen={};local indexed={}
 for _,q in ipairs(ECA.Quests.All(r.questNavigator or {})) do indexed[q.id]=q end
 for _,id in ipairs(type(g.questIds)=='table' and g.questIds or {}) do if positive(id) and not seen[id] then
  seen[id]=true;local q=indexed[id];local completed=skillRead('GetCompletedQuestInfo',id);local known
  if type(completed)=='string' then known=completed~='' end
  items[#items+1]={id=id,name=label(skillRead('GetQuestName',id),q and q.name or 'Quest '..id),known=known,quest=q}
 end end
 return items
end
function P.SkillPoints(r)
 local p=r.profile or {};local out={available=integer(p.availableSkillPoints) and p.availableSkillPoints or nil,zones={},remaining=0,reported=0,done=0,total=0,unverified=0};local seen={}
 for _,z in ipairs((r.zoneExplorer or {}).zones or {}) do
  for _,a in ipairs(z.activities or {}) do
   if a.name=='Skyshards' then
    if integer(z.id) and z.id>0 and not seen[z.id] and integer(a.done) and integer(a.total) and a.total>0 and a.done<=a.total then
     seen[z.id]=true;local v={id=z.id,name=label(z.name,'Zone '..z.id),done=a.done,total=a.total,remaining=a.total-a.done,type=a.type};out.zones[#out.zones+1]=v;out.remaining=out.remaining+v.remaining;out.done=out.done+a.done;out.total=out.total+a.total;out.reported=out.reported+1
    else out.unverified=out.unverified+1 end
   end
  end
 end
 out.wholeGroups=math.floor(out.remaining/3);out.extra=out.remaining%3
 table.sort(out.zones,function(a,b) if a.remaining~=b.remaining then return a.remaining>b.remaining end;return sortName(a,b) end)
 return out
end
local slots={{'SCRIBING_SLOT_PRIMARY','Focus'},{'SCRIBING_SLOT_SECONDARY','Signature'},{'SCRIBING_SLOT_TERTIARY','Affix'}}
function P.Scribing(r)
 local s=r.scribing or {};local out={enabled=bool(s.enabled),abilities={},scripts={},bySlot={}};local by,seen={},{}
 for _,v in ipairs(slots) do out.bySlot[v[1]]={} end
 for _,a in ipairs(s.abilities or {}) do
  if a.id~=nil and not seen[a.id] then seen[a.id]=true;out.abilities[#out.abilities+1]={id=a.id,name=label(a.name,'Grimoire '..tostring(a.id)),unlocked=bool(a.unlocked),scribed=bool(a.scribed),itemId=a.itemId,raw=a} end
  for _,sl in ipairs(slots) do for _,x in ipairs((a.scripts or {})[sl[1]] or {}) do
   if x.id~=nil then local k=tostring(x.id);local item=by[k];local v=bool(x.unlocked)
    if not item then item={id=x.id,name=label(x.name,'Script '..k),unlocked=v,itemId=x.itemId,slots={},abilities={},abilitySeen={}};by[k]=item;out.scripts[#out.scripts+1]=item
    else
     if item.unlocked~=v then item.unlocked=nil end
     if item.itemId~=x.itemId then item.itemId=nil end
    end
    if not item.slots[sl[1]] then item.slots[sl[1]]=true;out.bySlot[sl[1]][#out.bySlot[sl[1]]+1]=item end
    if a.id~=nil and not item.abilitySeen[a.id] then item.abilitySeen[a.id]=true;item.abilities[#item.abilities+1]=label(a.name,'Grimoire '..tostring(a.id)) end
   end
  end end
 end
 table.sort(out.abilities,sortName);table.sort(out.scripts,sortName);for _,v in ipairs(slots) do table.sort(out.bySlot[v[1]],sortName) end
 -- An ambiguous reverse mapping is never used as a storage recommendation.
 local ids,conflicts={},{}
 for _,list in ipairs({out.abilities,out.scripts}) do for _,v in ipairs(list) do
  if type(v.itemId)=='number' and v.itemId>0 and v.itemId%1==0 then
   if ids[v.itemId] then conflicts[v.itemId]=true else ids[v.itemId]=v end
  else v.itemId=nil end
 end end
 out.mappedItems={}
 for _,list in ipairs({out.abilities,out.scripts}) do for _,v in ipairs(list) do
  if conflicts[v.itemId] then v.itemId=nil end
  v.loc,v.shared={},{}
  if v.itemId then out.mappedItems[v.itemId]=true;v.loc,v.shared=ECA.Storage.Locations(r,v.itemId) end
 end end
 out.grimoireCounts=count(out.abilities);out.scriptCounts=count(out.scripts);return out
end
P.Slots=slots;P.Count=count
function P.ScriptHint(slot)
 if slot=='SCRIBING_SLOT_PRIMARY' then return 'Possible: delve dailies, Mages Guild dailies, PvP Rewards for the Worthy.' end
 if slot=='SCRIBING_SLOT_SECONDARY' then return 'Possible: world boss dailies, Cyrodiil dailies, Fighters Guild dailies.' end
 if slot=='SCRIBING_SLOT_TERTIARY' then return 'Possible: world event dailies, Imperial City dailies, Undaunted dailies.' end
 return 'Specific source unverified.'
end

-- V8.0.15: exact research identity via the existing LCK public mapping.
local function researchKey(c,l,t) return tostring(c)..':'..tostring(l)..':'..tostring(t) end
function P.ScanResearchLinks(index,read,tick)
 local out={};local seen={}
 for _,x in ipairs(index.all or {}) do
  if x.link and not seen[x.link] and x.location.category~='craft' then
   seen[x.link]=true
   local c,l,t=read('GetSmithingResearchFromItemLink',x.link)
   if positive(c) and positive(l) and positive(t) then out[x.link]={c,l,t} end
   tick()
  end
 end
 return out
end
local researchSnapshot,researchIndex
function P.ResearchMatches(r,c,l,t)
 if researchSnapshot~=r then
  researchSnapshot=r;researchIndex={}
  local S=ECA.Storage
  for _,x in ipairs(S.Build(r).all) do
   local a=x.link and (r.researchLinks or {})[x.link];local p=x.location
   if a and not p.key:match(':worn$') and not ECA.Presentation.IsEquipped(p.name) and p.category~='craft' then
    local key=researchKey(a[1],a[2],a[3]);local b=researchIndex[key] or {own={},shared={},items={}};researchIndex[key]=b
    local lab=S.Label(p);local dest=(p.category=='guild' or p.category=='unknown') and b.shared or b.own
    local found=false;for _,v in ipairs(dest) do if v==lab then found=true;break end end;if not found then dest[#dest+1]=lab end
    b.items[#b.items+1]=(x.name or 'Item')..' | '..lab
   end
  end
  for _,b in pairs(researchIndex) do table.sort(b.own);table.sort(b.shared);table.sort(b.items) end
 end
 return researchIndex[researchKey(c,l,t)] or {own={},shared={},items={}}
end
-- Native collectible combinations, no third-party catalogue. A fragment's reference is a combination ID, not a reward ID.
function P.Combinations(snapshot,read,tick,fragmentType)
 local out={items={},status='unavailable'};if fragmentType==nil then return out end;out.status='no fragments reported'
 local seen={};local function scan(items)
  for _,p in ipairs(items or {}) do
   if p.type==fragmentType and positive(p.id) then
    local id=read('GetCollectibleReferenceId',p.id)
    if positive(id) and not seen[id] then
     seen[id]=true
     local nc=read('GetCombinationNumCollectibleComponents',id);local nr=read('GetCombinationNumUnlockedCollectibles',id)
     if positive(nc) and nc<=100 and positive(nr) and nr<=100 then
      local b={id=id,components={},rewards={},complete=true};local componentSeen,rewardSeen={},{}
      local function part(dest,idx,method,ids)
       local cid=read(method,id,idx)
       if not positive(cid) or ids[cid] then b.complete=false;return end;ids[cid]=true
       local name,_,_,_,unlocked=read('GetCollectibleInfo',cid)
       if type(name)~='string' or name=='' or type(unlocked)~='boolean' then b.complete=false end
       dest[#dest+1]={id=cid,name=label(name,'Collectible '..cid),unlocked=bool(unlocked)}
      end
      for i=1,nc do part(b.components,i,'GetCombinationCollectibleComponentId',componentSeen);tick() end
      for i=1,nr do part(b.rewards,i,'GetCombinationUnlockedCollectibleId',rewardSeen);tick() end
      out.items[#out.items+1]=b
     else out.status='partial' end
    elseif not positive(id) then out.status='partial' end
   end
  end
 end
 for _,c in ipairs(snapshot.categories or {}) do scan(c.items);for _,s in ipairs(c.subcategories or {}) do scan(s.items) end end
 if #out.items>0 then if out.status~='partial' then out.status='indexed' end;for _,b in ipairs(out.items) do if not b.complete then out.status='partial' end end end
 table.sort(out.items,function(a,b)return a.id<b.id end);return out
end
