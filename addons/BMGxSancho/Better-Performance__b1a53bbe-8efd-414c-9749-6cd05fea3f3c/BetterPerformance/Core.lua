BetterPerformance = {}
local B=BetterPerformance
B.version=10
local EM=EVENT_MANAGER
local function call(n,...)
 local f=_G[n]; if type(f)~='function' then return nil,'missing' end
 local ok,a,b,c,d,e,f1=pcall(f,...); if not ok then return nil,tostring(a) end
 return a,b,c,d,e,f1
end
B.call=call
local function num(n) local v=call(n); if type(v)=='number' and v==v and v>=0 and v<math.huge then return v end end
local function now() return num('GetFrameTimeMilliseconds') or num('GetGameTimeMilliseconds') or 0 end
local function ratio(a,b) if a and b and b>0 then return a/b end end
local function say(s) if type(d)=='function' then d('[Better Performance] '..tostring(s)) end end
B.say=say
B.clients={}; B.state=0; B.metrics={}; B.errors={}; B.active=false
local names={fps='GetFramerate',delta='GetFrameDeltaSeconds',ping='GetLatency',cpu='GetTotalUserAddOnCPUTimeUsedLastFrameMS',cpuNow='GetTotalUserAddOnCPUTimeUsedNowMS',budget='GetTotalUserAddOnCPUTimeAvailableEachFrameMS',memory='GetTotalUserAddOnMemoryPoolUsageMB',capacity='GetTotalUserAddOnMemoryPoolCapacityMB'}
local profiler={'StartScriptProfiler','StopScriptProfiler','IsScriptProfilerEnabled','GetScriptProfilerNumFrames','GetScriptProfilerFrameNumRecords','GetScriptProfilerRecordInfo','GetScriptProfilerClosureInfo','GetScriptProfilerCFunctionInfo','GetScriptProfilerGarbageCollectionInfo'}
local graphics={'VIEW_DISTANCE','PARTICLE_DISTANCE','PARTICLE_DENSITY','SHADOWS','SUB_SAMPLING','WATER_REFLECTIONS','AMBIENT_OCCLUSION','GRASS','DISTORTION','GOD_RAYS','DEPTH_OF_FIELD','ANTI_ALIASING','TEXTURE_RESOLUTION','RENDER_QUALITY','MAX_FPS'}
local ui={'SHOW_QUEST_TRACKER','SHOW_BUFFS','SHOW_COMBAT_TEXT','SHOW_EXPERIENCE_BAR'}
B.candidates={}
for _,s in ipairs(graphics) do B.candidates[#B.candidates+1]={key='GRAPHICS_SETTING_'..s,system='SETTING_TYPE_GRAPHICS',graphics=true} end
for _,s in ipairs(ui) do B.candidates[#B.candidates+1]={key='UI_SETTING_'..s,system='SETTING_TYPE_UI'} end
function B:Scan()
 local out={'API: '..tostring(call('GetAPIVersion')),'Platform: '..tostring(call('GetPlatform'))}
 for k,n in pairs(names) do local v,e=call(n); out[#out+1]=n..': '..tostring(v or e) end
 for _,n in ipairs(profiler) do out[#out+1]=n..': '..(type(_G[n])=='function' and 'present (not validated)' or 'missing') end
 for _,r in ipairs(self.candidates) do
  local id,sys=_G[r.key],_G[r.system]; local supported=r.graphics and id~=nil and call('DoesPlatformSupportGraphicSetting',id) or nil
  local value; if id~=nil and sys~=nil and (not r.graphics or supported==true) then value=call('GetSetting',sys,id) end
  out[#out+1]=r.key..': '..(id==nil and 'missing' or ('support='..tostring(supported)..' value='..tostring(value)))..' / write locked'
 end
 self.scan=out; return out
end
function B:RegisterClient(name,caps,callback)
 if type(name)~='string' or #name>80 or type(callback)~='function' then return false end
 local count=0; for _ in pairs(self.clients) do count=count+1 end
 if count>=32 and not self.clients[name] then return false end
 self.clients[name]={callback=callback}; local ok=pcall(callback,self.state); if not ok then self.clients[name]=nil; return false end; return true
end
function B:UnregisterClient(name) self.clients[name]=nil end
function B:GetPerformanceState() return self.state end
function B:GetRecommendedUpdateInterval(category) if category~='cosmetic' and category~='maintenance' then return nil end; return ({200,350,600,1000})[self.state+1] end
function B:ShouldDeferOptionalWork() return self.state>=2 end
function B:SetState(s)
 if s==self.state then return end; self.state=s
 for name,c in pairs(self.clients) do local ok=pcall(c.callback,s); if not ok then self.clients[name]=nil end end
end
function B:Evaluate(t)
 if not self.sv.adaptive or (self.record and self.record.baseline) then self.pending=nil; self:SetState(0); return end
 local m=self.metrics; local target=self.sv.target; local f,c,r=nil,nil,m.memRatio
 if self:IsGameplay() then f=m.fps else self.pending=nil; return end
 local desired=0
 if (f and f<target*.67) or (c and c>=.9) or (r and r>=.9) then desired=3
 elseif (f and f<target*.83) or (c and c>=.75) or (r and r>=.8) then desired=2
 elseif (f and f<target*.95) or (c and c>=.55) then desired=1 end
 if not f and not c and not r then self.pending=nil; return end
 if desired==self.state then self.pending=nil; return end
 if self.pending~=desired then self.pending=desired; self.pendingAt=t; return end
 if t-self.pendingAt >= (desired>self.state and 2000 or 20000) then self:SetState(desired>self.state and desired or math.max(desired,self.state-1)); self.pending=nil end
end
function B:Tick()
 self.ticks=(self.ticks or 0)+1
 local t=now(); local m=self.metrics
 m.fps=num(names.fps); m.cpu=num(names.cpu); m.budget=num(names.budget); m.cpuRatio=ratio(m.cpu,m.budget)
 if not self.slowAt or t-self.slowAt>=2000 then m.ping=num(names.ping); self.slowAt=t end
 if not self.memAt or t-self.memAt>=5000 then m.memory=num(names.memory); m.capacity=num(names.capacity); m.memRatio=ratio(m.memory,m.capacity); self.memAt=t end
 if self.record then self:RecordSample(t,m); if t-self.record.start>=self.record.duration then self:StopRecord() end end
 if self.profiling and (t>=self.profileEnd or (m.memRatio and m.memRatio>=.8)) then self:StopProfile() end
 if not self.evalAt or t-self.evalAt>=2000 then self:Evaluate(t); self.evalAt=t end
 self:RefreshHUDVisibility(); self:ApplyOptionalUI()
 if self.hud and self.hudVisible and (not self.hudAt or t-self.hudAt>=(self.state>=2 and 2000 or 1000)) then local text=self:Status(); if text~=self.lastText then self.hud:SetText(text); self.lastText=text end; self.hudAt=t end
end
local function fmt(v,scale) return v and string.format('%.0f',v*(scale or 1)) or 'N/A' end
function B:Status() local m=self.metrics; return fmt(m.fps)..' FPS | '..fmt(m.ping)..' ms | CPU raw '..fmt(m.cpu)..' | MEM '..fmt(m.memRatio,100)..'% | L'..self.state end
function B:Refresh()
 local needed=self.sv.monitor or self.sv.hud or self.sv.adaptive or self.record or self.profiling
 if needed and not self.active then EM:RegisterForUpdate('BPMonitor',500,function() local ok,err=pcall(B.Tick,B); if not ok then B.tickError=tostring(err); B:RestoreOptionalUI(); B:SetState(0); EM:UnregisterForUpdate('BPMonitor'); B.active=false end end); self.active=true
 elseif not needed and self.active then EM:UnregisterForUpdate('BPMonitor'); self.active=false end
 self:RefreshHUDVisibility(); self:ApplyOptionalUI()
 if not self.sv.adaptive then self:SetState(0); self.pending=nil end
end
function B:StartRecord(trial,baseline)
 if self.record or self.profiling then return false end
 self.record={start=now(),baseline=baseline==true,target=self.sv.target,interruptions=0,low30=0,high55=0,combat30=0,combat55=0,trial=trial==true,startState=self.state,adaptive=self.sv.adaptive,bands={0,0,0},combatBands={0,0,0},combatUnknown=0,lowRun=0,longestLow=0,clientPeak=0,duration=trial and 1800000 or 60000,menu=0,unknown=0,levels={0,0,0,0},pingSum=0,pingN=0,n=0,sum=0,min=math.huge,combat=0,combatSum=0,peakCPU=0,cpuSum=0,cpuN=0,peakMem=0,slow=0,deltaN=0}; if trial then self.sv.pendingTrial=self.record end; if baseline then self:SetState(0); self:RestoreOptionalUI() end; self.pending=nil; self:Refresh(); return true
end
function B:StopRecord()
 local r=self.record; if not r then return end; self.record=nil
 local h=self.sv.history; h[#h+1]={samples=r.n,average=r.n>0 and r.sum/r.n or nil,minimum=r.n>0 and r.min or nil,elapsed=math.max(0,now()-r.start)/1000,combat=r.combat,combatAvg=r.combat>0 and r.combatSum/r.combat or nil,peakCPU=r.peakCPU,cpuAvg=r.cpuN>0 and r.cpuSum/r.cpuN or nil,peakMem=r.peakMem,startMem=r.startMem,slow=r.slow,deltaN=r.deltaN,menu=r.menu,unknown=r.unknown,levels=r.levels,pingAvg=r.pingN>0 and r.pingSum/r.pingN or nil,target=r.target}; local saved=h[#h]; saved.bands=r.bands; saved.combatBands=r.combatBands; saved.combatUnknown=r.combatUnknown; saved.longestLow=r.longestLow; saved.clientPeak=r.clientPeak; saved.adaptive=r.adaptive; saved.uiSamples=r.uiSamples or 0; saved.combatMin=r.combatMin; saved.trial=r.trial; saved.complete=now()-r.start>=r.duration; saved.reason=r.reason or (saved.complete and 'timer' or 'manual'); saved.baseline=r.baseline; saved.interruptions=r.interruptions; saved.low30=r.low30; saved.high55=r.high55; saved.combat30=r.combat30; saved.combat55=r.combat55; saved.uiActions=r.uiActions or 0; saved.uiRestores=r.uiRestores or 0; saved.version=10; saved.error=self.tickError; if r.trial then
 self.sv.lastAttempt=saved
 if r.combat>0 or not self.sv.lastTrial then self.sv.lastTrial=saved; if r.baseline then self.sv.baselineTrial=saved else self.sv.optimizedTrial=saved end end
 end; self.sv.pendingTrial=nil; while #h>10 do table.remove(h,1) end
 self:Refresh(); say('Sampled FPS session saved (not frame percentiles).')
end
function B:StartProfile()
 if call("IsUnitInCombat","player")~=false then return false end
 if self.profiling or self.record or call('IsScriptProfilerEnabled')~=false then return false end
 local usage=ratio(num(names.memory),num(names.capacity)); if not usage or usage>=.75 then return false end
 call('StartScriptProfiler'); if call('IsScriptProfilerEnabled')~=true then return false end
 self.profiling=true; self.profileEnd=now()+2000; self:Refresh(); return true
end
function B:StopProfile()
 if not self.profiling then return end; call('StopScriptProfiler'); self.profiling=false
 self.profileSummary={'Frames: '..tostring(call('GetScriptProfilerNumFrames')),'First frame records: '..tostring(call('GetScriptProfilerFrameNumRecords',1)),'Raw capture only; attribution not validated.'}; self.sv.profileSummary=self.profileSummary; self:Refresh()
end
function B:Deactivate() self:StopProfile(); self.pending=nil; self:SetState(0); self:RestoreOptionalUI(); if self.record then local r=self.record; r.interruptions=(r.interruptions or 0)+1; r.lastLow=nil; r.lowRun=0; if r.trial then self.sv.pendingTrial=r end end end
function B:ResumeRecord() if self.record then self.record.lastLow=nil; self.record.lowRun=0 end end
function B:PositionHUD()
 local w=self.hudWindow; if not w then return end
 local width,height=GuiRoot:GetDimensions()
 local tw,th=900,48
 if self.hud then tw=math.max(1,self.hud:GetTextWidth()); th=math.max(1,self.hud:GetTextHeight()) end
 tw=math.min(width,tw); th=math.min(height,th)
 w:SetDimensions(tw,th); w:ClearAnchors()
 local x=math.max(0,math.min(100,tonumber(self.sv.hudX) or 50))/100
 local y=math.max(0,math.min(100,tonumber(self.sv.hudY) or 5))/100
 w:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,(width-tw)*x,(height-th)*y)
end
-- Only the native gameplay HUD scene may display the live overlay.
function B:RefreshHUDVisibility()
 if not self.hudWindow or not self.hud then return end
 local visible=self.sv.hud==true and self.playerActive==true and self:IsGameplay()==true
 if visible and self.hudScene and type(self.hudScene.GetState)=='function' and SCENE_SHOWN~=nil then
  visible=self.hudScene:GetState()==SCENE_SHOWN
 end
 if self.hudVisible==visible then return end
 self.hudVisible=visible
 if visible then
  local text=self:Status(); self.hud:SetText(text); self.lastText=text
  self:PositionHUD()
 end
 if self.hudWindow:IsHidden()==visible then self.hudWindow:SetHidden(not visible) end
end
function B:BindHUDScene()
 if self.hudScene or not SCENE_MANAGER or type(SCENE_MANAGER.GetScene)~='function' then return end
 local scene=SCENE_MANAGER:GetScene('hud')
 if not scene or type(scene.RegisterCallback)~='function' then return end
 scene:RegisterCallback('StateChange',function(_,newState)
  if newState==SCENE_SHOWN then B:RefreshHUDVisibility()
  elseif B.hudWindow then B.hudWindow:SetHidden(true); B.hudVisible=false end
 end)
 self.hudScene=scene
end
function B:CreateHUD()
 if self.hud then return end
 local ok,err=pcall(function()
  local w=WINDOW_MANAGER:CreateTopLevelWindow('BetterPerformanceHUDWindow')
  self.hudWindow=w
  w:SetDimensions(900,48); self:PositionHUD()
  w:SetMouseEnabled(false); w:SetHidden(true)
  if type(w.SetDrawLayer)=='function' and DL_CONTROLS~=nil then w:SetDrawLayer(DL_CONTROLS) end
  local l=WINDOW_MANAGER:CreateControl('BetterPerformanceHUDLabel',w,CT_LABEL)
  l:SetFont('$(GAMEPAD_MEDIUM_FONT)|24|soft-shadow-thick'); l:SetAnchor(CENTER,w,CENTER,0,0)
  l:SetColor(1,1,1,1); l:SetText('Better Performance: waiting for samples'); l:SetHidden(false)
  self.hud=l; self:PositionHUD()
 end)
 if not ok then self.hudError=tostring(err) else self.hudError=nil end
end
function B:ShowReportPage(title,text)
 local ok,err=pcall(function()
  if not self.reportWindow then
   local w=WINDOW_MANAGER:CreateTopLevelWindow('BetterPerformanceReportWindow'); self.reportWindow=w
   w:SetDimensions(1100,360); w:SetAnchor(CENTER,GuiRoot,CENTER,0,0); w:SetMouseEnabled(false)
   local l=WINDOW_MANAGER:CreateControl('BetterPerformanceReportLabel',w,CT_LABEL)
   l:SetFont('$(GAMEPAD_MEDIUM_FONT)|24|soft-shadow-thick'); l:SetAnchor(TOPLEFT,w,TOPLEFT,20,20); l:SetDimensions(1060,320); l:SetColor(1,1,1,1); self.reportLabel=l
  end
  self.reportLabel:SetText(title..'\n'..text); self.reportWindow:SetHidden(false)
  EM:UnregisterForUpdate('BPReportHide'); EM:RegisterForUpdate('BPReportHide',15000,function() EM:UnregisterForUpdate('BPReportHide'); B.reportWindow:SetHidden(true) end)
 end)
 if not ok then self.say('Report display error: '..tostring(err)) end
end
function B:Report()
 local lines={'Better Performance v0.0.10',self:Status(),'Ticks: '..tostring(self.ticks or 0)..' | Update: '..tostring(self.active),'HUD: '..(self.hud and 'created' or tostring(self.hudError or 'not created')),'Update error: '..tostring(self.tickError or 'none')}
 if self.record then lines[#lines+1]='Recording: '..math.floor((now()-self.record.start)/1000)..'s / '..math.floor(self.record.duration/1000)..'s; samples '..self.record.n end
 for i,r in ipairs(self.sv.history) do lines[#lines+1]=string.format('Session %d: %d samples | avg %s | min %s',i,r.samples,fmt(r.average),fmt(r.minimum)) end
 local r=self.sv.history[#self.sv.history]; if r and r.elapsed then lines[#lines+1]=string.format('Latest: %.0fs; combat samples %d; combat avg %s',r.elapsed,r.combat,fmt(r.combatAvg)); lines[#lines+1]='CPU raw avg '..fmt(r.cpuAvg)..' peak '..fmt(r.peakCPU); lines[#lines+1]='Memory start '..fmt(r.startMem)..' MB; peak '..fmt(r.peakMem)..' MB'; lines[#lines+1]='Sampled frames >50ms: '..r.slow..' / '..r.deltaN end
 lines[#lines+1]='CPU raw budget: '..fmt(self.metrics.budget)..' (units unverified)'
 for _,v in ipairs(self.sv.graphicsLog or {}) do lines[#lines+1]=v end
 if #self.sv.history==0 then lines[#lines+1]='No completed sessions' end
 for _,v in ipairs(self.profileSummary or self.sv.profileSummary or {'No profiler capture'}) do lines[#lines+1]=v end
 return table.concat(lines,'\n')
end
function B:Init()
 self.sv=ZO_SavedVars:NewAccountWide('BetterPerformanceSV',1,nil,{monitor=false,hud=false,adaptive=false,target=60,history={},hudX=50,hudY=5,longSession=false,chatReports=false,graphicsLog={},trimQuest=false,predictive=true})
 if self.sv.restore then self.legacyRestore=self.sv.restore; self.sv.restore=nil end
 if self.sv.target~=30 then self.sv.target=60 end
 self:CreateHUD(); self:BindHUDScene()
  if EVENT_PLAYER_ACTIVATED then EM:RegisterForEvent('BPActivate',EVENT_PLAYER_ACTIVATED,function() B.playerActive=true; B.combatEvent=nil; B:ResumeRecord(); B:CreateHUD(); B:BindHUDScene(); B:Refresh() end) end
 if EVENT_PLAYER_DEACTIVATED then EM:RegisterForEvent('BPDeactivate',EVENT_PLAYER_DEACTIVATED,function() B.playerActive=false; B:RefreshHUDVisibility(); B:RestoreOptionalUI(); B:Deactivate() end) end
 if EVENT_PLAYER_COMBAT_STATE then EM:RegisterForEvent('BPCombat',EVENT_PLAYER_COMBAT_STATE,function(_,inCombat) B.combatEvent=inCombat end) end
 self.playerActive=true; if type(self.sv.pendingTrial)=='table' then local r=self.sv.pendingTrial; self.sv.pendingTrial=nil; if r.trial and r.target and r.start and r.duration and r.n and r.start<=now() and now()-r.start<r.duration then self.record=r; self:ResumeRecord() end end; self:Refresh(); if self.BuildMenu then self:BuildMenu() end
end
EM:RegisterForEvent('BPLoad',EVENT_ADD_ON_LOADED,function(_,name) if name=='BetterPerformance' then EM:UnregisterForEvent('BPLoad',EVENT_ADD_ON_LOADED); B:Init() end end)

function B:RecordSample(t,m)
 local r=self.record
 local gameplay=self:IsGameplay(); if gameplay~=true then r.lowRun=0; r.lastLow=nil; if gameplay==false then r.menu=r.menu+1 else r.unknown=r.unknown+1 end; return end
 r.levels[self.state+1]=r.levels[self.state+1]+1
 if m.ping then r.pingSum=r.pingSum+m.ping; r.pingN=r.pingN+1 end
 if m.fps then
  r.n=r.n+1; r.sum=r.sum+m.fps; r.min=math.min(r.min,m.fps)
  local band=m.fps<r.target*.67 and 1 or (m.fps<r.target*.92 and 2 or 3)
  if m.fps<=30 then r.low30=r.low30+1 end; if m.fps>=55 then r.high55=r.high55+1 end
  r.bands[band]=r.bands[band]+1
  local combat=call('IsUnitInCombat','player'); if combat==nil then combat=self.combatEvent end
  if combat==true then if m.fps<=30 then r.combat30=r.combat30+1 end; if m.fps>=55 then r.combat55=r.combat55+1 end; r.combat=r.combat+1; r.combatSum=r.combatSum+m.fps; r.combatMin=math.min(r.combatMin or m.fps,m.fps); r.combatBands[band]=r.combatBands[band]+1 elseif combat==nil then r.combatUnknown=r.combatUnknown+1 end
  if band==1 then if r.lastLow and t-r.lastLow<=1000 then r.lowRun=r.lowRun+t-r.lastLow else r.lowRun=0 end; r.lastLow=t; r.longestLow=math.max(r.longestLow,r.lowRun) else r.lowRun=0; r.lastLow=nil end
  local count=0; for _ in pairs(self.clients) do count=count+1 end; r.clientPeak=math.max(r.clientPeak,count); if self.uiOwned and next(self.uiOwned) then r.uiSamples=(r.uiSamples or 0)+1 end
 end
 if m.cpu then r.cpuN=r.cpuN+1; r.cpuSum=r.cpuSum+m.cpu; r.peakCPU=math.max(r.peakCPU,m.cpu) end
 if m.memory then r.startMem=r.startMem or m.memory; r.peakMem=math.max(r.peakMem,m.memory) end
 local delta=num(names.delta); if delta and delta>0 then r.deltaN=r.deltaN+1; if delta>.05 then r.slow=r.slow+1 end end
end

function B:IsGameplay()
 if not self.playerActive then return false end
 if not SCENE_MANAGER or type(SCENE_MANAGER.IsShowing)~='function' then return nil end
 local ok,a,b=pcall(function() return SCENE_MANAGER:IsShowing('hud'),SCENE_MANAGER:IsShowing('hudui') end)
 if not ok then return nil end
 return a==true or b==true
end
-- Only opt-in, named native controls; never replace handlers or protected settings.
B.uiOwned={}
local uiTargets={trimQuest={'ZO_FocusedQuestTrackerPanel','ZO_QuestTracker'}}
function B:RestoreOptionalUI()
 for c in pairs(self.uiOwned) do pcall(function() if c:IsHidden() then c:SetHidden(false); if self.record then self.record.uiRestores=(self.record.uiRestores or 0)+1 end end end); self.uiOwned[c]=nil end
end
function B:ApplyOptionalUI()
 if not self.sv.adaptive or (self.record and self.record.baseline) or self.state<2 or not self:IsGameplay() or call('IsUnitInCombat','player')~=true then self:RestoreOptionalUI(); return end
 for key,targets in pairs(uiTargets) do
  for _,name in ipairs(targets) do local c=_G[name]; if c then
   if not self.sv[key] and self.uiOwned[c] then pcall(function() c:SetHidden(false) end); self.uiOwned[c]=nil
   elseif self.sv[key] and not self.uiOwned[c] then pcall(function() if not c:IsHidden() then c:SetHidden(true); self.uiOwned[c]=true; if self.record then self.record.uiActions=(self.record.uiActions or 0)+1 end end end) end
  end end
 end
end
function B:TrialPages(which)
 local r=self.sv.lastTrial; if which then r=self.sv[which] end
 if not r or not r.levels then return {'No completed trial session.','Start a new trial recording.'} end
 local count=0; for _ in pairs(self.clients) do count=count+1 end
 local function bands(v) return v and table.concat(v,' / ') or 'N/A' end
 return {table.concat({'BP v0.0.'..string.format('%02d',r.version or 8)..' | '..(r.baseline and 'Baseline' or 'Optimized'),'Duration '..fmt(r.elapsed)..'s | '..tostring(r.reason)..' | target '..fmt(r.target),'Samples '..r.samples..' | excluded '..(r.menu or 0)..' | unknown '..(r.unknown or 0),'FPS avg '..fmt(r.average)..' | min '..fmt(r.minimum),'Combat avg '..fmt(r.combatAvg)..' | min '..fmt(r.combatMin)..' | n '..r.combat,'FPS bands low/mid/near: '..bands(r.bands),'Combat bands: '..bands(r.combatBands),'Combat <=30 / >=55: '..tostring(r.combat30 or 'N/A')..' / '..tostring(r.combat55 or 'N/A'),'Low span '..fmt((r.longestLow or 0)/1000)..'s | transitions '..tostring(r.interruptions or 'N/A')},'\n'),table.concat({'BP resources | '..(r.baseline and 'Baseline' or 'Optimized'),'CPU raw avg '..fmt(r.cpuAvg)..' | peak '..fmt(r.peakCPU),'Memory MB start '..fmt(r.startMem)..' | peak '..fmt(r.peakMem),'Latency avg '..fmt(r.pingAvg)..' ms | >50ms '..r.slow..'/'..r.deltaN,'Levels L0/L1/L2/L3: '..table.concat(r.levels,' / '),'Peak clients '..(r.clientPeak or 0)..' | UI trim samples '..(r.uiSamples or 0),'UI hides / restores: '..tostring(r.uiActions or 'N/A')..' / '..tostring(r.uiRestores or 'N/A'),'FPS <=30 / >=55: '..tostring(r.low30 or 'N/A')..' / '..tostring(r.high55 or 'N/A'),'Graphics locked | CPU units unverified'},'\n')}
end
