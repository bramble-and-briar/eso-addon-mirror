local C=CZMiniGames
local B=C.Board
local R={}
C.Room=R
local function same(a,b) return a and b and string.lower(a)==string.lower(b) end
C.same=same
function R.new(me,sv)
    return setmetatable({me=me,sv=sv,phase="home",now=0,group={},rev=0,
        utc=function() return GetTimeStamp() end,
        ready={false,false},open=false,dirty=true,notice=""},{__index=R})
end
function R:member(name)
    for _,v in ipairs(self.group) do if same(v.name,name) or (v.char and same(v.char,name)) then return v end end
end
function R:canInvite(from)
    if C.CollectionTrade and C.CollectionTrade.blocksGame and C.CollectionTrade.blocksGame(self) then return false end
    if self.phase~="home" or self.inCombat or self.pendingGroup or self.modal or self.sv.invites==3 then return false end
    local u=self:member(from)
    return u and u.online and not u.block and (self.sv.invites~=2 or IsFriend(from))
end
function R:notify(msg)
    self.notice=msg or ""
    self.dirty=true
end
function R:show(focus)
    self.open,self.mini,self.view,self.dirty=true,false,nil,true
    if focus and self.focus then self.focus() end
end
function R:send(k,arg,body)
    if not self.ai and not self.viewer and self.peer and self.id and self.wire then
        self.wire:send(self.peer,self.id,k,arg,body)
        self.sent=self.now
    end
end
function R:reset()
    self.absence,self.settlement,self.remoteScore,self.localScore=nil,nil,nil,nil
    self.recorded,self.recovery,self.askSeq,self.firstSeat=nil,nil,0,nil
    self.fleet=nil
    self.phase,self.peer,self.id,self.ai,self.viewer="home",nil,nil,nil,nil
    self.modal,self.board,self.stack,self.view,self.ask,self.selected=nil,nil,nil,nil,nil,nil
    self.rps,self.clockEnd,self.paused,self.starting,self.missing=nil,nil,false,nil,nil
    self.waitEnd,self.pendingGroup,self.result,self.reason,self.ready=nil,nil,nil,nil,{false,false}
    self.watchSeq,self.rematch,self.disconnected,self.autoMini=nil,nil,nil,nil
    self.watchBuffer,self.watchLoad,self.watchNames=nil,nil,nil
    self.seat,self.rev,self.host,self.lost=nil,0,nil,nil
    self.lastFirst,self.nextAskAt,self.scores,self.remoteView,self.cpuAt,self.roundHistory=nil,nil,nil,nil,nil,nil
    self:notify()
end
function R:invite(name)
    if C.CollectionTrade and C.CollectionTrade.blocksGame and C.CollectionTrade.blocksGame(self) then return false end
    if self.phase~="home" then return self:notify("busy") end
    self:show(true)
    if not self.wire then return self:notify("needLib") end
    if self.inCombat or not name or same(name,self.me) then return self:notify("invalid") end
    local u=self:member(name)
    if not u then
        self.modal={key="group",name=name}
        self:notify()
        return
    end
    if not u.online or u.block then return self:notify("invalid") end
    if self.wire:presence(u.name) and self.wire:presence(u.name)~=C.wireVersion then return self:notify("version") end
    self:reset()
    self.phase,self.peer,self.id,self.host="out",u.name,1+C.random24()%16777215,true
    self.waitEnd,self.heard=self.now+30,self.now
    self:send("INVITE")
end
function R:answerInvite(yes)
    if self.phase~="incoming" then return end
    if not yes then
        self:send("NO")
        self:reset()
        self.open=self.wasOpen or false
        return
    end
    self:show(true)
    self:send("ACCEPT")
    self:lobby(false)
end
function R:practice()
    if C.CollectionTrade and C.CollectionTrade.blocksGame and C.CollectionTrade.blocksGame(self) then return false end
    if self.phase~="home" then return end
    self:reset()
    self.ai,self.peer,self.id=true,"CPU",1
    self:lobby(true)
    self:show(true)
