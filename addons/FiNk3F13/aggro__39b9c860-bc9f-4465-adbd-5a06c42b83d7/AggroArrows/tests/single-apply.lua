local function setup(enabled,seed)
 local env={events={},updates={},controls={},markers={},settings={},hiddenWrites=0,textureWrites=0,messages={},requests=0}
 EVENT_ADD_ON_LOADED,EVENT_PLAYER_ACTIVATED=1,2
 MAP_PIN_TYPE_AGGRO,CT_TEXTURE,CENTER,DT_HIGH,CT_CONTROL,TOPLEFT,CT_LABEL=3,4,5,6,7,8,9
 GuiRoot={};SLASH_COMMANDS={}
 WINDOW_MANAGER={CreateControl=function(_,name,parent)
  assert(not env.controls[name],"No duplicate controls")
  local c={parent=parent}
  function c:SetHidden(v) self.hidden=v;env.hiddenWrites=env.hiddenWrites+1 end
  function c:SetTexture(v) self.texture=v;env.textureWrites=env.textureWrites+1 end
  function c:SetDimensions(w,h) self.width=w;self.height=h end
  function c:SetFont() end
  function c:SetText(text) self.text=text end
  function c:IsTextureLoaded()
   if self.texture and self.texture:find("EsoUI/",1,true) then return true end
   return self.loaded~=false and not (self.parent and self.parent.hidden)
  end
  function c:GetTextureFileDimensions() return self.pixelWidth or 64,self.pixelHeight or 64 end
  function c:SetAnchor() end
  function c:SetDrawTier() end
  function c:IsHidden() return self.hidden end
  env.controls[name]=c;return c
 end}
 EVENT_MANAGER={RegisterForEvent=function(_,name,event,f) env.events[event]=f end,
  UnregisterForEvent=function(_,name,event) env.events[event]=nil end,
  RegisterForUpdate=function(_,name,interval,f) assert(interval==15000 or interval==500,"Only bounded diagnosis/save timers are allowed");env.updates[name]=f end,
  UnregisterForUpdate=function(_,name) env.updates[name]=nil end}
 ZO_SavedVars={NewAccountWide=function(_,a,b,c,defaults) for key,value in pairs(seed or {}) do defaults[key]=value end;env.saved=defaults;if enabled==false then defaults.enabled=false end;return defaults end}
 LibHarvensAddonSettings={ST_LABEL=1,ST_CHECKBOX=2,ST_SLIDER=3,ST_BUTTON=4,
  AddAddon=function() return {AddSettings=function(_,settings) env.settings=settings end} end}
 function GetAddOnManager() return {GetNumAddOns=function() return 1 end,GetAddOnInfo=function() return "AggroArrows" end,
  GetAddOnRootDirectoryPath=function() return "user:/AggroArrows/" end,
  RequestAddOnSavedVariablesPrioritySave=function(_,name)
   assert(name=="AggroArrows");env.requests=env.requests+1
   if env.failSave then error("simulated unavailable save") end
   env.disk={enabled=env.saved.enabled,green=env.saved.green,size=env.saved.size}
  end} end
 function SetFloatingMarkerInfo(...) local a={...};assert(select("#",...)==6 and a[2]>0 and a[3]~="" and a[4]=="" and a[5]==false and a[6]==false);env.markers[#env.markers+1]=a end
 function d(text) env.messages[#env.messages+1]=text end
 SCENE_MANAGER={ShowBaseScene=function() end}
 assert(loadfile("AggroArrows.lua"))();env.events[EVENT_ADD_ON_LOADED](nil,"AggroArrows")
 return env
end
local env=setup(true)
assert(not next(env.updates) and not next(env.controls))
local activate=env.events[EVENT_PLAYER_ACTIVATED];activate()
assert(#env.markers==1 and not env.events[EVENT_PLAYER_ACTIVATED])
assert(env.markers[1][3]=="AggroArrows/arrow.dds" and env.markers[1][4]=="")
for i=1,10000 do activate() end
assert(#env.markers==1,"Exactly one renderer call per UI load")
for i=1,1000 do
 SLASH_COMMANDS["/aggroarrows"](i%2==0 and "native" or "green")
 SLASH_COMMANDS["/aggroarrows"](i%2==0 and "off" or "on")
 SLASH_COMMANDS["/aggroarrows"](tostring(16+i%20*4))
end
assert(#env.markers==1 and not next(env.controls) and env.updates.AggroArrowsSave,"Changes only queue one bounded save")
assert(env.requests==0,"Rapid changes are coalesced")
env.updates.AggroArrowsSave()
assert(env.requests==1 and not next(env.updates),"One save request and no remaining idle timer")
SLASH_COMMANDS["/aggroarrows"]("test")
assert(env.updates.AggroArrowsDiagnosis)
local reference=env.controls.AggroArrowsDiagnosis
local green,native=env.controls.AggroArrowsDiagnosisGreen,env.controls.AggroArrowsDiagnosisNative
assert(green.texture=="AggroArrows/arrow.dds" and native.texture:find("EsoUI/Art/FloatingMarkers/",1,true))
for i=1,100 do
 env.updates.AggroArrowsDiagnosis()
 assert(env.messages[#env.messages-1]:find("DATEI: ja, 64x64",1,true), "Read loaded state before hiding the parent")
 assert(not next(env.updates) and reference.hidden)
 SLASH_COMMANDS["/aggroarrows"]("diagnose")
end
assert(env.controls.AggroArrowsDiagnosis==reference and env.textureWrites==2,"Two stable texture controls, no new loads on repeated checks")
green.loaded=false;green.pixelWidth=16;green.pixelHeight=16
env.updates.AggroArrowsDiagnosis()
assert(not next(env.updates))
local result=env.messages[#env.messages-1]
assert(result:find("nein, 16x16",1,true) and result:find("ESO: ja, 64x64",1,true),"Report actual failed texture separately from native control")
SLASH_COMMANDS["/aggroarrows"]("test");SLASH_COMMANDS["/aggroarrows"]("off")
assert(not next(env.updates) and reference.hidden and #env.markers==1,"Diagnosis never changes world markers")
env=setup(false);env.events[EVENT_PLAYER_ACTIVATED]()
assert(#env.markers==0 and not next(env.updates),"Disabled addon never alters engine markers")
print("AggroArrows 0.1.9: single marker apply, repeated activation, 3000 setting changes, no idle timer, two stable diagnosis textures, actual failed-load report and cancellation passed")

-- Exercise real menu setters and a persisted OFF -> ON -> reload round trip.
env=setup(nil,{green=false})
local function setting(label)
 for _,item in ipairs(env.settings) do if item.label==label then return item end end
 error("Missing setting: "..label)
end
assert(setting("Eigene Pfeilgrafik verwenden").getFunction()==false)
setting("Eigene Pfeilgrafik verwenden").setFunction(true)
assert(setting("Eigene Pfeilgrafik verwenden").getFunction()==true and env.updates.AggroArrowsSave)
env.updates.AggroArrowsSave()
assert(env.requests==1 and env.disk.green==true)
local snapshot=env.disk
env=setup(nil,snapshot)
assert(setting("Eigene Pfeilgrafik verwenden").getFunction()==true)
env.events[EVENT_PLAYER_ACTIVATED]()
assert(env.markers[1][3]=="AggroArrows/arrow.dds","Reloaded saved ON selects the custom image")
SLASH_COMMANDS["/aggroarrows"]("status")
assert(env.requests==0 and not next(env.updates),"Status reads do not request writes")
setting("Eigene Pfeilgrafik verwenden").setFunction(false)
env.updates.AggroArrowsSave();snapshot=env.disk
env=setup(nil,snapshot)
assert(setting("Eigene Pfeilgrafik verwenden").getFunction()==false,"Explicit OFF is also retained")
setting("Eigene Pfeilgrafik verwenden").setFunction(true)
env.failSave=true
env.updates.AggroArrowsSave()
assert(not next(env.updates),"Failed priority requests do not create retry loops")
GetAddOnManager=function() return {} end
setting("Eigene Pfeilgrafik verwenden").setFunction(false)
env.updates.AggroArrowsSave()
assert(not next(env.updates),"Missing console API preserves the normal logout fallback")
print("Persistence: menu getter/setter, coalesced priority save, ON/OFF reload, status without writes, absent/erroring APIs and no retry loop passed")
