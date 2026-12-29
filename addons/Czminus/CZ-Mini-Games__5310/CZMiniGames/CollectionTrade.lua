-- Local cosmetic trading over the existing official LibGroupBroadcast channel.
-- NO gameplay inventory, gold, money, gifts by mail or external communication.
-- This is a best-effort two-phase commit between peer-local SavedVariables,
-- not a server ledger. A prepared peer must retain its reservation until the
-- coordinator's decision is received; a crash or edited save is not atomic.
local C=CZMiniGames
local T={MAX_ITEMS=12,MAX_COPIES=255}
C.CollectionTrade=T
local INVITE,ACCEPT,OFFER,OFFER_ACK,CONFIRM,PREPARE,PREPARED,COMMIT,ACK,ABORT,CANCEL,FINAL,ABORT_ACK,STATUS=2000,2001,2002,2003,2004,2005,2006,2007,2008,2009,2010,2011,2012,2013
T.codes={invite=INVITE,accept=ACCEPT,offer=OFFER,offerAck=OFFER_ACK,confirm=CONFIRM,prepare=PREPARE,prepared=PREPARED,commit=COMMIT,ack=ACK,abort=ABORT,cancel=CANCEL,final=FINAL,abortAck=ABORT_ACK,status=STATUS}
local floor=math.floor
local function int(v,a,b) return type(v)=="number" and v==floor(v) and v>=a and v<=b end
local function norm(v) return type(v)=="string" and string.lower(v) or "" end
local function same(a,b) return norm(a)~="" and norm(a)==norm(b) end
local function copy(t) local r={} for k,v in pairs(t or {}) do r[k]=v end return r end
local function key(peer,sid) return norm(peer)..":"..tostring(sid) end
local function terminal(s) return s and (s.stage=="done" or s.stage=="cancelled") end
local function realm() return GetWorldName and tostring(GetWorldName() or "default") or "default" end
local function scope(o) return norm(o.me)..":"..norm(realm()) end
local function storage(o)
    if not o.sv then o.sv={} end
    local d=o.sv.collectionTrade
    if type(d)~="table" then d={};o.sv.collectionTrade=d end
    if type(d.scopes)~="table" then d.scopes={} end
    local k=scope(o)
    if type(d.scopes[k])~="table" then d.scopes[k]={} end
    d=d.scopes[k]
    if type(d.receipts)~="table" then d.receipts={} end
    if type(d.order)~="table" then d.order={} end
    if type(d.active)~="table" then d.active=nil end
    return d
end
local function run(o)
    if not o._ctRuntime or o._ctRuntime.scope~=scope(o) then o._ctRuntime={time=0,nextSend=0,out={},sid=nil,lastKind={},chunk=1,scope=scope(o)} end
    return o._ctRuntime
end
local function runtime(o,s)
    local r=run(o)
    if r.sid~=(s and key(s.peer,s.sid) or nil) then
        r.sid=s and key(s.peer,s.sid) or nil
        r.lastKind={};r.chunk=1;r.sentRev=nil;r.rx=nil;r.startedAt=r.time
    end
    return r
end
local function dirty(o) o.dirty=true end
local function member(o,name)
    local m
    if o.member then m=o:member(name)
    else for _,v in ipairs(o.group or {}) do if same(v.name,name) then m=v;break end end end
    if m and m.online and not m.block and same(m.name,name) and not same(name,o.me) then return m end
end
local function home(o)
    return o.phase=="home" and not o.inCombat and not o.paused and not run(o).combat
        and (not IsUnitInCombat or not IsUnitInCombat("player"))
end
local function online(o,peer)
    return o.wire and #((o.group) or {})>0 and member(o,peer)~=nil
end
local function transport(o,peer) return home(o) and online(o,peer) end
local function item(id)
    return int(id,1,255) and C.Collection and C.Collection.item and C.Collection.item(id)