end
function R:clearReady()
    self.ready={false,self.ai or false}
    self.starting,self.modal,self.waitEnd=nil,nil,nil
    self:notify()
end
function R:lobby(host,again)
    self.absence,self.settlement,self.remoteScore,self.localScore=nil,nil,nil,nil
    self.recorded,self.askSeq=nil,0
    self.fleet=nil
    self.phase,self.host,self.rev="lobby",host,self.rev+1
    self.seat=host and 1 or 2
    self.board,self.stack,self.ask,self.rps,self.clockEnd,self.selected=nil,nil,nil,nil,nil,nil
    self.nextAskAt,self.scores,self.cpuAt,self.roundHistory=nil,nil,nil,nil
    self.result,self.reason,self.rematch,self.view,self.began=nil,nil,nil,nil,nil
    if not again then self.game,self.clock,self.series,self.first=1,1,2,1; self.lastFirst=nil end
    self:clearReady()
end
function R:config()
    return {self.game,self.clock,self.series,self.first}
end
local function valid(v)
    return #v==4 and C.names[v[1]] and C.times[v[2]] and C.best[v[3]] and C.firstChoices[v[4]]
end
function R:matches(v)
    for k,val in ipairs(self:config()) do if val~=v[k] then return false end end
    return #v==4
end
function R:change(field,value)
    if not self.host or self.phase~="lobby" or self.starting then return end
    if field~="game" and field~="series" and field~="first" and field~="clock" then return end
    if self[field]==value then return end
    local old=self[field]
    self[field]=value
    if not valid(self:config()) then self[field]=old return end
    self.rev=self.rev+1
    self:clearReady()
    self:send("CONFIG",self.rev,self:config())
end
function R:pass()
    if self.phase~="lobby" or not self.host or self.ai or self.starting then return end
    self.host,self.seat,self.rev=false,2,self.rev+1
    self:clearReady()
    self:send("PASS",self.rev,self:config())
end
function R:toggleReady()
    if self.phase~="lobby" or self.starting then return end
    local yes=not self.ready[self.seat]
    self.ready[self.seat]=yes
    self:send("READY",self.rev,{yes and 1 or 0,1,self.sv.spectators and 1 or 0})
    self:notify()
end
function R:canStart()
    return self.phase=="lobby" and self.ready[1] and self.ready[2] and not self.paused
end
function R:chooseFirst()
    local n=self.first==2 and 2 or self.first==3 and math.random(1,2) or self.first==4 and (self.lastFirst and 3-self.lastFirst or 1) or 1
    self.lastFirst=n
    return n
end
function R:start()
    if not self.host or self.starting or not self:canStart() then return end
    if self.ai then return self:begin(0,self:chooseFirst()) end
    self.starting,self.waitEnd=true,self.now+30
    self:send("START",self.rev,self:config())
    self:notify()
end
function R:stopStart()
    self:clearReady()
    self:notify("cancelled")
end
function R:launch()
    local at=(self.utc()+3)%65536
    local pack=self.game+8*(self.clock-1)+32*(self.series-1)
    local first=self:chooseFirst()
    self:send("GO",self.rev,{pack,at,self.sv.spectators and self.remoteView and 1 or 0,first})
    self:begin(3,first)
end
function R:delay(at)
    local d=(at-self.utc()+32768)%65536-32768
    return d>=0 and d<=5 and d or 0
end
function R:begin(delay,first)
    self.firstSeat=first or 1
    self.lastFirst=self.firstSeat
    if not self.viewer then self.seat=self.host and self.firstSeat or 3-self.firstSeat end
    self.remoteScore,self.localScore,self.settlement,self.reviewUntil=nil,nil,nil,nil
    self.phase,self.starting,self.waitEnd,self.modal,self.selected,self.rematch="play",nil,nil,nil,nil,nil
    self.view,self.result,self.reason,self.ask,self.againWanted=nil,nil,nil,nil,nil
    self.finishedAt=nil
    self.began=self.now+delay
    self.stack={}
    self.animation=nil
    self.board=B.new(self.game)
    if self.game==5 then
        self.target=math.floor(C.best[self.series]/2)+1
        self.scores={0,0}
        self.roundHistory={}
        self:newRound(1,self.began)
    elseif self.game==7 then self:launchFleet()
    else self:nextTurn(self.began) end
    self:notify()
