-- Active setup HUD, isolated from the setup application pipeline.
local RMS=RobusMatrixschrank
local HUD={}
RMS.ActiveHUD=HUD
local W,H=460,110
local themes={
 {'Klassisch - Silber',{.72,.76,.82},{.035,.04,.05}},
 {'Elegant - Lila / Gold',{.88,.69,.32},{.13,.045,.19}},
 {'Minimal - Cyan',{.18,.85,.95},{.025,.075,.09}},
 {'Kompakt - Gold',{.95,.72,.28},{.07,.05,.025}},
 {'Kompakt - Blau',{.35,.65,1},{.025,.05,.13}},
 {'Kompakt - Schwarz / Weiss',{.95,.95,.95},{.035,.035,.035}},
 {'Ebenherz-Pakt',{.95,.25,.22},{.17,.025,.025}},
 {'Dolchsturz-Buendnis',{.48,.73,1},{.025,.065,.17}},
 {'Aldmeri-Dominion',{1,.79,.25},{.16,.11,.025}},
}
local keys={'food','equipment','skills','champion'}
local columns={skills=3,equipment=2,champion=4,food=1}
local names={skills='Fertigkeiten',equipment='Ausruestung',champion='Championpunkte',food='Bufffood'}
local lockArt, hudArt, brand, activeLabel, moveArea
local prefs,win,frame,title,context,caption,lock,resize,config,themeLabel,enableLabel,edit
local icons={}
local target,drag
local sizeLabel, divider, checkArt, characterId, history
local function clamp(v,a,b) return math.max(a,math.min(b,v)) end
local function control(parent,kind,x,y,w,h)
 local c=WINDOW_MANAGER:CreateControl(nil,parent,kind)
 c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y); c:SetDimensions(w,h); c:SetMouseEnabled(false); return c
end
local function label(parent,x,y,w,h,text,size)
 local c=control(parent,CT_LABEL,x,y,w,h)
 c:SetFont('$(BOLD_FONT)|'..(size or 16)..'|soft-shadow-thick')
 c:SetVerticalAlignment(TEXT_ALIGN_CENTER); c:SetText(text); if config and parent==config then c:SetDrawLayer(DL_OVERLAY); c:SetDrawLevel(402) end; return c
end
local function button(parent,x,y,w,h,text,fn)
 local b=control(parent,CT_BUTTON,x,y,w,h)
 b:SetMouseEnabled(true); b:SetEnabled(true)
 local art=control(b,CT_TEXTURE,0,0,w,h)
 art:SetTexture('RobusMatrixschrank/Textures/HUDSettings12Button'..(w<=40 and 'Small' or 'Wide')..'.dds')
 art:SetDrawLayer(DL_OVERLAY); art:SetDrawLevel(401)
 local c=label(b,0,0,w,h,text,w<=40 and 20 or 17); c:SetDrawLayer(DL_OVERLAY); c:SetDrawLevel(402); c:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
 b:SetHandler('OnClicked',fn)
 return c
end
local function place()
 local s=clamp(tonumber(prefs.scale) or 1,.65,2)
 s=math.min(s,GuiRoot:GetWidth()/W,GuiRoot:GetHeight()/H)
 prefs.scale=s
 prefs.x=clamp(tonumber(prefs.x) or 40,0,math.max(0,GuiRoot:GetWidth()-W*s))
 prefs.y=clamp(tonumber(prefs.y) or 180,0,math.max(0,GuiRoot:GetHeight()-H*s))
 win:SetScale(s); if sizeLabel then sizeLabel:SetText(string.format("%d %%",math.floor(s*100+.5))) end; win:ClearAnchors(); win:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,prefs.x,prefs.y)
end
local function anchor(c,x,y,w,h)
 c:ClearAnchors(); c:SetAnchor(TOPLEFT,win,TOPLEFT,x,y); c:SetDimensions(w,h)
