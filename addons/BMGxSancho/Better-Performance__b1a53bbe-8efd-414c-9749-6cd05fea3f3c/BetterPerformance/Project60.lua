local B=BetterPerformance
if not B then return end
local EM=EVENT_MANAGER
local tasks,order={},{}
local cursor=0
local stats={runs=0,errors=0,skips=0}
local function clock() local v=B.call('GetGameTimeMilliseconds'); if type(v)=='number' then return v end end
local function combat() return B.call('IsUnitInCombat','player')==true end
function B:RegisterOptionalTask(client,id,interval,fn)
 if not self.clients[client] or type(id)~='string' or #id>80 or type(fn)~='function' or type(interval)~='number' or interval~=interval or interval<100 or interval>60000 then return false end
 local key=client..'\031'..id
 if not tasks[key] then if #order>=32 then return false end; order[#order+1]=key end
 tasks[key]={client=client,interval=interval,fn=fn,due=0}; return true
end
function B:UnregisterOptionalTask(client,id)
 local key=client..'\031'..id; tasks[key]=nil
 for i=#order,1,-1 do if order[i]==key then table.remove(order,i) end end
end
local unregister=B.UnregisterClient
function B:UnregisterClient(name)
 unregister(self,name)
 for i=#order,1,-1 do local k=order[i]; if tasks[k].client==name then tasks[k]=nil; table.remove(order,i) end end
end
function B:ProjectSchedule()
 if #order==0 or not self.sv.adaptive or (self.record and self.record.baseline) or not self:IsGameplay() then return end
 local t=clock(); if not t then return end
 -- One cooperative optional callback per dispatch; no hard CPU guarantee.
 for i=1,#order do
  cursor=cursor%#order+1; local task=tasks[order[cursor]]
  if task and self.clients[task.client] and t>=task.due then
   task.due=t+math.max(task.interval,self:GetRecommendedUpdateInterval('cosmetic') or 200)
   local ok=pcall(task.fn); stats.runs=stats.runs+1
   if not ok then stats.errors=stats.errors+1; task.due=math.huge end
   return
  end
 end
end
local evaluate=B.Evaluate
function B:Evaluate(t)
 evaluate(self,t)
 if self.sv.adaptive and self.sv.predictive and not (self.record and self.record.baseline) and self:IsGameplay() and self.sv.target==60 then
  local group=self.call('GetGroupSize')
  if type(group)=='number' and group>=12 and combat() and self.state<2 then self:SetState(2); self.pending=nil end
 end
end
local start=B.StartRecord
function B:StartRecord(trial,baseline)
 local ok=start(self,trial,baseline)
 if ok then self.record.p60={exact30=0,near30=0,above40=0,group12=0,noncombat=0,taskStart=stats.runs,errorStart=stats.errors}; self.record.trimConfigured=self.sv.trimQuest==true end
 return ok
end
local sample=B.RecordSample
function B:RecordSample(t,m)
 sample(self,t,m)
 local r=self.record; local p=r and r.p60
 if not p or not self:IsGameplay() or not m.fps then return end
 if combat() then
  if m.fps>=29.5 and m.fps<=30.5 then p.exact30=p.exact30+1 end
  if m.fps>=28 and m.fps<=32 then p.near30=p.near30+1 end
  if m.fps>40 then p.above40=p.above40+1 end
  local g=self.call('GetGroupSize'); if type(g)=='number' and g>=12 then p.group12=p.group12+1 end
 else p.noncombat=p.noncombat+1 end
end
local stop=B.StopRecord
function B:StopRecord()
 local r=self.record; local p=r and r.p60
 stop(self)
 if p then
  p.tasks=stats.runs-p.taskStart; p.errors=stats.errors-p.errorStart
  local h=self.sv.history; local saved=h[#h]; if saved then saved.p60=p; saved.trimConfigured=r.trimConfigured end
 end
end
function B:ProjectPages(which)
 local r=self.sv[which or 'lastTrial']; local p=r and r.p60
 if not p then return {'No Project 60 capture yet.','Run a new trial session.'} end
 local function pct(n) return r.combat>0 and string.format('%.1f%%',100*n/r.combat) or 'N/A' end
 return {table.concat({'Project 60 | '..(r.baseline and 'Baseline' or 'Optimized'),'Combat samples: '..r.combat,'29.5-30.5 FPS: '..p.exact30..' ('..pct(p.exact30)..')','28-32 FPS: '..p.near30..' ('..pct(p.near30)..')','Above 40 FPS: '..p.above40..' ('..pct(p.above40)..')','12+ group combat samples: '..p.group12,'Plateau evidence only; cap not proven.'},'\n'),table.concat({'Project 60 | workload','Optional tasks executed: '..p.tasks,'Task errors: '..p.errors,'Peak registered clients: '..(r.clientPeak or 0),'Quest trim configured: '..tostring(r.trimConfigured),'Graphics writes: none','CPU units unverified; sampled FPS only.'},'\n')}
end
local tick=B.Tick
function B:Tick() tick(self); self:ProjectSchedule() end
