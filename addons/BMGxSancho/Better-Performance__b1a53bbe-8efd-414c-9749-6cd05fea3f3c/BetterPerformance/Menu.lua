local B=BetterPerformance
if type(B) ~= "table" then return end
function B:BuildMenu()
 local lib=LibHarvensAddonSettings
 if not lib then self.say('Settings library missing'); return end
 local panel=lib:AddAddon('Better Performance',{allowDefaults=false}); if not panel then return end
 local function check(label,key) panel:AddSetting({type=lib.ST_CHECKBOX,label=label,getFunction=function() return B.sv[key] end,setFunction=function(v) B.sv[key]=v==true; B:Refresh() end}) end
 local function button(label,fn) panel:AddSetting({type=lib.ST_BUTTON,label=label,buttonText='Run',clickHandler=function() local ok,err=pcall(fn); if not ok then B.action='Error: '..tostring(err); B:ShowReportPage('Action error',B.action) end end}) end
 local function slider(label,key)
  panel:AddSetting({type=lib.ST_SLIDER,label=label,min=0,max=100,step=1,unit='%',getFunction=function() return B.sv[key] end,setFunction=function(v) B.sv[key]=v; B:PositionHUD() end})
 end
 local function output(title,lines,page)
  local start=(page-1)*6+1; local last=math.min(#lines,start+5)
  if B.sv.chatReports then B.say(title..' ('..page..'/'..math.max(1,math.ceil(#lines/6))..')') end
  local text={} for i=start,last do text[#text+1]=lines[i]; if B.sv.chatReports then B.say(lines[i]) end end
  B:ShowReportPage(title..' '..page..'/'..math.max(1,math.ceil(#lines/6)),table.concat(text,'\n'))
 end
 local function reportLines() local lines={} for line in B:Report():gmatch('[^\n]+') do lines[#lines+1]=line end return lines end
 local pages={report=1,scan=1}
 local function show(kind,advance)
  local lines=kind=='report' and reportLines() or (B.scan or {'Run capability scan first'})
  local count=math.max(1,math.ceil(#lines/6)); pages[kind]=((pages[kind]-1+advance)%count)+1
  output(kind=='report' and 'Performance report' or 'Capability scan',lines,pages[kind])
 end
 check('Enable performance monitor','monitor'); check('Show live HUD','hud'); slider('HUD horizontal position','hudX'); slider('HUD vertical position','hudY'); button('Reset HUD position',function() B.sv.hudX=50; B.sv.hudY=5; B:PositionHUD() end); check('Adaptive cooperative optimization','adaptive'); check('Experimental quest tracker trim in combat','trimQuest'); check('Predictive 12-player combat optimization','predictive')
 panel:AddSetting({type=lib.ST_CHECKBOX,label='30 FPS target (Fidelity mode)',getFunction=function() return B.sv.target==30 end,setFunction=function(v) B.sv.target=v and 30 or 60; B.pending=nil end})
 button('Read-only capability scan',function() B:Scan(); pages.scan=1; show('scan',0) end)
 button('Current metrics / refresh report',function() B:Tick(); pages.report=1; show('report',0) end)
 button('Start optimized 30 minute trial',function() B:ShowReportPage('Trial',B:StartRecord(true) and 'Recording started. Close menu.' or 'Busy') end); button('Start baseline 30 minute trial',function() B:ShowReportPage('Baseline',B:StartRecord(true,true) and 'Recording started; optimization suspended.' or 'Busy') end); check('Copy reports to chat','chatReports'); button('Start FPS session',function() B.action=B:StartRecord() and 'Recording started' or 'Busy'; B:ShowReportPage('Session',B.action) end)
 button('Stop FPS session',function() B:StopRecord(); B.action='Session stopped'; B:ShowReportPage('Session',B.action) end)
 button('Disable all monitoring and optimization',function() B.sv.monitor=false; B.sv.hud=false; B.sv.adaptive=false; B:StopRecord(); B:Deactivate(); B:Refresh(); B.action='Disabled' end)
 button('Project 60 photo 1',function() B:ShowReportPage('Project 60 1/2',B:ProjectPages()[1]) end)
 button('Project 60 photo 2',function() B:ShowReportPage('Project 60 2/2',B:ProjectPages()[2]) end)
 button('View performance report',function() pages.report=1; show('report',0) end)
 button('Next performance report page',function() show('report',1) end)
 button('Previous performance report page',function() show('report',-1) end)
 button('Trial summary photo 1',function() B:ShowReportPage('Trial report 1/2',B:TrialPages()[1]) end)
 button('Trial summary photo 2',function() B:ShowReportPage('Trial report 2/2',B:TrialPages()[2]) end)
 button('Baseline photo 1',function() B:ShowReportPage('Baseline 1/2',B:TrialPages('baselineTrial')[1]) end); button('Baseline photo 2',function() B:ShowReportPage('Baseline 2/2',B:TrialPages('baselineTrial')[2]) end); button('Optimized photo 1',function() B:ShowReportPage('Optimized 1/2',B:TrialPages('optimizedTrial')[1]) end); button('Optimized photo 2',function() B:ShowReportPage('Optimized 2/2',B:TrialPages('optimizedTrial')[2]) end); button('View capability scan',function() pages.scan=1; show('scan',0) end)
 button('Next capability page',function() show('scan',1) end)
 button('Previous capability page',function() show('scan',-1) end)
end
