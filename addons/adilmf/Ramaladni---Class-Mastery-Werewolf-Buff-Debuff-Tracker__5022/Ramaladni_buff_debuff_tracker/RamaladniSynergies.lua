-- Group synergy cooldowns. The roster, unit IDs and timers live only in memory.
local M=RamaladniMastery
local S={}
M.Synergies=S
local L=M.Locale.pick
local pairs,ipairs,type,tonumber=pairs,ipairs,type,tonumber
local format=string.format
local floor,ceil,max,sort=math.floor,math.ceil,math.max,table.sort
local clock=GetFrameTimeSeconds
local size,tagAt,display,character=GetGroupSize,GetGroupUnitTagByIndex,GetUnitDisplayName,GetUnitName
local combat,effect=EVENT_COMBAT_EVENT,EVENT_EFFECT_CHANGED
local byId,prefix=REGISTER_FILTER_ABILITY_ID,REGISTER_FILTER_UNIT_TAG_PREFIX
local duration,fade,gain=ACTION_RESULT_EFFECT_GAINED_DURATION,ACTION_RESULT_EFFECT_FADED,ACTION_RESULT_EFFECT_GAINED
local activated,joined,left,group=EVENT_PLAYER_ACTIVATED,EVENT_GROUP_MEMBER_JOINED,EVENT_GROUP_MEMBER_LEFT,EVENT_GROUP_UPDATE
local wm,tl=WINDOW_MANAGER,TOPLEFT
local label,backdrop=CT_LABEL,CT_BACKDROP
local low,controls=DT_LOW,DL_CONTROLS
local check,setToggle=ZO_CheckButton_SetCheckState,ZO_CheckButton_SetToggleFunction
local playerType=COMBAT_UNIT_TYPE_PLAYER
local sv
local P=M.Panels
local panels={}
local currentId={}
local live,roster,names,units={},{},{},{}
local dirty,active=false,false
local sync,settings=M.NewEventSet(),M.NewEventSet()
local catalog,ids={},{}
-- Separate cooldown IDs from short activation markers. Related morphs share a key.
local function define(key,ru,en,support,markers,skills,seconds,source)
 local item={key=key,text=L(ru,en),support=support,markers=markers,skills=skills,seconds=seconds,source=source}
 catalog[#catalog+1]=item
 for _,id in ipairs(markers) do ids[id]=item end
end
define('resource','Сфера / копьё','Orb / Shards',true,{63512,85434,48052,95924,217143},{42038,39298,42028,26188,26858,26869})
define('altar','Кровавый алтарь','Blood Altar',true,{41966,39521},{39489,41958,41967})
define('purify','Очищение','Purify',true,{22270},{22265,22262,22259})
define('harvest','Урожай','Harvest',true,{85576},{85578,85840,85845})
define('bone','Костяной щит','Bone Shield',true,{39424,42196},{39369,42176,42138})
define('conduit','Проводник','Conduit',true,{43769},{23182,23200,23205})
define('passage','Проход','Passage',true,{190646})
define('refresh','Тайное обновление','Hidden Refresh',true,{37733},{25444,36496,36488})
define('frenzy','Безумный пир','Feeding Frenzy',false,{58813},{104023})
define('web','Паутина','Trapping Webs',false,{39451,41997,42019},{39425,41990,42012})
define('radiate','Излучение','Radiate',false,{41840})
define('lightning','Заряд молнии','Charged Lightning',false,{48085})
define('shackle','Оковы','Shackle',false,{67717},{28988,32947,32958})
define('ignite','Воспламенение','Ignite',false,{48040},{20245,20252,20251})
define('nova','Новая звезда','Nova',false,{48938,48939},{21752,21755,21758})
define('soul','Поглощение души','Soul Leech',false,{25172},{25091,35460,35508})
define('grave','Расхититель могил','Grave Robber',false,{115567},{115252,117850,117805})
define('agony','Чистая агония','Pure Agony',false,{118610})
define('thorn','Леди Терновник','Lady Thorn',false,{141971})
define('ice','Ледяной побег','Icy Escape',false,{88892})
define('gryphon','Месть грифона',"Gryphon's Reprisal",false,{167045})
define('rune','Разрыв руны','Runebreak',false,{191080})
-- Encounter-specific activations only. These are estimates, not duration events.
define('protection','Магическая защита','Magical Protection',false,{207924,208016,208283},nil,40)
define('dead','Призыв мёртвых','Call the Dead',false,{220801},nil,30,true)
define('eruption','Извержение','Fire Eruption',false,{196022},nil,30)
define('whiteout','Метель','Whiteout',false,{202225},nil,20)
local function enabled(item) return sv.allSynergies or (sv.healerSynergies and item.support) end
local function plain(s) return ((s or ''):gsub('%^[a-zA-Z]+','')) end
-- Unit IDs are temporary aliases. Never rewrite a running timer's owner.
local function forget(id)
 local prior=units[id]
 if prior then currentId[prior]=nil;units[id]=nil end
end
local function remember(id,name)
 if not id or id==0 or not roster[name] or units[id]==name then return end
 forget(id)
 local old=currentId[name]
 if old then units[old]=nil end
 currentId[name]=id
 units[id]=name
end
local function onEffect(_,_,_,_,tag,_,_,_,_,_,_,_,_,_,id)
 if active and tag and id and id~=0 then
  local member=units[id]
  if not member or roster[member]~=tag then remember(id,display(tag)) end
 end
end
local trace,traceUntil=nil,0
function S.Diagnose(say)
 if not sv or not (sv.healerSynergies or sv.allSynergies) then
  say(L('Включи синергии в настройках.','Enable synergies in settings.'));return
 end
 if not active then say(L('Нужна группа.','Join a group first.'));return end
 trace,traceUntil=say,clock()+90
 say(L('Диагностика синергий на 90 с.','Synergy diagnostics enabled for 90s.'))
end
local function onCombat(_,result,err,_,_,_,sn,st,tn,tt,h,_,_,_,sid,tid,aid)
 if err or not active then return end
 local item=ids[aid]
 if not item or not enabled(item) then return end
 local id,kind,raw=tid,tt,tn
 if item.source then id,kind,raw=sid,st,sn end
 local name
 if kind==playerType then
  name=display('player')
 elseif raw and raw~='' then
  name=names[plain(raw)]
 else
  name=units[id]
 end
 if not name or not roster[name] then return end
 if result~=fade then remember(id,name) end
 if trace and clock()<=traceUntil and (result==duration or result==fade or item.seconds and result==gain) then
  trace(format('%.2f ID%d R%d %d>%d H%d %s',clock(),aid,result,sid or 0,tid or 0,h or 0,name))
 end
 local key=name..':'..item.key
 local old=live[key]
 local now=clock()
 if result==fade then
  if old and old.aid==aid and not item.seconds and old.finish-now<.6 then live[key]=nil;dirty=true end
  return
 end
 local seconds=item.seconds
 if seconds then
  if result~=gain then return end
 elseif result==duration and h and h>=1000 and h<=120000 then seconds=h/1000
 else return end
 if old and old.finish>now+.3 then return end
 live[key]={name=name,aid=aid,item=item,finish=now+seconds,start=now}
 dirty=true
end
local function reset()
 live,units,currentId={},{},{}
 dirty=true
end
local function refresh()
 roster,names={},{}
 for i=1,size() do
  local tag=tagAt(i)
  if tag then
   local name=display(tag)
   if name and name~='' then
    roster[name]=tag
    local char=plain(character(tag))
    if char~='' then names[char]=name end
    names[name]=name
   end
  end
 end
 P.PruneRoles(roster)
 for id,n in pairs(units) do if not roster[n] then forget(id) end end
 for k,r in pairs(live) do if not roster[r.name] then live[k]=nil end end
 dirty=true
 local running=(sv.healerSynergies or sv.allSynergies) and size()>1
 if running~=active then
  active=running
  reset()
  if not running then trace=nil end
 end
 sync(function(add)
  if not running then return end
  add('RMSynNames',effect,onEffect,prefix,'group')
  for id,item in pairs(ids) do
   if enabled(item) then add('RMSynID'..id,combat,onCombat,byId,id) end
  end
  -- Healing events can supply the name missing on the Orb duration event.
  add('RMSynOrbName',combat,function(_,_,_,_,_,_,sn,_,_,_,_,_,_,_,sid)
   if sn and sn~='' then remember(sid,names[plain(sn)]) end
  end,byId,63511)
 end)
 for k,r in pairs(live) do if not enabled(r.item) then live[k]=nil end end
end
local function entering() P.PruneRoles({});reset();refresh() end
local function configure()
 settings(function(add)
  if not (sv.healerSynergies or sv.allSynergies) then return end
  add('RMSynWorld',activated,entering)
  add('RMSynJoin',joined,refresh)
  add('RMSynLeave',left,refresh)
  add('RMSynGroup',group,refresh)
 end)
 refresh()
end
function S.Init(profile)
 sv=profile
 P.Init(profile)
 sv.healerSynergies=sv.healerSynergies==true
 sv.allSynergies=sv.allSynergies==true
 if type(sv.synergyPosition)~='table' then sv.synergyPosition={} end
 if sv.healerSynergies or sv.allSynergies then configure() end
end
function S.Options(parent,Label)
 local function option(field,text,x)
  local c=wm:CreateControlFromVirtual('Ramaladni_'..field,parent,'ZO_CheckButton')
  c:SetAnchor(tl,parent,tl,x,587)
  check(c,sv[field])
  setToggle(c,function(_,v) sv[field]=v==true;configure() end)
  Label(parent,text,x+30,591,195,22,'ZoFontGameSmall')
 end
 option('healerSynergies',L('Синергии хила','Healer Synergies'),326)
 option('allSynergies',L('Все синергии','All Synergies'),555)
end
local texture,center,icon=CT_TEXTURE,TEXT_ALIGN_CENTER,GetAbilityIcon
local dead,online=IsUnitDead,IsUnitOnline
local roles={L('Т','T'),L('Х','H'),L('ДД','D'),'?'}
local short={L('Сфера','Orb'),L('Алтарь','Altar'),L('Очист.','Purify'),L('Урожай','Harvest'),L('Кость','Bone'),L('Заряд','Conduit'),L('Проход','Passage'),L('Тайное','Refresh'),
 L('Пир','Frenzy'),L('Паутина','Web'),L('Сияние','Radiate'),L('Молния','Bolt'),L('Оковы','Shackle'),L('Поджог','Ignite'),
 L('Нова','Nova'),L('Душа','Soul'),L('Могила','Grave'),L('Агония','Agony'),L('Шипы','Thorn'),L('Лёд','Ice'),
 L('Грифон','Gryphon'),L('Руна','Rune'),L('Защита','Ward'),L('Мёртв.','Dead'),L('Лава','Lava'),L('Метель','Blizzard')}
local function make(key)
 local p={rows={}}
 panels[key]=p
 local w=wm:CreateTopLevelWindow('RamaladniMatrix_'..key)
 p.win=w
 w:SetDimensions(345,90);P.Hidden(w,true);w:SetClampedToScreen(true);w:SetMouseEnabled(true)
 w:SetDrawTier(low);w:SetDrawLayer(controls)
 local bg=wm:CreateControl(nil,w,backdrop)
 bg:SetAnchorFill(w);bg:SetCenterTexture('/esoui/art/tooltips/UI-TooltipCenter.dds')
 bg:SetEdgeTexture('/esoui/art/tooltips/UI-Border.dds',128,16,16)
 P.Bar(bg,.06,.07,.09,.94);bg:SetEdgeColor(.65,.53,.32,1);bg:SetMouseEnabled(false)
 local function text(x,y,width,font,align)
  local c=wm:CreateControl(nil,w,label)
  c:SetAnchor(tl,w,tl,x,y);c:SetDimensions(width,21);c:SetFont('$(BOLD_FONT)|'..font..'|soft-shadow-thin')
  c:SetMouseEnabled(false);c:SetMaxLineCount(1)
  if align then c:SetHorizontalAlignment(align) end
  return c
 end
 p.title=text(10,5,256,15);P.Color(p.title,.9,.76,.5,1)
 p.width=P.Attach(w,key)
 p.text=text
 return p
end
for i,item in ipairs(catalog) do item.index=i end
local lastDemo,lastSecond
local positions={}
local function place(c,w,x,y)
 local pos=positions[c]
 if not pos then pos={};positions[c]=pos end
 if pos.x==x and pos.y==y then return end
 pos.x,pos.y=x,y
 c:ClearAnchors()
 c:SetAnchor(tl,w,tl,x,y)
end
local function earlier(a,b)
 if a.start~=b.start then return a.start<b.start end
 return a.item.index<b.item.index
end
local function paint(key,members,values,now,demo)
 local p=panels[key] or make(key)
 local w=p.win
 local healer=key=='healer'
 local title=healer and L('Синергии хила','Healer Synergies') or L('Все синергии','All Synergies')
 P.Text(p.title,(demo and '[TEST] ' or '')..title..'  '..#members)
 local y,width=30,345
 for i,member in ipairs(members) do
  local row=p.rows[i]
  if not row then
   row={role=p.text(7,y,25,13,center),name=p.text(34,y,130,14),cells={}}
   p.rows[i]=row
  end
  P.Hidden(row.role,false);P.Hidden(row.name,false)
  if row.y~=y then
   place(row.role,w,7,y);place(row.name,w,34,y);row.y=y
  end
  P.Text(row.role,roles[member.rank])
  P.Color(row.role,member.rank==1 and .4 or 1,member.rank==3 and .5 or .9,member.rank==1 and 1 or .55,1)
  P.Text(row.name,member.name)
  if member.dim then P.Color(row.name,.45,.45,.45,1)
  elseif member.own then P.Color(row.name,1,.79,.4,1)
  else P.Color(row.name,.94,.94,.94,1) end
  local x,n=164,0
  for _,r in ipairs(values[member.name] or {}) do
   local item=r.item
   if not healer or item.support then
    n=n+1
    if not item.art then
     local art=icon(item.skills and item.skills[1] or item.markers[1])
     if not art or art=='' then art=icon(item.markers[1]) end
     item.art=art and art~='' and art or nil
    end
    local span=item.art and 55 or 91
    if x+span>550 then x=164;y=y+24 end
    local c=row.cells[n]
    if not c then
     c={img=wm:CreateControl(nil,w,texture),timer=p.text(0,0,33,15,center),fallback=p.text(0,0,56,12,center)}
     c.img:SetDimensions(20,20);c.img:SetMouseEnabled(false)
     row.cells[n]=c
    end
    if c.x~=x or c.y~=y or c.item~=item then
     c.x,c.y,c.item=x,y,item
     if item.art then place(c.img,w,x,y);P.Texture(c.img,item.art)
     else place(c.fallback,w,x,y);P.Text(c.fallback,short[item.index]) end
     place(c.timer,w,x+span-35,y)
    end
    P.Hidden(c.img,not item.art);P.Hidden(c.fallback,item.art~=nil);P.Hidden(c.timer,false)
    local left=ceil(r.finish-now)
    P.Text(c.timer,(item.seconds and '~' or '')..left)
    if member.dim then P.Color(c.timer,.45,.45,.45,1)
    elseif left<=3 then P.Color(c.timer,1,.28,.26,1)
    else P.Color(c.timer,.36,1,.54,1) end
    x=x+span;width=max(width,x+7)
   end
  end
  row.n=n
  y=y+24
 end
 for i,row in ipairs(p.rows) do
  if not members[i] then P.Hidden(row.role,true);P.Hidden(row.name,true);row.n=0 end
  for j=row.n+1,#row.cells do
   local c=row.cells[j]
   P.Hidden(c.img,true);P.Hidden(c.timer,true);P.Hidden(c.fallback,true)
  end
 end
 p.n=#members
 if p.w~=width or p.h~=y then
  p.w,p.h=width,y
  w:SetDimensions(width,y+5);p.width(width)
 end
 P.Hidden(w,false)
end
function S.SetVisible(show)
 if not show then for _,p in pairs(panels) do P.Hidden(p.win,true) end end
 dirty=true
end
function S.Tick(now,show)
 local demo=P.demo
 if demo~=lastDemo then lastDemo=demo;dirty=true end
 if trace and now>traceUntil then trace=nil end
 if not active and not demo and not dirty then return end
 for k,r in pairs(live) do
  local n=ceil(r.finish-now)
  if r.last~=n then r.last=n;dirty=true end
  if n<=0 then live[k]=nil end
 end
 if demo then P.Simulate(now) end
 if not show or not (active or demo) then
  for _,p in pairs(panels) do P.Hidden(p.win,true) end
  dirty=false;return
 end
 if not dirty and lastSecond==floor(now) then return end
 lastSecond=floor(now);dirty=false
 local members=demo and demo.rows or P.Roster()
 local values={}
 for _,member in ipairs(members) do
  values[member.name]={}
  if demo then
   local list=values[member.name]
   for j,finish in pairs(demo.cells[member.name]) do
    if finish>now then list[#list+1]={item=catalog[j],start=finish-20,finish=finish} end
   end
  else
   member.dim=dead(member.tag) or not online(member.tag)
   member.own=member.name==display('player')
  end
 end
 if not demo then
  for _,r in pairs(live) do
   local list=values[r.name]
   if list then list[#list+1]=r end
  end
 end
 for _,list in pairs(values) do sort(list,earlier) end
 for _,key in ipairs({'healer','raid'}) do
  local healer=key=='healer'
  if demo or (healer and sv.healerSynergies) or (not healer and sv.allSynergies) then
   paint(key,demo and healer and demo.small or members,values,now,demo)
  elseif panels[key] then P.Hidden(panels[key].win,true) end
 end
 -- Only share live rows for the duration of this HUD tick.
 if not demo then return members end
end
