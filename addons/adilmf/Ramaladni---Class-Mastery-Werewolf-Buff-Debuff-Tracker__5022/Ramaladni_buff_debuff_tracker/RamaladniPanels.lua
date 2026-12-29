-- Shared group HUD controls. Only geometry and lock flags are persisted.
local M=RamaladniMastery
local P={};M.Panels=P
local wm,root,tl,control,label=WINDOW_MANAGER,GuiRoot,TOPLEFT,CT_CONTROL,CT_LABEL
local mouse,ctrl=MOUSE_BUTTON_INDEX_LEFT,IsControlKeyDown
local role,tank,heal,dd=GetGroupMemberSelectedRole,LFG_ROLE_TANK,LFG_ROLE_HEAL,LFG_ROLE_DPS
local combat,unitAt,nUnits,display=IsUnitInCombat,GetGroupUnitTagByIndex,GetGroupSize,GetUnitDisplayName
local type,tonumber,pairs,ipairs,sort,remove=type,tonumber,pairs,ipairs,table.sort,table.remove
local min,max,floor,random=math.min,math.max,math.floor,math.random
local cfg,handles={},{}
local positions={healer={50,280},raid={420,70},wolf={680,460}}
local L=M.Locale.pick
function P.Init(sv)
 if type(sv.panelLayout)~='table' then sv.panelLayout={} end
 cfg=sv.panelLayout
 for key,d in pairs(positions) do
  if type(cfg[key])~='table' then
   local old=key=='wolf' and sv.groupFrenzyPosition or key=='healer' and sv.synergyPosition
   if type(old)~='table' then old={} end
   if key=='wolf' and old.x==680 and old.y==350 then old={} end
   cfg[key]={x=old.x,y=old.y}
  end
  local t=cfg[key]
  t.x,t.y=tonumber(t.x) or d[1],tonumber(t.y) or d[2]
  t.scale=max(50,min(150,tonumber(t.scale) or 100))
  t.locked=t.locked==true
 end
end
function P.Reset(key)
 for k,d in pairs(positions) do
  if not key or key==k then
   local t=cfg[k]
   t.x,t.y,t.scale,t.locked=d[1],d[2],100,false
   if handles[k] then handles[k]() end
  end
 end
end
function P.Attach(w,key,scroll)
 local t=cfg[key]
 local drag=wm:CreateControl(nil,w,control)
 drag:SetAnchor(tl,w,tl,0,0);drag:SetDrawLevel(20);drag:SetMouseEnabled(true)
 local lock=wm:CreateControl(nil,w,label)
 lock:SetFont('$(BOLD_FONT)|13|soft-shadow-thin');lock:SetDimensions(57,23)
 lock:SetMouseEnabled(true);lock:SetDrawLevel(21)
 local moving=false
 local function save()
  t.x,t.y=floor(w:GetLeft()+.5),floor(w:GetTop()+.5)
 end
 local function stop()
  if moving then moving=false;w:StopMovingOrResizing();save() end
 end
 local function state()
  w:SetMovable(not t.locked)
  lock:SetText(t.locked and L('[Закр.]','[Locked]') or L('[Откр.]','[Open]'))
  lock:SetColor(1,t.locked and .52 or .82,.46,1)
 end
 local function apply()
  stop();state()
  w:ClearAnchors();w:SetScale(t.scale/100);w:SetAnchor(tl,root,tl,t.x,t.y)
 end
 handles[key]=apply
 drag:SetHandler('OnMouseDown',function(_,b)
  if b==mouse and not t.locked and not moving then moving=true;w:StartMoving() end
 end)
 drag:SetHandler('OnMouseUp',stop);w:SetHandler('OnMouseUp',stop)
 w:SetHandler('OnMoveStop',function() moving=false;save() end)
 w:SetHandler('OnHide',stop)
 lock:SetHandler('OnMouseDown',function(_,b)
  if b==mouse then stop();t.locked=not t.locked;state() end
 end)
 local function wheel(_,delta)
  if ctrl() then
   if not t.locked and not moving then
    t.scale=min(150,max(50,t.scale+(delta>0 and 5 or -5)));apply()
   end
  elseif scroll then scroll(delta>0 and -1 or 1) end
 end
 w:SetHandler('OnMouseWheel',wheel);drag:SetHandler('OnMouseWheel',wheel);lock:SetHandler('OnMouseWheel',wheel)
 local function width(n)
  drag:SetDimensions(n-62,27)
  lock:ClearAnchors();lock:SetAnchor(tl,w,tl,n-59,5)
 end
 width(w:GetWidth());apply()
 return width
