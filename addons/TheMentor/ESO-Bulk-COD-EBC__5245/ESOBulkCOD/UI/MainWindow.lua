local E=ESOBulkCOD
local U={}; E.UI=U
local tabs={'Inventory','Packages','Send','History','Settings','Help'}
local modes={'SUGGESTED','AVERAGE','MINIMUM','SALE_AVERAGE','MANUAL'}
local cats={'All','MATERIALS','EQUIPMENT','MOTIFS_STYLE_PAGES','RECIPES_PLANS','CONSUMABLES','OTHER'}
local qualities={{name='All'}}
local qColors={}
for _,q in ipairs({{'TRASH','Trash',{.6,.6,.6,1}},{'NORMAL','Normal',{.89,.9,.92,1}},{'MAGIC','Fine',{.38,.8,.42,1}},{'ARCANE','Superior',{.35,.61,1,1}},{'ARTIFACT','Epic',{.75,.48,.94,1}},{'LEGENDARY','Legendary',{.84,.72,.44,1}},{'MYTHIC_OVERRIDE','Mythic',{1,.55,.22,1}}}) do
 local f=_G['ITEM_FUNCTIONAL_QUALITY_'..q[1]]; local d=_G['ITEM_DISPLAY_QUALITY_'..q[1]]
 if type(f)=='number' then qualities[#qualities+1]={name=q[2],quality=f} elseif q[1]=='MYTHIC_OVERRIDE' and type(d)=='number' then qualities[#qualities+1]={name=q[2],displayQuality=d} end
 if type(d)=='number' then qColors[d]=q[3] end
end
local sorts={'name','quantity','quality','slot','unit','value'}
local styles={'SHORT','DETAILED','DISCOUNT'}
local gold={229/255,194/255,123/255,1}; local white={222/255,222/255,222/255,1}; local muted={.65,.69,.74,1}
local warn={1,193/255,102/255,1}; local blocked={1,.4,.4,1}; local success={112/255,214/255,155/255,1}
local feeColor={1,136/255,128/255,1}
local function netColor(n) return type(n)~='number' and warn or n>0 and success or n<0 and blocked or white end
local function costColor(n) return type(n)~='number' and warn or n>0 and feeColor or white end
local function paidColor(n) return type(n)=='number' and n>0 and success or white end
local function pendingColor(n) return type(n)=='number' and n>0 and warn or white end
local function statusColor(status)
 if status=="STOPPED" or status=="FAILED" or status=="UNKNOWN" or status=="RECOVERY_REQUIRED" then return blocked end
 if status=="PENDING" or status=="RETURNED" or status=="SENDING" or status=="AWAITING_CONFIRMATION" or status=="ACKNOWLEDGED" or status=="MANUAL_SENT" then return warn end
 if status=="PAID" or status=="SENT" or status=="COMPLETED" then return success end
 return white
end
local unpack=unpack or table.unpack
local W,H=1010,720
local state={tab='Inventory',page=1,query='',category=1,quality=1,sort=1,descending=false,eligible=true,selectedOnly=false,priceFilter=1,minPrice='',maxPrice='',minQty='',maxQty='',manual={},name='',recipient='',mode='SUGGESTED',pct='100',fixed='',postage='SELLER_PAYS',style=1,links=true,adIndex=1,evidence='',paymentAmount='',decisions={},recoveryStatus='MANUAL_UNSENT',archiveText='',sendText='',note='Scan your backpack to start. Open an empty Send Mail window before sending.'}
U.state=state
local window,pool,used,createError
local sceneRegistered=false
-- Optional per-account/server UI preferences. Missing legacy fields use safe defaults.
-- Only a user drag (or explicit preference change/reset) writes the manual position.
local manualX,manualY,autoPlaced,placing,mailSeen=nil,nil,false,false,false
local function finite(n) return type(n)=='number' and n==n and n~=math.huge and n~=-math.huge end
local function windowPrefs()
 local s=E.storage.settings
 if type(s.windowPreferences)~='table' then s.windowPreferences={} end
 local p=s.windowPreferences
 if type(p.remember)~='boolean' then p.remember=true end
 if type(p.autoPosition)~='boolean' then p.autoPosition=false end
 return p
end
local function rect(c)
 if not c then return end
 local ok,l,t,r,b=pcall(function() return c:GetLeft(),c:GetTop(),c:GetRight(),c:GetBottom() end)
 if ok and finite(l) and finite(t) and finite(r) and finite(b) and r>l and b>t then return l,t,r,b end
end
local function bounds()
 local gw,gh=GuiRoot:GetDimensions()
 local l,t,r,b=rect(window)
 if not l or not finite(gw) or not finite(gh) or gw<=0 or gh<=0 then return end
 return gw,gh,r-l,b-t,l,t
end
local function anchor(x,y)
 local gw,gh,w,h=bounds()
 if not gw or not finite(x) or not finite(y) then return false end
 x=math.max(0,math.min(x,math.max(0,gw-w))); y=math.max(0,math.min(y,math.max(0,gh-h)))
 placing=true
 local ok=pcall(function() window:ClearAnchors(); window:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y) end)
 placing=false
 return ok
end
local function restoreManual()
 local gw,gh,w,h=bounds(); if not gw then return end
 local x,y=manualX,manualY
 if not finite(x) or not finite(y) then x,y=(gw-w)/2,(gh-h)/2 end
 if anchor(x,y) then autoPlaced=false end
end
local function saveManual()
 if placing or not window or window:IsHidden() then return end
 local x,y=rect(window); if not x then return end
 manualX,manualY=x,y; autoPlaced=false
 local p=windowPrefs()
 if p.remember then p.x,p.y=x,y end
end
local function syncMailPosition()
 if not window or window:IsHidden() then return end
 local p=windowPrefs()
 local ok,shown,hidden=pcall(function()
  local st=MAIL_SEND_SCENE:GetState()
  return st==SCENE_SHOWN,st==SCENE_HIDDEN
 end)
 if not p.autoPosition or (ok and hidden) then mailSeen=false; if autoPlaced then restoreManual() end; return end
 if not ok or not shown or mailSeen then return end
 local ml,mt,mr,mb=rect(MAIL_SEND and MAIL_SEND.control)
 local gw,gh,w,h,l,t=bounds()
 if not ml or not gw then return end
 mailSeen=true
 -- The compose panel is the left edge of native keyboard mail; its item list is to its right.
 -- Conservatively reserve the right-hand strip while the native compose scene is shown.
 if l<gw and l+w>ml and t<mb and t+h>mt then
  local x=ml-w-12
  if x>=0 and anchor(x,t) then autoPlaced=true end
 end
end
local function setupPosition()
 local p=windowPrefs()
 if p.remember and finite(p.x) and finite(p.y) then manualX,manualY=p.x,p.y end
 window:SetHandler('OnMoveStop',saveManual)
 -- No native input/scene changes: observe mail visibility only.
 if MAIL_SEND_SCENE and type(MAIL_SEND_SCENE.RegisterCallback)=='function' then
  pcall(function() MAIL_SEND_SCENE:RegisterCallback('StateChange',function(_,newState)
   if newState==SCENE_SHOWN or newState==SCENE_HIDDEN then syncMailPosition() end
  end) end)
 end
end
local function releaseEdit(c)
 c:LoseFocus(); c:SetKeyboardEnabled(false)
end
local function releaseEdits()
 if pool then for _,c in ipairs(pool.EDITBOX or {}) do releaseEdit(c) end end
