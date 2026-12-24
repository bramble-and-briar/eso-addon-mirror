-- Build snapshot. No combat handlers, persistent variables or polling.
local M=RamaladniMastery
local Report={}
M.SelfReport=Report
local ipairs,pairs,sort,concat=ipairs,pairs,table.sort,table.concat
local min,max=math.min,math.max
local WM,scene,root=WINDOW_MANAGER,SCENE_MANAGER,GuiRoot
local tip,initTip,clearTip=InformationTooltip,InitializeTooltip,ClearTooltip
local TL,TOP,BOTTOM=TOPLEFT,TOP,BOTTOM
local CT_TEXTURE,CT_CONTROL,DL_OVERLAY=CT_TEXTURE,CT_CONTROL,DL_OVERLAY
local GetAbilityName,GetAbilityDescription=GetAbilityName,GetAbilityDescription
local GetSlotType,GetSlotBoundId=GetSlotType,GetSlotBoundId
local GetAbilityIdForCraftedAbilityId=GetAbilityIdForCraftedAbilityId
local GetNumSkillLines,SKILL_TYPE_CLASS=GetNumSkillLines,SKILL_TYPE_CLASS
local GetSpecificSkillAbilityKeysByAbilityId=GetSpecificSkillAbilityKeysByAbilityId
local GetNumSkillAbilities,GetSkillAbilityInfo,GetSkillAbilityId=GetNumSkillAbilities,GetSkillAbilityInfo,GetSkillAbilityId
local GetSkillLineNameById,GetSkillLineId=GetSkillLineNameById,GetSkillLineId
local GetItemLink,GetItemLinkName,GetItemLinkEnchantInfo=GetItemLink,GetItemLinkName,GetItemLinkEnchantInfo
local GetItemLinkSetInfo,GetItemLinkSetBonusInfo,GetItemLinkWeaponType=GetItemLinkSetInfo,GetItemLinkSetBonusInfo,GetItemLinkWeaponType
local BAG_WORN,LINK_STYLE_DEFAULT=BAG_WORN,LINK_STYLE_DEFAULT
local ACTION_TYPE_ABILITY,ACTION_TYPE_CRAFTED_ABILITY=ACTION_TYPE_ABILITY,ACTION_TYPE_CRAFTED_ABILITY
local locale=M.Locale
local L,RU=locale.pick,locale.effects
local native=locale.language=='ru' or locale.language=='en'
-- Normalize whole UTF-8 sequences before matching or rendering ESO text.
-- Byte classes such as %s are locale-dependent and may split UTF-8.
local function clean(s)
 s=s:gsub("|[cC]%x%x%x%x%x%x",""):gsub("|[rR]",""):gsub("%^[A-Za-z]+","")
 s=s:gsub("\194\160"," "):gsub("\226\128[\128-\138]"," "):gsub("\226\128\175"," ")
 s=s:gsub("\226\128[\139-\143]",""):gsub("\226\129\160",""):gsub("\239\187\191","")
 s=s:gsub("\194\173",""):gsub("\226\128[\168\169]"," ")
 return (s:gsub("[\001-\032\127]+"," "):gsub("^ +",""):gsub(" +$",""))
end
local char=string.char
local letters={}
for i=0,31 do
 letters[char(208,144+i)]=char(i<16 and 208 or 209,i<16 and 176+i or 112+i)
