-- Host-authoritative, opt-in three-seat casual group table. All communication
-- is on registered protocol 400, opcode 31. No external service or chat.
-- The group transport is not confidential: modified clients can see cards.
local C=CZMiniGames
local D=C.DDZ
local T={}
C.DDZTables=T
local floor=math.floor
local SEARCH,ADVERT,JOIN,WATCH,LEAVE,SYNC=1,2,3,4,5,6
local HEAD,HAND1,HAND2,HAND3,LAST=7,8,9,10,11
local SEAT,START,BID,PLAY,HEART,TRANSFER,CLOSE=12,13,14,15,16,17,18
local SCORE,READY=19,21
local function lobby() return {stage="lobby",hands={{},{},{}},kitty={},lastCards={},turn=0,dealer=1,points=D.freshPoints(),bombs=0} end
local BASE=16777216
-- Split signed scores into two 24-bit parts. Exact in Lua numbers over the
-- whole ±2^47 range, much larger than any plausible room lifetime.
local SCORE_BIAS=140737488355328
local function parts(v) v=v+SCORE_BIAS;return v%BASE,floor(v/BASE) end
local function uint24(v) return type(v)=="number" and v>=0 and v<BASE and v==floor(v) end
local function allReady(t)
    if t.s.stage~="done" then return false end
    for i=1,3 do if t.seats[i]~=0 and not t.ready[i] then return false end end
    return true
end
function T.isReady(t,i) return not not (t.seats[i]==0 or t.ready and t.ready[i]) end
function T.readyCount(t)
    local n=0;for i=1,3 do if T.isReady(t,i) then n=n+1 end end;return n
end
local function selfTag(o) return C.tag(o.me) end
local function seatOf(t,tag)
    for i=1,3 do if tag~=0 and t.seats[i]==tag then return i end end
end
local function nameFor(o,tag)
    if tag==selfTag(o) then return o.me end
    for _,v in ipairs(o.group or {}) do if C.tag(v.name)==tag and not v.block then return v.name,v end end
end
T.nameFor=nameFor
T.seatOf=seatOf
function T.mySeat(o) local t=o.ddz;return t and seatOf(t,selfTag(o)) end
local function isHost(o,t) return t.host==selfTag(o) and t.role=="host" end
T.isHost=function(o) return o.ddz and isHost(o,o.ddz) end
local function cleanHand(t)
    t.selected={};t.pending=nil;t.pendingAt=nil;t.notice=nil
end
local function changed(o,t)
    o.dirty=true
    t.lastChange=t.clock
end
local function sound(o,kind)
    if not o.sv.sound or not PlaySound or not SOUNDS then return end
    local s
    if kind=="win" then s=SOUNDS.DUEL_WON or SOUNDS.QUEST_COMPLETE
    elseif kind=="deal" then s=SOUNDS.BOOK_OPEN or SOUNDS.BOOK_PAGE_TURN or SOUNDS.DEFAULT_CLICK
    elseif kind=="pass" then s=SOUNDS.DEFAULT_CLICK
    else s=SOUNDS.BOOK_PAGE_TURN or SOUNDS.INVENTORY_ITEM_SELECTED or SOUNDS.DEFAULT_CLICK end
    if s then PlaySound(s) end
end
local function remote(t)
    for _,id in ipairs(t.seats) do if id~=0 and id~=t.host then return true end end
    return next(t.watchers)~=nil
end
local function packet(t,kind,data,to,seq,ack,sid)
    return {v=C.wireVersion or 2,to=to or 0,sid=sid or t.sid,op=31,seq=seq or t.rev,ack=ack or 0,arg=kind,body=data or {}}