end
local function clean(s) return tostring(s or ''):gsub('[%c|]',' ') end
local num=E.Text.Number
local message=E.Text.Message
-- Shipment completion and manual COD settlement are independent. Derive a
-- read-only History presentation; never replace the persisted dispatch state.
local function historyStatus(t)
 if t.state=='CANCELLED' then
  local sent=0; for _,l in ipairs(t.letters) do if l.status=='SENT' then sent=sent+1 end end
  return 'Cancelled | '..sent..'/'..#t.letters..' sent',sent>0 and warn or muted
 end
 if t.state~='COMPLETED' then return message(t.state),statusColor(t.state) end
 local total,paid,returned=#t.letters,0,0
 for _,l in ipairs(t.letters) do
  if l.paymentStatus=='PAID' then paid=paid+1
  elseif l.paymentStatus=='RETURNED' then returned=returned+1 end
 end
 local suffix=' | '..paid..'/'..total..' paid'
 if returned>0 then suffix=suffix..' | '..returned..' returned' end
 if paid==total and total>0 then return 'Completed'..suffix,success end
 if paid+returned==total then
  return (paid==0 and 'Returned' or 'Closed with returns')..suffix,warn
 end
 return (paid>0 and 'Partially paid' or 'Awaiting payment')..suffix,warn
end
local function itemName(s) return clean(E.Text.ItemName(s)) end
local function cycle(list,i) return i%#list+1 end
local function setNote(s,severity) state.note=tostring(s or ''); state.noteSeverity=severity; state.lastError=nil end
local function fail(e)
 local issue=E.Inventory.LastIssue(); local detail=''
 if issue and issue.reason==e then detail=' Item: '..itemName(issue.name)..' (slot '..issue.slot..').' end
 setNote('STOP: '..message(e)..detail,blocked); state.lastError=e
 if E.storage.settings.debug then E.Print(tostring(e)) end
 return false
end
local function refresh() U.Render() end
local function change(k,v) state[k]=v; state.page=1; refresh() end
local function go(tab) if E.controlledQA and tab~='Send' and E.Mail.QAState()=='ARMED' then E.Mail.Disarm() end; state.tab=tab; state.page=1; state.sendText=''; state.cancelKey=nil; setNote(''); refresh() end
local function control(kind,x,y,w,h)
 used[kind]=(used[kind] or 0)+1
 pool[kind]=pool[kind] or {}
 local idx=used[kind]; local c=pool[kind][idx]
 if not c then c=WINDOW_MANAGER:CreateControl('ESOBulkCODWindow'..kind..idx,window,_G['CT_'..kind]); pool[kind][idx]=c end
 c:ClearAnchors(); c:SetAnchor(TOPLEFT,window,TOPLEFT,x,y); c:SetDimensions(w,h)
 c:SetDrawLayer(kind=='BACKDROP' and DL_BACKGROUND or DL_CONTROLS); c:SetDrawLevel(idx); c:SetHidden(false); return c
end
local function label(x,y,w,h,text,color,font,align)
 local c=control('LABEL',x,y,w,h); c:SetFont(font or 'ZoFontGame'); c:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT); c:SetVerticalAlignment(TEXT_ALIGN_CENTER); c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS); c:SetColor(unpack(color or white)); c:SetMaxLineCount(math.max(1,math.floor(h/20))); c:SetText(tostring(text or '')); return c
end
local function money(x,y,w,h,caption,n,color,deduction)
 local value=deduction and type(n)=='number' and -n or n
 return label(x,y,w,h,(caption~='' and caption..' ' or '')..num(value)..' g',color)
end
local function notice(x,y,w,h,text,color)
 return label(x,y,w,h,text,color or warn,'ZoFontGame')
end
local function box(x,y,w,h,r,g,b,a)
 local c=control('BACKDROP',x,y,w,h); c:SetCenterColor(r,g,b,a or 1); c:SetEdgeColor(.29,.30,.32,1); return c
end
local function button(x,y,w,h,text,fn,enabled)
 box(x,y,w,h,.14,.15,.18,1)
 local c=control('BUTTON',x,y,w,h); c:SetFont('ZoFontGame'); c:SetHorizontalAlignment(TEXT_ALIGN_CENTER); c:SetVerticalAlignment(TEXT_ALIGN_CENTER); c:SetMouseEnabled(true); c:SetText(text); c:SetNormalFontColor(unpack(gold)); c:SetMouseOverFontColor(1,.93,.75,1); c:SetDisabledFontColor(.42,.43,.45,1); c:SetEnabled(enabled~=false)
 c:SetHandler('OnClicked',function() if enabled==false then return end; local ok,err=pcall(fn); if not ok then fail('UI_ACTION_FAILED'); E.Print(err); refresh() end end); return c
end
local function edit(x,y,w,h,key,max)
 box(x,y,w,h,.08,.09,.11,1)
 local c=control('EDITBOX',x+5,y+2,w-10,h-4); c:SetFont('ZoFontGame'); c:SetColor(unpack(white)); c:SetMaxInputChars(max or 80); c:SetMultiLine(false); c:SetNewLineEnabled(false); c:SetMouseEnabled(true); c:SetEditEnabled(true); c:SetKeyboardEnabled(false)
 c:SetHandler('OnMouseDown',function(self,mouseButton) if mouseButton==MOUSE_BUTTON_INDEX_LEFT then releaseEdits(); self:SetKeyboardEnabled(true); self:TakeFocus() end end)
 c:SetHandler('OnFocusLost',function(self) self:SetKeyboardEnabled(false) end)
 c:SetHandler('OnEscape',releaseEdit)
 c:SetHandler('OnTextChanged',nil); c:SetText(tostring(state[key] or ''),true)
 c:SetHandler('OnTextChanged',function(self) state[key]=self:GetText() end)
 c:SetHandler('OnEnter',releaseEdit); return c
