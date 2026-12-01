-- Combat Intel: pure Lua health-ledger engine. No group broadcast or hidden APIs.
CombatIntelEngine={}
local E=CombatIntelEngine
local function positive(v) return math.max(0,tonumber(v) or 0) end
function E.new(t)
 return {start=t,stop=nil,own=0,observed=0,matched=0,unknown=0,est={},solo={},ambiguous=0,windows=0,queue={},hits={},signals={},past={},learn={},players={},unmatched=0,history={},historyNext=1,named={},attribution={},byMethod={},historyDropped=0}
end
function E.hit(s,t,key,amount)
 amount=positive(amount);s.own=s.own+amount
 if amount>0 then s.hits[#s.hits+1]={t=t,key=key,left=amount} end
end
function E.loss(s,key,a,b,amount,ambiguous)
 if not key or b<a or amount<=0 then return end
 s.queue[#s.queue+1]={key=key,a=a,b=b,amount=amount,ambiguous=ambiguous}
end
-- Signals represent plausible damage timing, not actual reported damage.
-- Refreshing a persistent signal replaces its interval, not its owner or damage totals.
function E.signal(s,p,key,family,a,b,kind,strength,uncertain)
 if not p or not family or b<a then return end
 local k=p..'|'..(key or '*')..'|'..family..(uncertain and '|pool' or '')
 local old=s.signals[k]
 if old and kind=='pulse' and old.kind=='pulse' and math.abs(a-old.a)<0.12 then return end
 if old then
  old.b=math.min(old.b,a);s.past[#s.past+1]=old;if #s.past>4096 then table.remove(s.past,1);s.historyDropped=s.historyDropped+1 end
 end
 s.signals[k]={p=p,key=key,f=family,a=a,b=b,kind=kind,w=strength or 1,uncertain=uncertain}
end
function E.fade(s,p,key,f,t)
 local k=p..'|'..(key or '*')..'|'..f
 if s.signals[k] then s.signals[k].b=math.min(s.signals[k].b,t) end
 if s.signals[k..'|pool'] then s.signals[k..'|pool'].b=math.min(s.signals[k..'|pool'].b,t) end
end
local function credit(s,p,v,method)
 if v<=0 then return end
 s.est[p]=(s.est[p] or 0)+v
 s.attribution[method]=(s.attribution[method] or 0)+v
 local row=s.byMethod[p] or {};s.byMethod[p]=row;row[method]=(row[method] or 0)+v
end
-- Bounded encounter-local archive; no account data is written.
local HISTORY_LIMIT=4096
local function archive(s,v)
 if s.history[s.historyNext] then s.historyDropped=s.historyDropped+1 end
 s.history[s.historyNext]=v;s.historyNext=s.historyNext%HISTORY_LIMIT+1
end
function E.namedHit(s,p,key,t,amount)
 amount=positive(amount)
 if not key or not p or p=='SELF' or amount<=0 then return end
 if #s.named>=512 then table.remove(s.named,1) end
 s.named[#s.named+1]={p=p,key=key,t=t,left=amount}
end
-- Keep a discovered enemy's stable key across reticle transitions.
function E.rekey(s,from,to)
 if from==to then return end
 for _,list in ipairs({s.hits,s.queue,s.named,s.past,s.history}) do for _,v in pairs(list) do if v.key==from then v.key=to end end end
 local moved={}
 for k,v in pairs(s.signals) do if v.key==from then moved[#moved+1]={k=k,v=v} end end
 for _,m in ipairs(moved) do
  s.signals[m.k]=nil;local v=m.v;v.key=to
  local k=v.p..'|'..to..'|'..v.f..(v.uncertain and '|pool' or '')
  local old=s.signals[k]
  if old and old.a>v.a then v.b=math.min(v.b,old.a);archive(s,v)
  else if old then old.b=math.min(old.b,v.a);archive(s,old) end;s.signals[k]=v end
 end
end
local function namedCredit(s,weights,left)
 local sum=0
 for _,w in pairs(weights) do sum=sum+w end
 local direct=math.min(left,sum)
 if direct>0 then
  for p,w in pairs(weights) do
   local v=direct*w/sum;credit(s,p,v,'named');s.evidence=s.evidence or {};s.evidence[p]=(s.evidence[p] or 0)+v
  end
 end
 return left-direct,direct,sum
end
-- Fallback uses independent evidence, not past fallback allocations, to avoid feedback loops.
local function fallback(s,q,left)
 local weights,total={},0
 local elapsed=math.max(1,q.b-s.start)
 for p,v in pairs(s.players) do
  if p~='SELF' and not v.self and (not s.current or s.current[p]) then
   local role=v.role=='TANK' and 0.25 or v.role=='HEAL' and 0.4 or 1
   local evidence=(s.evidence and s.evidence[p] or 0)/elapsed
   local r=s.shared and s.shared[p]
   local rate=r and r.lastAt and math.abs(q.b-r.lastAt)<=8 and (r.boss or r.rate)
   local w=role*1000+evidence
   if rate and s.shareCoverage and s.shareCount==1 then w=math.max(100,rate+role*100) end
   weights[p]=w;total=total+w
  end
 end
 if total<=0 then s.unknown=s.unknown+left;return end -- no teammate: never inflate personal DPS
 s.split=s.split or {};s.fallback=(s.fallback or 0)+left
 for p,w in pairs(weights) do credit(s,p,left*w/total,'fallback');s.split[p]=true end
end
local function resolve(s,q)
 local left=q.amount
 s.windows=s.windows+1;s.observed=s.observed+left
 -- Match only personal damage on this same observed target. A grace period accounts for event ordering.
 -- Prefer events inside the interval before looking at neighboring timestamps.
 for pass=1,2 do
  for _,h in ipairs(s.hits) do
   local inside=h.t>q.a-0.001 and h.t<=q.b+0.001
   if left>0 and h.left>0 and h.key==q.key and ((pass==1 and inside) or (pass==2 and not inside and h.t>=q.a-0.25 and h.t<=q.b+0.25)) then
    local m=math.min(left,h.left);left=left-m;h.left=h.left-m;s.matched=s.matched+m
   end
  end
 end
 if left<=0 then return end
 for _,h in ipairs(s.hits) do if not h.key and h.t>=q.a-0.25 and h.t<=q.b+0.25 then q.ambiguous=true;break end end
 -- Unresolved personal hits lower confidence but do not erase usable group evidence.
 if q.ambiguous then s.ambiguous=s.ambiguous+left end
 local named,matched={},{}
 for _,h in ipairs(s.named) do
  if h.left>0 and h.key==q.key and h.t>=q.a-.001 and h.t<=q.b+.001 and s.players[h.p] then
   named[h.p]=(named[h.p] or 0)+h.left;matched[#matched+1]=h
  end
 end
 local direct,sum;left,direct,sum=namedCredit(s,named,left)
 if sum>0 then for _,h in ipairs(matched) do h.left=h.left*(1-direct/sum) end end
 if left<=0 then return end
 local candidates={};local count=0;local sole
 local specific={}
 local function overlaps(v) return not v.used and s.players[v.p] and (not s.current or s.current[v.p]) and (not v.key or v.key==q.key) and v.a<=q.b+0.08 and v.b>=q.a-0.08 end
 local function mark(v) if overlaps(v) and not v.uncertain then specific[v.f]=true end end
 for _,v in pairs(s.signals) do mark(v) end
 for _,v in ipairs(s.past) do mark(v) end
 local function consider(v)
  if overlaps(v) and not (v.uncertain and specific[v.f]) then
   local dt=math.max(0.05,math.min(q.b,v.b)-math.max(q.a,v.a))
   local learned=not v.uncertain and s.learn[v.p..'|'..v.f]
   local weight=v.w*(v.kind=='pulse' and 1 or math.min(1,dt/0.2))
   if learned then weight=weight*math.max(0.2,math.min(5,learned/5000)) end
   local c=candidates[v.p]
   if not c then c={w=0,signals={}};candidates[v.p]=c;count=count+1;sole=v.p end
   c.w=c.w+weight;c.signals[#c.signals+1]=v
  end
 end
 for _,v in pairs(s.signals) do consider(v) end
 for _,v in ipairs(s.past) do consider(v) end
 if count==0 then fallback(s,q,left);return end
 -- Allocate the entire remaining budget, using evidence weights.
 local uncertain=q.ambiguous or false;for _,c in pairs(candidates) do for _,sig in ipairs(c.signals) do if sig.uncertain then uncertain=true end end end
 local allocated=left;local total=0
 -- Shared rates use the sender's fight clock. They are only soft priors in ambiguous
 -- single-target windows, not exact per-hit subtraction. Never change isolated allocations.
 if count>1 and s.shareCoverage and s.shareCount==1 and s.shared then
  local elapsed=q.b-s.start
  if elapsed>=3 then
   for p,c in pairs(candidates) do
    local r=s.shared[p];local prior=(s.est[p] or 0)/elapsed
    if r and r.lastAt and math.abs(q.b-r.lastAt)<=8 and prior>=1000 then
     local rate=r.boss or r.rate
     if rate and rate>0 then c.w=c.w*math.max(.5,math.min(2,math.sqrt(rate/prior))) end
    end
   end
  end
 end
 for _,c in pairs(candidates) do total=total+c.w end
 if total<=0 then fallback(s,q,left);return end
 for p,c in pairs(candidates) do
  local v=allocated*c.w/total;credit(s,p,v,'ability')
  if not uncertain then s.evidence=s.evidence or {};s.evidence[p]=(s.evidence[p] or 0)+v end
  if count>1 or uncertain then s.split=s.split or {};s.split[p]=true end
  if not uncertain and count==1 then s.solo[p]=(s.solo[p] or 0)+v end
  if not uncertain and count==1 and #c.signals==1 then
   local sig=c.signals[1];local k=p..'|'..sig.f
   s.learn[k]=s.learn[k] and (0.85*s.learn[k]+0.15*v) or v
  end
  for _,sig in ipairs(c.signals) do if sig.uncertain then s.split=s.split or {};s.split[p]=true end;if sig.kind=='pulse' then sig.used=true end end
 end
 if count>1 then s.ambiguous=s.ambiguous+allocated end
end
function E.flush(s,t,force)
 local keep={}
 for _,q in ipairs(s.queue) do if force or t-q.b>=0.35 then resolve(s,q) else keep[#keep+1]=q end end
 s.queue=keep
 local hkeep={};for _,h in ipairs(s.hits) do if h.left>0 and t-h.t<=2 then hkeep[#hkeep+1]=h elseif h.left>0 then s.unmatched=s.unmatched+h.left end end;s.hits=hkeep
 for k,v in pairs(s.signals) do if t-v.b>2 then archive(s,v);s.signals[k]=nil end end
 local past={};for _,v in ipairs(s.past) do if t-v.b<=2 then past[#past+1]=v else archive(s,v) end end;s.past=past
 local named={};for _,v in ipairs(s.named) do if v.left>0 and t-v.t<=2 then named[#named+1]=v end end;s.named=named
end
-- A closed off-target interval has its own personal ledger. Never rematch short-window hits.
function E.recover(s,key,a,b,amount,personal,evidence)
 if not key or b<a or amount<=0 then return end
 local matched=math.min(amount,positive(personal));s.observed=s.observed+amount;s.matched=s.matched+matched;s.windows=s.windows+1
 local remaining=amount-matched
 if remaining<=0 then return end
 local named={}
 for p,v in pairs(evidence or {}) do if p~='SELF' and s.players[p] and v>0 then named[p]=v end end
 remaining=namedCredit(s,named,remaining)
 if remaining<=0 then return end
 -- Integrate the same timing/learned ability evidence across the closed interval.
 -- Specific evidence supersedes class pools only when their time intervals overlap.
 local candidates={};local specific={};local weights,total={},0
 local function collect(v)
  if v.p~='SELF' and s.players[v.p] and (not v.key or v.key==key) and v.a<b and v.b>a and not (v.kind=='pulse' and v.used) then
   candidates[#candidates+1]=v
   if not v.uncertain then local list=specific[v.f] or {};specific[v.f]=list;list[#list+1]=v end
  end
 end
 for _,v in pairs(s.history) do collect(v) end
 for _,v in ipairs(s.past) do collect(v) end
 for _,v in pairs(s.signals) do collect(v) end
 for _,v in ipairs(candidates) do
  local lo,hi=math.max(a,v.a),math.min(b,v.b)
  local duration=math.max(0,hi-lo)
  if v.uncertain then
   -- Merge overlaps so two specific signals cannot subtract the same time twice.
   local cuts={};for _,x in ipairs(specific[v.f] or {}) do local l,r=math.max(lo,x.a),math.min(hi,x.b);if r>l then cuts[#cuts+1]={l,r} end end
   table.sort(cuts,function(x,y)return x[1]<y[1] end)
   local cursor=lo;for _,x in ipairs(cuts) do if x[2]>cursor then duration=duration-math.max(0,x[2]-math.max(cursor,x[1]));cursor=x[2] end end
  end
  if duration>0 then
   local learned=not v.uncertain and s.learn[v.p..'|'..v.f]
   local weight=v.w*(v.kind=='pulse' and math.min(1,duration/math.max(.05,v.b-v.a)) or duration/.2)
   if learned then weight=weight*math.max(.2,math.min(5,learned/5000)) end
   if not v.key then weight=weight*.35 end
   weights[v.p]=(weights[v.p] or 0)+weight;total=total+weight
  end
 end
 if total>0 then
  for p,w in pairs(weights) do credit(s,p,remaining*w/total,'historical');s.split=s.split or {};s.split[p]=true end
 else fallback(s,{key=key,a=a,b=b},remaining) end
end
function E.seconds(s,t) return math.max(0,(s.stop or t)-s.start) end
function E.unique(players,class)
 if not class then return nil end
 local found
 for p,v in pairs(players) do if v.class==class then if found then return nil end;found=p end end
 return found
end