end
function R:nextTurn(at)
    local sec=C.times[self.clock]
    self.clockEnd=sec>0 and at+sec or nil
    self.cpuAt=self.ai and self.board.turn==3-self.seat and at+0.55 or nil
    self.ask,self.selected=nil,nil
    if self.modal and self.modal.key=="promote" then self.modal=nil end
    self:notify()
end
-- Results are recorded only after both peers independently agree. Disputed
-- endings and transport loss never create a unilateral win or loss.
function R:recordResult()
    if self.recorded or self.viewer or self.result==nil then return end
    self.recorded=true
    if C.Collection then C.Collection.roomResult(self) end
    if self.sv.sound and PlaySound and SOUNDS then local snd=self.result==self.seat and (SOUNDS.DUEL_WON or SOUNDS.QUEST_COMPLETE) or self.result==0 and SOUNDS.DEFAULT_CLICK or (SOUNDS.DUEL_LOST or SOUNDS.GENERAL_ALERT_ERROR); if snd then PlaySound(snd) end end
    local sv=self.records or self.sv
    local key=self.result==0 and "d" or (self.result==self.seat and "w" or "l")
    local function record(k)
        local row=sv.stats[k] or {w=0,l=0,d=0}
        row[key]=(row[key] or 0)+1
        sv.stats[k]=row
    end
    record(self.ai and "practice" or "total")
    if not self.ai then record(self.peer) end
    table.insert(sv.history,1,{vs=self.peer,game=self.game,outcome=key,at=self.utc(),reason=self.reason,
        final=self.game~=5 and self.game~=7 and C.deepCopy(self.board) or nil,
        moves=self.game~=5 and self.game~=7 and C.deepCopy(self.stack) or nil,
        scores=self.scores and C.deepCopy(self.scores) or nil,seat=self.seat,
        rounds=self.game==5 and C.deepCopy(self.roundHistory or {}) or nil,
        fleetLog=self.game==7 and C.deepCopy(self.fleet.log or {}) or nil,
        fleetFinal=self.game==7 and self.reason=="fleet" and C.deepCopy(self.fleet.fleet) or nil})
    if #sv.history>60 then table.remove(sv.history) end
    for i=13,#sv.history do sv.history[i].final,sv.history[i].moves,sv.history[i].rounds,sv.history[i].fleetLog,sv.history[i].fleetFinal=nil,nil,nil,nil,nil end
end
function R:compareScores()
    if not self.localScore or not self.remoteScore or self.phase~="result" or self.settlement~="pending" then return end
    local sameResult=#self.remoteScore==4
    for i=1,4 do if self.localScore[i]~=self.remoteScore[i] then sameResult=false end end
    if sameResult then self.settlement="confirmed"; self:recordResult()
    else self.settlement,self.result,self.reason,self.disconnected="void",nil,"disputed",true end
    self.dirty=true
end
function R:finish(winner,reason)
    if self.phase~="play" then return end
    self.finishedAt=self.now
    self.phase,self.result,self.reason="result",winner,reason
    self.modal,self.ask,self.cpuAt,self.selected,self.clockEnd,self.paused=nil,nil,nil,nil,nil,false
    self.absence=nil
    self:notify()
    if self.viewer or winner==nil then return end
    if self.ai then self.settlement="confirmed";self:recordResult();return end
    local fingerprint=0
    if reason~="closed" and reason~="resign" and reason~="time" then
        if self.game==5 then fingerprint=self.scores[1]*256+self.scores[2]
        else
            local board=self.board
            fingerprint=board.turn
            for i=1,board.w*board.h do fingerprint=(fingerprint*31+7+(board.b[i] or 0))%16777216 end
        end
    end
    self.localScore={winner,self.game,self.rev,(C.tag(reason)+fingerprint)%16777216}
    self.settlement,self.reviewUntil="pending",self.now+45
    self:send("SCORE",self.rev,self.localScore)
    self:compareScores()
