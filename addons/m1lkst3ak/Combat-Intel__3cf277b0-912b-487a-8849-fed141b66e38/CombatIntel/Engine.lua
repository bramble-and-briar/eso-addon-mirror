-- Combat Intel 0.2.6: independent damage and observation ledgers; revisable estimates.
CombatIntelEngine={}
local E=CombatIntelEngine
local function positive(v) v=tonumber(v) or 0;return v==v and v<math.huge and math.max(0,v) or 0 end
local UNBOUND='@unbound'
local function bucket(s,key)
 key=key or UNBOUND
 local q=s.ledger[key]
 if not q then q={hp=0,own=0,recoveredOwn=0,direct={},recoveredDirect={},windows=0,gaps=0,gapHP=0};s.ledger[key]=q end
 return q
end
local function add(map,p,n) map[p]=(map[p] or 0)+n end
local function span(q,a,b)
 q.a=math.min(q.a or a,a);q.b=math.max(q.b or b,b)
end
function E.new(t)
 return {start=t,own=0,observed=0,matched=0,unknown=0,est={},direct={},solo={},ambiguous=0,windows=0,queue={},hits={},signals={},past={},learn={},players={},unmatched=0,history={},historyNext=1,named={},attribution={},byMethod={},historyDropped=0,activity={},targetActivity={},evidence={},owners={},learnedDamage={},ledger={},unresolved={},dirty=true,revisions=0,corrected=0}
end
local function credit(s,p,v,method)
 if v<=0 then return end
 add(s.est,p,v);add(s.attribution,method,v)
 local row=s.byMethod[p] or {};s.byMethod[p]=row;add(row,method,v)
end
local function addActivity(map,p,a,b,w)
 local v=map[p] or {weight=0,count=0,first=a,last=a,finish=b};map[p]=v
 v.weight=v.weight+w;v.count=v.count+1;v.first=math.min(v.first,a);v.last=math.max(v.last,a);v.finish=math.max(v.finish,b)
end
function E.signal(s,p,key,family,a,b,kind,strength,uncertain)
 if not p then return end
 a=tonumber(a) or s.start;b=tonumber(b) or a;if b<a then a,b=b,a end
 local w=positive(strength or 1);if w==0 then return end
 local familyKey=p..'|'..tostring(family or '?');local learned=s.learnedDamage[familyKey]
 if learned and learned.n>0 then w=positive(w*(1+learned.total/learned.n/5000)) end
 if w==0 then return end
 addActivity(s.activity,p,a,b,w);s.activity[p].family=familyKey
 if key then local m=s.targetActivity[key] or {};s.targetActivity[key]=m;addActivity(m,p,a,b,w);m[p].family=familyKey end
 add(s.learn,familyKey,w)
 local v={p=p,key=key,f=family,a=a,b=b,kind=kind,w=w,uncertain=uncertain}
 if s.history[s.historyNext] then s.historyDropped=s.historyDropped+1 end
 s.history[s.historyNext]=v;s.historyNext=s.historyNext%4096+1;s.dirty=true
end
function E.fade(s,p,key,f,t) E.signal(s,p,key,f,t,t,'fade',1,true) end
function E.hit(s,t,key,amount)
 amount=positive(amount);s.own=s.own+amount
 if amount>0 then local q=bucket(s,key);q.own=q.own+amount;s.dirty=true end
end
function E.namedHit(s,p,key,t,amount)
 amount=positive(amount);if not p or p=='SELF' or amount<=0 then return end
 add(bucket(s,key).direct,p,amount);s.dirty=true
end
-- Save numeric damage with an unresolved source ID; promote it when identity arrives.
function E.unresolvedHit(s,id,key,t,amount)
 if not id or positive(amount)<=0 then return end
 local u=s.unresolved[id] or {};s.unresolved[id]=u;add(u,key or UNBOUND,positive(amount))
end
function E.resolveSource(s,id,p)
 local u=s.unresolved[id];if not u or not p then return end
 s.unresolved[id]=nil
 for key,n in pairs(u) do if p=='SELF' then E.hit(s,s.start,key,n) else E.namedHit(s,p,key,s.start,n) end end
end
function E.loss(s,key,a,b,amount,ambiguous)
 amount=positive(amount);if amount<=0 then return end
 local q=bucket(s,key);q.hp=q.hp+amount;q.windows=q.windows+1;span(q,a,b);s.dirty=true
end
function E.recover(s,key,a,b,amount,personal,evidence)
 amount=positive(amount);if amount<=0 then return end
 local q=bucket(s,key);q.hp=q.hp+amount;q.windows=q.windows+1;q.gaps=q.gaps+1;q.gapHP=q.gapHP+amount;span(q,a,b)
 q.recoveredOwn=q.recoveredOwn+positive(personal)
 for p,n in pairs(evidence or {}) do if p~='SELF' then add(q.recoveredDirect,p,positive(n)) end end
 s.dirty=true
