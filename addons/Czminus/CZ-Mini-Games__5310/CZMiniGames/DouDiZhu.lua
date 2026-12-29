-- Casual three-seat Fight the King. Card IDs 1..54; fictional per-room scores only.
local C=CZMiniGames
local D={}
C.DDZ=D
local floor,max,min=math.floor,math.max,math.min
local function copy(t) local r={} for i,v in ipairs(t or {}) do r[i]=v end return r end
local function nextSeat(s) return s%3+1 end
function D.rank(id) return id<=52 and floor((id-1)/4)+1 or id-39 end
function D.sort(cards) table.sort(cards,function(a,b) return a>b end);return cards end
function D.count(cards)
    local c={} for r=1,15 do c[r]=0 end
    local seen={}
    for _,id in ipairs(cards) do
        if type(id)~="number" or id~=floor(id) or id<1 or id>54 or seen[id] then return end
        seen[id]=true;local r=D.rank(id);c[r]=c[r]+1
    end
    return c
end
local function run(c,m,n)
    local low,high
    for r=1,15 do if c[r]>0 then if c[r]~=m or r>12 then return end;low=low or r;high=r end end
    if low and high-low+1==n/m then return high end
end
local function result(k,r,n,span) return {kind=k,rank=r,n=n,span=span or 1} end
function D.classify(cards)
    local n=#cards; if n==0 or n>20 then return end
    local c=D.count(cards);if not c then return end
    local one,two,three,four={},{},{},{}
    for r=1,15 do if c[r]==1 then one[#one+1]=r elseif c[r]==2 then two[#two+1]=r elseif c[r]==3 then three[#three+1]=r elseif c[r]==4 then four[#four+1]=r end end
    if n==2 and c[14]==1 and c[15]==1 then return result("rocket",15,n) end
    if n==1 then return result("single",one[1],n) end
    if n==2 and #two==1 then return result("pair",two[1],n) end
    if n==3 and #three==1 then return result("triple",three[1],n) end
    if n==4 and #four==1 then return result("bomb",four[1],n) end
    if n==4 and #three==1 then return result("triple1",three[1],n) end
    if n==5 and #three==1 and #two==1 then return result("triple2",three[1],n) end
    local r
    if n>=5 then r=run(c,1,n);if r then return result("straight",r,n,n) end end
    if n>=6 and n%2==0 then r=run(c,2,n);if r then return result("pairs",r,n,n/2) end end
    if n>=6 and n%3==0 then r=run(c,3,n);if r then return result("plane",r,n,n/3) end end
    -- Airplanes with single or distinct-pair wings; no rank used as both wing and body.
    for _,w in ipairs({1,2}) do
        local m=3+w
        if n%m==0 and n/m>=2 then
            local len=n/m
            for hi=len,12 do
                local lo=hi-len+1;local ok=true;local remain,pairs=0,0
                for i=1,15 do
                    if i>=lo and i<=hi then if c[i]~=3 then ok=false end
                    else
                        remain=remain+c[i]
                        if w==2 and c[i]>0 then if c[i]~=2 then ok=false else pairs=pairs+1 end end
                        if w==1 and c[i]>2 then ok=false end
                    end
                end
                if ok and remain==len*w and (w==1 or pairs==len) then return result(w==1 and "plane1" or "plane2",hi,n,len) end
            end
        end
    end
    if #four==1 and n==6 and (#one==2 or #two==1) then return result("four1",four[1],n) end
    if #four==1 and n==8 and #two==2 then return result("four2",four[1],n) end
end
function D.beats(p,q)
    if not p then return false end
    if not q then return true end
    if p.kind=="rocket" then return q.kind~="rocket" end
    if q.kind=="rocket" then return false end
    if p.kind=="bomb" and q.kind~="bomb" then return true end
    if q.kind=="bomb" and p.kind~="bomb" then return false end
    return p.kind==q.kind and p.n==q.n and p.span==q.span and p.rank>q.rank
end
D.initialPoints=500
D.basePoints=50
function D.freshPoints(previous)
    if type(previous)=="table" then return {previous[1],previous[2],previous[3]} end
    return {D.initialPoints,D.initialPoints,D.initialPoints}
end
-- Points are local match statistics; never saved, traded, converted or awarded as currency.
function D.roundValue(s) return D.basePoints*2^(s.bombs or 0) end
function D.roundChanges(s)
    if s.stage~="done" or not s.winner or s.winner==0 or not s.landlord or s.landlord==0 then return {0,0,0} end
    local delta=D.roundValue(s)
    local sign=s.winner==s.landlord and 1 or -1
    local r={}
    for i=1,3 do r[i]=i==s.landlord and 2*delta*sign or -delta*sign end
    return r
end
local function settle(s)
    local r=D.roundChanges(s)
    for i=1,3 do s.points[i]=s.points[i]+r[i] end
end
function D.new(seed,dealer,previousPoints)
    local deck={} for i=1,54 do deck[i]=i end
    local x=seed
    for i=54,2,-1 do x=(x*1664525+1013904223)%4294967296;local j=x%i+1;deck[i],deck[j]=deck[j],deck[i] end
    local s={points=D.freshPoints(previousPoints),bombs=0,stage="bid",dealer=dealer,turn=dealer,hands={{},{},{}},kitty={},high=0,highSeat=0,bidCount=0,landlord=0,lastSeat=0,passes=0,winner=0,lastCards={}}
    for i=1,51 do local seat=(i-1)%3+1;s.hands[seat][#s.hands[seat]+1]=deck[i] end
    for i=52,54 do s.kitty[#s.kitty+1]=deck[i] end
    for i=1,3 do D.sort(s.hands[i]) end;D.sort(s.kitty)
    return s
end
function D.bid(s,seat,bid)
    if s.stage~="bid" or s.turn~=seat or type(bid)~="number" or bid~=floor(bid) or bid<0 or bid>3 or (bid>0 and bid<=s.high) then return false end
    s.bidCount=s.bidCount+1
    if bid>0 then s.high,s.highSeat=bid,seat end
    if s.bidCount==3 or bid==3 then
        if s.high==0 then s.stage="redeal";s.turn=0;return true end
        s.landlord=s.highSeat
        local h=s.hands[s.landlord];for _,id in ipairs(s.kitty) do h[#h+1]=id end;D.sort(h)
        s.stage,s.turn="play",s.landlord
    else s.turn=nextSeat(seat) end
    return true
end
function D.play(s,seat,cards)
    if s.stage~="play" or s.turn~=seat or type(cards)~="table" then return false end
    if #cards==0 then
        if s.lastSeat==0 or s.lastSeat==seat then return false end
        s.passes=s.passes+1;s.turn=nextSeat(seat)
        if s.passes==2 then s.turn=s.lastSeat;s.lastSeat,s.lastCards,s.passes=0,{},0 end
        return true
    end
    local p=D.classify(cards)
    if not D.beats(p,s.lastSeat~=0 and D.classify(s.lastCards) or nil) then return false end
    local owned={} for _,id in ipairs(s.hands[seat]) do owned[id]=true end
    for _,id in ipairs(cards) do if not owned[id] then return false end;owned[id]=nil end
    local h={} for _,id in ipairs(s.hands[seat]) do if owned[id] then h[#h+1]=id end end
    s.hands[seat]=h;s.lastSeat,s.lastCards,s.passes=seat,D.sort(copy(cards)),0
    if p.kind=="bomb" or p.kind=="rocket" then s.bombs=(s.bombs or 0)+1 end
    if #h==0 then s.winner=seat;s.stage="done";s.turn=0;settle(s) else s.turn=nextSeat(seat) end
    return true
end
function D.bidAI(s,seat,level)
    local c=D.count(s.hands[seat]);local strength=c[13]+c[14]*2+c[15]*3
    for r=1,13 do if c[r]==4 then strength=strength+3 elseif c[r]==3 then strength=strength+1 end end
    local bid=strength>=10 and 3 or strength>=7 and 2 or strength>=4 and 1 or 0
    if level==1 and bid>0 then bid=bid-1 end
    return bid>s.high and bid or 0
end
-- Build rank-pattern candidates without exploring the exponential power set.
function D.candidates(hand)
    local by={} for r=1,15 do by[r]={} end
    for _,id in ipairs(hand) do local a=by[D.rank(id)];a[#a+1]=id end
    local list,seen={},{}
    local function add(cards)
        D.sort(cards);local k=table.concat(cards,",")
        if not seen[k] then local p=D.classify(cards);if p then seen[k]=true;list[#list+1]={cards=cards,p=p} end end
    end
    local function take(r,n) local a={} for i=1,n do a[i]=by[r][i] end return a end
    local function join(a,b) local r=copy(a);for _,id in ipairs(b) do r[#r+1]=id end;return r end
    local function wings(base,excluded,count,pair)
        local opts={}
        for r=1,15 do if not excluded[r] then
            if pair and #by[r]>=2 then opts[#opts+1]=take(r,2)
            elseif not pair then for i=1,min(2,#by[r]) do opts[#opts+1]={by[r][i]} end end
        end end
        -- Try low and high attachments plus enough variant alternatives for legal responses.
        local chosen={};local function rec(start,k)
            if k==0 then local t=copy(base);for _,v in ipairs(chosen) do t=join(t,v) end;add(t);return end
            for i=start,min(#opts-k+1,start+10) do chosen[#chosen+1]=opts[i];rec(i+1,k-1);chosen[#chosen]=nil end
        end
        if count<=2 then rec(1,count) else
            if #opts>=count then local low,high=copy(base),copy(base);for j=1,count do low=join(low,opts[j]);high=join(high,opts[#opts-j+1]) end;add(low);add(high) end
        end
    end
    for r=1,15 do
        for n=1,#by[r] do add(take(r,n)) end
        if #by[r]>=3 then
            wings(take(r,3),{[r]=true},1,false);wings(take(r,3),{[r]=true},1,true)
        end
        if #by[r]==4 then
            wings(take(r,4),{[r]=true},2,false);wings(take(r,4),{[r]=true},2,true)
        end
    end
    if #by[14]>0 and #by[15]>0 then add({by[14][1],by[15][1]}) end
    for n=1,3 do
        local need=n==1 and 5 or n==2 and 3 or 2
        for lo=1,12 do
            local line,excluded={},{}
            for hi=lo,12 do
                if #by[hi]<n then break end
                line=join(line,take(hi,n));excluded[hi]=true
                local len=hi-lo+1
                if len>=need then
                    add(copy(line))
                    if n==3 then
                        if len*4<=#hand then wings(line,excluded,len,false) end
                        if len*5<=#hand then wings(line,excluded,len,true) end
                    end
                end
            end
        end
    end
    return list
end
function D.pick(s,seat,level)
    local h=s.hands[seat];local q=s.lastSeat~=0 and D.classify(s.lastCards) or nil
    local best,score
    local mate=q and seat~=s.landlord and s.lastSeat~=s.landlord
    for _,v in ipairs(D.candidates(h)) do
        if D.beats(v.p,q) then
            if #v.cards==#h then return v.cards end
            local bomb=v.p.kind=="bomb" or v.p.kind=="rocket"
            local x
            if q then
                if level==3 and not mate and #s.hands[s.lastSeat]<=2 then x=(bomb and 60 or 0)-v.p.rank
                else x=(bomb and 80 or 0)+v.p.rank end
            else x=v.p.rank-#v.cards*(level==1 and .5 or level==3 and 3.5 or 2.6)+(bomb and 30 or 0) end
            if not score or x<score then best,score=v.cards,x end
        end
    end
    if mate and q and level>=2 and #s.hands[s.lastSeat]<=#h then return {} end
    return best or {}
end
function D.pack(cards)
    local a={0,0,0};for _,id in ipairs(cards or {}) do local j=floor((id-1)/24)+1;a[j]=a[j]+2^((id-1)%24) end;return a
end
function D.unpack(a)
    local out={};for j=1,3 do
        local v=a[j];if type(v)~="number" or v~=floor(v) or v<0 or v>=2^(j==3 and 6 or 24) then return end
        for k=0,(j==3 and 5 or 23) do if floor(v/2^k)%2==1 then out[#out+1]=(j-1)*24+k+1 end end
    end;return D.sort(out)
end
function D.kittyPack(a) return (a[1] or 0)+(a[2] or 0)*64+(a[3] or 0)*4096 end
function D.kittyUnpack(v) local a={} for i=1,3 do local n=v%64;if n>0 and n<=54 then a[#a+1]=n end;v=floor(v/64) end;return a end
local stages={lobby=0,bid=1,play=2,done=3,redeal=4};local stageName={[0]="lobby","bid","play","done","redeal"}
local keys={"turn","dealer","high","highSeat","bidCount","landlord","lastSeat","passes","winner"}
function D.meta(s)
    local x=0;for i=#keys,1,-1 do x=x*4+(s[keys[i]] or 0) end;return x*8+(stages[s.stage] or 0)
end
function D.fromMeta(v)
    local stage=stageName[v%8];if not stage then return end
    local s={stage=stage,hands={{},{},{}},kitty={},lastCards={},points=D.freshPoints(),bombs=0};v=floor(v/8)
    for _,k in ipairs(keys) do s[k]=v%4;v=floor(v/4) end
    return s
end
