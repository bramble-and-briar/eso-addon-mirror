-- Late spectators for public-information board games. Replay the host's current
-- legal move path into a read-only board, then merge newer live packets.
local C=CZMiniGames
local R=C.Room
local function encode(old,new)
    local i,j,p=new.last,0,0
    if new.k==2 then
        i,j=new.from,new.last
        if math.abs(old.b[i] or 0)==1 and math.abs(new.b[j] or 0)>1 then p=math.abs(new.b[j]) end
    end
    return i+256*j+65536*p
end
local function decode(v)
    return v%256,math.floor(v/256)%256,math.floor(v/65536)%256
end
function R:offerObserver(name)
    if not self.host or self.ai or self.viewer or self.phase~="play" or self.game==5 or self.game==7 or not self.sv.spectators or not self.remoteView or C.same(name,self.peer) then return end
    local u=self:member(name)
    if not u or u.block or not u.online or not self.wire then return end
    local jobs=self.wire.watchJobs
    if next(jobs) or (self.wire.watchCooldown and self.now<self.wire.watchCooldown) then return end
    self.wire.watchCooldown=self.now+20
    local path={}
    for i,b in ipairs(self.stack) do
        local nextBoard=self.stack[i+1] or self.board
        path[#path+1]=encode(b,nextBoard)
    end
    -- seq watermarks prevent reapplying a move already in the snapshot.
    local live=self.wire:link(self.peer,self.id)
    local pack=self.game+(self.clock-1)*8+(self.series-1)*32
    local link=self.wire:link(name,self.id)
    -- A previous catchup stream cannot be safely reused in the same match.
    if link.tx~=0 then return end
    self.wire:send(name,self.id,"WATCHSTART",self.rev,{pack,C.tag(self.peer),self.seat,0})
    self.wire:send(name,self.id,"WATCHCHUNK",0,{live.tx,live.rx,#path,math.ceil(self.clockEnd and math.max(0,self.clockEnd-self.now) or 0)})
    jobs[name]={id=self.id,rev=self.rev,path=path,index=1,position=1}
end
function R:pumpObservers()
    if not self.wire then return end
    for name,j in pairs(self.wire.watchJobs) do
        local t=self.wire:link(name,j.id)
        if self.id~=j.id or self.rev~=j.rev or self.phase~="play" or #t.q>10 then self.wire.watchJobs[name]=nil
        elseif #t.q<2 then
            if j.position>#j.path then
                self.wire:send(name,j.id,"WATCHCHUNK",65535,{#j.path,j.rev})
                self.wire.watchJobs[name]=nil
            else
                local data={}
                for i=j.position,math.min(#j.path,j.position+3) do data[#data+1]=j.path[i] end
                self.wire:send(name,j.id,"WATCHCHUNK",j.index,data)
                j.index=j.index+1;j.position=j.position+#data
            end
        end
    end
end
function R:receiveObserver(from,id,k,n,t)
    if not self.viewer then return end
    if k=="WATCHSTART" and self.phase=="watch" and #t==4 then
        local g,clock,series=t[1]%8,math.floor(t[1]/8)%4+1,math.floor(t[1]/32)+1
        local opponent
        for _,u in ipairs(self.group) do if C.tag(u.name)==t[2] and not u.block then opponent=u.name end end
        if not opponent or not C.names[g] or g==5 or g==7 or not C.times[clock] or not C.best[series] or (t[3]~=1 and t[3]~=2) then return end
        self.id,self.rev,self.game,self.clock,self.series=id,n,g,clock,series
        self.watchNames=t[3]==1 and {from,opponent} or {opponent,from}
        self.watchLoad={host=from,seat=t[3],idx=1,path={},board=C.Board.new(g),stack={}}
        self.phase,self.heard="catchup",self.now;self:notify()
        return
    end
    local w=self.watchLoad
    if self.phase~="catchup" or not w or from~=w.host or id~=self.id or k~="WATCHCHUNK" then return end
    self.heard=self.now
    if n==0 and #t==4 and not w.meta then
        w.meta=t
    elseif n==65535 and #t==2 and w.meta and t[1]==#w.path and w.meta[3]==#w.path and t[2]==self.rev then
        self.board,self.stack=w.board,w.stack
        self.watchSeq=w.seat==1 and {w.meta[1],w.meta[2]} or {w.meta[2],w.meta[1]}
        self.phase,self.began="play",self.now
        if C.times[self.clock]>0 then self.clockEnd=self.now+w.meta[4] end
        local buffered=self.watchBuffer or {};self.watchLoad,self.watchBuffer=nil,nil
        self:notify()
        for _,e in ipairs(buffered) do if self.phase=="play" then self:spectate(e.from,e.p,e.k) end end
    elseif n==w.idx and w.meta and #w.path+#t<=w.meta[3] and #t>0 then
        for _,v in ipairs(t) do
            local i,j,p=decode(v)
            local b=C.Board.play(w.board,i,j,p)
            if not b then self:reset();self:notify("invalidMove");return end
            w.stack[#w.stack+1]=w.board;w.board=b;w.path[#w.path+1]=v
        end
        w.idx=w.idx+1;self.dirty=true
    end
end