end
local function style()
 local t=themes[prefs.theme] or themes[1]
 frame:SetHidden(true)
 local compact=prefs.theme>=4 and prefs.theme<=6
 local alliance=prefs.theme>=7
 W=compact and 480 or (alliance and 430 or 350)
 H=compact and 94 or 100
 win:SetDimensions(W,H)
 anchor(hudArt,0,0,W,H)
 anchor(moveArea,0,0,W-28,32)
 local bx=alliance and 90 or 12
 local cx=alliance and 205 or 124
 anchor(title,bx,23,108,25); anchor(brand,bx,48,108,25)
 anchor(divider,cx-7,17,1,65)
 divider:SetColor(t[2][1],t[2][2],t[2][3],1)
 anchor(activeLabel,cx,8,compact and 210 or W-cx-25,20)
 anchor(context,cx,29,compact and 210 or W-cx-25,35)
 anchor(caption,cx,65,compact and 165 or W-cx-25,20)
 title:SetColor(t[2][1],t[2][2],t[2][3],1)
 brand:SetColor(t[2][1],t[2][2],t[2][3],1)
 context:SetColor(t[2][1],t[2][2],t[2][3],1)
 for i,key in ipairs(keys) do
  anchor(icons[key].holder,340+(i-1)*28,25,25,28)
  icons[key].holder:SetHidden(not compact)
 end
 anchor(lockArt,W-25,8,18,18)
 anchor(resize,compact and 260 or W-22,H-19,16,16)
 win:SetMovable(not prefs.locked)
 lockArt:SetTexture('RobusMatrixschrank/Textures/HUDLock'..(prefs.locked and 'Closed' or 'Open')..'.dds'); hudArt:SetTexture('RobusMatrixschrank/Textures/HUDTheme'..prefs.theme..'.dds'); resize:SetHidden(prefs.locked); resize:SetColor(t[2][1],t[2][2],t[2][3],.65)
 caption:SetText(prefs.text or ''); themeLabel:SetText(t[1]); enableLabel:SetText(prefs.enabled and 'Aktiv' or 'Inaktiv'); checkArt:SetHidden(not prefs.enabled)
 win:SetHidden(not prefs.enabled); place()
end
local function stopDrag()
 if drag and drag.mode=='move' then
  win:StopMovingOrResizing()
  prefs.x=win:GetLeft(); prefs.y=win:GetTop()
 end
 drag=nil; EVENT_MANAGER:UnregisterForUpdate('RMS_HUD_Drag')
end
local function startDrag(mode)
 if prefs.locked then return end
 if mode=='move' then drag={mode='move'}; win:StartMoving(); return end
 local x,y=GetUIMousePosition(); drag={mode=mode,x=x,y=y,px=prefs.x,py=prefs.y,s=prefs.scale}
 EVENT_MANAGER:RegisterForUpdate('RMS_HUD_Drag',16,function()
  if not drag or (type(IsMouseButtonDown)=='function' and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT)) then stopDrag(); place(); return end
  local mx,my=GetUIMousePosition()
  if drag.mode=='move' then prefs.x=drag.px+mx-drag.x; prefs.y=drag.py+my-drag.y
  else prefs.scale=drag.s+((mx-drag.x)*W+(my-drag.y)*H)/(W*W+H*H) end
  prefs.scale=clamp(prefs.scale,.65,2); win:SetScale(prefs.scale)
  if sizeLabel then sizeLabel:SetText(string.format("%d %%",math.floor(prefs.scale*100+.5))) end
 end)
end
local function update()
 if not prefs.enabled or win:IsHidden() then return end
 local setup=target and target.setup
 context:SetText(target and (tostring(RMS.LocalizeRaidName(target.raid or ''))..' / '..(tostring(target.page or ''):gsub('^Seite (%d+)$', 'S%1'):gsub('^Page (%d+)$', 'S%1'))..'\n'..tostring(RMS.LocalizeRaidName(setup.name or ''))) or 'Kein Setup geladen')
 local snapshot=setup and RMS.CaptureCategoryStatus()
 for _,key in ipairs(keys) do
  local color={.48,.48,.48,1}
  if setup and RMS.UI.HasCategoryData(setup,key) then
   if RMS.isApplyingComplete or (RMS.isWaitingChampion and key == "champion") then color={1,.8,.15,1}
   elseif snapshot then color=RMS.IsSetupCategoryMatching(setup,key,snapshot) and RMS.CategoryStatusSettings.green or RMS.CategoryStatusSettings.red end
  end
  for _,part in ipairs(icons[key].parts) do part:SetColor(unpack(color)) end
 end
