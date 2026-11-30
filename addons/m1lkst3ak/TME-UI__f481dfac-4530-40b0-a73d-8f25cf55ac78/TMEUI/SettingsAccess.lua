-- Independent console settings access. No private functions or library requirement.
local N=TMEUI
local M={category=1,selected=1,rows={},bound=false}
local SCENE='TMEUISettingsScene'
local function notice(msg) if type(d)=='function' then d('TME UI: '..tostring(msg)) end end
local function currentScene()
 local scene=SCENE_MANAGER and SCENE_MANAGER:GetCurrentScene()
 return scene and scene:GetName()
end
local function close()
 if currentScene()==SCENE and SCENE_MANAGER.HideCurrentScene then SCENE_MANAGER:HideCurrentScene() end
end
local function groups()
 local sections={};local group
 for _,o in ipairs(N.getSettingsOptions()) do
  if o.type=='header' then group={name=o.label,items={}};sections[#sections+1]=group
  elseif group then group.items[#group.items+1]=o end
 end
 return sections
end
local function safeValue(o)
 if not o.getFunction then return '' end
 local ok,v=pcall(o.getFunction)
 if not ok then return 'Unavailable' end
 if type(v)=='boolean' then return v and 'ON' or 'OFF' end
 return tostring(v)
end
local function render()
 local g=M.sections[M.category];if not g then return end
 local n=#g.items;M.selected=math.max(1,math.min(n,M.selected))
 M.heading:SetText('TME UI  |  '..g.name..'  ('..M.category..'/'..#M.sections..')')
 local start=math.max(1,math.min(M.selected-3,n-7));M.sub:SetText('Setting '..M.selected..' of '..n..'    |    Negative Y moves icons higher')
 for i,row in ipairs(M.rows) do
  local idx=start+i-1;local o=g.items[idx]
  row.bg:SetHidden(not o);row.label:SetHidden(not o);row.value:SetHidden(not o)
  if o then
   row.bg:SetCenterColor(.10,.18,.25,idx==M.selected and .95 or .35)
   row.bg:SetEdgeColor(.29,.61,.90,idx==M.selected and 1 or .12)
   row.label:SetText(o.label);row.value:SetText(o.type=='button' and 'SELECT' or safeValue(o))
  end
 end
end
local function change(delta,reset)
 local o=M.sections[M.category].items[M.selected];if not o then return end
 local ok,err=pcall(function()
  if o.type=='button' then if delta>0 and not reset then o.clickHandler() end
  elseif reset then if o.default~=nil then o.setFunction(o.default) end
  elseif o.type=='checkbox' then o.setFunction(not o.getFunction())
  elseif o.type=='slider' then local v=tonumber(o.getFunction()) or o.default or o.min;o.setFunction(math.max(o.min,math.min(o.max,v+delta*(o.step or 5)))) end
 end)
 if not ok then notice(err) end;render()
end
local function nextItem(delta) local n=#M.sections[M.category].items;M.selected=((M.selected-1+delta)%n)+1;render() end
local function nextSection(delta) M.category=((M.category-1+delta)%#M.sections)+1;M.selected=1;render() end
local function label(parent,size,w,h,x,y,align)
 local l=WINDOW_MANAGER:CreateControl(nil,parent,CT_LABEL);l:SetFont('$(BOLD_FONT)|'..size..'|soft-shadow-thick');l:SetDimensions(w,h);l:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y);l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT);l:SetVerticalAlignment(TEXT_ALIGN_CENTER);l:SetColor(.94,.96,1,1);l:SetMouseEnabled(false);return l
end
local function unbind()
 if M.bound then M.bound=false;pcall(KEYBIND_STRIP.RemoveKeybindButtonGroup,KEYBIND_STRIP,M.keys) end
 if M.root then M.root:SetHidden(true) end
end
local function setup()
 if M.scene then return true end
 if not (ZO_Scene and SCENE_MANAGER and KEYBIND_STRIP and FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW) then return false end
 M.root=WINDOW_MANAGER:CreateTopLevelWindow('TMEUIIndependentSettings');M.root:SetDimensions(920,595);M.root:SetAnchor(CENTER,GuiRoot,CENTER,0,-25);M.root:SetDrawTier(DT_HIGH);M.root:SetMouseEnabled(false);M.root:SetHidden(true)
 local bg=WINDOW_MANAGER:CreateControl(nil,M.root,CT_BACKDROP);bg:SetAnchorFill(M.root);bg:SetCenterColor(.025,.035,.055,.97);bg:SetEdgeTexture('',1,1,2);bg:SetEdgeColor(.29,.61,.90,1)
 M.heading=label(M.root,31,875,55,22,8);M.sub=label(M.root,19,875,36,22,64)
 for i=1,8 do
  local y=100+(i-1)*50
  local row={};row.bg=WINDOW_MANAGER:CreateControl(nil,M.root,CT_BACKDROP);row.bg:SetDimensions(876,46);row.bg:SetAnchor(TOPLEFT,M.root,TOPLEFT,22,y);row.bg:SetEdgeTexture('',1,1,1)
  row.label=label(M.root,21,670,46,35,y);row.value=label(M.root,21,150,46,725,y,TEXT_ALIGN_RIGHT);M.rows[i]=row
 end
 local help=label(M.root,18,875,73,22,509);help:SetText('L1 / R1  Select setting    L2 / R2  Change section\nX  Increase / toggle    Square  Decrease    Triangle  Reset setting    Circle  Close')
 M.keys={alignment=KEYBIND_STRIP_ALIGN_LEFT}
 local function key(binding,name,callback) M.keys[#M.keys+1]={keybind=binding,name=name,callback=function() if currentScene()==SCENE then callback() end end} end
 key('UI_SHORTCUT_LEFT_SHOULDER','Previous',function()nextItem(-1)end)
 key('UI_SHORTCUT_RIGHT_SHOULDER','Next',function()nextItem(1)end)
 key('UI_SHORTCUT_LEFT_TRIGGER','Previous section',function()nextSection(-1)end)
 key('UI_SHORTCUT_RIGHT_TRIGGER','Next section',function()nextSection(1)end)
 key('UI_SHORTCUT_PRIMARY','Increase / toggle',function()change(1,false)end)
 key('UI_SHORTCUT_SECONDARY','Decrease',function()change(-1,false)end)
 key('UI_SHORTCUT_TERTIARY','Reset',function()change(1,true)end)
 key('UI_SHORTCUT_NEGATIVE','Close',close)
 M.scene=ZO_Scene:New(SCENE,SCENE_MANAGER)
 M.scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
 if M.scene.SetInputPreferredMode and INPUT_PREFERRED_MODE_ALWAYS_GAMEPAD then M.scene:SetInputPreferredMode(INPUT_PREFERRED_MODE_ALWAYS_GAMEPAD) end
 M.scene:RegisterCallback('StateChange',function(_,state)
  if state==SCENE_SHOWING then
   local ok,err=pcall(render);if ok then M.root:SetHidden(false) else notice(err);M.root:SetHidden(true) end
  elseif state==SCENE_SHOWN then
   if not M.bound then
    local ok,err=pcall(KEYBIND_STRIP.AddKeybindButtonGroup,KEYBIND_STRIP,M.keys)
    if ok then M.bound=true else notice('Settings controller unavailable. Use /tmeui help. '..tostring(err));unbind();close() end
   end
  elseif state==SCENE_HIDING or state==SCENE_HIDDEN then unbind() end
 end)
 return true
end
function N.openSettings()
 if not N.saved then notice('Still loading. Try again shortly.');return end
 if currentScene()==SCENE then close();return end
 local function open()
  local ok,result=pcall(function()
   M.sections=groups();M.category=1;M.selected=1
   -- Open Combat Effects first, directly on the height setting.
   for i,g in ipairs(M.sections) do if g.name=='Combat Effects' then M.category=i;for j,o in ipairs(g.items) do if o.label:find('My effects Y',1,true)==1 then M.selected=j;break end end;break end end
   if not setup() then return false end
   SCENE_MANAGER:Show(SCENE);return true
  end)
  if not ok or not result then notice('Settings window unavailable; use /tmeui help for direct controls. '..(not ok and tostring(result) or '')) end
 end
 if type(zo_callLater)=='function' then zo_callLater(open,150) else open() end
end
local nums={x={'effectsSelfX',-1500,1500},y={'effectsSelfY',-900,900},targetx={'effectsTargetX',-1500,1500},targety={'effectsTargetY',-900,900},scale={'effectsScale',50,150},height={'effectsHeadHeight',100,400},icons={'effectsMaxIcons',3,12}}
local toggles={callouts='calloutsEnabled',voice='calloutsVoice',narrationonly='calloutsNarrationOnly',tones='calloutsTones',burst='calloutsBurst',defense='calloutsDefense',control='calloutsControl',callouttext='calloutsText',effects='effectsEnabled',selfbuffs='effectsSelfBuffs',selfdebuffs='effectsSelfDebuffs',targetbuffs='effectsTargetBuffs',targetdebuffs='effectsTargetDebuffs',radial='effectsRadial',fallback='effectsFallback'}
local function help()
 notice('/tmeui opens settings. /tmeui up [amount] or down [amount]; /tmeui y -50 sets my Y; /tmeui targety -30 sets enemy Y. Negative Y = higher.')
 notice('/tmeui x, y, targetx, targety, scale, height, icons [number]; /tmeui selfbuffs, selfdebuffs, targetbuffs, targetdebuffs, effects, radial, fallback [on/off]; /tmeui status; /tmeui resetpos.')
end
local function command(arg)
 if not N.saved then notice('Still loading.');return end
 local c=N.saved;local a,b=tostring(arg or ''):lower():match('^%s*(%S*)%s*(.-)%s*$')
 if a=='' or a=='settings' then N.openSettings();return end
 if a=='help' then help();notice('/tmeui callouts, voice, narrationonly, tones, burst, defense, control, callouttext [on/off]; /tmeui calloutpreview; /tmeui narrationstatus');return end
 if a=='narrationstatus' then if N.combatNarrationStatus then notice(N.combatNarrationStatus()) end;return end
 if a=='calloutpreview' then if N.previewCallout then N.previewCallout() end;return end
 if a=='status' then notice('My X/Y '..c.effectsSelfX..' / '..c.effectsSelfY..'; enemy X/Y '..c.effectsTargetX..' / '..c.effectsTargetY..'; icon scale '..c.effectsScale..'%. Native menu: '..(N.settingsBackend or 'not registered'));return end
 if a=='up' or a=='down' then
  local n=b=='' and 20 or tonumber(b);if not n or n~=n or n<0 or n>1800 then help();return end
  c.effectsSelfY=math.max(-900,math.min(900,(tonumber(c.effectsSelfY) or -30)+(a=='up' and -n or n)));notice('My effects Y = '..c.effectsSelfY)
 elseif nums[a] then
  local q=nums[a];local v=tonumber(b);if not v or v~=v or math.abs(v)==math.huge then notice(a..' = '..tostring(c[q[1]])..'. Enter a number from '..q[2]..' to '..q[3]..'.');return end
  c[q[1]]=math.max(q[2],math.min(q[3],math.floor(v+.5)));notice(a..' = '..c[q[1]])
 elseif toggles[a] then
  if b~='' and b~='on' and b~='off' then help();return end
  local k=toggles[a];if b=='' then c[k]=not c[k] else c[k]=b=='on' end;if N.refreshCombatNarration then N.refreshCombatNarration() end;notice(a..' = '..(c[k] and 'ON' or 'OFF'))
 elseif a=='resetpos' then
  for _,k in ipairs({'effectsSelfX','effectsSelfY','effectsTargetX','effectsTargetY','effectsHeadHeight'}) do c[k]=N.settingsDefaults[k] end;notice('Effect positions reset.')
 else help();return end
 N.refreshSettings()
end
function N.registerSettingsSlash()
 if type(SLASH_COMMANDS)=='table' then SLASH_COMMANDS['/tmeui']=command end
end
N.registerSettingsSlash()
