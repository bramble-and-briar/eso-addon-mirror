-- V8.0: snapshot integrity and coverage. Pure functions; no game API calls.
ESOCharacterAudit = ESOCharacterAudit or {}
local ECA = ESOCharacterAudit
ECA.State={}
local D=ECA.State
local function number(v) return type(v)=='number' and v==v and v or 0 end
function D.Time(r) return type(r)=='table' and math.max(number(r.finished),number(r.time)) or 0 end
function D.Valid(r) return type(r)=='table' and r.schema==6 end
function D.KeepPrevious(old,new)
 return D.Valid(old) and old.status=='finished' and new.status~='finished'
end
-- A completed full scan must contain direct bag observations, not unavailable placeholders.
function D.FullBagCoverage(r)
 for _,key in ipairs({'BAG_WORN','BAG_BACKPACK','BAG_VIRTUAL'}) do
  local bag=(r.bags or {})[key]
  if type(bag)~='table' or bag.status~='scanned' or type(bag.items)~='table' then return false,key end
 end
 return true
end
function D.CurrentZone(r)
 local candidates={{(r.profile or {}).zone,D.Time(r)}, {(r.questNavigator or {}).currentZone,D.Time(r.questNavigator)}, {(r.zoneExplorer or {}).currentZone,D.Time(r.zoneExplorer)}}
 local name,stamp=nil,-1
 for _,v in ipairs(candidates) do if type(v[1])=='string' and v[1]~='' and v[2]>=stamp then name,stamp=v[1],v[2] end end
 return name,stamp>=0 and stamp or nil
end
function D.MergeBags(r,storage)
 local bags,stamps={},{}
 local function put(name,b,stamp)
  if type(b)~='table' then return end
  local time=number(b.time); if time<=0 then time=stamp end
  -- An unavailable attempt is not evidence that the location is empty.
  -- Retain the last observed contents and original observation timestamp.
  local old=bags[name]
  if not old or (b.status=='scanned' and old.status~='scanned') or (b.status== 'scanned')==(old.status=='scanned') and time>stamps[name] then bags[name]=b;stamps[name]=time end
 end
 for name,b in pairs(r.bags or {}) do put(name,b,D.Time(r)) end
 for _,st in pairs(storage or {}) do
  if D.Valid(st) and st.status=='finished' then
   for name,b in pairs(st.bags or {}) do
    if st.mode=='guild' then name='Guild: '..tostring(st.guildName or st.guildId or 'Unknown') elseif st.mode=='housing' then name='Housing: '..tostring(st.housingBag) end
    if type(b)=='table' and b.status=='scanned' then put(name,b,D.Time(st)) end
   end
  end
 end
 return bags
end
function D.Coverage(r,now)
 local rows={}
 local function add(name,detail) rows[#rows+1]={name=name,detail=detail} end
 local function stamp(v)
  local t=D.Time(v); if t<=0 then return 'No timestamp' end
  if type(now)~='number' then return 'Timestamp recorded' end
  local age=math.max(0,now-t); if age<3600 then return math.floor(age/60)..' min ago' elseif age<86400 then return math.floor(age/3600)..' h ago' else return math.floor(age/86400)..' days ago' end
 end
 local function status(v) return type(v)=='table' and tostring(v.status or 'Recorded') or 'Not scanned' end
 local a=r.fullAttempt
 add('Character snapshot',D.Valid(r) and (status(r)..' | '..stamp(r)) or 'No full snapshot. Run /eca scan.')
 if a then add('Latest full scan attempt',status(a)..' | '..stamp(a)..(a.retainedPrevious and ' | Previous snapshot retained' or '')..' | API warnings: '..tostring(a.apiErrorFunctions or '?')..' | Section errors: '..tostring(a.sectionErrorCount or '?')) end
 local q=r.questNavigator or {};add('Quest index',status(q.global)..' | '..stamp(q.global)..' | Journal: '..stamp(q))
 add('Zone Guide',status(r.zoneExplorer)..' | '..stamp(r.zoneExplorer))
 local z=r.zoneExplorerAttempt;if z then add('Latest Zone Guide attempt',status(z)..' | '..stamp(z)..' | '..tostring(z.reason or '')) end
 local name,t=D.CurrentZone(r);add('Current recorded zone',(name or 'Unknown')..' | '..stamp({time=t})..' | Not live GPS')
 local bags,unavailable=0,0;for _,b in pairs(r.bags or {}) do if type(b)=='table' and b.status=='scanned' then bags=bags+1 else unavailable=unavailable+1 end end;add('Storage coverage',bags..' observed direct bags / '..unavailable..' unavailable | Cache copied: '..stamp({time=r.storageCacheTime})..' | Actual observation time unknown.')
 if r.storageAttempt then add('Latest storage refresh',status(r.storageAttempt)..' | '..stamp(r.storageAttempt)) end
 local live=r.liveFreshness or {};local diag=r.liveDiagnostics or {}
 local p=r.profile or {};local walletTime=live.syncwallet or D.Time(r);local walletAttempt=diag.syncwallet
 local walletPresent=type(p.gold)=='number' and type(p.bankGold)=='number'
 add('Wallet & recorded currencies',(walletPresent and stamp({time=walletTime}) or 'Incomplete or no recorded wallet')..(walletAttempt and walletAttempt.status~='finished' and math.max(number(walletAttempt.started),number(walletAttempt.finished))>=walletTime and (' | Latest attempt: '..tostring(walletAttempt.status)) or ''))
 add('Live synchronization',r.liveSettings and (r.liveSettings.enabled and 'ON' or 'OFF') or 'Unknown')
 for _,x in ipairs({{'syncsets','Sticker Book status'},{'syncrecipes','Recipe knowledge'},{'syncmotifs','Motif knowledge'},{'syncpack','Backpack'},{'syncworn','Equipment'},{'synccraft','Craft bag'}}) do
  local t=live[x[1]] or D.Time(r);local a=diag[x[1]];local present=({syncsets=r.stickerBook,syncrecipes=r.recipes,syncmotifs=r.motifs,syncpack=(r.bags or {}).BAG_BACKPACK,syncworn=(r.bags or {}).BAG_WORN,synccraft=(r.bags or {}).BAG_VIRTUAL})[x[1]];add(x[2],(present and stamp({time=t}) or 'No recorded data')..(a and a.status~='finished' and math.max(number(a.started),number(a.finished))>=t and (' | Latest attempt: '..tostring(a.status)) or '')..(present and (' | '..(live[x[1]] and 'Selective refresh' or 'Full snapshot')) or ''))
 end
 add('Market & acquisition coverage','TTC cached quotes only. DLC gate checked when supported; prerequisites and drop rates unverified.')
 add('Progress coverage','Mythics: LibLeadDrop and ESO Antiquities when available. Skill points: USPF or recorded Skyshards. Scribing: ESO and LCK when available.')
 return rows
end