end
function E.rekey(s,from,to)
 if not from or not to or from==to then return end
 local old=s.ledger[from]
 if old then
  local q=bucket(s,to)
  for _,k in ipairs({'hp','own','recoveredOwn','windows','gaps','gapHP'}) do q[k]=q[k]+old[k] end
  for _,k in ipairs({'direct','recoveredDirect'}) do for p,n in pairs(old[k]) do add(q[k],p,n) end end
  if old.a then span(q,old.a,old.b) end;s.ledger[from]=nil
 end
 for _,u in pairs(s.unresolved) do if u[from] then add(u,to,u[from]);u[from]=nil end end
 for _,v in pairs(s.history) do if v.key==from then v.key=to end end
 old=s.targetActivity[from];if old then
  local target=s.targetActivity[to] or {};s.targetActivity[to]=target
  for p,v in pairs(old) do local r=target[p];if r then r.weight=r.weight+v.weight;r.count=r.count+v.count;r.first=math.min(r.first,v.first);r.last=math.max(r.last,v.last);r.finish=math.max(r.finish,v.finish) else target[p]=v end end
  s.targetActivity[from]=nil
 end;s.dirty=true
end
local function score(v,q)
 if not v then return 0 end
 local distance=math.max(0,(q.a or v.first)-v.finish,v.first-(q.b or v.finish))
 return positive(v.weight/(1+distance))
end
local function allocate(s,key,q,left,method,learning)
 if left<=0 then return end
 local weights,total,count,lo,hi={},0,0,math.huge,0;local target=s.targetActivity[key] or {}
 for p,v in pairs(s.players) do if p~='SELF' and not v.self then
  local w=score(s.activity[p],q)+score(target[p],q)+(s.direct[p] or 0)/math.max(1,(q.b or s.start)-s.start)
  weights[p]=w;total=total+w;count=count+1;lo=math.min(lo,w);hi=math.max(hi,w)
 end end
 if count==0 then s.unknown=s.unknown+left;return end
 -- Equal weights are not evidence of individual differentiation, even if many signals exist.
 if total<=0 or hi-lo<=math.max(1,hi)*1e-9 then
  total=count;for p in pairs(weights) do weights[p]=1 end;method='fallback'
 end
 for p,w in pairs(weights) do
  local v=left*w/total;credit(s,p,v,method)
  local sig=target[p] or s.activity[p];local k=sig and sig.family
  if k and v>0 then local r=learning[k] or {total=0,n=0};learning[k]=r;r.total=r.total+v;r.n=r.n+1 end
 end
end
function E.flush(s,t,force)
 if not s.dirty and not force then return end
 local previous=s.est;local oldTotal=0;for _,n in pairs(previous) do oldTotal=oldTotal+n end
 s.est={};s.direct={};s.attribution={};s.byMethod={};s.observed=0;s.matched=0;s.windows=0;s.unknown=0;s.fallback=0;s.evidence={};s.unmatched=0
 local residual,learning={},{};local unmatchedDirect,unmatchedOwn=0,0
 -- Direct events are credited even without any HP observation. HP is a second, independent stream.
 for key,q in pairs(s.ledger) do
  local own=math.max(q.own,q.recoveredOwn);local direct={};local total=0
  for p,n in pairs(q.direct) do direct[p]=n end
  for p,n in pairs(q.recoveredDirect) do direct[p]=math.max(direct[p] or 0,n) end
  for p,n in pairs(direct) do add(s.direct,p,n);credit(s,p,n,'named');total=total+n end
  s.observed=s.observed+q.hp;s.windows=s.windows+q.windows
  local matched=math.min(q.hp,own);s.matched=s.matched+matched
  local available=q.hp-matched;local covered=math.min(available,total)
  residual[key]=available-covered
  if key==UNBOUND then unmatchedOwn=own-matched;unmatchedDirect=total-covered end
 end
 -- Unbound events can overlap observed damage anywhere; distribute their coverage once.
 local pool=0;for _,n in pairs(residual) do pool=pool+n end
 local extraOwn=math.min(pool,unmatchedOwn);local extraDirect=math.min(pool-extraOwn,unmatchedDirect)
 local factor=pool>0 and (pool-extraOwn-extraDirect)/pool or 0;s.matched=s.matched+extraOwn
 s.unmatched=math.max(0,s.own-s.matched)
 for key,q in pairs(s.ledger) do
  local n=(residual[key] or 0)*factor
  if n>0 then
   local historical=q.hp>0 and q.gapHP/q.hp or 0
   allocate(s,key,q,n*(1-historical),'ability',learning);allocate(s,key,q,n*historical,'historical',learning)
  end
 end
 s.learnedDamage=learning;s.fallback=s.attribution.fallback or 0
 if oldTotal>0 then local moved=0;for p,n in pairs(previous) do moved=moved+math.max(0,n-(s.est[p] or 0)) end;if moved>1e-6 then s.revisions=s.revisions+1;s.corrected=s.corrected+moved end end
 s.dirty=false
end
function E.seconds(s,t) return math.max(0,(s.stop or t)-s.start) end
function E.unique(players,class) local found;for p,v in pairs(players) do if v.class==class then if found then return nil end;found=p end end;return found end
