-- A clean /reloadui writes SavedVariables. Save only the current match and its
-- ordered transport queue; do not claim to recover from a process crash.
local C=CZMiniGames
local R=C.Room
local fields={"phase","peer","id","ai","host","game","clock","series","first","firstSeat","lastFirst","seat","rev","ready","board","stack","rps","fleet","scores","roundHistory","target","began","finishedAt","clockEnd","cpuAt","ask","askSeq","nextAskAt","result","reason","settlement","localScore","remoteScore","recorded","reviewUntil","remoteView","starting","waitEnd","sent","heard","now","open","mini","notice"}
local function key(o) return (GetWorldName and GetWorldName() or "PC")..":"..o.me end
function R:checkpoint()
    local active=self.sv.active or {};self.sv.active=active
    local k=key(self)
    if self.viewer or (self.phase~="play" and self.phase~="lobby" and not (self.phase=="result" and self.settlement=="pending")) or self.disconnected then
        active[k]=nil;return
    end
    if self.now<(self.nextSaveAt or 0) and not self.dirty then return end
    self.nextSaveAt=self.now+1
    local cp={version=C.wireVersion,at=self.utc(),state={}}
    for _,f in ipairs(fields) do cp.state[f]=C.deepCopy(self[f]) end
    if self.wire and not self.ai and self.peer then
        cp.link=C.deepCopy(self.wire:link(self.peer,self.id))
    end
    active[k]=cp
end
function R:restoreCheckpoint()
    local active=self.sv.active or {};self.sv.active=active
    local k=key(self);local cp=active[k]
    if not cp then return end
    active[k]=nil
    if cp.version~=C.wireVersion or type(cp.state)~="table" or self.utc()-cp.at>50 or self.utc()<cp.at or (not cp.state.ai and not self.wire) then return end
    for _,f in ipairs(fields) do self[f]=C.deepCopy(cp.state[f]) end
    self.now=self.now or 0;self.selected,self.modal=nil,nil;self.paused=false;self.dirty=true;self.open=true
    if not self.ai and cp.link then
        self.wire.links[self.peer.."#"..self.id]=cp.link
        cp.link.retry,cp.link.tries=nil,nil
        self.heard,self.sent=self.now,self.now
        if self.phase=="play" and self.board then
            self:send("RESUME",self.rev,{self.board.ply,math.ceil(self.clockEnd and math.max(1,self.clockEnd-self.now) or 0)})
        else self:send("PING") end
    end
end
