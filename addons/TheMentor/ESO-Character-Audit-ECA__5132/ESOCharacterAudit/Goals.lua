-- V7.1: snapshot-only decision support. No ESO API, library calls, or game actions.
ESOCharacterAudit_Goals={}
local G=ESOCharacterAudit_Goals
local function text(v) return type(v)=='string' and v:gsub('%^%a+','') or '' end
local function norm(v) return text(v):lower():gsub('^%s+',''):gsub('%s+$','') end
local function num(v) return type(v)=='number' and v or 0 end
local function join(v) return table.concat(v or {},', ') end
local function addUnique(t,v) if v and v~='' then for _,x in ipairs(t) do if x==v then return end end; t[#t+1]=v end end
local function idFrom(link) return type(link)=='string' and tonumber(link:match('item:(%d+)')) or nil end
local guide=ESOCharacterAudit_Guide
local I=ESOCharacterAudit_Integrations
local definitions={
 {'storage','Collect from storage','Check all recorded storage before spending gold or farming. Guild access is unverified.','green'},
 
 {'near','Almost complete','Started sets and styles with only 1-3 confirmed gaps.','gold'},
 {'nearby','Local source groups','Matches the recorded zone; see Farming Planner for actionable targets.','blue'},
 {'farm','Acquisition sources','Set and motif reference groups; use Farming Planner for actionable targets.','blue'},
 {'buy','Purchase candidates','Same price limit and storage checks as Shopping; cached TTC estimates, not live listings.','gold'},
 {'research','Trait research','Missing traits; ongoing research excluded.','amber'},
 {'quests','Active quests','Resume current journal objectives; not a catalogue of unstarted quests.','blue'},
 {'other','Other collection goals','Recipes without a price, collectible hints and Scribing.','muted'},
}
local motifDetails={
 ['blackreach vanguard']={zone='Western Skyrim',where='Solitude - daily job brokers near the wayshrine',who='Tinzen (delve); Hidaver (world boss)',task='Accept one of their repeatable jobs; finish objectives and turn in the quest.',requires='Access to Greymoor content. If jobs are locked, check Soldiers of Fortune and Glory.',reward='Skyrim Daily Reward Coffer; motif chapter is a possible reward.',source='Tianlein Blackreach Vanguard; ESO Hub Western Skyrim Dailies'},
 ['greymoor']={zone='Western Skyrim',where='Solitude - daily job brokers',who='Swordthane Jylta',task='Take Halt the Harrowstorms; complete a Harrowstorm and turn in the quest.',requires='Access to Greymoor content. Check Soldiers of Fortune and Glory if locked.',reward='Daily quest reward; Greymoor motif is a possible reward.',source='Tianlein Greymoor; ESO Hub Western Skyrim Dailies (prerequisite)'},
 ['dreadhorn']={zone='Falkreath Hold',where='Falkreath Hold group dungeon (Craglorn)',who='Domihaus the Bloody-Horned (final boss)',task='Complete the dungeon and loot the final boss.',requires='Access to Horns of the Reach content; group recommended.',reward='Dreadhorn motif chapter may drop; not guaranteed.',source='ESO Hub Falkreath Hold; BenevolentBowd motif 55'},
}
local function motifInfo(s) return motifDetails[norm(s.name)] end
local Storage=ESOCharacterAudit_Storage
local function quote(p)
 local t=p and p.ttc; if type(t)~='table' then return end
 local v=t.suggested or t.average or t.saleAverage
 if type(v)=='number' and v>0 then return v end
end
local function count(pieces,field)
 local k,m,u=0,0,0; for _,p in ipairs(pieces or {}) do if p[field]==true then k=k+1 elseif p[field]==false then m=m+1 else u=u+1 end end; return k,m,u
end
local function setZone(s) local a=guide.SetSource(s); return join(a.zones),a end
local function groupRow(kind,s,name,zone,k,m,u,items)
 return {kind=kind..'group',group=s,name=name,zone=zone,known=k,missing=m,unknown=u,items=items,detail=m..' missing / '..(k+m+u)..' reported | '..(zone~='' and zone or 'Source not indexed')}
end
local snapshot,cache
function G.Build(r)
 if snapshot==r and cache then return cache end
 local b={shared={}}; local seenLearnables={}; for _,d in ipairs(definitions) do b[d[1]]={} end
 local zone=norm(ESOCharacterAudit_State.CurrentZone(r))
 local function push(k,x) b[k][#b[k]+1]=x; if k=='storage' then local id=x.kind=='recipe' and x.piece.sourceItemId or x.kind=='motif' and x.piece.id; if id then seenLearnables[tostring(id)]=true end end end
 local function localMatch(z) return zone~='' and norm(z)==zone end
 local function item(kind,s,p,name,z,loc,summary)
  return {kind=kind,group=s,piece=p,name=name,zone=z,loc=loc,price=quote(p),detail=summary}
 end
 for _,s in ipairs((r.stickerBook or {}).sets or {}) do
  local k,m,u=count(s.pieces,'unlocked'); if m>0 then
   local z,a=setZone(s); local items={}; local isLocal=false; for _,v in ipairs(a.zones or {}) do if localMatch(v) then isLocal=true end end
   for _,p in ipairs(s.pieces or {}) do if p.unlocked==false then
    local loc,shared=Storage.PieceLocations(r,s,p); local x=item('set',s,p,text(p.name)~='' and text(p.name) or (text(s.name)..' piece '..tostring(p.id or '?')),z,loc,guide.PieceHint(s,p)); x.shared=shared; if #shared>0 then push('shared',x) end
    items[#items+1]=x; if #loc>0 or #shared>0 then push('storage',x) end; if #loc==0 and #shared==0 and a.kind=='Overland' and x.price then push('buy',x) end
   end end
   local x=groupRow('set',s,text(s.name),z,k,m,u,items)
   if k>0 and m<=3 and u==0 then push('near',x) end
   if isLocal then push('nearby',x) end
   if a.kind~='Unknown' and a.kind~='Special' and z~='' then push('farm',x) else push('other',x) end
  end
 end
 for _,s in ipairs((r.motifs or {}).styles or {}) do
  local k,m,u=count(s.chapters,'known'); if m>0 then
   local mi=motifInfo(s); local z=mi and mi.zone or ''; local hint=guide.MotifSource(s); local items={}; local book,sharedBook={},{}
   for _,id in ipairs(s.books or {}) do local own,shared=Storage.Locations(r,id); for _,v in ipairs(own) do addUnique(book,v) end;for _,v in ipairs(shared) do addUnique(sharedBook,v) end end
   -- Full book can cover multiple chapters; keep one storage action per book/style.
   local fullAction
   for _,p in ipairs(s.chapters or {}) do if p.known==false then
    local loc,shared=Storage.Locations(r,p.id); local full=book
    local x=item('motif',s,p,text(s.name)..': '..text(p.name),z,loc,mi and mi.where or hint); x.full=full; x.shared=shared; x.sharedFull=sharedBook; if #shared>0 or #sharedBook>0 then push('shared',x) end
    items[#items+1]=x
    if #loc>0 or #shared>0 then push('storage',x) elseif #full>0 or #sharedBook>0 then if not fullAction then fullAction=item('book',s,p,text(s.name)..': complete book',z,full,'Full book may cover multiple missing chapters'); fullAction.price=nil; fullAction.sharedFull=sharedBook; push('storage',fullAction);for _,bid in ipairs(s.books or {}) do seenLearnables[tostring(bid)]=true end end
    elseif not s.crown and x.price then push('buy',x) end
   end end
   local x=groupRow('motif',s,text(s.name),z~='' and z or hint,k,m,u,items)
   if k>0 and m<=3 and u==0 then push('near',x) end
   if mi and localMatch(mi.zone) then push('nearby',x) end
   if not s.crown and not hint:find('not indexed',1,true) and not hint:find('Crown Store',1,true) then push('farm',x) else push('other',x) end
  end
 end
 for _,l in ipairs((r.recipes or {}).lists or {}) do
  for _,p in ipairs(l.recipes or {}) do if p.known==false then local loc,shared=Storage.Locations(r,p.sourceItemId); local x=item('recipe',l,p,text(p.name),'',loc,'Recipe | exact acquisition unverified'); x.shared=shared; if #shared>0 then push('shared',x) end; if #loc>0 or #shared>0 then push('storage',x) end; if #loc==0 and #shared==0 and x.price then push('buy',x) elseif #loc==0 and #shared==0 then push('other',x) end end end
 end
 local function learnable(name,link,kind,known)
  local id=Storage.ItemId(link);if known~=false or not id or seenLearnables[tostring(id)] or ESOCharacterAudit_Live.IsMap(name) then return end
  local loc,shared=Storage.Locations(r,id);if #loc+#shared==0 then return end
  seenLearnables[tostring(id)]=true
  local x=item('learnable',{}, {id=id,link=link,known=false},text(name),'',loc,'Known-status read from item link; exact catalog entry not mapped');x.shared=shared;x.learnableKind=kind
  push('storage',x);if #shared>0 then push('shared',x) end
 end
 local sc=ESOCharacterAudit_Progress.Scribing(r)
 for id in pairs(sc.mappedItems) do seenLearnables[tostring(id)]=true end
 for _,p in ipairs(r.cachedLearnables or {}) do learnable(p.name,p.link,p.kind,p.known) end
 for k,c in pairs(r.crafting or {}) do for li,l in ipairs(c.research or {}) do for ti,p in ipairs(l.traits or {}) do if p.known==false and num(p.remaining)<=0 then
  local a=ESOCharacterAudit_Progress.ResearchMatches(r,c.id,li,ti)
  local x=item('trait',l,p,text(l.name)..' - '..(text(p.name)~='' and text(p.name) or 'Trait '..tostring(p.type or '?')),k:gsub('CRAFTING_TYPE_',''),a.own,'Find matching gear; verify research slot is free.'); x.shared=a.shared;x.researchItems=a.items;push('research',x)
 end end end end
 local c=r.questNavigator or {};local seenQuest={}
 for _,q in ipairs(c.journal or r.quests or {}) do
  if type(q.id)=='number' and q.id>0 and not seenQuest[q.id] then
   seenQuest[q.id]=true;local v=ESOCharacterAudit_Quests.Resolve(q,c)
   local x=item('quest',{},v,text(v.name),text(v.zone),{},text(q.step)~='' and text(q.step) or 'Quest objective not reported');push('quests',x)
  end
 end
 local function collectible(c) for _,p in ipairs(c.items or {}) do if p.unlocked==false and text(p.hint)~='' then push('other',item('collectible',c,p,text(p.name),'',{},text(p.hint))) end end end
 for _,c in ipairs((r.collectibles or {}).categories or {}) do collectible(c); for _,s in ipairs(c.subcategories or {}) do collectible(s) end end
 for _,group in ipairs({{kind='Grimoire',items=sc.abilities},{kind='Script',items=sc.scripts}}) do
  for _,p in ipairs(group.items) do if p.unlocked==false then
   local x=item('scribing',{},p,text(p.name),'',p.loc,group.kind..' not unlocked');x.shared=p.shared;x.scribingKind=group.kind
   if #p.shared>0 then push('shared',x) end
   if #p.loc+#p.shared>0 then push('storage',x) else push('other',x) end
  end end
 end
 for k,v in pairs(b) do table.sort(v,function(a,c)
  if k=='buy' and a.price~=c.price then return a.price<c.price end
  if k=='near' and a.missing~=c.missing then return a.missing<c.missing end
  if a.name~=c.name then return a.name<c.name end; return a.kind<c.kind
 end) end
 snapshot=r; cache=b; return b
end
function G.Root(r)
 local t={}
 for _,d in ipairs(definitions) do
  local description=d[3]
  if d[1]=='buy' and not (((r.integrations or {}).prices or {}).available==true) then description='No confirmed TTC coverage in this snapshot; scan with TTC enabled.' end
  if d[1]=='storage' and not next(r.iifa or {}) then description='No IIfA cache in this snapshot; matches limited to scanned bags.' end
  if d[1]=='storage' then local u=0;for _,p in ipairs(r.cachedLearnables or {}) do if p.known==nil then u=u+1 end end;if not r.storageLearnables then description=description..' | Unified learnables refresh pending.' elseif u>0 then description=description..' | '..u..' knowledge states unknown.' end end
  if not r.stickerBook and not r.profile and not r.crafting then description='No character snapshot; use Scan.' end
  local count=#G.Category(r,d[1]);t[#t+1]={key=d[1],name=d[2],detail=count..' candidates | '..description,count=count,color=d[4]}
 end
 return t
end
function G.Category(r,k)
 if k=='buy' then return ESOCharacterAudit_Shopping.Build(r,r.shopping).buy end
 return G.Build(r)[k] or {}
end
-- One daily projection over the existing recommendation engines. No persistence or scans.
-- Priorities are policy, not estimates of time, cost, loot or reward value.
function G.Today(r,only)
 local S=ESOCharacterAudit_Shopping;local Q=ESOCharacterAudit_Quests;local F=ESOCharacterAudit_Farming;local Z=ESOCharacterAudit_Zones
 local b=G.Build(r);local out={};local st=S.Settings(r.shopping)
 local function section(key,name,detail,items,target,color)
  if not only or only==key then out[#out+1]={key=key,name=name,detail=detail,items=items or {},target=target,color=color or 'blue'} end
 end
 local storage,verify,research,turnin,active,saved={},{},{},{},{},{}
 for _,x in ipairs(b.storage) do
  local decision=S.Recommend(x,st)
  if decision=='CHECK STORAGE' then storage[#storage+1]=x else verify[#verify+1]=x end
 end
 for _,x in ipairs(b.research) do if S.Owned(x) then research[#research+1]=x elseif S.Shared(x) then verify[#verify+1]=x end end
 section('collect','01. Collect & learn','Recorded personal storage matches; verify knowledge and availability before consuming.',storage,nil,'green')
 local c=r.questNavigator or {};local activeIds={}
 for _,x in ipairs(b.quests) do local q=x.piece;activeIds[q.id]=true;if Q.Status(q)=='TURN IN' then turnin[#turnin+1]=q else active[#active+1]=q end end
 section('turnin','02. Turn in quests','Journal reports completed objectives; check remaining requirements.',turnin,nil,'green')
 section('research','03. Start trait research','Matching personal gear; verify free slot, lock and value. Research consumes gear; it may also be a collection candidate.',research,nil,'amber')
 section('active','04. Resume active quests','Latest recorded journal; use current objective rather than starting NPC.',active)
 if not only or only=='saved' then for _,q in ipairs(Q.Saved(c)) do if not activeIds[q.id] and Q.Status(q)=='NOT COMPLETED' then saved[#saved+1]=q end end end
 section('saved','05. Follow saved quests','Uncompleted bookmarks; availability and prerequisites still need verification.',saved)
 if not only or only=='local' then
 local plan=F.Filter(r);local localPlan=plan.current
 if localPlan and (localPlan.access=='not_locked' or localPlan.manualAccess) then
  -- Active/saved quests already listed above; only count the remaining local activity types.
  local count=#localPlan.quests+#localPlan.activities+#localPlan.maps+#localPlan.storedMaps+#localPlan.farm
  section('local','06. Explore current zone',localPlan.zone.name..' | '..count..' local quest, activity, map/survey or farm records (not unique rewards). '..Z.AccessLabel(localPlan.access,localPlan.manualAccess),{}, {key='farmRegion',name=localPlan.zone.name,zoneKey=localPlan.zone.key,tab='Zones',count=count})
 else section('local','06. Explore current zone','No current zone in scope with confirmed DLC gate or manual access; check Farming Planner.',{}, {key='farmHome',name='Smart Farming Planner',tab='Zones',count=0},'muted') end
 end
 section('near','07. Nearly complete collections','Collection groups with 1–3 confirmed gaps; reference view, not additional unique tasks.',{}, {key='goalCategory',name='Almost complete',category='near',count=#b.near},'gold')
 if not only or only=='budget' then local shopping=S.Build(r,st)
 section('budget','08. Saved shopping budget','Only saved, priced items within the configured budget and ceiling; verify current gold and price. Estimated '..shopping.planTotal..'g.',shopping.plan,nil,'gold') end
 section('verify','09. Verify storage / equipment','Shared access or equipped item; do not buy or consume before checking.',verify,nil,'amber')
 -- These are reference links, not claimed executable or unique tasks. Avoid mass live API reads here.
 section('progress','10. Further progress','Mythics, Leads, Skill Points, Scribing and collectible combinations; inspect source-specific status.',{}, {key='todayProgress',name='Further progress',count=nil},'muted')
 return out
end
-- Reference counts, not additional actionable targets: each specialized view verifies its own data.
function G.ProgressSummary(r)
 local P=ESOCharacterAudit_Progress;local mythic,seen=0,{}
 for _,s in ipairs((r.stickerBook or {}).sets or {}) do
  if s.id and not seen[s.id] and guide.SetSource(s).kind=='Mythic' then
   seen[s.id]=true;local _,missing=count(s.pieces,'unlocked');if missing>0 then mythic=mythic+1 end
  end
 end
 local skills=P.SkillPoints(r);local sc=P.Scribing(r);local combinations=(r.collectibles or {}).combinations or {items={}}
 local pending=0;for _,c in ipairs(combinations.items or {}) do
  local locked=false;for _,x in ipairs(c.rewards or {}) do if x.unlocked==false then locked=true;break end end
  if locked then pending=pending+1 end
 end
 return {
  {key='mythics',name='Mythics & Antiquities',detail=r.stickerBook and (mythic..' sets with confirmed collection gaps | open individual sets for current Leads; verify storage first.') or 'No Sticker Book snapshot'},
  {key='skillPoints',name='Skill points',detail=skills.reported>0 and (skills.remaining..' remaining skyshards in reported zones | additional USPF sources in detail.') or 'Skyshard coverage unknown | check USPF and native progress in detail.'},
  {key='scribing',name='Scribing',detail=r.scribing and (sc.grimoireCounts.missing..' missing grimoires | '..sc.scriptCounts.missing..' unique missing scripts | verify unlocks and storage.') or 'No Scribing snapshot'},
  {key='combinations',name='Collectible combinations',detail=r.collectibles and r.collectibles.combinations and (pending..' combinations with a reported locked reward | verify components and availability.') or 'Combination data not refreshed'}
 }
end
G.StorageGroupNames={'Current character','Personal bank','Other characters','Housing storage','Guild banks','Craft bag','Other / uncertain'}
function G.StorageCoverage(r)
 local result={};for _,name in ipairs(G.StorageGroupNames) do result[name]={locations=0,slots=0} end
 local current=(r.profile or {}).name or r.character
 for _,p in pairs(Storage.Build(r).places) do
  local name=({bank='Personal bank',housing='Housing storage',guild='Guild banks',craft='Craft bag',unknown='Other / uncertain'})[p.category]
  if p.category=='characters' then local key='char:'..tostring(r.characterId or current or '?')..':';name=p.key:sub(1,#key)==key and 'Current character' or 'Other characters' end
  local a=result[name or 'Other / uncertain'];a.locations=a.locations+1;a.slots=a.slots+p.count
 end
 return result
end
function G.StorageGroups(x,r)
 local groups,seen={},{};local current=(r.profile or {}).name or r.character
 for _,list in ipairs({x.loc or {},x.full or {},x.shared or {},x.sharedFull or {}}) do for _,loc in ipairs(list) do
  local group='Other / uncertain'
  if loc:find('Guild bank:',1,true)==1 then group='Guild banks'
  elseif loc:find('Personal bank',1,true)==1 or loc:find('ESO Plus bank',1,true)==1 then group='Personal bank'
  elseif loc:find('Housing storage',1,true) or loc:find('housing storage',1,true) or loc:find('Furniture vault',1,true) then group='Housing storage'
  elseif current and (loc:find(current.."'s backpack",1,true)==1 or loc:find('Equipped on '..current,1,true)==1) then group='Current character'
  elseif loc:find('backpack',1,true) or loc:find('Equipped on',1,true) then group='Other characters'
  elseif loc:find('Craft bag',1,true)==1 then group='Craft bag' end
  if not seen[group] then seen[group]=true;groups[#groups+1]=group end
 end end
 return groups
end
function G.Summary(x)
 if x.items then return x.detail end
 if #x.loc>0 then return 'Storage match | '..join(x.loc)..(#(x.shared or {})>0 and (' | Also: '..join(x.shared)) or '') end
 if x.full and #x.full>0 then return 'Complete book match | '..join(x.full)..(#(x.sharedFull or {})>0 and (' | Also: '..join(x.sharedFull)) or '') end
 local shared=x.shared or {};local full=x.sharedFull or {}; if #shared>0 or #full>0 then return 'Shared / uncertain match: '..join(#shared>0 and shared or full)..' | Verify permission' end
 if x.price then return I.PriceText(x.piece.ttc)..' | '..x.detail end
 return x.detail
end
function G.Card(x)
 local t={}; local p,s=x.piece,x.group
 local function row(name,value) if value and value~='' then t[#t+1]={name=name,detail=value} end end
 local loc=x.loc or {}; local full=x.full or {}
 if #loc>0 or #full>0 then
  local equipped=false;for _,v in ipairs(loc) do if ESOCharacterAudit_Presentation.IsEquipped(v) then equipped=true end end
  row('First action',equipped and 'Equipped match reported. Verify Sticker Book and item identity; do not remove or bind equipped gear just to complete a collection.' or 'Check the matching storage item before farming or buying.')
  row('02. Where to look',join(#loc>0 and loc or full)); row('03. Verify','Cache may be stale. Check ownership, exact item and permissions. Do not bind or learn valuable trade stock unintentionally.')
 end
 if #loc==0 and #full==0 and (#(x.shared or {})+#(x.sharedFull or {})>0) then row('First action','Check access and item availability in the indicated shared storage before spending gold or farming. Do not assume permission.') end
 if #(x.shared or {})>0 then row('Shared / uncertain storage',join(x.shared)..' | Permission and availability unverified; not personal stock.') end
 if #(x.sharedFull or {})>0 then row('Possible complete motif book',join(x.sharedFull)..' | Verify permissions and knowledge.') end
 if x.kind=='set' then
  local z,a=setZone(s); local hint=guide.PieceHint(s,p)
  row('Farm location',z~='' and z or 'Unknown'); row('Farm action',hint)
  local nm=norm(s.name); local weapon=num(p.weaponType)>0 or (EQUIP_TYPE_OFF_HAND~=nil and p.equipType==EQUIP_TYPE_OFF_HAND); local jewelry=(EQUIP_TYPE_RING~=nil and p.equipType==EQUIP_TYPE_RING) or (EQUIP_TYPE_NECK~=nil and p.equipType==EQUIP_TYPE_NECK)
  if (nm=='pillar of nirn' or nm=='ironblood' or nm=="draugr's rest") and (weapon or jewelry) then row('Boss to target','Domihaus the Bloody-Horned, Falkreath Hold final boss.'); row('Requirements','Horns of the Reach content access; group dungeon. Normal difficulty can award standard set pieces.'); row('Evidence','ESO Hub Falkreath Hold / Pillar of Nirn; Xynode dungeon guide')
  elseif a.kind=='Monster' then row('Requirement','Veteran final boss for head; shoulders from pledge vendor coffers. Verify exact coffer.') end
  for _,v in ipairs((s.libSource or {}).details or {}) do row('LibSets - set-level hint',v) end
  row('Buy alternative',a.kind=='Overland' and 'Search Guild Traders for the item; verify trait, quality and price.' or 'No verified Guild Trader route for this set type.')
  row('Reconstruction','This slot is missing; collect it before attempting reconstruction.')
  row('Source confidence',a.status)
 elseif x.kind=='motif' or x.kind=='book' then
  local mi=motifInfo(s); row('Farm location',mi and mi.where or guide.MotifSource(s)); if mi then row('Who to talk to / target',mi.who); row('What to do',mi.task); row('Requirements',mi.requires); row('Possible reward',mi.reward); row('Evidence',mi.source) else row('Source confidence','Style-level hint only. Exact NPC, quest and drop conditions not verified.') end
  row('Buy alternative',s.crown and 'Crown availability varies; tradeability not confirmed.' or 'Search Guild Traders by exact chapter name; verify tradeability and whether already known.')
  if x.kind=='book' then row('Book','A complete motif book may teach several missing chapters. Verify before consuming.') end
 elseif x.kind=='learnable' then row('What to do','Verify the item is still available and unknown in the game. Learn manually; check trade value and permissions.'); row('Coverage',(x.learnableKind=='style_page' or x.learnableKind=='collectible_item') and 'Collectible unlock status read from the item link.' or 'Item-link knowledge status; catalog mapping unavailable.')
 elseif x.kind=='recipe' then row('What to do','Search for the recipe item (not its crafted result). Learn manually after checking value and knowledge.'); row('Buy / farm','Guild Traders if tradeable. Exact vendor or drop is not indexed.')
 elseif x.kind=='trait' then row('Where to go',x.zone..' crafting station'); row('What to do','Find gear of the same item type with this exact trait. Check available research slot and research manually.'); row('Warning','Research consumes the item. Check lock and market value before using it.'); row('Matching items',table.concat(x.researchItems or {},' | '));row('Source','Exact research indices from LibCharacterKnowledge when available. Matches are candidates only; check locks, access and availability.')
 elseif x.kind=='quest' then row('Quest journal',x.detail); row('What to do',p.completed==true and 'Check journal for turn-in location and remaining requirements.' or 'Open the in-game quest journal and follow the current objective.'); row('NPC / location','See Quest Navigator for indexed starting NPCs and map locations.')
 elseif x.kind=='collectible' then row('In-game acquisition hint',p.hint); row('Availability','Locked does not mean currently obtainable. Check event, DLC and purchase requirements.')
 elseif x.kind=='scribing' then row('Scribing',x.scribingKind or 'Scribing');row('Item ID',p.itemId and tostring(p.itemId) or 'Not mapped by library');row('Acquisition','Check the Scribing UI and relevant quest/vendor requirements. Exact source not indexed.') end
 if x.price then row('Market estimate',I.PriceText(p.ttc)..' | Cached estimate, not a live listing or guaranteed price.') end
 row('Status',x.kind=='quest' and 'Journal entry at last scan. Verify current state in game.' or 'Missing or locked at last scan. Verify in game before taking action.'); return t
end
