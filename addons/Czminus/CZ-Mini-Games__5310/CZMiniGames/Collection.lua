-- Optional, account-local cosmetic collection. No monetary value, payment, native ESO trade,
-- gold, ESO inventory, external service, or paid chance purchase. Tickets come only
-- from verified playable matches and can only unlock this addon's cosmetics.
local C=CZMiniGames
local K={}
C.Collection=K
K.odds={55,27,12,5,1}
K.limits={daily=10,pair=3}
local floor=math.floor
local function int(n,lo,hi) return type(n)=="number" and n==floor(n) and n>=lo and n<=hi end
local function find(id)
    for _,v in ipairs(C.CollectionCatalog or {}) do if v.id==id then return v end end
end
K.item=find
function K.init(o)
    if not o.sv then o.sv={} end
    local s=o.sv.collection
    if type(s)~="table" then s={};o.sv.collection=s end
    s.version=1
    if not int(s.tickets,0,1000000) then s.tickets=0 end
    for _,k in ipairs({"items","equipped","credited","recent","pairs","tradeApplied"}) do
        if type(s[k])~="table" then s[k]={} end
    end
    if not int(s.day,0,1000000) then s.day=0 end
    if not int(s.earned,0,K.limits.daily) then s.earned=0 end
    return s
end
function K.count(o,id)
    local v=K.init(o).items[tostring(id)]
    return int(v,1,1000000) and v or 0
end
function K.add(o,id,n)
    n=n or 1
    if not find(id) or not int(n,1,1000000) then return false end
    local s=K.init(o);local total=K.count(o,id)+n
    if total>1000000 then return false end
    s.items[tostring(id)]=total;o.dirty=true;return true
end
function K.remove(o,id,n)
    if C.CollectionTrade and C.CollectionTrade.blocksGame and C.CollectionTrade.blocksGame(o) then return false end
    n=n or 1
    if not find(id) or not int(n,1,1000000) or K.count(o,id)<=n then return false end
    K.init(o).items[tostring(id)]=K.count(o,id)-n;o.dirty=true;return true
