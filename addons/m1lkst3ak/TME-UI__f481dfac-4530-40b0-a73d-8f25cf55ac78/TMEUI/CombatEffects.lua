-- Combat Effects: read-only player / reticle target snapshots. Never modifies nameplates.
local N=TMEUI
local E={rows={},lastScan=-100,active=false}
N.combatEffects=E
local W=WINDOW_MANAGER
local MAX=12
local function safe(fn,...)
 if type(fn)~='function' then return nil end
 local ok,a,b,c,d=pcall(fn,...);if ok then return a,b,c,d end
end
local function number(v) return type(v)=='number' and v==v and math.abs(v)<1e10 end
local function clamp(v,lo,hi,default) return number(v) and math.max(lo,math.min(hi,v)) or default end
local function now() return safe(GetFrameTimeSeconds) or 0 end
local function hidden(c,v) if c and c._tmeHidden~=v then c:SetHidden(v);c._tmeHidden=v end end
local function text(c,v) if c._tmeText~=v then c:SetText(v);c._tmeText=v end end
local function label(p,size)
 local l=W:CreateControl(nil,p,CT_LABEL);l:SetFont('$(BOLD_FONT)|'..size..'|soft-shadow-thick');l:SetHorizontalAlignment(TEXT_ALIGN_CENTER);l:SetVerticalAlignment(TEXT_ALIGN_CENTER);l:SetDrawLayer(DL_OVERLAY);safe(l.SetDrawLevel,l,6);l:SetMouseEnabled(false);return l
end
local function buildIcon(row)
 local p=W:CreateControl(nil,row,CT_CONTROL);p:SetDimensions(48,48);p:SetMouseEnabled(false)
 local b=W:CreateControl(nil,p,CT_BACKDROP);b:SetAnchorFill(p);b:SetCenterColor(0,0,0,.9);b:SetEdgeTexture('',1,1,2);b:SetEdgeColor(1,.2,.25,1);b:SetDrawLayer(DL_BACKGROUND)
 local icon=W:CreateControl(nil,p,CT_TEXTURE);icon:SetAnchor(TOPLEFT,p,TOPLEFT,2,2);icon:SetAnchor(BOTTOMRIGHT,p,BOTTOMRIGHT,-2,-2);icon:SetDrawLayer(DL_CONTROLS);icon:SetMouseEnabled(false)
 local cd
 if CT_COOLDOWN and CD_TYPE_RADIAL and CD_TIME_TYPE_TIME_UNTIL then
  local ok,c=pcall(W.CreateControl,W,nil,p,CT_COOLDOWN)
  if ok and c then
   cd=c;cd:SetAnchorFill(icon);cd:SetDrawLayer(DL_OVERLAY);safe(cd.SetDrawLevel,cd,2);safe(cd.SetFillColor,cd,0,0,0,.64);safe(cd.SetColor,cd,0,0,0,.64);safe(cd.SetMouseEnabled,cd,false);hidden(cd,true)
  end
 end
 local timer=label(p,19);timer:SetDimensions(60,23);timer:SetAnchor(BOTTOM,p,TOP,0,1)
 local timerBG=W:CreateControl(nil,p,CT_BACKDROP);timerBG:SetAnchorFill(timer);timerBG:SetCenterColor(0,0,0,.76);timerBG:SetEdgeColor(0,0,0,0);timerBG:SetDrawLayer(DL_BACKGROUND)
 local stack=label(p,16);stack:SetDimensions(25,20);stack:SetAnchor(BOTTOMRIGHT,p,BOTTOMRIGHT,-2,-1);stack:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
 hidden(p,true);return {p=p,b=b,icon=icon,cd=cd,timer=timer,stack=stack}
end
local function buildRow(key)
 local r={slots={},effects={},name=''}
 r.root=W:CreateTopLevelWindow('TMEUIEffects'..key);r.root:SetDimensions(720,120);r.root:SetDrawTier(DT_HIGH);r.root:SetMouseEnabled(false)
 r.title=label(r.root,17);r.title:SetDimensions(550,24);r.title:SetAnchor(BOTTOM,r.root,BOTTOM,0,-2);r.title:SetColor(.94,.96,1,1)
 r.extra=label(r.root,17);r.extra:SetDimensions(50,26);r.extra:SetAnchor(CENTER,r.root,CENTER,0,8)
 for i=1,MAX do r.slots[i]=buildIcon(r.root) end
 hidden(r.root,true);return r
end
local function hideRow(r)
 if not r then return end
 hidden(r.root,true);r.effects={};r.name='';r.layout=nil
 for _,o in ipairs(r.slots) do hidden(o.p,true);if o.cd then hidden(o.cd,true) end;o.key=nil;o.cdKey=nil end