end
local function sorted(m)
    local ids={} for id,n in pairs(m or {}) do if n and n>0 then ids[#ids+1]=id end end
    table.sort(ids);return ids
end
local function validOffer(m)
    if type(m)~="table" then return false end
    local n=0
    for id,q in pairs(m) do
        if not item(id) or not int(q,1,T.MAX_COPIES) then return false end
        n=n+1;if n>T.MAX_ITEMS then return false end
    end
    return true
end
local function fingerprint(m)
    local h=173
    for _,id in ipairs(sorted(m)) do h=(h*257+id)%16777213;h=(h*257+m[id])%16777213 end
    return h
end
local function equalOffer(a,b)
    if not validOffer(a) or not validOffer(b) then return false end
    for id,n in pairs(a) do if b[id]~=n then return false end end
    for id,n in pairs(b) do if a[id]~=n then return false end end
    return true
end
local function owned(o,s)
    if not validOffer(s.mine) or not validOffer(s.theirs) then return false end
    for id,n in pairs(s.mine) do if C.Collection.count(o,id)<n+1 then return false end end
    for id,n in pairs(s.theirs) do
        if C.Collection.count(o,id)-(s.mine[id] or 0)+n>1000000 then return false end
    end
    return true
end
local function tuple(s)
    return {s.myRev,s.theirRev,fingerprint(s.mine),fingerprint(s.theirs)}
end
local function exact(s,p)
    return p.seq==s.theirRev and p.ack==s.myRev and #p.body==2
        and p.body[1]==fingerprint(s.theirs) and p.body[2]==fingerprint(s.mine)
end
local function exactLocal(s,q)
    return type(q)=="table" and #q==4 and q[1]==s.myRev and q[2]==s.theirRev
        and q[3]==fingerprint(s.mine) and q[4]==fingerprint(s.theirs)
end
local function packet(o,s,k,seq,ack,body)
    return {v=C.wireVersion,to=C.tag(s.peer),sid=s.sid,op=31,arg=k,seq=seq or 0,ack=ack or 0,body=body or {}}
end
local function queue(o,s,k,seq,ack,body)
    local r=run(o)
    local p=packet(o,s,k,seq,ack,body)
    -- Coalesce identical replies; one packet per normal shared-channel interval.
    for _,e in ipairs(r.out) do
        if same(e.peer,s.peer) and e.p.sid==p.sid and e.p.arg==p.arg and e.p.seq==p.seq and e.p.ack==p.ack then
            e.p=p;return true
        end
    end
    if #r.out>=24 then return false end
    r.out[#r.out+1]={peer=s.peer,p=p};return true
end
local function queueTuple(o,s,k)
    return queue(o,s,k,s.myRev,s.theirRev,{fingerprint(s.mine),fingerprint(s.theirs)})
end
local function due(r,k,delay)
    if r.time<(r.lastKind[k] or -100)+delay then return false end
    r.lastKind[k]=r.time;return true
end
local function prune(d)
    -- Never discard unresolved coordinator decisions. Prune acknowledged or
    -- non-committing tombstones only; unresolved decisions survive logout.
    if #d.order<=512 then return end
    local i=1
    while #d.order>512 and i<=#d.order do
        local k=d.order[i];local x=d.receipts[k]
        if not x or x.settled or x.safe then d.receipts[k]=nil;table.remove(d.order,i)
        else i=i+1 end
    end
end
local function receipt(o,s)
    local d=storage(o);local k=key(s.peer,s.sid)
    local old=d.receipts[k]
    if not old then d.order[#d.order+1]=k end
    local r={peer=s.peer,sid=s.sid,owner=s.owner,role=s.role,stage=s.stage,decision=s.decision,reason=s.reason,
        myRev=s.myRev,theirRev=s.theirRev,myHash=fingerprint(s.mine),theirHash=fingerprint(s.theirs),
        settled=s.settled==true,safe=s.safe==true}
    if old and old.settled then r.settled=true end
    d.receipts[k]=r;prune(d);return r
end
local function finish(o,s,reason,decision,safe)
    s.decision=decision;s.stage=decision=="commit" and "done" or "cancelled"
    s.reason=reason;s.safe=safe==true;s.myConfirmed=nil;s.theirConfirmed=nil
    receipt(o,s);dirty(o)
end
local function new(o,peer,sid,role,stage)
    return {owner=o.me,realm=realm(),peer=peer,sid=sid,role=role,stage=stage,mine={},theirs={},myRev=1,theirRev=0,myAck=0,accepted=role=="host"}
end
local function validState(s,o)
    return type(s)=="table" and same(s.owner,o.me) and norm(s.realm)==norm(realm()) and norm(s.peer)~="" and not same(s.peer,o.me)
        and int(s.sid,1,16777215) and (s.role=="host" or s.role=="guest")
        and int(s.myRev,1,65534) and int(s.theirRev,0,65534)
        and validOffer(s.mine) and validOffer(s.theirs)
end
function T.init(o)
    local d=storage(o);local s=d.active
    if s and not validState(s,o) then
        -- Don't apply an unrecognized or malformed saved transaction.
        d.active=nil;d.recoveryWarning=true
    end
    runtime(o,d.active);return d
end
local function active(o)
    local d=T.init(o);return d.active
end
function T.blocksGame(o) local s=active(o);return s~=nil and not terminal(s) or false end
function T.available(o,id)
    if not item(id) then return 0 end
    local s=active(o);local offered=s and not terminal(s) and (s.mine[id] or 0) or 0
    return math.max(0,math.min(T.MAX_COPIES-offered,C.Collection.count(o,id)-1-offered))
end
local function canConfirm(o,s,r)
    return s and s.stage=="negotiating" and transport(o,s.peer) and s.accepted
        and s.theirRev>0 and s.myAck==s.myRev and (not r.rx or r.rx.rev<=s.theirRev)
        and not exactLocal(s,s.myConfirmed) and owned(o,s)
end
function T.state(o)
    local s=active(o)
    if not s then return {stage="idle",mine={},theirs={},canEdit=false,canConfirm=false,canCancel=false,locked=false,reason=storage(o).recoveryWarning and "inventory" or nil} end
    local locked=s.stage=="prepared" or s.stage=="preparing" or s.stage=="committing"
    local conn=transport(o,s.peer)
    local stage=s.stage
    if locked and not conn then stage="waiting" elseif stage=="prepared" then stage="preparing" end
    local reason=s.reason
    if not terminal(s) and not conn then reason=not home(o) and "combat" or "offline" end
    return {stage=stage,peer=s.peer,mine=copy(s.mine),theirs=copy(s.theirs),
        myConfirmed=exactLocal(s,s.myConfirmed),theirConfirmed=exactLocal(s,s.theirConfirmed),
        canEdit=s.stage=="negotiating" and conn and s.accepted,
        canConfirm=canConfirm(o,s,run(o)),canCancel=not terminal(s) and s.stage~="committing" and s.stage~="prepared",
        locked=locked,reason=reason,role=s.role,applied=s.applied==true}
end
function T.dismiss(o)
    local d=storage(o)
    if d.active and terminal(d.active) then d.active=nil;runtime(o,nil);dirty(o);return true end
    return false
end
local function tooManyUnsettled(d)
    local n=0;for _,r in pairs(d.receipts) do if not r.settled and not r.safe then n=n+1 end end
    return n>=128
end
function T.invite(o,name)
    local d=T.init(o)
    if d.active and not terminal(d.active) or not transport(o,name) or tooManyUnsettled(d) then return false end
    local sid
    for _=1,12 do
        local v=1+C.random24()%16777215
        if not d.receipts[key(name,v)] and (not d.active or v~=d.active.sid or not same(name,d.active.peer)) then sid=v;break end
    end
    if not sid then return false end
    d.active=new(o,member(o,name).name,sid,"host","outgoing")
    runtime(o,d.active);queue(o,d.active,INVITE,0,0,{1});dirty(o);return true
end
function T.accept(o)
    local s=active(o)
    if not s or s.stage~="incoming" or not transport(o,s.peer) then return false end
    s.stage="negotiating";s.accepted=false
    queue(o,s,ACCEPT);dirty(o);return true
end
local function abort(o,s,reason)
    if s.decision=="commit" or s.applied then return false end
    local mayHavePrepared=s.stage=="preparing" or s.stage=="prepared"
    local host=s.role=="host"
    -- A guest which promised PREPARED cannot release its reservation alone.
    if not host and s.stage=="prepared" then
        queueTuple(o,s,CANCEL);s.reason="waiting";dirty(o);return false
    end
    finish(o,s,reason,"abort",not mayHavePrepared)
    queue(o,s,host and ABORT or CANCEL,0,0,{reason=="empty" and 1 or reason=="declined" and 2 or 0})
    return true
end
function T.decline(o)
    local s=active(o)
    return s and s.stage=="incoming" and abort(o,s,"declined") or false
end
function T.cancel(o)
    local s=active(o)
    if not s or terminal(s) or s.stage=="committing" then return false end
    return abort(o,s,"cancelled")
end
local function resetConfirmation(o,s)
    s.myConfirmed=nil;s.theirConfirmed=nil
    if s.stage=="preparing" then s.stage="negotiating" end
    s.reason=nil
    local r=runtime(o,s);r.lastKind[CONFIRM]=nil;r.lastKind[PREPARE]=nil
    dirty(o)
end
local function change(o,id,n,adding)
    local s=active(o);n=n or 1
    if not s or s.stage~="negotiating" or not s.accepted or not transport(o,s.peer)
        or not item(id) or not int(n,1,T.MAX_COPIES) or s.myRev>=65534 then return false end
    local q=s.mine[id] or 0
    if adding then
        if n>T.available(o,id) or q==0 and #sorted(s.mine)>=T.MAX_ITEMS then return false end
        s.mine[id]=q+n
    else
        if n>q then return false end
        s.mine[id]=q>n and q-n or nil
    end
    s.myRev=s.myRev+1;s.myAck=0;resetConfirmation(o,s)
    local r=runtime(o,s);r.sentRev=nil;r.chunk=1;r.lastKind[OFFER]=nil
    dirty(o);return true
end
function T.add(o,id,n) return change(o,id,n,true) end
function T.remove(o,id,n) return change(o,id,n,false) end
function T.confirm(o)
    local s=active(o);local r=runtime(o,s)
    if not canConfirm(o,s,r) then return false end
    s.myConfirmed=tuple(s);s.reason=nil;queueTuple(o,s,CONFIRM);dirty(o);return true
end
local function offerFrame(s,index)
    local ids=sorted(s.mine);local n=#ids;local total=math.max(1,math.ceil(n/3))
    local body={n*8+total}
    for j=(index-1)*3+1,math.min(index*3,n) do
        local id=ids[j];body[#body+1]=id+s.mine[id]*256
    end
    return body,total
end
local function receiveOffer(o,s,p)
    if s.stage~="negotiating" and s.stage~="preparing" then
        if p.seq==s.theirRev then queue(o,s,OFFER_ACK,s.theirRev,0,{fingerprint(s.theirs)}) end
        return
    end
    if not int(p.seq,1,65534) or not int(p.ack,1,4) or #p.body<1 then return end
    local meta=p.body[1];local n=floor(meta/8);local total=meta%8
    if not int(n,0,T.MAX_ITEMS) or total~=math.max(1,math.ceil(n/3)) or p.ack>total then return end
    if #p.body~=1+math.max(0,math.min(3,n-(p.ack-1)*3)) then return end
    for i=2,#p.body do
        local id=p.body[i]%256;local q=floor(p.body[i]/256)
        if not item(id) or not int(q,1,T.MAX_COPIES) then return end
    end
    if p.seq<s.theirRev then return end
    if p.seq==s.theirRev then
        local ids=sorted(s.theirs)
        if #ids~=n then return end
        for i=2,#p.body do local id=ids[(p.ack-1)*3+i-1]
            if not id or p.body[i]~=id+s.theirs[id]*256 then return end
        end
        queue(o,s,OFFER_ACK,p.seq,0,{fingerprint(s.theirs)});return
    end
    local r=runtime(o,s);local rx=r.rx
    if rx and p.seq<rx.rev then return end
    if not rx or p.seq>rx.rev then
        rx={rev=p.seq,n=n,total=total,parts={}};r.rx=rx
        -- Clear confirmations as soon as ANY newer valid fragment arrives,
        -- not after the entire offer has been displayed.
        resetConfirmation(o,s)
    elseif rx.n~=n or rx.total~=total then return end
    if rx.parts[p.ack] then
        local old=rx.parts[p.ack];if #old~=#p.body then return end
        for i=1,#old do if old[i]~=p.body[i] then return end end
    else rx.parts[p.ack]=copy(p.body) end
    for k=1,total do if not rx.parts[k] then return end end
    local m={};local last=0;local count=0
    for k=1,total do for j=2,#rx.parts[k] do
        local v=rx.parts[k][j];local id=v%256;local q=floor(v/256)
        if id<=last or m[id] then r.rx=nil;return end
        last=id;m[id]=q;count=count+1
    end end
    if count~=n or not validOffer(m) then r.rx=nil;return end
    s.theirs=m;s.theirRev=p.seq;s.accepted=true;r.rx=nil;resetConfirmation(o,s)
    queue(o,s,OFFER_ACK,s.theirRev,0,{fingerprint(m)});dirty(o)
end
local function txid(s)
    -- Same local save namespace / account, counterpart, initiator orientation
    -- and stable 24-bit transaction id; receipts survive retransmission.
    return "ct1:"..norm(s.realm)..":"..norm(s.owner)..":"..key(s.peer,s.sid)..":"..s.role
end
local function apply(o,s)
    if s.applied then return true end
    if s.decision~="commit" then return false end
    local id=txid(s)
    local inv=C.Collection and C.Collection.init and C.Collection.init(o)
    if not (inv and inv.tradeApplied and inv.tradeApplied[id]) and not owned(o,s) then
        s.reason="inventory";dirty(o);return false
    end
    -- Collection.transfer commits an inventory copy, with its own local
    -- idempotency ledger when a txid is supplied. No yield across local apply.
    local f=C.Collection and C.Collection.transfer
    if not f then s.reason="inventory";dirty(o);return false end
    local ok,result=pcall(f,o,s.mine,s.theirs,id)
    if not ok or result~=true then s.reason="inventory";dirty(o);return false end
    s.applied=true;s.reason=nil;dirty(o);return true
end
local function decide(o,s)
    if s.role~="host" or s.stage~="preparing" or not exactLocal(s,s.myConfirmed) or not exactLocal(s,s.theirConfirmed) then return end
    -- A host can still abort safely before a commit decision is recorded.
    if not owned(o,s) then return abort(o,s,"inventory") end
    if not next(s.mine) and not next(s.theirs) then return abort(o,s,"empty") end
    s.decision="commit";s.stage="committing"
    if apply(o,s) then queueTuple(o,s,COMMIT) end
    dirty(o)
end
local function receiptTuple(o,r,k)
    return queue(o,r,k,r.myRev,r.theirRev,{r.myHash,r.theirHash})
end
local function receiptMatch(r,p)
    return p.seq==r.theirRev and p.ack==r.myRev and #p.body==2 and p.body[1]==r.theirHash and p.body[2]==r.myHash
end
local function receiptReceive(o,r,p)
    if p.arg==ABORT_ACK and r.role=="host" and r.decision=="abort" then r.settled=true;return end
    if r.decision=="abort" then
        if p.arg==ABORT and r.role=="guest" then queue(o,r,ABORT_ACK);r.settled=true
        elseif r.role=="host" and p.arg~=ACK and p.arg~=FINAL then queue(o,r,ABORT,0,0,{r.reason=="empty" and 1 or r.reason=="declined" and 2 or 0})
        elseif r.role=="guest" and p.arg~=COMMIT then queue(o,r,CANCEL) end
    elseif r.decision=="commit" and receiptMatch(r,p) then
        if r.role=="host" and (p.arg==ACK or p.arg==PREPARED or p.arg==STATUS) then
            -- Host marks done only after ACK; FINAL may be repeated forever.
            receiptTuple(o,r,FINAL)
        elseif r.role=="guest" and p.arg==COMMIT then receiptTuple(o,r,ACK) end
    end
end
local function acceptIncoming(o,from,p)
    local d=storage(o);local s=d.active
    if p.arg~=INVITE or #p.body~=1 or p.body[1]~=1 or p.seq~=0 or p.ack~=0 or (s and not terminal(s))
        or tooManyUnsettled(d) or o.modal or o.pendingGroup or o.sv.invites==3
        or (o.sv.invites==2 and (not IsFriend or not IsFriend(from))) then return end
    d.active=new(o,from,p.sid,"guest","incoming");runtime(o,d.active)
    -- A user-facing invitation, never a forced acceptance or camera change.
    o.view="collectionTrade";o.open=true;o.mini=false;dirty(o)
end
function T.receive(o,from,p)
    if not home(o) or not o.wire or not member(o,from) or not p or p.v~=C.wireVersion or p.op~=31
        or p.to~=C.tag(o.me) or not int(p.sid,1,16777215) or not int(p.arg,INVITE,STATUS)
        or not int(p.seq,0,65535) or not int(p.ack,0,65535) or type(p.body)~="table" or #p.body>4 then return end
    for i=1,#p.body do if not int(p.body[i],0,16777215) then return end end
    local d=T.init(o);local s=d.active
    if not s or s.sid~=p.sid or not same(s.peer,from) or terminal(s) then
        local r=d.receipts[key(from,p.sid)]
        if r and same(r.owner,o.me) then receiptReceive(o,r,p);return end
        acceptIncoming(o,from,p);return
    end
    local k=p.arg
    if k==INVITE then
        if s.role=="guest" and s.stage=="negotiating" then queue(o,s,ACCEPT) end
    elseif k==ACCEPT and s.role=="host" and s.stage=="outgoing" then
        s.stage="negotiating";s.accepted=true;dirty(o)
    elseif k==OFFER then receiveOffer(o,s,p)
    elseif k==OFFER_ACK and p.seq==s.myRev and p.ack==0 and #p.body==1 and p.body[1]==fingerprint(s.mine) then
        s.myAck=s.myRev;dirty(o)
    elseif k==CONFIRM and (s.stage=="negotiating" or s.stage=="preparing") and exact(s,p)
        and (not run(o).rx or run(o).rx.rev<=s.theirRev) then
        s.theirConfirmed=tuple(s);dirty(o)
    elseif k==PREPARE and s.role=="guest" and (s.stage=="negotiating" or s.stage=="prepared") and exact(s,p) then
        if exactLocal(s,s.myConfirmed) and owned(o,s) and (not run(o).rx or run(o).rx.rev<=s.theirRev) then
            -- PREPARE also transports the coordinator's exact confirmation.
            s.theirConfirmed=tuple(s);s.stage="prepared";s.reason=nil
            queueTuple(o,s,PREPARED);dirty(o)
        end
    elseif k==PREPARED and s.role=="host" and exact(s,p) then
        if s.stage=="preparing" then decide(o,s)
        elseif s.stage=="committing" and s.applied then queueTuple(o,s,COMMIT) end
    elseif k==COMMIT and s.role=="guest" and exact(s,p) and (s.stage=="prepared" or s.stage=="committing") then
        -- No credit on invitations, offers, unilateral confirmations, or a
        -- commit received before this peer explicitly agreed and prepared.
        s.decision="commit";s.stage="committing"
        if apply(o,s) then queueTuple(o,s,ACK) end
    elseif k==ACK and s.role=="host" and s.stage=="committing" and s.applied and exact(s,p) then
        s.settled=true;finish(o,s,nil,"commit");queueTuple(o,s,FINAL)
    elseif k==FINAL and s.role=="guest" and s.stage=="committing" and s.applied and exact(s,p) then
        s.settled=true;finish(o,s,nil,"commit")
    elseif k==ABORT and s.role=="guest" and s.decision~="commit" and not s.applied then
        s.settled=true;finish(o,s,p.body[1]==1 and "empty" or p.body[1]==2 and "declined" or "cancelled","abort",true)
        queue(o,s,ABORT_ACK)
    elseif k==CANCEL and s.role=="host" then
        if s.decision=="commit" then if s.applied then queueTuple(o,s,COMMIT) end
        else abort(o,s,p.body[1]==2 and "declined" or "cancelled") end
    elseif k==STATUS then
        if s.stage=="prepared" then queueTuple(o,s,PREPARED)
        elseif s.stage=="committing" and s.applied then queueTuple(o,s,s.role=="host" and COMMIT or ACK)
        elseif s.stage=="negotiating" then if s.role=="guest" and not s.accepted then queue(o,s,ACCEPT) end end
    end
end
local function generate(o,s,r)
    if not s or terminal(s) or not transport(o,s.peer) then return end
    if s.stage=="outgoing" then
        if due(r,INVITE,5) then queue(o,s,INVITE,0,0,{1}) end
    elseif s.stage=="negotiating" then
        if s.role=="guest" and not s.accepted and due(r,ACCEPT,4) then queue(o,s,ACCEPT) end
        if s.role=="host" and exactLocal(s,s.myConfirmed) and exactLocal(s,s.theirConfirmed)
            and s.theirRev>0 and s.myAck==s.myRev and (not r.rx or r.rx.rev<=s.theirRev) then
            if not owned(o,s) then abort(o,s,"inventory");return end
            if not next(s.mine) and not next(s.theirs) then abort(o,s,"empty");return end
            s.stage="preparing";s.reason=nil;dirty(o);queueTuple(o,s,PREPARE);return
        end
        if exactLocal(s,s.myConfirmed) and due(r,CONFIRM,5) then queueTuple(o,s,CONFIRM) end
        if s.myAck~=s.myRev and #r.out<2 then
            if r.sentRev~=s.myRev then r.sentRev=s.myRev;r.chunk=1 end
            local body,total=offerFrame(s,r.chunk)
            if queue(o,s,OFFER,s.myRev,r.chunk,body) then r.chunk=r.chunk%total+1 end
        elseif due(r,STATUS,12) then queueTuple(o,s,STATUS) end
    elseif s.stage=="preparing" then
        if due(r,PREPARE,5) then queueTuple(o,s,PREPARE) end
    elseif s.stage=="prepared" then
        if due(r,PREPARED,5) then queueTuple(o,s,PREPARED) end
    elseif s.stage=="committing" then
        if not s.applied then apply(o,s) end
        local k=s.role=="host" and COMMIT or ACK
        if s.applied and due(r,k,5) then queueTuple(o,s,k) end
    end
end
function T.tick(o,dt,combat)
    local r=run(o);r.time=r.time+math.max(0,tonumber(dt) or 0);r.combat=combat==true
    local s=active(o);runtime(o,s)
    local available=s and transport(o,s.peer) or false
    if r.wasAvailable~=available then r.wasAvailable=available;dirty(o) end
    if s and (s.stage=="outgoing" or s.stage=="incoming") and r.time-(r.startedAt or 0)>60 then
        abort(o,s,"network")
    end
    if not home(o) or not o.wire or #((o.group) or {})==0 then return end
    if r.time<r.nextSend then return end
    -- Pending packets are bounded and stale offer frames are discarded after a
    -- local edit. Terminal replies and committed decisions remain retryable.
    for i=#r.out,1,-1 do
        local e=r.out[i];local p=e.p
        if not online(o,e.peer) or (s and p.sid==s.sid and same(e.peer,s.peer) and
            ((p.arg==OFFER and p.seq~=s.myRev) or (p.arg==CONFIRM and not exactLocal(s,s.myConfirmed)) or
             (terminal(s) and p.arg>=OFFER and p.arg<=COMMIT))) then table.remove(r.out,i) end
    end
    if #r.out<3 then generate(o,s,r) end
    local e=r.out[1]
    if e then
        local sent=o.wire.emit(e.p)
        if sent~=false then table.remove(r.out,1) end
        r.nextSend=r.time+1.25
    end
end