end
local function queue(o,t,kind,data,to,seq,ack,sid)
    if not o.wire or #o.group==0 then return end
    if #t.out>=40 then
        -- An overloaded table fails closed to resynchronization, not unbounded retries.
        t.notice="busy";o.dirty=true;return
    end
    t.out[#t.out+1]=packet(t,kind,data,to,seq,ack,sid)
end
local function announce(o,t,kind,data)
    if remote(t) then queue(o,t,kind,data) end
end
local function setSeat(o,t,i,tag)
    if i<1 or i>3 then return end
    if t.seats[i]~=tag then
        t.ready[i]=nil
        if C.Collection and (t.s.stage=="bid" or t.s.stage=="play") then C.Collection.invalidate(t.collectionProof) end
    end
    t.seats[i]=tag;cleanHand(t);changed(o,t)
end
local function startState(o,t,seed,dealer)
    t.s=D.new(seed,dealer,t.s.points)
    t.roundId=t.rev+1;t.ready={}
    if C.Collection then t.collectionProof=C.Collection.begin(o,"ddz",t.sid,t.roundId,t.clock,t.seats) end
    cleanHand(t);t.aiAt=t.clock+1.1;changed(o,t);sound(o,"deal")
end
local function action(o,t,k,seat,data)
    local ok
    if k==BID then ok=D.bid(t.s,seat,data[1])
    else local cards=D.unpack(data);if cards then ok=D.play(t.s,seat,cards) end end
    if ok then
        if C.Collection and k==PLAY and (data[1]+data[2]+data[3]>0) then C.Collection.step(t.collectionProof,seat) end
        if C.Collection and k==PLAY and t.s.stage=="done" then C.Collection.reward(o,t.collectionProof,t.clock) end
        cleanHand(t); t.aiAt=t.clock+1.15;changed(o,t)
        if t.s.stage=="done" then
            t.ready={};t.aiAt=t.clock+1.5;sound(o,"win")
        elseif k==BID then sound(o,"pass") else sound(o,#data==3 and (data[1]+data[2]+data[3]>0 and "play" or "pass") or "pass") end
    end
    return ok
end
local function event(o,t,k,data)
    if k==SEAT then
        local i,tag=data[1],data[2]
        if not i or not tag or i<1 or i>3 then return false end
        setSeat(o,t,i,tag)
    elseif k==START then
        local seed,dealer=data[1],data[2]
        if not seed or seed<1 or not dealer or dealer<1 or dealer>3 then return false end
        startState(o,t,seed,dealer)
    elseif k==READY then
        local seat,flag,round=data[1],data[2],data[3]
        if t.s.stage~="done" or round~=t.roundId or not seat or seat%1~=0 or seat<1 or seat>3
            or t.seats[seat]==0 or (flag~=0 and flag~=1) or (t.ready[seat] and 1 or 0)==flag then return false end
        t.ready[seat]=flag==1 or nil
        if T.mySeat(o)==seat then cleanHand(t) end
        t.aiAt=t.clock+.8;changed(o,t)
    elseif k==BID then
        if not action(o,t,k,data[1],{data[2]}) then return false end
    elseif k==PLAY then
        if not action(o,t,k,data[1],{data[2],data[3],data[4]}) then return false end
    else return false end
    return true
end
local function commit(o,t,k,data)
    if not isHost(o,t) or not event(o,t,k,data) then return false end
    t.rev=t.rev+1;announce(o,t,k,data);return true
end
local function sendSnapshot(o,t,target)
    -- Six compact packets, one revision. A seat's lower score word shares
    -- the existing hand packet and its high word travels with score metadata.
    -- Suppress duplicate replies while the slow shared channel drains.
    local r=t.rev
    t.snapshots=t.snapshots or {}
    local old=t.snapshots[target]
    if old and t.clock-old.at<12 and old.rev==r then return end
    if #t.out>34 then return end
    t.snapshots[target]={at=t.clock,rev=r}
    queue(o,t,HEAD,{t.seats[1],t.seats[2],t.seats[3],D.meta(t.s)},target,r)
    local hi={}
    for i=1,3 do
        local lo;lo,hi[i]=parts(t.s.points[i])
        local hand=D.pack(t.s.hands[i]);hand[4]=lo
        queue(o,t,HAND1+i-1,hand,target,r)
    end
    local a=D.pack(t.s.lastCards);a[4]=D.kittyPack(t.s.kitty)
    queue(o,t,LAST,a,target,r)
    local mask=0;for i=1,3 do if t.ready[i] then mask=mask+2^(i-1) end end
    hi[4]=(t.roundId or 0)*128+mask*16+(t.s.bombs or 0)
    queue(o,t,SCORE,hi,target,r)
end
local function requestSync(o,t)
    if t.clock<(t.nextSync or 0) or t.host==selfTag(o) then return end
    t.nextSync=t.clock+7
    t.syncing=true;t.notice="sync";changed(o,t)
    queue(o,t,SYNC,{},t.host)
end
local function advertisement(o,t,to)
    local n=0;for _,tag in ipairs(t.seats) do if tag~=0 then n=n+1 end end
    queue(o,t,ADVERT,{n,t.s.stage=="lobby" and 0 or 1,o.sv.spectators and 1 or 0},to)
end
local function newTable(o,discovered)
    local tag=selfTag(o)
    local t={sid=1+C.random24()%16777215,rev=0,host=tag,seats={tag,0,0},role="host",s=lobby(),clock=0,watchers={},out={},selected={},discovered=discovered or {},lastHeart=0,lastChange=0,ready={},roundId=0}
    o.ddz=t;o.phase="ddz";o.open=true;o.mini=false;o.view=nil;o.dirty=true
    queue(o,t,SEARCH,{},0,0,0,0)
    return t
end
function T.open(o)
    if C.CollectionTrade and C.CollectionTrade.blocksGame and C.CollectionTrade.blocksGame(o) then return false end
    if o.phase=="ddz" then o:show(true);return end
    if o.phase~="home" then
        if o.phase~="lobby" then return end
        o:leave(false)
        if o.phase~="home" then return end
    end
    newTable(o)
    if o.focus then o.focus() end
end
function T.refreshTables(o)
    local t=o.ddz;if not t or t.clock<(t.nextSearch or 0) then return end
    t.nextSearch=t.clock+5;t.discovered={};queue(o,t,SEARCH,{},0,0,0,0);changed(o,t)
end
function T.canSwitch(o,t)
    if C.CollectionTrade and C.CollectionTrade.blocksGame and C.CollectionTrade.blocksGame(o) then return false end
    return isHost(o,t) and not remote(t) and t.s.stage~="bid" and t.s.stage~="play"
end
function T.join(o,host,sid,watch)
    local old=o.ddz;if not old or not o.wire or not T.canSwitch(o,old) then return end
    local name,u=nameFor(o,host);if not name or not u or not u.online or host==selfTag(o) then return end
    local t={sid=sid,host=host,rev=0,seats={0,0,0},role=watch and "watch" or "joining",s=lobby(),clock=old.clock,watchers={},out={},selected={},discovered=old.discovered,syncing=true,notice="sync",lastHeart=old.clock,nextSync=old.clock+9,joinWatch=watch,pendingJoin=true,ready={},roundId=0}
    o.ddz=t;queue(o,t,watch and WATCH or JOIN,{},host,0);changed(o,t)
end
function T.start(o)
    local t=o.ddz
    if not t or t.leaving or t.closed or not isHost(o,t) or t.combat or (t.s.stage~="lobby" and t.s.stage~="done" and t.s.stage~="redeal") or #t.out>3 or (t.s.stage=="done" and not allReady(t)) then return end
    local dealer=t.s.stage=="lobby" and 1 or (t.s.dealer or 1)%3+1
    commit(o,t,START,{1+C.random24()%16777215,dealer})
end
function T.rematchReady(o)
    local t=o.ddz;local seat=T.mySeat(o)
    if not t or not seat or t.leaving or t.closed or t.combat or t.syncing or t.pending or t.s.stage~="done" then return false end
    local data={seat,t.ready[seat] and 0 or 1,t.roundId}
    if isHost(o,t) then return commit(o,t,READY,data) end
    queue(o,t,READY,data,t.host,t.rev);t.pending=READY;t.pendingAt=t.clock;changed(o,t);return true
end
function T.choose(o,id)
    local t=o.ddz;local seat=T.mySeat(o)
    if not t or not seat or t.syncing or t.pending or t.combat or t.s.stage~="play" or t.s.turn~=seat then return end
    local found=false;for _,v in ipairs(t.s.hands[seat]) do if v==id then found=true end end
    if not found then return end
    t.selected[id]=not t.selected[id] or nil;changed(o,t)
end
function T.selected(o)
    local out={};for id in pairs(o.ddz.selected) do out[#out+1]=id end;return D.sort(out)
end
function T.clear(o) if o.ddz then o.ddz.selected={};changed(o,o.ddz) end end
function T.hint(o)
    local t=o.ddz;local i=T.mySeat(o)
    if not t or not i or t.s.stage~="play" or t.s.turn~=i or t.syncing or t.pending or t.combat then return end
    local p=D.pick(t.s,i,o.sv.level or 2);t.selected={}
    for _,id in ipairs(p) do t.selected[id]=true end;changed(o,t)
end
function T.validSelected(o)
    local t=o.ddz;local cards=T.selected(o)
    return #cards>0 and D.beats(D.classify(cards),t.s.lastSeat~=0 and D.classify(t.s.lastCards) or nil)
end
function T.act(o,bid,pass)
    local t=o.ddz;local seat=T.mySeat(o)
    if not t or t.leaving or not seat or t.pending or t.syncing or t.combat or t.s.turn~=seat then return end
    local kind,data
    if t.s.stage=="bid" then
        if bid==nil or bid<0 or bid>3 or (bid>0 and bid<=t.s.high) then return end
        kind,data=BID,{seat,bid}
    elseif t.s.stage=="play" then
        if not pass and not T.validSelected(o) then return end
        if pass and t.s.lastSeat==0 then return end
        local a=D.pack(pass and {} or T.selected(o))
        kind,data=PLAY,{seat,a[1],a[2],a[3]}
    else return end
    if isHost(o,t) then commit(o,t,kind,data)
    else
        queue(o,t,kind,data,t.host,t.rev);t.pending=kind;t.pendingAt=t.clock;changed(o,t)
    end
end
local function finishSnapshot(o,t,p,kind)
    if p.seq<t.rev then return end
    local a=t.incoming
    if a and a.rev>p.seq then return end
    if not a or a.rev~=p.seq then a={rev=p.seq,parts={}};t.incoming=a end
    a.parts[kind]=C.deepCopy(p.body)
    local b=a.parts
    if not (b[HEAD] and b[HAND1] and b[HAND2] and b[HAND3] and b[LAST] and b[SCORE]) then return end
    local h=b[HEAD];if #h~=4 then return end;local s=D.fromMeta(h[4] or 7)
    if not s then return end
    local seen={}
    for i=1,3 do
        local cards=D.unpack(b[HAND1+i-1]);if not cards or #cards>20 then return end
        for _,id in ipairs(cards) do if seen[id] then return end;seen[id]=true end
        s.hands[i]=cards
    end
    s.lastCards=D.unpack(b[LAST]) or {}
    s.kitty=D.kittyUnpack(b[LAST][4] or 0)
    if s.stage~="lobby" and (#s.kitty~=3 or s.dealer<1 or s.dealer>3) then return end
    local hi=b[SCORE]
    if #hi~=4 then return end
    for i=1,4 do if not uint24(hi[i]) then return end end
    local bombs,round=hi[4]%16,floor(hi[4]/128)
    if bombs>14 or round>p.seq then return end
    for i=1,3 do
        local lo=b[HAND1+i-1][4]
        if not uint24(lo) then return end
        s.points[i]=lo+hi[i]*BASE-SCORE_BIAS
    end
    s.bombs=bombs
    local ready={};for i=1,3 do if floor(hi[4]/2^(i+3))%2==1 and h[i]~=0 then ready[i]=true end end
    -- Missing accepted actions cannot produce local ticket proof.
    if C.Collection and (p.seq>t.rev or round~=t.roundId) then C.Collection.invalidate(t.collectionProof) end
    t.ready=ready;t.roundId=round
    t.seats={h[1],h[2],h[3]};t.s=s;t.rev=p.seq;t.incoming=nil;t.syncing=false;t.pendingJoin=false
    t.role=seatOf(t,selfTag(o)) and "guest" or "watch";t.notice=nil;t.lastHeart=t.clock
    cleanHand(t);changed(o,t)
    -- If events arrived after the snapshot began, replay contiguous revisions.
    local pending=t.buffer or {};t.buffer={}
    for r=t.rev+1,t.rev+80 do local e=pending[r];if not e then break end
        if not event(o,t,e.arg,e.body) then requestSync(o,t);break end;t.rev=r
    end
    for r in pairs(pending) do if r>t.rev then requestSync(o,t);break end end
end
function T.receive(o,from,p)
    local t=o.ddz
    if not t or t.leaving or o.phase~="ddz" or not p or p.v~=(C.wireVersion or 2) or p.op~=31 or type(p.body)~="table" then return end
    local code,tag=p.arg,C.tag(from)
    if tag==selfTag(o) or p.to~=0 and p.to~=selfTag(o) then return end
    if code==SEARCH and p.sid==0 then if isHost(o,t) then advertisement(o,t,tag) end;return end
    if code==ADVERT then
        t.discovered[tag]={sid=p.sid,count=p.body[1],playing=p.body[2]==1,watch=p.body[3]==1,at=t.clock,name=from}
        changed(o,t);return
    end
    if p.sid~=t.sid then return end
    if isHost(o,t) then
        local seat=seatOf(t,tag)
        t.seen=t.seen or {};if seat or t.watchers[tag] then t.seen[tag]=t.clock end
        if code==JOIN then
            if not seat then
                local open
                for i=1,3 do if t.seats[i]==0 then open=i;break end end
                if not open then queue(o,t,CLOSE,{1},tag);return end
                t.watchers[tag]=nil;t.seen[tag]=t.clock
                if not commit(o,t,SEAT,{open,tag}) then return end
            end
            t.lastSync=t.lastSync or {};if t.clock>=(t.lastSync[tag] or 0) then t.lastSync[tag]=t.clock+5;sendSnapshot(o,t,tag) end
        elseif code==WATCH then
            if o.sv.spectators or seat then t.watchers[tag]=true;t.seen[tag]=t.clock;sendSnapshot(o,t,tag)
            else queue(o,t,CLOSE,{2},tag) end
        elseif code==SYNC then
            if seat or t.watchers[tag] or o.sv.spectators then
                if not seat then t.watchers[tag]=true end;t.seen[tag]=t.clock
                if not t.lastSync then t.lastSync={} end
                if t.clock>=(t.lastSync[tag] or 0) then
                    t.lastSync[tag]=t.clock+5;sendSnapshot(o,t,tag)
                end
            end
        elseif code==LEAVE then
            t.watchers[tag]=nil;t.seen[tag]=nil
            if seat then commit(o,t,SEAT,{seat,0}) end
        elseif code==READY and p.to==selfTag(o) and seat and p.body[1]==seat then
            if not t.combat and t.s.stage=="done" and p.body[3]==t.roundId then
                if not commit(o,t,READY,p.body) then sendSnapshot(o,t,tag) end
            elseif not t.combat then sendSnapshot(o,t,tag) end
        elseif (code==BID or code==PLAY) and p.to==selfTag(o) and seat and p.body[1]==seat then
            if p.seq==t.rev and not t.combat then
                if not commit(o,t,code,p.body) then sendSnapshot(o,t,tag) end
            elseif p.seq~=t.rev then sendSnapshot(o,t,tag) end
        end
        return
    end
    if tag~=t.host then return end
    t.lastHeart=t.clock
    if code==CLOSE then t.notice="closed";t.syncing=true;t.closed=true;changed(o,t);return end
    if code==HEART then
        if t.pendingJoin then
            if t.clock>=(t.nextSync or 0) then t.nextSync=t.clock+8;queue(o,t,t.joinWatch and WATCH or JOIN,{},t.host,0) end
        elseif p.seq>t.rev then requestSync(o,t) end
        return
    end
    if (code>=HEAD and code<=LAST) or code==SCORE then finishSnapshot(o,t,p,code);return end
    if code==TRANSFER and p.seq==t.rev+1 and p.body[1] and p.body[2] then
        local old=seatOf(t,t.host)
        if old and p.body[1]==old and seatOf(t,p.body[2]) then
            if C.Collection then C.Collection.invalidate(t.collectionProof) end
            t.seats[old]=0;t.ready[old]=nil;t.host=p.body[2];t.rev=p.seq;t.lastHeart=t.clock;t.syncing=false
            t.role=t.host==selfTag(o) and "host" or (seatOf(t,selfTag(o)) and "guest" or "watch")
            t.watchers={};t.seen={};for _,id in ipairs(t.seats) do if id~=0 then t.seen[id]=t.clock end end;t.aiAt=t.clock+2;cleanHand(t);changed(o,t)
            if t.role~="host" then requestSync(o,t) end
        end
        return
    end
    if (code<SEAT or code>PLAY) and code~=READY or p.seq<=t.rev then return end
    if t.syncing or p.seq~=t.rev+1 then
        t.buffer=t.buffer or {};if p.seq<=t.rev+80 then t.buffer[p.seq]=C.deepCopy(p) end
        requestSync(o,t);return
    end
    if event(o,t,code,p.body) then t.rev=p.seq else requestSync(o,t) end
end
local function elect(o,t)
    local old=seatOf(t,t.host);if not old then return false end
    local winner
    for i=1,3 do local tag=t.seats[i];if tag~=0 and tag~=t.host then
        local name,u=nameFor(o,tag)
        if name and (tag==selfTag(o) or (u and u.online)) then winner=tag;break end
    end end
    if not winner then t.closed=true;t.syncing=true;t.notice="closed";changed(o,t);return false end
    if C.Collection then C.Collection.invalidate(t.collectionProof) end
    t.seats[old]=0;t.ready[old]=nil;t.host=winner;t.role=winner==selfTag(o) and "host" or (T.mySeat(o) and "guest" or "watch")
    t.rev=t.rev+1;t.lastHeart=t.clock;t.watchers={};t.seen={};for _,id in ipairs(t.seats) do if id~=0 then t.seen[id]=t.clock end end;t.aiAt=t.clock+2
    t.syncing=false;cleanHand(t);changed(o,t)
    if t.role~="host" then requestSync(o,t) end
    return true
end
local function resetLocal(o,hide)
    o.ddz=nil;o.ddzAutoMini=nil;o:reset();o.open=not hide;o.dirty=true
end
function T.leave(o,hide)
    local t=o.ddz;if not t or t.leaving then return end
    if o.wire and #o.group>0 then
        if isHost(o,t) then
            local nextHost
            for _,tag in ipairs(t.seats) do if tag~=0 and tag~=t.host then
                local _,u=nameFor(o,tag);if u and u.online then nextHost=tag;break end
            end end
            if nextHost then
                queue(o,t,TRANSFER,{seatOf(t,t.host),nextHost},0,t.rev+1)
            elseif remote(t) then queue(o,t,CLOSE,{},0,t.rev+1) end
            if #t.out>0 then
                t.leaving=true;t.leaveHide=hide;t.leaveAt=t.clock
                t.notice="leaving";o.open=not hide;o.dirty=true;return
            end
        else
            -- Queue guest departure using the same rate limit; host also expires
            -- silent seats if the connection disappears before this can send.
            queue(o,t,LEAVE,{},t.host)
            t.leaving=true;t.leaveHide=hide;t.leaveAt=t.clock;o.open=not hide;o.dirty=true;return
        end
    end
    resetLocal(o,hide)
end
function T.takeSeat(o)
    local t=o.ddz
    if not t or t.role~="watch" or t.syncing or t.pendingJoin then return end
    if not (t.seats[1]==0 or t.seats[2]==0 or t.seats[3]==0) then return end
    t.pendingJoin=true;t.joinWatch=false;t.syncing=true;t.nextSync=t.clock+9
    queue(o,t,JOIN,{},t.host,0);changed(o,t)
end
function T.tick(o,dt,combat)
    local t=o.ddz;if not t or o.phase~="ddz" then return end
    t.clock=t.clock+dt
    local busy=combat or false
    if isHost(o,t) and IsUnitInCombat then
        for _,tag in ipairs(t.seats) do local _,u=nameFor(o,tag);if u and u.online and u.unit and IsUnitInCombat(u.unit) then busy=true end end
    end
    if busy~=t.combat then t.combat=busy;changed(o,t) end
    if combat and o.sv.minimize and not o.mini then o.mini=true;o.ddzAutoMini=true;o.dirty=true
    elseif not combat and o.ddzAutoMini then o.mini=false;o.ddzAutoMini=nil;o.dirty=true end
    if not busy and #t.out>0 and t.clock>=(t.nextSend or 0) then
        local p=table.remove(t.out,1);t.nextSend=t.clock+1.15
        if o.wire then o.wire.emit(p) end
    end
    if t.leaving then
        if #t.out==0 or #o.group==0 or t.clock-t.leaveAt>60 then resetLocal(o,t.leaveHide) end
        return
    end
    for tag,a in pairs(t.discovered) do if t.clock-a.at>40 then t.discovered[tag]=nil;changed(o,t) end end
    if t.closed then return end
    if isHost(o,t) then
        for i,tag in ipairs(t.seats) do if tag~=0 and tag~=t.host then
            local _,u=nameFor(o,tag)
            t.missing=t.missing or {}
            if not u or not u.online or (not busy and t.seen and t.seen[tag] and t.clock-t.seen[tag]>60) then
                t.missing[tag]=t.missing[tag] or t.clock
                if t.clock-t.missing[tag]>=2 then commit(o,t,SEAT,{i,0});t.missing[tag]=nil end
            else t.missing[tag]=nil end
            if busy and t.seen then t.seen[tag]=t.clock end
        end end
        for tag in pairs(t.watchers) do local _,u=nameFor(o,tag);if not u or not u.online or not o.sv.spectators or (not busy and t.seen and t.seen[tag] and t.clock-t.seen[tag]>65) then t.watchers[tag]=nil;if u and u.online and not o.sv.spectators then queue(o,t,CLOSE,{2},tag) end end end
        if remote(t) and t.clock>=t.lastHeart+17 and #t.out<3 then
            t.lastHeart=t.clock;queue(o,t,HEART,{busy and 1 or 0})
        end
        if not busy and #t.out<3 then
            local s=t.s
            if s.stage=="done" and allReady(t) and t.clock>=(t.aiAt or 0) then T.start(o)
            elseif s.stage=="redeal" and t.clock>=t.aiAt+1 then T.start(o)
            elseif (s.stage=="bid" or s.stage=="play") and t.seats[s.turn]==0 and t.clock>=(t.aiAt or 0) then
                if s.stage=="bid" then commit(o,t,BID,{s.turn,D.bidAI(s,s.turn,o.sv.level or 2)})
                else local a=D.pack(D.pick(s,s.turn,o.sv.level or 2));commit(o,t,PLAY,{s.turn,a[1],a[2],a[3]}) end
            end
        end
    else
        local _,u=nameFor(o,t.host)
        if not u or not u.online then
            t.hostGone=t.hostGone or t.clock
            if t.clock-t.hostGone>=3 then
                if t.syncing or t.pendingJoin then t.closed=true;t.notice="closed";changed(o,t) else elect(o,t) end
            end
        else t.hostGone=nil end
        if not busy and not t.pendingJoin and t.clock>=(t.nextGuestHeart or 0) and #t.out<3 then
            t.nextGuestHeart=t.clock+21;queue(o,t,HEART,{},t.host)
        end
        if t.pendingJoin and t.clock>=(t.nextSync or 0) then
            t.nextSync=t.clock+10
            if t.clock-t.lastHeart>55 then t.closed=true;t.notice="closed";changed(o,t)
            else queue(o,t,t.joinWatch and WATCH or JOIN,{},t.host,0) end
        elseif t.pending and t.clock-(t.pendingAt or 0)>12 then requestSync(o,t);t.pendingAt=t.clock
        elseif t.syncing and t.clock>=(t.nextSync or 0) and not t.pendingJoin then requestSync(o,t)
        elseif t.clock-t.lastHeart>36 and not t.pendingJoin then requestSync(o,t) end
    end
end
