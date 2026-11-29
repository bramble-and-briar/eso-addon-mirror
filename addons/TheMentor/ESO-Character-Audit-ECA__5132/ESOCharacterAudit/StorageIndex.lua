-- Unified read-only storage view; cached location age is unknown unless separately recorded.
ESOCharacterAudit_Storage={}
local S=ESOCharacterAudit_Storage
local P=ESOCharacterAudit_Presentation
local D=ESOCharacterAudit_State
local function valid(n) return type(n)=='number' and n>0 and n%1==0 end
function S.ItemId(link) return type(link)=='string' and tonumber(link:match('^|H%d*:item:(%d+):')) or nil end
function S.Signature(setId,equip,armor,weapon)
 if not valid(setId) or not valid(equip) or type(armor)~='number' or armor<0 or armor%1~=0 or type(weapon)~='number' or weapon<0 or weapon%1~=0 then return nil end
 return table.concat({setId,equip,armor,weapon},':')
end
-- All calls go through the scanner's existing public-only allowlist.
function S.LinkSignature(api,link)
 if not S.ItemId(link) or api('IsItemLinkSetCollectionPiece',link)~=true then return nil end
 local has,_,_,_,_,id=api('GetItemLinkSetInfo',link,false)
 if has~=true then return nil end
 return S.Signature(id,api('GetItemLinkEquipType',link),api('GetItemLinkArmorType',link),api('GetItemLinkWeaponType',link))
end
function S.EnrichCache(cache,api,tick,previous)
 for serverKey,server in pairs(cache or {}) do if type(server)=='table' then
  local prev=((previous or {})[serverKey] or {}).DBv3 or {}
  for k,e in pairs(server.DBv3 or {}) do if type(e)=='table' then
   local old=prev[k];if type(old)=='table' and (old.itemLink or k)==(e.itemLink or k) and (old.collectionSignatureChecked or old.collectionSignature) then e.collectionSignature=old.collectionSignature else e.collectionSignature=S.LinkSignature(api,e.itemLink or k) end;e.collectionSignatureChecked=true; tick()
  end end
 end end
end
function S.HasCache(c)
 if type(c)~='table' or c.status=='unavailable' or c.status=='cache limited to 10000 records' then return false end
 for _,v in pairs(c) do if type(v)=='table' and type(v.DBv3)=='table' and next(v.DBv3) then return true end end
 return false
end
-- One complete cache per account/world. Character-specific knowledge is never shared.
local function cacheStamp(r) return r.storageCacheTime or D.Time(r) end
local function validCache(r) return D.Valid(r) and r.status=='finished' and S.HasCache(r.iifa) end
function S.SelectCache(r,storage)
 local st=(storage or {}).storage
 local stamp=cacheStamp(r)
 if validCache(st) and (not validCache(r) or cacheStamp(st)>=stamp) then
  local t=cacheStamp(st);local rows
  if st.characterId==r.characterId then rows=st.cachedLearnables end
  if not rows and r.storageCacheTime==t then rows=r.cachedLearnables end
  if r.liveLearnables and r.liveLearnables.cacheStamp==t then rows=r.liveLearnables.rows end
  return st.iifa,t,ESOCharacterAudit_Live.FilterLearnables(rows)
 end
 local rows=r.cachedLearnables;if r.liveLearnables and r.liveLearnables.cacheStamp==stamp then rows=r.liveLearnables.rows end
 return r.iifa,S.HasCache(r.iifa) and stamp or nil,ESOCharacterAudit_Live.FilterLearnables(rows)
end
-- Pure migration: promote the latest complete world-wide snapshot before clearing
-- redundant complete character copies. Partial snapshots are not promoted or erased.
function S.Migrate(world)
 local storage=world.storage or {};world.storage=storage
 local best=validCache(storage.storage) and storage.storage or nil
 for _,r in pairs(world.characters or {}) do
  if validCache(r) and (not best or cacheStamp(r)>cacheStamp(best)) then best=r end
 end
 if not best then return 0 end
 if best~=storage.storage then
  local t=cacheStamp(best)
  storage.storage={schema=6,status='finished',mode='storage',time=t,finished=t,storageCacheTime=t,characterId=best.characterId,iifa=best.iifa,note='Migrated complete account/world cache; observation times unknown.'}
 end
 local removed=0
 for _,r in pairs(world.characters or {}) do
  if validCache(r) and cacheStamp(r)<=cacheStamp(storage.storage) then
   r.storageCacheTime=cacheStamp(r);r.iifa=nil;removed=removed+1
  end
 end
 if removed>0 then world.storageRevision=(world.storageRevision or 0)+1 end
 return removed
end
-- A successful full character scan publishes the cache once, not inside the character.
function S.CommitFullCache(world,report)
 if not validCache(report) then return false end
 local t=cacheStamp(report);local previous=world.storage.storage
 if not validCache(previous) or t>=cacheStamp(previous) then
  world.storage.storage={schema=6,status='finished',mode='storage',time=t,finished=t,storageCacheTime=t,characterId=report.characterId,iifa=report.iifa,note='Imported from Inventory Insight; observation times unknown.'}
 end
 report.storageCacheTime=t;report.iifa=nil
 return true
