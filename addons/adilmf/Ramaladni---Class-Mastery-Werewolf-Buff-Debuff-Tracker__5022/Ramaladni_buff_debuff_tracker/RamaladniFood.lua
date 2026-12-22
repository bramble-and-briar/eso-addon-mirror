-- Dynamic food/drink discovery. Original implementation; no static food ID list.
-- Reuses the main player scan; no EVENT_EFFECT_CHANGED listener or extra timer.
local M=RamaladniMastery
local F={}
M.Food=F
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local GetFrameTimeSeconds,GetGameTimeMilliseconds=GetFrameTimeSeconds,GetGameTimeMilliseconds
local GetAbilityNumDerivedStats,GetAbilityIcon=GetAbilityNumDerivedStats,GetAbilityIcon
local EVENT_INVENTORY_ITEM_USED=EVENT_INVENTORY_ITEM_USED
local EVENT_PLAYER_ACTIVATED=EVENT_PLAYER_ACTIVATED
local FOOD,DRINK=ITEM_SOUND_CATEGORY_FOOD,ITEM_SOUND_CATEGORY_DRINK
local CT_BACKDROP,CT_TEXTURE,CT_LABEL,CT_CONTROL=CT_BACKDROP,CT_TEXTURE,CT_LABEL,CT_CONTROL
local TOPLEFT,GuiRoot=TOPLEFT,GuiRoot
local DT_LOW,DL_CONTROLS=DT_LOW,DL_CONTROLS
local TEXT_ALIGN_CENTER,MOUSE_BUTTON_INDEX_LEFT=TEXT_ALIGN_CENTER,MOUSE_BUTTON_INDEX_LEFT
local math,string,pairs,type,tostring,tonumber=math,string,pairs,type,tostring,tonumber
local d=d
local sv,win,tex,timer,bg
local enabled,visible,registered=false,false,false
local current,previous={},{}
local pending,active,lastIcon,lastText,lastMode
local function IsValidTime(s,e,now)
  return type(s)=='number' and type(e)=='number' and e>now and e-s>600
end
local function ResetScan()
  current={};previous={};pending=nil;active=nil
  if win then win:SetHidden(true) end
end
local function OnUse(_,category)
  if not enabled then return end
  -- An overlapping use is ambiguous; discard the old correlation.
  if category~=FOOD and category~=DRINK then pending=nil;return end
  if pending and GetGameTimeMilliseconds()<pending.deadline then pending=nil;return end
  local baseline={}
  for id,info in pairs(previous) do baseline[id]={start=info.start,finish=info.finish} end
  pending={category=category,at=GetFrameTimeSeconds(),deadline=GetGameTimeMilliseconds()+2000,baseline=baseline,candidates={}}
end
local function OnActivated() ResetScan() end
local function Create()
  if win then return end
  win=WM:CreateTopLevelWindow('RamaladniFoodHUD')
  win:SetDimensions(72,56);win:SetClampedToScreen(true);win:SetMovable(true)
  win:SetDrawTier(DT_LOW);win:SetDrawLayer(DL_CONTROLS);win:SetDrawLevel(0)
  win:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,sv.foodPosition.x,sv.foodPosition.y)
  win:SetMouseEnabled(true);win:SetHidden(true)
  bg=WM:CreateControl(nil,win,CT_BACKDROP);bg:SetAnchorFill(win)
  bg:SetCenterTexture('/esoui/art/tooltips/UI-TooltipCenter.dds')
  bg:SetEdgeTexture('/esoui/art/tooltips/UI-Border.dds',128,16,16)
  bg:SetMouseEnabled(false)
  tex=WM:CreateControl(nil,win,CT_TEXTURE);tex:SetAnchor(TOPLEFT,win,TOPLEFT,11,3);tex:SetDimensions(50,50);tex:SetMouseEnabled(false)
  timer=WM:CreateControl(nil,win,CT_LABEL);timer:SetAnchor(TOPLEFT,win,TOPLEFT,1,34);timer:SetDimensions(70,21)
  timer:SetFont('$(BOLD_FONT)|16|soft-shadow-thick');timer:SetHorizontalAlignment(TEXT_ALIGN_CENTER);timer:SetMouseEnabled(false)
  -- Match the regular HUD's full-size mouse capture control. The children
  -- remain non-interactive, so the entire surface can be dragged in cursor mode.
  local drag=WM:CreateControl(nil,win,CT_CONTROL)
  drag:SetAnchorFill(win);drag:SetDrawLevel(10);drag:SetMouseEnabled(true)
  local moving=false
  local function Save(self)
    local x,y=self:GetLeft(),self:GetTop()
    if type(x)=='number' and type(y)=='number' then
      sv.foodPosition.x=math.floor(x+.5);sv.foodPosition.y=math.floor(y+.5)
    end
  end
  local function Start(self,button)
    if button==MOUSE_BUTTON_INDEX_LEFT and not moving then
      moving=true;win:StartMoving()
    end
  end
  local function Stop()
    if moving then
      moving=false;win:StopMovingOrResizing();Save(win)
    end
  end
  local function Finish(self,button)
    if button==MOUSE_BUTTON_INDEX_LEFT then Stop() end
  end
  drag:SetHandler('OnMouseDown',Start)
  drag:SetHandler('OnMouseUp',Finish)
  win:SetHandler('OnMouseDown',Start)
  win:SetHandler('OnMouseUp',Finish)
  win:SetHandler('OnMoveStop',function(self) moving=false;Save(self) end)
  win:SetHandler('OnHide',Stop)
