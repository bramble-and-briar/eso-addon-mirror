-- Group Feeding Frenzy: read-only, exact native ID and group-tag filters.
local M=RamaladniMastery
local G={};M.GroupFrenzy=G
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local GetGroupSize,GetGroupUnitTagByIndex=GetGroupSize,GetGroupUnitTagByIndex
local IsUnitGrouped,DoesUnitExist,IsUnitOnline=IsUnitGrouped,DoesUnitExist,IsUnitOnline
local AreUnitsEqual,GetUnitDisplayName,GetUnitName=AreUnitsEqual,GetUnitDisplayName,GetUnitName
local GetNumBuffs,GetUnitBuffInfo=GetNumBuffs,GetUnitBuffInfo
local IsUnitInGroupSupportRange=IsUnitInGroupSupportRange
local EVENT_EFFECT_CHANGED=EVENT_EFFECT_CHANGED
local REGISTER_FILTER_ABILITY_ID,REGISTER_FILTER_UNIT_TAG_PREFIX=REGISTER_FILTER_ABILITY_ID,REGISTER_FILTER_UNIT_TAG_PREFIX
local EFFECT_RESULT_FADED=EFFECT_RESULT_FADED
local CT_BACKDROP,CT_TEXTURE,CT_LABEL,CT_CONTROL=CT_BACKDROP,CT_TEXTURE,CT_LABEL,CT_CONTROL
local TOPLEFT,GuiRoot=TOPLEFT,GuiRoot
local DT_LOW,DL_CONTROLS=DT_LOW,DL_CONTROLS
local TEXT_ALIGN_RIGHT,MOUSE_BUTTON_INDEX_LEFT=TEXT_ALIGN_RIGHT,MOUSE_BUTTON_INDEX_LEFT
local math,string,pairs,type=math,string,pairs,type
local ID=131353
local sv,win,header,summary
local rows,records={},{}
local active=false
local nextScan=0
local reconcile=M.NewEventSet()
local function Name(tag)
  local name=GetUnitDisplayName(tag)
  if not name or name=='' then name=GetUnitName(tag) end
  return name or ''
end
local function OnEffect(_,change,_,_,tag,_,finish)
  if not active then return end
  local r=records[tag]
  if not r or r.name~=Name(tag) then return end
  if change==EFFECT_RESULT_FADED then r.finish=0;r.known=true
  elseif type(finish)=='number' and finish>0 then r.finish=finish;r.known=true end
end
local function MakeLabel(parent,x,y,w,h,font)
  local c=WM:CreateControl(nil,parent,CT_LABEL);c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y);c:SetDimensions(w,h);c:SetFont(font);c:SetMouseEnabled(false);return c
end
local function Make()
  if win then return end
  win=WM:CreateTopLevelWindow('RamaladniGroupFrenzyHUD');win:SetDimensions(270,294)
  win:SetClampedToScreen(true);win:SetMovable(true);win:SetMouseEnabled(true);win:SetHidden(true)
  win:SetDrawTier(DT_LOW);win:SetDrawLayer(DL_CONTROLS);win:SetDrawLevel(0)
  win:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,sv.groupFrenzyPosition.x,sv.groupFrenzyPosition.y)
  local bg=WM:CreateControl(nil,win,CT_BACKDROP);bg:SetAnchorFill(win)
  bg:SetCenterTexture('/esoui/art/tooltips/UI-TooltipCenter.dds');bg:SetEdgeTexture('/esoui/art/tooltips/UI-Border.dds',128,16,16)
  bg:SetCenterColor(.07,.075,.11,.94);bg:SetEdgeColor(.45,.45,.55,1);bg:SetMouseEnabled(false)
  header=MakeLabel(win,9,3,190,25,'$(BOLD_FONT)|15|soft-shadow-thin');header:SetText(M.Locale.pick('Безумный пир','Feeding Frenzy'));header:SetColor(.84,.70,.42,1)
  summary=MakeLabel(win,195,3,65,25,'$(BOLD_FONT)|15|soft-shadow-thin');summary:SetHorizontalAlignment(TEXT_ALIGN_RIGHT);summary:SetColor(.29,1,.45,1)
  for i=1,12 do
    local y=34+(i-1)*21
    local root=WM:CreateControl(nil,win,CT_BACKDROP);root:SetAnchor(TOPLEFT,win,TOPLEFT,8,y);root:SetDimensions(254,18)
    root:SetCenterTexture('/esoui/art/tooltips/UI-TooltipCenter.dds');root:SetCenterColor(.16,.17,.20,.85);root:SetEdgeColor(0,0,0,0);root:SetMouseEnabled(false)
    local bar=WM:CreateControl(nil,root,CT_BACKDROP);bar:SetAnchor(TOPLEFT,root,TOPLEFT,0,0);bar:SetDimensions(1,18);bar:SetCenterTexture('/esoui/art/tooltips/UI-TooltipCenter.dds');bar:SetEdgeColor(0,0,0,0);bar:SetMouseEnabled(false)
    local name=MakeLabel(root,4,0,200,18,'$(MEDIUM_FONT)|12|soft-shadow-thin')
    local timer=MakeLabel(root,205,0,44,18,'$(BOLD_FONT)|12|soft-shadow-thin');timer:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    rows[i]={root=root,bar=bar,name=name,timer=timer}
  end
  -- Match the regular HUD's full-size mouse capture control. The children
  -- remain non-interactive, so the entire surface can be dragged in cursor mode.
  local drag=WM:CreateControl(nil,win,CT_CONTROL)
  drag:SetAnchorFill(win);drag:SetDrawLevel(10);drag:SetMouseEnabled(true)
  local moving=false
  local function Save(self)
    local x,y=self:GetLeft(),self:GetTop()
    if type(x)=='number' and type(y)=='number' then
      sv.groupFrenzyPosition.x=math.floor(x+.5);sv.groupFrenzyPosition.y=math.floor(y+.5)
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
function G.Init(profile)
  sv=profile
  if type(sv.groupFrenzyPosition)~='table' then sv.groupFrenzyPosition={x=680,y=350} end
  sv.groupFrenzyPosition.x=tonumber(sv.groupFrenzyPosition.x) or 680;sv.groupFrenzyPosition.y=tonumber(sv.groupFrenzyPosition.y) or 350