end
function R:abort(why,tell)
    if tell then self:send("ABORT",self.rev) end
    if self.phase=="play" then
        self:finish(nil,why)
        self.disconnected=true
    elseif self.phase=="result" then
        if self.settlement=="pending" then self.settlement,self.result,self.reason="void",nil,why end
        self.disconnected=true self:notify(why)
    else self:reset() self:notify(why) end
end
function R:memberLeft(char,reason,isMe,account)
    if not self.id or self.ai or self.viewer then return end
    local u=self:member(self.peer)
    if not isMe and not C.same(account,self.peer) and not (u and u.char and C.same(char,u.char)) then return end
    if isMe or (GROUP_LEAVE_REASON_VOLUNTARY and reason==GROUP_LEAVE_REASON_VOLUNTARY) or (GROUP_LEAVE_REASON_KICKED and reason==GROUP_LEAVE_REASON_KICKED) then self:abort("gone") end
end
function R:checkAbsence(dt)
    if not self.id or self.ai or self.viewer or (self.phase~="play" and self.phase~="lobby") then self.absence=nil return false end
    local u=self:member(self.peer)
    if u and u.online then
        if self.absence then self.absence=nil;self.dirty=true end
        return false
    end
    if not self.absence then self.absence={remaining=30};self.dirty=true end
    self.absence.remaining=self.absence.remaining-dt
    if self.absence.remaining<=0 then self:abort("gone");self.absence=nil end
    return true
end
function R:failed(from,id)
    if self.id==id and self.peer==from and not self.viewer then self:abort(self.phase=="out" and "noReply" or "network") end