end
function HUD.OpenSettings()
 if not config then return end
 config:SetHidden(false); RMS.OpenSetupInput(); edit:SetText(prefs.text or ''); style()
end
local function copySaved(value)
 local kind=type(value)
 if kind=='table' then
  local result={}
  for k,v in pairs(value) do if type(k)=='string' or type(k)=='number' then result[k]=copySaved(v) end end
  return result
 elseif kind=='string' or kind=='number' or kind=='boolean' then return value end
end
local function create()
 characterId=tostring(GetCurrentCharacterId() or '')
 history=RMS.savedVariables.activeHUDHistory
 if type(history)~='table' then history={}; RMS.savedVariables.activeHUDHistory=history end
 if characterId~='' and characterId~='0' then
  local saved=history[characterId]
  if type(saved)=='table' and type(saved.setup)=='table' then target=saved end
 end
 prefs=RMS.savedVariables.activeHUD
 if type(prefs)~='table' then prefs={enabled=false,theme=1,scale=1,x=40,y=180,text='',locked=false}; RMS.savedVariables.activeHUD=prefs end
 prefs.theme=clamp(math.floor(tonumber(prefs.theme) or 1),1,#themes)
 win=WINDOW_MANAGER:CreateTopLevelWindow('RMSActiveSetupHUD'); win:SetDimensions(W,H); win:SetClampedToScreen(true); win:SetMouseEnabled(true)
 frame=control(win,CT_BACKDROP,0,0,W,H); frame:SetEdgeTexture(nil,1,1,2)
 hudArt=control(win,CT_TEXTURE,0,0,W,H)
 title=label(win,18,25,100,24,'Robus´',20)
 brand=label(win,18,48,100,24,'Matrixschrank',18)
 title:SetHorizontalAlignment(TEXT_ALIGN_CENTER); brand:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
 activeLabel=label(win,132,15,160,20,'Aktives Set',17)
 divider=control(win,CT_TEXTURE,120,17,1,65)
 moveArea=control(win,CT_CONTROL,0,0,430,58)
 moveArea:SetDrawLayer(DL_OVERLAY); moveArea:SetDrawLevel(130); moveArea:SetMouseEnabled(true)
 moveArea:SetHandler('OnMouseDown',function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then startDrag('move') end end)
 moveArea:SetHandler('OnMouseUp',stopDrag)
 lockArt=control(win,CT_TEXTURE,298,4,24,24); lockArt:SetDrawLayer(DL_OVERLAY); lockArt:SetDrawLevel(131); lockArt:SetMouseEnabled(true)
 lockArt:SetHandler('OnMouseUp',function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stopDrag(); prefs.locked=not prefs.locked; style() end end)
 context=label(win,10,28,310,35,'',15); context:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS); context:SetMouseEnabled(true); context:SetHandler('OnMouseEnter',function(self) RMS.UI.ShowTooltip(self,self:GetText()) end); context:SetHandler('OnMouseExit',function() RMS.UI.HideTooltip() end); caption=label(win,10,51,160,52,'',18); caption:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
 for i,key in ipairs(keys) do
  local holder=control(win,CT_CONTROL,174+(i-1)*35,61,32,34); holder:SetMouseEnabled(true)
  local entry={parts={},holder=holder}; icons[key]=entry
  local part=control(holder,CT_TEXTURE,1,1,23,26)
  part:SetTexture('RobusMatrixschrank/Textures/HUDStatus'..key..'.dds')
  entry.parts[1]=part
  holder:SetHandler('OnMouseEnter',function(self) RMS.UI.ShowTooltip(self,names[key]) end)
  holder:SetHandler('OnMouseExit',function() RMS.UI.HideTooltip() end)
 end
 resize=control(win,CT_TEXTURE,310,94,18,18); resize:SetTexture('RobusMatrixschrank/Textures/HUDResizeNeutral.dds'); resize:SetDrawLayer(DL_OVERLAY); resize:SetDrawLevel(500); resize:SetMouseEnabled(true)
 resize:SetHandler('OnMouseDown',function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then startDrag('resize') end end)
 resize:SetHandler('OnMouseUp',function() stopDrag(); place() end)
 
 config=WINDOW_MANAGER:CreateTopLevelWindow('RMSActiveHUDSettings'); config:SetDimensions(420,300); config:SetAnchor(CENTER,GuiRoot,CENTER,0,0); config:SetDrawTier(DT_HIGH); config:SetDrawLayer(DL_OVERLAY); config:SetDrawLevel(400); config:SetClampedToScreen(true); config:SetMouseEnabled(true)
 local base=control(config,CT_BACKDROP,8,8,404,284); base:SetCenterColor(.015,.035,.065,1); base:SetEdgeTexture(nil,1,1,2); base:SetEdgeColor(0,0,0,0)
 local bg=control(config,CT_TEXTURE,0,0,420,300); bg:SetDrawLayer(DL_OVERLAY); bg:SetDrawLevel(400); bg:SetTexture('RobusMatrixschrank/Textures/HUDSettings12Frame.dds')
 local line=control(config,CT_TEXTURE,24,44,372,1); line:SetColor(.32,.68,.9,1); line:SetDrawLayer(DL_OVERLAY); line:SetDrawLevel(401)
 local footer=control(config,CT_TEXTURE,24,240,372,1); footer:SetColor(.32,.68,.9,1); footer:SetDrawLayer(DL_OVERLAY); footer:SetDrawLevel(401)
 local gear=control(config,CT_TEXTURE,25,15,23,17); gear:SetTexture('RobusMatrixschrank/Textures/HDSettingsGear.dds'); gear:SetDrawLayer(DL_OVERLAY); gear:SetDrawLevel(402)
 local heading=label(config,54,9,310,35,'HUD Fenster',17); heading:SetDrawLayer(DL_OVERLAY); heading:SetDrawLevel(402)
 local configMove=control(config,CT_CONTROL,8,4,365,40)
 configMove:SetDrawLayer(DL_OVERLAY); configMove:SetDrawLevel(420); configMove:SetMouseEnabled(true)
 config:SetMovable(true); config:SetHandler('OnMoveStop',function(self) prefs.configX=self:GetLeft(); prefs.configY=self:GetTop() end)
 configMove:SetHandler('OnMouseDown',function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then config:StartMoving() end end)
 configMove:SetHandler('OnMouseUp',function() config:StopMovingOrResizing() end)
 button(config,376,12,30,30,'X',function() edit:LoseFocus(); config:SetHidden(true) end)
 enableLabel=button(config,170,53,225,30,'',function() prefs.enabled=not prefs.enabled; style(); update() end)
 checkArt=control(config,CT_TEXTURE,183,60,16,16); checkArt:SetTexture('RobusMatrixschrank/Textures/HDSettingsCheck.dds'); checkArt:SetDrawLayer(DL_OVERLAY); checkArt:SetDrawLevel(403); checkArt:SetColor(.2,1,.2,1)
 local dropdown, list
 themeLabel=button(config,145,91,250,30,'',function()
  list:SetHidden(not list:IsHidden())
 end)
 dropdown=themeLabel:GetParent(); themeLabel:SetDimensions(226,30); themeLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
 label(config,28,53,140,30,"HUD anzeigen",17)
 label(config,28,91,110,30,"Design",17)
 local arrow=control(config,CT_TEXTURE,375,99,14,14); arrow:SetTexture('RobusMatrixschrank/Textures/HDSettingsArrow.dds'); arrow:SetDrawLayer(DL_OVERLAY); arrow:SetDrawLevel(403)
 label(config,28,127,365,25,'Eigener Text:',17)
 local eb=control(config,CT_BACKDROP,28,153,367,30); eb:SetDrawLayer(DL_OVERLAY); eb:SetDrawLevel(410); eb:SetCenterColor(.02,.035,.05,1); eb:SetEdgeTexture(nil,1,1,1); eb:SetEdgeColor(.20,.48,.68,1)
 edit=control(eb,CT_EDITBOX,7,0,353,30); edit:SetDrawLayer(DL_OVERLAY); edit:SetDrawLevel(411); edit:SetFont('ZoFontGame'); edit:SetMaxInputChars(60); edit:SetMouseEnabled(true); edit:SetHandler('OnMouseDown',function(self) self:TakeFocus() end)
 edit:SetHandler('OnEscape',function(self) self:LoseFocus() end)
 label(config,28,194,100,30,'Größe:',17)
 button(config,145,194,36,30,'-',function() prefs.scale=prefs.scale-.05; place() end)
 sizeLabel=label(config,185,194,75,30,'',17); sizeLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
 button(config,264,194,36,30,'+',function() prefs.scale=prefs.scale+.05; place() end)
 button(config,115,252,190,30,'Speichern',function() prefs.text=edit:GetText(); edit:LoseFocus(); style(); config:SetHidden(true) end)
 list=control(config,CT_BACKDROP,145,121,250,225)
 list:SetCenterColor(.035,.055,.075,1); list:SetEdgeTexture(nil,1,1,2); list:SetEdgeColor(.20,.48,.68,1)
 list:SetDrawTier(DT_HIGH); list:SetDrawLayer(DL_OVERLAY); list:SetDrawLevel(600); list:SetMouseEnabled(true)
 for i,t in ipairs(themes) do
  local index=i
  local row=control(list,CT_BUTTON,0,(i-1)*25,250,25); row:SetMouseEnabled(true); row:SetEnabled(true); row:SetDrawLayer(DL_OVERLAY); row:SetDrawLevel(601)
  local bgRow=control(row,CT_BACKDROP,0,0,250,25); bgRow:SetCenterColor(.035,.055,.075,1); bgRow:SetEdgeTexture(nil,1,1,1); bgRow:SetEdgeColor(.16,.23,.29,1); bgRow:SetDrawLayer(DL_OVERLAY); bgRow:SetDrawLevel(602)
  local txt=label(row,8,0,234,25,t[1],16); txt:SetDrawLayer(DL_OVERLAY); txt:SetDrawLevel(603)
  row:SetHandler('OnClicked',function() prefs.theme=index; style(); list:SetHidden(true) end)
 end
 list:SetHidden(true)
 config:SetHandler('OnEffectivelyHidden',function() list:SetHidden(true); edit:LoseFocus(); RMS.ReleaseSetupInput() end)
 if prefs.configX and prefs.configY then config:ClearAnchors(); config:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,prefs.configX,prefs.configY) end
 win:SetHandler('OnMoveStop',function(self) prefs.x=self:GetLeft(); prefs.y=self:GetTop(); drag=nil end)
 config:SetHidden(true); style()
 EVENT_MANAGER:RegisterForUpdate('RMS_ActiveHUD_Status',750,function() if prefs.enabled then local ok,err=pcall(update); if not ok then HUD.lastError=tostring(err) end end end)
end
-- Called only after the existing complete-apply routine accepts a setup.
function HUD.Track(setup,raid,page)
 target={setup=setup,raid=raid,page=page and page.name}
 if history and characterId and characterId~='' and characterId~='0' then
  history[characterId]=copySaved(target)
 end
end
EVENT_MANAGER:RegisterForEvent('RMS_ActiveHUD_Load',EVENT_ADD_ON_LOADED,function(_,name)
 if name~=RMS.name then return end
 EVENT_MANAGER:UnregisterForEvent('RMS_ActiveHUD_Load',EVENT_ADD_ON_LOADED)
 if RMS.savedVariables then create() end
end)
SLASH_COMMANDS['/rmshud']=HUD.OpenSettings
