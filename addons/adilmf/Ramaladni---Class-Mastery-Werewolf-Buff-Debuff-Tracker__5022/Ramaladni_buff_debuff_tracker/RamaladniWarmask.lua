-- Huntsman's Warmask. Resolve the set by its numeric ID in every locale.
local M=RamaladniMastery
local P=M.Panels
local W={}
M.Warmask=W
local em,wm=EVENT_MANAGER,WINDOW_MANAGER
local worn,head=BAG_WORN,EQUIP_SLOT_HEAD
local player,target='player','reticleover'
local setId,mark,aura=845,252048,252050
local getLink,setInfo,itemInfo=GetItemLink,GetItemLinkSetInfo,GetItemInfo
local count,info=GetNumBuffs,GetUnitBuffInfo
local exists,attackable,dead=DoesUnitExist,IsUnitAttackable,IsUnitDead
local ceil,min,max,floor=math.ceil,math.min,math.max,math.floor
local tostring,type,tonumber=tostring,type,tonumber
local TOPLEFT,GuiRoot,DL_CONTROLS=TOPLEFT,GuiRoot,DL_CONTROLS
local CT_BACKDROP,CT_TEXTURE,CT_LABEL,TEXT_ALIGN_CENTER=CT_BACKDROP,CT_TEXTURE,CT_LABEL,TEXT_ALIGN_CENTER
local MOUSE_BUTTON_INDEX_LEFT,IsControlKeyDown=MOUSE_BUTTON_INDEX_LEFT,IsControlKeyDown
local EFFECT_RESULT_FADED,EVENT_EFFECT_CHANGED=EFFECT_RESULT_FADED,EVENT_EFFECT_CHANGED
local REGISTER_FILTER_ABILITY_ID,REGISTER_FILTER_UNIT_TAG=REGISTER_FILTER_ABILITY_ID,REGISTER_FILTER_UNIT_TAG
local LINK_STYLE_DEFAULT,REGISTER_FILTER_BAG_ID=LINK_STYLE_DEFAULT,REGISTER_FILTER_BAG_ID
local EVENT_INVENTORY_SINGLE_SLOT_UPDATE=EVENT_INVENTORY_SINGLE_SLOT_UPDATE
local EVENT_INVENTORY_FULL_UPDATE=EVENT_INVENTORY_FULL_UPDATE
local EVENT_PLAYER_ACTIVATED,EVENT_EFFECTS_FULL_UPDATE=EVENT_PLAYER_ACTIVATED,EVENT_EFFECTS_FULL_UPDATE
local sync=M.NewEventSet()
local win,icon,plus,minus,timer,edge,pos
local visible,equipped,restore,focus,matched=false,false,false,false,false
local expiry,retry,failed=0,0,false
local function create()
 win=wm:CreateTopLevelWindow('RamaladniWarmaskHUD')
 win:SetDimensions(68,68)
 win:SetClampedToScreen(true)
 win:SetMovable(true)
 win:SetMouseEnabled(true)
 win:SetHidden(true)
 local function place()
  win:ClearAnchors()
  win:SetScale(pos.scale/100)
  win:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,pos.x,pos.y)
 end
 place()
 local function child(kind,x,y,w,h,level)
  local c=wm:CreateControl(nil,win,kind)
  c:SetDimensions(w,h)
  c:SetAnchor(TOPLEFT,win,TOPLEFT,x,y)
  c:SetDrawLayer(DL_CONTROLS)
  c:SetDrawLevel(level)
  c:SetMouseEnabled(false)
  return c
 end
 edge=child(CT_BACKDROP,0,0,68,68,1)
 edge:SetCenterTexture('/esoui/art/tooltips/UI-TooltipCenter.dds')
 edge:SetEdgeColor(0,0,0,0)
 icon=child(CT_TEXTURE,2,2,64,64,2)
 local function label(x,y,w,h,size)
  local c=child(CT_LABEL,x,y,w,h,4)
  c:SetFont('$(BOLD_FONT)|'..size..'|soft-shadow-thick')
  c:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
  c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
  return c
 end
 plus=label(22,1,45,19,16)
 minus=label(1,48,45,19,16)
 timer=label(1,18,66,32,26)
 plus:SetColor(.32,1,.38,1)
 minus:SetColor(1,.28,.25,1)
 timer:SetColor(1,1,1,1)
 plus:SetText('+15%')
 minus:SetText('-50%')
 local moving=false
 local function save()
  moving=false
  pos.x,pos.y=floor(win:GetLeft()+.5),floor(win:GetTop()+.5)
 end
 local function stop()
  if moving then win:StopMovingOrResizing();save() end
 end
 win:SetHandler('OnMouseDown',function(_,b)
  if b==MOUSE_BUTTON_INDEX_LEFT and not moving then moving=true;win:StartMoving() end
 end)
 win:SetHandler('OnMouseUp',stop)
 win:SetHandler('OnMoveStop',save)
 win:SetHandler('OnHide',stop)
 win:SetHandler('OnMouseWheel',function(_,delta)
  if IsControlKeyDown() and not moving then
   pos.scale=min(150,max(50,pos.scale+(delta>0 and 5 or -5)))
   place()
  end
 end)
