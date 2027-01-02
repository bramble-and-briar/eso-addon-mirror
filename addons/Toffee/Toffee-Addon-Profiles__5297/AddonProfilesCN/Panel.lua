-- ESO keyboard / mouse UI. The scrollbar addresses a continuous list of rows.
local A=AddonProfilesCN
local T=A.T
local WM=WINDOW_MANAGER
local U={tab=1,offset=0,query="",rows={},cards={},tabs={},expanded={},pending={}}
A.panel=U
local W,H=1212,980
local guideWidth=225
local function filterTop(i) return 59+(i-1)*44 end
local function infoTop(count) return filterTop(count)+37+16 end
local C={bg="08161D",side="081219",row="122733",alt="10212C",line="28414A",muted="B3C6D2",
    text="EDF4F9",gold="F6CB80",teal="64E5D5",danger="FF988D",life="A5DA87",pve="64DCEE",
    pvp="FF927D",common="B1C5E4",unknown="EBC983",dim="91A7B7",hover="253C4E",
    active="113A40",dark="07171F",ok="8AE2B8"}
local icons={life="inventory/inventory_tabicon_craftbag_blacksmithing_up.dds",
    pve="lfg/lfg_indexicon_dungeon_up.dds",pvp="lfg/lfg_indexicon_battlegrounds_up.dds",
    check="cadwell/check.dds",shield="lfg/gamepad/lfg_roleicon_tank.dds",
    search="miscellaneous/search_icon.dds"}
local scenes,names
C.original=C.gold
icons.original=icons.shield
local function initStrings()
    scenes={life=T("采集与制造","Gathering & Crafting"),pve=T("PVE  ·  副本与试炼","PVE  ·  Dungeons & Trials"),
        pvp=T("PVP  ·  战场与联盟战争","PVP  ·  Battlegrounds & Alliance War"),original=T("原始配置","Original")}
    names={T("推荐关闭","Disable"),T("全部插件","All Add-ons"),T("未分类","Untagged"),T("依赖库","Libraries"),T("推荐开启","Enable")}
end
local refresh,showForm,showTag,review,choose,render
local function rgb(hex,a)
    return tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255,a or 1
end
local function place(c,p,x,y,w,h)
    c:SetDimensions(w,h)
    c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y)
    return c
end
local function node(p,x,y,w,h,kind)
    return place(WM:CreateControl(nil,p,kind or CT_CONTROL),p,x,y,w,h)
end
local function paint(c,bg,edge)
    c:SetCenterColor(rgb(bg))
    c:SetEdgeColor(rgb(edge or bg))
end
local function box(p,x,y,w,h,bg,edge,level)
    local b=node(p,x,y,w,h,CT_BACKDROP)
    b:SetEdgeTexture(nil,1,1,1)
    b:SetDrawLayer(DL_BACKGROUND)
    b:SetDrawLevel(level or 2)
    b:SetMouseEnabled(false)
    paint(b,bg,edge)
    return b
end
local function write(l,s,color)
    l:SetText(s or "")
    if color then l:SetColor(rgb(color)) end
end
local function label(p,x,y,w,h,s,color,font,align)
    local l=node(p,x,y,w,h,CT_LABEL)
    l:SetFont(font or "ZoFontGame")
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    l:SetMaxLineCount(1)
    l:SetMouseEnabled(false)
    write(l,s,color or C.text)
    return l
end
local function icon(p,key,x,y,size)
    local t=node(p,x,y,size,size,CT_TEXTURE)
    t:SetTexture("/esoui/art/"..icons[key])
    t:SetMouseEnabled(false)
    return t
end
local function showTip(c,s)
    if s and s~="" and InformationTooltip then
        InitializeTooltip(InformationTooltip,c,TOPRIGHT,0,5,BOTTOMRIGHT)
        SetTooltipText(InformationTooltip,s)
    end
end
local function clearTip()
    if InformationTooltip then ClearTooltip(InformationTooltip) end
end
local function style(b,s,fg,bg,edge)
    b.fill=bg or C.row
    b.border=edge or b.fill
    write(b.txt,s,fg or C.text)
    paint(b.back,b.fill,b.border)
end
local function btn(p,x,y,w,h,s,callback)
    local b=node(p,x,y,w,h,CT_BUTTON)
    b:SetMouseEnabled(true)
    b.back=box(b,0,0,w,h,C.row,C.line,5)
    b.txt=label(b,2,0,w-4,h,"",C.text,"ZoFontGameBold",TEXT_ALIGN_CENTER)
    style(b,s,C.text,C.row,C.line)
    b:SetHandler("OnMouseEnter",function(self)
        paint(self.back,C.hover,C.teal)
        if self.fill==C.teal or self.fill==C.gold then self.txt:SetColor(rgb(C.text)) end
        showTip(self,self.tip)
    end)
    b:SetHandler("OnMouseExit",function(self)
        paint(self.back,self.fill,self.border)
        if self.fill==C.teal or self.fill==C.gold then self.txt:SetColor(rgb(C.dark)) end
        clearTip()
    end)
    b:SetHandler("OnClicked",function(self) clearTip() callback(self) end)
    return b
end
-- The hover target is only the rendered name. Its label retains the full
-- column width for ellipsis. Re-measure when a recycled row gets a new name.
local function nameTarget(parent,caption,x,y,w,h,click)
    local zone=node(parent,x,y,1,1,click and CT_BUTTON or CT_CONTROL)
    zone:SetMouseEnabled(true)
    if click then zone:SetHandler("OnClicked",click) end
    function zone:fit()
        local width=caption:GetTextWidth() or 0
        if width<=0 and caption.GetStringWidth then width=caption:GetStringWidth(caption:GetText() or "") or 0 end
        local height=caption:GetTextHeight() or 0
        width=math.min(w,math.ceil(width))
        height=math.min(h,height>0 and math.ceil(height) or 20)
        if width==self.lastW and height==self.lastH then return end
        self.lastW,self.lastH=width,height
        self:ClearAnchors()
        place(self,parent,x,y+math.floor((h-height)/2),width,height)
    end
    zone:SetHandler("OnEffectivelyShown",function(self) self:fit() end)
    return zone
end
local function fitMural(image,w,h)
    -- Keep the original 2:3 proportions. Anchor the crop on the eyes,
    -- leaving room for the crown above and the shoulders below.
    local visible=math.min(1,h/(w*1.5))
    local top=math.max(0,0.25-visible*0.52)
    image:SetDimensions(w,h)
    image:SetTextureCoords(0,1,top,top+visible)
end
local function reaper(p,x,y,w,h,opacity)
    local image=node(p,x,y,w,h,CT_TEXTURE)
    image:SetTexture("AddonProfilesCN/Reaper.dds")
    fitMural(image,w,h)
    image:SetDrawLayer(DL_BACKGROUND)
    image:SetDrawLevel(1)
    image:SetAlpha(opacity or 1)
    image:SetMouseEnabled(false)
    return image
end
local function makeInfoCard(side,h,top)
    top=top or 478
    local height=math.min(262,h-top-61)
    local small=height<248
    local card=node(side,12,top,201,height)
    card:SetHidden(true)
    card:SetMouseEnabled(false)
    box(card,0,0,201,height,C.dark,C.line)
    box(card,1,0,199,2,C.teal,nil,4)
    local titleH=small and 24 or 44
    card.title=label(card,10,7,181,titleH,"",C.gold,"ZoFontGameBold")
    card.title:SetMaxLineCount(small and 1 or 2)
    card.category=label(card,10,7+titleH,181,21,"",C.teal,"ZoFontGameSmall")
    local start=titleH+(small and 31 or 36)
    local bodyH=height-start-55
    if bodyH<83 then bodyH=height-start-32 end
    card.body=label(card,10,start,181,bodyH,"",C.text,small and "ZoFontGameSmall" or "ZoFontGame")
    card.body:SetMaxLineCount(math.max(3,math.floor(bodyH/(small and 17 or 20))))
    card.body:SetVerticalAlignment(TEXT_ALIGN_TOP)
    local line=start+bodyH+3
    box(card,10,line,181,1,C.line)
    card.detail=label(card,10,line+2,181,height-line-5,"",C.muted,"ZoFontGameSmall")
    card.detail:SetMaxLineCount(height-line<40 and 1 or 2)
    return card
end
local function showInfoCard(c,e,overrideText,overrideGroup)
    local group=A.classify(e)
    local text,source=A.describe(e)
    if overrideText and overrideText~="" then text,source=overrideText,"local"
    elseif source=="author" then text=T("作者原文    ","Author’s notes    ")..text end
    local detail=e.name
    if e.author and e.author~="" then detail=detail..T("\n作者  ","\nBy  ")..e.author end
    write(c.title,e.title or e.name)
    write(c.category,overrideGroup or A.groups[group],overrideGroup and C.teal or C[group])
    write(c.body,text,source=="none" and C.muted or C.text)
    write(c.detail,detail)
    c:SetHidden(false)
end
local function input(p,x,y,w,max,placeholder,change)
    local bg=WM:CreateControlFromVirtual(nil,p,"ZO_EditBackdrop")
    place(bg,p,x,y,w,34)
    local ed=WM:CreateControlFromVirtual(nil,bg,"ZO_DefaultEditForBackdrop")
    ed:ClearAnchors()
    ed:SetAnchor(TOPLEFT,bg,TOPLEFT,8,1)
    ed:SetAnchor(BOTTOMRIGHT,bg,BOTTOMRIGHT,-8,-1)
    ed:SetMaxInputChars(max)
    local hint=label(bg,9,0,w-18,34,placeholder,C.dim)
    ed:SetHandler("OnEscape",function(self) self:LoseFocus() end)
    ed:SetHandler("OnEnter",function(self) self:LoseFocus() end)
    ed:SetHandler("OnTextChanged",function(self)
        local s=self:GetText() or ""
        hint:SetHidden(s~="")
        if change then change(s) end
    end)
    return ed
end
A.widgets={btn=btn,label=label,box=box,style=style,write=write,input=input,nameTarget=nameTarget,C=C,rgb=rgb,clearTip=clearTip,
    reaper=reaper,makeInfoCard=makeInfoCard,showInfoCard=showInfoCard,
    icon=icon,node=node,showTip=showTip}
