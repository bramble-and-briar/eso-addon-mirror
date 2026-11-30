-- Combat-only speech, scoped to the game's Lua narration manager.
-- No engine function replacements, accessibility setting changes or polling.
local N=TMEUI
local F={manager=nil,hooks={},ready=false,active=false,blocked=0}
N.combatNarration=F
local function requested()
 local c=N.saved
 return c and c.enabled==true and c.calloutsEnabled==true and c.calloutsNarrationOnly==true
end
local function invoke(fn,...)
 if type(fn)~='function' then return false end
 local ok,result=pcall(fn,...)
 return ok and result~=false
end
local function release(obj)
 if type(obj)=='table' and type(obj.ReleaseObject)=='function' then return invoke(obj.ReleaseObject,obj) end
 return false
end
local function discardNarration(value)
 -- The native manager owns these pooled objects until dispatch. Release them
 -- just as the native AddPendingNarration path does, rather than leak them.
 if type(value)~='table' then return end
 if type(value.ReleaseObject)=='function' then release(value);return end
 for _,obj in ipairs(value) do release(obj) end
end
local function blocking() return F.active and requested() end
local function blocked() F.blocked=F.blocked+1;return true end
local gates={
 SetQueuedNarration=function(_,params)
  if blocking() then if release(params) then return blocked() end end
 end,
 NarrateText=function(_,narration)
  if blocking() then discardNarration(narration);return blocked() end
 end,
 NarrateChatMessage=function()
  if blocking() then return blocked() end
 end,
}
local function install()
 local m=SCREEN_NARRATION_MANAGER
 if type(m)~='table' or type(ZO_PreHook)~='function' then F.ready=false;return false end
 if F.manager~=m then F.manager=m;F.hooks={};F.ready=false;F.active=false end
 for _,name in ipairs({'SetQueuedNarration','NarrateText','NarrateChatMessage'}) do
  if not F.hooks[name] and type(m[name])=='function' then
   local before=m[name]
   local gate=gates[name]
   local ok=pcall(ZO_PreHook,m,name,function(self,...)
    if self==F.manager then return gate(self,...) end
   end)
   if ok and m[name]~=before then F.hooks[name]=true end
  end
 end
 F.ready=F.hooks.SetQueuedNarration==true and F.hooks.NarrateText==true
 return F.ready
end
local function clearQueues()
 local m=F.manager
 if m then
  for _,name in ipairs({'NARRATION_TYPE_UI_SCREEN','NARRATION_TYPE_HUD','NARRATION_TYPE_ALERT'}) do
   local q=_G[name]
   if q~=nil then invoke(m.ClearQueuedNarration,m,q) end
  end
 end
 if not invoke(ClearAllNarrationQueues) then
  for _,name in ipairs({'NARRATION_TYPE_UI_SCREEN','NARRATION_TYPE_HUD','NARRATION_TYPE_ALERT','NARRATION_TYPE_CENTER_SCREEN_ANNOUNCEMENT','NARRATION_TYPE_TEXT_CHAT'}) do
   local q=_G[name];if q~=nil then invoke(ClearNarrationQueue,q) end
  end
 end
 invoke(ClearActiveNarration)
end
function N.refreshCombatNarration()
 local want=requested()==true
 if want and (not F.ready or F.manager~=SCREEN_NARRATION_MANAGER) then install() end
 local nextActive=want and F.ready
 if F.active~=nextActive then
  F.active=nextActive
  if F.active then clearQueues() end
 end
end
function N.screenNarrationEnabled()
 if type(IsScreenNarrationEnabled)=='function' then
  local ok,v=pcall(IsScreenNarrationEnabled);if ok and type(v)=='boolean' then return v end
 end
 if SETTING_TYPE_ACCESSIBILITY~=nil and ACCESSIBILITY_SETTING_SCREEN_NARRATION~=nil and type(GetSetting_Bool)=='function' then
  local ok,v=pcall(GetSetting_Bool,SETTING_TYPE_ACCESSIBILITY,ACCESSIBILITY_SETTING_SCREEN_NARRATION)
  if ok then return v==true end
 end
 return false
end
function N.speakCombatCallout(text)
 local c=N.saved
 if not c or not c.calloutsVoice or not N.screenNarrationEnabled() then return false end
 N.refreshCombatNarration()
 -- Never silently revert to a noisy reader if console hooks are unavailable.
 if c.calloutsNarrationOnly and not F.active then return false end
 local q=NARRATION_TYPE_ALERT or NARRATION_TYPE_UI_SCREEN
 if q==nil or type(AddPendingNarrationText)~='function' or type(RequestReadPendingNarrationTextToClient)~='function' then return false end
 if F.active then
  invoke(ClearNarrationQueue,q)
  invoke(ClearActiveNarration)
 end
 if not invoke(AddPendingNarrationText,text) then return false end
 return invoke(RequestReadPendingNarrationTextToClient,q)
end
function N.combatNarrationStatus()
 N.refreshCombatNarration()
 local mode=not requested() and 'OFF' or (F.active and 'ACTIVE' or 'UNAVAILABLE (tones only)')
 return 'Combat-only narration: '..mode..'; ESO screen narration: '..(N.screenNarrationEnabled() and 'ON' or 'OFF')..'; blocked Lua requests: '..F.blocked..(F.hooks.NarrateChatMessage and '' or '; chat filter unavailable')
end