end
letters["Ё"]="ё"
local function lower(s) return (s:lower():gsub("[\208\209][\128-\191]",letters)) end
local bars={HOTBAR_CATEGORY_PRIMARY,HOTBAR_CATEGORY_BACKUP}
local worn={EQUIP_SLOT_HEAD,EQUIP_SLOT_SHOULDERS,EQUIP_SLOT_CHEST,EQUIP_SLOT_HAND,EQUIP_SLOT_WAIST,EQUIP_SLOT_LEGS,EQUIP_SLOT_FEET,EQUIP_SLOT_NECK,EQUIP_SLOT_RING1,EQUIP_SLOT_RING2}
local weapons={EQUIP_SLOT_MAIN_HAND,EQUIP_SLOT_OFF_HAND,EQUIP_SLOT_BACKUP_MAIN,EQUIP_SLOT_BACKUP_OFF}
local double={}
for _,t in ipairs({WEAPONTYPE_BOW,WEAPONTYPE_FIRE_STAFF,WEAPONTYPE_FROST_STAFF,WEAPONTYPE_LIGHTNING_STAFF,WEAPONTYPE_HEALING_STAFF,WEAPONTYPE_TWO_HANDED_AXE,WEAPONTYPE_TWO_HANDED_HAMMER,WEAPONTYPE_TWO_HANDED_SWORD}) do double[t]=true end
local sections={
 L('БАФФЫ ОТ УМЕНИЙ','SKILL BUFFS'),L('ДЕБАФФЫ ОТ УМЕНИЙ','SKILL DEBUFFS'),
 L('СВЯЗАННЫЕ ПАССИВКИ','LINKED PASSIVES'),L('МАСТЕРСТВО КЛАССА','CLASS MASTERY'),
 L('ЭКИПИРОВКА И ЗАЧАРОВАНИЯ','GEAR AND ENCHANTMENTS')
}
local terms={}
local function nativeLabel(ids,en)
 if native or not ids then return end
 local label=lower(clean(GetAbilityName(ids[1])))
 if label~='' and label~=en then return label end