end
local function find(tag,id,now)
 for i=1,count(tag) do
  local _,_,finish,_,_,_,_,_,_,_,ability,_,own=info(tag,i)
  if ability==id and finish>now and (tag==player or own) then return finish end
 end
 return 0
end
function W.Target()
 if equipped then focus=true end
end
local function changed(_,change,_,_,_,_,finish)
 expiry=change==EFFECT_RESULT_FADED and 0 or finish
 focus=true
end
local function subscribe(add)
 if not equipped then return end
 add('RMWarmaskSelf',EVENT_EFFECT_CHANGED,changed,REGISTER_FILTER_ABILITY_ID,aura,REGISTER_FILTER_UNIT_TAG,player)
 add('RMWarmaskMark',EVENT_EFFECT_CHANGED,W.Target,REGISTER_FILTER_ABILITY_ID,mark,REGISTER_FILTER_UNIT_TAG,target)
end
local function refresh()
 local link=getLink(worn,head,LINK_STYLE_DEFAULT)
 local has,_,_,_,_,id=setInfo(link,true)
 local active=has and id==setId
 if active~=equipped then
  equipped=active
  failed=not sync(subscribe)
  expiry,retry,matched=0,0,false
 end
 if equipped then
  if not win then create() end
  P.Texture(icon,itemInfo(worn,head))
  restore,focus=true,true
 elseif win then P.Hidden(win,true) end
end
function W.Visible(show)
 visible=show
 if not show and win then P.Hidden(win,true) end
 if show and equipped then restore,focus=true,true end
end
function W.Tick(now)
 if not equipped or not visible then return end
 if failed and now>=retry then restore,focus,retry=true,true,now+1 end
 if restore then expiry=find(player,aura,now);restore=false end
 local active=expiry>now
 local enemy=active and exists(target) and attackable(target) and not dead(target)
 -- A refresh can end with FADED for the old instance on the same unit.
 -- Read the final target state once after the burst, including ownership.
 if focus or not enemy then
  matched=enemy and find(target,mark,now)>0
  focus=active and not enemy
 end
 P.Hidden(plus,not active)
 P.Hidden(minus,not active)
 P.Hidden(timer,not active)
 if active then
  P.Text(timer,tostring(ceil(expiry-now)))
  P.Color(icon,1,1,1,1)
  if matched then P.Bar(edge,.15,1,.25,1)
  elseif enemy then P.Bar(edge,1,.12,.1,1)
  else P.Bar(edge,1,.74,.2,1) end
 else
  P.Color(icon,.42,.42,.42,1)
  P.Bar(edge,.42,.42,.42,1)
 end
 P.Hidden(win,false)
end
function W.Init(profile)
 if type(profile.warmaskPosition)~='table' then profile.warmaskPosition={} end
 pos=profile.warmaskPosition
 pos.x,pos.y=tonumber(pos.x) or 350,tonumber(pos.y) or 310
 pos.scale=max(50,min(150,tonumber(pos.scale) or 100))
 local slot='RMWarmaskSlot'
 local filtered=false
 em:RegisterForEvent(slot,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,function(_,bag,index)
  if index==head and (filtered or bag==worn) then refresh() end
 end)
 filtered=em:AddFilterForEvent(slot,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,REGISTER_FILTER_BAG_ID,worn)
 em:RegisterForEvent('RMWarmaskGear',EVENT_INVENTORY_FULL_UPDATE,refresh)
 em:RegisterForEvent('RMWarmaskWorld',EVENT_PLAYER_ACTIVATED,refresh)
 em:RegisterForEvent('RMWarmaskRestore',EVENT_EFFECTS_FULL_UPDATE,function()
  if equipped then restore,focus=true,true end
 end)
 refresh()
end