end
local function classify(bag,place,names,guilds,housing)
 local name=names[place] or names[tostring(place)] or tostring(place)
 if BAG_GUILDBANK~=nil and bag==BAG_GUILDBANK or guilds[place]~=nil or guilds[name]~=nil then return 'guild','Guild bank: '..name,'guild:'..name end
 if BAG_BANK~=nil and bag==BAG_BANK or place=='Bank' then return 'bank','Personal bank','bank' end
 if BAG_SUBSCRIBER_BANK~=nil and bag==BAG_SUBSCRIBER_BANK then return 'bank','ESO Plus bank','subscriber' end
 if BAG_VIRTUAL~=nil and bag==BAG_VIRTUAL or place=='CraftBag' then return 'craft','Craft bag','craft' end
 if BAG_WORN~=nil and bag==BAG_WORN or BAG_BACKPACK~=nil and bag==BAG_BACKPACK then
  local known=names[place] or names[tostring(place)]
  if known then local worn=bag==BAG_WORN;return 'characters',(worn and 'Equipped on '..name or name.."'s backpack"),'char:'..tostring(place)..':'..(worn and 'worn' or 'pack') end
 end
 local label=P.Cached(name,bag):gsub(' %(cached%)$','')
 if label:find('Housing storage',1,true) or label:find('Furniture vault',1,true) then return 'housing',label,'house:'..tostring(bag) end
 if housing[bag]~=nil then return 'housing','Recorded housing storage ('..tostring(place)..')','house:'..tostring(bag) end
 return 'unknown',label,'unknown:'..tostring(place)..':'..tostring(bag)
end
local function direct(r,key)
 local c=tostring(r.characterId or (r.profile or {}).name or r.character or '?');local name=(r.profile or {}).name or r.character or 'Current character'
 if key=='BAG_WORN' then return 'characters','Equipped on '..name,'char:'..c..':worn' end
 if key=='BAG_BACKPACK' then return 'characters',name.."'s backpack",'char:'..c..':pack' end
 if key=='BAG_BANK' then return 'bank','Personal bank','bank' end
 if key=='BAG_SUBSCRIBER_BANK' then return 'bank','ESO Plus bank','subscriber' end
 if key=='BAG_VIRTUAL' then return 'craft','Craft bag','craft' end
 local chest=key:match('^Housing: (%d+)$');if chest then return 'housing',P.Cached('?',tonumber(chest)):gsub(' %(cached%)$',''),'house:'..chest end
 local guild=key:match('^Guild: (.+)$');if guild then return 'guild','Guild bank: '..guild,'guild:'..guild end
 return 'unknown',P.Bag(key),'direct:'..key
