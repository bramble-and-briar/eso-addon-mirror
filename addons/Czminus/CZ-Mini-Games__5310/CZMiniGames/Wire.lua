-- One bidirectional, ordered session per player. LibGroupBroadcast is public
-- to group members, not a private channel. No chat, mail or map pings are sent.
local C=CZMiniGames
local W={}
C.Wire=W
-- Public-release candidate. ID 400 must be registered on the ESOUI wiki before distribution.
C.protocolID=400
C.protocolName="CZMiniGamesTableV1"
C.wireVersion=4
local codes={"INVITE","ACCEPT","NO","CONFIG","PASS","READY","START","OK","GO",
    "MOVE","ASK","ANSWER","COMMIT","OPEN","END","BYE","RESET","AGAIN","CANCEL","ABORT","PING","SCORE",
    "FLEET","SHOT","REPORT","CHART","HELLO","RESUME","WATCHREQ","WATCHSTART","WATCHCHUNK"}
local op={}
for i,v in ipairs(codes) do op[v]=i end
local function tag(name)
    local n=713
    name=string.lower(name)
    for i=1,#name do n=(n*131+name:byte(i))%16777216 end
    return n
end
C.tag=tag
function W.new(owner,emit)
    return setmetatable({owner=owner,emit=emit,links={},hold={},seen={},watchJobs={}}, {__index=W})
end
function W:link(peer,id)
    local k=peer.."#"..id
    if not self.links[k] then self.links[k]={peer=peer,id=id,q={},tx=0,rx=0,last=self.owner.now} end
    return self.links[k]
