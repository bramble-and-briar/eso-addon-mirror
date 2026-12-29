-- Host-authoritative optional group rooms. Registered LGB protocol 400, op 31,
-- subcodes >=100. The group channel is public and NOT cryptographically private.
-- No chat, map pings, mail, currencies or automatic character actions.
local C=CZMiniGames
local P={}
C.PartyTable=P
C.PartyGames=C.PartyGames or {}
P.keys={"uno","werewolf","drawguess","mahjong","xiangqi","linkmatch","minesweeper","puzzle2048"}
local ids={} for i,k in ipairs(P.keys) do ids[k]=i end
local SEARCH,ADVERT,JOIN,SYNC,HEART,REQUEST,LEAVE,CLOSE,ACK=100,101,102,103,105,106,107,108,109
local OPEN,SEAT,VARIANT,START,ACT,READY=110,111,112,113,114,115
local MAXLOG=12000 -- bounded lifetime; a new room starts a fresh log
local function integer(v,hi) return type(v)=="number" and v==math.floor(v) and v>=0 and v<=(hi or 16777215) end
local function tag(o) return C.tag(o.me) end
local function member(o,id)
    if id==tag(o) then return o.me,true end
    for _,m in ipairs(o.group or {}) do if not m.block and C.tag(m.name)==id then return m.name,m.online,m.unit end end
end
local function host(o,t) return t and t.host==tag(o) and t.role=="host" end
local function findSlot(t,id)
    if id==0 then return end
    for i,v in ipairs(t.slots) do if v==id then return i end end
end
local function countOpen(t)
    local n=0 for i=1,#t.slots do if t.enabled[i] then n=n+1 end end return n
end
local function humans(t)
    local n=0 for _,id in ipairs(t.slots) do if id~=0 then n=n+1 end end return n
end
local function occupied(t)
    for i=1,#t.slots do if t.enabled[i] and t.slots[i]==0 and not t.G.ai then return false end end
    return true
end
local function allReady(t)
    for i=1,#t.slots do if t.slots[i]~=0 and not t.ready[i] then return false end end
    return humans(t)>0
end
local function defaultOpen(g,k)
    return k=="uno" and math.min(4,g.max) or g.min
end
local function blank(o,key,id,hostTag,role)
    local g=C.PartyGames[key]
    if not g then return end
    local t={key=key,gameId=ids[key],G=g,sid=id,host=hostTag,role=role,slots={},enabled={},ready={},names={},seats={},seatSlots={},clock=0,rev=0,round=0,variant=1,log={},inbox={},out={},watchers={},discovered={},seen={},replays={},lastHeart=0,nonce=0}
    for i=1,g.max do t.slots[i]=0;t.enabled[i]=i<=defaultOpen(g,key) end
    t.slots[1]=hostTag
    return t
end
local function sound(o,k)
    if not o.sv.sound or not PlaySound or not SOUNDS then return end
    local soundId=k=="win" and (SOUNDS.DUEL_WON or SOUNDS.QUEST_COMPLETE) or k=="start" and (SOUNDS.BOOK_OPEN or SOUNDS.DEFAULT_CLICK) or (SOUNDS.BOOK_PAGE_TURN or SOUNDS.DEFAULT_CLICK)
    if soundId then PlaySound(soundId) end
end
local function view(o,t)
    t.names,t.seats,t.seatSlots={},{},{}
    t.mySlot=findSlot(t,tag(o));t.mySeat=nil
    for i,enabled in ipairs(t.enabled) do if enabled then
        local n=#t.seats+1
        local id=t.slots[i];t.seats[n]=id;t.seatSlots[n]=i
        t.names[n]=(id~=0 and member(o,id)) or (t.G.ai and "CPU "..n or "—")
        if id==tag(o) then t.mySeat=n end
    end end
    t.canAct=not t.closed and not t.leaving and not t.syncing and not t.pending and not t.busy and not t.remoteBusy and t.s and not t.s.done and t.mySeat~=nil and occupied(t) and (t.G.anyTurn or t.s.turn==t.mySeat) or false
    t.act=function(action,a,b) return P.action(o,action,a,b) end
    o.dirty=true