function A.canQuickSwitch()
    if U.switchingLanguage or next(U.pending) then return false end
    if not U.win or U.win:IsControlHidden() then return true end
    return U.action=="main" and not U.review and not U.search:HasFocus() and not U.edit:HasFocus()
end
local function clearQuery()
    U.category="all"
    A.finishSearch()
    A.hideHistory()
    U.anchor=nil
    U.query=""
    U.offset=0
    U.expanded={}
    U.quiet=true
    U.search:SetText("")
    U.search:LoseFocus()
    U.quiet=false
end
local function notice(s)
    write(U.status,s,C.gold)
end
local function hoverName(row)
    if U.hover and U.hover~=row and U.hover.item then
        U.hover.title:SetColor(rgb(U.hover.titleTint or C.text))
    end
    local e=row and row.item
    U.hover=e and row or nil
    if not U.infoCard then return end
    if not e then U.infoCard:SetHidden(true) return end
    clearTip()
    row.title:SetColor(rgb(C.teal))
    if e.lib then
        local refs=U.plan.used[e.id] or {}
        local names={}
        for _,r in ipairs(refs) do names[#names+1]=r.title end
        local why=#refs>0 and (T("使用此库的插件  ","Used by  ")..table.concat(names,", ")) or
            (U.plan.why[e.id] or T("暂未发现引用此库的插件。","No known users of this library."))
        showInfoCard(U.infoCard,e,why,T("依赖库","Library"))
    else showInfoCard(U.infoCard,e) end
end
local function releaseFocus()
    hoverName(nil)
    A.finishSearch()
    A.hideHistory()
    U.search:LoseFocus()
    U.edit:LoseFocus()
    if U.newPanel and U.newPanel.search then U.newPanel.search:LoseFocus() end
    if U.healthPanel and U.healthPanel.search then U.healthPanel.search:LoseFocus() end
end
local function dismissTag()
    if U.action~="tag" then return end
    U.tag:SetHidden(true)
    U.action=U.tagReturn
    U.tagReturn,U.tagItem,U.onTag=nil,nil,nil
    clearTip()
end
local function close()
    dismissTag()
    clearTip()
    releaseFocus()
    SCENE_MANAGER:HideTopLevel(U.win)
end
local function body(which)
    dismissTag()
    releaseFocus()
    local width=which=="main" and W+guideWidth or W
    U.win:SetDimensions(width,H)
    U.win:SetScale(math.min(1,(GuiRoot:GetWidth()-24)/width,(GuiRoot:GetHeight()-24)/H))
    U.bg:SetWidth(width)
    U.topRule:SetWidth(width-225)
    U.x:ClearAnchors()
    place(U.x,U.win,width-48,19,35,35)
    U.guide:SetHidden(which~="main")
    fitMural(U.mural,width-2,H-4)
    U.mural:SetAlpha(which=="main" and 0.34 or 0.19)
    if U.newPanel and U.newPanel.root then U.newPanel.root:SetHidden(which~="discovery") end
    if U.healthPanel and U.healthPanel.root then U.healthPanel.root:SetHidden(which~="health") end
    U.sideContent:SetHidden(which=="discovery" or which=="health")
    if which=="discovery" then U.batchUndo=nil end
    if which~="main" then U.anchor=nil end
    U.main:SetHidden(which~="main")
    U.form:SetHidden(which~="form")
    U.action=which
    clearTip()
end
local function wheel(_,delta)
    if delta~=0 and U.flat then
        U.slider:SetValue(math.max(0,math.min(#U.flat-U.visible,U.offset-delta*2)))
    end
end

-- Preserve only explicit edits. A dependency that is now required wins over a
-- previously requested shutdown, even when another profile or ESO changed it.
local function currentDraft()
    for id,value in pairs(U.pending) do
        local e=A.g.by[id]
        if not e or (not value and not e.on) then U.pending[id]=nil end
    end
    if not next(U.pending) then return A.currentView(A.g) end
    local r=A.planCurrent(A.g,U.pending)
    local changed=false
    for id,value in pairs(U.pending) do
        if r.want[id]~=value then U.pending[id]=nil changed=true end
    end
    if changed then r=A.planCurrent(A.g,U.pending) end
    if #r.changes==0 then
        U.pending={}
        return A.currentView(A.g)
    end
    return r
end

local function discard()
    U.anchor=nil
    U.pending={}
    A.g=A.read()
    refresh()
    notice(T("已撤销待应用的修改，游戏开关和备份均未改变。","Edits discarded. Your game settings and backup are unchanged."))
end

local function changeSwitch(p,e,on,recommended,confirmed)
    if p.original then
        if on then A.enableCurrent(A.g,U.pending,e)
        else U.pending[e.id]=false end
    else
        A.edit(p,e,on,recommended,confirmed)
    end
end

local function ready()
    if U.review or U.action~="main" then return false end
    A.hideHistory()
    A.finishSearch()
    if A.switchesChanged(A.g) then
        U.anchor=nil
        A.g=A.read()
        refresh()
        notice(T("游戏开关已有变化，已刷新。请重新勾选。","Add-ons changed. Review the refreshed list and try again."))
        return false
    end
    return true
end
local function finishBatch(batch)
    local message=A.acceptBatch(batch)
    refresh()
    if #U.plan.issues==0 then notice(message) end
end
local function bulk(mode,first,last)
    if not first then
        if #U.list==0 or not ready() then return end
        U.anchor=nil
    end
    local batch=A.stageBatch(mode,first,last)
    if #batch.closing>0 then
        U.batch=batch
        showForm("batch")
    else finishBatch(batch) end
end
local function clickRow(row)
    local e=row.item
    if not e or not ready() then return end
    local first,last=A.rangeBounds(e)
    if first then bulk("range",first,last) return end
    U.batchUndo=nil
    local p=A.profile()
    U.anchor={id=e.id,checked=not A.checked(p,e)}
    local on=U.plan.want[e.id]
    if U.tab==5 then
        A.pickEnable(p,e,not (p.enables and p.enables[e.id]))
        refresh()
        return
    end
    if on then
        local linked,optional=A.affected(A.g,U.plan.want,e)
        if #linked>1 or (e.lib and (#optional>0 or U.plan.stale)) or A.pinned(p,e.id) then
            U.linked,U.optional=linked,optional
            U.sourceProfile=p
            showForm(e.lib and "library" or "linked")
            return
        end
    end
    changeSwitch(p,e,not on,U.tab==1,false)
    refresh()
end

local function pinRow(row)
    local e=row.item
    if not e or e.lib or U.review then return end
    U.anchor,U.batchUndo=nil,nil
    local pins=A.db.pins
    local p=A.profile()
    if p.pinExceptions and p.pinExceptions[e.id] then
        p.pinExceptions[e.id]=nil
        A.edit(p,e,true,false)
    else
        pins[e.id]=not pins[e.id] or nil
        for _,profile in ipairs(A.db.profiles) do
            if profile.pinExceptions then profile.pinExceptions[e.id]=nil end
        end
    end
    if pins[e.id] then
        for _,p in ipairs(A.db.profiles) do p.picks[e.id]=nil end
    end
    refresh()
end

local function classifyText(e,group,why)
    local info=A.catalog[e.id] or A.online[e.id]
    local source=A.db.tags[e.id] and T("手动指定","Custom category") or (A.catalog[e.id] and T("内置分类","Built-in") or
        (info and info.group~="unknown" and T("目录匹配","Catalog match") or T("尚未分类","Untagged")))
    return e.title.."\n"..e.name.."\n"..source.." · "..A.groups[group].." · "..why
end
-- The row's category is an independent control, including in Original.
-- Draw the arrow with lines so both game fonts display it consistently.
local function categoryButton(parent,x,y,w,h,left,top,changed)
    local b=btn(parent,x,y,w,h,"",function(self)
        showTag(self.entry,left+w/2,top,h,changed)
    end)
    b.txt:SetDimensions(w-18,h)
    b.txt:SetFont("ZoFontGame")
    for i=0,3 do
        local line=box(b,w-14+i,math.floor(h/2)-2+i,8-2*i,1,C.muted)
        line:SetDrawLayer(DL_OVERLAY)
        line:SetDrawLevel(7)
    end
    return b
end
local function paintCategory(b,e,group)
    b.entry=e
    local manual=A.db.tags[e.id]~=nil
    style(b,A.groups[group],C[group],manual and C.active or C.alt,manual and C[group] or "3A5662")
    b.tip=(manual and T("手动分类","Manual category") or T("自动分类","Auto category"))
        ..T("   ·   点击修改","   ·   Click to change")
        ..(A.isShared() and T("\n对同服账号共享配置生效","\nApplies to shared profiles on this server")
            or T("\n对当前角色的私人配置生效","\nApplies to this character's personal profiles"))
end
A.widgets.categoryButton=categoryButton
A.widgets.paintCategory=paintCategory
local function rowInfo(row,e)
    row.item=e
    local r=U.plan
    local on=r.want[e.id]
    local rec=not U.review and U.tab==1
    local offer=not U.review and U.tab==5
    local pinned=A.pinned(A.profile(),e.id)
    local original=A.profile().original
    local edit=not U.review
    local canTag=edit and not e.lib
    local canPin=canTag and not original
    local checked=edit and A.checked(A.profile(),e)
    local group,why=A.classify(e)
    local state=on and T("已勾选","On") or T("未勾选","Off")
    local shade=on and C.teal or C.dim
    if on~=e.on then
        state=on and T("将开启","Turn on") or T("将关闭","Turn off")
        shade=on and C.ok or C.danger
    elseif rec then state=on and T("可关闭","Disable") or T("已取消","Off") shade=on and C.gold or C.muted
    elseif offer then state=on and T("已选择","Selected") or T("可开启","Available") shade=on and C.teal or C.gold
    elseif e.lib and not r.live then state=on and T("保留","Kept") or T("已关闭","Off") end
    if r.used[e.id] and on and not e.lib and not original then state=T("其他项需要","Required") shade=C.gold end
    if pinned and canPin then state=T("始终开启","Pinned") shade=C.teal end
    local reason=why
    if e.lib then reason=r.why[e.id] or T("依赖库","Library")
    elseif U.review then reason=r.why[e.id] or (on and T("配置已勾选","On in profile") or T("配置未勾选","Off in profile"))
    elseif r.used[e.id] and on and not original then reason=r.why[e.id] end
    local bg=(rec and checked) and "30242B" or row.base
    style(row.hit,"",C.text,bg,bg)
    style(row.arrow,"",C.gold,U.expanded[e.id] and C.active or bg,bg)
    row.arrow.back:SetAlpha(U.expanded[e.id] and 1 or 0.54)
    row.hit.back:SetAlpha(0.54)
    paint(row.endShade,bg)
    row.endShade:SetAlpha(0.54)
    row.hit.tip=classifyText(e,group,why)
    if e.lib then row.hit.tip=e.name.."\n"..reason end
    if r.used[e.id] then
        local uses={}
        for _,parent in ipairs(r.used[e.id]) do uses[#uses+1]=parent.title end
        row.hit.tip=e.name..(r.live and T("\n引用方：","\nUsed by    ") or T("\n保留给：","\nKept for    "))..table.concat(uses,T("、",", "))
    end
    if original and not U.review then
        local saved=A.db.original.states[e.id]
        row.hit.tip=row.hit.tip..T("\n备份开关    ","\nBackup    ")..(saved==nil and T("未记录","Not saved") or saved and T("开","On") or T("关","Off"))
    end
    row.info.tip=row.hit.tip.."\n"..(U.expanded[e.id] and T("点击收起详情","Click to hide details") or T("点击查看说明和依赖","Click to see details and dependencies"))
    if not e.lib then
        local text,source=A.describe(e)
        if source~="none" then
            row.info.tip=(source=="author" and T("作者原文    ","Author’s notes    ") or "")..text.."\n\n"..row.info.tip
        end
    end
    if edit then row.hit.tip=rec and T("勾选要关闭的插件","Select to turn off") or (offer and on and T("撤销这条开启建议","Undo this suggestion")) or (on and (r.used[e.id] and T("查看影响并取消勾选","Review affected add-ons before disabling") or T("取消勾选","Uncheck")) or T("勾选启用及必需依赖","Enable with required dependencies")) end
    if edit then row.hit.tip=row.hit.tip..T("\n按住 Shift 点击另一项，中间各项跟随起点。","\nShift-click another box to match the first one across the range.") end
    row.check:SetHidden(not edit)
    row.mark:SetHidden(not (edit and checked))
    local tint=rec and C.danger or C.teal
    paint(row.check,checked and (rec and "542D32" or "13514E") or C.dark,checked and tint or C.dim)
    row.mark:SetColor(1,1,1,1)
    write(row.index,not edit and (e.lib and not r.live and T("库","Lib") or (on and T("开","On") or T("关","Off"))) or "",shade)
    local broken=false
    if on then
        for _,dep in ipairs(e.req) do
            if dep.missing or dep.min>dep.version or not r.want[dep.id] then broken=true break end
        end
    end
    if broken then shade=C.danger state=T("依赖异常","Blocked") end
    row.titleTint=broken and C.danger or ((on or offer) and C.text or C.dim)
    write(row.title,e.title,row.titleTint)
    row.info:fit()
    write(row.author,e.author~="" and e.author or "—",on and C.muted or C.dim)
    write(row.old,e.old and T("过时","Old") or "",C.gold)
    write(row.why,reason,C.muted)
    row.tag:SetHidden(not canTag)
    row.pin:SetHidden(not canPin)
    write(row.static,canTag and "" or (e.lib and T("依赖库","Library") or A.groups[group]),e.lib and C.muted or C[group])
    if canTag then paintCategory(row.tag,e,group) end
    write(row.state,state,shade)
    style(row.pin,pinned and T("常开","Unpin") or T("保护","Pin"),pinned and C.dark or C.muted,pinned and C.teal or bg,pinned and C.teal or bg)
    row.pin.tip=(A.isShared() and T("账号共享  ·  ","Shared profiles  ·  ") or T("当前角色  ·  ","Personal profiles  ·  "))
        ..(pinned and T("取消常开保护","Remove pin") or T("设为常开","Pin add-on"))
end

local function details(e)
    local group,why=A.classify(e)
    local deps,used={},{}
    for _,d in ipairs(e.req) do
        local state=d.missing and T("（缺失）"," (missing)") or d.version<d.min and T("（版本低）"," (outdated)") or not U.plan.want[d.id] and T("（关闭）"," (off)") or ""
        deps[#deps+1]=d.name..state
    end
    for _,p in ipairs(U.plan.used[e.id] or {}) do used[#used+1]=p.title end
    local lines={e.name.."   ·   "..(e.lib and T("依赖库","Library") or why).."   ·   "..(e.author~="" and e.author or T("作者未填写","No author listed"))}
    if e.description~="" then lines[#lines+1]=e.description end
    lines[#lines+1]=T("必需依赖    ","Requires    ")..(#deps==0 and T("无","None") or table.concat(deps,T("、",", ")))
    if #used>0 then lines[#lines+1]=(U.plan.live and T("引用方    ","Used by    ") or T("保留给    ","Kept for    "))..table.concat(used,T("、",", ")) end
    return lines
end
local function flatten()
    U.flat={}
    for _,e in ipairs(U.list) do
        U.flat[#U.flat+1]=e
        if U.expanded[e.id] then
            for _,s in ipairs(details(e)) do U.flat[#U.flat+1]={detail=s} end
        end
    end
    local overflow=math.max(0,#U.flat-U.visible)
    U.offset=math.min(overflow,U.offset)
    U.scrolling=true
    U.slider:SetMinMax(0,math.max(1,overflow))
    U.slider:SetValue(U.offset)
    U.slider:SetHidden(overflow==0)
    local tex="/esoui/art/miscellaneous/scrollbox_elevator.dds"
    local h=math.min(135,math.max(38,math.floor(30*U.visible*U.visible/math.max(1,#U.flat))))
    U.slider:SetThumbTexture(tex,tex,tex,10,h)
    U.scrolling=false
end
render=function()
    clearTip()
    local total=#U.list
    write(U.counter,T("共 ","Total  ")..total..T(" 项",""),C.muted)
    U.empty:SetHidden(total>0)
    local s=T("没有符合搜索条件的项目","No matching add-ons.")
    if U.query=="" then
        if U.review then s=#U.plan.issues>0 and T("请先处理上方提示","Resolve the warning above first.") or T("当前开关与配置一致，无需重载","Already up to date. No reload needed.")
        elseif U.tab==1 then s=T("没有需要关闭的建议。可在“全部插件”中手动调整。","Nothing to disable. Use All Add-ons to adjust the list.")
        elseif U.tab==5 then s=T("当前玩法没有待开启的插件。可在“全部插件”中手动调整。","No more add-ons to enable for this activity.")
        elseif U.tab==3 then s=T("目前没有未分类的插件","All add-ons have a category.")
        else s=T("没有可显示的项目","Nothing to show.") end
    end
    write(U.empty,s,C.muted)
    for i,row in ipairs(U.rows) do
        local e=U.flat[U.offset+i]
        row.wrap:SetHidden(not e)
        row.item=nil
        if e then
            row.normal:SetHidden(e.detail~=nil)
            row.detail:SetHidden(e.detail==nil)
            if e.detail then
                write(row.detailLabel,e.detail,C.muted)
                row.detail.tip=e.detail
            else rowInfo(row,e) end
        end
    end
    if U.hover then
        if not U.hover.item or (MouseIsOver and not MouseIsOver(U.hover.info)) then hoverName(nil)
        else hoverName(U.hover) end
    end
end

local function keyHelp()
    return T("在「控制 › 按键绑定 › 插件分类」设置对应按键。","Bind the slot under Controls > Keybindings > Addon Profiles.")
end
local function scopeText(shared)
    return shared and T("账号共享","Shared") or T("当前角色","Personal")
end
local function scopeStyle(b,shared)
    local chosen=A.isShared()==shared
    style(b,scopeText(shared),chosen and C.teal or C.muted,chosen and C.active or C.row,chosen and C.teal or C.line)
end
local function filterLabels()
    if U.tab==4 and not U.review then
        return {{"all",T("全部依赖库","All libraries")},{"used",T("被引用","In use")},{"unused",T("无引用","No references")},
            {"on",T("已勾选","On")},{"off",T("未勾选","Off")}}
    end
    local function g(key) return {key,A.groups[key]} end
    local items={{"all",U.review and T("全部变更","All changes") or T("全部插件","All add-ons")},
        g("pve"),g("pvp"),g("life"),g("common"),g("unknown")}
    if U.review then items[7]={"lib",T("依赖库","Libraries")} end
    return items
end
local function updateGuide(counts)
    local items=filterLabels()
    if U.filterCount~=#items then
        U.filterCount=#items
        U.infoCard:ClearAnchors()
        U.infoCard:SetAnchor(TOPLEFT,U.guide,TOPLEFT,12,infoTop(#items))
    end
    write(U.filterTitle,U.tab==4 and not U.review and T("按状态筛选","Filter by status") or T("按用途筛选","Filter by category"))
    for i,b in ipairs(U.byGroup) do
        local item=items[i]
        b:SetHidden(not item)
        if item then
            local key=item[1]
            b.key=key
            local selected=key==U.category
            local tint=C[key] or (key=="off" and C.danger or key=="all" and C.gold or C.teal)
            style(b,item[2].."   "..(counts[key] or 0),tint,selected and C.active or C.row,selected and tint or C.line)
        end
    end
end
refresh=function()
    local count=A.pendingNew and #A.pendingNew(A.g) or 0
    U.newButton:SetHidden(count==0 or U.review~=nil)
    U.title:SetWidth(count>0 and not U.review and 434 or 558)
    style(U.newButton,T("新插件  ","New  ")..count,C.gold,C.active,C.gold)
    local p=A.profile()
    local r=U.review or (p.original and currentDraft() or A.plan(A.g,p))
    U.plan=r
    local accent=C[p.scene]
    local rec,other,offers={},{},{}
    local picks,adds=0,0
    for _,e in ipairs(A.g.plugins) do
        if A.classify(e)=="unknown" then other[#other+1]=e end
        if A.isSuggestion(p,e,r) then
            rec[#rec+1]=e
            if p.picks[e.id] and not r.want[e.id] then picks=picks+1 end
        end
        if A.isEnableSuggestion(p,e,r) then
            offers[#offers+1]=e
            if p.enables and p.enables[e.id] then adds=adds+1 end
        end
    end
    local sets={rec,A.g.plugins,other,A.g.libs,offers}
    local source=U.review and r.changes or sets[U.tab]
    local list={}
    local counts={all=0}
    local function count(k) counts[k]=(counts[k] or 0)+1 end
    local q=A.clean(U.query):lower()
    U.allPicked=true
    for _,e in ipairs(source) do
        local group,reason=A.classify(e)
        local about,sourceType=A.describe(e)
        local haystack=(e.title.." "..e.author.." "..e.name.." "..A.groups[group].." "..reason.." "..(r.why[e.id] or "").." "..(sourceType=="catalog" and about or "")):lower()
        if q=="" or haystack:find(q,1,true) then
            count("all")
            local key,state=e.lib and "lib" or group,nil
            if U.tab==4 and not U.review then
                key=r.used[e.id] and "used" or "unused"
                state=r.want[e.id] and "on" or "off"
                count(state)
            end
            count(key)
            if U.category=="all" or U.category==key or U.category==state then
                list[#list+1]=e
                if not A.checked(p,e) then U.allPicked=false end
            end
        end
    end
    updateGuide(counts)
    U.list=list
    flatten()
    local original=p.original==true
    if U.originalLayout~=original then
        U.originalLayout=original
        for i,b in ipairs(U.tabs) do
            local w=original and 228 or 180
            local x=original and (i-1)*238 or (i==5 and 0 or i*190)
            b:ClearAnchors()
            place(b,U.main,x,127,w,36)
            b.back:SetDimensions(w,36)
            b.txt:SetDimensions(w-4,36)
        end
    end
    for i,b in ipairs(U.tabs) do
        local chosen=i==U.tab
        local color=i==5 and C.teal or i==1 and C.danger or accent
        style(b,names[i].."  "..#sets[i],(chosen or i==5 or i==1) and color or C.muted,chosen and C.active or C.row,chosen and color or C.line)
        b:SetHidden(U.review~=nil or (original and (i==1 or i==5)))
    end
    for i,b in ipairs(U.modes) do
        local chosen=p.scene==b.scene
        style(b,(b.scene=="life" and T("制造采集","Crafting") or A.groups[b.scene])..T("推荐"," Suggestions"),chosen and C[b.scene] or C.muted,chosen and C.active or C.row,chosen and C[b.scene] or C.line)
        b:SetHidden(U.review~=nil or p.original==true)
    end
    U.saveBase:SetHidden(U.review~=nil or not p.original)
    for _,b in ipairs(U.shortcuts) do
        b:SetHidden(U.review~=nil or not p.original)
        b.target=nil
        for n,profile in ipairs(A.db.profiles) do
            if profile.scene==b.scene then b.target=n break end
        end
        b.tip=b.target and (T("打开「","Open “")..A.profileName(A.db.profiles[b.target])..T("」查看开启和关闭建议。","” to review suggestions."))
            or T("为此玩法新建一套配置。创建前可修改名称或取消。","Create a profile for this activity. You can rename it first.")
    end
    U.rename:SetHidden(p.original==true)
    U.editHelp:SetHidden(not p.original)
    local suggestions=U.tab==1 or U.tab==5
    local hidden=U.review~=nil or #list==0
    local tip=T("仅限当前列表的 "..#list.." 项，包含屏幕外的搜索结果。保留常开和仍被引用的项目。",
        "All "..#list.." matches in this list, including offscreen results. Keeps pinned and needed items.")
    U.bulk=U.allPicked and U.clearAll or U.selectAll
    for _,button in ipairs({U.selectAll,U.clearAll,U.invert}) do
        button:SetHidden(hidden)
        button.tip=tip
    end
    style(U.selectAll,T("全选","Select all"),U.tab==1 and C.danger or C.teal,C.row,C.line)
    style(U.clearAll,suggestions and T("清空勾选","Clear all") or T("全关","All off"),suggestions and C.muted or C.danger,C.row,C.line)
    U.undoBatch:SetHidden(U.review~=nil or not U.batchUndo or U.batchUndo.p~=p)
    U.healthButton:SetHidden(U.review~=nil)
    U.historyButton:SetHidden(U.review~=nil)
    U.restoreBase:SetHidden(U.review~=nil or not p.original)
    U.discard:SetHidden(U.review~=nil or not p.original or not next(U.pending))
    U.back:SetHidden(not U.review)
    U.reviewTitle:SetHidden(not U.review)
    local title=U.review and (r.original and T("恢复原始备份","Restore backup") or r.restore and T("还原上次切换","Undo last switch") or r.current and T("确认开关变更","Review changes") or T("确认切换","Switch profile")) or scenes[p.scene]
    write(U.title,title,U.review and C.gold or accent)
    write(U.sub,U.review and (r.restore and T("还原之前的开关，不更改你的配置","Restore previous choices and keep your saved profiles.") or A.profileName(p).."   /   "..scenes[p.scene])
        or (p.original and T("当前角色   /   直接勾选插件，预览并确认后生效","Current character   /   Select add-ons, then preview changes.") or A.profileName(p)..T("   ·   编辑自动保存，预览后才生效","   ·   Edits saved. Preview to apply.")),C.muted)
    local advice=({
        T("勾选表示关闭  ·  已选 ","Check to disable  ·  Selected  ")..picks,
        T("勾选启用  ·  点击分类修改用途","Check to enable  ·  Click a category to edit"),
        T("点击“未分类”指定用途","Click Untagged to set a category"),
        T("批量关闭会保留仍在使用的库","Bulk edits keep libraries in use"),
        T("勾选表示开启  ·  已选 ","Check to enable  ·  Selected  ")..adds
    })[U.tab]
    if U.review then
        advice=T("仅列出实际变更。确认后立即重载界面，请在安全时操作。","Only changes are shown. Confirming will reload the UI.")
        write(U.reviewTitle,T("变更清单    ·    ","Changes    ·    ")..#r.changes..T(" 项",""),C.text)
        if #list~=#r.changes then
            advice=T("正在筛选变更，请先查看全部变更再确认。","Review the complete list before applying changes.")
        end
    end
    U.hint:SetWidth(U.review and 931 or 451)
    if not U.review then
        if q~="" then advice=(suggestions and (U.tab==1 and T("勾选关闭","Check to disable") or T("勾选开启","Check to enable")) or T("仅当前结果","Filtered list")).."  ·  "..#list..T(" 项"," matches") end
        advice=advice..T("   /   Shift 连选","   /   Shift-click")
    end
    write(U.hint,advice,C.text)
    write(U.categoryHeading,(U.review or U.tab==4) and T("分类","Category") or T("分类 · 点选","Category"),C.muted)
    write(U.col,U.review and T("目标   名称","Set   Name") or (U.tab==1 and T("关闭   名称","Off    Name") or U.tab==4 and T("启用   依赖库","On    Library") or T("启用   名称","On    Name")),C.muted)
    write(U.reasonHeading,(U.review or U.tab==4) and T("原因 / 使用方","Reason / Used by") or T("用途","Purpose"),C.muted)
    if r.live then
        write(U.stats,T("已勾选插件 ","Add-ons on  ")..r.pluginsOn.." / "..#A.g.plugins..T("    依赖库 ","    Libraries  ")..r.libsOn.." / "..#A.g.libs..T("    |    与备份不同 ","    |    Backup differences  ")..r.different..T(" 项",""),C.text)
    else
        write(U.stats,T("开启 ","Enable  ")..r.up..T("    关闭 ","    Disable  ")..r.down..T("    |    其中关闭库 ","    |    Libraries off  ")..r.libsOff..T("    保留相关库 ","    Kept  ")..r.kept,C.text)
    end
    local status=U.review and T("切换前会记录当前开关，之后可用“还原”撤回。","Use Undo last switch to restore these choices later.") or T("只改当前角色，其他角色不受影响。","Only affects the current character.")
    if not U.review then
        status=A.isShared() and T("同服角色共享配置。备份和还原记录仅限当前角色。","Shared on this server. Backups and undo stay personal.")
            or T("配置自动保存。预览后确认切换，或使用已绑定的快捷键。","Profiles save automatically. Preview changes or use a bound shortcut.")
    end
    if r.stale and (r.held or 0)>0 and not r.restore then status=T("部分可选依赖无法核实，已保留可能共用的库。","Some optional dependencies are unknown. Related libraries were kept.") end
    if r.live then status=T("开关跟随游戏自动刷新。保存备份后可随时恢复。","Synced with the game. Save a backup to restore later.") end
    if r.current and not r.stale then status=U.review and T("确认后更改游戏开关，保留现有备份和自定义配置。","Apply changes without replacing your backup or other profiles.") or T("勾选尚未应用。切换列表会保留修改，重载前请确认。","Changes pending. Apply or discard them before reloading.") end
    if r.restore then status=r.original and T("确认后将按已保存的备份恢复开关，并重载界面。","Confirm to restore the backup and reload the UI.") or T("按上次切换前的原始勾选恢复。","Restore the choices from before your last switch.") end
    if #r.issues>0 then status=r.issues[1] end
    write(U.status,status,(#r.issues>0 and C.danger) or (r.stale and C.gold) or C.muted)
    U.statusTip.tip=#r.issues>0 and table.concat(r.issues,"\n") or (r.stale and (T("可选依赖未核实：","Unverified optional dependencies for ")..r.stale)) or nil
    style(U.apply,U.review and (#r.changes==0 and T("无需更改","No changes") or T("确认并重载","Apply & Reload")) or T("预览变更","Preview changes"),C.dark,U.review and C.gold or C.teal)
    if U.review and #list~=#r.changes then style(U.apply,T("查看全部变更","See all changes"),C.dark,C.gold) end
    style(U.remind,A.db.remind==false and T("场景提醒  ·  关","Zone alerts · Off") or T("场景提醒  ·  开","Zone alerts · On"),C.muted,C.side,C.line)
    scopeStyle(U.personal,false)
    scopeStyle(U.shared,true)
    for i,b in ipairs(U.cards) do
        local n=i==1 and 0 or U.start+i-2
        local profile=n==0 and A.db.original or A.db.profiles[n]
        b:SetHidden(not profile)
        if profile then
            b.index=n
            local chosen=n==A.db.selected
            local tint=C[profile.scene]
            style(b,"",C.text,chosen and C.active or C.row,chosen and tint or C.line)
            b.symbol:SetTexture("/esoui/art/"..icons[profile.scene])
            b.symbol:SetColor(rgb(tint))
            local slot=not profile.original and A.getSlot(profile)
            local logout=not profile.original and A.isLogout(profile)
            local last=profile.uid and profile.uid==A.db.applied
            b.name:SetDimensions(slot and 97 or 131,28)
            write(b.name,A.profileName(profile),chosen and C.text or C.muted)
            b.keyBox:SetHidden(not slot)
            b.key:SetHidden(not slot)
            write(b.key,slot and ("#"..slot) or "",C.teal)
            local suffix=logout and T(" · 登出"," · Logout") or last and T(" · 上次"," · Last") or ""
            write(b.mode,profile.original and next(U.pending) and T("有待应用的修改","Edits pending") or A.groups[profile.scene]..suffix,tint)
            b.tip=profile.original and T("原始备份始终仅限当前角色。","Your original backup stays with this character.") or
                (A.profileName(profile).."  ·  "..scopeText(A.isShared())..
                (slot and ("\n"..T("快捷切换 ","Quick switch ")..slot.."   "..keyHelp()) or "")..
                (logout and T("\n当前角色登出时自动加载。","\nLoads when this character logs out.") or "")..
                (last and T("\n上次切换的配置","\nLast applied profile") or ""))
            paint(b.bar,chosen and tint or C.line)
        end
    end
    write(U.range,U.start.."–"..math.min(U.start+2,#A.db.profiles).." / "..#A.db.profiles,C.muted)
    render()
end


choose=function(n)
    U.batchUndo,U.batch=nil,nil
    A.g=A.read()
    A.db.selected=n
    U.start=1+math.floor(math.max(0,n-1)/3)*3
    U.review=nil
    U.tab=n==0 and 2 or 1
    clearQuery()
    body("main")
    refresh()
end
local function subview(which,visible,message)
    body(visible and which or "main")
    if not visible then
        A.g=A.read()
        refresh()
    end
    if message then notice(message) end
end
function A.newView(visible,message) subview("discovery",visible,message) end
function A.healthView(visible,message) subview("health",visible,message) end
local function chooseMode(scene)
    if A.profile().original or U.review then return end
    A.profile().scene=scene
    U.tab=1
    clearQuery()
    refresh()
end
local function showTab(n)
    if U.review or (A.profile().original and (n==1 or n==5)) then return end
    U.tab=n
    clearQuery()
    refresh()
end
local function cancel()
    local keepSearch=U.action=="form" and (U.formMode=="library" or U.formMode=="linked" or U.formMode=="batch")
    U.batch=nil
    if A.profile().original then A.g=A.read() end
    U.review=nil
    body("main")
    if not keepSearch then clearQuery() end
    refresh()
end
review=function(previous,backup)
    if not previous and not backup and U.review then
        if #U.list~=#U.plan.changes then
            clearQuery()
            U.reviewAt=GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or 0
            refresh()
            return
        end
        if #U.plan.issues>0 then notice(U.plan.issues[1]) return end
        if #U.plan.changes==0 then cancel() return end
        if GetFrameTimeMilliseconds and GetFrameTimeMilliseconds()-U.reviewAt<450 then return end
        local ok,err=A.commit(U.review)
        if ok then U.pending={}
        else
            A.g=A.read()
            cancel()
            notice(err)
        end
        return
    end
    if previous and not A.db.previous then notice(T("首次切换后就可以还原。","Undo is available after your first switch.")) return end
    A.g=A.read()
    local p=previous and A.db.previous or A.profile()
    if p.original and not backup and not previous then
        local plan=currentDraft()
        if plan.live then
            refresh()
            notice(T("尚无变更，请先勾选或取消勾选插件。","Select or clear a checkbox to preview changes."))
            return
        end
        U.review=plan
    else
        U.review=A.plan(A.g,p,previous)
    end
    U.reviewAt=GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or 0
    body("main")
    clearQuery()
    refresh()
end
A.previewSelected=function() review(false) end

local function dialogText()
return {
    batch={T("批量关闭依赖库？","Disable these libraries?"),T("可选依赖目录不完整。已保留已知引用，以下库可能仍提供可选功能。","Some optional dependencies are unknown. These libraries may still provide extra features."),T("确认批量修改","Confirm edits")},
    library={T("关闭依赖库？","Disable this library?"),T("确认后会一起取消必需引用者的勾选。","Required users will be unchecked as well."),T("一起取消勾选","Disable together")},
    linked={T("同时关闭关联插件？","Disable related add-ons?"),T("这些插件需要它才能运行。确认后将一起取消勾选，预览后才会生效。","These add-ons depend on it. Uncheck them together, then preview your changes."),T("一起取消勾选","Disable together")},
    new={T("新建配置","New profile"),T("以游戏当前开关为起点。新建后可任选三种玩法推荐。","Start with the current add-ons, then choose an activity."),T("创建配置","Create profile")},
    edit={T("编辑配置","Edit profile"),T("可修改名称、绑定快捷键或指定登出后加载的配置。","Rename the profile, choose a shortcut or set it to load on logout."),T("保存配置","Save profile")},
    save={T("更新原始备份","Replace backup?"),T("将游戏当前开关保存为新备份，原备份会被覆盖。自定义配置保持不变。","Replace the backup with your current choices. Custom profiles stay intact."),T("确认保存","Save backup")},
    reset={T("重新读取当前开关","Use current add-ons?"),T("将覆盖这套配置中的勾选和已选建议，游戏开关保持不变。","Replace profile choices and picks. Your game settings will stay the same."),T("确认读取","Use current list")},
    delete={T("删除这套配置","Delete profile?"),T("只删除下面这套配置。不会卸载插件或更改当前游戏开关。","Only this profile will be deleted. Your add-ons and settings will stay intact."),T("确认删除","Delete profile")}
}
end
-- Keep assignments local to this form until the profile has passed validation.
local function renderAssignments()
    local p=U.formMode=="edit" and A.profile() or nil
    local conflict
    for slot=0,5 do
        local b=U.slotButtons[slot]
        local owner=slot>0 and A.slotProfile(slot)
        local active=slot==U.formSlot
        if active and owner and owner~=p then conflict=owner end
        local fg=active and C.teal or owner and C.gold or C.muted
        style(b,slot==0 and T("无","None") or tostring(slot),fg,active and C.active or C.row,active and C.teal or C.line)
        b.tip=slot==0 and T("不分配快捷键","Leave unassigned") or
            ((owner and A.profileName(owner) or T("未分配","Available")).."\n"..keyHelp())
    end
    write(U.slotHint,conflict and T("保存时将改用本配置，替换原绑定的「"..A.profileName(conflict).."」。",
        "Saving replaces the shortcut for “"..A.profileName(conflict).."”.")
        or T("快捷键直接应用配置，有改动时会重载界面。","A bound key applies the profile immediately and reloads the UI if needed."),conflict and C.gold or C.muted)
    local on=U.formLogout
    style(U.logoutButton,on and T("开","On") or T("关","Off"),on and C.teal or C.muted,on and C.active or C.row,on and C.teal or C.line)
    local target,shared=A.logoutInfo()
    local other=target and (target~=p or shared~=A.isShared())
    local status=other and ((on and T("将替换  ·  ","Replaces  ·  ") or T("当前  ·  ","Current  ·  "))..
        scopeText(shared).." / "..A.profileName(target)) or ""
    write(U.logoutTarget,status,on and C.gold or C.muted)
    U.logoutButton.tip=T("每个角色只能指定一套登出配置。","Each character can have one logout profile.")
end
local function saveAssignments(p)
    A.assignSlot(p,U.formSlot)
    A.assignLogout(p,U.formLogout)
end
local function renderImpact(delta)
    if not U.impact or U.action~="form" then return end
    local last=math.max(0,#U.impact-#U.linkedNames)
    U.impactStart=math.max(0,math.min(last,(U.impactStart or 0)-(delta or 0)*2))
    for i,line in ipairs(U.linkedNames) do
        local info=U.impact[U.impactStart+i]
        line:SetHidden(not info)
        if info then write(line,info.text,info.color) end
    end
    if last>0 then
        write(U.impactHint,T("滚轮查看    ","Scroll    ")..(U.impactStart+1).."–"..(U.impactStart+#U.linkedNames).." / "..#U.impact,C.muted)
    else write(U.impactHint,"",C.muted) end
end
showForm=function(mode,scene)
    U.review=nil
    body("form")
    U.formMode=mode
    U.newScene=scene or "pve"
    local p=A.profile()
    local meta=dialogText()[mode]
    write(U.formTitle,meta[1],C.gold)
    write(U.formHint,meta[2],C.muted)
    if mode=="new" and scene then
        write(U.formHint,T("从游戏当前开关开始，创建后会打开","Start with the current add-ons, then review ")..A.groups[scene]..T("推荐。"," suggestions."),C.muted)
    end
    if mode=="save" and next(U.pending) then
        write(U.formHint,T("用当前勾选覆盖原始备份，包含待应用的修改。游戏开关暂时保持不变。","Save the pending choices as your backup. Game settings will stay the same."),C.muted)
    end
    local editable=mode=="new" or mode=="edit"
    U.editArea:SetHidden(not editable)
    U.assignments:SetHidden(not editable)
    U.confirm:ClearAnchors()
    U.cancelForm:ClearAnchors()
    place(U.confirm,U.form,34,editable and 441 or 271,201,42)
    place(U.cancelForm,U.form,251,editable and 441 or 271,148,42)
    if editable then
        write(U.formTitle,meta[1].."   ·   "..scopeText(A.isShared()),C.gold)
        U.formSlot=mode=="edit" and A.getSlot(p) or 0
        U.formLogout=mode=="edit" and A.isLogout(p) or false
        renderAssignments()
    elseif mode=="delete" and A.isShared() then
        write(U.formHint,T("同服角色都将失去这套共享配置。私人配置保持不变。","Delete this profile for this server. Personal profiles stay intact."),C.danger)
    end
    U.edit:SetText(mode=="new" and A.defaultName(A.db.serial+1) or A.profileName(p))
    write(U.formName,editable and "" or A.profileName(p),C.text)
    U.impact,U.impactStart={},0
    local linked=mode=="linked" or mode=="library"
    local button=meta[3]
    if mode=="batch" then
        write(U.formName,A.profileName(p)..T("    ·    关闭依赖库 ","    ·    Libraries to disable  ")..#U.batch.closing,C.text)
        for _,e in ipairs(U.batch.closing) do U.impact[#U.impact+1]={text=e.title,color=C.danger} end
    elseif linked then
        local root=U.linked[1]
        local count=#U.linked-1
        write(U.formName,root.title..T("    ·    必需引用 ","    ·    Required by  ")..count..T(" 项    ·    可选引用 ","    ·    Optional for  ")..#U.optional..T(" 项",""),C.text)
        if count>0 then
            write(U.formHint,T("确认后一起取消以下必需引用项。只影响当前配置，预览并重载后生效。","Uncheck the required items below in this profile. Preview before applying."),C.muted)
        else
            button=T("确认取消勾选","Uncheck")
            write(U.formHint,#U.optional>0 and T("以下项目只使用可选功能，仍会保持勾选。关联功能可能不可用。","Optional users stay enabled. Some features may be unavailable.")
                or (A.pinned(p,root.id) and T("仅在这套配置中取消常开，其他配置不受影响。","Unpin only in this profile. Other profiles will keep their pins.") or T("当前索引可能不完整，请在预览时核对变更。","The catalog may be incomplete. Review the changes before applying.")),C.muted)
        end
        for i=2,#U.linked do
            local e=U.linked[i]
            U.impact[#U.impact+1]={text=T("一起关闭    ","Disable    ")..e.title..(A.pinned(p,e.id) and T("  ·  本配置取消常开","  ·  Unpin here") or ""),color=C.danger}
        end
        for _,e in ipairs(U.optional) do
            U.impact[#U.impact+1]={text=T("可选保留    ","Keep    ")..e.title,color=C.teal}
        end
    end
    renderImpact()
    U.delete:SetHidden(mode~="edit" or #A.db.profiles<=1)
    U.reset:SetHidden(mode~="edit")
    style(U.confirm,button,C.dark,(mode=="delete" or linked) and C.danger or C.teal)
end
local function saveForm()
    local mode,p=U.formMode,A.profile()
    local name=A.clean(U.edit:GetText())
    if mode=="new" or mode=="edit" then
        if name=="" or name=="原始配置" or name:lower()=="original" then write(U.formHint,T("请填入有效的配置名称","Enter a valid profile name."),C.danger) return end
        for _,other in ipairs(A.db.profiles) do
            if (mode=="new" or p~=other) and (name:lower()==other.name:lower() or name:lower()==A.profileName(other):lower()) then
                write(U.formHint,T("已经有同名配置，请换一个名称。","That name is already in use. Try another one."),C.danger) return
            end
        end
    end
    if mode=="batch" then
        local batch=U.batch
        U.batch=nil
        if not batch or p~=batch.profile or A.switchesChanged(A.g) then
            A.g=A.read()
            cancel()
            notice(T("插件状态已变化，请重新选择。","Add-ons changed. Make your selection again."))
            return
        end
        body("main")
        finishBatch(batch)
    elseif mode=="linked" or mode=="library" then
        if p~=U.sourceProfile or A.switchesChanged(A.g) then
            A.g=A.read()
            cancel()
            notice(T("插件状态已变化，请重新选择。","Add-ons changed. Make your selection again."))
            return
        end
        for _,linked in ipairs(U.linked) do
            changeSwitch(p,linked,false,U.tab==1 and linked==U.linked[1],true)
        end
        U.anchor={id=U.linked[1].id,checked=U.tab==1}
        body("main")
        refresh()
    elseif mode=="new" then
        A.g=A.read()
        local created=A.newProfile(A.g,U.newScene,name)
        saveAssignments(created)
        choose(#A.db.profiles)
    elseif mode=="save" then
        A.g=A.read()
        if not A.g.enabled or A.g.error then write(U.formHint,T("请先检查游戏插件管理器及总开关","Check your add-on manager and the global add-on setting."),C.danger) return end
        local plan=currentDraft()
        if #plan.issues>0 then write(U.formHint,plan.issues[1],C.danger) return end
        A.saveOriginal(A.g,plan.want)
        choose(0)
        notice(T("已保存当前勾选为原始备份。游戏开关未改变。","Backup saved. Your game settings are unchanged."))
    elseif not p.original then
        if mode=="edit" then
            if name~=A.profileName(p) then p.name=name p.defaultName=false end
            saveAssignments(p)
        elseif mode=="reset" then
            A.g=A.read()
            p.states=A.snapshot(A.g)
            p.picks={}
            p.libEdits,p.pinExceptions,p.enables=nil,nil,nil
        elseif mode=="delete" and #A.db.profiles>1 then
            A.forgetProfile(p)
            table.remove(A.db.profiles,A.db.selected)
            choose(math.min(A.db.selected,#A.db.profiles))
            return
        end
        choose(A.db.selected)
    end
end

local menuW,menuH=328,310
showTag=function(e,center,top,height,changed)
    if not e or e.lib or U.review or (U.action~="main" and U.action~="discovery") then return end
    releaseFocus()
    U.tagReturn,U.tagItem,U.onTag=U.action,e,changed
    U.action="tag"
    local width=U.win:GetWidth()
    U.tag:SetDimensions(width,H)
    U.tagOutside:SetDimensions(width,H)
    local y=top+height+3
    if y+menuH>H-5 then y=top-menuH-3 end
    U.tagCard:ClearAnchors()
    place(U.tagCard,U.tag,math.floor(center-menuW/2),y,menuW,menuH)
    local manual=A.db.tags[e.id]
    local auto=A.autoCategory(e)
    local current=manual or auto
    write(U.tagName,e.title,C.gold)
    write(U.tagDetail,scopeText(A.isShared()).."  ·  "..(manual and T("手动","Manual") or T("自动","Auto")).."  ·  "..A.groups[current],C.muted)
    for _,b in ipairs(U.choices) do
        local key=b.group
        local selected=manual==key
        local text=key=="life" and T("采集制造","Crafting & Gathering") or A.groups[key]
        style(b,text,C[key],selected and C.active or C.row,selected and C[key] or C.line)
        b.tick:SetHidden(not selected)
    end
    style(U.autoTag,T("恢复自动分类","Use auto category").."  ·  "..A.groups[auto],C.teal,manual and C.dark or C.active,manual and C.line or C.teal)
    U.autoTag.tick:SetHidden(manual~=nil)
    U.tag:SetHidden(false)
end
local function changeTag(group)
    if U.action~="tag" then return end
    local e,callback=U.tagItem,U.onTag
    local changed=A.resetTag(e,group)
    dismissTag()
    local msg=(group and T("已手动分类","Category saved") or T("已恢复自动分类","Auto category restored"))
        .."  ·  "..A.groups[A.classify(e)]..T("  ·  开关不变","  ·  Switches unchanged")
    if changed then U.anchor,U.batchUndo=nil,nil end
    if callback then callback(e,changed,msg) return end
    refresh()
    if #U.plan.issues==0 then notice(msg) end
end

-- Keep the list, search, draft, and window size intact. The click catcher
-- consumes outside clicks so dismissing the menu never toggles a row.
local function buildTagMenu(win)
    local function overlay(c,level)
        c:SetDrawLayer(DL_OVERLAY)
        c:SetDrawLevel(level)
        return c
    end
    local t=node(win,0,0,W,H)
    U.tag=t
    t:SetHidden(true)
    U.tagOutside=overlay(node(t,0,0,W,H,CT_BUTTON),20)
    U.tagOutside:SetMouseEnabled(true)
    U.tagOutside:SetHandler("OnClicked",dismissTag)
    U.tagOutside:SetHandler("OnMouseWheel",dismissTag)
    local card=overlay(node(t,0,0,menuW,menuH),21)
    U.tagCard=card
    card:SetMouseEnabled(true)
    overlay(box(card,-3,-3,menuW+6,menuH+6,"020A0E"),22):SetAlpha(0.62)
    overlay(box(card,0,0,menuW,menuH,C.side,C.teal),23)
    U.tagName=overlay(label(card,14,6,264,28,"",C.gold,"ZoFontGameBold"),24)
    U.tagDetail=overlay(label(card,14,33,299,24,"",C.muted),24)
    local function menuButton(x,y,w,h,s,fn)
        local b=overlay(btn(card,x,y,w,h,s,fn),25)
        overlay(b.back,26)
        overlay(b.txt,27)
        return b
    end
    U.cancelTag=menuButton(menuW-40,10,30,30,"X",dismissTag)
    U.cancelTag.tip=T("取消修改","Cancel")
    local function option(y,key)
        local b=menuButton(10,y,menuW-20,35,"",function(self) changeTag(self.group) end)
        b.group=key
        b.tick=overlay(icon(b,"check",8,7,21),28)
        b.tick:SetColor(rgb(C.teal))
        return b
    end
    U.choices={}
    for i,key in ipairs({"pve","pvp","life","common","unknown"}) do
        U.choices[i]=option(62+(i-1)*40,key)
    end
    U.autoTag=option(265)
end
local function makeRow(p,i)
    local row={base=i%2==1 and "12242E" or "0C1A24"}
    local wrap=node(p,0,226+(i-1)*30,927,30)
    row.wrap=wrap
    local w=node(wrap,0,0,927,30)
    row.normal=w
    row.endShade=box(w,631,0,296,30,row.base)
    local function toggleDetails()
        if not row.item then return end
        local id=row.item.id
        U.expanded[id]=not U.expanded[id] or nil
        flatten()
        if U.expanded[id] and i>U.visible-4 and #U.flat>U.visible then
            U.slider:SetValue(math.min(#U.flat-U.visible,U.offset+4))
        end
        render()
    end
    row.arrow=btn(w,41,0,590,30,"",toggleDetails)
    row.hit=btn(w,0,0,41,30,"",function() clickRow(row) end)
    row.check=box(row.hit,10,5,20,20,C.dark,C.muted,7)
    row.mark=icon(row.hit,"check",7,2,26)
    row.mark:SetDrawLayer(DL_OVERLAY)
    row.mark:SetDrawLevel(10)
    row.index=label(row.hit,0,0,41,30,"",C.muted,"ZoFontGameBold",TEXT_ALIGN_CENTER)
    row.title=label(row.arrow,6,0,254,30,"",C.text,"ZoFontGameBold")
    row.info=nameTarget(row.arrow,row.title,6,0,254,30,toggleDetails)
    row.info:SetHandler("OnMouseEnter",function() hoverName(row) end)
    row.info:SetHandler("OnMouseExit",function() if U.hover==row then hoverName(nil) end end)
    row.author=label(row.arrow,271,0,134,30,"",C.muted)
    row.why=label(row.arrow,416,0,170,30,"",C.muted)
    row.tag=categoryButton(w,637,2,102,26,246+guideWidth+637,228+(i-1)*30)
    row.static=label(w,637,0,102,30,"",C.muted,nil,TEXT_ALIGN_CENTER)
    row.old=label(w,742,0,42,30,"",C.gold,nil,TEXT_ALIGN_CENTER)
    row.state=label(w,786,0,85,30,"",C.text,nil,TEXT_ALIGN_CENTER)
    row.pin=btn(w,874,2,52,26,"",function() pinRow(row) end)
    row.detail=btn(wrap,0,0,926,30,"",function() end)
    style(row.detail,"",C.text,C.dark,C.dark)
    row.detailLabel=label(row.detail,60,0,854,30,"",C.muted)
    for _,c in ipairs({wrap,row.hit,row.tag,row.pin,row.arrow,row.info,row.detail}) do
        c:SetMouseEnabled(true)
        c:SetHandler("OnMouseWheel",wheel)
    end
    U.rows[i]=row
end

local function selectLanguage(code)
    if code==A.lang or U.switchingLanguage then return end
    if IsUnitInCombat("player") then
        local message=T("战斗中无法更换语言，请脱战后再试。","Change language after combat ends.")
        notice(message)
        if U.action~="main" then d(message) end
        return
    end
    U.switchingLanguage=true
    local pending={}
    for id,value in pairs(U.pending) do pending[id]=value end
    A.db.languageResume={pending=pending,tab=U.tab,query=U.query,offset=U.offset}
    A.settings.language=code
    ReloadUI("ingame")
end

function A.resumeAfterLanguage()
    local resume=A.db and A.db.languageResume
    if not resume then return end
    A.db.languageResume=nil
    U.pending=resume.pending or {}
    zo_callLater(function()
        A.open()
        if resume.tab and U.tabs[resume.tab] then showTab(resume.tab) end
        if resume.query and resume.query~="" then U.search:SetText(resume.query) end
        if resume.offset and resume.offset>0 then U.slider:SetValue(resume.offset) end
    end,180)
end

local function buildSidebar(win)
    local side=node(win,0,0,225,H)
    box(side,1,3,223,H-4,C.side):SetAlpha(0.43)
    box(side,224,1,1,H-2,C.line)
    icon(side,"shield",17,17,43):SetColor(rgb(C.gold))
    label(side,65,11,155,38,T("插件分类","Addon Profiles"),C.text,T("ZoFontWinH2","ZoFontWinH4"))
    label(side,67,46,146,23,"Toffee    /    1.4.3",C.gold)
    side=node(side,0,0,225,H)
    U.sideContent=side
    local function scope(shared)
        if A.isShared()==shared then return end
        A.setShared(shared)
        choose(A.db.selected)
        notice(shared and T("配置已在同服角色间共享，原始备份仍独立。","Shared on this server. Original backups stay separate.")
            or T("已切回当前角色的私人配置。共享配置已保留。","Personal profiles restored. Your shared profiles are still available."))
    end
    U.personal=btn(side,16,74,93,30,"",function() scope(false) end)
    U.shared=btn(side,115,74,93,30,"",function() scope(true) end)
    U.personal.tip=T("使用当前角色的私人配置、分类、常开设置和快捷键槽。","Use this character's personal profiles, categories, pins and shortcut slots.")
    U.shared.tip=T("首次启用时复制当前角色的配置。之后各角色共用这套配置、分类、常开设置和快捷键槽。原始备份和还原记录仍按角色保存。",
        "First use copies this character's profiles. Characters share these profiles, categories, pins and shortcut slots. Backups and undo stay personal.")
    U.slots=3
    local function shift(_,delta)
        local last=math.floor((#A.db.profiles-1)/3)*3+1
        U.start=math.max(1,math.min(last,U.start+(delta>0 and -3 or 3)))
        refresh()
    end
    side:SetMouseEnabled(true)
    side:SetHandler("OnMouseWheel",shift)
    for i=1,U.slots+1 do
        local b=btn(side,16,111+(i-1)*69,192,62,"",function(self) choose(self.index) end)
        b.bar=box(b,1,1,3,60,C.line,nil,7)
        b.symbol=icon(b,"shield",10,10,40)
        b.name=label(b,55,3,131,28,"",C.text,"ZoFontGameBold")
        b.mode=label(b,55,30,133,25,"",C.muted)
        b.keyBox=box(b,156,6,29,22,C.dark,C.line,7)
        b.key=label(b,156,6,29,22,"",C.teal,"ZoFontGameSmall",TEXT_ALIGN_CENTER)
        b:SetHandler("OnMouseWheel",shift)
        U.cards[i]=b
    end
    U.left=btn(side,17,392,42,30,"‹",function() shift(nil,1) end)
    U.range=label(side,60,392,103,30,"",C.muted,nil,TEXT_ALIGN_CENTER)
    U.right=btn(side,165,392,42,30,"›",function() shift(nil,-1) end)
    U.left.tip=T("上一组配置","Previous profiles")
    U.right.tip=T("下一组配置","Next profiles")
    U.add=btn(side,17,435,113,37,"",function() showForm("new") end)
    style(U.add,T("+  新建配置","New profile"),C.teal,C.active,C.line)
    U.share=btn(side,137,435,70,37,T("分享","Share"),function() A.openSharing() end)
    U.share.tip=T("导入或导出自定义配置。","Import or export a custom profile.")
    U.rename=btn(side,17,479,190,36,T("编辑配置与快捷键","Edit profile & keys"),function() showForm("edit") end)
    U.rename.tip=keyHelp().."\n"..T("也可设置当前角色登出时加载的配置。","You can also choose this character's logout profile.")
    U.editHelp=label(side,14,479,197,36,T("点击勾选框编辑开关","Check items to edit"),C.muted,nil,TEXT_ALIGN_CENTER)
    box(side,17,534,190,1,C.line)
    U.undo=btn(side,17,553,190,35,T("还原上次切换","Undo last switch"),function() review(true) end)
    U.remind=btn(side,17,597,190,34,"",function()
        A.db.remind=A.db.remind==false
        refresh()
    end)
    U.remind.tip=T("进入副本、试炼或 PVP 区域时提示一次，10 秒自动消失。战斗中跳过，脱战后不补发。","Show a 10-second alert once on entry to a dungeon, trial or PvP area. Combat skips the alert entirely.")
    local langY=math.max(640,H-116)
    box(side,17,langY-7,190,1,C.line)
    label(side,17,langY,190,25,T("界面语言","Language"),C.muted,"ZoFontGameBold")
    U.chinese=btn(side,17,langY+28,91,35,"",function() selectLanguage("zh") end)
    U.english=btn(side,116,langY+28,91,35,"",function() selectLanguage("en") end)
    local function languageButton(b,caption,code)
        local chosen=A.lang==code
        style(b,caption,chosen and C.teal or C.text,chosen and C.active or C.row,chosen and C.teal or C.line)
        b.tip=chosen and T("当前语言","Current language") or T("切换语言并重载界面。","Switch language and reload the UI.")
    end
    languageButton(U.chinese,T("中文","Chinese"),"zh")
    languageButton(U.english,"English","en")
    label(side,12,H-37,200,32,T("/cjfl    ·    Esc 关闭","/cjfl    ·    Esc to close"),C.dim,nil,TEXT_ALIGN_CENTER)
end

local function buildGuide(win)
    local side=node(win,225,0,guideWidth,H)
    U.guide=side
    box(side,0,3,224,H-4,"0A1B24"):SetAlpha(0.26)
    box(side,224,3,1,H-4,C.line)
    U.filterTitle=label(side,16,15,198,34,"",C.gold,"ZoFontGameBold")
    U.byGroup={}
    for i=1,7 do
        U.byGroup[i]=btn(side,16,filterTop(i),192,37,"",function(b)
            hoverName(nil)
            U.category=U.category==b.key and "all" or b.key
            U.anchor,U.offset,U.expanded=nil,0,{}
            refresh()
        end)
    end
    U.infoCard=makeInfoCard(side,H,infoTop(#U.byGroup))
    label(side,10,H-41,205,28,T("悬停插件名查看用途","Hover a name for details"),C.muted,"ZoFontGameSmall",TEXT_ALIGN_CENTER)
end
local function buildMain(win)
    local p=node(win,246+guideWidth,0,944,H)
    U.main=p
    box(p,-21,3,986,223,C.bg):SetAlpha(0.45)
    box(p,-21,H-94,986,93,C.bg):SetAlpha(0.53)
    U.title=label(p,0,10,558,38,"",C.text,"ZoFontWinH2")
    U.sub=label(p,1,47,600,27,"",C.muted)
    U.newButton=btn(p,444,14,128,33,"",function() A.openNew() end)
    U.newButton.tip=T("查看新安装的插件，分配到当前列表的配置。","Review new add-ons and assign them to the current profile list.")
    icon(p,"search",578,22,28)
    U.search=input(p,610,20,198,48,T("插件名、作者或用途","Name, author or use"),function(s)
        if not U.quiet and U.main and U.plan then
            A.hideHistory()
            U.query,U.offset,U.anchor,U.searchDirty=s,0,nil,true
            U.expanded={}
            refresh()
        end
    end)
    U.filters=node(p,0,0,944,199)
    p=U.filters
    A.buildHistory()
    U.modes={}
    for i,scene in ipairs({"pvp","pve","life"}) do
        local b=btn(p,(i-1)*317,80,308,38,"",function(self) chooseMode(self.scene) end)
        b.scene=scene
        b.tip=T("只切换建议列表，保留这套配置中已经做过的勾选。","Switch suggestions without changing your selection.")
        U.modes[i]=b
    end
    U.saveBase=btn(p,0,80,226,38,"",function() showForm("save") end)
    style(U.saveBase,T("保存为原始备份","Save backup"),C.gold,C.row,C.gold)
    U.shortcuts={}
    for i,mode in ipairs(U.modes) do
        local b=btn(p,i*238,80,228,38,"",function(self)
            if U.review or not A.profile().original then return end
            if self.target then choose(self.target) else showForm("new",self.scene) end
        end)
        b.scene=mode.scene
        local title=b.scene=="life" and T("制造采集","Crafting") or A.groups[b.scene]
        style(b,title..T("推荐  ›"," Suggestions"),C[b.scene],C.row,C[b.scene])
        U.shortcuts[i]=b
    end
    U.restoreBase=btn(p,0,127,226,36,"",function() review(false,true) end)
    style(U.restoreBase,T("预览恢复备份","Preview restore"),C.gold,C.row,C.line)
    for i=1,5 do
        local b=btn(p,(i-1)*238,127,228,36,"",function(self) showTab(self.tab) end)
        b.tab=i
        U.tabs[i]=b
    end
    U.back=btn(p,0,80,180,38,T("‹   返回编辑","‹   Back to edit"),cancel)
    U.reviewTitle=label(p,200,80,580,38,"",C.text,"ZoFontWinH4")
    U.hint=label(p,1,168,451,30,"",C.text)
    U.discard=btn(p,811,167,130,31,T("撤销修改","Discard"),discard)
    U.selectAll=btn(p,464,167,108,31,"",function() bulk("all") end)
    U.clearAll=btn(p,580,167,107,31,"",function() bulk("none") end)
    U.invert=btn(p,695,167,108,31,T("反选","Invert"),function() bulk("invert") end)
    U.undoBatch=btn(p,811,167,130,31,T("撤销批量","Undo batch"),function()
        U.anchor=nil
        A.undoBatch()
        refresh()
    end)
    p=U.main
    U.col=label(p,4,199,296,24,"",C.muted)
    label(p,312,199,124,24,T("作者","Author"),C.muted)
    U.reasonHeading=label(p,457,199,174,24,"",C.muted)
    U.categoryHeading=label(p,637,199,102,24,"",C.muted,nil,TEXT_ALIGN_CENTER)
    label(p,783,199,90,24,T("状态","Status"),C.muted,nil,TEXT_ALIGN_CENTER)
    U.empty=label(p,0,300,926,60,"",C.muted,"ZoFontWinH4",TEXT_ALIGN_CENTER)
    for i=1,U.visible do makeRow(p,i) end
    box(p,935,226,3,U.visible*30,C.line)
    U.slider=node(p,929,226,15,U.visible*30,CT_SLIDER)
    U.slider:SetMouseEnabled(true)
    U.slider:SetOrientation(ORIENTATION_VERTICAL)
    U.slider:SetValueStep(1)
    U.slider:SetHandler("OnMouseWheel",wheel)
    U.slider:SetHandler("OnValueChanged",function(_,value)
        if not U.scrolling and U.flat then
            U.offset=math.max(0,math.min(#U.flat-U.visible,math.floor(value+0.5)))
            render()
        end
    end)
    U.counter=label(p,0,H-93,112,24,"",C.muted)
    local date=A.onlineDate and A.onlineDate~="" and A.onlineDate or T("内置","Built-in")
    label(p,116,H-93,432,24,T("点击名称查看依赖    ·    目录  ","Click name for details    ·    Catalog  ")..date,C.dim)
    U.healthButton=btn(p,770,H-93,171,26,"",function() A.openHealth() end)
    style(U.healthButton,T("插件异常检查","Health check"),C.gold,C.row,C.line)
    U.healthButton.tip=T("检查游戏当前开关、依赖和版本，不改动配置。","Inspect current add-ons, dependencies and versions without making changes.")
    box(p,0,H-65,943,1,C.line)
    U.stats=label(p,0,H-61,705,28,"",C.text,"ZoFontGameBold")
    U.status=label(p,0,H-34,706,28,"",C.muted)
    U.statusTip=node(p,0,H-34,706,28)
    U.statusTip:SetMouseEnabled(true)
    U.statusTip:SetHandler("OnMouseEnter",function(self) showTip(self,self.tip) end)
    U.statusTip:SetHandler("OnMouseExit",clearTip)
    U.apply=btn(p,720,H-56,221,45,"",function() review(false) end)
end

local function buildEditors(win)
    local f=node(win,247,70,782,550)
    U.form=f
    U.formTitle=label(f,34,48,710,51,"",C.text,"ZoFontWinH2")
    U.formHint=label(f,34,112,710,36,"",C.muted)
    U.formName=label(f,34,186,710,44,"",C.text,"ZoFontWinH3")
    U.impactHint=label(f,34,322,712,26,"",C.muted)
    f:SetMouseEnabled(true)
    f:SetHandler("OnMouseWheel",function(_,delta) renderImpact(delta) end)
    U.linkedNames={}
    for i=1,6 do U.linkedNames[i]=label(f,34,325+i*29,714,29,"",C.muted) end
    U.editArea=node(f,34,165,560,45)
    U.edit=input(U.editArea,0,0,460,14,T("填写配置名称","Enter a profile name"))
    local options=node(f,34,224,714,191)
    U.assignments=options
    box(options,0,0,712,1,C.line)
    label(options,0,15,164,34,T("快捷切换","Quick switch"),C.text,"ZoFontGameBold")
    U.slotButtons={}
    for slot=0,5 do
        local b=btn(options,176+slot*90,15,84,34,"",function(self)
            U.formSlot=self.slot
            renderAssignments()
        end)
        b.slot=slot
        U.slotButtons[slot]=b
    end
    label(options,0,56,712,25,keyHelp(),C.muted)
    U.slotHint=label(options,0,81,712,25,"",C.muted)
    label(options,0,119,166,34,T("登出时加载","Load on logout"),C.text,"ZoFontGameBold")
    U.logoutButton=btn(options,176,119,84,34,"",function()
        U.formLogout=not U.formLogout
        renderAssignments()
    end)
    U.logoutTarget=label(options,274,119,438,34,"",C.muted)
    label(options,0,160,712,25,T("仅在此角色登出时自动加载这套配置，每个角色可单独设置。","Load this profile when this character logs out. Set it separately for each character."),C.muted)
    box(options,0,198,712,1,C.line)
    U.confirm=btn(f,34,271,201,42,"",saveForm)
    U.cancelForm=btn(f,251,271,148,42,T("取消","Cancel"),cancel)
    U.reset=btn(f,426,441,182,42,T("从当前开关重新读取","Use current add-ons"),function() showForm("reset") end)
    U.delete=btn(f,620,441,126,42,"",function() showForm("delete") end)
    style(U.delete,T("删除配置","Delete profile"),C.danger,C.row,C.line)
    buildTagMenu(win)
end

local function build()
    initStrings()
    U.visible=math.max(14,math.min(31,math.floor((GuiRoot:GetHeight()-358)/30)))
    H=320+30*U.visible
    local win=WM:CreateTopLevelWindow("AddonProfilesCNWindow")
    U.win=win
    win:SetHidden(true)
    win:SetDimensions(W,H)
    win:SetAnchor(CENTER,GuiRoot,CENTER,0,0)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_HIGH)
    local bg=box(win,0,0,W,H,C.bg,C.line,0)
    U.bg=bg
    bg:SetCenterColor(rgb(C.bg,0.98))
    U.mural=reaper(win,1,3,W-2,H-4,0.34)
    box(win,0,0,225,3,C.gold,nil,3)
    U.topRule=box(win,225,0,W-225,3,C.teal,nil,3)
    buildSidebar(win)
    buildGuide(win)
    buildMain(win)
    buildEditors(win)
    win:SetHandler("OnEffectivelyHidden",function() dismissTag() releaseFocus() end)
    local nextCheck=0
    win:SetHandler("OnUpdate",function(self)
        if U.action~="main" or U.review or A.db.selected~=0 or self:IsControlHidden() then return end
        local now=GetFrameTimeMilliseconds()
        if now<nextCheck then return end
        nextCheck=now+1000
        if A.switchesChanged(A.g) then
            U.anchor=nil
            A.g=A.read()
            refresh()
        end
    end)
    local x=btn(win,W-48,19,35,35,"X",close)
    U.x=x
    x.txt:SetFont("ZoFontWinH3")
    x.txt:SetDrawLayer(DL_OVERLAY)
    x.txt:SetDrawLevel(10)
    x.tip=T("关闭窗口","Close window")
    SCENE_MANAGER:RegisterTopLevel(win,false)
end
function A.open(index)
    if not A.db then return end
    if not U.win then build() end
    A.db.opened=true
    local n=index or A.db.selected
    if not A.db.profiles[n] then n=0 end
    choose(n)
    SCENE_MANAGER:ShowTopLevel(U.win)
end
function A.toggle()
    if A.sharingOpen and A.sharingOpen() then A.closeSharing() return end
    if U.win and not U.win:IsControlHidden() then close() else A.open() end
end