end
function W:send(peer,id,action,arg,data)
    local t=self:link(peer,id)
    if #t.q>16 or t.tx>=65534 then self.owner:failed(peer,id) return end
    t.tx=t.tx+1
    local pkt={v=C.wireVersion,to=tag(peer),sid=id,op=op[action],seq=t.tx,ack=t.rx,arg=arg or 0,body=data or {}}
    t.q[#t.q+1]=pkt
    t.last=self.owner.now
    self:flush(t)
end
function W:flush(t)
    local now=self.owner.now
    if self.owner.inCombat or self.owner.paused then return end
    local peer=self.owner:member(t.peer)
    if not peer or not peer.online or peer.block then return end
    if t.q[1] and (not t.retry or now>=t.retry) then
        if (t.tries or 0)>=6 then
            t.q,t.tries,t.retry={},nil,nil
            self.owner:failed(t.peer,t.id)
            return
        end
        local p=t.q[1]
        p.ack=t.rx
        t.tries=(t.tries or 0)+1
        t.retry=now+3.6
        t.ackAt=nil
        self.emit(p)
    elseif t.ackAt and now>=t.ackAt then
        t.ackAt=nil
        self.emit({v=C.wireVersion,to=tag(t.peer),sid=t.id,op=0,seq=0,ack=t.rx,arg=0,body={}})
    end
end
function W:presence(name)
    local row=self.seen[name]
    if row and self.owner.now-row.at<100 then return row.v end
end
function W:announce(action)
    local o=self.owner
    if o.inCombat or o.paused or #o.group==0 then return end
    self.emit({v=C.wireVersion,to=0,sid=0,op=op[action],seq=0,ack=0,arg=0,body={}})
end
function W:tick()
    local o=self.owner
    if o.phase=="home" and o.open and not o.mini and o.now>=(self.helloAt or 0) then self.helloAt=o.now+45; self:announce("HELLO") end
    if o.phase=="watch" and o.now>=(self.watchAt or 0) then self.watchAt=o.now+25; self:announce("WATCHREQ") end
    for k,t in pairs(self.links) do
        if (o.id~=t.id or o.peer~=t.peer) and o.now-t.last>55 then self.links[k]=nil
        else self:flush(t) end
    end
    if o.pumpObservers then o:pumpObservers() end
end
function W:receive(from,p)
    local o=self.owner
    if not from or from=="" or C.same(from,o.me) or not p or type(p.v)~="number" or not p.sid
        or type(p.body)~="table" or #p.body>4 or not p.seq or not p.ack or not p.arg then return end
    local last=self.seen[from]
    self.seen[from]={v=p.v,at=o.now}
    if not last or last.v~=p.v then o.dirty=true end
    if p.v~=C.wireVersion then
        if o.phase=="out" and C.same(from,o.peer) then o:reset();o:notify("version") end
        return
    end
    local kind=codes[p.op]
    if p.op~=0 and not kind then return end
    if p.sid==0 then
        if p.to==0 and kind=="HELLO" and o.phase=="home" and not last then
            self.helloAt=o.now+6+math.random()*3
        elseif p.to==0 and kind=="WATCHREQ" and o.offerObserver then o:offerObserver(from) end
        return
    end
    if p.to~=tag(o.me) then
        if kind and o.spectate then o:spectate(from,p,kind) end
        return
    end
    local k=from.."#"..p.sid
    local t=self.links[k]
    if not t then
        if kind=="WATCHSTART" and p.seq==1 and o.phase=="watch" and o.viewer then
            -- A direct, ordered spectator catch-up stream.
        elseif kind=="INVITE" and p.seq==1 and o.now>=(self.hold[from] or -1) and o:canInvite(from) then self.hold[from]=o.now+6
        else return end
        t=self:link(from,p.sid)
    end
    t.last=o.now
    if t.q[1] and p.ack==t.q[1].seq then
        table.remove(t.q,1)
        t.tries,t.retry=nil,nil
    end
    if from==o.peer and p.sid==o.id then o.heard=o.now end
    if kind then
        t.ackAt=o.now+0.25
        if p.seq==t.rx+1 then
            t.rx=p.seq
            if (kind=="WATCHSTART" or kind=="WATCHCHUNK") and o.receiveObserver then o:receiveObserver(from,p.sid,kind,p.arg,p.body)
            elseif kind=="INVITE" and t.rx==1 or (o.id==p.sid and o.peer==from and not o.ai) then
                o:receive(from,p.sid,kind,p.arg,p.body)
            end
        end
    end
    self:flush(t)
end
function W.attach(o)
    local l=LibGroupBroadcast
    if not l then o.wireError="missing";return end
    if not C.Compat.supports("LibGroupBroadcast",95) or not l.RegisterHandler
        or not l.CreateArrayField or not l.CreateNumericField then o.wireError="outdated";return end
    local function setup()
        local h=l:RegisterHandler(C.name)
        if not h then return end
        h:SetDisplayName("CZ Mini Games")
        local p=h:DeclareProtocol(C.protocolID,C.protocolName)
        for _,item in ipairs({{"v",4},{"to",24},{"sid",24},{"op",5},{"seq",16},{"ack",16},{"arg",16}}) do
            p:AddField(l.CreateNumericField(item[1],{numBits=item[2]}))
        end
        p:AddField(l.CreateArrayField(l.CreateNumericField("body",{numBits=24}),{minLength=0,maxLength=4}))
        p:OnData(function(unit,data)
            local name=GetUnitDisplayName(unit)
            local member=name and o:member(name)
            if name and name~="" and member and member.online and not member.block and not IsUnitIgnored(unit) then
                if data.op==31 then
                    if data.v~=C.wireVersion then return end
                    if data.arg>=2000 then
                        if C.CollectionTrade then C.CollectionTrade.receive(o,name,data) end
                    elseif data.arg>=100 then
                        if C.PartyTable then C.PartyTable.receive(o,name,data) end
                    elseif C.DDZTables then C.DDZTables.receive(o,name,data) end
                else o.wire:receive(name,data) end
            end
        end)
        if p:Finalize({isRelevantInCombat=false,replaceQueuedMessages=false}) then
            o.wire=W.new(o,function(packet)
                if o.inCombat or o.paused or #o.group==0 then return false end
                -- LibGroupBroadcast owns the official channel, serialization
                -- and bandwidth scheduling. Never bypass or claim another key.
                return p:Send(packet)
            end)
        end
    end
    -- DeclareProtocol can throw (e.g. an ID conflict). Isolate the optional
    -- integration so the independent solo games remain usable.
    local ok,err=pcall(setup)
    if not ok then o.wireError=tostring(err)
    elseif not o.wire then o.wireError="unavailable" end
end