end
local function buildTerms()
 for name,translation in pairs(RU) do
  if name:match('^Major ') or name:match('^Minor ') or name=='Off Balance' or name=='Empower' or name=='Gallop' then
   local ids=M.EffectGroups.Members('buff:'..name)
   local en=lower(name)
   terms[#terms+1]={name=name,en=en,ru=lower(translation),localized=nativeLabel(ids or M.EffectGroups.Members('debuff:'..name),en),debuff=not ids and name~='Major Gallop'}
  end
 end
 sort(terms,function(a,b) return a.name<b.name end)
end
local function englishName(text,term)
 local i,j=text:find(term,1,true)
 while i do
  local left,right=text:sub(i-1,i-1),text:sub(j+1,j+1)
  if (i==1 or not left:match('[A-Za-z]')) and not right:match('[A-Za-z]') then return true end
  i,j=text:find(term,j+1,true)
 end
 return false
end
local function append(out,section,key,effect,source,where,description)
 local row=out.index[key]
 if not row then
  row={effect=effect,sources={},seen={}}
  out.index[key]=row
  local group=out[section]
  group[#group+1]=row
 end
 local ref=source..' - '..where
 if row.seen[ref] then return end
 row.seen[ref]=true
 row.sources[#row.sources+1]={name=source,where=where,detail=ref..'\n'..description}
end
local function named(out,section,source,where,desc,detail)
 local text=lower(desc)
 local found=false
 for _,term in ipairs(terms) do
  if (term.localized and text:find(term.localized,1,true)) or englishName(text,term.en) or (term.name~='Empower' and text:find(term.ru,1,true))
    or (term.name=='Empower' and (text:find('«усиление»',1,true) or text:find('эффект усиление',1,true)))
    or (term.name=='Minor Aegis' and text:find('малый эгид',1,true))
    or (term.name=='Off Balance' and (text:find('off%-balance') or text:find('из равновесия',1,true))) then
   local group=section==1 and term.debuff and 2 or section
   append(out,group,term.name,term.name,source,where,detail or desc)
   found=true
  end
 end
 return found
end
-- Resolve other client locales by the native names of known effect IDs.
-- Do not store translated labels in SavedVariables.
local function description(id)
 return clean(GetAbilityDescription(id,nil,'player'))
end
local barLabel=L('Панель ','Bar ')
-- Confirmed in the bar and purchased-passive reports. Only consulted for
-- a slotted skill or a purchased passive in a linked line.
local observed={
 [40094]={'Minor Berserk','Minor Resolve'},
 [35508]={'Major Vitality'},
 [61919]={'Major Savagery'},
 [45060]={'Minor Savagery'},
 [45071]={'Major Resolve'}
}
local enSources={
 [40094]='Combat Prayer',[35508]='Soul Siphon',[61919]='Merciless Resolve',
 [45060]='Hemorrhage',[45071]='Shadow Barrier',[36028]='Refreshing Path',
 [34727]='Healthy Offering'
}
local function skillName(id)
 if not native and enSources[id] then return enSources[id] end
 return clean(GetAbilityName(id))
end
local function skillEffects(out,section,id,name,where,extra)
 local desc=description(id)
 local detail=desc..extra
 named(out,section,name,where,desc,detail)
 for _,effect in ipairs(observed[id] or {}) do
  append(out,section,effect,effect,name,where,detail)
 end
end
local GetActiveHotbarCategory,IsPlayerInWerewolfForm=GetActiveHotbarCategory,IsPlayerInWerewolfForm
local GetPlayerCurseType,CURSE_TYPE_VAMPIRE=GetPlayerCurseType,CURSE_TYPE_VAMPIRE
local GetNumBuffs,GetUnitBuffInfo,GetAbilityIcon=GetNumBuffs,GetUnitBuffInfo,GetAbilityIcon
local wolfBar,tempBar=HOTBAR_CATEGORY_WEREWOLF,HOTBAR_CATEGORY_TEMPORARY
-- Blood Scion and its two morphs share this icon family. A vampire
-- stage or a slotted ultimate alone does not select the active bar.
local function scionIcon(icon)
 return icon:lower():find('ability_u26_vampire_06',1,true)
end
local function inScionForm()
 if GetPlayerCurseType()~=CURSE_TYPE_VAMPIRE then return false end
 for i=1,GetNumBuffs('player') do
  local _,_,_,_,_,icon,_,_,_,_,id=GetUnitBuffInfo('player',i)
  if scionIcon(icon) or (id>0 and scionIcon(GetAbilityIcon(id))) then return true end
 end
 return false
end
local function selectedBars()
 local current=GetActiveHotbarCategory()
 if current==wolfBar or IsPlayerInWerewolfForm() then
  return {wolfBar},L('Вервольф','Werewolf')
 end
 if (current==bars[1] or current==bars[2] or current==tempBar) and inScionForm() then
  return {current},L('Вампир','Vampire')
 end
 return bars
end
local function skills(out,selected,form)
 local lines,ordered={},{}
 local classById
 local function resolveLine(id)
  local t,line=GetSpecificSkillAbilityKeysByAbilityId(id)
  if t and t>0 and line and line>0 then return t,line end
  if not classById then
   classById={}
   for l=1,GetNumSkillLines(SKILL_TYPE_CLASS) do
    for i=1,GetNumSkillAbilities(SKILL_TYPE_CLASS,l) do
     local _,_,_,passive,_,bought=GetSkillAbilityInfo(SKILL_TYPE_CLASS,l,i)
     if bought and not passive then
      local activeId=GetSkillAbilityId(SKILL_TYPE_CLASS,l,i,false)
      if activeId>0 then classById[activeId]=l end
     end
    end
   end
  end
  return SKILL_TYPE_CLASS,classById[id]
 end
 for _,bar in ipairs(selected) do
  local b=bar==bars[1] and 1 or bar==bars[2] and 2 or form
  local prefix=(bar==wolfBar or bar==tempBar) and form or barLabel..b
  for slot=3,8 do
   local action=GetSlotType(slot,bar)
   local id=GetSlotBoundId(slot,bar)
   if id>0 and action==ACTION_TYPE_CRAFTED_ABILITY then
    id=GetAbilityIdForCraftedAbilityId(id)
   elseif action~=ACTION_TYPE_ABILITY then id=0 end
   if id>0 then
    local name=skillName(id)
    local where=prefix..' - '..(slot==8 and L('ультимейт','ultimate') or L('слот ','slot ')..(slot-2))
    skillEffects(out,1,id,name,where,'')
    local t,line=resolveLine(id)
    if t and t>0 and line and line>0 then
     local key=t..'/'..line
     if not lines[key] then
      lines[key]={t=t,line=line,slots={}}
      ordered[#ordered+1]=lines[key]
     end
     local slots=lines[key].slots
     slots[#slots+1]=name..' ('..b..'/'..(slot==8 and 'U' or slot-2)..')'
    end
   end
  end
 end
 for _,branch in ipairs(ordered) do
  local t,line=branch.t,branch.line
  local title=clean(GetSkillLineNameById(GetSkillLineId(t,line)))
  for i=1,GetNumSkillAbilities(t,line) do
   local _,_,_,passive,_,bought=GetSkillAbilityInfo(t,line,i)
   if passive and bought then
    local id=GetSkillAbilityId(t,line,i,false)
    if id>0 then
     skillEffects(out,3,id,skillName(id),title,'\n'..L('На панелях — ','Slotted — ')..concat(branch.slots,', '))
    end
   end
  end
 end
end
local masteryLabels={
 [263605]=L('Крит. урон и лечение','Critical damage and healing'),
 [263607]=L('Ресурсы группы','Group resources')
}
local function mastery(out,active)
 for _,meta in ipairs(M.all) do
  if active[meta.key] then
   local id=meta.passiveId
   local name=locale.title(meta.title)
   local desc=native and description(id) or ''
   if desc=='' then desc=L(name,meta.mechanic or name) end
   if not named(out,4,name,L('Мастерство','Mastery'),desc) then
    append(out,4,'mastery'..id,masteryLabels[id] or name,masteryLabels[id] and name or L('Мастерство класса','Class Mastery'),locale.classes[meta.class],desc)
   end
  end
 end
end
local function glyph(out,link,b,hand)
 local _,header,raw=GetItemLinkEnchantInfo(link)
 if not raw or raw=='' then return end
 local text=lower(clean(header..' '..raw))
 local source=clean(GetItemLinkName(link))
 local where=barLabel..b..(hand and L(' - доп. рука',' - off hand') or L(' - осн. рука',' - main hand'))
 local desc=clean(header)..'\n'..clean(raw)
 if named(out,5,source,where,desc) then return end
 local name
 if text:find('crusher',1,true) or text:find('сокруш',1,true) or text:find('крушител',1,true) then name='Crusher'
 elseif text:find('weakening',1,true) or text:find('ослаблен',1,true) then name='Weakening'
 elseif text:find('weapon damage',1,true) or text:find('сила оружия',1,true) or text:find('силу оружия',1,true) then
  name=L('Сила оружия и магии','Weapon and Spell Damage')
 elseif text:find('hardening',1,true) or text:find('щит',1,true) then name=L('Щит','Damage shield') end
 if name then append(out,5,name,name,source,where,desc) end
end
local setLabels={
 [770]=L('Запас сил и магии','Max Stamina and Magicka'),
 [650]=L('Суперспособность','Ultimate gain')
}
local function uniqueBonus(desc)
 local text=lower(desc)
 for _,word in ipairs({'when ','while ','after ','grants ','gain ','applies ','reduces ','increases ','restore ','damage shield','every ','you and ','your group','при ','когда ','после ','пока ','получаете','накладыва','увеличива','уменьша','восстана','союзник','групп','созда','кажды','щит '}) do
  if text:find(word,1,true) then return true end
 end
 return false
end
local enSets={[738]='Blind',[770]="Perfected Xoryn's Masterpiece",[650]="Perfected Pillager's Profit"}
local function equipment(out,collect)
 local sets,ordered={},{}
 local function item(slot,b)
  local link=GetItemLink(BAG_WORN,slot,LINK_STYLE_DEFAULT)
  if link=='' then return end
  if b and out then glyph(out,link,b,slot==weapons[2] or slot==weapons[4]) end
  local has,name,n,_,_,id,perfect=GetItemLinkSetInfo(link,true)
  if not has then return end
  local s=sets[id]
  if not s then
   s={0,0,link=link,name=(not native and enSets[id]) or clean(name),n=n,perfect=perfect,id=id}
   sets[id]=s
   ordered[#ordered+1]=s
  end
  local weight=b and double[GetItemLinkWeaponType(link)] and 2 or 1
  for j=1,2 do if not b or j==b then s[j]=s[j]+weight end end
 end
 for _,slot in ipairs(worn) do item(slot) end
 for i,slot in ipairs(weapons) do item(slot,i<=2 and 1 or 2) end
 for _,s in ipairs(ordered) do
  for i=1,s.n do
   local need,raw,perfected=GetItemLinkSetBonusInfo(s.link,true,i)
   if need<=max(s[1],s[2]) and (not perfected or s.perfect>=need) then
    if collect then
     collect(clean(raw),i==s.n and clean(s.name) or nil)
    else
     local where=need..L(' предм. - ',' pc - ')..(need<=min(s[1],s[2]) and L('обе панели','both bars') or barLabel..(s[1]>=need and 1 or 2))
     local desc=clean(raw)
     local found=named(out,5,s.name,where,desc)
     -- Omit plain stat lines. Preserve unique procs without a named buff.
     if not found and desc~='' and ((i==s.n and setLabels[s.id]) or uniqueBonus(desc)) then
      append(out,5,'set'..s.id..'/'..i,(i==s.n and setLabels[s.id]) or L('Бонус комплекта','Set bonus'),s.name,where,desc)
     end
    end
   end
  end
 end
end

function Report.Scan(active)
 if #terms==0 then buildTerms() end
 local out={index={}}
 for i=1,#sections do out[i]={} end
 local selected,form=selectedBars()
 skills(out,selected,form)
 mastery(out,active)
 equipment(out)
 local rows={}
 for i,group in ipairs(out) do
  if #group>0 then
   rows[#rows+1]={heading=sections[i]}
   for _,row in ipairs(group) do rows[#rows+1]=row end
  end
 end
 return rows,form
end

local ALIGN=TEXT_ALIGN_CENTER
local function createWindow(parent,Label,Button,Background,active)
 local win=WM:CreateTopLevelWindow('RamaladniSelfReportWindow')
 win:SetDimensions(775,936)
 local side=parent:GetLeft()+1558<=root:GetWidth() and 784 or -784
 win:SetAnchor(TL,root,TL,parent:GetLeft()+side,parent:GetTop())
 win:SetClampedToScreen(true)
 win:SetMovable(true)
 win:SetMouseEnabled(true)
 win:SetDrawLayer(DL_OVERLAY)
 win:SetHidden(true)
 local bg=Background(nil,win)
 bg:SetCenterColor(.017,.021,.033,.96)
 local frame=WM:CreateControl(nil,win,CT_TEXTURE)
 frame:SetAnchorFill(win)
 frame:SetTexture('Ramaladni_buff_debuff_tracker/textures/panel_frame.dds')
 frame:SetMouseEnabled(false)
 local function center(text,x,y,w,font)
  local label=Label(win,text,x,y,w,30,font)
  label:SetHorizontalAlignment(ALIGN)
  return label
 end
 center('Copyright © 2026 Northknightwest (Ramaladni).',90,14,595,'ZoFontGameSmall')
 local title=L('RAMALADNI — МОИ БАФФЫ И ДЕБАФФЫ','RAMALADNI — SELF BUFF / DEBUFF')
 local heading=center(title,75,48,625,'ZoFontGameBold')
 Label(win,L('Эффект','Effect'),32,101,210,26,'ZoFontGameBold')
 Label(win,L('Источник','Source'),262,101,250,26,'ZoFontGameBold')
 Label(win,L('Панель или условие','Bar or condition'),520,101,225,26,'ZoFontGameBold')
 local count=21
 local pool,rows,start={}, {},1
 local page=center('',264,880,145,'ZoFontGame')
 local showing=false
 local function hideTip()
  if showing then clearTip(tip);showing=false end
 end
 local function hover(control)
  local row=control.row
  if not row or row.heading then return end
  local above=control:GetTop()>root:GetHeight()/2
  initTip(tip,control,above and BOTTOM or TOP,0,0,above and TOP or BOTTOM)
  showing=true
  tip:AddLine(locale.effect(row.effect),'ZoFontGameBold',.94,.8,.52)
  for _,source in ipairs(row.sources) do tip:AddLine(source.detail,'ZoFontGame',1,1,1) end
  control.effect:SetColor(1,.81,.48,1)
 end
 local function leave(control)
  hideTip()
  control.effect:SetColor(.93,.92,.88,1)
 end
 local function draw(first)
  hideTip()
  start=max(1,min(first,max(1,#rows-count+1)))
  for i,c in ipairs(pool) do
   local r=rows[start+i-1]
   c.row=r
   c:SetHidden(not r)
   if r then
    c:SetMouseEnabled(not r.heading)
    c.effect:SetWidth(r.heading and 700 or 224)
    c.effect:SetText(r.heading or locale.effect(r.effect))
    if r.heading then
     c.effect:SetColor(.92,.78,.52,1)
     c.source:SetText('')
     c.where:SetText('')
    else
     c.effect:SetColor(.93,.92,.88,1)
     local firstSource=r.sources[1]
     c.source:SetText((#r.sources>1 and '+'..(#r.sources-1)..'  ' or '')..firstSource.name)
     c.where:SetText(firstSource.where)
    end
   end
  end
  page:SetText(start..'–'..min(#rows,start+count-1)..' / '..#rows)
 end
 local function wheel(_,delta) draw(start-delta*3) end
 for i=1,count do
  local c=WM:CreateControl(nil,win,CT_CONTROL)
  pool[i]=c
  c:SetAnchor(TL,win,TL,32,135+(i-1)*33)
  c:SetDimensions(715,33)
  c.effect=Label(c,'',0,2,224,29,'ZoFontGameBold')
  c.source=Label(c,'',230,2,252,29,'ZoFontGame')
  c.where=Label(c,'',488,2,225,29,'ZoFontGameSmall')
  c.where:SetColor(.81,.79,.72,1)
  c:SetHandler('OnMouseEnter',hover)
  c:SetHandler('OnMouseExit',leave)
  c:SetHandler('OnMouseWheel',wheel)
 end
 local function refresh()
  local form
  rows,form=Report.Scan(active())
  heading:SetText(form and title..' ('..form..')' or title)
  if #rows==0 then rows[1]={heading=L('Эффекты не найдены','No matching effects')} end
  draw(1)
 end
 local function close() scene:HideTopLevel(win) end
 Label(win,L('Наведи курсор на строку, чтобы увидеть источники и условия.','Hover over a row to see all sources and conditions.'),32,838,710,27,'ZoFontGameSmall')
 Button('RamaladniSelfX',win,'X',723,15,30,30,close)
 Button('RamaladniSelfUpdate',win,L('Обновить','Refresh'),32,878,155,35,refresh)
 Button('RamaladniSelfPrev',win,'<',204,878,52,35,function() draw(start-count+1) end)
 Button('RamaladniSelfNext',win,'>',418,878,52,35,function() draw(start+count-1) end)
 Button('RamaladniSelfClose',win,L('Закрыть','Close'),555,878,187,35,close)
 win:SetHandler('OnHide',hideTip)
 win:SetHandler('OnMouseWheel',wheel)
 scene:RegisterTopLevel(win,false)
 return win,refresh
end
function Report.Attach(parent,Label,Button,Background,hideResults,active)
 local win,refresh
 Button('RamaladniSelfOpen',parent,L('Мои баффы и дебаффы','Self Buff / Debuff'),493,390,241,34,function()
  hideResults()
  if not win then win,refresh=createWindow(parent,Label,Button,Background,active) end
  if win:IsHidden() then
   refresh()
   scene:ShowTopLevel(win)
  else scene:HideTopLevel(win) end
 end)
 function Report.Hide()
  if win and not win:IsHidden() then scene:HideTopLevel(win) end
 end
end