end
function F.Init(profile)
  sv=profile
  if type(sv.foodCache)~='table' then sv.foodCache={} end
  if type(sv.foodPosition)~='table' then sv.foodPosition={x=430,y=390} end
  sv.foodPosition.x=tonumber(sv.foodPosition.x) or 430
  sv.foodPosition.y=tonumber(sv.foodPosition.y) or 390
  F.SetEnabled(sv.foodEnabled==true)
end
function F.SetEnabled(value)
  enabled=value==true;sv.foodEnabled=enabled;ResetScan()
  if enabled then
    Create()
    if not registered then
      EM:RegisterForEvent('RamaladniFood_Use',EVENT_INVENTORY_ITEM_USED,OnUse)
      EM:RegisterForEvent('RamaladniFood_Activate',EVENT_PLAYER_ACTIVATED,OnActivated)
      registered=true
    end
  elseif registered then
    EM:UnregisterForEvent('RamaladniFood_Use',EVENT_INVENTORY_ITEM_USED)
    EM:UnregisterForEvent('RamaladniFood_Activate',EVENT_PLAYER_ACTIVATED)
    registered=false
  end
  if win then win:SetHidden(not(enabled and visible and active~=nil and active.finish>GetFrameTimeSeconds())) end
end
function F.IsEnabled() return enabled end
function F.SetVisible(value)
  visible=value==true
  if win then win:SetHidden(not(enabled and visible and active~=nil and active.finish>GetFrameTimeSeconds())) end
end
function F.BeginScan() if enabled then for id in pairs(current) do current[id]=nil end end end
function F.Observe(id,name,start,finish,icon,removable)
  if not enabled or type(id)~='number' or id<=0 or not IsValidTime(start,finish,GetFrameTimeSeconds()) then return end
  -- Only candidates with an actual temporary stat modifier; this is a guard,
  -- not a universal native food classifier. Known learned IDs bypass it.
  if not sv.foodCache[id] and not (pending and removable==true and GetAbilityNumDerivedStats(id)>0) then return end
  local old=current[id]
  if not old or finish>old.finish then current[id]={id=id,start=start,finish=finish,icon=icon,name=name} end
end
local function Draw(now)
  if not win then return end
  if not active or active.finish<=now then
    win:SetHidden(true)
    return
  end
  local text,mode,icon
  do
    local left=math.max(0,math.ceil(active.finish-now))
    if left>=3600 then text=string.format('%d:%02d:%02d',math.floor(left/3600),math.floor(left/60)%60,left%60)
    else text=string.format('%d:%02d',math.floor(left/60),left%60) end
    mode=left<=60 and 'red' or (left<=300 and 'gold' or 'green')
    icon=active.icon
    if type(icon)~='string' or icon=='' then icon=GetAbilityIcon(active.id) end
  end
  if type(icon)~='string' or icon=='' then icon=nil end
  win:SetHidden(not (enabled and visible))
  tex:SetHidden(icon==nil)
  if icon and lastIcon~=icon then tex:SetTexture(icon);lastIcon=icon end
  if lastText~=text then timer:SetText(text);lastText=text end
  if lastMode~=mode then
    local r,g,b=.65,.65,.7
    if mode=='green' then r,g,b=.29,1,.45 elseif mode=='gold' then r,g,b=1,.78,.25 elseif mode=='red' then r,g,b=1,.25,.25 end
    timer:SetColor(r,g,b,1);bg:SetEdgeColor(r,g,b,1);tex:SetAlpha(1);lastMode=mode
  end
  if mode=='red' then bg:SetCenterColor(.45,.05,.05,.65+.25*math.sin(now*8))
  else bg:SetCenterColor(.07,.075,.11,.94) end
end
function F.EndScan(now)
  if not enabled then return end
  if pending then
    for id,info in pairs(current) do
      local before=pending.baseline[id]
      if info.start>=pending.at-.25 and (not before or info.start>before.start+.03 or info.finish>before.finish+.03) then
        pending.candidates[id]=true
      end
    end
    if GetGameTimeMilliseconds()>=pending.deadline then
      local candidate,n=nil,0
      for id in pairs(pending.candidates) do n=n+1;candidate=id end
      if n==1 and current[candidate] then
        sv.foodCache[candidate]=pending.category
        sv.foodLastId=candidate
        d(M.Locale.pick('Ramaladni — еда: ','Ramaladni Food: ')..(current[candidate].name or tostring(candidate))..' [ID '..candidate..']')
      elseif n~=1 then d(M.Locale.pick('Ramaladni — не удалось определить еду (','Ramaladni Food: discovery unresolved (')..n..M.Locale.pick(' вариантов).',' candidates).')) end
      pending=nil
    end
  end
  active=nil
  -- Prefer the last observed consumable; if no match, accept a unique known buff.
  local count=0
  for id,info in pairs(current) do
    if sv.foodCache[id] then count=count+1;active=info end
  end
  if count>1 then active=current[sv.foodLastId];if active and not sv.foodCache[active.id] then active=nil end end
  if active then sv.foodLastId=active.id end
  -- Keep only the last scan. Unknown initial food stays hidden until learned.
  previous,current=current,previous
  Draw(now)
end
function F.Debug()
  local n=0;for _ in pairs(sv.foodCache) do n=n+1 end
  d(M.Locale.pick('Ramaladni — еда: включено=','Ramaladni Food: enabled=')..tostring(enabled)..M.Locale.pick(' кэш=',' cache=')..n..M.Locale.pick(' активно=',' active=')..tostring(active and active.id)..M.Locale.pick(' ожидание=',' pending=')..tostring(pending~=nil))
  for id,category in pairs(sv.foodCache) do d('  '..id..M.Locale.pick(' категория=',' category=')..tostring(category)) end
end