end
local function snapshots(cache,tick)
 local out={}
 for _,server in pairs(cache or {}) do if type(server)=='table' then
  for k,e in pairs(server.DBv3 or {}) do if type(e)=='table' then
   for place,l in pairs(e.locations or {}) do if type(l)=='table' and type(l.bagSlot)=='table' then
    local cat,_,id=classify(l.bagID,place,server.CharIdToName or {},server.guildBankInfo or {},server.houseChestSpace or {})
    if cat=='bank' or cat=='guild' or cat=='housing' then
     local a=out[id] or {};out[id]=a;for slot,qty in pairs(l.bagSlot) do a[#a+1]=tostring(slot)..'|'..tostring(e.itemLink or k)..'|'..tostring(qty) end
    end
   end end
   if tick then tick() end
  end end
 end end
 for k,v in pairs(out) do table.sort(v);out[k]=table.concat(v,'\n') end;return out
end
function S.TrackCache(new,old,now,tick)
 if not S.HasCache(new) then return end
 local changes={};for k,v in pairs((old or {}).detectedChanges or {}) do changes[k]=v end
 if S.HasCache(old) then
  local a,b=snapshots(old,tick),snapshots(new,tick)
  for k,v in pairs(a) do if b[k]~=v then changes[k]=now end end
  for k,v in pairs(b) do if a[k]~=v then changes[k]=now end end
 end
 new.detectedChanges=changes
end
S.Categories={{'bank','Personal bank'},{'guild','Guild banks'},{'housing','Housing storage'},{'craft','Craft bag'},{'characters','Characters & equipment'},{'unknown','Unidentified storage'}}
local cachedR,cached
function S.Build(r)
 if cachedR==r and cached then return cached end
 local out={places={},byId={},bySig={},conflicts=0,all={},groups={}}
 for _,v in ipairs(S.Categories) do out.groups[v[1]]={} end
 local function ensure(cat,name,key,source,time)
  local p=out.places[key];if not p then p={category=cat,name=name,key=key,source=source,time=time,slots={},items={},count=0};out.places[key]=p end;return p
 end
 local function put(p,slot,item)
  if slot==nil or not valid(item.qty) then return end
  slot=tostring(slot);local old=p.slots[slot]
  if old==false then return end
  if old then if old.identity~=item.identity or old.qty~=item.qty then p.slots[slot]=false;out.conflicts=out.conflicts+1 end;return end
  p.slots[slot]=item
 end
 -- A direct scan of a location is authoritative over cache, even if the cache was copied later;
 -- copying a cache does not prove its contents were observed more recently.
 local changes=(r.iifa or {}).detectedChanges or {}
 for key,b in pairs(r.bags or {}) do if type(b)=='table' and b.status=='scanned' then
  local cat,name,id=direct(r,key);local observed=b.time or D.Time(r)
  if not (changes[id] and changes[id]>observed and (cat=='bank' or cat=='guild' or cat=='housing')) then
  local p=ensure(cat,name,id,'Direct scan',observed);p.direct=true
  for _,x in ipairs(b.items or {}) do local iid=S.ItemId(x.link) or x.id;put(p,x.slot,{id=iid,name=x.name or 'Unnamed item',qty=x.stack or 1,specializedType=x.specializedType,identity=x.link or tostring(iid),sig=x.collectionPiece==true and S.Signature((x.set or {}).id,x.equipType,x.armorType,x.weaponType) or nil}) end
  else
   local p=ensure(cat,name,id,'Cache changed after previous direct scan; observation unknown',r.storageCacheTime);p.changedAt=changes[id];p.previousObservation=observed
  end
 end end
 for _,server in pairs(r.iifa or {}) do if type(server)=='table' then
  for k,e in pairs(server.DBv3 or {}) do if type(e)=='table' then
   local link=e.itemLink or k;local iid=S.ItemId(link) or tonumber(k)
   for place,l in pairs(e.locations or {}) do if type(l)=='table' and type(l.bagSlot)=='table' then
    local cat,name,id=classify(l.bagID,place,server.CharIdToName or {},server.guildBankInfo or {},server.houseChestSpace or {});local p=ensure(cat,name,id,'Cached; observation time unknown',r.storageCacheTime);if not p.direct then p.changedAt=changes[id] end
    if not p.direct then for slot,qty in pairs(l.bagSlot) do put(p,slot,{id=iid,name=e.itemName or 'Unnamed item',qty=qty,identity=type(link)=='string' and link or tostring(iid),sig=e.collectionSignature}) end end
   end end
  end end
 end end
 local function index(map,key,p) if key then map[key]=map[key] or {};map[key][p.key]=p end end
 for _,p in pairs(out.places) do
  local items={};for _,x in pairs(p.slots) do if x then
   p.count=p.count+1;local a=items[x.identity];if not a then a={name=x.name,id=x.id,link=type(x.identity)=="string" and x.identity:match("^|H") and x.identity or nil,qty=0,slots=0,location=p,specializedType=x.specializedType};items[x.identity]=a end;a.qty=a.qty+x.qty;a.slots=a.slots+1
   index(out.byId,x.id and tostring(x.id),p);index(out.bySig,x.sig,p)
  end end
  for _,x in pairs(items) do p.items[#p.items+1]=x;out.all[#out.all+1]=x end
  out.groups[p.category][#out.groups[p.category]+1]=p
 end
 for _,ps in pairs(out.groups) do table.sort(ps,function(a,b)return a.name<b.name end) end
 cachedR,cached=r,out;return out
end
function S.Label(p) return p.name..(p.category=='guild' and ' (guild; permission unverified)' or p.category=='unknown' and ' (ownership unknown)' or '')..(p.direct and ' (last observed)' or p.changedAt and ' (cache changed; verify)' or ' (cached; age unknown)') end
function S.Locations(r,id,sig)
 local ix=S.Build(r);local found={};for k,p in pairs(ix.byId[tostring(id)] or {}) do found[k]=p end;for k,p in pairs(ix.bySig[sig] or {}) do found[k]=p end
 local own,shared={},{};for _,p in pairs(found) do local a=(p.category=='guild' or p.category=='unknown') and shared or own;a[#a+1]=S.Label(p) end;table.sort(own);table.sort(shared);return own,shared
end
function S.PieceLocations(r,set,p)
 local sig=S.Signature(set.id,p.equipType,p.armorType,p.weaponType);if sig then local count=0;for _,x in ipairs(set.pieces or {}) do if S.Signature(set.id,x.equipType,x.armorType,x.weaponType)==sig then count=count+1 end end;if count~=1 then sig=nil end end
 return S.Locations(r,S.ItemId(p.link),sig)
end
function S.AllLabels(r,id,set,p) local own,shared;if set then own,shared=S.PieceLocations(r,set,p) else own,shared=S.Locations(r,id) end;for _,v in ipairs(shared) do own[#own+1]=v end;return table.concat(own,', ') end