end
-- Cache only persistent HUD controls.
local cache={}
local function state(c)
 local t=cache[c]
 if not t then t={};cache[c]=t end
 return t
end
function P.Hidden(c,v)
 local t=state(c)
 if t.hidden~=v then c:SetHidden(v);t.hidden=v end
end
function P.Text(c,v)
 local t=state(c)
 if t.text~=v then c:SetText(v);t.text=v end
end
function P.Texture(c,v)
 local t=state(c)
 if t.texture~=v then c:SetTexture(v);t.texture=v end
end
function P.Width(c,v)
 local t=state(c)
 if t.width~=v then c:SetWidth(v);t.width=v end
end
local function color(c,r,g,b,a,bar)
 local t=state(c)
 if t.r==r and t.g==g and t.b==b and t.a==a then return end
 if bar then c:SetCenterColor(r,g,b,a) else c:SetColor(r,g,b,a) end
 t.r,t.g,t.b,t.a=r,g,b,a
end
function P.Color(c,r,g,b,a) color(c,r,g,b,a,false) end
function P.Bar(c,r,g,b,a) color(c,r,g,b,a,true) end

-- One shared row per account. Only P.Roster changes row order.
local ranks,rows,present={},{},{}
local changed=false
local function byOrder(a,b)
 if a.order~=b.order then return a.order<b.order end
 return a.name<b.name
end
function P.PruneRoles(members)
 for name in pairs(ranks) do
  if not members[name] then
   ranks[name],present[name]=nil,nil
   changed=true
  end
 end
 if changed then
  for i=#rows,1,-1 do
   if not ranks[rows[i].name] then remove(rows,i) end
  end
 end
end
function P.Roster()
 local fighting=combat('player')
 for name in pairs(present) do present[name]=nil end
 for i=1,min(nUnits(),12) do
  local tag=unitAt(i)
  local name=tag and display(tag)
  if name and name~='' and not present[name] then
   present[name]=true
   local row=ranks[name]
   if not row or not fighting then
    local r=role(tag)
    local rank=r and (r==tank and 1 or r==heal and 2 or r==dd and 3) or 4
    if not row then
     row={name=name}
     ranks[name]=row
     rows[#rows+1]=row
    end
    if row.rank~=rank then row.rank,row.order=rank,rank;changed=true end
   end
   row.tag,row.dim,row.own=tag,nil,nil
  end
 end
 P.PruneRoles(present)
 if changed then sort(rows,byOrder);changed=false end
 return rows
end
local demoNames={'@Aster','@Kibert','@Lyra','@Nightwish','@Ash','@Briar','@Crow','@Dawn','@Ember','@Frost','@Gale','@Iris'}
function P.Toggle(say)
 if P.demo then P.demo=nil else
  local d={rows={},wolf={},cells={},next=0}
  for i,name in ipairs(demoNames) do
   d.rows[i]={name=name,rank=i<=2 and 1 or i<=4 and 2 or 3}
   d.cells[name]={}
  end
  d.rows[4].own=true
  d.small={d.rows[1],d.rows[4],d.rows[5],d.rows[6]}
  P.demo=d
 end
 say(P.demo and L('Тест включён. Выход — /ramaladni syn-test','Preview on. Exit with /ramaladni syn-test') or L('Тест выключен.','Preview off.'))
end
function P.Simulate(now)
 local d=P.demo
 if not d or now<d.next then return end
 d.next=now+1
 for i,row in ipairs(d.rows) do
  local cells=d.cells[row.name]
  if not d.started or random(4)==1 then
   local j=random(22)
   if not cells[j] or cells[j]+2<=now then cells[j]=now+20 end
   if not d.started then cells[1+(i-1)%8]=now+20 end
  end
  if (not d.wolf[i] or d.wolf[i]+2<=now) and (i==1 or random(5)==1) then d.wolf[i]=now+30 end
 end
 d.started=true
end