end
local function paged(rows,size)
 local pages=math.max(1,math.ceil(#rows/size)); state.page=math.min(math.max(1,state.page),pages)
 local out={}; for i=(state.page-1)*size+1,math.min(state.page*size,#rows) do out[#out+1]=rows[i] end
 button(20,624,90,30,'Previous',function() state.page=math.max(1,state.page-1); refresh() end,state.page>1)
 label(120,624,220,30,'Page '..state.page..' / '..pages..'  ('..#rows..')',muted,nil,TEXT_ALIGN_CENTER)
 button(350,624,90,30,'Next',function() state.page=state.page+1; refresh() end,state.page<pages)
 return out
end
local function optNumber(s) if s=='' then return nil end; return tonumber(s) or false end
local function filter()
 local f={query=state.query,eligibleOnly=state.eligible,selectedOnly=state.selectedOnly,sort=sorts[state.sort],descending=state.descending}
 if cats[state.category]~='All' then f.category=cats[state.category] end
 f.itemType=state.itemType
 local quality=qualities[state.quality]; f.quality=quality.quality; f.displayQuality=quality.displayQuality
 f.minQuantity=optNumber(state.minQty); f.maxQuantity=optNumber(state.maxQty)
 if f.sort=='unit' or f.sort=='value' then f.sort='slot' end
 local p={minUnit=optNumber(state.minPrice),maxUnit=optNumber(state.maxPrice),descending=state.descending}
 if state.priceFilter~=1 then p.hasPrice=state.priceFilter==2 end
 if sorts[state.sort]=='unit' or sorts[state.sort]=='value' then p.sort=sorts[state.sort] end
 return f,p
end
local function options()
 local refs,e=E.Inventory.GetSelected(); if not refs then return nil,e end
 local o={mode=state.mode,manual={}}
 for _,r in ipairs(refs) do if state.manual[r.uniqueId]~=nil then o.manual[r.uniqueId]=state.manual[r.uniqueId] end end
 if state.fixed~='' then o.fixedPrice=tonumber(state.fixed) or false else o.percentage=tonumber(state.pct) or false end
 return o
end
local function currentPackage() if not state.packageId then return nil,'SELECT_PACKAGE' end; return E.Packages.Get(state.packageId) end
local function packageChanged(p,e)
 if not p then return fail(e) end
 state.packageId=p.id; state.packageRevision=p.revision; state.plan=nil; state.detailMail=nil; state.ads=nil; state.adIndex=1; setNote('Saved '..p.id..' revision '..p.revision,success); return true
end
local function packageAtRevision()
 local p,e=currentPackage(); if not p then return nil,e end
 if p.revision~=state.packageRevision then return nil,'REVISION_CONFLICT_RESELECT' end
 return p
end
local function selectPackage(p)
 state.packageId=p.id; state.packageRevision=p.revision; state.name=p.name; state.recipient=p.recipient or ''; state.plan=nil; state.detailMail=nil; state.ads=nil; state.adIndex=1; setNote('Selected '..p.id..' revision '..p.revision)
end
local function restorePackage(p)
 local v,e=E.Packages.Revalidate(p.id,p.revision,true); if not v then return fail(e) end
 state.manual={}; for _,q in ipairs(v.valuation.rows) do if q.source=='MANUAL' then state.manual[q.item.uniqueId]=q.unitPrice end end
 state.mode=v.valuation.mode; state.pct=tostring(v.valuation.percentage or 100); state.fixed=v.valuation.fixedPrice and tostring(v.valuation.fixedPrice) or ''
 state.query=''; state.category=1; state.quality=1; state.itemType=nil; state.priceFilter=1; state.minPrice=''; state.maxPrice=''; state.minQty=''; state.maxQty=''; state.selectedOnly=true; state.eligible=true
 state.tab='Inventory'; state.page=1; setNote('WARNING: Selection restored. Replacing will reprice and clear buyer.',warn); return true
end
local function inv()
 label(20,93,135,24,'Search / filters',gold); edit(150,90,240,30,'query'); button(398,90,76,30,'Apply',function() state.page=1; refresh() end)
 button(482,90,200,30,'Category: '..({All='All',MATERIALS='Materials',EQUIPMENT='Equipment',MOTIFS_STYLE_PAGES='Motifs / Styles',RECIPES_PLANS='Recipes / Plans',CONSUMABLES='Consumables',OTHER='Other'})[cats[state.category]],function() change('category',cycle(cats,state.category)) end)
 button(690,90,142,30,'Quality: '..qualities[state.quality].name,function() change('quality',cycle(qualities,state.quality)) end)
 button(840,90,150,30,'Scan backpack',function() local s,e=E.Inventory.Scan(); if not s then fail(e) else state.manual={}; state.itemType=nil; state.page=1; setNote('Scanned '..s.observedStacks..' stacks; eligible '..s.eligibleStacks..'; errors '..s.readErrors..'. Selection cleared.') end; refresh() end)
 button(20,126,150,30,state.eligible and 'Eligible only' or 'All items',function() change('eligible',not state.eligible) end)
 button(178,126,150,30,state.selectedOnly and 'Selected only' or 'All selections',function() change('selectedOnly',not state.selectedOnly) end)
 button(336,126,150,30,'Sort: '..sorts[state.sort],function() change('sort',cycle(sorts,state.sort)) end)
 button(494,126,90,30,state.descending and 'Desc' or 'Asc',function() change('descending',not state.descending) end)
 button(592,126,180,30,'Price: '..({'All','Has TTC','Missing TTC'})[state.priceFilter],function() change('priceFilter',state.priceFilter%3+1) end)
 button(780,126,210,30,'Clear selection',function() E.Inventory.ClearSelection(); state.manual={}; refresh() end)
 label(20,166,90,24,'Qty min/max',muted); edit(115,162,80,30,'minQty',12); edit(200,162,80,30,'maxQty',12)
 label(294,166,100,24,'Unit min/max',muted); edit(398,162,95,30,'minPrice',16); edit(498,162,95,30,'maxPrice',16)
 button(605,162,190,30,'Source: '..message(state.mode),function() local i=1; for j,v in ipairs(modes) do if v==state.mode then i=j end end; change('mode',modes[cycle(modes,i)]) end)
 -- Exact native type, independent of the broad category filter. Build choices from this snapshot.
 local typeRows=E.Inventory.Filter({eligibleOnly=false,sort='slot'}) or {}; local types,seen={},{}
 for _,r in ipairs(typeRows) do if type(r.itemType)=='number' and not seen[r.itemType] then seen[r.itemType]=true; types[#types+1]=r.itemType end end
 table.sort(types)
 local typeName='All'; if state.itemType then
  local ok,name=pcall(function() return GetString('SI_ITEMTYPE',state.itemType) end)
  typeName=ok and type(name)=='string' and name~='' and clean(name) or ('#'..state.itemType)
 end
 button(803,162,187,30,'Item type: '..typeName,function()
  local i=0; for j,v in ipairs(types) do if state.itemType==v then i=j; break end end
  change('itemType',types[i+1])
 end,#types>0)
 
 local f,p=filter(); local rows,e=E.Pricing.FilterInventory(f,p,{mode=state.mode})
 local s=E.Inventory.Summary(); label(20,202,970,24,s and ('Selected '..s.selectedStacks..' stacks / '..s.selectedQuantity..' items | Snapshot: '..s.observedStacks..' | Eligible: '..s.eligibleStacks..' | '..(s.mailReason and ('BLOCKED: '..message(s.mailReason)) or 'Eligibility checked')) or 'Scan first.',s and s.mailReason and blocked or muted)
 label(20,231,48,24,'Pick',gold); label(100,231,320,24,'Item / status',gold); label(420,231,55,24,'Qty',gold,nil,TEXT_ALIGN_RIGHT); label(481,231,110,24,'TTC / unit',gold,nil,TEXT_ALIGN_RIGHT); label(600,231,132,24,'Stack value',gold,nil,TEXT_ALIGN_RIGHT); label(744,231,108,24,'Manual / unit',gold)
 if not rows then notice(20,270,970,40,'BLOCKED: '..message(e),blocked); rows={} end
 local rowHeight=state.eligible and 30 or 48
 for j,q in ipairs(paged(rows,state.eligible and 10 or 6)) do
  local r=q.item; local y=260+(j-1)*rowHeight
  if r.selected then box(20,y,970,rowHeight-2,.16,.17,.13,1) else box(20,y,970,rowHeight-2,.10,.11,.13,1) end
  button(25,y+1,43,26,r.selected and '[x]' or '[ ]',function() local ok,err=E.Inventory.Select(r.slot,not r.selected); if not ok then fail(err) else if r.selected then state.manual[r.uniqueId]=nil end; setNote('Selection updated') end; refresh() end,r.eligible or r.selected)
  if type(r.icon)=='string' and r.icon~='' then local c=control('TEXTURE',72,y+1,26,26); c:SetTexture(r.icon) end
  local qualityColor=qColors[r.displayQuality] or white
  label(103,y+1,310,26,itemName(r.name),r.eligible and qualityColor or blocked,'ZoFontGameSmall')
  if not r.eligible and not state.eligible then notice(103,y+26,877,20,'BLOCKED: '..message(r.reason),blocked) end
  label(420,y+1,55,26,num(r.quantity),white,nil,TEXT_ALIGN_RIGHT)
  label(481,y+1,110,26,num(q.marketUnitPrice,2),q.marketUnitPrice and white or warn,'ZoFontGame',TEXT_ALIGN_RIGHT)
  local effective=(r.selected and state.manual[r.uniqueId]) or q.unitPrice
  label(600,y+1,132,26,num(effective and effective*r.quantity,2),effective and white or blocked,'ZoFontGame',TEXT_ALIGN_RIGHT)
  if r.selected and r.uniqueId then
   local key='manual:'..r.uniqueId; state[key]=state.manual[r.uniqueId] and tostring(state.manual[r.uniqueId]) or ''
   edit(744,y+1,103,26,key,20)
   button(852,y+1,62,26,'Set',function() local raw=state[key]; local n=tonumber(raw); if E.TTCAdapter.IsPrice(n) then state.manual[r.uniqueId]=n; setNote('Manual unit price set') else fail('INVALID_MANUAL_PRICE') end; refresh() end)
   button(920,y+1,65,26,'Clear',function() state.manual[r.uniqueId]=nil; setNote('Manual override removed'); refresh() end,state.manual[r.uniqueId]~=nil)
  end
 end
 button(20,569,175,30,'Select filtered',function()
  -- The filtered view may include excluded items; use only displayed eligible records.
  local ff,pp=filter(); local list,err=E.Pricing.FilterInventory(ff,pp,{mode=state.mode}); if not list then fail(err); refresh(); return end
  local added={}; for _,q in ipairs(list) do local r=q.item; if r.eligible and not r.selected then local ok,why=E.Inventory.Select(r.slot,true); if not ok then fail(why); for _,slot in ipairs(added) do E.Inventory.Select(slot,false) end; refresh(); return end; added[#added+1]=r.slot end end
  setNote('Selected '..#added..' additional eligible stacks'); refresh()
 end)
 label(207,574,110,24,'Market %',muted); edit(310,569,75,30,'pct',4); label(399,574,100,24,'Fixed gold',muted); edit(496,569,125,30,'fixed',16)
 button(632,569,150,30,'Value selection',function() local o,e=options(); local v,why; if o then v,why=E.Pricing.EvaluateSelected(o) end; if not v then fail(e or why) elseif v.missingStacks>0 then setNote('BLOCKED: '..v.missingStacks..' selected stack(s) have no price. Enter a manual price or remove them.',blocked) else setNote('Reference '..num(v.referenceValue,2)..' g | Proposed '..num(v.proposedPrice,0)..' g | Missing 0') end; refresh() end)
 button(790,569,200,30,'Packages / save',function() go('Packages') end)
 button(460,624,220,30,'Refresh selection',function()
  local r,e=E.Inventory.RefreshSelection()
  if not r then fail(e) else
   local kept={}; for id,price in pairs(state.manual) do if r.kept[id] then kept[id]=price end end; state.manual=kept
   state.page=1; state.plan=nil; state.ads=nil; state.sendText=''
   local text='Kept '..r.summary.selectedStacks..' stacks; removed '..#r.removed..'. Review selection and value again.'
   if #r.removed>0 then text=text..' First removed: '..itemName(r.removed[1].name) end
   setNote(text,#r.removed>0 and warn or nil)
  end; refresh()
 end,s~=nil and s.selectedStacks>0)
 label(690,624,300,30,'Stack value uses manual price if set.',muted,'ZoFontGameSmall')

end
local function packages()
 local rows,e=E.Packages.List(); if not rows then notice(20,105,970,40,'BLOCKED: '..message(e),blocked); return end
 local p=currentPackage()
 local selected=E.Inventory.Summary()
 label(20,93,970,24,'Saved drafts: '..#rows..' | Current inventory pick: '..(selected and selected.selectedStacks or 0)..' stacks | WARNING: No physical reservation',warn)
 for j,r in ipairs(paged(rows,6)) do
  local y=126+(j-1)*39; box(20,y,970,35,.10,.11,.13,1)
  button(25,y+2,83,30,r.id,function() selectPackage(r); refresh() end)
  label(122,y+5,365,28,clean(r.name)..'  [r'..r.revision..']',r.id==state.packageId and gold or white)
  label(490,y+5,120,28,r.valuation.stackCount..' stacks'); money(615,y+5,165,28,'',r.valuation.proposedPrice,r.valuation.ready and gold or blocked); label(785,y+5,190,28,clean(r.recipient or 'No buyer'),r.recipient and white or blocked)
 end
 if p then
  label(20,370,250,25,'Selected '..p.id..' | '..message(p.valuation.status),p.valuation.ready and white or blocked)
  money(275,370,230,25,'Base',p.valuation.proposedPrice,p.valuation.ready and gold or blocked)
  label(510,370,230,25,p.valuation.missingStacks..' missing prices',p.valuation.missingStacks>0 and blocked or white)
  if not p.recipient then label(745,370,245,25,'No buyer',blocked) end
 else label(20,370,970,25,'Select a saved draft, or create one from current inventory selection.',muted) end
 label(20,407,125,24,'Package name'); edit(150,402,360,32,'name',80)
 button(520,402,155,32,'Create from pick',function() local o,err=options(); if not o then fail(err) else local r,why=E.Packages.Create(state.name,o); if packageChanged(r,why) then state.recipient='' end end; refresh() end)
 button(685,402,135,32,'Rename',function() local r,err=packageAtRevision(); if r then packageChanged(E.Packages.Rename(r.id,r.revision,state.name)) else fail(err) end; refresh() end,p~=nil)
 button(830,402,160,32,'Restore selection',function() local r,err=packageAtRevision(); if r then restorePackage(r) else fail(err) end; refresh() end,p~=nil)
 label(20,449,125,24,'Buyer @account'); edit(150,444,360,32,'recipient',80)
 button(520,444,155,32,'Save buyer',function() local r,err=packageAtRevision(); if r then packageChanged(E.Packages.SetRecipient(r.id,r.revision,state.recipient~='' and state.recipient or nil)) else fail(err) end; refresh() end,p~=nil)
 button(685,444,170,32,'Replace / reprice',function() local r,err=packageAtRevision(); local o,why=options(); if r and o then if packageChanged(E.Packages.ReplaceSelection(r.id,r.revision,o)) then state.recipient=''; setNote('WARNING: Repriced; buyer cleared. Reconfirm buyer and price.',warn) end else fail(err or why) end; refresh() end,p~=nil)
 button(865,444,125,32,'Plan shipment',function() go('Send') end,p~=nil)
 label(20,489,970,23,'WARNING: Advertising uses saved price, full pack only. Review each line; no automatic posting.',warn)
 button(20,516,150,30,'Style: '..message(styles[state.style]),function() state.style=cycle(styles,state.style); state.ads=nil; refresh() end)
 button(178,516,140,30,state.links and 'Item links ON' or 'Item links OFF',function() state.links=not state.links; state.ads=nil; refresh() end)
 button(326,516,195,30,'Generate WTS',function() local r,err=packageAtRevision(); if r then local a,why=E.Advertising.Generate(r.id,r.revision,styles[state.style],state.links,state.postage); if a then state.ads=a; state.adIndex=1; setNote('Review advertisement before posting.') else state.ads=nil; fail(why) end else fail(err) end; refresh() end,p~=nil)
 button(529,516,150,30,'Postage: '..(state.postage=='SELLER_PAYS' and 'seller' or 'buyer'),function() state.postage=state.postage=='SELLER_PAYS' and 'BUYER_COVERS' or 'SELLER_PAYS'; state.ads=nil; state.plan=nil; refresh() end)
 button(687,516,120,30,'Next ad line',function() state.adIndex=state.adIndex%#state.ads+1; refresh() end,state.ads~=nil and #state.ads>1)
 button(815,516,175,30,'Fill Zone Chat',function()
  local r,err=packageAtRevision(); if not r then fail(err); refresh(); return end
  local ok,why=E.Advertising.FillZone(r.id,r.revision,styles[state.style],state.links,state.postage,state.adIndex,state.ads[state.adIndex]); if not ok then fail(why); refresh() else U.Hide() end
 end,p~=nil and state.ads~=nil)
 label(20,552,970,62,state.ads and state.ads[state.adIndex] or 'No advertisement generated.',state.ads and white or muted)
 label(460,629,195,24,'Type DELETE to remove:',warn); edit(660,624,125,30,'deleteText',12)
 button(795,624,195,30,'Delete selected draft',function() local r,err=packageAtRevision(); if state.deleteText~='DELETE' then fail('TYPE_DELETE') elseif r then local ok,why=E.Packages.Delete(r.id,r.revision); if ok then state.packageId=nil; state.packageRevision=nil; state.plan=nil; state.ads=nil; state.deleteText=''; setNote('Draft deleted; transaction history retained.') else fail(why) end else fail(err) end; refresh() end,p~=nil)
end
local function cancellationPanel(candidate)
 notice(20,512,970,22,'Cancel shipment? | '..candidate.total..' mails | '..candidate.sent..' sent | '..candidate.remaining..' to cancel',warn)
 notice(20,538,970,22,'Only a verified EBC draft is cleared. Sent letters cannot be recalled.',warn)
 notice(20,562,970,22,'Open Send Mail first. Unverified or edited drafts require manual clearing.',warn)
 notice(20,586,970,22,'Used revision retired. Create or revise a package for a new sale.',white)
 button(465,624,215,30,'Continue shipment',function() state.cancelKey=nil; refresh() end)
 button(690,624,300,30,'Confirm cancellation',function()
  local a,e=E.Recovery.Cancel(candidate.key,'CANCEL SHIPMENT')
  if not a then fail(e) else
   state.cancelKey=nil; state.plan=nil; state.detailMail=nil; state.sendText=''; state.page=1
   state.historyMode='HISTORY'; state.txKey=a.key; state.paySeq=nil
   setNote('Shipment cancelled. Sent letters retained. Use a new package revision.',success)
  end
  refresh()
 end)
end
local function shipment()
 local p=currentPackage(); local plan=state.plan; local active=E.Mail.Status()
 label(20,94,970,28,active and ('Operation '..tostring(active.key)..' | Buyer: '..clean(active.recipient)) or p and ('Package '..p.id..' r'..p.revision..' | '..clean(p.name)..' | Buyer: '..clean(p.recipient or 'Not assigned')) or 'Select a package on the Packages tab.',not active and (not p or not p.recipient) and blocked or gold)
 button(20,128,200,30,'Build fresh preview',function() if E.controlledQA and E.Mail.QAState()=='ARMED' then E.Mail.Disarm() end; local r,err=packageAtRevision(); if r then local a,why=E.Shipments.Build(r.id,r.revision,{postageMode=state.postage}); state.plan=a; state.sendText=''; state.detailMail=nil; state.page=1; if not a then fail(why) else setNote('WARNING: Estimated only; verify actual postage before approval.',warn) end else fail(err) end; refresh() end,p~=nil and not active)
 button(460,128,140,30,'Refresh status',function() syncMailPosition(); refresh() end)
 local mailState,canOpen=E.MailAdapter.ShortcutState()
 button(610,128,180,30,'Open Send Mail',function()
  local ok,why=E.MailAdapter.OpenSendMail()
  if ok then setNote('Mail opening requested. Review the native draft; refresh status.',warn)
  else setNote('BLOCKED: '..why,blocked) end
  refresh()
 end,canOpen)
 label(800,128,190,30,mailState,mailState=='Mail: Empty' and success or mailState=='Mail: Unavailable' and blocked or warn)
 button(230,128,220,30,'Postage: '..message(state.postage),function() if E.controlledQA and E.Mail.QAState()=='ARMED' then E.Mail.Disarm() end; state.postage=state.postage=='SELLER_PAYS' and 'BUYER_COVERS' or 'SELLER_PAYS'; state.plan=nil; state.detailMail=nil; state.ads=nil; refresh() end,not active)
 if active and active.letters and active.letters[active.sequence] then
  local current=active.letters[active.sequence]; label(20,170,970,26,'Current letter '..active.sequence..' / '..#active.letters..' | '..message(current.status),gold)
  for j,a in ipairs(paged(current.attachments,7)) do local y=208+(j-1)*43; box(20,y,970,39,.10,.11,.13,1); label(30,y+7,930,28,a.item.quantity..'x '..itemName(a.item.name)..' | slot '..a.item.slot) end
 elseif plan and state.detailMail and plan.letters[state.detailMail] then
  local l=plan.letters[state.detailMail]
  label(20,170,240,28,'Mail '..l.sequence..' / '..plan.mailCount..' | '..l.attachmentCount..' stacks',white)
  money(265,170,250,28,'Est. COD',l.estimatedCOD,gold)
  money(520,170,220,28,'Est. fee',l.estimatedPostage,costColor(l.estimatedPostage),true)
  money(745,170,245,28,'Est. net',l.estimatedNet,netColor(l.estimatedNet))
  button(20,203,210,30,'Back to shipment overview',function() state.detailMail=nil; state.page=1; refresh() end)
  for j,a in ipairs(paged(l.attachments,6)) do local y=240+(j-1)*43; box(20,y,970,39,.10,.11,.13,1); label(30,y+2,700,34,a.item.quantity..'x '..itemName(a.item.name)); label(735,y+2,250,34,'Ref '..num(a.referenceValue)..' g | Slot '..a.item.slot,muted,'ZoFontGameSmall',TEXT_ALIGN_RIGHT) end
 elseif plan then
  label(20,164,260,30,plan.mailCount..' mails | '..plan.stackCount..' stacks',white)
  money(285,164,205,30,'Base',plan.basePrice,gold)
  money(495,164,245,30,'Est. COD',plan.estimatedTotalCOD,gold)
  money(745,164,245,30,'Est. net',plan.estimatedNet,netColor(plan.estimatedNet))
  money(20,194,260,20,'Est. fee',plan.estimatedTotalPostage,costColor(plan.estimatedTotalPostage),true)
  notice(285,194,705,20,'WARNING: Estimated fees; server COD maximum unverified.',warn)
  notice(20,218,970,20,'No reservation. Partial payment possible.',warn)
  for j,l in ipairs(paged(plan.letters,4)) do
   local y=240+(j-1)*70; box(20,y,970,66,.10,.11,.13,1)
   label(30,y+3,155,24,'Mail '..l.sequence..' | '..l.attachmentCount..' stacks',white)
   money(190,y+3,150,24,'Base',l.baseCOD,gold)
   money(345,y+3,185,24,'Est. COD',l.estimatedCOD,gold)
   money(535,y+3,155,24,'Fee',l.estimatedPostage,costColor(l.estimatedPostage),true)
   money(695,y+3,160,24,'Net',l.estimatedNet,netColor(l.estimatedNet))
   button(860,y+3,125,28,'View items',function() state.detailMail=l.sequence; state.page=1; refresh() end)
   local first=l.attachments[1]; local names=first and (first.item.quantity..'x '..itemName(first.item.name)) or ''
   if #l.attachments>1 then names=names..' | + '..(#l.attachments-1)..' more (View items)' end
   label(30,y+29,950,35,names,white)
  end
 else label(20,173,970,50,'No shipment preview. Build a fresh plan from the selected package.',muted) end
 if active then
  local candidate=E.Recovery.CancelPreview()
  if state.cancelKey and (not candidate or state.cancelKey~=candidate.key) then state.cancelKey=nil end
  if candidate and state.cancelKey==candidate.key then cancellationPanel(candidate); return end
  local l=active.letters and active.letters[active.sequence]; local r=l and l.review
  notice(20,512,970,40,'Controller: '..message(active.state)..' | Letter '..tostring(active.sequence)..' | '..message(active.reason),statusColor(active.state))
  if r then
   label(20,552,970,20,'ACTUAL review: '..clean(r.recipient)..(r.priceChanged and ' | WARNING: PRICE CHANGED' or ''),r.priceChanged and warn or white)
   money(20,572,230,20,'COD',r.cod,gold)
   money(255,572,230,20,'Fee',r.fee,costColor(r.fee),true)
   money(490,572,230,20,'Net',r.net,netColor(r.net))
   money(725,572,265,20,'Projected total',r.projectedTotalCOD,gold)
  end
  if active.state=='READY' then button(465,624,165,30,'Prepare next mail',function() local a,e=E.Mail.Prepare(); if not a then fail(e) else state.sendText=''; setNote('Review actual letter and buyer price.') end; refresh() end,E.mailEnabled)
  elseif active.state=='AWAITING_CONFIRMATION' and r then
   notice(20,592,970,30,'WARNING: Buyer must agree to actual COD and projected total; type CONFIRM SEND.',warn); edit(465,624,180,30,'sendText',20)
   button(655,624,165,30,'Confirm & send',function() if state.sendText~='CONFIRM SEND' then fail('CONFIRMATION_REQUIRED') else local a,e=E.Mail.Confirm(r.sequence,r.cod,r.fee,r.projectedTotalCOD); if not a then fail(e) else state.sendText=''; setNote('WARNING: Awaiting server result. Do not retry.',warn) end end; refresh() end,E.mailEnabled)
  elseif active.state=='ACKNOWLEDGED' then button(465,624,165,30,'Reconcile send',function() local a,e=E.Mail.Reconcile(); if not a then fail(e) else setNote('Reconciled: '..message(a.state)) end; refresh() end,E.mailEnabled)
  else button(465,624,165,30,'Review recovery',function() state.historyMode='RECOVERY'; go('History') end) end
  button(830,624,160,30,'Cancel shipment',function() state.cancelKey=active.key; state.sendText=''; refresh() end,candidate~=nil)
 else
  if E.controlledQA and not E.mailEnabled then
   local used=E.Mail.QAState()=='USED'
   local eligible,why=E.Mail.QAEligible(plan)
   notice(20,516,970,20,used and 'BLOCKED: QA shipment used. Do not retry. Review History.' or 'Private QA: 1 stack / 100 g or 7 stacks / 200 g. Seller pays.',used and blocked or warn)
   if not used then notice(20,536,970,20,'Empty Send Mail required.',warn) end
   notice(20,556,970,20,'Agree test with recipient. Type ARM QA to enable preparation only; no mail is sent.',warn)
   local reason=used and 'QA BLOCKED: Session already used. Do not retry.' or (not eligible and ('QA blocked: '..message(why)) or 'Preview eligible. Arm checks the fresh package and empty native mail.')
   notice(20,576,970,20,reason,(used or not eligible) and blocked or success)
   if used then notice(20,596,970,20,'Reload only for a new shipment.',blocked)
   elseif why=='QA_REFERENCE_CAP' then notice(20,596,970,20,'Current reference value: '..num(plan.referenceValue)..' g',blocked) end
   edit(465,624,180,30,'sendText',20)
   button(655,624,335,30,'Arm controlled QA',function() local a,e=E.Mail.Arm(plan.packageId,plan.revision,{postageMode=plan.postageMode},state.sendText); if not a then fail(e) else state.sendText=''; setNote('QA armed; review preview and type START. No mail sent.') end; refresh() end,not used and eligible)
  else
   local retired=plan~=nil and E.storage.transactions[plan.packageId..':'..plan.revision]~=nil
   notice(20,538,970,40,retired and 'BLOCKED: Revision already used. Create a new package or revision.' or E.mailEnabled and 'WARNING: Review the complete shipment, agree price with buyer, then type START.' or 'BLOCKED: Sending disabled. Preview and review only.',(retired or not E.mailEnabled) and blocked or warn)
   edit(465,624,180,30,'sendText',20)
   button(655,624,335,30,'Start reviewed shipment',function() if state.sendText~='START' then fail('CONFIRMATION_REQUIRED') else local a,e=E.Mail.Begin(plan.packageId,plan.revision,{postageMode=plan.postageMode}); if not a then fail(e) else state.sendText=''; setNote('Shipment ready; prepare each letter separately.') end end; refresh() end,E.mailEnabled and plan~=nil and not plan.recipientRequired and not retired)
   if E.controlledQA and E.mailEnabled then button(20,578,180,28,'Disarm QA',function() E.Mail.Disarm(); state.sendText=''; setNote('QA disarmed.'); refresh() end) end
  end
 end
end
local function history()
 local recovery=state.historyMode=='RECOVERY'
 button(20,90,160,30,'Transactions',function() state.historyMode='HISTORY'; state.page=1; refresh() end)
 button(190,90,160,30,'Recovery review',function() state.historyMode='RECOVERY'; state.page=1; refresh() end)
 button(360,90,160,30,'Refresh history',function() refresh() end)
 if recovery then
  local review,err=E.Recovery.Review(); if not review then notice(20,140,970,40,message(err),err=='NO_RECOVERY_REQUIRED' and muted or blocked); return end
  if state.recoveryKey~=review.key or state.recoveryState~=review.state or state.recoverySequence~=review.sequence then state.decisions={}; state.archiveText=''; state.recoveryKey=review.key; state.recoveryState=review.state; state.recoverySequence=review.sequence end
  label(20,133,970,32,'Recovery '..review.key..' | '..message(review.state)..' | Confirmed letters cannot be edited.',gold)
  local candidate=E.Recovery.CancelPreview()
  if candidate then
   notice(20,165,970,40,'No unresolved send attempt detected. Use Cancel shipment for the unsent remainder.',warn)
   button(700,90,290,30,'Cancel shipment',function() go('Send'); state.cancelKey=candidate.key; refresh() end)
  else
   notice(20,165,970,40,'WARNING: Clear native draft manually. Never resend unknown letters; evidence required for each decision.',warn)
  end
  for j,l in ipairs(paged(review.letters,6)) do
   local y=205+(j-1)*44
   label(20,y+4,360,35,'#'..l.sequence..' '..message(l.status)..' | inventory '..(l.inventoryMatches and 'matches' or 'differs'),l.confirmed and success or blocked)
   if not l.confirmed then
    local d=state.decisions[l.sequence]
    button(390,y,190,32,d and message(d.status) or 'Choose disposition',function()
     local old=state.decisions[l.sequence]; local s=not old and 'MANUAL_UNSENT' or old.status=='MANUAL_UNSENT' and 'MANUAL_SENT' or nil
     state.decisions[l.sequence]=s and {status=s,evidence=old and old.evidence or ''} or nil; refresh()
    end)
    local k='rec:'..l.sequence; state[k]=d and d.evidence or ''; edit(590,y,275,32,k,300)
    button(875,y,115,32,'Save note',function() local dec=state.decisions[l.sequence]; if dec and state[k]:match('%S') then dec.evidence=state[k]; setNote('Evidence recorded for letter '..l.sequence) else fail('CHOOSE_STATUS_AND_EVIDENCE') end; refresh() end)
   end
  end
  local missing=0; for _,l in ipairs(review.letters) do local d=state.decisions[l.sequence]; if not l.confirmed and (not d or not d.evidence:match('%S')) then missing=missing+1 end end
  notice(20,492,970,40,'Unresolved decisions: '..missing..' | Archive retires the old revision, never sends mail.',missing>0 and blocked or warn)
  label(20,540,970,24,'Type ARCHIVE NO RESEND to confirm manual dispositions.',warn); edit(20,568,300,32,'archiveText',30)
  button(330,568,225,32,'Archive and retire',function() if state.archiveText~='ARCHIVE NO RESEND' then fail('CONFIRMATION_REQUIRED') else local a,e=E.Recovery.Archive(review.key,state.decisions,'ARCHIVE_NO_RESEND'); if not a then fail(e) else state.decisions={}; state.archiveText=''; setNote('Archived; make a fresh package only after manual verification.') end end; refresh() end,missing==0)
  return
 end
 local s,e=E.Transactions.Summary(); local rows,err=E.Transactions.List(); if not s or not rows then notice(20,140,970,40,'BLOCKED: '..message(e or err),blocked); return end
 money(20,135,235,28,'Dispatched',s.sent,gold)
 money(260,135,240,28,'Manual paid',s.paid,paidColor(s.paid))
 money(505,135,235,28,'Pending',s.pending,pendingColor(s.pending))
 money(745,135,245,28,'Returned',s.returned,pendingColor(s.returned))
 money(20,166,235,28,'Postage',s.postage,costColor(s.postage),true)
 money(260,166,240,28,'Recorded net',s.net,netColor(s.net))
 label(505,166,235,28,'Uncertain letters '..s.uncertain,s.uncertain>0 and blocked or white)
 money(745,166,245,28,'Possible fees',s.uncertainPostage,pendingColor(s.uncertainPostage))
 local t=state.txKey and E.Transactions.Get(state.txKey)
 if not t then
  for j,r in ipairs(paged(rows,9)) do local y=209+(j-1)*42; box(20,y,970,38,.10,.11,.13,1); button(25,y+3,155,30,r.key,function() state.txKey=r.key; state.paySeq=nil; state.paymentText=''; state.evidence=''; state.paymentAmount=''; state.page=1; refresh() end); local status,color=historyStatus(r); label(190,y+7,200,28,clean(r.recipient),white); label(395,y+7,415,28,status..(r.state~='COMPLETED' and (' | '..#r.letters..' letters') or ''),color); money(815,y+7,175,28,'Base',r.basePrice,gold) end
 else
  button(20,203,150,30,'Back to journal',function() state.txKey=nil; state.paySeq=nil; state.page=1; refresh() end)
  local status,color=historyStatus(t); label(180,208,300,25,t.key..' | '..clean(t.recipient),white); label(485,208,505,25,status,color)
  for j,l in ipairs(paged(t.letters,5)) do local y=245+(j-1)*44; box(20,y,970,39,.10,.11,.13,1); label(30,y+7,330,27,'Mail '..l.sequence..' | '..message(l.status)..' | '..(l.paymentStatus and message(l.paymentStatus) or 'N/A'),statusColor(l.paymentStatus or l.status)); if l.status=='CANCELLED' or (t.state=='CANCELLED' and l.status=='PLANNED') then label(365,y+7,220,27,'Not sent',muted); label(590,y+7,215,27,'No postage',muted) else money(365,y+7,220,27,'COD',l.review and l.review.cod,l.paymentStatus=='PAID' and success or l.paymentStatus=='PENDING' and warn or gold); money(590,y+7,215,27,'Fee',l.review and l.review.fee,costColor(l.review and l.review.fee),true) end; button(810,y+4,175,30,'Review payment',function() state.paySeq=l.sequence; state.paymentAmount=''; state.evidence=''; state.paymentText=''; refresh() end,l.paymentStatus=='PENDING') end
  local l=t.letters[state.paySeq or 0]; if l and l.paymentStatus=='PENDING' then
   notice(20,468,970,40,'WARNING: Manual confirmation for mail '..l.sequence..' | Expected COD '..num(l.review.cod)..' g. Verify actual receipt or return first.',warn)
   label(20,512,100,24,'Amount'); edit(120,508,120,30,'paymentAmount',16); label(250,512,100,24,'Evidence'); edit(350,508,640,30,'evidence',300)
   label(20,552,225,24,'Type PAID or RETURNED',warn); edit(250,548,180,30,'paymentText',12)
   button(440,548,230,30,'Record payment / return',function() local status=state.paymentText; local a,e=E.Transactions.MarkPayment(t.key,l.sequence,status,tonumber(state.paymentAmount),state.evidence); if not a then fail(e) else state.paySeq=nil; state.paymentText=''; setNote('Manual '..message(status):lower()..' recorded. No automatic verification.',warn) end; refresh() end)
  end
 end
end
local function settings()
 local s=E.storage.settings
 label(20,98,970,30,'Configuration | Account / server scope',gold,'ZoFontWinH2')
 label(20,148,490,26,'Default pricing: '..message(s.valuation))
 button(20,180,240,32,'Cycle default pricing',function() local i=1; for j,v in ipairs(modes) do if v==s.valuation then i=j end end; s.valuation=modes[cycle(modes,i)]; state.mode=s.valuation; refresh() end)
 label(20,228,220,26,'Default market %: '..s.marketPercentage); edit(260,224,80,32,'defaultPct',4)
 button(350,224,160,32,'Save percentage',function() local n=tonumber(state.defaultPct); if n and n==math.floor(n) and n>=1 and n<=1000 then s.marketPercentage=n; state.pct=tostring(n); setNote('Default saved',success) else fail('INVALID_PERCENTAGE') end; refresh() end)
 label(20,272,490,26,'Default postage: '..message(s.postageMode))
 button(20,304,240,32,'Toggle default postage',function() s.postageMode=s.postageMode=='SELLER_PAYS' and 'BUYER_COVERS' or 'SELLER_PAYS'; state.postage=s.postageMode; state.plan=nil; state.ads=nil; refresh() end)
 label(20,352,490,26,'Diagnostics: '..(s.debug and 'ON' or 'OFF')..' | TTC interface: '..(E.TTCAdapter.Available() and 'Available' or 'Unavailable'),E.TTCAdapter.Available() and white or warn)
 button(20,384,240,32,'Toggle diagnostics',function() s.debug=not s.debug; E.Record(s.debug and 'DEBUG_ON' or 'DEBUG_OFF'); refresh() end)
 local p=windowPrefs()
 label(530,148,460,28,'Window preferences',gold,'ZoFontWinH2')
 button(530,182,460,32,'Remember window position: '..(p.remember and 'ON' or 'OFF'),function()
  p.remember=not p.remember
  if p.remember then p.x,p.y=manualX,manualY else p.x,p.y=nil,nil end
  refresh()
 end)
 label(530,219,460,25,'Restore your last manually chosen position.',muted)
 button(530,254,460,32,'Auto-position beside Mail: '..(p.autoPosition and 'ON' or 'OFF'),function()
  p.autoPosition=not p.autoPosition; mailSeen=false; syncMailPosition(); refresh()
 end)
 label(530,291,460,25,'Move left if Mail overlaps and space permits.',muted)
 button(530,329,460,32,'Reset window position',function()
  p.x,p.y=nil,nil; manualX,manualY=nil,nil; restoreManual(); refresh()
 end)
 label(530,366,460,25,'Center window; clear saved coordinates.',muted)
 label(20,442,970,25,'English | Current target API: 101051',muted)
 notice(20,472,970,20,'WARNING: Backpack whole stacks | Assisted COD only',warn)
 notice(20,492,970,20,'Safety checks mandatory | Automatic retry OFF | Automatic chat posting OFF',warn)
 notice(20,512,970,20,'Manual payment tracking | Recovery requires manual review',warn)
 notice(20,558,970,40,'Sending: '..(E.controlledQA and ('controlled QA: '..E.Mail.QAState()) or E.mailEnabled and 'assisted COD; manual confirmation required' or 'disabled in this checkpoint'),E.mailEnabled and warn or blocked)
 label(20,610,970,25,'Developed by TheMentor | ESO Bulk COD (EBC)',muted)
end
local function helpView()
 local topics=E.HelpContent
 state.helpTopic=math.min(math.max(1,state.helpTopic or 1),#topics)
 local t=topics[state.helpTopic]
 state.helpPage=math.min(math.max(1,state.helpPage or 1),#t.pages)
 label(20,93,970,32,'EBC Help Center | English',gold,'ZoFontWinH2')
 box(20,132,260,478,.09,.10,.12,1)
 for i,topic in ipairs(topics) do
  local index=i
  button(30,142+(i-1)*38,240,32,(i==state.helpTopic and '> ' or '')..string.format('%02d. ',i)..topic.title,function() state.helpTopic=index; state.helpPage=1; refresh() end)
 end
 box(294,132,696,478,.09,.10,.12,1)
 label(310,145,660,30,t.title,gold,'ZoFontWinH2')
 label(310,181,660,26,t.subtitle,muted)
 local page=t.pages[state.helpPage]
 label(310,218,660,30,page.heading,gold)
 for i,line in ipairs(page.lines) do
  local color=white
  if line:match('^Never retry') or line:match('^Red BLOCKED') or line:match('^Unknown or unverified') or line:match('^Never resend') then color=blocked
  elseif line:match('^Never send') or line:match('^Do not') or line:match('^A server acknowledgment') or line:match('^SavedVariables are not') or line:match('^The server COD maximum') or line:match('^No automatic') then color=warn end
  label(310,258+(i-1)*34,660,30,line,color)
 end
 label(310,550,660,30,'Section '..state.helpTopic..' / '..#topics..' | Page '..state.helpPage..' / '..#t.pages,muted)
 button(294,624,135,30,'Previous page',function() state.helpPage=state.helpPage-1; refresh() end,state.helpPage>1)
 button(439,624,135,30,'Next page',function() state.helpPage=state.helpPage+1; refresh() end,state.helpPage<#t.pages)
 label(590,624,400,30,'Read-only guide | Developed by TheMentor',muted)
end
local views={Inventory=inv,Packages=packages,Send=shipment,History=history,Settings=settings,Help=helpView}
function U.Render()
 if not window then return end
 -- Retire old handlers and focus before drawing new controls. Pool is bounded by the largest page.
 for kind,controls in pairs(pool) do for _,c in ipairs(controls) do
  if kind=='EDITBOX' then releaseEdit(c); c:SetHandler('OnFocusLost',nil); c:SetHandler('OnTextChanged',nil); c:SetHandler('OnEnter',nil); c:SetHandler('OnMouseDown',nil); c:SetHandler('OnEscape',nil) elseif kind=='BUTTON' then c:SetHandler('OnClicked',nil) end
  c:SetHidden(true)
 end end
 used={}
 box(0,0,W,H,.055,.063,.078,.97)
 label(20,12,700,34,'ESO BULK COD  |  '..E.version,gold,'ZoFontWinH1')
 label(745,16,190,25,'TheMentor',muted); button(942,10,48,32,'X',function() U.Hide() end)
 for i,t in ipairs(tabs) do button(20+(i-1)*163,51,155,32,(state.tab==t and '> ' or '')..t,function() go(t) end) end
 local ok,err=pcall(views[state.tab]); if not ok then fail('UI_RENDER_FAILED'); E.Print(err) end
 box(12,665,W-24,45,.10,.11,.13,1); label(20,670,970,40,state.note,state.noteSeverity or white)
end
-- Notification after durable-in-session reconciliation; do not steal focus on other tabs.
function U.OnMailReconciled(result)
 if state.tab~='Send' then return end
 state.sendText=''
 if result.state=='COMPLETED' then
  state.plan=nil; state.detailMail=nil
  setNote('Shipment confirmed. Review History; payment must be verified manually.',success)
 elseif result.state=='STOPPED' then setNote('STOP: Letter confirmed; shipment stopped. Review recovery.',blocked)
 else setNote('Letter confirmed. Review and prepare the next letter separately.',success) end
 if window and not window:IsHidden() then refresh() end
end
-- The native scene manager owns cursor mode and the visible top-level count.
-- Its own Escape/Alt flow can hide this window; use the same cleanup for native and explicit hides.
local function onWindowHidden()
 releaseEdits()
 if E.controlledQA and E.Mail.QAState()=='ARMED' then E.Mail.Disarm(); state.sendText='' end
end
function U.Hide()
 if window and sceneRegistered and not window:IsHidden() then
  SCENE_MANAGER:HideTopLevel(window)
 else
  onWindowHidden()
 end
end
function U.Open()
 if not E.initialized then return nil,'NOT_INITIALIZED' end
 if createError then return nil,createError end
 if not window then
  if not SCENE_MANAGER or type(SCENE_MANAGER.RegisterTopLevel)~='function' or type(SCENE_MANAGER.ShowTopLevel)~='function' or type(SCENE_MANAGER.HideTopLevel)~='function' then return nil,'Native UI manager unavailable.' end
  local ok,err=pcall(function()
   window=WINDOW_MANAGER:CreateTopLevelWindow('ESOBulkCODWindow'); pool={}; used={}
   window:SetDimensions(W,H); local gw,gh=GuiRoot:GetDimensions(); if type(gw)=='number' and type(gh)=='number' and gw>0 and gh>0 then window:SetScale(math.max(.25,math.min(1,(gw-20)/W,(gh-20)/H))) end; window:SetAnchor(CENTER,GuiRoot,CENTER,0,0); window:SetMovable(true); window:SetMouseEnabled(true); window:SetClampedToScreen(true)
   window:SetHidden(true)
   window:SetHandler('OnEffectivelyHidden',onWindowHidden)
   local s=E.storage.settings; state.mode=s.valuation; state.pct=tostring(s.marketPercentage); state.defaultPct=state.pct; state.postage=s.postageMode
   setupPosition()
   SCENE_MANAGER:RegisterTopLevel(window,false); sceneRegistered=true
   if EVENT_GAME_FOCUS_CHANGED~=nil then
    EVENT_MANAGER:RegisterForEvent(E.name..'WindowFocus',EVENT_GAME_FOCUS_CHANGED,function(_,hasFocus) if not hasFocus and window and not window:IsHidden() then releaseEdits() end end)
   end
  end)
  if not ok then if window then pcall(function() window:SetHidden(true) end) end; window=nil; createError='UI_CREATE_FAILED: '..tostring(err)..' (reload UI)'; return nil,createError end
 end
 local ok,err=pcall(function()
  local wasHidden=window:IsHidden()
  U.Render(); SCENE_MANAGER:ShowTopLevel(window); assert(not window:IsHidden(),'Native UI did not open window')
  if wasHidden then
   local gw,gh=GuiRoot:GetDimensions(); if finite(gw) and finite(gh) and gw>0 and gh>0 then window:SetScale(math.max(.25,math.min(1,(gw-20)/W,(gh-20)/H))) end
   restoreManual(); mailSeen=false; syncMailPosition()
  end
 end)
 if not ok then U.Hide(); return nil,'UI_OPEN_FAILED: '..tostring(err) end
 return true
end
function U.Toggle() if window and not window:IsHidden() then U.Hide(); return true end; return U.Open() end
