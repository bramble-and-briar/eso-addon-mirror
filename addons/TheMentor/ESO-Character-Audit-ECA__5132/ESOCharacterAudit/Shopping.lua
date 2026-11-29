-- V7.3: offline planning only. No game/library API calls or transactions.
ESOCharacterAudit_Shopping={}
local S=ESOCharacterAudit_Shopping
local G=ESOCharacterAudit_Goals
local Guide=ESOCharacterAudit_Guide
local I=ESOCharacterAudit_Integrations
local function text(x) return type(x)=='string' and x or '' end
local function positive(x) return type(x)=='number' and x>0 and x<1e12 end
local function id(x) return type(x)=='number' and x>0 and tostring(x) or nil end
function S.Key(x)
 if type(x)~='table' then return end
 local p,s=x.piece or {},x.group or {}
 if x.kind=='set' and id(s.id) and (id(p.id) or type(p.slot)=='number') then return 'set:'..s.id..':'..(id(p.id) and ('id:'..p.id) or ('slot:'..p.slot)) end
 if x.kind=='motif' and id(p.id) then return 'motif:'..p.id end
 if x.kind=='recipe' and id(p.resultId) then return 'recipe:'..p.resultId end
end
function S.Price(x)
 local p=(x.piece or {}).ttc
 if type(p)~='table' then return end
 for _,k in ipairs({'suggested','average','saleAverage'}) do if positive(p[k]) then return math.ceil(p[k]),k end end
end
function S.Eligibility(x)
 if x.kind=='set' then return Guide.SetSource(x.group).kind=='Overland' end
 if x.kind=='motif' then return not x.group.crown end
 if x.kind=='recipe' then return id((x.piece or {}).sourceItemId)~=nil end
 return false
end
function S.Owned(x) return #(x.loc or {})>0 or #(x.full or {})>0 end
function S.Shared(x) return #(x.shared or {})+#(x.sharedFull or {})>0 end
function S.Farm(x)
 if x.kind=='set' then return Guide.PieceHint(x.group,x.piece) end
 if x.kind=='motif' then return Guide.MotifSource(x.group) end
 return 'Exact recipe drop/vendor not indexed; check traders if tradeable.'
end
function S.Settings(st)
 st=type(st)=='table' and st or {}; if type(st.saved)~='table' then st.saved={} end
 if not positive(st.budget) then st.budget=50000 end
 if not positive(st.ceiling) then st.ceiling=5000 end
 if type(st.tolerance)~='number' or st.tolerance<0 or st.tolerance>20 then st.tolerance=5 end
 return st
end
function S.Toggle(st,x)
 local k=S.Key(x); if not k or not S.Eligibility(x) then return false end
 st=S.Settings(st); if st.saved[k] then st.saved[k]=nil; return true end
 local n=0; for _ in pairs(st.saved) do n=n+1 end; if n>=2000 then return false end
 st.saved[k]={name=text(x.name):sub(1,240),kind=x.kind}; return true
end
function S.Remove(st,k) if type(k)=='string' then S.Settings(st).saved[k]=nil end end
function S.IsSaved(st,x) local k=S.Key(x); return k and S.Settings(st).saved[k]~=nil or false end
function S.Recommend(x,st)
 if S.Owned(x) then
  for _,v in ipairs(x.loc or {}) do if ESOCharacterAudit_Presentation.IsEquipped(v) then return 'VERIFY EQUIPPED','amber' end end
  return 'CHECK STORAGE','green'
 end
 if S.Shared(x) then return 'VERIFY ACCESS','amber' end
 if not S.Eligibility(x) then return (x.kind=='set' or x.kind=='motif') and 'FARM / SOURCE' or 'VERIFY SOURCE','blue' end
 local p=S.Price(x); if not p then return 'NO QUOTE','muted' end
 st=S.Settings(st)
 if p<=st.ceiling then return 'BUY CANDIDATE','gold' end
 if p<=st.ceiling*(1+st.tolerance/100) then return 'NEAR LIMIT','amber' end
 return 'COMPARE FARM','blue'