end
local function isTarget(c)
 if safe(DoesUnitExist,'reticleover')~=true or safe(IsUnitDead,'reticleover')==true then return false end
 if c.effectsPlayersOnly and safe(IsUnitPlayer,'reticleover')~=true then return false end
 local reaction=safe(GetUnitReaction,'reticleover')
 if UNIT_REACTION_HOSTILE~=nil and reaction==UNIT_REACTION_HOSTILE then return true end
 -- Some duel/PvP targets may be attackable with a different reaction.
 return safe(IsUnitAttackable,'reticleover')==true and not (UNIT_REACTION_FRIENDLY~=nil and reaction==UNIT_REACTION_FRIENDLY)
end
-- The eighth GetUnitBuffInfo result is the EFFECT type, not the deprecated seventh result.
-- pcall is used directly because Core.safe only preserves the first five returns.
function E.collect(tag,showBuffs,showDebuffs,t,ownOnly)
 local list={}
 local count=safe(GetNumBuffs,tag)
 if not number(count) or count<1 or type(GetUnitBuffInfo)~='function' then return list end
 for i=1,math.min(256,math.floor(count)) do
  local ok,name,beg,ending,slot,stacks,icon,_,effectType,_,_,id,_,castByPlayer=pcall(GetUnitBuffInfo,tag,i)
  local deb=BUFF_EFFECT_TYPE_DEBUFF~=nil and effectType==BUFF_EFFECT_TYPE_DEBUFF
  local buff=BUFF_EFFECT_TYPE_BUFF~=nil and effectType==BUFF_EFFECT_TYPE_BUFF
  if ok and ((deb and showDebuffs) or (buff and showBuffs)) and (not ownOnly or not deb or castByPlayer==true)
   and number(beg) and number(ending) and ending>beg and ending>t and type(icon)=='string' and icon~='' then
   list[#list+1]={name=tostring(name or ''),beg=beg,ending=ending,slot=slot,stacks=number(stacks) and stacks or 0,icon=icon,deb=deb,id=id,key=tostring(id)..':'..tostring(slot)..':'..icon..':'..tostring(beg)..':'..tostring(ending)}
  end
 end
 table.sort(list,function(a,b)
  if a.deb~=b.deb then return a.deb end
  if a.ending~=b.ending then return a.ending<b.ending end
  if a.key~=b.key then return a.key<b.key end
  return false
 end)
 return list
end
local function previewList(c,self,t)
 local out={};local buff=self and c.effectsSelfBuffs or (not self and c.effectsTargetBuffs)
 local deb=self and c.effectsSelfDebuffs or (not self and c.effectsTargetDebuffs)
 for i=1,4 do
  local isDeb=i<=3
  if (isDeb and deb) or (not isDeb and buff) then
   local icon=safe(GetSlotTexture,i+2) or ''
   if icon=='' then icon='/esoui/art/icons/icon_missing.dds' end
   local remaining=({11,2.9,14,8})[i]
   out[#out+1]={beg=t-8,ending=t+remaining,stacks=i==2 and 2 or 0,icon=icon,deb=isDeb,key='preview'..i}
  end
 end
 return out
end
-- World-space projection only when the public API supplies the unit position.
-- Native 3D nameplates are engine-owned, not Lua controls. No top HUD anchor.
local function cameraProbe()
 if E.cameraUnavailable then return end
 if E.camera then return E.camera end
 local ok,c=pcall(function()
  local q=W:CreateTopLevelWindow('TMEUIEffectsCameraProbe');q:SetDimensions(1,1);q:SetMouseEnabled(false);q:SetHidden(true);q:Create3DRenderSpace();return q
 end)
 if ok and c then E.camera=c;return c end
 E.cameraUnavailable=true
end
local function unitPosition(tag)
 local zone,x,y,z=safe(GetUnitWorldPosition,tag)
 if not (number(zone) and zone>0 and number(x) and number(y) and number(z)) or (x==0 and y==0 and z==0) then return end
 return zone,x,y,z
end
local function projectUnit(c,tag)
 if type(WorldPositionToGuiRender3DPosition)~='function' or type(Set3DRenderSpaceToCurrentCamera)~='function' then return end
 local zone,wx,wy,wz=unitPosition(tag);if not zone then return end
 if tag~='player' then
  local pz,px,py,pw=unitPosition('player')
  if not pz or zone~=pz then return end
  local d2=(wx-px)^2+(wy-py)^2+(wz-pw)^2
  -- Missing/aliased coordinates must not render the enemy over the player.
  if d2<1 or d2>10000^2 then return end
 end
 local q=cameraProbe();if not q then return end
 local ok,x,y=pcall(function()
  local gx,gy,gz=WorldPositionToGuiRender3DPosition(wx,wy+clamp(c.effectsHeadHeight,100,400,260),wz)
  if not (number(gx) and number(gy) and number(gz)) then return end
  Set3DRenderSpaceToCurrentCamera(q:GetName())
  local cx,cy,cz=q:Get3DRenderSpaceOrigin()
  local fx,fy,fz=q:Get3DRenderSpaceForward()
  local ux,uy,uz=q:Get3DRenderSpaceUp()
  local rx,ry,rz=q:Get3DRenderSpaceRight()
  if not (number(cx) and number(cy) and number(cz) and number(fx) and number(fy) and number(fz) and number(ux) and number(uy) and number(uz) and number(rx) and number(ry) and number(rz)) then return end
  local dx,dy,dz=gx-cx,gy-cy,gz-cz
  local depth=dx*fx+dy*fy+dz*fz
  if depth<.75 or depth>110 then return end
  local width,height=GuiRoot:GetDimensions();if not (number(width) and number(height)) or width<=0 or height<=0 then return end
  local fw,fh=safe(GetWorldDimensionsOfViewFrustumAtDepth,depth)
  local sx,sy
  if number(fw) and number(fh) and fw>0 and fh>0 then
   sx=(dx*rx+dy*ry+dz*rz)*width/fw;sy=-(dx*ux+dy*uy+dz*uz)*height/fh
  else
   local focal=height/(2*math.tan(math.rad(65)/2))
   sx=(dx*rx+dy*ry+dz*rz)*focal/depth;sy=-(dx*ux+dy*uy+dz*uz)*focal/depth
  end
  if not (number(sx) and number(sy)) or math.abs(sx)>width*.48 or math.abs(sy)>height*.48 then return end
  return sx,sy
 end)
 if not ok then return end
 return x,y
end
E.projectUnit=projectUnit
local function layout(r,n,c,self,preview)
 local scale=clamp(c.effectsScale,50,150,85)/100
 local x=clamp(self and c.effectsSelfX or c.effectsTargetX,-1500,1500,0)
 local y=clamp(self and c.effectsSelfY or c.effectsTargetY,-900,900,self and -30 or 0)
 local projected=false
 if not preview then
  local px,py=projectUnit(c,self and 'player' or 'reticleover')
  if px~=nil and py~=nil then x=x+px;y=y+py-40*scale;projected=true
  elseif not c.effectsFallback then r.layout=nil;return false
  else y=y+(self and 75 or -115) end
 else y=y+(self and 75 or -115) end
 -- Do not clamp a projected row into a misleading on-screen position.
 local w,h=GuiRoot:GetDimensions();local margin=math.max(85,n*27*scale+28)
 if projected and (math.abs(x)>w/2-margin or math.abs(y)>h/2-65) then r.layout=nil;return false end
 if not projected then x=clamp(x,-math.max(0,w/2-margin),math.max(0,w/2-margin),0);y=clamp(y,-math.max(0,h/2-65),math.max(0,h/2-65),0) end
 local key=table.concat({n,scale,math.floor(x+.5),math.floor(y+.5)},':')
 if r.layout~=key then
  r.layout=key;r.root:ClearAnchors();r.root:SetAnchor(CENTER,GuiRoot,CENTER,math.floor(x+.5),math.floor(y+.5));r.root:SetScale(scale)
  for i=1,n do local o=r.slots[i];o.p:ClearAnchors();o.p:SetAnchor(CENTER,r.root,CENTER,(i-(n+1)/2)*54,8) end
  r.extra:ClearAnchors();r.extra:SetAnchor(CENTER,r.root,CENTER,(n+1)*27+4,8)
 end
 r.projected=projected
 if self then E.selfProjected=projected else E.targetProjected=projected end
 return true
end
local function draw(r,c,self,t,preview)
 local list=r.effects;local cap=math.floor(clamp(c.effectsMaxIcons,3,MAX,8));local valid={}
 for _,e in ipairs(list) do if e.ending>t then valid[#valid+1]=e end end
 local n=math.min(cap,#valid)
 if n==0 then
  hidden(r.root,true);for _,o in ipairs(r.slots) do hidden(o.p,true);if o.cd then hidden(o.cd,true) end;o.key=nil;o.cdKey=nil end;return
 end
 if not layout(r,n,c,self,preview) then hidden(r.root,true);r.projected=false;return end
 text(r.title,preview and (self and 'PREVIEW - YOU' or 'PREVIEW - TARGET') or (self and 'YOU' or r.name))
 hidden(r.title,r.projected and not c.effectsLabels and not preview)
 local excess=#valid-n;hidden(r.extra,excess<=0);if excess>0 then text(r.extra,'+'..excess) end
 for i,o in ipairs(r.slots) do
  local e=valid[i];if i>n or not e then hidden(o.p,true);if o.cd then hidden(o.cd,true) end;o.key=nil;o.cdKey=nil
  else
   local rem=e.ending-t;local color=e.deb and {1,.20,.23} or {.25,1,.42}
   if o.key~=e.key then o.key=e.key;o.icon:SetTexture(e.icon);o.b:SetEdgeColor(color[1],color[2],color[3],1) end
   local str=rem<=3 and string.format('%.1f',math.max(.1,rem)) or tostring(math.ceil(rem))
   text(o.timer,str);if rem<=3 then o.timer:SetColor(1,.36,.22,1) elseif rem<=5 then o.timer:SetColor(1,.75,.26,1) else o.timer:SetColor(1,.98,.78,1) end
   text(o.stack,e.stacks>1 and tostring(e.stacks) or '')
   if o.cd then
    if c.effectsRadial and not o.cdFailed then
     local cdkey=e.key..':'..tostring(preview)
     if o.cdKey~=cdkey then
      local success=pcall(o.cd.StartCooldown,o.cd,math.max(1,math.floor(rem*1000+.5)),math.max(1,math.floor((e.ending-e.beg)*1000+.5)),CD_TYPE_RADIAL,CD_TIME_TYPE_TIME_UNTIL,false)
      if success then o.cdKey=cdkey else o.cdFailed=true end
     end
     hidden(o.cd,o.cdFailed==true)
    else hidden(o.cd,true);o.cdKey=nil end
   end
   hidden(o.p,false)
  end
 end
 hidden(r.root,false)
end
function E.hideAll() for _,r in pairs(E.rows) do hideRow(r) end;E.lastScan=-100;E.selfProjected=false end
local function tick()
 local c=N.saved;if not c or not E.active then return end
 local t=now();local preview=(N.effectsPreviewUntil or 0)>t
 if not c.enabled or not c.effectsEnabled or (not preview and (not N.gameplay() or (c.effectsCombatOnly and safe(IsUnitInCombat,'player')~=true) or safe(IsUnitDead,'player')==true)) then
  E.hideAll();return
 end
 local self,target=E.rows.self,E.rows.target
 local haveTarget=not preview and isTarget(c)
 if not haveTarget and not preview and (target.name~='' or #target.effects>0 or target.root._tmeHidden~=true) then hideRow(target) end
 local targetName=haveTarget and tostring(safe(GetUnitName,'reticleover') or '') or ''
 if target.name~=targetName and not preview then hideRow(target);E.lastScan=-100 end
 if preview~=E.preview then E.lastScan=-100;E.preview=preview end
 if t-E.lastScan>=.15 or t<E.lastScan then
  E.lastScan=t
  if preview then self.effects=previewList(c,true,t);target.effects=previewList(c,false,t)
  else
   self.effects=E.collect('player',c.effectsSelfBuffs,c.effectsSelfDebuffs,t,false)
   if haveTarget then target.effects=E.collect('reticleover',c.effectsTargetBuffs,c.effectsTargetDebuffs,t,c.effectsOwnDebuffs);target.name=targetName end
  end
 end
 draw(self,c,true,t,preview)
 if preview or haveTarget then draw(target,c,false,t,preview) end
end
function N.updateEffects()
 if not E.active then return end
 local ok,err=pcall(tick)
 if not ok then E.active=false;pcall(E.hideAll);EVENT_MANAGER:UnregisterForUpdate('TMEUIEffectsTick');if d then d('TME UI: Combat Effects disabled; other HUDs unaffected. '..tostring(err)) end end
end
function N.refreshEffects() E.lastScan=-100;N.updateEffects() end
function N.initEffects()
 local ok,err=pcall(function() E.rows.self=buildRow('Self');E.rows.target=buildRow('Target');E.active=true end)
 if not ok then pcall(E.hideAll);if d then d('TME UI: Combat Effects unavailable. '..tostring(err)) end;return end
 EVENT_MANAGER:RegisterForUpdate('TMEUIEffectsTick',100,N.updateEffects)
 if EVENT_RETICLE_TARGET_CHANGED then EVENT_MANAGER:RegisterForEvent('TMEUIEffectsTarget',EVENT_RETICLE_TARGET_CHANGED,function() hideRow(E.rows.target);E.lastScan=-100 end) end
 if EVENT_PLAYER_DEACTIVATED then EVENT_MANAGER:RegisterForEvent('TMEUIEffectsZone',EVENT_PLAYER_DEACTIVATED,function() N.effectsPreviewUntil=nil;E.hideAll() end) end
end
