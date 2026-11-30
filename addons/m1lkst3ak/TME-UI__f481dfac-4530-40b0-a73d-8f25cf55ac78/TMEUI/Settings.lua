local N=TMEUI
local defaults={enabled=true,bars=true,resources=true,replaceAction=true,replaceResources=true,x=0,y=-100,scale=100,barX=0,barY=0,barScale=100,resourceX=0,resourceY=-160,resourceScale=100,moveSynergy=true,synergyX=0,synergyY=0,moveNativeBuffs=true,buffX=0,buffY=0,curvedResources=true,dimUnaffordable=true,resourceNumbers=true,resourcePulse=true,resourceSkinEthereal=false,arcDistance=330,arcY=0,awareness=true,low=20,alertX=0,alertY=415,alertScale=100,effectsEnabled=true,effectsSelfDebuffs=true,effectsSelfBuffs=false,effectsTargetDebuffs=true,effectsTargetBuffs=false,effectsOwnDebuffs=false,effectsPlayersOnly=false,effectsCombatOnly=false,effectsRadial=true,effectsLabels=false,effectsMaxIcons=8,effectsScale=85,effectsSelfX=0,effectsSelfY=-30,effectsTargetX=0,effectsTargetY=0,effectsFallback=false,effectsHeadHeight=260,calloutsEnabled=true,calloutsBurst=true,calloutsDefense=true,calloutsControl=true,calloutsTones=true,calloutsVoice=true,calloutsNarrationOnly=true,calloutsText=true,calloutsIncoming=true,calloutsCombatOnly=true,calloutsGap=2}
local panel,registered,index=nil,false,1
local TYPES={ST_SECTION="header",ST_CHECKBOX="checkbox",ST_SLIDER="slider",ST_BUTTON="button"}
local function refresh() if N.refreshCombatNarration then N.refreshCombatNarration() end;if N.updateInterface then N.updateInterface() end;if N.refreshEffects then N.refreshEffects() end end
local function buildOptions(lib)
 local c=N.saved;local opts={}
 local function add(t) opts[#opts+1]=t end
 local function heading(n) if lib.ST_SECTION then add({type=lib.ST_SECTION,label=n}) end end
 local function toggle(k,n) add({type=lib.ST_CHECKBOX,label=n,default=defaults[k],getFunction=function()return c[k] end,setFunction=function(v)c[k]=v==true;refresh() end}) end
 local function slider(k,n,lo,hi,step) add({type=lib.ST_SLIDER,label=n,min=lo,max=hi,step=step or 5,default=defaults[k],getFunction=function()return c[k]end,setFunction=function(v) if type(v)=='number' then c[k]=math.max(lo,math.min(hi,v));refresh() end end}) end
 local function button(n,f) if lib.ST_BUTTON then add({type=lib.ST_BUTTON,label=n,buttonText=n,clickHandler=f}) end end
 heading('General');toggle('enabled','Enable TME UI');button('Preview HUD for 20 seconds',function() N.previewUntil=(N.safe(GetFrameTimeSeconds) or 0)+20;refresh() end);button('End preview',function() N.previewUntil=nil;refresh() end);button('Restore default layout',function() for k,v in pairs(defaults) do c[k]=v end;N.previewUntil=nil;N.effectsPreviewUntil=nil;refresh() end)
 slider('x','Overall horizontal position',-1500,1500);slider('y','Overall vertical position',-1000,0);slider('scale','Overall scale (%)',50,200)
 heading('Action bars');toggle('bars','Dual action bars');toggle('replaceAction','Hide native action slots');toggle('dimUnaffordable','Dim unaffordable abilities');slider('barX','Action bars X',-1500,1500);slider('barY','Action bars Y',-1000,1000);slider('barScale','Action bar scale (%)',50,200)
 heading('Resource meters');toggle('resources','Custom resource meters');toggle('replaceResources','Hide native resource bars');toggle('curvedResources','Curved Magicka / Stamina');toggle('resourceSkinEthereal','Use ethereal resource skin');toggle('resourceNumbers','Show resource numbers');toggle('resourcePulse','Pulse low side resources');slider('resourceX','Resource meters X',-1500,1500);slider('resourceY','Resource meters Y',-1000,1000);slider('resourceScale','Resource meter scale (%)',50,200);slider('arcDistance','Side meter distance',150,900);slider('arcY','Side meter vertical position',-600,600)
 heading('Native prompts');toggle('moveNativeBuffs','Reposition native buff icons');slider('buffX','Native buffs X',-1500,1500);slider('buffY','Native buffs Y',-1000,1000);toggle('moveSynergy','Reposition synergy prompt');slider('synergyX','Synergy prompt X',-1500,1500);slider('synergyY','Synergy prompt Y',-1000,1000)
 heading('Combat alert HUD');toggle('awareness','Combat alerts');slider('low','Low resource threshold (%)',5,40,1);slider('alertX','Alert X',-1000,1000);slider('alertY','Alert Y',-700,700);slider('alertScale','Alert scale (%)',50,150)
 heading('Combat Effects');toggle('effectsEnabled','Enable Combat Effects');toggle('effectsSelfDebuffs','Show my debuffs');toggle('effectsSelfBuffs','Show my buffs');toggle('effectsTargetDebuffs','Show enemy debuffs');toggle('effectsTargetBuffs','Show enemy buffs');toggle('effectsOwnDebuffs','Enemy: only my applied debuffs');toggle('effectsPlayersOnly','Enemy players only');toggle('effectsCombatOnly','Only in combat');toggle('effectsRadial','Radial cooldown shading');toggle('effectsLabels','Show row labels');slider('effectsMaxIcons','Max icons per row',3,12,1);slider('effectsScale','Icon scale (%)',50,150,5);slider('effectsSelfX','My effects X',-1500,1500);slider('effectsSelfY','My effects Y (negative = higher)',-900,900);slider('effectsTargetX','Enemy effects X',-1500,1500);slider('effectsTargetY','Enemy effects Y (negative = higher)',-900,900);toggle('effectsFallback','Allow fixed near-reticle fallback if overhead unavailable');slider('effectsHeadHeight','Overhead height (cm)',100,400,10)
 heading('Cooldown Callouts');toggle('calloutsEnabled','Enable cooldown callouts');toggle('calloutsBurst','Offensive cooldowns');toggle('calloutsDefense','Defensive cooldowns');toggle('calloutsControl','Crowd control warnings');toggle('calloutsTones','Native warning sounds');toggle('calloutsVoice','Speak names when ESO narration is enabled');toggle('calloutsNarrationOnly','Combat-only narration (mute native UI speech)');toggle('calloutsText','Show ability name in combat alert HUD');toggle('calloutsIncoming','Warn on incoming PvP attacks');toggle('calloutsCombatOnly','Only while in combat');slider('calloutsGap','Minimum seconds between callouts',2,5,1);button('Play example callout',function() if N.previewCallout then N.previewCallout() end end)
 if N.addCameraSettings then N.addCameraSettings(lib,add,heading,button) end
 return opts
end
N.getSettingsOptions=function() return buildOptions(TYPES) end
N.settingsDefaults=defaults
N.refreshSettings=refresh
local lamPanelRegistered=false
local function registerLAM()
 local lam=LibAddonMenu2
 if not lam or type(lam.RegisterAddonPanel)~='function' or type(lam.RegisterOptionControls)~='function' then return false end
 local opts={}
 for _,o in ipairs(buildOptions(TYPES)) do
  local row={type=o.type,name=o.label,width='full'}
  if o.type=='checkbox' or o.type=='slider' then
   row.default=o.default;row.getFunc=o.getFunction;row.setFunc=o.setFunction
   if o.type=='slider' then row.min=o.min;row.max=o.max;row.step=o.step end
  elseif o.type=='button' then row.func=o.clickHandler end
  opts[#opts+1]=row
 end
 if not lamPanelRegistered then
  lam:RegisterAddonPanel('TMEUISettingsPanel',{type='panel',name='TME UI',displayName='TME UI',author='Trash Man Enterprises',version=N.version,registerForRefresh=true,registerForDefaults=true})
  lamPanelRegistered=true
 end
 lam:RegisterOptionControls('TMEUISettingsPanel',opts);N.settingsBackend='LibAddonMenu2';return true
end
local function register()
 if registered then return true end
 if not N.saved then return false end
 local ok,result=pcall(registerLAM)
 if ok and result then registered=true;return true end
 if not ok then N.settingsError=tostring(result) end
 local lib=LibHarvensAddonSettings
 if not lib or type(lib.AddAddon)~='function' then return false end
 local opts=buildOptions(lib)
 if not panel then panel=lib:AddAddon('TME UI',{allowDefaults=true,allowRefresh=true}) end
 if not panel or type(panel.AddSetting)~='function' then return false end
 while index<=#opts do panel:AddSetting(opts[index]);index=index+1 end
 N.settingsBackend='LibHarvensAddonSettings';registered=true;return true
end
local function tryRegister()
 local ok,res=pcall(register);if ok and res then return true end
 if not ok then N.settingsError=tostring(res) end;return false
end
local function registerWithRetry()
 if tryRegister() then return end
 local tries=0
 EVENT_MANAGER:UnregisterForUpdate('TMEUISettingsRetry')
 EVENT_MANAGER:RegisterForUpdate('TMEUISettingsRetry',1000,function() tries=tries+1;if tryRegister() or tries>=15 then EVENT_MANAGER:UnregisterForUpdate('TMEUISettingsRetry');if not registered and d then d('TME UI: native settings unavailable. Type /tmeui for the independent settings menu.') end end end)
end
EVENT_MANAGER:RegisterForEvent('TMEUIInit',EVENT_ADD_ON_LOADED,function(_,name)
 if name~=N.name then return end
 EVENT_MANAGER:UnregisterForEvent('TMEUIInit',EVENT_ADD_ON_LOADED)
 N.saved=ZO_SavedVars:NewAccountWide('TMEUISaved',1,nil,defaults)
 if not N.saved.alertPosition104 then
  if N.saved.alertX==0 and N.saved.alertY==-220 then N.saved.alertY=415 end
  N.saved.alertPosition104=true
 end
 if not N.saved.effectsOverhead109 then
  if N.saved.effectsSelfY==75 then N.saved.effectsSelfY=0 end
  if N.saved.effectsTargetY==-115 then N.saved.effectsTargetY=0 end
  if N.saved.effectsHeadHeight==220 then N.saved.effectsHeadHeight=260 end
  N.saved.effectsOverhead109=true
 end
 if not N.saved.effectsPosition110 then
  -- Only adjust the old untouched zero default. Preserve custom positions.
  if N.saved.effectsSelfY==0 then N.saved.effectsSelfY=-30 end
  N.saved.effectsPosition110=true
 end
 if N.registerSettingsSlash then N.registerSettingsSlash() end
 N.initInterface();N.initAlerts();N.initEffects();if N.initCallouts then N.initCallouts() end;if N.refreshCombatNarration then N.refreshCombatNarration() end
 -- Register on load as well as first activation, with duplicate protection.
 registerWithRetry()
end)
EVENT_MANAGER:RegisterForEvent('TMEUISettingsActivation',EVENT_PLAYER_ACTIVATED,function() if N.registerSettingsSlash then N.registerSettingsSlash() end;if N.refreshCombatNarration then N.refreshCombatNarration() end;registerWithRetry() end)