end
local cachedR,cached
function S.Index(r)
 if cachedR==r and cached then return cached end
 local out={items={},byKey={},meta={},priceItems={}}
 local function put(x)
  local k=S.Key(x); if k and not out.byKey[k] then out.byKey[k]=x;out.items[#out.items+1]=x end
 end
 local b=G.Build(r)
 for _,bucket in ipairs({'storage','buy','near','farm','other','nearby'}) do for _,x in ipairs(b[bucket] or {}) do if x.items then for _,p in ipairs(x.items) do put(p) end else put(x) end end end
 -- Immutable candidate metadata belongs to this snapshot only. Settings remain live.
 -- Precompute eligibility and price once, not for every sort comparison and view.
 local setEligibility={}
 for _,x in ipairs(out.items) do
  local can
  if x.kind=='set' then
   can=setEligibility[x.group];if can==nil then can=S.Eligibility(x);setEligibility[x.group]=can end
  else can=S.Eligibility(x) end
  out.meta[x]={key=S.Key(x),price=S.Price(x),eligible=can}
  out.priceItems[#out.priceItems+1]=x
 end
 table.sort(out.items,function(a,b) if a.name~=b.name then return a.name<b.name end;return out.meta[a].key<out.meta[b].key end)
 table.sort(out.priceItems,function(a,b)
  local ma,mb=out.meta[a],out.meta[b];local ap,bp=ma.price or math.huge,mb.price or math.huge
  if ap~=bp then return ap<bp end;return ma.key<mb.key
 end)
 cachedR,cached=r,out;return out
end
function S.Current(r,x) local k=S.Key(x); return k and S.Index(r).byKey[k] or nil end
function S.Build(r,st)
 st=S.Settings(st); local ix=S.Index(r)
 local b={buy={},nearLimit={},farm={},storage={},unpriced={},saved={},unresolved={},plan={},total=0,quoted=0,planTotal=0,overBudget=0,aboveCeiling=0,owned=0,sharedPending=0,noQuote=0,availableGold=(r.profile or {}).gold}
 -- Preserve the original alphabetical order for storage/unpriced and price order
 -- for buy/near/farm/saved. Return fresh result tables so callers cannot mutate the index.
 for _,x in ipairs(ix.items) do
  local m=ix.meta[x]
  if S.Owned(x) or S.Shared(x) then b.storage[#b.storage+1]=x
  elseif m.eligible and not m.price then b.unpriced[#b.unpriced+1]=x end
 end
 local near=st.ceiling*(1+st.tolerance/100)
 for _,x in ipairs(ix.priceItems) do
  local m=ix.meta[x];local p=m.price
  if m.eligible and st.saved[m.key]~=nil then b.saved[#b.saved+1]=x end
  if not S.Owned(x) and not S.Shared(x) then
   if m.eligible and p and p<=st.ceiling then b.buy[#b.buy+1]=x
   elseif m.eligible and p and p<=near then b.nearLimit[#b.nearLimit+1]=x
   elseif not m.eligible or p then b.farm[#b.farm+1]=x end
  end
 end
 for k,v in pairs(st.saved) do
  local x=ix.byKey[k];if not x or not ix.meta[x].eligible then b.unresolved[#b.unresolved+1]={key=k,name=type(v)=='table' and v.name or k} end
 end
 table.sort(b.unresolved,function(a,c)return a.key<c.key end)
 for _,x in ipairs(b.saved) do
  local p=ix.meta[x].price
  if S.Owned(x) then b.owned=b.owned+1
  elseif S.Shared(x) then b.sharedPending=b.sharedPending+1
  elseif not p then b.noQuote=b.noQuote+1
  else
   b.total=b.total+p;b.quoted=b.quoted+1
   if p>st.ceiling then b.aboveCeiling=b.aboveCeiling+1
   elseif b.planTotal+p<=st.budget then b.plan[#b.plan+1]=x;b.planTotal=b.planTotal+p
   else b.overBudget=b.overBudget+1 end
  end
 end
 return b
end
local function priceText(x) local p,k=S.Price(x); if not p then return 'No TTC quote' end; return ('TTC %s %dg/unit'):format(k=='suggested' and 'suggested' or k=='average' and 'listing avg' or 'sale avg',p) end
function S.Summary(x,st)
 local q=priceText(x)
 return ((S.Owned(x) or S.Shared(x)) and G.Summary(x) or q..' | '..S.Farm(x)..((#(x.shared or {})+#(x.sharedFull or {})>0) and ' | Shared match: verify permission' or ''))
end
function S.Card(x,st)
 st=S.Settings(st);local status=S.Recommend(x,st);local p,kind=S.Price(x)
 local a={{name='01. Suggested action',detail=status..' | Verify before acting.'},{name='02. Price comparison',detail=p and (priceText(x)..' | Stored estimate for representative item link; not a current listing.') or 'No quote; unknown cost, not zero.'},{name='03. Purchase route',detail=S.Eligibility(x) and 'Search Guild Traders for the exact item/chapter/recipe. Check tradeability, item details and price manually.' or 'No supported Guild Trader route for this set type.'},{name='04. Decision rule',detail='Price limit: '..st.ceiling..'g; comparison band: '..st.tolerance..'%. Items above the limit are excluded from the budget plan. Farming time and drop chance unknown.'}}
 if p and kind=='saleAverage' then a[#a+1]={name='Price basis',detail='Historical sale average, not a seller asking price.'} end
 if x.kind=='recipe' then a[#a+1]={name='Search exact recipe',detail=(x.piece.sourceItemId and ('Recipe item ID '..x.piece.sourceItemId) or 'Recipe item ID unknown; do not buy crafted result.') } end
 for _,v in ipairs(G.Card(x)) do a[#a+1]=v end
 return a
end

-- Budget uses current storage classification, while prices are still quotes from the character scan.
function S.CollectionBudget(r)
 local out={missingSets={priced=0,unpriced=0,totalSuggested=0,suggestedCount=0},missingMotifs={priced=0,unpriced=0,totalSuggested=0,suggestedCount=0},missingRecipes={priced=0,unpriced=0,totalSuggested=0,suggestedCount=0}}
 local keys={set='missingSets',motif='missingMotifs',recipe='missingRecipes'}
 for _,x in ipairs(S.Index(r).items) do
  local k=keys[x.kind]
  if k and S.Eligibility(x) and not S.Owned(x) and not S.Shared(x) and (x.kind~='recipe' or positive(x.piece.sourceItemId)) then
   local b=out[k];local p=x.piece.ttc or {};local v=S.Price(x)
   if v then b.priced=b.priced+1;if positive(p.suggested) then b.suggestedCount=b.suggestedCount+1;b.totalSuggested=b.totalSuggested+p.suggested end else b.unpriced=b.unpriced+1 end
  end
 end
 return out
end
