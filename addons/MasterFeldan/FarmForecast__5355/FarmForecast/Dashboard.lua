local unpack = unpack or table.unpack
local F, C, P = FarmForecast, FarmForecast.Core, FarmForecast.Forecast
local R,Val=F.Retrieval,F.Value
F.UI = { sceneName = "FarmForecastDashboard", historyIndex = 0, page = 1, rows = {}, selectedSpec = nil }
local U = F.UI
local palette = {
    bg = {0.018,0.022,0.063,0.98}, panel = {0.035,0.04,0.10,1},
    border = {0.9,0.68,0.24,0.95}, text = {0.91,0.95,0.93,1},
    muted = {0.61,0.72,0.72,1}, green = {0.45,1,0.7,1}, violet={0.76,0.41,1,1},
    gold = {0.98,0.77,0.34,1}, blue = {0.41,0.76,1,1}, warning = {1,0.72,0.42,1}
}
local function position(c, parent, x, y, w, h)
    c:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    c:SetDimensions(w,h)
    return c
end
local function color(c, v) c:SetColor(unpack(v)) end
local function label(parent, x, y, w, h, txt, font, tint, right)
    local c = position(WINDOW_MANAGER:CreateControl(nil,parent,CT_LABEL),parent,x,y,w,h)
    c:SetFont(font or "ZoFontGame")
    color(c,tint or palette.text)
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetHorizontalAlignment(right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
    c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    c:SetText(txt or "")
    return c
end
local function panel(parent,x,y,w,h,fill)
    local c = position(WINDOW_MANAGER:CreateControl(nil,parent,CT_BACKDROP),parent,x,y,w,h)
    c:SetCenterColor(unpack(fill or palette.panel))
    c:SetEdgeColor(unpack(palette.border))
    return c
end
local index = 0
local function unique()
    index = index + 1
    return "FarmForecastControl" .. index
end
local function button(parent,x,y,w,h,txt,callback)
    local c = position(WINDOW_MANAGER:CreateControlFromVirtual(unique(),parent,"ZO_DefaultButton"),parent,x,y,w,h)
    c:SetText(txt)
    c:SetHandler("OnClicked",callback)
    return c
end
local function edit(parent,x,y,w,h,initial,onCommit,maxChars,textMode,topInset)
    local bg=position(WINDOW_MANAGER:CreateControl(nil,parent,CT_CONTROL),parent,x,y,w,h)
    local fill=position(WINDOW_MANAGER:CreateControl(nil,bg,CT_TEXTURE),bg,0,0,w,h)
    fill:SetTexture("FarmForecast/media/white.dds"); fill:SetColor(.075,.09,.14,.98); fill:SetMouseEnabled(false)
    if DL_BACKGROUND and fill.SetDrawLayer then fill:SetDrawLayer(DL_BACKGROUND) end
    local edges={}
    for _,bounds in ipairs({{0,0,w,1},{0,h-1,w,1},{0,0,1,h},{w-1,0,1,h}}) do
        local edge=position(WINDOW_MANAGER:CreateControl(nil,bg,CT_TEXTURE),bg,unpack(bounds))
        edge:SetTexture("FarmForecast/media/white.dds"); edge:SetMouseEnabled(false); if DL_CONTROLS and edge.SetDrawLayer then edge:SetDrawLayer(DL_CONTROLS) end; edges[#edges+1]=edge
    end
    local function edgeColor(r,g,b,a) for _,edge in ipairs(edges) do edge:SetColor(r,g,b,a) end end
    edgeColor(.85,.69,.35,.9)
    -- Native single-line edits draw their text near the top of the control.
    -- Inset the editable area to center the font within the painted frame;
    -- the backdrop retains its full-height click target.
    local inset=topInset or math.max(0,math.floor((h-24)/2))
    -- Raw CT_EDITBOX controls have no default mouse-to-keyboard focus
    -- handler. Use the native ESO edit template and explicitly route clicks
    -- on the actual edit (not only its decorative parent) to TakeFocus.
    local c = WINDOW_MANAGER:CreateControlFromVirtual(unique(), bg, "ZO_DefaultEditForBackdrop")
    c:ClearAnchors()
    position(c,bg,6,inset,w-12,h-inset)
    c:SetFont("ZoFontGame")
    if DL_OVERLAY and c.SetDrawLayer then c:SetDrawLayer(DL_OVERLAY) end
    c:SetColor(unpack(palette.text))
    c:SetMaxInputChars(maxChars or 7)
    c:SetText(tostring(initial))
    c:SetMouseEnabled(true)
    if c.SetHorizontalAlignment then c:SetHorizontalAlignment(textMode and TEXT_ALIGN_LEFT or TEXT_ALIGN_CENTER) end
    if c.SetEditEnabled then c:SetEditEnabled(true) end
    local textType=textMode and TEXT_TYPE_ALL or (not textMode and (TEXT_TYPE_NUMERIC_UNSIGNED_INT or TEXT_TYPE_NUMERIC))
    if textType and c.SetTextType then c:SetTextType(textType) end
    bg:SetMouseEnabled(true)
    c.ffFocused=false; c.ffAllowed=true; c.ffBackdrop=bg
    local function focus(b)
        if b~=MOUSE_BUTTON_INDEX_LEFT or not c.ffAllowed then return end
        -- The rarity-colored label can temporarily conceal the edit. Reveal
        -- it before focusing, and do not disturb the native caret on later clicks.
        if not c.ffFocused then c:SetHidden(false); c:TakeFocus() end
    end
    -- OnMouseDown(self, button, ctrl, alt, shift, command) does NOT have an
    -- upInside parameter. Treating ctrl=false as upInside=false rejected
    -- every ordinary click. Only OnMouseUp has an upInside argument.
    local function onDown(_,button,ctrl,alt,shift,command) focus(button) end
    local function onUp(_,button,upInside) if upInside then focus(button) end end
    c:SetHandler("OnMouseDown",onDown)
    c:SetHandler("OnMouseUp",onUp)
    bg:SetHandler("OnMouseDown",onDown)
    bg:SetHandler("OnMouseUp",onUp)
    c:SetHandler("OnFocusGained",function(self)
        self.ffFocused=true; U.focusedEdit=self; edgeColor(1,.88,.5,1)
        if self.ffFocusChanged then self.ffFocusChanged(self) end
    end)
    c:SetHandler("OnEnter",function(self) self:LoseFocus() end)
    c:SetHandler("OnEscape",function(self) self:LoseFocus() end)
    c:SetHandler("OnFocusLost",function(self)
        self.ffFocused=false
        if U.focusedEdit==self then U.focusedEdit=nil end
        edgeColor(.85,.69,.35,.9)
        local ok, canonical = onCommit(self:GetText())
        if canonical ~= nil and self:GetText()~=tostring(canonical) then self:SetText(tostring(canonical)) end
        if self.ffFocusChanged then self.ffFocusChanged(self) end
    end)
    return c
end
local W,H=1060,984
local function texture(parent,x,y,w,h,name,tint)
    local c=position(WINDOW_MANAGER:CreateControl(nil,parent,CT_TEXTURE),parent,x,y,w,h)
    c:SetTexture("FarmForecast/media/"..name..".dds")
    if tint then color(c,tint) end
    return c
end
local function card(parent,x,y,w,h,skin)
    local c=position(WINDOW_MANAGER:CreateControl(nil,parent,CT_CONTROL),parent,x,y,w,h)
    c.ffSkin=texture(c,0,0,w,h,skin or "page")
    return c
end
local function bar(parent,x,y,w,h,tint)
    texture(parent,x,y,w,h,"track")
    local fill=texture(parent,x,y,1,h,"fill",tint)
    return fill,w
end
local function progress(fill,w,f)
    f=math.max(0,math.min(1,f or 0))
    fill:SetHidden(f<=0); fill:SetWidth(math.max(1,w*f))
end
local CW=1000
local LEFT,RIGHT,GAP=474,516,10
local function move(c,parent,x,y,w,h)
    c:ClearAnchors(); position(c,parent,x,y,w,h); if c.ffSkin then c.ffSkin:SetDimensions(w,h) end
end
local function rate(v)
    if not v then return "--" end
    if v>=1000000 then return string.format("%.2fm",v/1000000) end
    if v>=10000 then return string.format("%.2fk",v/1000) end
    return string.format("%.2f",v)
end
local function expected(v) return v and string.format("%.1f",v) or "--" end
local function session() return U.historyIndex==0 and F.Current() or (U.historyIndex>0 and F.db.history[U.historyIndex] or nil) end
U.Session=session
local function historyMove(step)
    local lo=F.Current() and 0 or 1; local hi=#F.db.history
    U.historyIndex=hi<lo and 0 or math.max(lo,math.min(hi,U.historyIndex+step)); U.page=1; U.Refresh()
end
local function clickable(c,fn)
    c:SetMouseEnabled(true); c:SetHandler("OnMouseUp",function(_,b,inside) if b==MOUSE_BUTTON_INDEX_LEFT and inside then fn() end end)
end
local function itemLink(item)
    if not item or not item.id or item.id<=0 then return nil end
    local link=item.link or item.priceLink
    if not link or link=="" then link=Val.Resolve(item.id).link end
    if type(link)=="string" and tonumber(link:match("|H%d*:item:(%d+):"))==item.id then return link end
end
local rarityCache,rarityCount={},0
local function itemNameText(name,item,neutral)
    local fallback=neutral and ("|ce8f2ed"..name.."|r") or name
    if not item or item.priceAmbiguous or item.priceUnverified or not (item.link or item.priceLink) then return fallback end
    local link=itemLink(item)
    if not link or not GetItemQualityColor then return fallback end
    local grade=rarityCache[link]
    if grade==nil then
        local ok,q
        if GetItemLinkDisplayQuality then ok,q=pcall(GetItemLinkDisplayQuality,link) end
        if (not ok or type(q)~="number") and GetItemLinkQuality then ok,q=pcall(GetItemLinkQuality,link) end
        if ok and type(q)=="number" then
            local found,value=pcall(GetItemQualityColor,q); grade=found and value or false
        else grade=false end
        if rarityCount>=2048 then rarityCache={}; rarityCount=0 end
        rarityCache[link]=grade; rarityCount=rarityCount+1
    end
    if grade then
        local ok,colored=pcall(function() return grade:Colorize(name) end)
        if ok and type(colored)=="string" then return colored end
    end
    return fallback
end
local function clearItemTooltip(control)
    if U.tooltipOwner and (not control or U.tooltipOwner==control) then
        if ItemTooltip and ClearTooltip then ClearTooltip(ItemTooltip) end
        U.tooltipOwner=nil
    end
end
local function itemMenu(control,link)
    if not (ClearMenu and AddMenuItem and ShowMenu) then return end
    clearItemTooltip()
    ClearMenu()
    if ZO_LinkHandler_InsertLink then
        AddMenuItem(GetString and SI_ITEM_ACTION_LINK_TO_CHAT and C.TitleName(GetString(SI_ITEM_ACTION_LINK_TO_CHAT)) or "Link To Chat",function()
            ZO_LinkHandler_InsertLink(zo_strformat and SI_TOOLTIP_ITEM_NAME and zo_strformat(SI_TOOLTIP_ITEM_NAME,link) or link)
        end)
    end
    if ZO_PopupTooltip_SetLink then AddMenuItem("View Item",function() ZO_PopupTooltip_SetLink(link) end) end
    ShowMenu(control)
end
-- Left-click on selection buttons stays a dropdown; icons and item rows
-- open the native popup instead. All linked controls support hover/right-click.
local function bindItem(control,left)
    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseEnter",function(self)
        local link=itemLink(self.ffItem)
        if link and ItemTooltip and InitializeTooltip then
            clearItemTooltip()
            InitializeTooltip(ItemTooltip,self,_G.RIGHT,-10,0,_G.LEFT)
            ItemTooltip:SetLink(link); U.tooltipOwner=self
        end
    end)
    control:SetHandler("OnMouseExit",function(self) clearItemTooltip(self) end)
    control:SetHandler("OnMouseUp",function(self,b,inside)
        if not inside then return end
        local link=itemLink(self.ffItem)
        if b==MOUSE_BUTTON_INDEX_RIGHT and link then itemMenu(self,link)
        elseif b==MOUSE_BUTTON_INDEX_LEFT and left then
            if link and ZO_PopupTooltip_SetLink then clearItemTooltip(); ZO_PopupTooltip_SetLink(link)
            elseif type(left)=="function" then left() end
        end
    end)
end
local function setItem(control,item)
    if U.tooltipOwner==control and itemLink(control.ffItem)~=itemLink(item) then clearItemTooltip(control) end
    control.ffItem=item
end
local function line(parent,x1,y1,x2,y2,tint,thick)
    local c=WINDOW_MANAGER:CreateControl(nil,parent,CT_LINE)
    c:SetAnchor(TOPLEFT,parent,TOPLEFT,x1,y1); c:SetAnchor(BOTTOMRIGHT,parent,TOPLEFT,x2,y2)
    c:SetThickness(thick or 1); color(c,tint); return c
end
local function setLine(c,parent,x1,y1,x2,y2)
    c:ClearAnchors(); c:SetAnchor(TOPLEFT,parent,TOPLEFT,x1,y1); c:SetAnchor(BOTTOMRIGHT,parent,TOPLEFT,x2,y2)
end
local colors={{1,.43,.36,1},{.72,.36,1,1},{1,.68,.22,1},{.29,.9,.48,1},{.32,.7,1,1},{.92,.4,.8,1}}
local targetColors={palette.gold,palette.blue,{.45,1,.65,1},{1,.53,.44,1}}
local targetSkins={"gold","cyan","green","red"}
local function filterText()
    local n=F.db.windowMinutes or 0
    return n==0 and "Current Session" or n==30 and "Last 30 Min" or n==60 and "Last 60 Min" or "Last "..(n/60).." Hours"
end
-- Current-session counts need rebuilding only after a receipt or roster
-- change. Rolling wall-clock windows still recompute when their boundary moves.
local viewCache={}
local function usesResourceFilter(category)
    if category=="fishing" then return false end
    if category=="farming" then return C.FarmRankMode(F.db.groupFarmRank).resources end
    return F.db.resourcesOnly==true
end
local function viewAt(base,category,whole)
    local t=GetTimeStamp(); local minutes=whole and 0 or (F.db.windowMinutes or 0)
    if not base or not base.timeline then return Val.ResourceView(C.Window(base,minutes,t,category),usesResourceFilter(category)) end
    local key=(category or "personal")..(whole and ":whole" or ""); local cache=viewCache[key]
    local roster=0
    if category then for _ in pairs(base.members or {}) do roster=roster+1 end end
    local events=#base.timeline; local observations=category and #(base.observations or {}) or 0
    local names=category and (base.memberNameRevision or 0) or 0
    if not cache or cache.base~=base or cache.minutes~=minutes or cache.events~=events or cache.observations~=observations
        or cache.roster~=roster or cache.names~=names or cache.trackGroup~=base.trackGroup or cache.ended~=base.ended
        or (minutes>0 and cache.stamp~=(base.ended or t)) then
        cache={base=base,minutes=minutes,events=events,observations=observations,roster=roster,names=names,trackGroup=base.trackGroup,
            ended=base.ended,stamp=base.ended or t,data=C.Window(base,minutes,t,category)}
        viewCache[key]=cache
    end
    local v=cache.data
    if v then v.elapsed=C.WindowSeconds(base,minutes,base.ended or t) or 0; v.state=base.state end
    return Val.ResourceView(v,usesResourceFilter(category))
end
local function dropdownRows()
    local D=U.dropdown
    local n=#D.options; local pages=math.max(1,math.ceil(n/#D.rows)); D.page=math.max(1,math.min(D.page,pages))
    for i,r in ipairs(D.rows) do
        local o=D.options[(D.page-1)*#D.rows+i]; r.option=o; setItem(r.control,o and o.item); r.control:SetHidden(not o); r.control:SetEnabled(o~=nil)
        if o then r.control:SetText(itemNameText(o.label,o.item)..(o.qty and ("  ("..Val.Format(o.qty)..")") or "")) end
    end
    D.prev:SetEnabled(D.page>1); D.next:SetEnabled(D.page<pages); D.pageText:SetText(D.page.." / "..pages)
end
function U.CloseDropdown() if U.dropdown then U.dropdown.root:SetHidden(true) end; if U.retrieval then U.retrieval.searchRow=nil end end
function U.Dropdown(anchor,title,options,callback,history)
    local D=U.dropdown; D.options=options; D.callback=callback; D.page=1; D.title:SetText(title)
    D.history:SetHidden(not history); D.history:SetHandler("OnClicked",history or function() end)
    local x,y=260,166
    local ax,ay,ab=anchor:GetLeft(),anchor:GetTop(),anchor:GetBottom()
    local rx,ry,scale=U.root:GetLeft(),U.root:GetTop(),U.root:GetScale()
    if type(ax)=="number" and type(ay)=="number" and type(ab)=="number" and type(rx)=="number" and type(ry)=="number" and type(scale)=="number" and scale>0 then
        x=math.max(16,math.min(W-566,(ax-rx)/scale)); y=(ab-ry)/scale+5
        if y+454>H-12 then y=math.max(130,(ay-ry)/scale-454) end
    else scale=1 end
    local wasHidden=D.root:IsHidden()
    D.root:SetScale(scale); move(D.root,U.root,x,y,550,454); dropdownRows(); D.root:SetHidden(false)
    if wasHidden then D.root:SetTopmost(true) end
end
local function buildDropdown(root)
    local d=WINDOW_MANAGER:CreateTopLevelWindow("FarmForecastDropdownWindow")
    d:SetDimensions(550,454); d:SetDrawTier(DT_HIGH); d:SetClampedToScreen(true); d:SetMouseEnabled(true); d:SetHidden(true)
    texture(d,0,0,550,454,"small_dialog")
    local D={root=d,options={},rows={},page=1}; U.dropdown=D
    D.title=label(d,15,8,286,37,"Choose A Resource","ZoFontWinH2",palette.gold)
    D.history=button(d,310,8,117,37,"History",function() end); D.history:SetHidden(true)
    D.close=button(d,435,8,101,37,"Close",U.CloseDropdown)
    for i=1,10 do
        local r={}
        r.control=button(d,12,49+(i-1)*35,526,34,"",function()
            local o=r.option; if o then local fn=D.callback; U.CloseDropdown(); fn(o) end
        end)
        bindItem(r.control,false)
        r.control:SetHandler("OnMouseWheel",function(_,delta) D.page=D.page+(delta<0 and 1 or -1); dropdownRows() end)
        D.rows[i]=r
    end
    D.prev=button(d,12,408,120,34,"Previous",function() D.page=D.page-1; dropdownRows() end)
    D.pageText=label(d,140,408,270,34,"","ZoFontGame",palette.muted,true)
    D.next=button(d,418,408,120,34,"Next",function() D.page=D.page+1; dropdownRows() end)
    root:SetHandler("OnHide",function() if U.focusedEdit then U.focusedEdit:LoseFocus() end; U.CloseDropdown(); clearItemTooltip() end)
end
local function chooseHistory(anchor)
    local choices={}
    if F.Current() then choices[#choices+1]={label="Current Session",index=0} end
    for i,session in ipairs(F.db.history) do
        local date=GetDateStringFromTimestamp and GetDateStringFromTimestamp(session.started) or tostring(session.started)
        choices[#choices+1]={label="Saved "..i.." - "..date.." - "..P.Duration(session.elapsed),index=i}
    end
    U.Dropdown(anchor,"Session History",choices,function(o) U.historyIndex=o.index; U.page=1; U.group.page=1; U.group.itemPage=1; U.group.latestPage=1; U.Refresh() end)
end
local function chooseWindow(anchor)
    local choices={{label="Current Session",minutes=0},{label="Last 30 Min",minutes=30},{label="Last 60 Min",minutes=60}}
    for i=2,24 do choices[#choices+1]={label="Last "..i.." Hours",minutes=i*60} end
    U.Dropdown(anchor,"Time Frame",choices,function(o) F.db.windowMinutes=o.minutes; U.page=1; U.group.page=1; U.group.itemPage=1; U.group.latestPage=1; U.Refresh() end,function() chooseHistory(anchor) end)
end
local function chooseResource(anchor,kind,slot)
    local slots=F.db[kind]; local used={}; for i,v in ipairs(slots) do if i~=slot and v.id>0 then used[v.id]=true end end
    local choices={{label="None",id=0}}
    for _,it in ipairs(C.SortedItems(viewAt(session(),nil,true))) do
        if not used[it.id] then choices[#choices+1]={label=C.TitleName(it.name),id=it.id,qty=it.quantity,item=it} end
    end
    U.Dropdown(anchor,"Choose A Resource",choices,function(o) slots[slot].id=o.id; slots[slot].name=o.id>0 and o.label or nil; U.Refresh() end)
end
local function addSlot(kind)
    local slots=F.db[kind]; if #slots<4 then slots[#slots+1]={id=0,goal=25}; U.Refresh() end
end
local function removeSlot(kind)
    local slots=F.db[kind]; if #slots>1 then table.remove(slots); U.Refresh() end
end
local function listScroll(parent,x,y,w,h)
    local c=position(WINDOW_MANAGER:CreateControlFromVirtual(unique(),parent,"ZO_ScrollContainer"),parent,x,y,w,h)
    local child=c:GetNamedChild("ScrollChild")
    child:SetDimensions(w-24,h)
    return {control=c,child=child,w=w-24,h=h}
end
local function sizeList(v,count,stride,viewport)
    viewport=viewport or v.h
    if v.viewport~=viewport then v.control:SetHeight(viewport); v.viewport=viewport end
    local height=math.max(viewport,count*stride)
    if v.contentHeight~=height then v.child:SetHeight(height); v.contentHeight=height end
end
local function ensureRows(rows,count,create)
    for i=#rows+1,count do rows[i]=create(i) end
end
local function resetList(v)
    if not v then return end
    if v.virtual then
        v.reset=true
        if ZO_ScrollList_ScrollAbsolute then ZO_ScrollList_ScrollAbsolute(v.control,0) end
    elseif ZO_Scroll_ResetToTop then ZO_Scroll_ResetToTop(v.control) end
end
local function metric(p,x,title,skin,icon)
    local c=card(p,x,0,244,98,"metric_"..skin)
    texture(c,12,23,42,42,icon)
    local header=label(c,64,8,170,24,title,"ZoFontGame",palette.text)
    local value=label(c,64,32,171,29,"--","ZoFontWinH2",palette.text)
    local sub=label(c,64,63,171,22,"","ZoFontGameSmall",palette.muted)
    return {control=c,header=header,value=value,sub=sub}
end
local function makeTime(c)
    clickable(c.control,function() chooseWindow(c.control) end)
    c.header:SetText("Tracked Time")
    c.sub:SetFont("ZoFontGameSmall")
end
local function buildAnalytics(root)
    local scroll=position(WINDOW_MANAGER:CreateControlFromVirtual(unique(),root,"ZO_ScrollContainer"),root,18,132,1024,836)
    U.scroll=scroll; local p=scroll:GetNamedChild("ScrollChild"); U.analytics=p
    p:SetDimensions(CW,836)
    U.timeMetric=metric(p,0,"Tracked Time","gold","clock"); makeTime(U.timeMetric); U.time=U.timeMetric.value
    U.totalMetric=metric(p,252,"Resources Collected","violet","stack"); U.total=U.totalMetric.value
    U.rateMetric=metric(p,504,"Resources / Hour","cyan","rate"); U.rate=U.rateMetric.value
    U.filterMetric=metric(p,756,"Item Filter","green","filter")
    clickable(U.filterMetric.control,function() F.db.resourcesOnly=not F.db.resourcesOnly; U.page=1; resetList(U.resourceScroll); U.Refresh() end)
    local l=card(p,0,108,CW,198,"resources"); U.resourcesPanel=l
    label(l,16,5,480,32,"Resources Collected","ZoFontWinH2")
    U.resourceScroll=listScroll(l,16,38,968,144)
    U.newResourceRow=function(i)
        local row=position(WINDOW_MANAGER:CreateControl(nil,U.resourceScroll.child,CT_CONTROL),U.resourceScroll.child,0,(i-1)*24,944,24)
        local fill,bw=bar(row,320,9,530,9,palette.violet)
        local r={control=row,icon=texture(row,1,1,22,22,"crystal"),name=label(row,38,0,272,24,""),qty=label(row,859,0,82,24,"","ZoFontWinH2",palette.text,true),progress=fill,bw=bw}
        bindItem(row,true); return r
    end
    ensureRows(U.rows,6,U.newResourceRow)
    U.empty=label(l,20,41,960,35,"","ZoFontGame",palette.muted)
    U.statsPanel=card(p,0,326,LEFT,152,"stats_padded")
    label(U.statsPanel,12,12,208,34,"Resource Statistics","ZoFontWinH2")
    U.addStat=button(U.statsPanel,221,12,112,34,"+ Add",function() addSlot("statSlots") end)
    U.removeStat=button(U.statsPanel,336,12,129,34,"- Remove",function() removeSlot("statSlots") end)
    U.stat={}
    for i=1,4 do
        local slot=i; local x=9+((i-1)%2)*229; local y=52+math.floor((i-1)/2)*98
        local a=card(U.statsPanel,x,y,226,90,"target_"..targetSkins[i]); local tint=targetColors[i]
        local t={control=a,icon=texture(a,8,8,31,31,"crystal_"..targetSkins[i]),name=button(a,40,3,178,32,"None",function() chooseResource(a,"statSlots",slot) end),
            count=label(a,42,34,176,27,"--","ZoFontWinH2",tint),sample=label(a,8,58,210,21,"","ZoFontGameSmall",palette.muted)}
        clickable(a,function() chooseResource(a,"statSlots",slot) end)
        bindItem(t.icon,function() chooseResource(a,"statSlots",slot) end); bindItem(t.name,false)
        U.stat[i]=t
    end
    local graph=card(p,0,474,LEFT,188,"graph"); U.graphPanel=graph
    label(graph,12,3,335,31,"Projected Collection","ZoFontWinH2")
    label(graph,346,3,116,31,"RNG Varies","ZoFontGameSmall",palette.warning,true)
    local plot=position(WINDOW_MANAGER:CreateControl(nil,graph,CT_CONTROL),graph,43,38,412,96)
    local w,h=412,96; U.graph={plot=plot,w=w,h=h,ticks={},lines={},legend={}}
    for i=0,4 do local y=h-i*h/4; line(plot,0,y,w,y,{.31,.3,.44,.8}); U.graph.ticks[i+1]=label(graph,3,38+y-10,35,20,"","ZoFontGameSmall",palette.muted,true) end
    for i=0,5 do local x=i*w/5; line(plot,x,0,x,h,{.23,.24,.39,.8}); label(graph,math.min(438,34+x),134,36,19,(i*2).."h","ZoFontGameSmall",palette.muted) end
    for i=1,5 do local tint=i==5 and palette.text or targetColors[i]; U.graph.lines[i]=line(plot,0,h,w,0,tint,3)
        U.graph.legend[i]=label(graph,12+((i-1)%3)*152,150+math.floor((i-1)/3)*17,148,17,"","ZoFontGameSmall",tint) end
    local t=card(p,LEFT+GAP,326,RIGHT,336,"table"); U.tablePanel=t
    label(t,12,5,492,33,"Estimated Additional Collection","ZoFontWinH2")
    label(t,12,37,492,24,"Based On Observed Collection Pace.","ZoFontGameSmall",palette.muted)
    label(t,12,63,87,27,"Time","ZoFontGameSmall",palette.muted)
    U.headers={}; for i=1,5 do U.headers[i]=label(t,102+(i-1)*80,63,78,27,"","ZoFontGameSmall",i==5 and palette.green or targetColors[i],true) end
    U.projections={}
    for i,hours in ipairs({.5,1,2,3,5,8,10,24}) do
        local y=92+(i-1)*28
        local r={h=hours,separator=texture(t,12,y+27,492,1,"white",{.32,.28,.18,.8}),time=label(t,12,y,87,27,hours==.5 and "30 Min" or hours.." H"),cells={}}
        for j=1,5 do r.cells[j]=label(t,102+(j-1)*80,y,78,27,"--",nil,j==5 and palette.text or targetColors[j],true) end
        U.projections[i]=r
    end
    local goals=card(p,0,672,CW,168,"goals_violet"); U.goalsPanel=goals
    label(goals,16,12,610,35,"Resource Goal Tracker","ZoFontWinH2")
    U.addGoal=button(goals,640,12,163,35,"+ Add Resource",function() addSlot("goalSlots") end)
    U.removeGoal=button(goals,811,12,174,35,"- Remove Resource",function() removeSlot("goalSlots") end)
    U.goals={}
    for i=1,4 do
        local slot=i; local a=card(goals,10+((i-1)%2)*490,54+math.floor((i-1)/2)*110,480,106,"goal_"..targetSkins[i]); local tint=targetColors[i]
        local g={control=a,icon=texture(a,10,8,34,34,"crystal_"..targetSkins[i]),name=button(a,46,4,230,36,"None",function() chooseResource(a,"goalSlots",slot) end)}
        -- Explicit foreground layering prevents the card skin from covering
        -- the same crystal texture that is visible in statistics.
        if DL_OVERLAY and g.icon.SetDrawLayer then g.icon:SetDrawLayer(DL_OVERLAY) end
        if g.icon.SetDrawLevel then g.icon:SetDrawLevel(10) end
        g.icon:SetHidden(false)
        bindItem(g.name,false)
        label(a,280,4,78,33,"Target Qty","ZoFontGameSmall",palette.muted)
        g.edit=edit(a,362,5,106,32,25,function(v)
            local n=C.ValidInteger(v,2147483647); local q=F.db.goalSlots[slot]
            if q and n then q.goal=n; U.Refresh() end
            return n~=nil,q and q.goal or 25
        end,10,false,5)
        bindItem(g.icon,function() chooseResource(a,"goalSlots",slot) end)
        g.collected=label(a,12,43,350,20,"","ZoFontGameSmall"); g.percent=label(a,369,43,98,20,"","ZoFontGameSmall",palette.text,true)
        g.fill,g.bw=bar(a,12,64,455,5,tint)
        label(a,12,69,222,22,"Estimated Time Remaining","ZoFontGameSmall",palette.muted)
        g.eta=label(a,234,68,234,25,"--","ZoFontWinH2",tint,true); U.goals[i]=g
    end
    local footer=card(p,0,831,CW,44,"footer"); U.footer=footer
    texture(footer,10,5,32,32,"coin"); label(footer,51,4,300,34,"Estimated Collection Value","ZoFontGame")
    U.value=label(footer,355,0,310,42,"--","ZoFontWinH1",palette.gold)
    U.valueNote=label(footer,667,4,318,34,"TTC Actual Sales","ZoFontGameSmall",palette.muted,true)
end
local LOG_STRIDE,LOG_TOP,LOG_HEIGHT=33,71,235
local G={rows={},items={},latestRows={},page=1,itemPage=1,latestPage=1}; U.group=G
local function buildGroup(root)
    local p=card(root,18,132,1024,836,"page"); G.root=p
    G.title=label(p,22,7,282,39,"Group Farming","ZoFontWinH1",palette.gold)
    G.total=label(p,22,45,282,46,"Total: --","ZoFontWinH1",palette.gold)
    G.timeButton=button(p,315,9,190,38,"Tracked Time",function() chooseWindow(G.timeButton) end)
    G.timeText=label(p,324,47,174,31,"","ZoFontWinH2",palette.text)
    G.timeFrame=label(p,315,79,190,25,"","ZoFontGame",palette.muted)
    G.timeText:SetHorizontalAlignment(TEXT_ALIGN_CENTER); G.timeFrame:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    G.rankButton=button(p,515,9,290,38,"By Gold Value (Everything)",function()
        local key=U.view=="groupFish" and "groupFishRank" or "groupFarmRank"
        if U.view=="groupFish" then
            local nextMode={gold="count",count="fishgold",fishgold="gold"}
            F.db[key]=nextMode[F.db[key]] or "gold"
        else
            local previous=C.FarmRankMode(F.db[key])
            F.db[key]=previous.next
            if previous.resources~=C.FarmRankMode(F.db[key]).resources then
                resetList(G.itemScroll); resetList(G.latestScroll)
            end
        end
        resetList(G.rankScroll); U.Refresh()
    end)
    -- A shared group-header control: same aligned geometry in both tabs.
    U.postLeaderboard=button(p,515,53,290,37,"Post Leaderboard",function() U.PostLeaderboard() end)
    U.postLeaderboard:SetHidden(true); U.postLeaderboard:SetEnabled(false)
    G.calendarButton=button(p,815,9,187,38,"Calendar",function() U.OpenCalendar() end)
    button(p,815,53,187,37,"Refresh TTC Prices",function() Val.RefreshPrices(); U.Refresh() end)
    local l=card(p,16,113,517,353,"valuepanel")
    G.rankTitle=label(l,12,6,493,31,"Ranked By Collected Gold","ZoFontWinH2")
    label(l,12,39,50,24,"Rank","ZoFontGameSmall",palette.muted)
    label(l,68,39,224,24,"Group Member","ZoFontGameSmall",palette.muted)
    G.rankValueHeader=label(l,297,39,184,24,"Gold Value","ZoFontGameSmall",palette.muted,true)
    G.rankScroll=listScroll(l,12,65,493,278)
    G.newRank=function(i)
        local row=position(WINDOW_MANAGER:CreateControl(nil,G.rankScroll.child,CT_CONTROL),G.rankScroll.child,0,(i-1)*42,469,41)
        local o={control=row,rank=label(row,0,0,54,23,"","ZoFontWinH2",palette.gold),name=label(row,56,0,224,23,""),
            gold=label(row,285,0,184,23,"","ZoFontGame",palette.gold,true),coverage=label(row,56,22,224,18,"","ZoFontGameSmall",palette.muted)}
        o.fill,o.bw=bar(row,285,29,184,6,palette.gold)
        clickable(row,function() if o.key then if G.selected==o.key then G.selected=nil else G.selected=o.key end; resetList(G.itemScroll); U.Refresh() end end)
        return o
    end
    local r=card(p,545,113,463,353,"valuepanel")
    G.itemTitle=label(r,12,6,320,31,"TTC Actual Sale Prices","ZoFontWinH2")
    G.allButton=button(r,342,6,109,32,"All Group",function() G.selected=nil; resetList(G.itemScroll); U.Refresh() end)
    label(r,12,39,245,24,"Resource","ZoFontGameSmall",palette.muted)
    label(r,262,39,165,24,"Avg. Gold / Unit","ZoFontGameSmall",palette.muted,true)
    G.itemScroll=listScroll(r,12,65,439,278)
    G.newItem=function(i)
        local row=position(WINDOW_MANAGER:CreateControl(nil,G.itemScroll.child,CT_CONTROL),G.itemScroll.child,0,(i-1)*42,415,41)
        local o={control=row,icon=texture(row,0,3,29,29,"crystal"),name=label(row,39,0,208,23,""),price=label(row,250,0,165,23,"",nil,palette.gold,true),qty=label(row,39,22,376,18,"","ZoFontGameSmall",palette.muted)}
        bindItem(row,true); return o
    end
    local latest=card(p,16,476,992,316,"valuepanel")
    G.latestTitle=label(latest,12,5,640,32,"Latest Collections","ZoFontWinH2")
    G.logPlayerHeader=label(latest,14,42,300,28,"Player","ZoFontGame",palette.muted)
    G.logItemHeader=label(latest,337,42,313,28,"Collected Item","ZoFontGame",palette.muted)
    G.logTimeHeader=label(latest,668,42,152,28,"Time Obtained","ZoFontGame",palette.muted)
    G.logValueHeader=label(latest,828,42,126,28,"Gold Value","ZoFontGame",palette.muted,true)
    G.latestEmpty=label(latest,14,LOG_TOP+5,940,32,"No Activity Reports Yet.","ZoFontGameLarge",palette.muted)
    local function bindLogRow(o,e)
        o.entry=e; setItem(o.item,e); setItem(o.icon,e)
        if e then
            o.name:SetText(e.member); o.item:SetText(itemNameText(C.TitleName(e.name),e))
            o.time:SetText(F.History.TimeText(e.stamp)); o.icon:SetTexture(Val.Icon(e.id))
            local gold=Val.CollectionValue(e)
            o.value:SetText(gold and Val.Format(gold) or "Unpriced")
        end
    end
    G.bindLogRow=bindLogRow
    local function makeRow(row)
        local h=LOG_STRIDE-1
        local o={control=row,name=label(row,0,0,277,h,"","ZoFontGameLarge"),icon=texture(row,292,3,26,26,"crystal"),
            item=label(row,323,0,313,h,"","ZoFontGameLarge"),time=label(row,654,0,152,h,"","ZoFontGameLarge",palette.muted),
            value=label(row,814,0,126,h,"","ZoFontGameLarge",palette.gold,true)}
        bindItem(o.item,true); bindItem(o.icon,true); return o
    end
    if ZO_ScrollList_AddDataType and ZO_ScrollList_GetDataList and ZO_ScrollList_CreateDataEntry and ZO_ScrollList_Commit and ZO_ScrollList_Clear then
        local list=position(WINDOW_MANAGER:CreateControlFromVirtual(unique(),latest,"ZO_ScrollList"),latest,14,LOG_TOP,964,LOG_HEIGHT)
        G.latestScroll={control=list,virtual=true}
        ZO_ScrollList_AddDataType(list,1,"FarmForecastCollectionLogRow",LOG_STRIDE,function(control,e)
            local o=control.ffLogRow
            if not o then o=makeRow(control); control.ffLogRow=o; G.latestRows[#G.latestRows+1]=o end
            bindLogRow(o,e)
        end,function(control)
            if control.ffLogRow then bindLogRow(control.ffLogRow,nil) end
        end)
    else
        -- Compatibility fallback for hosts without the native virtual list.
        G.latestScroll=listScroll(latest,14,LOG_TOP,964,LOG_HEIGHT)
        G.newLatest=function(i)
            local row=position(WINDOW_MANAGER:CreateControl(nil,G.latestScroll.child,CT_CONTROL),G.latestScroll.child,0,(i-1)*LOG_STRIDE,940,LOG_STRIDE-1)
            return makeRow(row)
        end
    end
    G.disclaimer=label(p,22,800,980,29,"Select a ranked player to see their items. Gold values are estimates, not sale proceeds.","ZoFontGameSmall",palette.muted)

end
function U.Build()
    local root=WINDOW_MANAGER:CreateTopLevelWindow("FarmForecastWindow")
    U.root=root; root:SetDimensions(W,H); root:SetAnchor(CENTER,GuiRoot,CENTER,0,0)
    root:SetClampedToScreen(true); root:SetMouseEnabled(true); root:SetHidden(true); root:SetDrawTier(DT_HIGH)
    root:SetScale(math.min(1,(GuiRoot:GetWidth()-24)/W,(GuiRoot:GetHeight()-24)/H))
    texture(root,0,0,W,H,"root"); texture(root,18,9,51,51,"crystal")
    U.brand=label(root,76,8,223,46,"FarmForecast","ZoFontWinH1",palette.text)
    U.status=label(root,304,9,142,43,"","ZoFontGame",palette.green)
    U.pause=button(root,615,9,125,42,"Pause",F.TogglePause)
    U.finish=button(root,750,9,125,42,"Finish",F.Finish)
    button(root,912,9,129,42,"Close",F.ToggleDashboard)
    local tabs={{"analytics","Solo Farm"},{"groupFarm","Group Farming"},{"groupFish","Group Fishing"},{"retrieval","Retrieve Mats"}}
    U.tabs={}; U.tabLines={}
    for i,t in ipairs(tabs) do
        local key=t[1]; local x=18+(i-1)*256
        U.tabs[key]=button(root,x,80,248,44,t[2],function() U.ShowView(key) end)
        U.tabLines[key]=texture(root,x+12,124,224,2,"white",palette.gold)
    end
    buildAnalytics(root); buildGroup(root); U.BuildRetrieval(root); buildDropdown(root)
    U.ShowView("analytics",true)
    local scene=ZO_Scene:New(U.sceneName,SCENE_MANAGER); U.scene=scene
    scene:AddFragment(ZO_SimpleSceneFragment:New(root)); scene:AddFragment(MOUSE_UI_MODE_FRAGMENT)
    U.Refresh()
end
local function estimateText(v) return v.known>0 and (Val.Format(v.gold).." Gold") or "--" end
local function logOffset(control)
    local slider=control.scrollbar or (control.GetNamedChild and control:GetNamedChild("ScrollBar"))
    if slider and slider.GetValue then
        local ok,value=pcall(slider.GetValue,slider)
        if ok and type(value)=="number" then return math.max(0,value) end
    end
    return 0
end
local function refreshCollectionLog(base,category)
    local v=G.latestScroll; local t=GetTimeStamp()
    local minutes=F.db.windowMinutes or 0; local only=usesResourceFilter(category)
    local ending=base and (base.ended or t) or t
    local cutoff=minutes>0 and ending-minutes*60 or -math.huge
    local count=base and base.timeline and #base.timeline or 0
    local observations=base and base.observations and #base.observations or 0
    local names=base and base.memberNameRevision or 0
    local cache=G.logCache
    local scopeChanged=not cache or cache.base~=base or cache.category~=category or cache.minutes~=minutes or cache.only~=only
    local oldest=cache and cache.rows[#cache.rows]
    if scopeChanged or cache.count~=count or cache.observations~=observations or cache.names~=names
        or cache.ended~=(base and base.ended) or cache.trackGroup~=(base and base.trackGroup) or (oldest and oldest.stamp<cutoff) then
        local rows=C.LatestCollections(base,minutes,t,category,function(e)
            return not only or Val.IsResource(e.id,{priceLink=e.link})
        end)
        G.logCache={base=base,category=category,minutes=minutes,only=only,count=count,observations=observations,names=names,ended=base and base.ended,trackGroup=base and base.trackGroup,rows=rows}
        G.latestEmpty:SetHidden(#rows>0)
        if v.virtual then
            local offset=not scopeChanged and not v.reset and logOffset(v.control) or 0
            local anchor=offset>0 and cache and cache.rows[math.floor(offset/LOG_STRIDE)+1]
            local intra=offset%LOG_STRIDE
            ZO_ScrollList_Clear(v.control)
            local list=ZO_ScrollList_GetDataList(v.control)
            for i,e in ipairs(rows) do list[i]=ZO_ScrollList_CreateDataEntry(1,e) end
            ZO_ScrollList_Commit(v.control)
            if ZO_ScrollList_ScrollAbsolute then
                if anchor then
                    for i,e in ipairs(rows) do if e.uid==anchor.uid then offset=(i-1)*LOG_STRIDE+intra; break end end
                end
                ZO_ScrollList_ScrollAbsolute(v.control,math.min(offset,math.max(0,#rows*LOG_STRIDE-LOG_HEIGHT)))
            end
        else
            ensureRows(G.latestRows,#rows,G.newLatest); sizeList(v,#rows,LOG_STRIDE)
            for i,row in ipairs(G.latestRows) do local e=rows[i]; row.control:SetHidden(not e); G.bindLogRow(row,e) end
        end
    end
    v.reset=false
    -- Price data is live, while event rows remain historical. Refresh only
    -- active/recycled viewport controls, never all thousands of log entries.
    for _,row in ipairs(G.latestRows) do
        if row.entry and not row.control:IsHidden() then
            local value=Val.CollectionValue(row.entry)
            row.value:SetText(value and Val.Format(value) or "Unpriced")
        end
    end
end
-- Party chat shares the exact ranked rows rather than the visible scroll
-- controls (which may only display a subset). Keep the same value formatting.
local function rankValueText(a,mode)
    if mode=="harvest" or mode=="fish" then return Val.Format(a.count) end
    return a.known>0 and Val.Format(a.gold) or (a.units==0 and (mode=="fishgold" and "No Fish" or "No Loot") or "Unpriced")
end
local function postButtonText()
    local q=G.postQueue
    U.postLeaderboard:SetText(q and ("Post Next ("..q.next.."/"..#q.parts..")") or "Post Leaderboard")
end
local function dropPostQueue()
    G.postQueue=nil
    postButtonText()
end
local function partyAvailable()
    return type(GetGroupSize)=="function" and GetGroupSize()>1
end
local function postNotice(msg)
    if d then d("|c94E7BDFarmForecast|r: "..msg) end
end
-- Stay below the native chat length limit, never split a player entry, and
-- keep UTF-8 intact even if a manually edited saved name is abnormally long.
local function chatName(a)
    local name=C.AccountName(a.name) or C.CharacterName(a.name) or "Unknown Account"
    name=name:gsub("[%c|]"," "):gsub("%s+"," "):gsub("^%s+",""):gsub("%s+$","")
    if #name>100 then
        local cut=97
        while cut>0 and (name:byte(cut+1) or 0)>=128 and (name:byte(cut+1) or 0)<192 do cut=cut-1 end
        name=name:sub(1,cut).."..."
    end
    return name~="" and name or "Unknown Account"
end
local function leaderboardParts(header,rows,mode)
    local limit=330
    local countMode=mode=="harvest" or mode=="fish"
    local parts,current={},nil
    for _,a in ipairs(rows) do
        local value=rankValueText(a,mode)
        if not countMode and a.known>0 then value=value.." Gold" end
        local entry=(a.rank and ("#"..a.rank) or "--").." "..chatName(a)..": "..value
        if current and #header+24+#current+2+#entry>limit then
            parts[#parts+1]=current; current=nil
        end
        current=current and (current.."; "..entry) or entry
    end
    if current then parts[#parts+1]=current end
    for i,part in ipairs(parts) do
        parts[i]=header..(#parts>1 and (" ("..i.."/"..#parts..")") or "")..": "..part
    end
    return parts
end
-- Use the native text-entry control to verify that chat truly opened.
-- StartChatInput normally returns nil even if the client ignores the request.
local function chatControls()
    local chat
    if type(ZO_GetChatSystem)=="function" then
        local ok,result=pcall(ZO_GetChatSystem)
        if ok then chat=result end
    end
    chat=chat or CHAT_SYSTEM
    local entry=chat and chat.textEntry
    local edit
    if entry and type(entry.GetEditControl)=="function" then
        local ok,result=pcall(entry.GetEditControl,entry)
        if ok then edit=result end
    end
    edit=edit or ZO_ChatWindowTextEntryEditBox
    return chat,entry,edit
end
local function inspectDraft(message)
    local chat,entry,edit=chatControls()
    local source=edit or entry
    local text
    if source and type(source.GetText)=="function" then
        local ok,result=pcall(source.GetText,source)
        if ok then text=result end
    end
    -- A literal /p prefix is also valid: the game's chat parser routes it
    -- to party when the player presses Enter, even if the channel was Say.
    local correct=text=="/p "..message or (text==message and chat and chat.currentChannel==CHAT_CHANNEL_PARTY)
    return correct==true,text,edit
end
local function afterChatDelay(callback,ms)
    if type(zo_callLater)=="function" then zo_callLater(callback,ms) else callback() end
end
function U.PostLeaderboard(fromChat)
    if (not fromChat and U.postLeaderboard:IsHidden()) or G.postPending or (U.view~="groupFarm" and U.view~="groupFish")
        or (U.retrieval.calendar and U.retrieval.calendar.open) then return false end
    if not partyAvailable() then
        dropPostQueue(); postNotice("Join A Group To Post The Leaderboard."); return false
    end
    local chat=chatControls()
    if CHAT_CHANNEL_PARTY==nil or (type(StartChatInput)~="function" and not (chat and type(chat.StartTextEntry)=="function"))
        or (type(IsChatSystemAvailableForCurrentPlatform)=="function" and not IsChatSystemAvailableForCurrentPlatform()) then
        postNotice("Party Chat Is Unavailable."); return false
    end
    -- With the dashboard remaining open, a second click can happen before
    -- the player presses Enter. Do not overwrite an unsent previous part.
    if G.postPrepared then
        local correct,text,edit=inspectDraft(G.postPrepared)
        if text==G.postPrepared or text=="/p "..G.postPrepared then
            if not correct then
                postNotice("The Current Draft Is No Longer In Party Chat. Clear It Before Preparing Another.")
                return false
            end
            if edit and type(edit.TakeFocus)=="function" then pcall(edit.TakeFocus,edit) end
            postNotice("Press Enter To Send The Current Party Draft, Or Clear It Before Preparing Another.")
            return false
        end
        G.postPrepared=nil
    end
    U.Refresh()
    if not G.postRows or #G.postRows==0 then postNotice("No Leaderboard To Post."); return false end
    if not G.postQueue then
        local parts=leaderboardParts(G.postHeader,G.postRows,G.postMode)
        G.postQueue={parts=parts,next=1}
    end
    local q=G.postQueue
    local message=q.parts[q.next]
    local command="/p "..message
    local pending={}
    G.postPending=pending
    local function stillPending()
        if G.postPending~=pending then return false end
        if G.postQueue~=q or not partyAvailable() then
            G.postPending=nil
            if not partyAvailable() then dropPostQueue(); postNotice("Join A Group To Post The Leaderboard.") end
            return false
        end
        return true
    end
    local function fail()
        if not stillPending() then return end
        G.postPending=nil
        postNotice("Party Chat Did Not Open. Type /ffpost To Retry Or Copy This Party Command:")
        postNotice(command)
    end
    local function verify()
        if not stillPending() then return false end
        local correct,_,edit=inspectDraft(message)
        if not correct then return false end
        if edit and type(edit.TakeFocus)=="function" and type(edit.HasFocus)=="function" then
            local ok,focused=pcall(edit.HasFocus,edit)
            if ok and not focused then pcall(edit.TakeFocus,edit) end
        end
        G.postPending=nil
        G.postPrepared=message
        q.next=q.next+1
        if q.next>#q.parts then
            dropPostQueue(); postNotice("Party Leaderboard Ready. Press Enter To Send.")
        else
            postButtonText()
            postNotice("Party Leaderboard Ready. Press Enter To Send, Then Click Post Next (Or Type /ffpost).")
        end
        return true
    end
    local function fallback()
        if not stillPending() or verify() then return end
        local _,existing=inspectDraft(message)
        if existing and existing~="" and existing~=message and existing~=command then fail(); return end
        local system,entry=chatControls()
        -- A chat addon may intercept the public helper. Ask the normal chat
        -- system to start a text entry directly; this never submits chat.
        if system and type(system.StartTextEntry)=="function" then
            pcall(system.StartTextEntry,system,command,CHAT_CHANNEL_PARTY,nil,true)
        elseif entry and type(entry.Open)=="function" then
            pcall(entry.Open,entry,command)
        end
        afterChatDelay(function()
            if not stillPending() or verify() then return end
            -- The native edit box can still contain a draft without focus.
            -- If its text is empty or our own draft only, use the explicit
            -- party slash command so a wrong-channel message cannot be sent.
            local _,text,box=inspectDraft(message)
            if text~="" and text~=message and text~=command then fail(); return end
            if entry and type(entry.Open)=="function" then pcall(entry.Open,entry,command) end
            if verify() then return end
            if box and type(box.SetText)=="function" then
                pcall(box.SetText,box,command)
                if type(box.TakeFocus)=="function" then pcall(box.TakeFocus,box) end
            end
            if not verify() then fail() end
        end,100)
    end
    local function compose()
        if not stillPending() then return end
        if type(StartChatInput)=="function" then
            -- Explicit /p protects the destination if another chat addon
            -- changes the current channel. The player must press Enter.
            pcall(StartChatInput,command,CHAT_CHANNEL_PARTY)
        end
        afterChatDelay(function()
            if not stillPending() or verify() then return end
            fallback()
        end,100)
    end
    local dashboardOpen=SCENE_MANAGER:IsShowing(U.sceneName)
    local retries=0
    local function waitForChatScene()
        if not stillPending() then return end
        local showing=SCENE_MANAGER:IsShowing(U.sceneName)
        -- Chat is already accessible in the dashboard scene. Preserve the
        -- open dashboard and its mouse/UI mode (no scene hide or base-scene
        -- transition), then compose just after the click has released focus.
        if dashboardOpen then
            if showing then compose() else fail() end
            return
        end
        -- /ffpost is also available from normal gameplay. If the player
        -- closed the dashboard manually, wait for that HUD to settle.
        if showing or type(SCENE_MANAGER.IsShowingBaseScene)~="function" or SCENE_MANAGER:IsShowingBaseScene() then
            compose(); return
        end
        retries=retries+1
        if retries>=15 then fail(); return end
        afterChatDelay(waitForChatScene,100)
    end
    clearItemTooltip(); U.CloseDropdown()
    afterChatDelay(waitForChatScene,dashboardOpen and 80 or 250)
    return true
end
local function refreshGroup(s,all,prices,base,category)
    G.title:SetText(category=="fishing" and "Group Fishing" or "Group Farming")
    G.timeText:SetText(P.Duration(base and base.elapsed)); G.timeFrame:SetText(filterText())
    local fishing=category=="fishing"
    local value=Val.Estimate(all,prices); G.total:SetText("Total: "..estimateText(value))
    local preference=F.db[fishing and "groupFishRank" or "groupFarmRank"]
    local farmMode=C.FarmRankMode(preference)
    local countMode=(fishing and preference=="count") or (not fishing and farmMode.count)
    local fishGold=fishing and preference=="fishgold"
    local mode=countMode and (fishing and "fish" or "harvest") or (fishGold and "fishgold" or "gold")
    -- One computed label drives both the native button and the party draft.
    local rankLabel=fishing and (countMode and "By Fish Caught" or (fishGold and "By Gold Value (Fish Only)" or "By Gold Value (Everything)")) or farmMode.label
    G.rankButton:SetText(rankLabel)
    G.rankTitle:SetText(countMode and (fishing and "Ranked By Fish Caught" or "Ranked By Total Harvested") or (fishGold and "Ranked By Fish Gold Value" or "Ranked By Collected Gold"))
    G.rankValueHeader:SetText(countMode and (fishing and "Fish Caught" or "Total Harvested") or (fishGold and "Fish Gold Value" or "Gold Value"))
    local rows=Val.Rank(s,prices,mode)
    local shareScope=category..":"..tostring(preference)..":"..tostring(F.db.windowMinutes or 0)..":"..tostring(U.historyIndex)
    if G.postBase~=base or G.postScope~=shareScope then
        G.postBase,G.postScope=base,shareScope; dropPostQueue()
    end
    G.postRows,G.postMode=rows,mode
    G.postHeader="FarmForecast - "..(fishing and "Group Fishing" or "Group Farming").." - "..rankLabel
        ..(countMode and "" or " (TTC est.)").." - "..(U.historyIndex>0 and "Saved Session / " or "")..filterText()

    U.postLeaderboard:SetHidden(false); U.postLeaderboard:SetEnabled(#rows>0)
    ensureRows(G.rows,#rows,G.newRank); sizeList(G.rankScroll,#rows,42)
    for i,o in ipairs(G.rows) do
        local a=rows[i]; o.key=a and a.key; o.control:SetHidden(not a)
        if a then
            o.rank:SetText(a.rank and ("#"..a.rank) or "--"); o.name:SetText(a.name); color(o.name,G.selected==a.key and palette.gold or palette.text)
            if countMode then
                o.gold:SetText(rankValueText(a,mode))
                o.coverage:SetText((a.known>0 and ("Priced Loot: "..Val.Format(a.gold).." Gold") or (a.units==0 and "No Loot" or "Unpriced Loot")))
            else
                o.gold:SetText(rankValueText(a,mode))
                o.coverage:SetText(Val.Format(a.known).."/"..Val.Format(a.units)..(fishGold and " Fish Priced" or " Units Priced"))
            end
            progress(o.fill,o.bw,rows[1].score>0 and a.score/rows[1].score or 0)
        end
    end
    local detail=all; local detailName="TTC Actual Sale Prices"
    if G.selected and s then
        for _,m in ipairs(C.MemberList(s)) do if m.key==G.selected then detail=m; detailName=m.name; break end end
    end
    G.itemTitle:SetText(detailName); G.allButton:SetEnabled(G.selected~=nil)
    local items=C.SortedItems(detail); ensureRows(G.items,#items,G.newItem); sizeList(G.itemScroll,#items,42)
    for i,o in ipairs(G.items) do
        local it=items[i]; o.control:SetHidden(not it); setItem(o.control,it)
        if it then
            local price=prices[it.id] and prices[it.id].price
            o.icon:SetTexture(Val.Icon(it.id)); o.name:SetText(itemNameText(C.TitleName(it.name),it))
            o.price:SetText(price and string.format("%.2f",price) or "Unpriced")
            o.qty:SetText(Val.Format(it.quantity).." Collected"..(not price and prices[it.id] and (" | "..prices[it.id].source) or ""))
        end
    end
    -- Rank mode is deliberately not a collection filter: all fishing
    -- receipts remain in the log, totals, calendar and TTC panel.
    refreshCollectionLog(base,category)

end
local function resourceName(base,slot)
    if not slot or slot.id==0 then return "None" end
    local it=base and base.items[slot.id]
    if it then slot.name=C.TitleName(it.name); return slot.name end
    if slot.name then return C.TitleName(slot.name) end
    local m=Val.Resolve(slot.id)
    if m.link and GetItemLinkName then local ok,n=pcall(GetItemLinkName,m.link); if ok and type(n)=="string" and n~="" then return C.TitleName(n) end end
    return F.names[slot.id] or ("Item "..slot.id)
end
local function usable(base,slot)
    return slot and slot.id>0 and (not F.db.resourcesOnly or Val.IsResource(slot.id,base and base.items[slot.id]))
end
local function layout(itemCount)
    local p=U.analytics
    local resourceHeight=itemCount==0 and 78 or (44+math.min(itemCount,6)*24)
    local statsHeight=152+math.floor((#F.db.statSlots-1)/2)*98
    U.statsPanel.ffSkin:SetTexture("FarmForecast/media/stats_padded"..(#F.db.statSlots>2 and "_double" or "")..".dds")
    local graphHeight=188; local analysisY=108+resourceHeight+GAP
    local tableHeight=statsHeight+GAP+graphHeight
    local goalsHeight=168+math.floor((#F.db.goalSlots-1)/2)*110
    U.goalsPanel.ffSkin:SetTexture("FarmForecast/media/goals_violet"..(#F.db.goalSlots>2 and "_double" or "")..".dds")
    local graphY=analysisY+statsHeight+GAP; local goalY=analysisY+tableHeight+GAP; local footerY=goalY+goalsHeight+GAP
    move(U.resourcesPanel,p,0,108,CW,resourceHeight)
    move(U.statsPanel,p,0,analysisY,LEFT,statsHeight); move(U.graphPanel,p,0,graphY,LEFT,graphHeight)
    move(U.tablePanel,p,LEFT+GAP,analysisY,RIGHT,tableHeight); move(U.goalsPanel,p,0,goalY,CW,goalsHeight); move(U.footer,p,0,footerY,CW,44)
    U.tableRowHeight=math.floor((tableHeight-101)/8)
    for i,row in ipairs(U.projections) do
        local y=92+(i-1)*U.tableRowHeight
        move(row.time,U.tablePanel,12,y,87,U.tableRowHeight-1)
        move(row.separator,U.tablePanel,12,y+U.tableRowHeight-1,RIGHT-24,1)
    end
    p:SetHeight(math.max(836,footerY+49))
end
function U.Refresh()
    if not U.root then return end
    local active=F.Current()
    if not active and U.historyIndex==0 and #F.db.history>0 then U.historyIndex=1 end
    local base=session()
    local scrollKey=tostring(F.db.windowMinutes)..":"..tostring(F.db.resourcesOnly)..":"..tostring(C.FarmRankMode(F.db.groupFarmRank).resources)
    if U.lastScrollKey~=scrollKey then U.lastScrollKey=scrollKey; resetList(U.resourceScroll); resetList(G.rankScroll); resetList(G.itemScroll); resetList(G.latestScroll) end
    if U.lastSession~=base then U.lastSession=base; U.page=1; G.selected=nil; resetList(U.resourceScroll); resetList(G.rankScroll); resetList(G.itemScroll); resetList(G.latestScroll) end
    local state=active and active.state or "idle"
    U.status:SetText(state=="running" and "Session Active" or state=="paused" and "Session Paused" or "Tracking Stopped")
    color(U.status,state=="running" and palette.green or palette.muted)
    U.pause:SetText(state=="running" and "Pause" or "Resume"); U.finish:SetEnabled(active~=nil)
    if U.retrieval.calendar and U.retrieval.calendar.open then U.postLeaderboard:SetHidden(true); U.postLeaderboard:SetEnabled(false); U.RefreshCalendar(); return end
    if U.view=="retrieval" then
        U.RefreshRetrieval()
        return
    end
    if U.view=="groupFarm" or U.view=="groupFish" then
        local category=U.view=="groupFarm" and "farming" or "fishing"
        local group=viewAt(base,category,false); local all=C.AnalysisSession(group,"group")
        refreshGroup(group,all,Val.PriceMap(all),base,category); return
    end
    local s=viewAt(base,nil,false); U.analysis=s
    local prices=Val.PriceMap(s)
    U.time:SetText(P.Duration(base and base.elapsed)); U.timeMetric.sub:SetText(filterText())
    U.total:SetText(Val.Format(s and s.units or 0)); U.rate:SetText(rate(P.Rate(s and s.units or 0,s and s.elapsed or 0)))
    U.totalMetric.header:SetText(F.db.resourcesOnly and "Resources Collected" or "Items Collected")
    U.rateMetric.header:SetText(F.db.resourcesOnly and "Resources / Hour" or "Items / Hour")
    U.filterMetric.value:SetText(F.db.resourcesOnly and "Resources" or "Everything"); U.filterMetric.sub:SetText("Click To Switch")
    local items=C.SortedItems(s); ensureRows(U.rows,#items,U.newResourceRow); sizeList(U.resourceScroll,#items,24,math.max(24,math.min(6,#items)*24))
    U.empty:SetText(base and not s and "Rolling Time Filters Are Unavailable For Saved Pre-Update Sessions." or "No Collected Items In The Selected Time Frame.")
    U.empty:SetHidden(#items>0); U.resourceScroll.control:SetHidden(#items==0)
    for i,r in ipairs(U.rows) do
        local it=items[i]; r.id=it and it.id; r.control:SetHidden(not it); setItem(r.control,it)
        if it then
            r.icon:SetTexture(Val.Icon(it.id)); r.name:SetText(itemNameText(C.TitleName(it.name),it)); r.qty:SetText(Val.Format(it.quantity))
            local tint=colors[(it.id%#colors)+1]; for j,t in ipairs(F.db.statSlots) do if t.id==it.id then tint=targetColors[j] end end
            color(r.progress,tint); progress(r.progress,r.bw,it.quantity/items[1].quantity)
        end
    end
    local countOnPage=math.min(6,#items)
    local wantLayout= #F.db.statSlots..":"..#F.db.goalSlots..":"..countOnPage
    if U.lastLayout~=wantLayout then U.lastLayout=wantLayout; layout(countOnPage) end
    U.addStat:SetEnabled(#F.db.statSlots<4); U.addGoal:SetEnabled(#F.db.goalSlots<4)
    U.removeStat:SetEnabled(#F.db.statSlots>1); U.removeGoal:SetEnabled(#F.db.goalSlots>1)
    local q={}; local combined,selected=0,0; local hasRate=false; local used={}
    for i,a in ipairs(U.stat) do
        local t=F.db.statSlots[i]; a.control:SetHidden(not t)
        if t then
            local good=usable(base,t); local f=P.ForItem(good and s or nil,good and t.id or nil,0)
            local n=resourceName(base,t); local item=t.id>0 and (base and base.items[t.id] or {id=t.id}) or nil; setItem(a.icon,item); setItem(a.name,item); a.name:SetText(itemNameText(n,item)); a.count:SetText(good and f.rate and (rate(f.rate).." / Hr") or "--")
            a.sample:SetText(t.id==0 and "Choose A Collected Resource" or not good and "Hidden By Resources Filter" or f.averageDropSeconds and ("Avg 1 Drop / "..P.Duration(f.averageDropSeconds)..(f.sample=="Small Sample" and "  | Small Sample" or "")) or f.sample)
            if good and not used[t.id] then used[t.id]=true; q[i]={name=n,rate=f.rate,item=item}; selected=selected+1; if f.rate~=nil then combined=combined+f.rate; hasRate=true end end
        end
    end
    local chart=U.graph; local max=P.AxisCeiling(10*combined)
    for i,l in ipairs(chart.ticks) do l:SetText(Val.Format((i-1)*max/4)) end
    for i,c in ipairs(chart.lines) do
        local item=q[i]; local v=i==5 and selected>1 and hasRate and combined or item and item.rate
        c:SetHidden(v==nil or v==false)
        if type(v)=="number" then setLine(c,chart.plot,0,chart.h,chart.w,chart.h-chart.h*math.min(1,v*10/max)) end
        chart.legend[i]:SetText(i==5 and (selected>1 and "Combined" or "") or (item and ("— "..itemNameText(item.name,item.item,true)) or ""))
    end
    local columns={}; for i=1,4 do if q[i] then columns[#columns+1]=i end end
    columns[#columns+1]=5; local bySlot={}; for i,j in ipairs(columns) do bySlot[j]=i end
    local width=math.floor((RIGHT-114)/#columns)
    for j,h in ipairs(U.headers) do
        local pos=bySlot[j]; h:SetHidden(not pos)
        if pos then move(h,U.tablePanel,102+(pos-1)*width,63,width-4,27); h:SetText(j==5 and "Total" or itemNameText(q[j].name,q[j].item,true)) end
        for i,row in ipairs(U.projections) do local cell=row.cells[j]; cell:SetHidden(not pos)
            if pos then move(cell,U.tablePanel,102+(pos-1)*width,92+(i-1)*U.tableRowHeight,width-4,U.tableRowHeight-1); cell:SetText(expected(P.Expected(j==5 and (hasRate and combined or nil) or (q[j] and q[j].rate),row.h))) end
        end
    end
    for i,g in ipairs(U.goals) do
        local t=F.db.goalSlots[i]; g.control:SetHidden(not t)
        if t then
            local good=usable(base,t); local covered=good and s and C.Covered(s,t.id); local f=P.ForItem(covered and s or nil,t.id,t.goal)
            local item=t.id>0 and (base and base.items[t.id] or {id=t.id}) or nil; setItem(g.icon,item); setItem(g.name,item); g.name:SetText(itemNameText(resourceName(base,t),item)); g.icon:SetHidden(false)
            if not g.edit.ffFocused then g.edit:SetText(tostring(t.goal)) end
            g.edit:SetMouseEnabled(true); g.edit.ffBackdrop:SetHidden(false)
            local fraction=covered and (t.goal==0 and 1 or math.min(1,f.count/t.goal)) or 0
            g.collected:SetText(covered and ("Collected: "..Val.Format(f.count).." / "..Val.Format(t.goal)) or t.id==0 and "Choose A Collected Resource" or not good and "Hidden By Resources Filter" or "No Tracked Data")
            g.percent:SetText(covered and string.format("%.1f%%",100*fraction) or "--"); progress(g.fill,g.bw,fraction); g.eta:SetText(covered and P.ETA(f.eta) or "--")
        end
    end
    local value=Val.Estimate(s,prices); U.value:SetText(estimateText(value)); U.valueNote:SetText((value.unknown>0 and Val.Format(value.unknown).." Unpriced | " or "").."TTC Actual Sales")
end
-- Retrieval panel is a distinct tab; the bank uses an overlay instead of
-- opening the custom scene (which could end the active banker interaction).
local V={source="craft", wants={}, requests={{query="",qty=0}}, rows={}, preview=nil}
local REQUEST_TOP,REQUEST_STRIDE,REQUEST_MAX_VISIBLE=153,43,10
U.retrieval=V
function U.ShowView(view,noRefresh)
    local changed=U.view~=view
    if changed and U.focusedEdit then U.focusedEdit:LoseFocus() end
    U.view=view; clearItemTooltip()
    if changed then dropPostQueue() end
    U.postLeaderboard:SetHidden(view~="groupFarm" and view~="groupFish"); U.postLeaderboard:SetEnabled(false)
    U.scroll:SetHidden(view~="analytics"); U.group.root:SetHidden(view~="groupFarm" and view~="groupFish")
    V.root:SetHidden(view~="retrieval"); if V.calendar then V.calendar.open=false; V.calendar.root:SetHidden(true) end; U.CloseDropdown()
    for key,tab in pairs(U.tabs) do tab:SetEnabled(key~=view); U.tabLines[key]:SetHidden(key~=view) end
    if changed then G.selected=nil; resetList(G.rankScroll); resetList(G.itemScroll); resetList(G.latestScroll) end
    if not noRefresh then U.Refresh() end
end
local K=F.Catalog
local function requestLists()
    F.db.retrieval=F.db.retrieval or {}
    local lists=F.db.retrieval.requests
    if not lists then lists={}; F.db.retrieval.requests=lists end
    return lists
end
local function replaceRequests(source,requests)
    requestLists()[source]=requests
    if V.source==source then V.requests=requests; V.scrollIntent="top" end
end
local function loadRequests(source)
    local lists=requestLists()
    if not lists[source] or #lists[source]==0 then lists[source]={{query="",qty=0}} end
    V.requests=lists[source]
end
local function edited()
    if R.Armed(V.source) then R.Cancel(V.source); R.lastMessage="Request Changed. Confirm Again To Withdraw."
    elseif R.Batch(V.source) then R.Cancel(V.source); R.lastMessage="" end
end
local function setSource(source)
    if V.source~=source then
        if U.focusedEdit then U.focusedEdit:LoseFocus() end
        V.source=source; loadRequests(source); V.scrollIntent="top"; V.preview=nil; V.snap=nil; R.lastMessage="" end
    U.Refresh()
end
local function resetSuggestions()
    V.searchRow=nil
    if U.dropdown then U.CloseDropdown() end
end
local function selectMaterial(a,req,o)
    if a.request~=req or R.FindPending() then return end
    edited(); req.id=o.id; req.query=o.label
    if req.qty==0 then req.qty=1 end
    resetSuggestions()
    a.search.ffSetting=true; a.search:LoseFocus(); a.search:SetText(req.query); a.search.ffSetting=false
    U.Refresh()
end
local function searchMaterial(a,open)
    local req=a.request
    if not req or R.FindPending() then return end
    if not req.query or not req.query:match("%S") then resetSuggestions(); return end
    local choices=K.Search(req.query,V.snap and V.snap.stock,100)
    if #choices==0 then
        choices={{label=K.cursor<=K.MAX_ID and "Searching Game Material Catalog..." or "No Matching Crafting Materials"}}
    end
    if open then
        V.searchRow=a; V.searchQuery=req.query
        U.Dropdown(a.search,"Matching Materials",choices,function(o) if o.id then selectMaterial(a,req,o) end end)
    elseif choices[1].id then
        selectMaterial(a,req,choices[1])
    end
end
function U.RefreshCatalogSuggestions()
    local a=V.searchRow
    if not a or not U.dropdown or U.dropdown.root:IsHidden() or not a.request or a.request.query~=V.searchQuery then return end
    local choices=K.Search(a.request.query,V.snap and V.snap.stock,100)
    if #choices==0 then choices={{label=K.cursor<=K.MAX_ID and "Searching Game Material Catalog..." or "No Matching Crafting Materials"}} end
    U.dropdown.options=choices; dropdownRows()
end
local function addRequest()
    if R.FindPending() then return end
    if U.focusedEdit then U.focusedEdit:LoseFocus() end
    resetSuggestions(); edited()
    V.requests[#V.requests+1]={query="",qty=0}
    V.scrollIntent="bottom"; U.Refresh()
end
local function recentSession()
    local s=F.Current()
    if s and next(s.items or {}) then return s end
    return F.db.history[1] or s
end
local function selectRecent()
    local s=recentSession()
    if not s then return end
    edited(); local have={}; for _,req in ipairs(V.requests) do if req.id then have[req.id]=true end end
    K.Seed(V.snap,s)
    if #V.requests==1 and not V.requests[1].id and V.requests[1].query=="" then replaceRequests(V.source,{}) end
    for _,it in ipairs(C.SortedItems(s)) do
        local known=K.items[it.id]
        if known and not have[it.id] then
            V.requests[#V.requests+1]={id=it.id,query=known.name,qty=it.quantity,recent=true}
            have[it.id]=true
        end
    end
    if #V.requests==0 then replaceRequests(V.source,{{query="",qty=0}}) end
    V.scrollIntent="top"; resetSuggestions(); U.Refresh()
end
local function deselectRecent()
    edited(); local keep={}
    for _,req in ipairs(V.requests) do if not req.recent then keep[#keep+1]=req end end
    replaceRequests(V.source,#keep>0 and keep or {{query="",qty=0}})
    V.scrollIntent="top"; resetSuggestions(); U.Refresh()
end
local HDate=F.History
local D={open=false,cells={},rows={},page=1}
V.calendar=D
local function isMaterial(it)
    if not K.items[it.id] then
        local link=it.priceLink or Val.Resolve(it.id).link
        K.Observe(it.id,link,it.name,false)
    end
    return K.items[it.id]~=nil
end
local function closeCalendar()
    U.ShowView(D.origin or "retrieval")
end
local function changeMonth(delta)
    local y,m=HDate.Shift(D.year,D.month,delta)
    local cy,cm=HDate.Today(GetTimeStamp())
    if y<1970 or y>cy or (y==cy and m>cm) then return end
    D.year,D.month=y,m; D.day=math.min(D.day,HDate.Days(y,m))
    if y==cy and m==cm then local _,_,today=HDate.Today(GetTimeStamp()); D.day=math.min(D.day,today) end
    D.data=nil; D.feedback=""; resetList(D.scroll); clearItemTooltip(); U.RefreshCalendar()
end
function U.OpenCalendar()
    if U.view=="retrieval" and R.FindPending() then return end
    for _,a in ipairs(V.rows) do
        if a.qty.ffFocused then a.qty:LoseFocus() end
        if a.search.ffFocused then a.search:LoseFocus() end
    end
    resetSuggestions(); clearItemTooltip()
    D.year,D.month,D.day=HDate.Today(GetTimeStamp()); D.data=nil; D.feedback=""
    D.origin=U.view; D.group=false
    D.open=true; V.root:SetHidden(true); G.root:SetHidden(true); D.root:SetHidden(false)
    U.postLeaderboard:SetHidden(true); U.postLeaderboard:SetEnabled(false)
    D.close:SetText(D.origin=="groupFish" and "Back To Group Fishing" or D.origin=="groupFarm" and "Back To Group Farming" or "Back To Requests")
    resetList(D.scroll)
    U.RefreshCalendar()
end
local function importDate(source)
    if R.FindPending() or D.group or D.origin~="retrieval" then return end
    local date=D.data and D.data[D.day]
    if not date then return end
    local requests,count,units=HDate.Import(requestLists()[source],date,isMaterial)
    if count==0 then
        D.feedback="No New Eligible Materials To Add For This Date."
        U.RefreshCalendar(); return
    end
    -- A date import never executes a move, even if an old request is armed.
    R.Cancel(source); replaceRequests(source,requests)
    D.open=false; D.root:SetHidden(true); V.root:SetHidden(false); setSource(source); V.scrollIntent="top"
    R.lastMessage=Val.Format(units).." Units From "..date.key.." Added. Confirm When Ready."
    U.Refresh()
end
function U.BuildCalendar(root)
    local p=card(root,50,132,960,836,"page"); D.root=p; p:SetHidden(true)
    label(p,16,8,395,38,"Collection Calendar","ZoFontWinH1",palette.gold)
    local function mode(group)
        D.group=group; D.data=nil; D.feedback=""; resetList(D.scroll); U.RefreshCalendar()
    end
    D.personal=button(p,416,9,130,38,"Personal",function() mode(false) end)
    D.entireGroup=button(p,554,9,156,38,"Entire Group",function() mode(true) end)
    D.close=button(p,718,9,226,38,"Back To Requests",closeCalendar)
    local cal=card(p,14,60,414,494,"calendar_frame"); D.monthCard=cal
    D.prevMonth=button(cal,12,17,67,37,"<",function() changeMonth(-1) end)
    D.monthTitle=label(cal,86,16,242,38,"","ZoFontWinH2",palette.gold); D.monthTitle:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    D.nextMonth=button(cal,335,17,67,37,">",function() changeMonth(1) end)
    for i,day in ipairs({"Sun","Mon","Tue","Wed","Thu","Fri","Sat"}) do
        local t=label(cal,11+(i-1)*56,65,54,26,day,"ZoFontGameSmall",palette.muted); t:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    end
    for i=1,42 do
        local x=11+((i-1)%7)*56; local y=98+math.floor((i-1)/7)*56
        local a={}
        a.control=card(cal,x,y,54,53,"target_gold")
        a.day=label(a.control,1,3,52,31,"","ZoFontGame",palette.text); a.day:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        a.dot=texture(a.control,18,35,18,3,"white",palette.gold)
        a.selected=texture(a.control,5,45,44,3,"white",palette.blue)
        clickable(a.control,function()
            if a.value and a.available then D.day=a.value; D.feedback=""; resetList(D.scroll); clearItemTooltip(); U.RefreshCalendar() end
        end)
        D.cells[i]=a
    end
    D.today=button(cal,96,445,222,32,"Today",function()
        D.year,D.month,D.day=HDate.Today(GetTimeStamp()); D.data=nil; D.feedback=""; resetList(D.scroll); U.RefreshCalendar()
    end)
    local key=label(p,24,565,400,27,"Gold Mark = Recorded Collections","ZoFontGameSmall",palette.muted)
    local right=card(p,440,60,506,688,"table")
    D.title=label(right,12,8,482,35,"","ZoFontWinH2",palette.gold)
    D.summary=label(right,12,46,482,27,"","ZoFontGame",palette.muted)
    label(right,12,77,320,24,"Item","ZoFontGameSmall",palette.muted)
    label(right,342,77,128,24,"Collected","ZoFontGameSmall",palette.muted,true)
    D.scroll=listScroll(right,12,103,482,536)
    D.newRow=function(i)
        local row=position(WINDOW_MANAGER:CreateControl(nil,D.scroll.child,CT_CONTROL),D.scroll.child,0,(i-1)*35,458,34)
        local a={control=row,icon=texture(row,0,3,28,28,"crystal"),name=label(row,36,0,290,34,""),qty=label(row,330,0,128,34,"","ZoFontGame",palette.text,true),
            player=label(row,2,0,456,34,"","ZoFontGame",palette.gold)}
        bindItem(row,true); return a
    end
    D.empty=label(right,12,108,482,36,"No Recorded Items On This Date.","ZoFontGame",palette.muted)
    D.legacy=label(right,12,645,482,32,"Older Sessions: Totals Assigned To Start Date.","ZoFontGameSmall",palette.warning)
    D.eligible=label(p,18,692,410,32,"","ZoFontGameSmall",palette.muted)
    D.craft=button(p,218,763,350,43,"Add To Craft Bag Retrieval",function() importDate("craft") end)
    D.bank=button(p,582,763,362,43,"Add To Bank Retrieval",function() importDate("bank") end)
    D.feedbackText=label(p,18,727,410,32,"","ZoFontGameSmall",palette.warning)

end
function U.RefreshCalendar()
    if not D.open then return end
    local current=F.Current(); local history=F.db.history
    local count=current and current.timeline and #current.timeline or 0
    local observations=current and current.observations and #current.observations or 0
    local category=D.origin=="groupFarm" and "farming" or D.origin=="groupFish" and "fishing" or nil
    local resources=category=="farming" and usesResourceFilter(category)
    if not D.data or D.lastCurrent~=current or D.lastCount~=count or D.lastObservations~=observations or D.lastHistory~=#history or D.lastResources~=resources then
        D.data=HDate.Month(D.year,D.month,current,history,{group=D.group,activity=category,accept=resources and function(e)
            return Val.IsResource(e.id,{priceLink=e.link})
        end or nil})
        D.lastCurrent=current; D.lastCount=count; D.lastObservations=observations; D.lastHistory=#history; D.lastResources=resources
        D.renderedDate=nil
    end
    D.personal:SetEnabled(D.group); D.entireGroup:SetEnabled(not D.group)
    local cy,cm,cd=HDate.Today(GetTimeStamp())
    D.monthTitle:SetText(HDate.months[D.month].." "..D.year)
    D.prevMonth:SetEnabled(D.year>1970 or D.month>1)
    D.nextMonth:SetEnabled(D.year<cy or (D.year==cy and D.month<cm))
    local offset=HDate.Weekday(D.year,D.month,1)
    for i,a in ipairs(D.cells) do
        local n=i-offset; local day=D.data[n]; a.value=day and n or nil
        a.available=day~=nil and (D.year<cy or D.month<cm and D.year==cy or (D.year==cy and D.month==cm and n<=cd))
        a.control:SetHidden(not day)
        if day then
            a.day:SetText(tostring(n)); color(a.day,a.available and (n==D.day and palette.blue or day.units>0 and palette.gold or palette.text) or palette.muted)
            a.dot:SetHidden(day.units==0); a.selected:SetHidden(n~=D.day)
            a.control.ffSkin:SetTexture("FarmForecast/media/"..(n==D.day and "target_cyan" or day.units>0 and "target_gold" or "page")..".dds")
        end
    end
    local date=D.data[D.day]; if not date then return end
    D.title:SetText(HDate.months[D.month].." "..D.day..", "..D.year)
    local importing=D.origin=="retrieval" and not D.group
    D.craft:SetHidden(not importing); D.bank:SetHidden(not importing); D.eligible:SetHidden(not importing)
    D.legacy:SetHidden(not date.legacy)
    D.feedbackText:SetText(D.feedback or "")
    -- Reuse the monthly aggregate and row controls until the selected data changes.
    if D.renderedDate~=date or D.renderedGroup~=D.group or (importing and D.catalogCursor~=K.cursor) then
        D.renderedDate=date; D.renderedGroup=D.group; D.catalogCursor=K.cursor
        local items=C.SortedItems(date); local entries={}
        if D.group then
            local players={}
            for _,player in pairs(date.players) do players[#players+1]=player end
            table.sort(players,function(a,b)
                local ownA=a.key:sub(1,5)=="self:"; local ownB=b.key:sub(1,5)=="self:"
                if ownA~=ownB then return ownA end
                if a.name~=b.name then return a.name<b.name end
                return a.key<b.key
            end)
            for _,player in ipairs(players) do
                local v=Val.Estimate(player,Val.PriceMap(player))
                entries[#entries+1]={player=player.name.."  |  "..Val.Format(player.units).." Items  |  "..estimateText(v)}
                for _,it in ipairs(C.SortedItems(player)) do entries[#entries+1]=it end
            end
            D.summary:SetText(Val.Format(date.units).." Items Collected  |  "..#players.." Players")
        else
            entries=items
            D.summary:SetText(Val.Format(date.units).." Items Collected  |  "..#items.." Item Types")
        end
        ensureRows(D.rows,#entries,D.newRow); sizeList(D.scroll,#entries,35)
        D.empty:SetHidden(#entries>0)
        for i,row in ipairs(D.rows) do
            local it=entries[i]; row.control:SetHidden(not it); setItem(row.control,it and not it.player and it or nil)
            if it then
                local heading=it.player~=nil
                row.player:SetHidden(not heading); row.icon:SetHidden(heading); row.name:SetHidden(heading); row.qty:SetHidden(heading)
                if heading then row.player:SetText(it.player)
                else row.icon:SetTexture(Val.Icon(it.id)); row.name:SetText(itemNameText(C.TitleName(it.name),it)); row.qty:SetText(Val.Format(it.quantity)) end
            end
        end
        D.eligibleCount=0; D.eligibleUnits=0
        if importing then
            for _,it in ipairs(items) do if isMaterial(it) then D.eligibleCount=D.eligibleCount+1; D.eligibleUnits=D.eligibleUnits+it.quantity end end
        end
    end
    D.eligible:SetText(Val.Format(D.eligibleUnits or 0).." Eligible Crafting Materials  |  "..(D.eligibleCount or 0).." Types")
    local available=importing and (D.eligibleCount or 0)>0 and not R.FindPending()
    D.craft:SetEnabled(available); D.bank:SetEnabled(available)

end
local function refreshMaterialName(a,item)
    local req=a.request
    local selected=req~=nil and req.id~=nil and not a.search.ffFocused
    a.selectedName:SetHidden(not selected)
    a.search:SetHidden(selected)
    if selected then a.selectedName:SetText(itemNameText(C.TitleName(req.query),item)) end
    a.placeholder:SetHidden(a.search.ffFocused or not req or req.query~="")
end
function U.BuildRetrieval(root)
    loadRequests(V.source)
    V.root=position(WINDOW_MANAGER:CreateControl(nil,root,CT_CONTROL),root,50,132,960,836)
    local parent=V.root
    texture(parent,0,0,960,836,"page")
    label(parent,14,10,390,35,"Retrieve Mats","ZoFontWinH2",palette.green)
    V.craft=button(parent,410,10,120,35,"Craft Bag",function() setSource("craft") end)
    V.bank=button(parent,538,10,108,35,"Bank",function() setSource("bank") end)
    V.calendarButton=button(parent,664,10,282,35,"Calendar",U.OpenCalendar)
    V.info=label(parent,14,50,600,27,"","ZoFontGame",palette.muted)
    V.recent=button(parent,338,83,290,34,"Select Recent Session Items",selectRecent)
    V.clearRecent=button(parent,640,83,306,34,"Deselect Recent Session Items",deselectRecent)
    V.selected=label(parent,625,50,321,27,"","ZoFontGameSmall",palette.muted,true)
    label(parent,14,123,410,24,"Material","ZoFontGameSmall",palette.muted)
    label(parent,425,123,132,24,"In Source","ZoFontGameSmall",palette.muted,true)
    label(parent,570,123,125,24,"Backpack","ZoFontGameSmall",palette.muted,true)
    label(parent,700,123,116,24,"Retrieve Qty","ZoFontGameSmall",palette.muted,true)
    V.scroll=listScroll(parent,10,REQUEST_TOP,940,REQUEST_STRIDE)
    V.scroll.slider=V.scroll.control.scrollbar or V.scroll.control:GetNamedChild("ScrollBar")
    if V.scroll.slider and ZO_PostHookHandler then
        -- The autocomplete popup is anchored to a particular field, not
        -- inside this scroll child. Close it when that field moves. Release
        -- an editor that is scrolled entirely out of view so it cannot
        -- capture keyboard input invisibly.
        ZO_PostHookHandler(V.scroll.slider,"OnValueChanged",function(_,value)
            if U.view~="retrieval" or V.layoutChanging or type(value)~="number" then return end
            if V.searchRow then resetSuggestions() end
            local field=U.focusedEdit
            local i=field and field.ffRequestIndex
            local y=i and (i-1)*REQUEST_STRIDE
            if y and V.scroll.viewport and (y+REQUEST_STRIDE<=value or y>=value+V.scroll.viewport) then
                field:LoseFocus()
            end
        end)
    end
    local function newRow(i)
        local child=V.scroll.child
        local row=position(WINDOW_MANAGER:CreateControl(nil,child,CT_CONTROL),child,0,(i-1)*REQUEST_STRIDE,V.scroll.w,REQUEST_STRIDE-2)
        local a={control=row,icon=texture(row,4,6,27,27,"crystal"),stock=label(row,415,1,132,36,"",nil,nil,true),
            backpack=label(row,560,1,125,36,"",nil,palette.muted,true)}
        bindItem(a.icon,true)
        a.search=edit(row,39,3,372,34,"",function(v)
            if a.search.ffSetting or not a.request then return true,v end
            -- Leaving the field keeps typed text; only explicit selection or
            -- Enter on the best matching item commits a new material identifier.
            a.request.query=v
            return true,v
        end,80,true)
        a.search:SetHandler("OnTextChanged",function(self)
            if not self.ffFocused or self.ffSetting or not a.request then return end
            edited(); a.request.query=self:GetText(); a.request.id=nil; a.request.recent=nil; a.request.historyDate=nil
            U.Refresh(); searchMaterial(a,true)
        end)
        a.search:SetHandler("OnEnter",function(self)
            if not a.request then return end
            searchMaterial(a,false); if not a.request.id then searchMaterial(a,true) end
        end)
        a.search:SetHandler("OnEscape",function(self)
            resetSuggestions(); self:LoseFocus()
        end)
        a.placeholder=label(row,45,3,360,34,"Type A Material Name","ZoFontGame",palette.muted)
        a.placeholder:SetMouseEnabled(false)
        a.selectedName=label(a.search.ffBackdrop,6,0,360,34,"","ZoFontGame",palette.text)
        a.selectedName:SetMouseEnabled(false); a.selectedName:SetHidden(true)
        if DL_OVERLAY and a.selectedName.SetDrawLayer then a.selectedName:SetDrawLayer(DL_OVERLAY) end
        if DL_OVERLAY and a.placeholder.SetDrawLayer then a.placeholder:SetDrawLayer(DL_OVERLAY) end
        a.search.ffFocusChanged=function(self)
            refreshMaterialName(a,a.currentItem)
            if self.ffFocused and a.request and not a.request.id then searchMaterial(a,true) end
        end
        a.qty=edit(row,690,3,116,34,"0",function(v)
            if a.qty.ffDiscard or not a.request then return false,"0" end
            local n=C.ValidInteger(v,2147483647)
            if n~=nil and n~=a.request.qty then edited(); a.request.qty=n end
            U.Refresh()
            return n~=nil,(not a.request.id and a.request.qty==0 and "" or a.request.qty)
        end,10)
        a.qty.ffFocusChanged=function(self) if self.ffFocused then resetSuggestions() end end
        a.search.ffRequestIndex=i; a.qty.ffRequestIndex=i
        a.remove=button(row,815,3,99,35,"Remove",function()
            if R.FindPending() then return end
            if U.focusedEdit then U.focusedEdit:LoseFocus() end
            edited(); for j,req in ipairs(V.requests) do if req==a.request then table.remove(V.requests,j); break end end
            if #V.requests==0 then replaceRequests(V.source,{{query="",qty=0}}) end
            resetSuggestions(); U.Refresh()
        end)
        return a
    end
    V.newRow=newRow

    V.add=button(parent,14,83,196,35,"+ Add Resource",addRequest)
    V.catalogStatus=label(parent,228,592,340,35,"","ZoFontGameSmall",palette.muted)
    V.confirm=button(parent,610,592,156,35,"Confirm",function()
        for _,a in ipairs(V.rows) do
            if a.qty.ffFocused then a.qty:LoseFocus() end
            if a.search.ffFocused then a.search:LoseFocus() end
        end
        resetSuggestions(); U.Refresh()
        for _,req in ipairs(V.requests) do
            if not req.id and req.query~="" then R.lastMessage="Choose A Matching Material For Each Request Before Confirming."; U.Refresh(); return end
        end
        R.Confirm(V.source,V.wants); U.Refresh()
    end)
    V.reset=button(parent,780,592,166,35,"Reset",function()
        if R.active or R.issuing then return end
        local _,pending=R.FindPending()
        local discarding=pending and ((pending.source==BAG_VIRTUAL)==(V.source=="craft"))
        if U.focusedEdit then U.focusedEdit:LoseFocus() end
        if discarding then
            if not R.DiscardPending(V.source) then return end
        elseif not R.Cancel(V.source) then return
        else R.lastMessage="" end
        replaceRequests(V.source,{{query="",qty=0}}); resetSuggestions(); U.Refresh()
    end)
    V.previewLabel=label(parent,14,696,932,26,"","ZoFontGame",palette.green)
    V.message=label(parent,14,726,932,29,"","ZoFontGameSmall",palette.warning)
    V.go=button(parent,14,761,260,43,"Resume Batch",function()
        local batch=R.Batch(V.source)
        if batch and batch.state=="running" then R.StopBatch(V.source)
        elseif R.Armed(V.source) then R.Process(V.source,true) end
        U.Refresh()
    end)
    V.resolveText=label(parent,14,761,380,43,"Actual Received (0 = None):","ZoFontGame",palette.warning)
    V.resolveEntry=edit(parent,395,767,109,30,"",function(v) return true,v end,10)
    local function recordQuantity(amount)
        if R.active or R.issuing then return end
        if U.focusedEdit then U.focusedEdit:LoseFocus() end
        local owner=R.FindPending()
        if owner and R.Resolve(owner,amount) then V.resolveEntry:SetText("") end
        U.Refresh()
    end
    V.resolve=button(parent,516,761,190,43,"Record Quantity",function()
        recordQuantity(V.resolveEntry:GetText())
    end)
    V.resolveNone=button(parent,720,761,226,43,"No Items Received",function()
        recordQuantity(0)
    end)
    V.note=label(parent,284,761,660,43,"One Confirmation Per List; No Session Limit.","ZoFontGameSmall",palette.muted)
    -- A single launcher appears at an ordinary personal banker, no scene switch.
    local launcher=WINDOW_MANAGER:CreateTopLevelWindow("FarmForecastBankLauncher")
    V.launcher=launcher
    launcher:SetDimensions(255,44)
    launcher:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,18,170)
    launcher:SetClampedToScreen(true)
    launcher:SetDrawTier(DT_HIGH)
    launcher:SetMouseEnabled(true)
    launcher:SetHidden(true)
    button(launcher,0,0,255,44,"FarmForecast: Retrieve Mats",function()
        if R.BankAvailable() then U.OpenBankOverlay() end
    end)
    R.OnResolved=function(owner,id,qty,bag)
        if owner==F.db.retrieval then
            local source=bag==BAG_VIRTUAL and "craft" or "bank"
            for _,req in ipairs(requestLists()[source] or {}) do
                if req.id==id and qty>0 then local n=math.min(req.qty,qty); req.qty=req.qty-n; qty=qty-n end
            end
        end
    end
    R.OnBatchComplete=function(source)
        replaceRequests(source,{{query="",qty=0}})
    end
    U.BuildCalendar(root)
end
function U.OpenBankOverlay()
    if not R.BankAvailable() then return end
    U.bankOverlay=true
    V.launcher:SetHidden(true)
    setSource("bank"); V.preview=nil
    U.root:SetHidden(false)
    U.ShowView("retrieval")
end
function U.CloseBankOverlay()
    if U.bankOverlay then
        U.CloseDropdown(); U.bankOverlay=false; U.root:SetHidden(true); V.preview=nil
    end
end
function U.UpdateBankLauncher()
    if not V.launcher then return end
    local available=R.BankAvailable()
    V.launcher:SetHidden(not available or U.bankOverlay==true)
    if not available then U.CloseBankOverlay() end
end
function U.RefreshRetrieval()
    if not V.root then return end
    local locked=R.FindPending()~=nil
    V.craft:SetEnabled(V.source~="craft"); V.bank:SetEnabled(V.source~="bank"); V.calendarButton:SetEnabled(not locked)
    local snap=R.Snapshot(V.source); V.snap=snap
    K.Seed(snap,recentSession())
    local total,recent=0,false
    V.wants={}
    for _,req in ipairs(V.requests) do
        if req.id then
            total=total+req.qty
            V.wants[req.id]=math.min(2147483647,(V.wants[req.id] or 0)+req.qty)
        end
        if req.recent then recent=true end
    end
    V.info:SetText((V.source=="craft" and "Craft Bag" or "Personal Bank").."  |  "..
        (V.source=="bank" and not snap.bankOpen and "Open The Banker To See Your Materials" or (snap.free.." Empty Backpack Slots")))
    if locked then
        local _,pending=R.FindPending()
        local fromCurrent=(pending.source==BAG_VIRTUAL)==(V.source=="craft")
        V.info:SetText(R.active and "Withdrawal In Progress. Stop Batch To Pause After The Current Move."
            or (fromCurrent and "Withdrawal Paused. Record Quantity Or Discard Batch."
                or ("Pending "..R.SourceName(pending.source).." Withdrawal. Record Below Or Switch Source To Discard.")))
    end
    local batch=R.Batch(V.source)
    V.selected:SetText(batch and (Val.Format(batch.completed or 0).." / "..Val.Format(batch.total).." Units Retrieved") or (Val.Format(total).." Requested Units"))
    V.recent:SetEnabled(not locked and (F.Current()~=nil or F.db.history[1]~=nil)); V.clearRecent:SetEnabled(not locked and recent); V.add:SetEnabled(not locked)
    -- Expand with the request count up to ten visible rows; thereafter the
    -- native scroll container shows more rows without moving the actions.
    local viewport=math.max(1,math.min(REQUEST_MAX_VISIBLE,#V.requests))*REQUEST_STRIDE
    ensureRows(V.rows,#V.requests,V.newRow)
    local confirmY=REQUEST_TOP+viewport+35
    if V.confirmY~=confirmY then
        V.confirmY=confirmY
        move(V.catalogStatus,V.root,14,confirmY,580,35)
        move(V.confirm,V.root,610,confirmY,156,35)
        move(V.reset,V.root,780,confirmY,166,35)
    end
    V.catalogStatus:SetText(K.cursor<=K.MAX_ID and ("Search Index: "..math.floor(100*(K.cursor-1)/K.MAX_ID).."% Built") or "")
    local boundCount=math.max(V.boundCount or 0,#V.requests)
    for i=1,boundCount do
        local a=V.rows[i]
        local req=V.requests[i]
        local changed=a.request~=req
        if changed then
            if a.search.ffFocused then a.search.ffSetting=true; a.search:LoseFocus(); a.search.ffSetting=false end
            if a.qty.ffFocused then a.qty.ffDiscard=true; a.qty:LoseFocus(); a.qty.ffDiscard=false end
        end
        a.request=req; a.control:SetHidden(not req)
        for _,field in ipairs({a.search,a.qty}) do
            if field.ffAllowed~=(not locked) then
                field.ffAllowed=not locked
                if locked and field.ffFocused then
                    field.ffSetting=true; field.ffDiscard=true
                    field:LoseFocus()
                    field.ffSetting=false; field.ffDiscard=false
                end
                field:SetMouseEnabled(not locked); field.ffBackdrop:SetMouseEnabled(not locked)
                if field.SetEditEnabled then field:SetEditEnabled(not locked) end
            end
        end
        a.remove:SetEnabled(not locked)
        local item=req and req.id and (snap.items[req.id] or K.items[req.id])
        setItem(a.icon,item); a.currentItem=item
        if req then
            if changed or not a.search.ffFocused then a.search.ffSetting=true; a.search:SetText(req.query); a.search.ffSetting=false end
            local icon="FarmForecast/media/crystal.dds"
            local link=itemLink(item)
            if link and GetItemLinkInfo then local yes,result=pcall(GetItemLinkInfo,link); if yes and result and result~="" then icon=result end end
            refreshMaterialName(a,item); a.icon:SetTexture(icon); a.stock:SetText(req.id and (V.source=="bank" and not snap.bankOpen and "--" or Val.Format(snap.stock[req.id] or 0)) or "--")
            a.backpack:SetText(req.id and Val.Format(snap.backCount[req.id] or 0) or "--")
            if changed or not a.qty.ffFocused then a.qty:SetText(not req.id and req.qty==0 and "" or tostring(req.qty)) end
        end
    end
    V.boundCount=#V.requests
    V.layoutChanging=true
    sizeList(V.scroll,#V.requests,REQUEST_STRIDE,viewport)
    V.layoutChanging=false
    if V.scrollIntent then
        local intent=V.scrollIntent; V.scrollIntent=nil
        local slider=V.scroll.slider
        local offset=intent=="bottom" and math.max(0,V.scroll.contentHeight-V.scroll.viewport) or 0
        if slider and slider.SetValue then
            slider:SetValue(offset)
            -- Some UI layouts update the scroll range on the following
            -- frame. Retry once after a deliberate add, not each refresh.
            if offset>0 and zo_callLater then
                local requests,count=V.requests,#V.requests
                zo_callLater(function()
                    if V.requests==requests and #V.requests==count and V.scroll and U.view=="retrieval" and not V.calendar.open then
                        slider:SetValue(offset)
                    end
                end,0)
            end
        elseif intent=="top" then resetList(V.scroll) end
    end
    local owner,pending=R.FindPending()
    local ok,why=R.CanWithdraw(V.source)
    local armed=R.Armed(V.source)
    V.preview=ok and armed and R.Next(snap,armed) or nil
    V.confirm:SetEnabled(total>0 and not pending)
    local unresolved=pending~=nil and not R.active and not R.issuing
    local ownPending=pending and ((pending.source==BAG_VIRTUAL)==(V.source=="craft"))
    -- Reset is an escape hatch once a transfer is no longer in flight.
    -- The explicit label makes clear that the pending intent and list will
    -- be discarded, not retried or credited.
    V.reset:SetText(unresolved and ownPending and "Discard Batch" or "Reset")
    V.reset:SetEnabled(not R.active and not R.issuing)
    local ownActive=R.active and ownPending
    local running=batch and batch.state=="running"
    local waiting=batch and batch.state=="waitingBank"
    V.go:SetHidden(unresolved or not armed or waiting==true)
    V.go:SetText(ownActive and (running and "Stop Batch" or "Stopping...") or "Resume Batch")
    V.go:SetEnabled((ownActive and running==true) or (not pending and V.preview~=nil))
    V.note:SetHidden(unresolved or not armed)
    V.note:SetText(ownActive and "Stop After The Current Verified Stack." or "One Confirmation Per List; No Session Limit.")
    V.resolveText:SetHidden(not unresolved)
    -- Reset the recovery edit only when the pending record changes, and
    -- explicitly restore the native edit's mouse/keyboard state when shown.
    local recovery=unresolved and pending or nil
    if V.recoveryPending~=recovery then
        if V.resolveEntry.ffFocused then V.resolveEntry:LoseFocus() end
        V.resolveEntry:SetText("")
        V.recoveryPending=recovery
    end
    V.resolveEntry.ffAllowed=unresolved
    V.resolveEntry:SetMouseEnabled(unresolved); V.resolveEntry.ffBackdrop:SetMouseEnabled(unresolved)
    if V.resolveEntry.SetEditEnabled then V.resolveEntry:SetEditEnabled(unresolved) end
    V.resolveEntry.ffBackdrop:SetHidden(not unresolved); V.resolveEntry:SetHidden(not unresolved)
    V.resolve:SetHidden(not unresolved); V.resolve:SetEnabled(unresolved)
    V.resolveNone:SetHidden(not unresolved); V.resolveNone:SetEnabled(unresolved)
    if pending then
        V.previewLabel:SetText((unresolved and "Check Previous Move: " or "Pending: ")..pending.qty.." x "..itemNameText(C.TitleName(pending.name),pending.sourceLink and {id=pending.id,link=pending.sourceLink} or snap.items[pending.id] or K.items[pending.id]).." From "..pending.sourceName)
    elseif V.preview then
        V.previewLabel:SetText("Next: "..V.preview.qty.." x "..itemNameText(C.TitleName(snap.items[V.preview.id].name),snap.items[V.preview.id]).." From "..R.SourceName(V.preview.source).." To Backpack")
    else
        V.previewLabel:SetText(waiting and "Bank Requests Confirmed. Visit Your Personal Bank." or
            (batch and batch.state=="complete" and "Withdrawal Complete." or
             (not armed and "Choose Materials And Quantities, Then Confirm." or (ok and (batch and batch.reason or "Waiting For Available Stock Or Backpack Space.") or why))))
    end
    V.message:SetText((pending and R.lastMessage) or (batch and batch.reason) or (batch and batch.state=="complete" and "All Requested Materials Retrieved.") or (not batch and R.lastMessage) or "")
end