end
function R:play(m,remote)
    if self.phase~="play" or self.game==5 then return end
    local s=self.board
    if not remote and (self.viewer or self.paused or self.ask or self.seat~=s.turn or self.now<self.began
        or (self.clockEnd and self.now>=self.clockEnd)) then return end
    local nextBoard=B.play(s,m[1],m[2],m[3])
    if not nextBoard then
        if remote then self:abort("invalidMove",true) end
        return
    end
    if not remote then self:send("MOVE",s.ply,{m[1],m[2] or 0,m[3] or 0,self.rev}) end
    self.stack[#self.stack+1]=s
    self.board=nextBoard
    self.animation={at=self.now,from=nextBoard.from,to=nextBoard.last}
    self:nextTurn(self.now)
    if nextBoard.result then self:finish(nextBoard.result,nextBoard.reason) end
end
function R:undo()
    local last=table.remove(self.stack)
    if not last then return end
    while self.ai and last.turn~=self.seat and #self.stack>0 do last=table.remove(self.stack) end
    self.board=last
    self.animation=nil
    self:nextTurn(self.now)
end
function R:freezeAsk()
    if not self.ask then return end
    self.ask.remaining=self.clockEnd and math.max(0,self.clockEnd-self.now) or nil
    self.clockEnd=nil
    self.dirty=true
end
function R:clearAsk()
    if self.ask and self.ask.remaining then self.clockEnd=self.now+self.ask.remaining end
    self.ask=nil
    self.dirty=true
end
function R:offer(action)
    if self.phase~="play" or self.viewer or self.game==5 or self.ask or self.paused or self.now<self.began then return end
    if self.fleet and (action==2 or self.fleet.waiting) then return end
    if action==2 and #self.stack==0 then return end
    if self.ai then
        if action==2 then self:undo() else self:finish(0,"agreed") end
        return
    end
    if self.now<(self.nextAskAt or 0) then return self:notify("cooldown") end
    self.nextAskAt=self.now+8
    self.askSeq=(self.askSeq or 0)+1
    self.ask={kind=action,mine=true,untilTime=self.now+40,token=self.askSeq}
    self:freezeAsk()
    self:send("ASK",self.board.ply,{action,self.rev,self.askSeq})
    self:notify()
end
function R:answer(yes)
    if not self.ask or self.ask.mine then return end
    local k=self.ask.kind
    self:send("ANSWER",self.board.ply,{k,yes and 1 or 0,self.rev,self.ask.token})
    self:clearAsk()
    if not yes then self:notify() elseif k==2 then self:undo() else self:finish(0,"agreed") end
end
function R:newRound(n,at)
    self.rps={n=n,stage="pick",since=at,untilTime=at+5,commit={},hands={}}
    self:notify()
    if self.ai then self.rps.hands[3-self.seat]=math.random(1,3) end
end
function R:choose(hand,auto)
    local r=self.rps
    if self.phase~="play" or not r or self.viewer or self.paused or r.stage~="pick" or r.mine
        or self.now<r.since or (not auto and self.now>=r.untilTime) then return end
    r.mine,r.auto=hand,auto
    r.hands[self.seat]=hand
    r.nonce=C.seal(hand)
    r.commit[self.seat]=C.commit(self.id,self.rev,r.n,self.seat,r.nonce)
    self:send("COMMIT",r.n,r.commit[self.seat])
    self:reveal()
end
function R:reveal()
    local r=self.rps
    if r.stage=="pick" and (self.ai and r.mine or (r.commit[1] and r.commit[2])) then
        if not self.viewer then self:send("OPEN",r.n,r.nonce) end
        r.stage="locked"
    end
    if r.stage=="locked" and r.hands[1] and r.hands[2] then r.stage,r.showAt="count",self.now+3 end
    self:notify()
end
function R:resolve()
    local r=self.rps
    local win=C.duel(r.hands[1],r.hands[2])
    if win~=0 then self.scores[win]=self.scores[win]+1 end
    r.stage,r.win,r.nextAt="show",win,self.now+2.5
    self.roundHistory=self.roundHistory or {}
    self.roundHistory[#self.roundHistory+1]={a=r.hands[1],b=r.hands[2],winner=win,score=C.deepCopy(self.scores),auto=r.auto and true or nil}
    self:notify()
    if win~=0 and self.scores[win]>=self.target then self:finish(win,"series") end
end
function R:handPacket(seat,kind,n,t)
    local r=self.rps
    if not r then return end
    if n==r.n+1 and kind=="COMMIT" and #t==4 then
        r.early=r.early or {}
        r.early[seat]=t
        return
    end
    if n~=r.n or #t~=4 then return end
    if kind=="COMMIT" then
        if not r.commit[seat] then r.commit[seat]=t end
        self:reveal()
    elseif kind=="OPEN" then
        local h=C.verify(self.id,self.rev,n,seat,t,r.commit[seat])
        if not h or not r.commit[3-seat] then return self:abort("unverified",true) end
        r.hands[seat]=h
        self:reveal()
    end
end
function R:rematchNow()
    if self.phase~="result" or self.viewer or self.disconnected or self.settlement=="pending" then return end
    if not self.host then self:send("AGAIN",self.rev) self.rematch=true self:notify() return end
    self:send("RESET",self.rev)
    self:lobby(true,true)
end
local endReason={[0]="resign",[1]="closed",[2]="time"}
function R:leave(hide)
    if self.phase=="result" and self.settlement=="pending" and not self.ai then self.open=not hide;self.dirty=true;return end
    if self.phase=="play" and not self.viewer then
        self:send("END",self.rev,{1})
        self:finish(3-self.seat,"closed")
        self.disconnected=true
        self.open=not hide; self.dirty=true; return
    elseif self.phase=="incoming" then self:send("NO")
    elseif self.phase~="home" and not self.viewer then self:send("BYE",self.rev) end
    self:reset()
    self.open=not hide
end
function R:resign()
    if self.phase=="play" and not self.viewer then
        self:send("END",self.rev,{0})
        self:finish(3-self.seat,"resign")
    end
end
function R:receive(from,id,k,n,t)
    if k=="INVITE" then
        if not self:canInvite(from) then return end
        self.wasOpen=self.open
        self:reset()
        self.peer,self.id,self.phase,self.waitEnd=from,id,"incoming",self.now+30
        self.heard=self.now
        self:show(false)
        return
    end
    if from~=self.peer or self.id~=id or self.viewer or self.ai then return end
    if k=="PING" then return end
    if k=="RESUME" then
        if self.phase=="play" and n==self.rev and self.board and t[1]==self.board.ply and self.clockEnd and t[2] then
            self.clockEnd=self.now+math.max(1,math.min(C.times[self.clock],t[2]));self.dirty=true
        end
        return
    end
    if k=="SCORE" and self.rev==n and (self.phase=="play" or self.phase=="result") and not self.remoteScore then
        self.remoteScore=t
        self:compareScores()
        return
    end
    if k=="ABORT" and n==self.rev then return self:abort("network") end
    if k=="BYE" or k=="NO" then
        if self.phase=="play" or self.phase=="result" then return self:abort("gone") end
        self:reset()
        self:notify(k=="NO" and "declined" or "gone")
        return
    end
    if self.phase=="out" and k=="ACCEPT" then
        self:lobby(true)
        local wanted=self.prefGame;self.prefGame=nil
        if C.names[wanted] then self:change("game",wanted) end
        return
    end
    if self.phase=="lobby" then
        if (k=="CONFIG" or k=="PASS") and not self.host and n==self.rev+1 and valid(t) then
            self.game,self.clock,self.series,self.first=t[1],t[2],t[3],t[4]
            self.rev=n
            if k=="PASS" then self.host,self.seat=true,1 end
            self:clearReady()
            return
        end
        if n~=self.rev then return end
        if k=="READY" and #t==3 and t[2]==1 then
            self.ready[3-self.seat]=t[1]==1
            self.remoteView=t[3]==1
            self:notify()
        elseif k=="START" and not self.host then
            if not self:matches(t) or not self:canStart() then
                self:send("CANCEL",self.rev)
                self:stopStart()
            else
                self.starting,self.waitEnd=true,self.now+32
                self:send("OK",self.rev,self:config())
                self:notify()
            end
        elseif k=="OK" and self.host and self.starting then
            if self:matches(t) and self:canStart() then self:launch()
            else self:send("CANCEL",self.rev) self:stopStart() end
        elseif k=="GO" and not self.host and self.starting then
            local pack=self.game+(self.clock-1)*8+(self.series-1)*32
            if self:canStart() and pack==t[1] and (t[4]==1 or t[4]==2) and t[2] then self:begin(self:delay(t[2]),t[4])
            else self:abort("cancelled",true) end
        elseif k=="CANCEL" then self:stopStart() end
        return
    end
    if self.phase=="result" and n==self.rev and not self.disconnected then
        if k=="RESET" and not self.host then self:lobby(false,true)
        elseif k=="AGAIN" and self.host then self.againWanted=true self:notify() end
        return
    end
    if self.phase~="play" then return end
    local s=self.board
    if k=="END" and n==self.rev then
        if #t~=1 or not endReason[t[1]] then return self:abort("network",true) end
        if t[1]==2 and (self.game==5 or self.clock==1 or s.turn==self.seat) then return self:abort("network",true) end
        self:finish(self.seat,endReason[t[1]])
        if t[1]==1 then self.disconnected=true end
    elseif k=="MOVE" and self.game~=5 and self.game~=7 and t[4]==self.rev then
        if n~=s.ply or s.turn==self.seat then return self:abort("invalidMove",true) end
        if self.ask then self:clearAsk() end
        self:play(t,true)
    elseif k=="ASK" and self.game~=5 and n==s.ply and t[2]==self.rev and (t[1]==1 or t[1]==2) then
        if #t~=3 then return end
        if self.ask or (self.fleet and self.fleet.waiting) or (t[1]==2 and #self.stack==0) then self:send("ANSWER",n,{t[1],0,self.rev,t[3]})
        else self.ask={kind=t[1],mine=false,untilTime=self.now+18,token=t[3]}; self:freezeAsk(); self:notify() end
    elseif k=="ANSWER" and n==s.ply and t[3]==self.rev and self.ask and self.ask.mine and t[1]==self.ask.kind and t[4]==self.ask.token then
        self:clearAsk()
        if t[2]~=1 then self:notify("declined")
        elseif t[1]==2 then self:undo() else self:finish(0,"agreed") end
    elseif (k=="COMMIT" or k=="OPEN") and self.game==5 then
        self:handPacket(3-self.seat,k,n,t)
    elseif self.game==7 then self:fleetPacket(3-self.seat,k,n,t)
    end
end

-- Spectators opt in before the next round. They only read group broadcasts.
function R:watch()
    if C.CollectionTrade and C.CollectionTrade.blocksGame and C.CollectionTrade.blocksGame(self) then return false end
    if self.phase~="home" then return end
    if not self.wire then self:notify("needLib") return end
    self:reset()
    self.phase,self.viewer="watch",true
    self:show(true)
    self.wire.watchAt=self.now
end
function R:spectate(from,p,k)
    if not self.viewer then return end
    if self.phase=="watch" or self.phase=="catchup" then
        self.watchBuffer=self.watchBuffer or {}
        if #self.watchBuffer<160 and (k=="MOVE" or k=="ANSWER" or k=="END" or k=="ABORT" or k=="BYE") then
            self.watchBuffer[#self.watchBuffer+1]={from=from,p=C.deepCopy(p),k=k}
        end
        if self.phase=="catchup" then return end
    end
    local t,n=p.body,p.arg
    if self.phase=="watch" and k=="GO" and #t==4 and t[3]==1 then
        local a=self:member(from)
        local b
        for _,u in ipairs(self.group) do if C.tag(u.name)==p.to then b=u break end end
        if not a or not b or a.block or b.block or a.name==b.name then return end
        local pack=t[1]
        local game,clock,series=pack%8,math.floor(pack/8)%4+1,math.floor(pack/32)+1
        if not valid({game,clock,series,1}) then return end
        self.game,self.clock,self.series,self.first=game,clock,series,1
        self.id,self.rev,self.watchNames=p.sid,n,t[4]==2 and {b.name,from} or {from,b.name}
        self.watchSeq,self.heard=t[4]==2 and {0,p.seq} or {p.seq,0},self.now
        self:begin(self:delay(t[2]),t[4])
        return
    end
    if self.phase~="play" or self.id~=p.sid then return end
    local seat=from==self.watchNames[1] and 1 or (from==self.watchNames[2] and 2)
    if not seat or p.to~=C.tag(self.watchNames[3-seat]) or p.seq<=self.watchSeq[seat] then return end
    self.watchSeq[seat],self.heard=p.seq,self.now
    if k=="MOVE" and t[4]==self.rev and self.game~=5 and self.game~=7 then
        if self.board.turn~=seat or self.board.ply~=n then return self:abort("network") end
        self:play(t,true)
    elseif k=="END" and n==self.rev and #t==1 and endReason[t[1]] then self:finish(3-seat,endReason[t[1]])
    elseif k=="ANSWER" and t[2]==1 and t[3]==self.rev and self.game~=5 then
        if t[1]==2 then self:undo() else self:finish(0,"agreed") end
    elseif k=="OPEN" or k=="COMMIT" then self:handPacket(seat,k,n,t)
    elseif self.game==7 and (k=="FLEET" or k=="SHOT" or k=="REPORT" or k=="CHART") then self:fleetPacket(seat,k,n,t)
    elseif k=="BYE" or k=="ABORT" then self:abort("gone") end
end

function R:tick(dt,combat,remoteCombat)
    self.inCombat=combat or false
    local absent=self:checkAbsence(dt)
    local pause=(self.phase=="play" or self.phase=="lobby") and (absent or combat or remoteCombat or false)
    if pause~=self.paused then self.paused=pause self.dirty=true end
    if self.sv.minimize and combat and self.phase=="play" and not self.mini and not self.inFight then
        self.autoMini,self.mini,self.dirty=true,true,true
    elseif self.autoMini and not combat then self.autoMini,self.mini,self.dirty=nil,false,true end
    self.inFight=combat
    if not pause then self.now=self.now+dt end
    if self.wire then self.wire:tick() end
    if pause then return end
    if self.phase=="result" and self.settlement=="pending" and self.now>=self.reviewUntil then
        self.settlement,self.result,self.reason,self.disconnected,self.dirty="void",nil,"unconfirmed",true,true
    end
    if self.pendingGroup then
        local name=self.pendingGroup.name
        if self:member(name) then self.pendingGroup=nil self:invite(name)
        elseif self.now>self.pendingGroup.untilTime then self.pendingGroup=nil self:notify("groupFail") end
    end
    if self.waitEnd and self.now>=self.waitEnd then
        if self.phase=="incoming" then self:answerInvite(false)
        elseif self.starting then self:abort("network",true)
        else self:send("BYE") self:reset() self:notify("noReply") end
        return
    end
    if self.id and not self.ai and not self.viewer and not self.disconnected and
        (self.phase=="play" or self.phase=="lobby" or self.phase=="result") then
        local u=self:member(self.peer)
        if not u or not u.online then
            self.missing=self.missing or self.now
            if self.now-self.missing>9 then return self:abort("gone") end
        else self.missing=nil end
        if self.now-(self.heard or self.now)>46 then return self:abort("network") end
        if self.now-(self.sent or 0)>16 then self:send("PING") end
    end
    if self.phase=="catchup" and self.now-(self.heard or self.now)>65 then self:reset();self:notify("network");return end
    if self.phase~="play" then return end
    if self.viewer and self.now-self.heard>50 then return self:abort("network") end
    if self.viewer and self.game~=5 and self.game~=7 then return end
    if self.now<self.began then return end
    if self.fleet and self.fleet.waiting then
        if self.now-self.fleet.waiting>30 then self:abort("network",true) end
        return
    end
    if self.game==5 then
        local r=self.rps
        if r.stage=="pick" and not r.mine and self.now>=r.untilTime and not self.viewer then
            self:choose(math.random(1,3),true)
        end
        if r.stage=="count" and self.now>=r.showAt and r.hands[1] and r.hands[2] then
            self:resolve()
        elseif r.stage=="show" and self.now>=r.nextAt then
            self:newRound(r.n+1,self.now)
            if r.early then
                for i,v in pairs(r.early) do self:handPacket(i,"COMMIT",r.n+1,v) end
            end
        elseif r.stage~="show" and self.now>r.untilTime+26 then self:abort("network",true) end
    else
        if self.ask and self.now>=self.ask.untilTime then
            if self.ask.mine then self:abort("network",true) return else self:answer(false) end
        end
        if self.ask then return end
        if self.clockEnd and self.now>=self.clockEnd then
            if self.board.turn==self.seat or self.ai then
                self:send("END",self.rev,{2})
                self:finish(3-self.board.turn,"time")
            elseif self.now>self.clockEnd+20 then self:abort("network",true) end
            return
        end
        if self.cpuAt and self.now>=self.cpuAt then
            self.cpuAt=nil
            if self.game==7 then self:cpuShot()
            else
                local m=B.ai(self.board,self.sv.level)
                if m then self:play(m,true) end
            end
        end
    end
end
