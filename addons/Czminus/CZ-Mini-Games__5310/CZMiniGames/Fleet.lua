-- Sea battle. Three auto-placed ships (3, 2, 2) on each 6 x 6 sea.
-- Each side keeps its fleet hidden until the last shot. All hit reports are
-- verified against the committed placement before a fleet victory is declared.
local C=CZMiniGames
local R=C.Room
local function decode(secret)
    if not secret or #secret~=4 then return end
    local ships={}
    for j,len in ipairs({3,2,2}) do
        local code=secret[j]%72
        local start=1+code%36
        local step=code<36 and 1 or 6
        for k=0,len-1 do
            local i=start+step*k
            if i>36 or (step==1 and (start-1)%6+k>=6) or ships[i] then return end
            ships[i]=j
        end
    end
    return ships
end
local function randomFleet()
    for i=1,250 do
        local t={C.random24(),C.random24(),C.random24(),C.random24()}
        local fleet=decode(t)
        if fleet then return fleet,t end
    end
    local t={0,6,13,C.random24()}
    return decode(t),t
end
local function digest(o,n,key)
    return C.commit(o.id,o.rev,0,n,key)
end
function R:launchFleet()
    local f={fleet={},seals={},shots={{},{}},hits={0,0},log={},waiting=self.began}
    self.fleet=f
    if not self.viewer then
        f.fleet[self.seat],f.secret=randomFleet()
        f.seals[self.seat]=digest(self,self.seat,f.secret)
        self:send("FLEET",self.rev,f.seals[self.seat])
        if self.ai then
            f.fleet[3-self.seat]=randomFleet()
            f.waiting=nil
            self:nextTurn(self.began)
        end
    end
end
local function checkReports(f,seat)
    for i,status in pairs(f.shots[3-seat]) do
        if status~=(f.fleet[seat][i] and 2 or 1) then return false end
    end
    return true
end
function R:recordShot(n,i,status)
    local f,s=self.fleet,self.board
    if not i or n~=s.turn or i<1 or i>36 or f.shots[n][i] or (status~=1 and status~=2) then
        return self:abort("invalidMove",true)
    end
    f.shots[n][i]=status
    f.log=f.log or {}; f.log[#f.log+1]={seat=n,cell=i,status=status}
    s.b[i]=(f.shots[1][i] or 0)*3+(f.shots[2][i] or 0)
    if status==2 then f.hits[n]=f.hits[n]+1 end
    s.ply,s.turn,s.last=s.ply+1,3-n,i
    f.pending,f.waiting=nil,nil
    self:notify()
    if f.hits[n]==7 then
        f.winner,f.waiting=n,self.now
        self.clockEnd,self.cpuAt=nil,nil
        if self.ai then self:finish(n,"fleet")
        else self:send("CHART",self.rev,f.secret) end
    else self:nextTurn(self.now) end
end
function R:shoot(i)
    local f,s=self.fleet,self.board
    if self.phase~="play" or self.viewer or self.paused or self.ask or not f or f.waiting or
        self.now<self.began or s.turn~=self.seat or i<1 or i>36 or f.shots[self.seat][i]
        or (self.clockEnd and self.now>=self.clockEnd) then return end
    if self.ai then
        self:recordShot(self.seat,i,f.fleet[3-self.seat][i] and 2 or 1)
    else
        f.waiting,f.pending=self.now,i
        self.clockEnd=nil
        self:send("SHOT",s.ply,{i,self.rev})
        self:notify()
    end
end
function R:cpuShot()
    local s=self.fleet.shots[3-self.seat]
    local candidates,value={},-1
    for i=1,36 do
        if not s[i] then
            local v=0
            if self.sv.level>=2 then
                for _,step in ipairs({-1,1,-6,6}) do
                    if s[i+step]==2 and (math.abs(step)==6 or math.floor((i-1)/6)==math.floor((i+step-1)/6)) then v=v+3 end
                end
            end
            if self.sv.level==3 and (i+math.floor((i-1)/6))%2==0 then v=v+1 end
            if v>value then candidates={} value=v end
            if v==value then candidates[#candidates+1]=i end
        end
    end
    local i=candidates[math.random(#candidates)]
    self:recordShot(3-self.seat,i,self.fleet.fleet[self.seat][i] and 2 or 1)
end
function R:fleetPacket(seat,k,n,t)
    local f,s=self.fleet,self.board
    if not f then return end
    if k=="FLEET" and n==self.rev and #t==4 and not f.seals[seat] then
        f.seals[seat]=t
        if f.seals[1] and f.seals[2] then
            f.waiting=nil
            self:nextTurn(math.max(self.now,self.began))
        end
    elseif k=="SHOT" and t[2]==self.rev then
        local i=t[1]
        if n~=s.ply or f.waiting or seat~=s.turn or not i or i<1 or i>36 or f.shots[seat][i] then
            return self:abort("invalidMove",true)
        end
        if self.viewer then f.pending=i; f.waiting=self.now; return end
        local status=f.fleet[self.seat][i] and 2 or 1
        self:send("REPORT",n,{i,status,self.rev})
        self:recordShot(seat,i,status)
    elseif k=="REPORT" and t[3]==self.rev then
        if n~=s.ply or s.turn==seat or not t[1] or t[1]~=f.pending then return self:abort("invalidMove",true) end
        self:recordShot(3-seat,t[1],t[2])
    elseif k=="CHART" and n==self.rev and f.winner then
        if not C.verify(self.id,self.rev,0,seat,t,f.seals[seat]) then return self:abort("invalidMove",true) end
        f.fleet[seat]=decode(t)
        if not f.fleet[seat] or not checkReports(f,seat) then return self:abort("invalidMove",true) end
        if f.fleet[1] and f.fleet[2] then self:finish(f.winner,"fleet") end
    end
end
