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
local P=M.Panels
local win,header,summary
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
function G.PlayerEffect(change,finish)
  if not active then return end
  for tag in pairs(records) do
    if AreUnitsEqual(tag,'player') then
      OnEffect(nil,change,nil,nil,tag,nil,finish)
      return
    end
  end
end
local function MakeLabel(parent,x,y,w,h,font)
  local c=WM:CreateControl(nil,parent,CT_LABEL);c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y);c:SetDimensions(w,h);c:SetFont(font);c:SetMouseEnabled(false);return c
end
local function Make()
  if win then return end
  win=WM:CreateTopLevelWindow('RamaladniGroupFrenzyHUD');win:SetDimensions(270,294)
  win:SetClampedToScreen(true);win:SetMovable(true);win:SetMouseEnabled(true);P.Hidden(win,true)
  win:SetDrawTier(DT_LOW);win:SetDrawLayer(DL_CONTROLS);win:SetDrawLevel(0)

  local bg=WM:CreateControl(nil,win,CT_BACKDROP);bg:SetAnchorFill(win)
  bg:SetCenterTexture('/esoui/art/tooltips/UI-TooltipCenter.dds');bg:SetEdgeTexture('/esoui/art/tooltips/UI-Border.dds',128,16,16)
  P.Bar(bg,.07,.075,.11,.94);bg:SetEdgeColor(.45,.45,.55,1);bg:SetMouseEnabled(false)
  header=MakeLabel(win,9,3,154,25,'$(BOLD_FONT)|15|soft-shadow-thin');P.Text(header,M.Locale.pick('Безумный пир','Feeding Frenzy'));P.Color(header,.84,.70,.42,1)
  summary=MakeLabel(win,164,3,39,25,'$(BOLD_FONT)|15|soft-shadow-thin');summary:SetHorizontalAlignment(TEXT_ALIGN_RIGHT);P.Color(summary,.29,1,.45,1)
  for i=1,12 do
    local y=34+(i-1)*21
    local root=WM:CreateControl(nil,win,CT_BACKDROP);root:SetAnchor(TOPLEFT,win,TOPLEFT,8,y);root:SetDimensions(254,18)
    root:SetCenterTexture('/esoui/art/tooltips/UI-TooltipCenter.dds');P.Bar(root,.16,.17,.20,.85);root:SetEdgeColor(0,0,0,0);root:SetMouseEnabled(false)
    local bar=WM:CreateControl(nil,root,CT_BACKDROP);bar:SetAnchor(TOPLEFT,root,TOPLEFT,0,0);bar:SetDimensions(1,18);bar:SetCenterTexture('/esoui/art/tooltips/UI-TooltipCenter.dds');bar:SetEdgeColor(0,0,0,0);bar:SetMouseEnabled(false)
    local name=MakeLabel(root,4,0,200,18,'$(MEDIUM_FONT)|12|soft-shadow-thin')
    local timer=MakeLabel(root,205,0,44,18,'$(BOLD_FONT)|12|soft-shadow-thin');timer:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    rows[i]={root=root,bar=bar,name=name,timer=timer}
  end
  P.Attach(win,'wolf')
end
function G.Init(profile) P.Init(profile) end
local function Scan(tag,r,now)
  local own=AreUnitsEqual(tag,'player')
  if not DoesUnitExist(tag) or (IsUnitOnline and not IsUnitOnline(tag)) or (not own and IsUnitInGroupSupportRange and not IsUnitInGroupSupportRange(tag)) then r.slot=nil;r.finish=0;r.known=false;return end
  local scanTag=own and 'player' or tag
  local n=GetNumBuffs(scanTag) or 0
  -- An index is a hint only. The effect list can change order at any time.
  local old=r.slot
  if old and old<=n then
    local _,_,finish,_,_,_,_,_,_,_,id=GetUnitBuffInfo(scanTag,old)
    if id==ID and type(finish)=='number' and finish>now then
      r.finish=finish;r.known=true;return
    end
  end
  r.slot=nil
  for i=1,n do
    if i~=old then
      local _,_,finish,_,_,_,_,_,_,_,id=GetUnitBuffInfo(scanTag,i)
      if id==ID and type(finish)=='number' and finish>now then
        r.slot=i;r.finish=finish;r.known=true;return
      end
    end
  end
  -- Empty group scan is not proof that the buff is absent.
  if own or n>0 then r.finish=0;r.known=true
  elseif not r.known or r.finish<=now then r.finish=0;r.known=false end
end
function G.Tick(now,show,form,shared)
  local wanted=form==true and IsUnitGrouped('player')==true and (GetGroupSize() or 0)>0
  if wanted~=active then
    active=wanted;records={};nextScan=0
    if not active and not IsUnitGrouped('player') then P.PruneRoles({}) end
    reconcile(function(Add)
      if active then Add('RamaladniGroupFrenzy_Effect',EVENT_EFFECT_CHANGED,OnEffect,REGISTER_FILTER_ABILITY_ID,ID,REGISTER_FILTER_UNIT_TAG_PREFIX,'group') end
    end)
  end
  local demo=P.demo
  if not active and not demo then if win then P.Hidden(win,true) end;return end
  Make();P.Hidden(win,not show)
  P.Text(header,(demo and '[TEST] ' or '')..M.Locale.pick('Безумный пир','Feeding Frenzy'))
  local members=active and (shared or P.Roster()) or {}
  local seen={}
  local scan=now>=nextScan
  if scan then nextScan=now+2 end
  for i=1,#members do
    local tag,name=members[i].tag,members[i].name
    seen[tag]=true
    local r=records[tag]
    if not r or r.name~=name then
      r={name=name,finish=0,known=false}
      records[tag]=r
      Scan(tag,r,now)
    elseif scan then Scan(tag,r,now) end
  end
  local roster=demo and demo.rows or members
  local n=#roster

  local count=0
  for i=1,12 do
    local row=rows[i];local tag=roster[i] and (demo and i or roster[i].tag)
    if tag and tag~='' then
      P.Hidden(row.root,false)
      local name=roster[i].name
      local r=demo and {finish=demo.wolf[i] or 0,known=true} or records[tag]
      local left=math.max(0,r.finish-now)
      if left>0 then count=count+1 end
      local label=name~='' and name or tag
      if row.label~=label then
        row.label=label
        P.Text(row.name,label)
        P.Color(row.name,.93,.92,.88,1)
      end
      local state=left>5 and 3 or left>0 and 2 or r.known and 1 or 0
      local changed=row.state~=state
      if changed then
        row.state=state
        P.Hidden(row.bar,left<=0)
        if state==3 then P.Bar(row.bar,.14,.55,.23,.65);P.Color(row.timer,.65,1,.7,1)
        elseif state==2 then P.Bar(row.bar,.68,.52,.18,.65);P.Color(row.timer,1,.84,.4,1)
        elseif state==1 then P.Color(row.timer,.94,.3,.3,1) else P.Color(row.timer,.6,.6,.65,1) end
      end
      if changed or row.left~=left then
        row.left=left
        if left>0 then P.Width(row.bar,math.max(1,254*math.min(1,left/30))) end
        P.Text(row.timer,left>0 and string.format('%.1f',left) or (r.known and M.Locale.pick('Нет','OFF') or '?'))
      end
    else P.Hidden(row.root,true) end
  end
  for tag in pairs(records) do if not seen[tag] then records[tag]=nil end end
  local height=42+n*21
  if win:GetHeight()~=height then win:SetHeight(height) end
  P.Text(summary,count..'/'..n)
end
function G.SetVisible(show) if win then P.Hidden(win,not((active or P.demo) and show)) end end
