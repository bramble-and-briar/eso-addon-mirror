-- V8.0.4: transactional status refresh over existing catalog; no game calls except injected reader.
ESOCharacterAudit = ESOCharacterAudit or {}
local ECA = ESOCharacterAudit
ECA.Live={}
local L=ECA.Live
L.VERSION="8.1.1"
function L.Clone(t) local o={};for k,v in pairs(t or {}) do o[k]=v end;return o end
function L.IsMap(name)
 local n=type(name)=='string' and name:lower() or ''
 return n:find('survey:',1,true)~=nil or n:find('treasure map',1,true)~=nil
end
function L.FilterLearnables(rows)
 if type(rows)~="table" then return nil end
 local out={};for _,x in ipairs(rows) do if not L.IsMap(x.name) then out[#out+1]=x end end;return #out==#rows and rows or out
end
function L.Kind(name,typ,recipe,motif)
 if L.IsMap(name) then return nil end
 if recipe~=nil and typ==recipe then return 'recipe' end
 if motif~=nil and typ==motif then return 'book_or_motif' end
 -- Conservative fallback for English clients only; generic books are not learnable motifs.
 if type(name)=='string' and name:lower():match('^crafting motif %d+:') then return 'book_or_motif' end
end
local function valid(v) return type(v)=='boolean' end
-- One knowledge inventory from the reconciled direct/cache index. Never infer ownership from a name.
function L.StorageLearnables(index,api,tick)
 local out,seen={},{}
 local function matches(v,c) return c~=nil and v==c end
 local function positive(v) return type(v)=='number' and v>0 end
 for _,x in ipairs(index.all or {}) do
  local link=x.link
  if x.id and type(link)=='string' and not seen[link] then
   seen[link]=true
   local typ,special=api('GetItemLinkItemType',link)
   local kind=L.Kind(x.name,typ,ITEMTYPE_RECIPE,ITEMTYPE_RACIAL_STYLE_MOTIF)
   local known,cid
   if matches(special,SPECIALIZED_ITEMTYPE_TROPHY_SURVEY_REPORT) or matches(special,SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP) then kind=nil
   elseif kind=='recipe' then known=api('IsItemLinkRecipeKnown',link)
   elseif kind=='book_or_motif' then known=api('IsItemLinkBookKnown',link)
   else
    local style=matches(special,SPECIALIZED_ITEMTYPE_COLLECTIBLE_STYLE_PAGE) or matches(special,SPECIALIZED_ITEMTYPE_CONTAINER_STYLE_PAGE) or (type(x.name)=='string' and x.name:lower():match('^style page:')~=nil)
    if style or matches(typ,ITEMTYPE_CONTAINER) or matches(typ,ITEMTYPE_CONTAINER_STACKABLE) or matches(typ,ITEMTYPE_COLLECTIBLE) then
     cid=api('GetItemLinkContainerCollectibleId',link)
     if not positive(cid) and matches(api('GetItemLinkItemUseType',link),ITEM_USE_TYPE_COLLECTIBLE_GRANT) then cid=api('GetItemLinkItemUseReferenceId',link) end
     if positive(cid) then kind=style and 'style_page' or 'collectible_item';known=api('IsCollectibleUnlocked',cid)
     elseif style then kind='style_page';cid=nil end
    end
   end
   if kind then local row={name=x.name,link=link,kind=kind,collectibleId=positive(cid) and cid or nil};if valid(known) then row.known=known end;out[#out+1]=row end
  end
  tick()
 end
 -- Different link variants of the same item share locations; conflicts stay unknown.
 local merged,byId={},{}
 for _,row in ipairs(out) do local id=row.link:match('item:(%d+)');local old=byId[id];if not old then byId[id]=row;merged[#merged+1]=row elseif old.known~=row.known or old.kind~=row.kind or old.collectibleId~=row.collectibleId then old.known=nil end end
 table.sort(merged,function(a,b)return (a.name or '')<(b.name or '') end)
 return merged
end
-- Use the documented LCK reverse item mapping; native character state is authoritative.
-- Never infer a script from its translated display name or confuse script IDs with item IDs.
function L.Scribing(old,api,read,tick,raw,initial)
 if type(old)~='table' or type(old.abilities)~='table' then return nil end
 local out=L.Clone(old);out.abilities={};if not initial then out.enabled=api('IsScribingEnabled') end
 local abilities,scripts={},{}
 local function enrich(p,cache,status,map)
  local x=L.Clone(p);local v=cache[p.id]
  if not v then
   local known=p.unlocked;if not initial then known=api(status,p.id) end;local itemId=read(map,p.id)
   v={known=valid(known) and known or nil,itemId=type(itemId)=='number' and itemId>0 and itemId%1==0 and itemId or nil}
   -- Lua and/or cannot preserve false. Preserve the actual boolean explicitly.
   if known==false then v.known=false end
   cache[p.id]=v
  end
  if not initial then x.unlocked=v.known end;x.itemId=v.itemId;tick();return x
 end
 for i,a in ipairs(old.abilities) do
  local x=enrich(a,abilities,'IsCraftedAbilityUnlocked','GetItemForCraftedAbility');x.scripts={}
  if not initial then x.scribed=api('IsCraftedAbilityScribed',a.id);if raw then x.activeScripts=raw('GetCraftedAbilityActiveScriptIds',a.id) end end
  for slot,list in pairs(a.scripts or {}) do local rows={};x.scripts[slot]=rows;for j,p in ipairs(list) do rows[j]=enrich(p,scripts,'IsCraftedAbilityScriptUnlocked','GetItemForCraftedAbilityScript') end end
  out.abilities[i]=x
 end
 return out
end
function L.Sets(old,api,tick,targets)
 if type(old)~='table' or #(old.sets or {})==0 then return nil,'No Sticker Book catalog; run full scan' end
 if targets then local known={};for _,s in ipairs(old.sets) do known[s.id]=true end;for id in pairs(targets) do if not known[id] then targets=nil;break end end end
 local out=L.Clone(old);out.sets={};out.pieces=0;out.unlocked=0;out.missing=0;out.unknown=0
 for _,s in ipairs(old.sets) do
  if targets and not targets[s.id] then out.sets[#out.sets+1]=s;for _,p in ipairs(s.pieces or {}) do local k=p.unlocked==true and 'unlocked' or p.unlocked==false and 'missing' or 'unknown';out[k]=out[k]+1;out.pieces=out.pieces+1 end else
  local a=L.Clone(s);a.pieces={};a.unlocked=0;a.missing=0;a.unknown=0
  for _,p in ipairs(s.pieces or {}) do
   local q=L.Clone(p);local v=api('IsItemSetCollectionPieceUnlocked',p.id)
   if not valid(v) or (p.unlocked==true and v==false) then return nil,'Sticker Book status unavailable or contradicts collected state for '..tostring(p.id) end
   q.unlocked=v;local k=v and 'unlocked' or 'missing';a[k]=a[k]+1;out[k]=out[k]+1;out.pieces=out.pieces+1;a.pieces[#a.pieces+1]=q;tick()
  end
  if a.unlocked~=s.unlocked and (CURT_TRANSMUTE_CRYSTALS or CURT_CHAOTIC_CREATIA) then a.reconstructionCost=api('GetItemReconstructionCurrencyOptionCost',s.id,CURT_TRANSMUTE_CRYSTALS or CURT_CHAOTIC_CREATIA) end
  out.sets[#out.sets+1]=a end
 end
 out.status='Collection status refreshed; catalog from full scan';return out
end
function L.Recipes(old,api,tick)
 if type(old)~='table' or #(old.lists or {})==0 then return nil,'No recipe catalog; run full scan' end
 local out=L.Clone(old);out.lists={};out.known=0;out.unknown=0;out.unavailable=0
 for i,s in ipairs(old.lists) do
  local a=L.Clone(s);a.recipes={};local name,n=api('GetRecipeListInfo',i)
  if name~=s.name or n~=#(s.recipes or {}) then return nil,'Recipe catalog changed; full scan required' end
  for j,p in ipairs(s.recipes or {}) do local v,nm=api('GetRecipeInfo',i,j)
   if not valid(v) or nm~=p.name or (p.known==true and v==false) then return nil,'Recipe identity/status unavailable; full scan required' end
   local q=L.Clone(p);q.known=v;a.recipes[j]=q;local k=v and 'known' or 'unknown';out[k]=out[k]+1;tick()
  end;out.lists[i]=a
 end
 return out
end
function L.Motifs(old,read,lib,tick)
 if type(old)~='table' or #(old.styles or {})==0 then return nil,'No motif catalog; run full scan' end
 if type(lib)~='table' or lib.KNOWLEDGE_KNOWN==nil or lib.KNOWLEDGE_UNKNOWN==nil then return nil,'Motif library unavailable' end
 local out=L.Clone(old);out.styles={};out.known=0;out.missing=0;out.unknown=0
 for i,s in ipairs(old.styles) do local a=L.Clone(s);a.chapters={};a.known=0;a.missing=0;a.unknown=0
  for j,p in ipairs(s.chapters or {}) do local v=read('GetMotifKnowledgeForCharacter',s.id,p.chapterId);local q=L.Clone(p)
   if v==lib.KNOWLEDGE_KNOWN then q.known=true elseif v==lib.KNOWLEDGE_UNKNOWN then q.known=false else q.known=nil end
   if (q.known==nil and p.known~=nil) or (p.known==true and q.known==false) then return nil,'Previously known motif status unavailable' end
   local k=q.known==true and 'known' or q.known==false and 'missing' or 'unknown';a[k]=a[k]+1;out[k]=out[k]+1;a.chapters[j]=q;tick()
  end;out.styles[i]=a
 end
 out.status='Library-reported knowledge refreshed';return out
end
-- Coalesced priority FIFO; after two priority jobs give older background work a turn.
function L.Queue(schedule,ready,run,now)
 local q={items={},seen={},urgent={},burst=0,generation=0,waiting=false,last=-100000}
 local pump
 local function arm(delay)
  if q.waiting or #q.items==0 then return end
  q.waiting=true;local gen=q.generation;schedule(function() if gen~=q.generation then return end;q.waiting=false;pump() end,delay)
 end
 pump=function()
  if #q.items==0 then return end
  if not ready() then arm(5000);return end
  local left=20-(now()-q.last);if left>0 then arm(math.max(1000,left*1000));return end
  local i=1
  if q.burst<2 then for j,v in ipairs(q.items) do if q.urgent[v] then i=j;break end end
  else for j,v in ipairs(q.items) do if not q.urgent[v] then i=j;break end end end
  local job=table.remove(q.items,i)
  if q.urgent[job] then q.burst=math.min(q.burst+1,2) else q.burst=0 end
  q.urgent[job]=nil;q.seen[job]=nil;q.last=now();run(job);arm(5000)
 end
 function q:Add(job,priority)
  if not self.seen[job] then self.seen[job]=true;self.items[#self.items+1]=job end
  if priority then self.urgent[job]=true end;arm(5000)
 end
 function q:Remove(job) if self.seen[job] then for i,v in ipairs(self.items) do if v==job then table.remove(self.items,i);break end end;self.seen[job]=nil;self.urgent[job]=nil end end
 function q:Clear() self.generation=self.generation+1;self.items={};self.seen={};self.urgent={};self.burst=0;self.waiting=false end
 return q
end