end
local function packet(t,kind,data,to,seq,ack,sid)
    return {v=C.wireVersion,to=to or 0,sid=sid or t.sid,op=31,seq=seq or t.rev,ack=ack or 0,arg=kind,body=data or {}}
end
local function push(o,t,p)
    if not o.wire or #o.group==0 then return false end
    if #t.out>=24 then t.notice="network";return false end
    t.out[#t.out+1]=p
    return true
end
local function queue(o,t,k,d,to,seq,ack,sid) return push(o,t,packet(t,k,d,to,seq,ack,sid)) end
local function remote(t)
    for _,id in ipairs(t.slots) do if id~=0 and id~=t.host then return true end end
    return next(t.watchers)~=nil
end
local function accepted(o,t)
    t.notice=nil;t.pending=nil;t.aiAt=t.clock+0.65
    view(o,t)
end
local function apply(o,t,k,b,quiet)
    if type(b)~="table" or #b~=4 then return false end
    for _,v in ipairs(b) do if not integer(v) then return false end end
    if k==OPEN then
        local i,on=b[1],b[2]==1
        if t.s or i<1 or i>#t.slots or t.slots[i]~=0 or b[2]>1 or t.enabled[i]==on then return false end
        if not on and countOpen(t)<=t.G.min then return false end
        t.enabled[i]=on;t.ready={}
    elseif k==SEAT then
        local i,id=b[1],b[2]
        if i<1 or i>#t.slots or not t.enabled[i] or t.slots[i]==t.host or (id~=0 and findSlot(t,id)) then return false end
        if id~=0 and t.slots[i]~=0 then return false end
        if C.Collection and t.s and not t.s.done then C.Collection.invalidate(t.collectionProof) end
        t.slots[i]=id;t.ready[i]=nil
        if not t.s then t.ready={} end
    elseif k==VARIANT then
        local v=b[1];if t.s or not t.G.variants or not t.G.variants[v] then return false end
        t.variant=v;t.ready={}
    elseif k==START then
        if b[1]==0 or b[2]~=t.variant or b[3]~=t.round+1 or b[4]~=countOpen(t) or (t.s and not t.s.done) or not occupied(t) then return false end
        local ok,s=pcall(t.G.new,b[4],b[1],b[2],t.s)
        if not ok or type(s)~="table" then t.notice="engine";return false end
        t.s=s;t.round=b[3];t.ready={};t.started=true
        if C.Collection then
            local seats={}
            for i,on in ipairs(t.enabled) do if on then seats[#seats+1]=t.slots[i] end end
            t.collectionProof=C.Collection.begin(o,t.key,t.sid,t.round,t.clock,seats)
            if quiet then C.Collection.invalidate(t.collectionProof) end
        end
        if not quiet then sound(o,"start") end
    elseif k==ACT then
        local seat,act,a,c=b[1],b[2],b[3],b[4]
        if not t.s or t.s.done or not occupied(t) or seat<1 or seat>countOpen(t) or (not t.G.anyTurn and t.s.turn~=seat) then return false end
        local ok,result=pcall(t.G.act,t.s,seat,act,a,c)
        if not ok then t.notice="engine";return false end
        if not result then return false end
        if C.Collection then
            if quiet then C.Collection.invalidate(t.collectionProof) end
            -- Setup, pass, reveal, and housekeeping are not credit by themselves.
            local meaningful=t.key~="drawguess" or act==1 or act==2 or act==7
            if t.key=="uno" then meaningful=act==1 or act==2 end
            if meaningful then C.Collection.step(t.collectionProof,seat) end
            if t.s.done then C.Collection.reward(o,t.collectionProof,t.clock) end
        end
        -- Local view-only input (selection, color modal, strokes) may be cleared by each game's own renderer.
        if not quiet then sound(o,t.s.done and "win" or "move") end
    elseif k==READY then
        local i=b[1]
        if i<1 or i>#t.slots or t.slots[i]==0 or not t.s or not t.s.done or b[2]>1 then return false end
        t.ready[i]=b[2]==1
    else return false end
    return true
end
local function record(t,k,b,seq)
    t.rev=seq;t.log[seq]={k=k,b=C.deepCopy(b)}
end
local function commit(o,t,k,b)
    if not host(o,t) or t.closed or t.leaving or t.rev>=MAXLOG or (remote(t) and #t.out>=16) then
        t.notice="network";view(o,t);return false
    end
    if not apply(o,t,k,b) then view(o,t);return false end
    record(t,k,b,t.rev+1)
    if remote(t) then queue(o,t,k,b,0,t.rev) end
    accepted(o,t)
    return true
end
local function request(o,t,k,b)
    if t.closed or t.leaving or t.syncing or t.pending or t.busy or t.remoteBusy or not o.wire or #o.group==0 then return false end
    t.nonce=t.nonce%65534+1
    if not queue(o,t,k,b,t.host,t.rev,t.nonce) then return false end
    t.pending={k=k,b=b,nonce=t.nonce,at=t.clock,tries=1,rev=t.rev};view(o,t);return true
end
function P.open(o,key)
    if C.CollectionTrade and C.CollectionTrade.blocksGame and C.CollectionTrade.blocksGame(o) then return false end
    if o.phase~="home" or not C.PartyGames[key] then return false end
    local t=blank(o,key,1+C.random24()%16777215,tag(o),"host")
    if not t then return false end
    o.party=t;o.phase="party";o.open=true;o.mini=false;o.view=nil;o.dirty=true
    t.nextSearch=0
    P.refresh(o)
    if o.focus then o.focus() end
    view(o,t);return true
end
function P.refresh(o)
    local t=o.party;if not t or t.clock<(t.nextSearch or 0) then return end
    t.nextSearch=t.clock+6;t.discovered={}
    queue(o,t,SEARCH,{t.gameId},0,0,0,0);view(o,t)
end
function P.isHost(o) return host(o,o.party) end
function P.slotName(o,t,i)
    local id=t.slots[i]
    if id==0 then return end
    return member(o,id) or "?"
end
function P.canSwitch(o)
    if C.CollectionTrade and C.CollectionTrade.blocksGame and C.CollectionTrade.blocksGame(o) then return false end
    local t=o.party;return host(o,t) and not t.s and not remote(t)
end
function P.join(o,h,sid)
    local old=o.party
    if not old or not P.canSwitch(o) or not o.wire or h==tag(o) or not select(2,member(o,h)) then return end
    local t=blank(o,old.key,sid,h,"guest");o.party=t;t.syncing=true;t.joining=true;t.lastHeart=t.clock;t.nextSync=t.clock+8
    queue(o,t,JOIN,{t.gameId},h,0);view(o,t)
end
function P.toggle(o,i)
    local t=o.party;if not t or not host(o,t) then return false end
    return commit(o,t,OPEN,{i,t.enabled[i] and 0 or 1,0,0})
end
function P.variant(o,i)
    local t=o.party;if not t or not host(o,t) then return false end
    return commit(o,t,VARIANT,{i,0,0,0})
end
function P.take(o,i)
    local t=o.party; if not t or t.mySlot or not t.enabled[i] or t.slots[i]~=0 or (not o.sv.spectators and host(o,t)) then return false end
    if host(o,t) then return commit(o,t,SEAT,{i,tag(o),0,0}) end
    return request(o,t,SEAT,{i,1,0,0})
end
function P.stand(o)
    local t=o.party;if not t or not t.mySlot or host(o,t) or (t.s and not t.s.done and not t.G.ai) then return false end
    return request(o,t,SEAT,{t.mySlot,0,0,0})
end
function P.canStart(o)
    local t=o.party
    return t and host(o,t) and not t.closed and not t.leaving and not t.busy and occupied(t) and countOpen(t)>=t.G.min and (not t.s or (t.s.done and allReady(t)))
end
function P.start(o)
    local t=o.party
    if not P.canStart(o) then return false end
    return commit(o,t,START,{1+C.random24()%16777215,t.variant,t.round+1,countOpen(t)})
end
function P.ready(o)
    local t=o.party;if not t or not t.mySlot or not t.s or not t.s.done then return false end
    local b={t.mySlot,t.ready[t.mySlot] and 0 or 1,0,0}
    if host(o,t) then return commit(o,t,READY,b) end
    return request(o,t,READY,b)
end
function P.action(o,a,b,c)
    local t=o.party
    if not t or not t.canAct or not integer(a) or not integer(b or 0) or not integer(c or 0) then return false end
    local d={t.mySeat,a,b or 0,c or 0}
    if host(o,t) then return commit(o,t,ACT,d) end
    return request(o,t,REQUEST,d)
end
local function sync(o,t)
    if t.clock<(t.nextSync or 0) then return end
    t.nextSync=t.clock+8;t.syncing=true
    queue(o,t,t.joining and JOIN or SYNC,{t.gameId},t.host,t.rev);view(o,t)
end
local function advert(o,t,to)
    queue(o,t,ADVERT,{t.gameId,humans(t),countOpen(t),t.s and 1 or 0},to,t.rev)
end
local function replay(t,id,from)
    t.replays[id]=math.max(1,math.min(from,t.rev+1));t.seen[id]=t.clock
end
local function guestCommit(o,t,p)
    if p.seq<=t.rev or p.seq>MAXLOG or p.seq>t.rev+MAXLOG then return end
    t.inbox[p.seq]={k=p.arg,b=C.deepCopy(p.body)}
    local changed=false
    while t.inbox[t.rev+1] do
        local n=t.rev+1;local e=t.inbox[n]
        if not apply(o,t,e.k,e.b,t.syncing) then
            t.notice="engine";t.closed=true;view(o,t);return
        end
        t.inbox[n]=nil;record(t,e.k,e.b,n);changed=true
    end
    if changed then
        if t.target and t.rev>=t.target then t.syncing=false;t.joining=false end
        accepted(o,t)
    end
    if next(t.inbox) and not t.syncing then t.nextSync=0;sync(o,t) end
end
local function reset(o,hide)
    o.party=nil;o.partyAutoMini=nil;o:reset();o.open=not hide;o.mini=false;o.dirty=true
end
function P.leave(o,hide)
    local t=o.party;if not t then return end
    if t.leaving then return end
    if t.closed or not o.wire or #o.group==0 or (host(o,t) and not remote(t)) then reset(o,hide);return end
    t.out={}
    queue(o,t,host(o,t) and CLOSE or LEAVE,{},host(o,t) and 0 or t.host)
    t.leaving=true;t.leaveAt=t.clock;t.hide=hide;o.open=not hide;view(o,t)
end
function P.receive(o,from,p)
    local t=o.party
    if not t or t.closed or t.leaving or not p or p.v~=C.wireVersion or not integer(p.seq,65535) or not integer(p.ack,65535) or not integer(p.arg,65535) or type(p.body)~="table" or #p.body>4 then return end
    local id= C.tag(from)
    if id==tag(o) or not select(2,member(o,id)) or (p.to~=0 and p.to~=tag(o)) then return end
    local k=p.arg
    for _,v in ipairs(p.body) do if not integer(v) then return end end
    if k==SEARCH and p.sid==0 and p.body[1]==t.gameId and host(o,t) and o.sv.spectators~=false then advert(o,t,id);return end
    if k==ADVERT and p.body[1]==t.gameId and integer(p.sid) and p.sid>0 and p.body[2] and p.body[3] then
        t.discovered[id]={sid=p.sid,name=from,humans=p.body[2],open=p.body[3],playing=p.body[4]==1,at=t.clock}
        view(o,t);return
    end
    if p.sid~=t.sid then return end
    if host(o,t) then
        if k==JOIN then
            if p.body[1]~=t.gameId then return end
            if o.sv.spectators==false and not findSlot(t,id) then queue(o,t,CLOSE,{},id);return end
            t.watchers[id]=true;t.seen[id]=t.clock;replay(t,id,p.seq+1)
            queue(o,t,HEART,{t.rev,t.busy and 1 or 0},id)
            return
        end
        local slot=findSlot(t,id)
        if not slot and not t.watchers[id] then return end
        t.seen[id]=t.clock
        if k==SYNC then replay(t,id,p.seq+1);queue(o,t,HEART,{t.rev,t.busy and 1 or 0},id);return end
        if k==LEAVE then
            t.watchers[id]=nil;t.replays[id]=nil
            if slot then commit(o,t,SEAT,{slot,0,0,0}) end
            return
        end
        if k==HEART then return end
        local success=false
        t.lastReq=t.lastReq or {}
        if t.lastReq[id]~=p.ack and p.seq==t.rev and not t.busy and #p.body==4 then
            t.lastReq[id]=p.ack
            if k==SEAT then
                local i,join=p.body[1],p.body[2]
                if join==1 and not slot and t.enabled[i] and t.slots[i]==0 then
                    success=commit(o,t,SEAT,{i,id,0,0})
                elseif join==0 and slot==i and (not t.s or t.s.done or t.G.ai) then success=commit(o,t,SEAT,{i,0,0,0}) end
            elseif k==READY and slot and p.body[1]==slot then success=commit(o,t,READY,p.body)
            elseif k==REQUEST and slot then
                local n=0 for i=1,slot do if t.enabled[i] then n=n+1 end end
                if n==p.body[1] then success=commit(o,t,ACT,p.body) end
            end
        end
        if k==SEAT or k==READY or k==REQUEST then queue(o,t,ACK,{success and 1 or 0,t.rev},id,t.rev,p.ack) end
        return
    end
    if id~=t.host then return end
    t.lastHeart=t.clock
    if k==CLOSE then t.closed=true;t.pending=nil;t.syncing=false;t.notice="closed";view(o,t)
    elseif k==HEART then
        t.target=p.body[1] or p.seq;t.remoteBusy=p.body[2]==1
        if t.rev>=t.target then t.syncing=false;t.joining=false else sync(o,t) end
        view(o,t)
    elseif k==ACK then
        if t.pending and p.ack==t.pending.nonce then
            t.pending=nil
            if (p.body[2] or 0)>t.rev then t.nextSync=0;sync(o,t)
            elseif p.body[1]==0 then t.notice="rejected" end
            view(o,t)
        end
    elseif k>=OPEN and k<=READY then guestCommit(o,t,p) end
end
function P.tick(o,dt,combat)
    local t=o.party;if not t or o.phase~="party" then return end
    t.clock=t.clock+dt
    local busy=combat or false
    if host(o,t) and IsUnitInCombat then
        for _,id in ipairs(t.slots) do local _,online,unit=member(o,id);if online and unit and IsUnitInCombat(unit) then busy=true end end
    end
    if busy~=t.busy then t.busy=busy;view(o,t) end
    if combat and o.sv.minimize and not o.mini then o.mini=true;o.partyAutoMini=true;o.dirty=true
    elseif not combat and o.partyAutoMini then o.mini=false;o.partyAutoMini=nil;o.dirty=true end
    if not busy and o.wire and #o.group>0 and t.clock>=(t.nextSend or 0) then
        local p=t.out[1]
        if not p and host(o,t) then
            -- One replay frame per normal LGB opportunity. Prioritize new actions
            -- and round changes; spectators catch up in background without floods.
            local ids={} for id in pairs(t.replays) do ids[#ids+1]=id end table.sort(ids)
            if #ids>0 then
                t.replayCursor=(t.replayCursor or 0)%#ids+1
                local id=ids[t.replayCursor];local n=t.replays[id];local e=t.log[n]
                if e then
                    local ok=o.wire.emit(packet(t,e.k,e.b,id,n))
                    if ok~=false then t.replays[id]=n+1 end
                    t.nextSend=t.clock+1.25
                else t.replays[id]=nil;queue(o,t,HEART,{t.rev,t.busy and 1 or 0},id) end
            end
        elseif p then
            local ok=o.wire.emit(p)
            if ok~=false then table.remove(t.out,1) end
            t.nextSend=t.clock+1.25
        end
    end
    if t.leaving then
        if #t.out==0 or #o.group==0 or t.clock-t.leaveAt>30 then reset(o,t.hide) end
        return
    end
    for id,a in pairs(t.discovered) do if t.clock-a.at>40 then t.discovered[id]=nil;view(o,t) end end
    if t.closed then return end
    if host(o,t) then
        if not busy then
            for i,id in ipairs(t.slots) do if id~=0 and id~=t.host then
                local _,online=member(o,id)
                if not online then
                    t.missing=t.missing or {};t.missing[id]=t.missing[id] or t.clock
                    if t.clock-t.missing[id]>5 then commit(o,t,SEAT,{i,0,0,0});t.watchers[id]=nil;t.replays[id]=nil end
                elseif t.missing then t.missing[id]=nil end
            end end
            for id in pairs(t.watchers) do if not select(2,member(o,id)) or (t.seen[id] and t.clock-t.seen[id]>120 and not findSlot(t,id)) then t.watchers[id]=nil;t.replays[id]=nil end end
            if t.s and not t.s.done and t.G.ai and t.G.aiMove and occupied(t) and not t.remoteBusy and #t.out<2 and t.clock>=(t.aiAt or 0) then
                local i=t.s.turn
                if i and t.seats[i]==0 then
                    local ok,a,b,c=pcall(t.G.aiMove,t.s,i,o.sv.level or 2)
                    if ok and integer(a) and integer(b or 0) and integer(c or 0) then
                        if not commit(o,t,ACT,{i,a,b or 0,c or 0}) then t.aiAt=t.clock+1.5 end
                    else t.aiAt=t.clock+2;t.notice="engine";view(o,t) end
                end
            elseif t.s and t.s.done and P.canStart(o) and #t.out<2 and t.clock>=(t.aiAt or 0) then P.start(o) end
        end
        if remote(t) and not busy and t.clock-t.lastHeart>=15 and #t.out<3 then t.lastHeart=t.clock;queue(o,t,HEART,{t.rev,0}) end
    else
        local _,online=member(o,t.host)
        if not online then
            t.gone=t.gone or t.clock
            if t.clock-t.gone>8 then t.closed=true;t.notice="closed";view(o,t);return end
        else t.gone=nil end
        if not busy and t.clock>=(t.nextGuestHeart or 0) and #t.out<2 then t.nextGuestHeart=t.clock+20;queue(o,t,HEART,{},t.host) end
        if t.pending and t.clock-t.pending.at>12 then
            local q=t.pending
            if q.rev==t.rev and q.tries<3 then queue(o,t,q.k,q.b,t.host,q.rev,q.nonce);q.tries=q.tries+1;q.at=t.clock
            else t.pending=nil;t.nextSync=0;sync(o,t);view(o,t) end
        end
        if t.syncing and t.clock>=(t.nextSync or 0) then sync(o,t) end
        if not t.syncing and t.clock-t.lastHeart>35 then t.nextSync=0;sync(o,t) end
        if t.clock-t.lastHeart>120 then t.closed=true;t.notice="closed";view(o,t);return end
    end
    -- Keep input availability consistent without redrawing every 100 ms.
    local can=not t.closed and not t.leaving and not t.syncing and not t.pending and not t.busy and not t.remoteBusy and t.s and not t.s.done and t.mySeat~=nil and occupied(t) and (t.G.anyTurn or t.s.turn==t.mySeat) or false
    if can~=t.canAct then view(o,t) end
end