end
local function Scan(tag,r,now)
  local own=AreUnitsEqual(tag,'player')
  if not DoesUnitExist(tag) or (IsUnitOnline and not IsUnitOnline(tag)) or (not own and IsUnitInGroupSupportRange and not IsUnitInGroupSupportRange(tag)) then r.finish=0;r.known=false;return end
  local scanTag=own and 'player' or tag
  local n=GetNumBuffs(scanTag) or 0
  for i=1,n do
    local _,_,finish,_,_,_,_,_,_,_,id=GetUnitBuffInfo(scanTag,i)
    if id==ID and type(finish)=='number' and finish>now then r.finish=finish;r.known=true;return end
  end
  -- Empty group scan is not proof that the buff is absent.
  if own or n>0 then r.finish=0;r.known=true
  elseif not r.known or r.finish<=now then r.finish=0;r.known=false end
end
function G.Tick(now,show,form)
  local wanted=form==true and IsUnitGrouped('player')==true and (GetGroupSize() or 0)>0
  if wanted~=active then
    active=wanted;records={};nextScan=0
    reconcile(function(Add)
      if active then Add('RamaladniGroupFrenzy_Effect',EVENT_EFFECT_CHANGED,OnEffect,REGISTER_FILTER_ABILITY_ID,ID,REGISTER_FILTER_UNIT_TAG_PREFIX,'group') end
    end)
  end
  if not active then if win then win:SetHidden(true) end;return end
  Make();win:SetHidden(not show)
  local n=math.min(12,GetGroupSize() or 0)
  local scan=now>=nextScan; if scan then nextScan=now+2 end
  local count=0;local seen={}
  for i=1,12 do
    local row=rows[i];local tag=i<=n and GetGroupUnitTagByIndex(i) or nil
    if tag and tag~='' then
      row.root:SetHidden(false);seen[tag]=true
      local name=Name(tag);local r=records[tag]
      if not r or r.name~=name then r={name=name,finish=0,known=false};records[tag]=r;Scan(tag,r,now)
      elseif scan then Scan(tag,r,now) end
      local left=math.max(0,r.finish-now)
      if left>0 then count=count+1 end
      row.name:SetText(name~='' and name or tag)
      row.name:SetColor(.93,.92,.88,1)
      row.bar:SetHidden(left<=0);row.bar:SetWidth(math.max(1,254*math.min(1,left/30)))
      if left>5 then row.bar:SetCenterColor(.14,.55,.23,.65);row.timer:SetColor(.65,1,.7,1)
      elseif left>0 then row.bar:SetCenterColor(.68,.52,.18,.65);row.timer:SetColor(1,.84,.4,1)
      elseif r.known then row.timer:SetColor(.94,.3,.3,1) else row.timer:SetColor(.6,.6,.65,1) end
      row.timer:SetText(left>0 and string.format('%.1f',left) or (r.known and M.Locale.pick('Нет','OFF') or '?'))
    else row.root:SetHidden(true) end
  end
  for tag in pairs(records) do if not seen[tag] then records[tag]=nil end end
  local height=42+n*21
  if win:GetHeight()~=height then win:SetHeight(height) end
  summary:SetText(count..'/'..n)
end
function G.SetVisible(show) if win then win:SetHidden(not(active and show)) end end