end
-- Validate both directions against the same inventory, then commit once.
-- Trading code is responsible for consent, transport identity and transaction dedup.
function K.transfer(o,mine,theirs,txid)
    if type(mine)~="table" or type(theirs)~="table" then return false end
    local s=K.init(o)
    if txid~=nil and (type(txid)~="string" or #txid>180 or #txid==0) then return false end
    if txid and s.tradeApplied[txid] then return true end
    local nextItems=C.deepCopy(s.items)
    local seen={}
    for id,n in pairs(mine) do
        local k=tonumber(id)
        if not k or not find(k) or not int(n,1,1000000) or seen[k] or K.count(o,k)<=n then return false end
        seen[k]=true;nextItems[tostring(k)]=K.count(o,k)-n
    end
    seen={}
    for id,n in pairs(theirs) do
        local k=tonumber(id)
        if not k or not find(k) or not int(n,1,1000000) or seen[k] then return false end
        seen[k]=true
        local count=nextItems[tostring(k)] or 0
        if not int(count,0,1000000) or count+n>1000000 then return false end
        nextItems[tostring(k)]=count+n
    end
    if not next(mine) and not next(theirs) then return false end
    s.items=nextItems
    if txid then s.tradeApplied[txid]=true end
    o.dirty=true;return true
end
function K.tickets(o) return K.init(o).tickets end
function K.draw(o)
    local s=K.init(o)
    if s.tickets<1 then return end
    local pools={{},{},{},{},{}}
    for _,v in ipairs(C.CollectionCatalog or {}) do
        if int(v.rarity,1,5) and v.id~=nil then local p=pools[v.rarity];p[#p+1]=v.id end
    end
    -- No spending if the complete rarity distribution is not installed.
    for i=1,5 do if #pools[i]==0 then return end end
    local roll=math.random(1,100);local r=1
    while roll>K.odds[r] do roll=roll-K.odds[r];r=r+1 end
    local id=pools[r][math.random(1,#pools[r])]
    if K.add(o,id,1) then s.tickets=s.tickets-1;return id end
end
local function equipkey(game,kind) return tostring(game)..":"..tostring(kind) end
function K.equip(o,id)
    local v=find(id)
    if not v or K.count(o,id)<1 then return false end
    K.init(o).equipped[equipkey(v.game,v.kind)]=id;o.dirty=true;return true
end
function K.unequip(o,game,kind)
    K.init(o).equipped[equipkey(game,kind)]=nil;o.dirty=true
end
K.reset=K.unequip
function K.equipped(o,game,kind)
    local id=K.init(o).equipped[equipkey(game,kind)];local v=find(id)
    if v and v.game==game and v.kind==kind and K.count(o,id)>0 then return id end
end
-- Duration / accepted meaningful human moves total / local per-human moves.
K.gates={gomoku={30,9,3},chess={45,8,3},tictactoe={12,5,2},reversi={45,12,4},
    rps={15,6,3},connectfour={20,7,3},fleet={45,12,4},
    ddz={45,8,2},uno={35,8,2},werewolf={60,10,1},drawguess={50,9,2},
    mahjong={60,16,3},xiangqi={45,8,3},linkmatch={20,8,2},
    minesweeper={25,12,3},puzzle2048={30,15,3}}
local function norm(v) return type(v)=="string" and string.lower(v) or nil end
local function account(o,tag)
    if not tag or tag==0 then return end
    if C.tag and tag==C.tag(o.me) then return norm(o.me) end
    for _,m in ipairs(o.group or {}) do
        if not m.block and C.tag and C.tag(m.name)==tag then return norm(m.name) end
    end
end
-- Immutable roster and local proof of participation. Replays or snapshots
-- cannot create proof; missing a start or seat change fails closed.
function K.begin(o,game,sid,round,clock,roster)
    local proof={game=game,sid=sid,round=round,start=clock,moves={},names={},total=0,invalid=false}
    local seen={}
    for i,v in ipairs(roster) do
        local name=type(v)=="number" and account(o,v) or norm(v)
        if v~=0 and not name then proof.invalid=true end
        if name then
            if seen[name] then proof.invalid=true end
            seen[name]=true;proof.names[i]=name
        end
    end
    if not seen[norm(o.me)] then proof.invalid=true end
    return proof
end
function K.step(proof,seat)
    if not proof or proof.invalid or not proof.names[seat] then return end
    proof.moves[seat]=(proof.moves[seat] or 0)+1;proof.total=proof.total+1
end
function K.invalidate(proof) if proof then proof.invalid=true end end
function K.reward(o,p,clock)
    if not p or p.invalid or p.claimed then return false end
    p.claimed=true
    local g=K.gates[p.game];local me=norm(o.me)
    if not g or type(clock)~="number" or clock-p.start<g[1] or p.total<g[2] then return false end
    local names,opponents={},{}
    for i,name in pairs(p.names) do
        if (p.moves[i] or 0)<g[3] then return false end
        names[#names+1]=name;if name~=me then opponents[#opponents+1]=name end
    end
    if #opponents<1 or #names~=#opponents+1 then return false end
    table.sort(names)
    local token=p.game..":"..tostring(p.sid)..":"..tostring(p.round)..":"..table.concat(names,"|")
    local s=K.init(o)
    local now=o.utc and o.utc() or GetTimeStamp and GetTimeStamp()
    if not int(now,1,100000000000) then return false end
    local day=floor(now/86400)
    -- Moving the local wall clock backwards can't reset limits.
    if day>s.day then s.day=day;s.earned=0;s.pairs={} end
    if day<s.day or s.credited[token] or s.earned>=K.limits.daily then return false end
    for _,name in ipairs(opponents) do if (s.pairs[name] or 0)>=K.limits.pair then return false end end
    -- Bounded ledger keeps recent room/round fingerprints over reloads.
    s.credited[token]=now;s.recent[#s.recent+1]=token
    while #s.recent>1024 do local old=table.remove(s.recent,1);s.credited[old]=nil end
    for _,name in ipairs(opponents) do s.pairs[name]=(s.pairs[name] or 0)+1 end
    s.earned=s.earned+1;s.tickets=math.min(1000000,s.tickets+1);o.dirty=true
    return true
end
local roomgames={"gomoku","chess","tictactoe","reversi","rps","connectfour","fleet"}
local normal={line=true,full=true,count=true,mate=true,stalemate=true,material=true,repeat3=true,fifty=true,series=true,fleet=true}
function K.roomResult(o)
    if o.ai or o.viewer or o.disconnected or o.settlement~="confirmed" or not normal[o.reason] then return false end
    local game=roomgames[o.game];if not game or not o.peer or not o.began then return false end
    local names={};names[o.seat]=o.me;names[3-o.seat]=o.peer
    local p=K.begin(o,game,o.id,o.rev,o.began,names)
    if game=="rps" then
        for _,r in ipairs(o.roundHistory or {}) do
            if r.auto then return false end
            if r.a and r.b then K.step(p,1);K.step(p,2) end
        end
    elseif game=="fleet" then
        for _,r in ipairs(o.fleet and o.fleet.log or {}) do K.step(p,r.seat) end
    else for _,board in ipairs(o.stack or {}) do K.step(p,board.turn) end end
    return K.reward(o,p,o.finishedAt)
end
