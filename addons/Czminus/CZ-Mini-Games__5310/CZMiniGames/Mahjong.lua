-- Four-player room mahjong. All points are purely in-memory game scores, never ESO currency.
-- Based on conventional thirteen-tile play; see G.rules for variant-specific limits.
local C=CZMiniGames
C.PartyGames=C.PartyGames or {}
local G={min=4,max=4,ai=true,title={"麻将","Mahjong"},variants={{"国标麻将（简化计番）","MCR-inspired (subset scoring)"},{"大众十三张","Casual 13 tiles"},{"四川麻将 · 血战","Sichuan Blood Battle"},{"北方推倒胡","Northern Push-down"}}}
C.PartyGames.mahjong=G
local floor,min,max=math.floor,math.min,math.max
local A={DISCARD=1,HU=2,CHI=3,PENG=4,GANG=5,PASS=6,ANGANG=7,ADDGANG=8,MISSING=9,EXCHANGE=10}
G.actions=A
local namesZH,namesEN={},{}
local suitZH={"万","筒","条"};local suitEN={"W","D","B"}
for i=1,27 do local s=floor((i-1)/9)+1;local n=(i-1)%9+1;namesZH[i]=n..suitZH[s];namesEN[i]=n..suitEN[s] end
for i,v in ipairs({"东","南","西","北","中","发","白","春","夏","秋","冬","梅","兰","竹","菊"}) do namesZH[i+27]=v end
for i,v in ipairs({"E","S","W","N","R","G","Wh","Sp","Su","Au","Wi","Pl","Or","Ba","Ch"}) do namesEN[i+27]=v end
local function copy(a)local t={} for i,v in ipairs(a or {}) do t[i]=v end return t end
local function suit(i)return i<=27 and floor((i-1)/9)+1 or 0 end
local function rank(i)return i<=27 and (i-1)%9+1 or 0 end
local function terminal(i)return i>27 or rank(i)==1 or rank(i)==9 end
local function nextseat(p)return p%4+1 end
local function active(s,p)return not s.won[p] end
local function nextactive(s,p)for _=1,4 do p=nextseat(p);if active(s,p) then return p end end end
local function add(a,v)a[#a+1]=v;table.sort(a)end
local function count(a,v)local n=0 for _,x in ipairs(a) do if x==v then n=n+1 end end return n end
local function remove(a,v,n)for _=1,n or 1 do local ok=false;for i,x in ipairs(a) do if x==v then table.remove(a,i);ok=true;break end end;if not ok then return false end end return true end
local function counts(a)local c={}for i=1,34 do c[i]=0 end;for _,v in ipairs(a)do if c[v]~=nil then c[v]=c[v]+1 end end;return c end
local function rand(s,n)s.rng=s.rng*48271%2147483647;return floor(s.rng/2147483647*n)+1 end
local function transfer(s,from,to,n) if from~=to and n>0 then s.scores[from]=s.scores[from]-n;s.scores[to]=s.scores[to]+n;s.delta[from]=s.delta[from]-n;s.delta[to]=s.delta[to]+n end end
local function wallleft(s)return max(0,s.tail-s.head+1)end
local function missing(s,p,h)
    if s.variant~=3 then return false end
    local ms=s.missing[p];if not ms then return false end
    for _,v in ipairs(h or s.hands[p])do if suit(v)==ms then return true end end
    return false
end
local function drawTile(s,p,replacement)
    while s.head<=s.tail do
        local v
        if replacement then v=s.wall[s.tail];s.tail=s.tail-1 else v=s.wall[s.head];s.head=s.head+1 end
        if v>34 then s.flowers[p][#s.flowers[p]+1]=v;replacement=true
        else add(s.hands[p],v);return v end
    end
end
-- Enumerate legal decompositions without mutating input. Only 14 effective tiles possible.
local function decompositions(hand,need)
    if #hand~=need*3+2 then return {} end
    local c=counts(hand);local out={};local work={}
    local function dfs(groups,pair)
        local t;for k=1,34 do if c[k]>0 then t=k;break end end
        if not t then if groups==need then local m={};for i,x in ipairs(work) do m[i]={kind=x.kind,tile=x.tile,closed=true} end;out[#out+1]={kind="regular",pair=pair,groups=m} end;return end
        if groups>=need then return end
        if c[t]>=3 then c[t]=c[t]-3;work[#work+1]={kind="peng",tile=t};dfs(groups+1,pair);work[#work]=nil;c[t]=c[t]+3 end
        if suit(t)>0 and rank(t)<=7 and c[t+1]>0 and c[t+2]>0 then
            c[t],c[t+1],c[t+2]=c[t]-1,c[t+1]-1,c[t+2]-1;work[#work+1]={kind="chi",tile=t};dfs(groups+1,pair);work[#work]=nil;c[t],c[t+1],c[t+2]=c[t]+1,c[t+1]+1,c[t+2]+1
        end
    end
    for i=1,34 do if c[i]>=2 then c[i]=c[i]-2;dfs(0,i);c[i]=c[i]+2 end end
    if need==4 then
        local pairs,ok=0,true
        for i=1,34 do if c[i]%2~=0 then ok=false end;pairs=pairs+c[i]/2 end
        if ok and pairs==7 then out[#out+1]={kind="pairs",groups={}} end
        local orphans={[1]=true,[9]=true,[10]=true,[18]=true,[19]=true,[27]=true}
        for i=28,34 do orphans[i]=true end
        local distinct,dupes,valid=0,0,true
        for i=1,34 do if orphans[i] then if c[i]>0 then distinct=distinct+1;dupes=dupes+c[i]-1 end elseif c[i]>0 then valid=false end end
        if valid and distinct==13 and dupes==1 then out[#out+1]={kind="orphans",groups={}} end
    end
    return out
end
G.decompositions=decompositions
local function combined(s,p,h)
    local all=copy(h)
    for _,m in ipairs(s.melds[p]) do if m.kind=="chi" then for i=0,2 do all[#all+1]=m.tile+i end else for i=1,m.kind=="gang" and 4 or 3 do all[#all+1]=m.tile end end end
    return all
end
local function comp(all)
    local su,ns,hon,drag,wind={},0,0,0,0
    local onlyterm,onlyhon,onlyend,onlysimple,green,low,mid,high,lower4,upper4=true,true,true,true,true,true,true,true,true,true
    for _,v in ipairs(all) do local si=suit(v);local r=rank(v)
        if si>0 then if not su[si] then ns=ns+1;su[si]=true end;onlyhon=false else hon=hon+1;onlyterm=false;if v>=32 then drag=drag+1 else wind=wind+1 end end
        if not terminal(v) then onlyend=false;onlyterm=false end
        if terminal(v) then onlysimple=false end
        if not (v==20 or v==21 or v==22 or v==24 or v==26 or v==33) then green=false end
        if si==0 or r>3 then low=false end;if si==0 or r<4 or r>6 then mid=false end;if si==0 or r<7 then high=false end
        if si==0 or r>4 then lower4=false end;if si==0 or r<6 then upper4=false end
    end
    return {ns=ns,su=su,hon=hon,drag=drag,wind=wind,onlyterm=onlyterm,onlyhon=onlyhon,onlyend=onlyend,onlysimple=onlysimple,green=green,low=low,mid=mid,high=high,lower4=lower4,upper4=upper4}
end
local function allGroups(s,p,d)
    local m=copy(s.melds[p]);for _,x in ipairs(d.groups)do m[#m+1]=x end;return m
end
local function mcrScore(s,p,d,h,selfdraw,winning,method)
    -- A conservative, explicitly documented subset, not a complete 81-fan tournament arbiter.
    local all=combined(s,p,h);local z=comp(all);local c=counts(all);local groups=allGroups(s,p,d)
    local f,list=0,{}
    local function fan(n,zh,en) f=f+n;list[#list+1]={n,zh,en} end
    if d.kind=="orphans" then fan(88,"十三幺","Thirteen orphans")
    elseif d.kind=="pairs" then
        local shifted=false
        for a=1,27 do if rank(a)<=3 then shifted=true;for i=a,a+6 do if c[i]~=2 then shifted=false end end;if shifted then break end end end
        if shifted then fan(88,"连七对","Seven shifted pairs") else fan(24,"七对","Seven pairs") end
        if not shifted then if z.onlyhon then fan(64,"字一色","All honors") elseif z.ns==1 and z.hon==0 then fan(24,"清一色","Full flush") elseif z.ns==1 then fan(6,"混一色","Half flush") elseif z.onlysimple then fan(2,"断幺","All simples") end end
    else
        local ch,pungs,kongs,closedK,closedP,dragonP,windP=0,0,0,0,0,0,0
        local chow,pung={},{};local closed=true
        local outdoor=terminal(d.pair);local allFives=rank(d.pair)==5;local allEven=rank(d.pair)>0 and rank(d.pair)%2==0
        for _,m in ipairs(groups) do local v=m.tile;local si=suit(v);local r=rank(v)
            if not m.closed then closed=false end
            if m.kind=="chi" then ch=ch+1;chow[v]=(chow[v] or 0)+1;if r~=1 and r~=7 then outdoor=false end;if not (r>=3 and r<=5) then allFives=false end;allEven=false
            else pungs=pungs+1;pung[v]=true;if m.kind=="gang" then kongs=kongs+1;if m.closed then closedK=closedK+1 end end
                if m.closed and (selfdraw or v~=winning or count(h,v)<3) then closedP=closedP+1 end
                if v>=32 then dragonP=dragonP+1 elseif v>=28 then windP=windP+1 end
                if not terminal(v) then outdoor=false end;if r~=5 then allFives=false end;if r==0 or r%2~=0 then allEven=false end
            end
        end
        -- Major exclusive composition; avoid counting implied lesser patterns.
        local strong=false
        if windP==4 then fan(88,"大四喜","Big four winds");strong=true
        elseif dragonP==3 then fan(88,"大三元","Big three dragons");strong=true
        elseif windP==3 and d.pair>=28 and d.pair<=31 then fan(64,"小四喜","Little four winds");strong=true
        elseif dragonP==2 and d.pair>=32 then fan(64,"小三元","Little three dragons");strong=true
        end
        local noPungBonus=false;local composition=false
        if z.green then fan(88,"绿一色","All green");composition=true
        elseif z.onlyhon then fan(64,"字一色","All honors");composition=true;noPungBonus=true
        elseif z.onlyterm then fan(64,"清幺九","All terminals");composition=true;noPungBonus=true
        elseif z.onlyend then fan(32,"混幺九","All terminals and honors");composition=true;noPungBonus=true
        elseif allEven and pungs==4 then fan(24,"全双刻","All even pungs");composition=true;noPungBonus=true
        elseif z.low then fan(24,"全小","Lower tiles");composition=true
        elseif z.mid then fan(24,"全中","Middle tiles");composition=true
        elseif z.high then fan(24,"全大","Upper tiles");composition=true
        elseif allFives then fan(16,"全带五","All fives");composition=true
        elseif z.lower4 then fan(12,"小于五","Lower four");composition=true
        elseif z.upper4 then fan(12,"大于五","Upper four");composition=true end
        if not composition then
            if z.ns==1 and z.hon==0 then fan(24,"清一色","Full flush")
            elseif z.ns==1 then fan(6,"混一色","Half flush")
            elseif z.ns==3 and z.drag>0 and z.wind>0 then fan(6,"五门齐","All types")
            elseif z.ns==2 then fan(1,"缺一门","One voided suit") end
        end
        if not strong and not z.onlyhon then
            if dragonP==2 then fan(6,"双箭刻","Two dragon pungs") elseif dragonP==1 then fan(2,"箭刻","Dragon pung") end
            if windP==3 then fan(12,"三风刻","Big three winds") else
                local own=28+(p-s.dealer)%4;local round=28+floor((s.round-1)/4)%4
                if pung[own] then fan(2,"门风刻","Seat wind pung") end;if pung[round] then fan(2,"圈风刻","Round wind pung") end
            end
        end
        if kongs==4 then fan(88,"四杠","Four kongs") elseif kongs==3 then fan(32,"三杠","Three kongs") elseif closedK==2 then fan(8,"双暗杠","Two concealed kongs") elseif kongs==2 and closedK==0 then fan(4,"双明杠","Two exposed kongs") elseif kongs>0 then if closedK>0 then fan(2*closedK,"暗杠","Concealed kong") end;if kongs>closedK then fan(kongs-closedK,"明杠","Exposed kong") end end
        if closedP==4 then fan(64,"四暗刻","Four concealed pungs");noPungBonus=true elseif closedP==3 then fan(16,"三暗刻","Three concealed pungs") elseif closedP==2 then fan(2,"双暗刻","Two concealed pungs") end
        if pungs==4 and not noPungBonus and windP~=4 then fan(6,"碰碰和","All pungs") elseif ch==4 and d.pair<=27 then fan(2,"平和","All chows") end
        if outdoor and not z.onlyend and not composition then fan(4,"全带幺","Outside hand") end
        if not composition and z.onlysimple then fan(2,"断幺","All simples") end
        -- Sequence hierarchy, one dominant relationship (without double-use of its sets).
        local best,zh,en=0,"",""
        local function candidate(n,a,b)if n>best then best,zh,en=n,a,b end end
        for si=0,2 do local off=si*9
            if chow[off+1]==2 and chow[off+7]==2 and d.pair==off+5 then candidate(64,"一色双龙会","Pure terminal chows") end
            for r=1,7 do local n=chow[off+r] or 0;if n==4 then candidate(48,"一色四同顺","Quadruple chow") elseif n==3 then candidate(24,"一色三同顺","Pure triple chow") elseif n==2 then candidate(1,"一般高","Pure double chow") end end
            if chow[off+1] and chow[off+4] and chow[off+7] then candidate(16,"清龙","Pure straight") end
            for dlt=1,2 do for r=1,7-2*dlt do if chow[off+r] and chow[off+r+dlt] and chow[off+r+2*dlt] then candidate(16,"一色三步高","Pure shifted chows")if r+3*dlt<=7 and chow[off+r+3*dlt] then candidate(32,"一色四步高","Four pure shifted chows")end end end end
            for r=1,4 do if chow[off+r] and chow[off+r+3] then candidate(1,"连六","Short straight") end end
            if chow[off+1] and chow[off+7] then candidate(1,"老少副","Two terminal chows") end
            for r=1,7 do if pung[off+r] and pung[off+r+1] and pung[off+r+2] then candidate(24,"一色三节高","Pure shifted pungs");if pung[off+r+3] and r<=6 then candidate(48,"一色四节高","Four shifted pungs") end end end
        end
        for r=1,7 do local m=0;for si=0,2 do if chow[si*9+r] then m=m+1 end end;if m==3 then candidate(8,"三色三同顺","Mixed triple chow")elseif m==2 then candidate(1,"喜相逢","Mixed double chow") end end
        for r=1,9 do local m=0;for si=0,2 do if pung[si*9+r] then m=m+1 end end;if m==3 then candidate(16,"三同刻","Triple pungs")elseif m==2 then candidate(2,"双同刻","Double pung")end end
        for a=0,2 do for b=0,2 do if a~=b then local c3=3-a-b
            if chow[a*9+1] and chow[b*9+4] and chow[c3*9+7] then candidate(8,"花龙","Mixed straight") end
            for r=1,5 do if chow[a*9+r] and chow[b*9+r+1] and chow[c3*9+r+2] then candidate(6,"三色三步高","Mixed shifted chows") end end
            for r=1,7 do if pung[a*9+r] and pung[b*9+r+1] and pung[c3*9+r+2] then candidate(8,"三色三节高","Mixed shifted pungs") end end
        end end end
        if best>0 then fan(best,zh,en) end
        if f<88 and closed then if selfdraw then fan(4,"不求人","Fully concealed self-draw") else fan(2,"门前清","Concealed hand") end elseif selfdraw then fan(1,"自摸","Self-draw") end
        if not composition and z.hon==0 and z.ns>1 and not z.onlysimple and ch~=4 then fan(1,"无字","No honors") end
    end
    if method=="rob" then fan(8,"抢杠和","Robbing the kong") elseif method=="kong" then fan(8,"杠上开花","Kong replacement") elseif wallleft(s)==0 then fan(8,selfdraw and "妙手回春" or "海底捞月",selfdraw and "Last tile draw" or "Last discard") end
    if f==0 then fan(8,"无番和","Chicken hand") end
    return f,list
end
local function sichuanScore(s,p,d,h,selfdraw,method)
    local all=combined(s,p,h);local z=comp(all);local f,list=0,{}
    local function fan(n,zh,en) f=f+n;list[#list+1]={n,zh,en} end
    if d.kind=="pairs" then fan(2,"七对","Seven pairs") else
        local allPung=true;for _,m in ipairs(allGroups(s,p,d))do if m.kind=="chi" then allPung=false end end
        if allPung then fan(1,"碰碰胡","All pungs") end
        if #s.melds[p]==4 then fan(1,"金钩钓","Single pair") end
    end
    if z.ns==1 then fan(2,"清一色","Full flush") end
    local c=counts(all);for i=1,27 do if c[i]==4 then fan(1,"根","Root") end end
    if method=="kong" then fan(1,"杠上花","Kong draw") elseif method=="rob" then fan(1,"抢杠胡","Robbing kong") end
    if selfdraw then fan(1,"自摸","Self draw") end
    return min(5,f),list
end
local function evaluate(s,p,tile,selfdraw,method)
    if not active(s,p) then return end
    local h=copy(s.hands[p]);if tile then h[#h+1]=tile end
    if missing(s,p,h) then return end
    local dec=decompositions(h,4-#s.melds[p]);local best,win
    local winning=tile or s.drawnTile
    for _,d in ipairs(dec)do if d.kind~="orphans" or s.variant~=3 then
        local f,l
        if s.variant==1 then f,l=mcrScore(s,p,d,h,selfdraw,winning,method)
        elseif s.variant==3 then f,l=sichuanScore(s,p,d,h,selfdraw,method)
        else f,l=0,{} end
        if (s.variant~=1 or f>=8) and (not best or f>best) then best=f;win={fan=f,patterns=l,kind=d.kind,flowers=#s.flowers[p],value=s.variant==1 and f+#s.flowers[p] or s.variant==3 and 2^f or s.variant==4 and (selfdraw and 20 or 10) or 10} end
    end end
    return win
end
G.evaluate=evaluate
local function legalDiscard(s,p,v)
    if v<1 or v>34 or count(s.hands[p],v)==0 then return false end
    if missing(s,p) and suit(v)~=s.missing[p] then return false end
    return true
end
local function finish(s,why)s.done=true;s.phase="done";s.reason=why;s.turn=0 end
local function readyValue(s,p)
    local best=0;local all=combined(s,p,s.hands[p]);local c=counts(all)
    for v=1,27 do if c[v]<4 then local e=evaluate(s,p,v,false,"ready");if e and e.value>best then best=e.value end end end
    return best
end
local function exhaustive(s)
    if s.variant==3 then
        local ready,pigs={},{}
        for p=1,4 do if active(s,p) then pigs[p]=missing(s,p);if not pigs[p] then ready[p]=readyValue(s,p) end end end
        for p=1,4 do if active(s,p) then for q=1,4 do if p~=q and active(s,q) then
            if pigs[p] and not pigs[q] then transfer(s,p,q,32)
            elseif not pigs[p] and (ready[p] or 0)==0 and (ready[q] or 0)>0 then transfer(s,p,q,ready[q]) end
        end end end end
    end
    finish(s,"wall")
end
local function beginTurn(s,p,kong)
    if not p then return finish(s,"wins") end
    s.pending=nil;s.turn=p;s.phase="discard";s.drawn=true;s.kongDraw=not not kong
    s.drawnTile=drawTile(s,p,kong)
    if not s.drawnTile then exhaustive(s) end
end
local function payoff(s,p,from,e)
    if s.variant==1 then for q=1,4 do if q~=p then transfer(s,q,p,8+((from==0 or q==from) and e.value or 0)) end end
    elseif from==0 then for q=1,4 do if q~=p and active(s,q) then transfer(s,q,p,e.value) end end
    else transfer(s,from,p,e.value) end
    s.won[p]=true;s.winners[#s.winners+1]={seat=p,from=from,fan=e.fan,value=e.value,patterns=e.patterns,kind=e.kind,flowers=e.flowers}
end
-- Explicit, bounded kong settlements; MCR/casual profiles do not transfer for kongs.
local function kongPay(s,p,from,kind)
    if s.variant~=3 and s.variant~=4 then return end
    local b=s.variant==3 and 1 or 10
    if kind=="direct" then transfer(s,from,p,2*b*(s.variant==3 and 1 or .5))
    else for q=1,4 do if q~=p and active(s,q) then transfer(s,q,p,b*(kind=="concealed" and 2 or 1)) end end end
end
local function popDiscard(s,p,v)
    local a=s.rivers[p];if a[#a]==v then table.remove(a) end
end
local function chiStarts(s,p,v)
    local r=rank(v);local a={}
    if (s.variant~=1 and s.variant~=2) or r==0 then return a end
    for k=max(1,r-2),min(7,r)do local st=v-r+k;local ok=true
        for i=st,st+2 do if i~=v and count(s.hands[p],i)==0 then ok=false end end
        if ok then a[#a+1]=st end
    end
    return a
end
local function options(s,p,v,from,rob)
    local h=s.hands[p];local a={}
    if not active(s,p) or p==from then return a end
    if evaluate(s,p,v,false,rob and "rob" or nil) then a[#a+1]={A.HU,0} end
    if not rob and not missing(s,p) and (s.variant~=3 or suit(v)~=s.missing[p]) then
        if count(h,v)>=3 and wallleft(s)>0 then a[#a+1]={A.GANG,0} end
        if count(h,v)>=2 then a[#a+1]={A.PENG,0} end
        if p==nextactive(s,from) then for _,i in ipairs(chiStarts(s,p,v))do a[#a+1]={A.CHI,i} end end
    end
    if #a>0 then a[#a+1]={A.PASS,0} end
    return a
end
local function applyClaim(s,seat,k,v,st,from,rob)
    if rob then return end
    popDiscard(s,from,v)
    if k==A.CHI then for i=st,st+2 do if i~=v then remove(s.hands[seat],i) end end;s.melds[seat][#s.melds[seat]+1]={kind="chi",tile=st,from=from,closed=false}
    elseif k==A.PENG then remove(s.hands[seat],v,2);s.melds[seat][#s.melds[seat]+1]={kind="peng",tile=v,from=from,closed=false}
    elseif k==A.GANG then remove(s.hands[seat],v,3);s.melds[seat][#s.melds[seat]+1]={kind="gang",tile=v,from=from,closed=false};kongPay(s,seat,from,"direct");beginTurn(s,seat,true);return end
    s.phase="discard";s.turn=seat;s.drawn=false;s.drawnTile=nil;s.kongDraw=false;s.pending=nil
end
local function resolve(s)
    local p=s.pending;local from,v,rob=p.from,p.tile,p.rob
    local winners,choice,priority={},{},0
    for _,q in ipairs(p.order)do local x=p.answers[q]
        if x and x[1]==A.HU then winners[#winners+1]=q
        elseif x then local pr=x[1]==A.GANG and 3 or x[1]==A.PENG and 3 or x[1]==A.CHI and 1 or 0;if pr>priority then priority=pr;choice={q,x[1],x[2]} end end
    end
    if #winners>0 then
        if rob then remove(s.hands[from],v) else popDiscard(s,from,v) end
        for _,q in ipairs(winners) do
            local e=evaluate(s,q,v,false,rob and "rob" or nil)
            if e then payoff(s,q,from,e);s.lastWinTile=v end
            if s.variant~=3 then break end
        end
        s.pending=nil
        if s.variant~=3 or #s.winners>=3 then finish(s,"wins") else beginTurn(s,nextactive(s,from),false) end
    elseif rob then
        remove(s.hands[from],v);local m=s.melds[from][p.meld];m.kind="gang";kongPay(s,from,0,"added");beginTurn(s,from,true)
    elseif priority>0 then applyClaim(s,choice[1],choice[2],v,choice[3],from,false)
    else beginTurn(s,nextactive(s,from),false) end
end
local function advanceReply(s)
    local p=s.pending
    while p.cursor<=#p.order do local q=p.order[p.cursor];if #p.opts[q]>0 then s.turn=q;s.phase="respond";return end;p.cursor=p.cursor+1 end
    resolve(s)
end
local function respond(s,from,v,rob,meld)
    local p={from=from,tile=v,rob=rob,meld=meld,order={},opts={},answers={},cursor=1}
    local q=from;for _=1,3 do q=nextseat(q);p.order[#p.order+1]=q;p.opts[q]=options(s,q,v,from,rob) end
    s.pending=p;advanceReply(s)
end
local function startPlay(s)beginTurn(s,s.dealer,false)end
local function unpackExchange(a)return {a%64,floor(a/64)%64,floor(a/4096)%64}end
local function packExchange(a)return a[1]+a[2]*64+a[3]*4096 end
local function validExchange(s,p,a)
    local v=unpackExchange(a);if a>=262144 or suit(v[1])==0 or v[1]<1 then return end
    local h=copy(s.hands[p]);for _,i in ipairs(v) do if i<1 or i>27 or suit(i)~=suit(v[1]) or not remove(h,i) then return end end
    return v
end
local function finishExchange(s)
    for p=1,4 do for _,v in ipairs(s.exchange[p])do remove(s.hands[p],v) end end
    for p=1,4 do local q=(p-1+s.exchangeDirection)%4+1;for _,v in ipairs(s.exchange[p])do add(s.hands[q],v) end end
    s.phase="missing";s.turn=s.dealer;s.setupCount=0
end
function G.new(n,seed,variant,previousState)
    local v=floor(tonumber(variant) or 1);if v<1 or v>4 then v=1 end
    local prev=previousState and previousState.done and previousState.variant==v and previousState or nil
    local s={variant=v,round=prev and prev.round+1 or 1,rng=floor((tonumber(seed) or 1)%2147483646)+1,
        scores={},delta={0,0,0,0},hands={},melds={},rivers={},flowers={},wall={},missing={},exchange={},won={},winners={},turn=1,done=false,serial=0,setupCount=0}
    s.dealer=prev and nextseat(prev.dealer) or 1
    for i=1,4 do s.scores[i]=prev and prev.scores[i] or 500;s.hands[i]={};s.melds[i]={};s.rivers[i]={};s.flowers[i]={} end
    for i=1,v==3 and 27 or 34 do for _=1,4 do s.wall[#s.wall+1]=i end end
    if v==1 then for i=35,42 do s.wall[#s.wall+1]=i end end
    for i=#s.wall,2,-1 do local j=rand(s,i);s.wall[i],s.wall[j]=s.wall[j],s.wall[i] end
    s.head=1;s.tail=#s.wall
    for i=1,13 do for p=1,4 do drawTile(s,p,false) end end
    if v==3 then s.exchangeDirection=rand(s,3);s.phase="exchange";s.turn=s.dealer else startPlay(s) end
    return s
end
function G.legal(s,p)
    local a={}
    if s.done or s.turn~=p or not active(s,p) then return a end
    if s.phase=="respond" then return s.pending.opts[p] or a end
    if s.phase=="missing" then return {{A.MISSING,1},{A.MISSING,2},{A.MISSING,3}} end
    if s.phase=="exchange" then return a end
    if s.phase~="discard" then return a end
    if s.drawn and evaluate(s,p,nil,true,s.kongDraw and "kong" or nil) then a[#a+1]={A.HU,0} end
    local h=s.hands[p];local seen={}
    for _,v in ipairs(h)do if not seen[v] then
        seen[v]=true;if legalDiscard(s,p,v) then a[#a+1]={A.DISCARD,v} end
        if s.drawn and not missing(s,p) and (s.variant~=3 or suit(v)~=s.missing[p]) and wallleft(s)>0 then
            if count(h,v)==4 then a[#a+1]={A.ANGANG,v} end
            for _,m in ipairs(s.melds[p])do if m.kind=="peng" and m.tile==v then a[#a+1]={A.ADDGANG,v} end end
        end
    end end
    return a
end
local function int(x)return type(x)=="number" and x>=0 and x<=16777215 and x==floor(x)end
function G.act(s,p,action,a,b)
    a=a or 0;b=b or 0
    if not int(p) or not int(action) or not int(a) or not int(b) or b~=0 or s.done or p~=s.turn or not active(s,p) then return false end
    if s.phase=="exchange" then
        if action~=A.EXCHANGE then return false end
        local v=validExchange(s,p,a);if not v then return false end
        s.exchange[p]=v;s.setupCount=s.setupCount+1
        if s.setupCount==4 then finishExchange(s) else s.turn=nextseat(p) end
    else
        local allowed=false;for _,x in ipairs(G.legal(s,p))do if x[1]==action and x[2]==a then allowed=true;break end end;if not allowed then return false end
        if s.phase=="missing" then
            s.missing[p]=a;s.setupCount=s.setupCount+1
            if s.setupCount==4 then startPlay(s) else s.turn=nextseat(p) end
        elseif s.phase=="respond" then
            local q=s.pending;q.answers[p]={action,a};q.cursor=q.cursor+1;advanceReply(s)
        elseif action==A.DISCARD then
            remove(s.hands[p],a);s.rivers[p][#s.rivers[p]+1]=a;s.lastDiscard={p,a};s.drawn=false;s.drawnTile=nil;s.kongDraw=false;respond(s,p,a,false)
        elseif action==A.HU then
            local e=evaluate(s,p,nil,true,s.kongDraw and "kong" or nil);if not e then return false end
            payoff(s,p,0,e);s.lastWinTile=s.drawnTile
            if s.variant~=3 or #s.winners>=3 then finish(s,"wins") else beginTurn(s,nextactive(s,p),false) end
        elseif action==A.ANGANG then
            remove(s.hands[p],a,4);s.melds[p][#s.melds[p]+1]={kind="gang",tile=a,closed=true,from=p};kongPay(s,p,0,"concealed");beginTurn(s,p,true)
        elseif action==A.ADDGANG then
            for i,m in ipairs(s.melds[p])do if m.kind=="peng" and m.tile==a then respond(s,p,a,true,i);break end end
        else return false end
    end
    s.serial=s.serial+1;s.lastAction={action=action,seat=p,tile=a}
    return true
end
-- AI keeps pairs/complete sets/connectors and discards isolated tiles. No opponent-hand inspection.
function G.aiMove(s,p,level)
    if s.done or p~=s.turn then return end
    local h=s.hands[p]
    if s.phase=="exchange" then
        local best,sel
        for si=1,3 do local a={};for _,v in ipairs(h)do if suit(v)==si then a[#a+1]=v end end
            if #a>=3 and (not best or #a<best) then best=#a;sel={a[1],a[2],a[3]} end
        end
        if sel then return A.EXCHANGE,packExchange(sel),0 end
    elseif s.phase=="missing" then
        local a={0,0,0};for _,v in ipairs(h)do a[suit(v)]=a[suit(v)]+1 end;local b=1;for i=2,3 do if a[i]<a[b] then b=i end end;return A.MISSING,b,0
    end
    local allowed=G.legal(s,p)
    for _,a in ipairs(allowed)do if a[1]==A.HU then return a[1],a[2],0 end end
    for _,a in ipairs(allowed)do if a[1]==A.GANG or a[1]==A.ANGANG or a[1]==A.ADDGANG then return a[1],a[2],0 end end
    if s.phase=="respond" then
        for _,a in ipairs(allowed)do if a[1]==A.PENG and (level or 2)<=2 then return a[1],a[2],0 end end
        for _,a in ipairs(allowed)do if a[1]==A.CHI and (level or 2)==1 then return a[1],a[2],0 end end
        return A.PASS,0,0
    end
    local c=counts(h);local best,val
    for _,a in ipairs(allowed)do if a[1]==A.DISCARD then local v=a[2];local x=(c[v]-1)*5
        if suit(v)>0 then local r=rank(v);if r>1 then x=x+c[v-1]*2 end;if r<9 then x=x+c[v+1]*2 end;if r>2 then x=x+c[v-2] end;if r<8 then x=x+c[v+2] end;if r>=3 and r<=7 then x=x+1 end end
        if not val or x<val then best,val=v,x end
    end end
    if best then return A.DISCARD,best,0 end
end
-- Bilingual concise in-panel reference, describing actual implemented rules.
G.rules={
    "四人十三张麻将：摸牌到14张；选牌，再出牌。普通和牌四组面子加一对，另支持七对、十三幺（四川除外）。吃仅下家；碰/杠可抢任一家；胡优先，其他同级按出牌顺序。暗杠、加杠补牌；加杠可抢胡。牌墙摸尽流局。积分500起、不限正负、同桌再来保留，无游戏金币。",
    "Four-player 13-tile mahjong. Draw to 14 effective tiles, select a tile then discard. Four sets plus a pair; seven pairs and thirteen orphans (except Sichuan). Chow from previous seat only; pung/kong from any seat; hu takes priority. Added kongs may be robbed. Exhausted wall ends the hand. 500 starting room points, negative allowed; same-room rematch keeps points, no ESO currency."
}
G.variantRules={
    {"常用番种子集、八番起和；144张含自动补花；点和每家付8，放铳者另付手牌分（花牌1分）；自摸每家付8+手牌分。非完整81番竞赛计分；未覆盖所有特殊牌型与精细复合排除规则，例如全不靠、组合龙、九莲宝灯、不完整的等待番。","144 tiles incl. auto-replaced flowers; 8-fan minimum from supported common patterns. Discard: each pays 8, discarder adds hand value; self-draw: each pays 8 + hand value. Flowers add 1 after qualification. NOT full 81-fan adjudication: knitted/special hands, Nine Gates, wait fans and exact exclusion logic are incomplete."},
    {"136张，吃碰杠，四组一对、七对或十三幺可和；无最低番，点胡放炮者付10，自摸另三家各付10；杠与流局不计分。","136 tiles, chow/pung/kong; regular, seven pairs or orphans, no minimum fan. Discard pays 10; self-draw each opponent pays 10. No separate kong or draw payment."},
    {"108张；换三张同花色、定缺（先打缺门）、不吃；可一炮多响，血战至三家胡或牌尽；2^番（至5番）分，已胡者不再付分。暗杠每家2、加杠每家1、直杠放杠者2；流局花猪罚32，未听付听牌者最高可和分。休闲简化川麻规则（不含退杠税、过胡限制等）。","108 tiles; exchange three of one suit, declare missing suit and discard it first; no chow, multiple discard winners, continue until three wins or empty wall. 2^fan capped at 5 fan; winners leave payments. Concealed/added/direct kongs 2/1/2, exhaustion flower-pig 32 and not-ready payments. Casual subset, no kong-tax refund or passed-win restriction."},
    {"136张，无赖子，无漂分；不吃，只碰杠；无最低番，点胡放炮付10，自摸另三家各付20；直杠付10、暗杠每家20、加杠每家10。此为不带地方附加限制的简化北方推倒胡预设。","136 tiles, no wildcard, no floating wagers, no chow; pung/kong only. No minimum fan. Discard pays 10; self-draw each pays 20; direct kong discarder 10, concealed kong each 20, added kong each 10. Simplified Northern preset without regional add-ons."}
}
G.sources={
    "https://ukmahjong.co.uk/wp-content/uploads/2023/02/MCR-Summary.pdf",
    "https://worldmahjongtour.live/tournament-rules-sichuan-mahjong/",
    "https://theworldatplay.com/zh-CN/games/mahjong",
    "https://www.gametea.com/ask/201811/7968.html"
}
G.ruleSections={
    {title={"摸打与和牌","Draw, discard, win"},text={"四人13张；选四组面子加一对、七对或十三幺（四川除外）。胡优先，其次碰杠、吃。同一优先级近座优先。","Four seats, 13 tiles, four sets + pair, seven pairs or orphans (except Sichuan). Hu outranks pung/kong, then chow."}},
    {title={"国标（简化番）","MCR-inspired"},text={"144张含花，支持常见番型、8番起和，花不入门槛，点胡每家8+放炮者手牌分，自摸各8+手牌分。非完整81番。","144 tiles, flowers auto replaced; subset of common fans, 8 minimum. Each pays 8, discarder adds hand value or each adds it on self-draw."}},
    {title={"大众十三张 / 北方","Casual / Northern"},text={"大众可吃碰杠，无起胡门槛，点10、自摸各10，杠不计分。北方不吃，点10、自摸各20，杠10/20。无地方赖子漂分。","Casual allows chow, discard/self-draw 10, no kong payment. Northern no chow, discard 10/self-draw 20, kong 10/20, no wildcard."}},
    {title={"四川血战","Sichuan Blood Battle"},text={"108张，换三张、定缺、不吃；胡者离场、一炮多响至三胡或荒牌。2^番最高5番，杠分和流局查听/花猪罚分。","108 tiles, exchange three and declare a void suit; no chow, multiple winners leave until three wins/wall. 2^fan up to 5, kong and wall penalties."}},
    {title={"积分与公平","Points & fair play"},text={"每桌初始500分，可负，同桌再来保留。纯游戏积分，不涉及ESO金币、赌博。手牌只在正常界面隐藏，修改客户端可能读取公开同步状态。","500 room-only points, may go below zero; rematch retains totals. No ESO gold or wagering. Modified clients can inspect shared state; trusted friends only."}}
}
local function tileName(L,v)return v and L(namesZH[v] or "?",namesEN[v] or "?") or "?" end
local function tileColor(v)
    if not v then return "A5BEAB" end
    local si=suit(v)
    if si==1 or v==32 then return "B75048" elseif si==2 then return "366A82" elseif si==3 or v==33 then return "397C57" else return "30404B" end
end
-- Original DDS faces and backs; two-dimensional perspective table. The font/shape
-- fallback keeps older disconnected test harnesses functional without DDS rendering.
local function drawTileUI(u,L,v,x,y,w,h,selected,fn,stamp,back)
    local col=tileColor(v)
    local art=back or (v and string.format("mj_face%02d",v) or "mj_back")
    if selected then
        u.bevel(x-2,y-2,w+4,h+4,"D5B66E",.94,4)
        u.rect(x-1,y+h-2,w+2,3,"F7DF93",1,6)
    end
    local c
    if u.image then
        c=u.image(x,y,w,h,art,nil,1,5)
        if c and stamp and u.arrive then u.arrive(c,x,y,w,h,stamp,.30,.80) end
    else
        u.bevel(x,y,w,h,back and "408359" or "E8E5CE",1,5)
        if v and not back then u.label(x,y,w,h,tileName(L,v),col,"ZoFontGameSmall") end
    end
    if fn then u.area(x,y,w,h,fn,nil) end
    return c
end
local function meldTiles(s,p,my)
    local out={}
    for j,m in ipairs(s.melds[p])do
        local n=m.kind=="gang" and 4 or 3
        for k=1,n do
            out[#out+1]={id=m.kind=="chi" and (m.tile+k-1) or m.tile, hidden=m.closed and (my~=p and not s.done or k==1 or k==n),new=j>1 and k==1}
        end
    end
    return out
end
local function actionText(L,x)
    local k,v=x[1],x[2]
    if k==A.HU then return L("胡","Hu") elseif k==A.PASS then return L("过","Pass") elseif k==A.PENG then return L("碰","Pung") elseif k==A.GANG then return L("杠","Kong")
    elseif k==A.ANGANG then return L("暗杠 ","Hidden K ")..tileName(L,v)
    elseif k==A.ADDGANG then return L("加杠 ","Add K ")..tileName(L,v)
    elseif k==A.CHI then return L("吃 ","Chow ")..tileName(L,v).."/"..tileName(L,v+1).."/"..tileName(L,v+2) end
end
function G.draw(o,t,u)
    local L=u.L;local s=t.s;if not s then return end
    local my=t.mySeat;local names=t.names or {}
    local origin=my or 1
    local function name(p)return names[p] or L("座位","Seat ")..p end
    local function shortName(p)
        local n=name(p)
        -- Most account tags are ASCII. Trim long display names at UTF-8 boundaries.
        if #n<=18 then return n end
        local i,chars,last=1,0,0
        while i<=#n and chars<15 do
            local v=n:byte(i);local k=v<128 and 1 or v<224 and 2 or v<240 and 3 or 4
            last=i+k-1;i=i+k;chars=chars+1
        end
        return last<#n and n:sub(1,last).."…" or n
    end
    local can=t.canAct and my and not s.done and s.turn==my
    local now=u.frameTime and u.frameTime() or (GetFrameTimeSeconds and GetFrameTimeSeconds())
    if t.mjRound~=s.round or t.mjSerial~=s.serial then
        t.mjRound=s.round;t.mjSerial=s.serial;t.mjSelect={};t.mjHelp=nil;t.mjStamp=now
    end
    local stamp=now and t.mjStamp and now-t.mjStamp<.30 and t.mjStamp or nil
    t.mjSelect=t.mjSelect or {}
    local function choose(i)
        if not can then return end
        if s.phase=="exchange" then
            if t.mjSelect[i] then t.mjSelect[i]=nil else
                local n,first=0,nil
                for j in pairs(t.mjSelect)do n=n+1;first=s.hands[my][j] end
                if n>=3 or (first and suit(first)~=suit(s.hands[my][i])) then t.mjSelect={} end
                t.mjSelect[i]=true
            end
        else t.mjSelect={[i]=true} end
        o.dirty=true
    end
    local function img(x,y,w,h,a,z,tint)
        if u.image then return u.image(x,y,w,h,a,tint,1,z or 3) end
        return u.bevel(x,y,w,h,"33586B",1,z or 3)
    end
    u.bevel(20,70,624,495,"132535",.98,1)
    img(20,70,624,485,"mj_table",2)
    -- Top left variant marker and compact rules button leave the opponent panel clear.
    u.label(26,71,188,26,L(G.variants[s.variant][1],G.variants[s.variant][2]),"F4D99F","ZoFontGameSmall",TEXT_ALIGN_LEFT)
    u.label(26,95,188,20,L("第 ","Hand ")..s.round..L(" 局",""),"A5C8D8","ZoFontGameSmall",TEXT_ALIGN_LEFT)
    u.button(538,74,98,28,t.mjHelp and L("返回牌桌","Table") or L("本局规则","Rules"),function()t.mjHelp=not t.mjHelp;o.dirty=true end)
    if t.mjHelp then
        u.bevel(36,115,592,420,"172E40",.98,8)
        u.label(47,123,570,155,L(G.rules[1],G.rules[2]),"F5F3E4","ZoFontGame",TEXT_ALIGN_LEFT)
        u.rect(47,281,570,1,"E4BD71",.85,8)
        u.label(47,289,570,224,L(G.variantRules[s.variant][1],G.variantRules[s.variant][2]),"D8E9D8","ZoFontGame",TEXT_ALIGN_LEFT)
        return
    end
    local pos={}
    for r=0,3 do pos[r]=(origin-1+r)%4+1 end
    local function winIndex(p)return (p-s.dealer)%4+1 end
    local function wind(p)return L(({"东","南","西","北"})[winIndex(p)],({"E","S","W","N"})[winIndex(p)]) end
    local function stateText(p)
        if s.won[p] then return L("已胡","Won"),"A2EBC1" end
        if s.done then return L("结算","Final"),"C6D0D9" end
        if s.turn==p then return L("行动中","ACTING"),"FFE2A1" end
        return L("等待","Waiting"),"91ADC2"
    end
    local function scoreText(p)return (s.delta[p]>=0 and "+" or "")..s.delta[p] end
    local function extra(p)
        if s.variant==1 then return L("花","F ")..#s.flowers[p]
        elseif s.variant==3 and s.missing[p] and s.phase~="missing" then return L("缺","Void ")..L(suitZH[s.missing[p]],suitEN[s.missing[p]]) end
        return L("手","Tiles ")..#s.hands[p]
    end
    local function seatPanel(p,x,y,w,h,compact)
        local current=s.turn==p and not s.done
        local status,col=stateText(p)
        u.rect(x+1,y+3,w,h,"07101B",.72,3)
        u.bevel(x,y,w,h,current and "947342" or s.won[p] and "427867" or "294458",.99,4)
        u.rect(x+1,y+1,w-2,2,current and "FFE1A0" or "698AA1",.95,5)
        if current then
            u.rect(x-2,y+2,3,h-4,"F9D884",1,6)
            u.rect(x+w-1,y+2,3,h-4,"F9D884",1,6)
        end
        local icon=compact and 33 or 40
        img(x+4,y+5,icon,icon,"mj_wind"..winIndex(p),6)
        local off=icon+8
        if compact then
            u.label(x+off,y+2,w-off-2,22,shortName(p),"F6F1E0","ZoFontGameSmall",TEXT_ALIGN_LEFT)
            u.label(x+off,y+23,w-off-3,23,tostring(s.scores[p]),"F9E3AA","ZoFontWinH3",TEXT_ALIGN_LEFT)
            u.label(x+5,y+49,w-10,19,status.." · "..scoreText(p),col,"ZoFontGameSmall")
            u.label(x+5,y+67,w-10,17,extra(p),"B3D6DE","ZoFontGameSmall")
        else
            u.label(x+off,y+1,w-off-65,22,shortName(p),current and "FFF1C9" or "F5F3E6","ZoFontGameSmall",TEXT_ALIGN_LEFT)
            u.label(x+w-66,y+1,61,24,tostring(s.scores[p]),"F9E3AA","ZoFontWinH3",TEXT_ALIGN_RIGHT)
            u.label(x+off,y+23,w-off-2,22,status.." · "..extra(p).." · "..scoreText(p),col,"ZoFontGameSmall",TEXT_ALIGN_LEFT)
        end
    end
    seatPanel(pos[2],219,73,226,48,false)
    seatPanel(pos[3],25,216,112,88,true)
    seatPanel(pos[1],527,216,112,88,true)
    seatPanel(pos[0],25,419,220,45,false)
    local h=my and s.hands[my] or nil
    -- Open melds remain visible at each player's own rack. Concealed kongs use backs.
    local function displayMelds(p,side)
        local a=meldTiles(s,p,my)
        if #a==0 then return end
        if side==0 or side==2 then
            local gapCount=0;for _,v in ipairs(a)do if v.new then gapCount=gapCount+1 end end
            local w=side==0 and 20 or 17
            local left=side==0 and 638-(#a*w+gapCount*3) or 332-(#a*w+gapCount*3)/2
            local x=left;local y=side==0 and 419 or 150
            for _,v in ipairs(a)do
                if v.new then x=x+3 end
                drawTileUI(u,L,v.hidden and nil or v.id,x,y,w,side==0 and 32 or 26,false,nil,nil,v.hidden and "mj_back")
                x=x+w
            end
        else
            local y=290-(#a*14)/2
            local x=side==3 and 168 or 480
            for _,v in ipairs(a)do
                if v.new then y=y+2 end
                drawTileUI(u,L,v.hidden and nil or v.id,x,y,17,25,false,nil,nil,v.hidden and "mj_back")
                y=y+14
            end
        end
    end
    if s.done then
        u.bevel(156,165,352,247,"10283B",.97,7)
        u.rect(168,201,328,1,"D9B679",.8,8)
        u.label(169,168,326,34,s.reason=="wall" and L("流局 · 牌墙耗尽","Wall exhausted") or L("本局结算","Hand results"),"F8DE9E","ZoFontWinH2")
        if #s.winners==0 then u.label(171,222,322,112,L("无人和牌，本局结束。","No winners. Hand complete."),"D9E7E6","ZoFontGame") end
        for i,w in ipairs(s.winners)do
            local y=207+(i-1)*58
            local fs={};for _,f in ipairs(w.patterns or {})do fs[#fs+1]=L(f[2],f[3]).." "..f[1] end
            u.label(171,y,322,24,shortName(w.seat)..(w.from==0 and L(" 自摸"," • Self-draw") or L(" 胡"," • Hu"))..L("  基分 ","  Value ")..w.value,"E7C77E","ZoFontGame")
            u.label(172,y+23,320,33,table.concat(fs," · ")..(w.flowers>0 and L(" 花 "," Flowers ")..w.flowers or ""),"B8DBD1","ZoFontGameSmall")
        end
        u.label(36,477,592,72,L("分数仅为本桌积分，可以为负值；再来一局保留。","Room-only points can be negative. Rematch retains the scores."),"F1D7A0","ZoFontGame")
        return
    end
    -- Opponent concealed hands: never draw any face, irrespective of local seat.
    local top=pos[2];local tn=#s.hands[top]
    local tw=22;local tx=332-(tn*tw)/2
    for i=1,tn do
        drawTileUI(u,L,nil,tx+(i-1)*tw,123,tw,32,false,nil,nil,"mj_back_top")
    end
    for _,side in ipairs({3,1})do
        local p=pos[side];local n=#s.hands[p];local x=side==3 and 141 or 500
        local y=295-n*15/2
        for i=1,n do
            drawTileUI(u,L,nil,x,y+(i-1)*15,26,18,false,nil,nil,side==3 and "mj_back_left" or "mj_back_right")
        end
    end
    for side=0,3 do displayMelds(pos[side],side) end
    -- Discard rivers are oriented to the corresponding perimeter seat and each is a
    -- bounded visual window into the full river. Last discarded tile flashes gold.
    local function river(p,x,y,cols,rows,w,hh)
        local a=s.rivers[p]
        local first=max(1,#a-cols*rows+1)
        for i=first,#a do
            local j=i-first;local px=x+(j%cols)*w;local py=y+floor(j/cols)*hh
            local isLast=i==#a and s.lastDiscard and s.lastDiscard[1]==p and s.lastDiscard[2]==a[i]
            drawTileUI(u,L,a[i],px,py,w-1,hh-1,isLast,nil,isLast and s.lastAction and s.lastAction.action==A.DISCARD and s.lastAction.seat==p and stamp or nil)
        end
        if first>1 then u.label(x,y+hh*rows,cols*w,15,"+"..(first-1),"B5CBD9","ZoFontGameSmall") end
    end
    river(pos[2],252,178,8,2,20,28)
    river(pos[3],189,243,3,5,19,26)
    river(pos[1],418,243,3,5,19,26)
    river(pos[0],252,359,8,2,20,28)
    -- Bright direction dial + active name; arrows show turn relative to local seat.
    local activeSide=(s.turn-origin)%4
    local status=s.phase=="exchange" and L("换三张","Exchange 3") or s.phase=="missing" and L("定缺","Void suit")
        or s.phase=="respond" and (s.pending.rob and L("抢杠","Rob kong") or L("响应","Claim")) or L("出牌","Discard")
    u.bevel(273,251,118,102,"182F45",.96,5)
    u.rect(274,252,116,2,"D7AF70",1,6)
    local arrows={[0]="▼",[1]="▶",[2]="▲",[3]="◀"}
    u.label(283,254,98,30,arrows[activeSide].."  "..wind(s.turn),"FFE49C","ZoFontWinH2")
    u.label(278,281,108,26,status,"FFF6D8","ZoFontGame")
    u.label(279,308,106,21,L("余牌 ","Wall ")..wallleft(s),"A3D2E0","ZoFontGameSmall")
    u.label(279,329,106,20,can and L("轮到你！","YOUR TURN!") or L("请等待","WAIT"),can and "FFE68E" or "91B0C5","ZoFontGameSmall")
    if s.pending then
        -- The pending discard is publicly known; show a larger face next to dial.
        drawTileUI(u,L,s.pending.tile,394,283,25,37,true)
    end
    -- Local player hand always lies across the bottom. Keep the newly drawn tile
    -- separated at the right, mapping back to the real sorted hand indices.
    if h then
        local order={};local drawnIndex=nil
        if s.drawn and s.turn==my and s.phase=="discard" and s.drawnTile then
            for i,v in ipairs(h)do if v==s.drawnTile then drawnIndex=i end end
        end
        for i=1,#h do if i~=drawnIndex then order[#order+1]=i end end
        if drawnIndex then order[#order+1]=drawnIndex end
        local gap=2;local sep=drawnIndex and 8 or 0;local w=min(42,floor((604-(#h-1)*gap-sep)/max(1,#h)))
        local x=332-(#h*w+(#h-1)*gap+sep)/2
        for slot,i in ipairs(order)do
            local v=h[i];local ix=i;local selected=t.mjSelect[i]
            local enabled=can and (s.phase=="exchange" or s.phase=="discard" and legalDiscard(s,my,v))
            local y=selected and 458 or 469
            drawTileUI(u,L,v,x+(slot-1)*(w+gap)+(i==drawnIndex and sep or 0),y,w,58,selected,enabled and function()choose(ix)end or nil,i==drawnIndex and stamp or nil)
        end
    else
        local n=#s.hands[pos[0]];local w=36;local x=332-n*w/2
        for i=1,n do drawTileUI(u,L,nil,x+(i-1)*w,470,w,57,false,nil,nil,"mj_back") end
        u.label(35,532,594,30,L("观战模式 · 所有暗牌隐藏","Spectating · concealed hands hidden"),"F4D99F","ZoFontGame")
        return
    end
    if not can then
        u.label(33,530,597,35,L("等待 ","Waiting for ")..shortName(s.turn),"D5E2E8","ZoFontGame")
        return
    end
    local boxes={}
    local function bind(action,a)return function()t.act(action,a or 0,0)end end
    if s.phase=="exchange" then
        local pick={};for i in pairs(t.mjSelect)do pick[#pick+1]=h[i] end;table.sort(pick)
        boxes[#boxes+1]={L("确认换三张 ","Exchange ")..#pick.."/3",#pick==3 and validExchange(s,my,packExchange(pick)) and bind(A.EXCHANGE,packExchange(pick)) or nil,true}
        boxes[#boxes+1]={L("清除选择","Clear"),function()t.mjSelect={};o.dirty=true end}
    elseif s.phase=="missing" then
        for i=1,3 do boxes[#boxes+1]={L("缺"..suitZH[i],"Void "..suitEN[i]),bind(A.MISSING,i),true} end
    else
        local allowed=G.legal(s,my)
        if s.phase=="discard" then
            local sel;for i in pairs(t.mjSelect)do sel=h[i] end
            boxes[#boxes+1]={sel and L("出牌 ","Discard ")..tileName(L,sel) or L("选牌后出牌","Select then discard"),sel and legalDiscard(s,my,sel) and bind(A.DISCARD,sel) or nil,true}
        end
        for _,a in ipairs(allowed)do if a[1]~=A.DISCARD then boxes[#boxes+1]={actionText(L,a),bind(a[1],a[2]),a[1]==A.HU} end end
    end
    -- Keep all legal commands exposed, including the rare multi-chi/kong choice.
    local cols=min(7,#boxes);local bw=floor((604-(cols-1)*5)/max(1,cols))
    for i,a in ipairs(boxes)do
        local row=floor((i-1)/max(1,cols));local y=#boxes>7 and 529+row*18 or 532
        u.button(30+(i-1)%max(1,cols)*(bw+5),y,bw,#boxes>7 and 17 or 31,a[1],a[2],a[3])
    end
end
