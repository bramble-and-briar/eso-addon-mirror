-- Inspect the game's checked entries, never a draft profile. Group shared
-- failures at the dependency that needs attention, not once per consumer.
local A=AddonProfilesCN
local U,W,T=A.panel,A.widgets,A.T
local C=W.C
local groups={"all","missing","off","version","cycle","blocked","old"}
local labels,colors

function A.checkHealth(g)
    local r={items={},counts={},checked=0,issues=0}
    local causes,parents,explained={},{},{}
    local function add(kind,id,name,detail,e)
        local key=kind.."|"..id
        local item=causes[key]
        if not item then
            item={kind=kind,name=name,detail=detail,affected={},seen={}}
            -- Dependency failures point at the provider, not its first user.
            if kind=="old" then item.entry=e
            elseif kind~="missing" then item.entry=g.by[name:lower()] end
            causes[key]=item
            r.items[#r.items+1]=item
            r.counts[kind]=r.counts[kind]+1
            if kind~="old" then r.issues=r.issues+1 end
        end
        if e and not item.seen[e.id] then
            item.affected[#item.affected+1]=e
            item.seen[e.id]=true
        end
        return item
    end
    local order={}
    for i,k in ipairs(groups) do order[k],r.counts[k]=i,0 end
    local game=T("游戏设置","Game settings")
    if not g.enabled then
        add("blocked","*global",game,T("插件总开关已关闭。请先在游戏中启用插件。","Turn on add-ons in the game settings."))
    end
    if g.error then add("blocked","*scan",game,g.error) end
    local forced=T("游戏已禁用此项。请检查是否有兼容的更新。","Disabled by ESO. Check for a compatible update.")
    for _,e in ipairs(g.all) do
        if e.on and e.id~=A.key then
            r.checked=r.checked+1
            if e.old then
                add("old",e.id,e.title,T("API 标记过期，可能仍能使用。可检查更新。",
                    "Older API. Check for updates if needed."),e)
            end
            if g.forced[e.id] then add("blocked",e.id,e.name,forced,e) end
            for _,d in ipairs(e.req) do
                local dep=g.by[d.id]
                if g.forced[d.id] then
                    add("blocked",d.id,d.name,forced,e)
                elseif not dep or d.missing then
                    add("missing",d.id,d.name,T("安装此依赖，再重新启动游戏。","Install this dependency and restart ESO."),e)
                else
                    if not dep.on then
                        add("off",d.id,d.name,T("启用此依赖，或关闭需要它的插件。",
                            "Enable it or turn off its dependents."),e)
                    end
                    if d.min>d.version then
                        add("version",d.id.."|"..d.min,d.name,T("当前版本 "..d.version.."，请更新到 "..d.min.." 或以上。",
                            "Version "..d.version..". Update to "..d.min.." or later."),e)
                    end
                    if dep.on then
                        parents[d.id]=parents[d.id] or {}
                        table.insert(parents[d.id],e)
                    end
                end
            end
        end
    end

    -- Hard edges only. Record a concrete cycle path and finish dependencies
    -- before consumers so a generic ESO flag cannot hide a more useful cause.
    local stack,active,done,sorted={},{},{},{}
    local function visit(e)
        if not e or not e.on or e.id==A.key or done[e.id] then return end
        if active[e.id] then
            local path={}
            for i=active[e.id],#stack do path[#path+1]=stack[i].name end
            path[#path+1]=e.name
            add("cycle",e.id,e.name,table.concat(path," > "),e)
            return
        end
        stack[#stack+1]=e
        active[e.id]=#stack
        for _,d in ipairs(e.req) do
            if not d.missing and not g.forced[d.id] then visit(g.by[d.id]) end
        end
        stack[#stack],active[e.id],done[e.id]=nil,nil,true
        sorted[#sorted+1]=e
    end
    for _,e in ipairs(g.all) do visit(e) end
    local function trace(item)
        local i=1
        while i<=#item.affected do
            local id=item.affected[i].id
            explained[id]=true
            for _,p in ipairs(parents[id] or {}) do
                if not item.seen[p.id] then
                    item.affected[#item.affected+1]=p
                    item.seen[p.id]=true
                end
            end
            i=i+1
        end
    end
    for _,item in ipairs(r.items) do
        if item.kind~="old" then trace(item) end
    end
    if g.enabled and ADDON_STATE_DEPENDENCIES_DISABLED~=nil then
        for _,e in ipairs(sorted) do
            if not explained[e.id] and e.state==ADDON_STATE_DEPENDENCIES_DISABLED then
                trace(add("blocked",e.id,e.name,T("游戏报告依赖异常，请在插件列表检查。",
                    "ESO reports a dependency problem. Check the add-on list."),e))
            end
        end
    end
    for _,item in ipairs(r.items) do
        local names,full={},{}
        for i,e in ipairs(item.affected) do
            names[i]=e.title
            full[i]=e.title==e.name and e.name or e.title.."  /  "..e.name
        end
        if item.kind=="old" then
            item.caption=item.affected[1].name
        elseif #names>0 then
            item.caption=T("影响 "..#names.." 项","Affected  "..#names).."    ·    "..table.concat(names,", ")
        else
            item.caption=T("全局","Global")
        end
        local text=item.name.."\n"..item.detail
        if item.kind=="cycle" then
            item.advice=T("请更新循环中的插件或联系作者。","Update the listed add-ons or contact their authors.")
            text=text.."\n"..item.advice
        end
        if #full>0 then text=text.."\n"..table.concat(full,"\n") end
        item.query=text:lower()
    end
    r.counts.all=#r.items
    table.sort(r.items,function(a,b)
        if a.kind~=b.kind then return order[a.kind]<order[b.kind] end
        if a.name==b.name then return a.detail<b.detail end
        return a.name:lower()<b.name:lower()
    end)
    return r
end

local H={filters={},rows={}}
local height=56
local function showInfo(row)
    local item=row and row.item
    if H.hover and H.hover~=row then H.hover.name:SetColor(W.rgb(C.text)) end
    H.hover=item and row or nil
    H.help:SetHidden(item~=nil)
    if not item then H.infoCard:SetHidden(true) return end
    row.name:SetColor(W.rgb(C.teal))
    local e=item.entry
    if not e then
        e={name=item.name,title=item.name,id=item.name:lower(),author="",description=""}
        W.showInfoCard(H.infoCard,e,item.detail,labels[item.kind])
        if #item.affected==0 then W.write(H.infoCard.detail,item.caption) end
    else
        local _,source=A.describe(e)
        local explanation=source=="none" and (item.advice or item.detail) or nil
        W.showInfoCard(H.infoCard,e,explanation,e.lib and T("依赖库","Library") or nil)
    end
end
local function render()
    for i,row in ipairs(H.rows) do
        local item=H.flat[H.offset+i]
        row.holder:SetHidden(not item)
        row.item=item
        if item then
            W.write(row.kind,labels[item.kind],colors[item.kind])
            W.write(row.name,item.name)
            row.info:fit()
            W.write(row.detail,item.detail)
            W.write(row.caption,H.expanded[item] and T("收起受影响的插件","Hide affected add-ons") or item.caption)
        end
    end
    if H.hover then showInfo(H.hover) end
end
local function wheel(_,delta)
    W.clearTip()
    H.scroll:SetValue(math.max(0,math.min(#H.flat-H.visible,H.offset-delta*2)))
end
-- Inline rows keep the complete impact list readable even for a library with
-- more consumers than fit on the screen. Filtering still counts causes only.
local function layout()
    H.flat={}
    for _,item in ipairs(H.list) do
        H.flat[#H.flat+1]=item
        if H.expanded[item] then
            for _,e in ipairs(item.affected) do
                H.flat[#H.flat+1]={kind="affected",entry=e,name=e.title,parent=item,
                    detail=item.advice or item.detail,caption=T("文件夹  ","Folder  ")..e.name.."    ·    "..item.name}
            end
        end
    end
    local limit=math.max(0,#H.flat-H.visible)
    local offset=math.min(H.offset,limit)
    H.scroll:SetMinMax(0,math.max(1,limit))
    H.scroll:SetValue(offset)
    H.offset=offset
    H.scroll:SetHidden(limit==0)
    local tex="/esoui/art/miscellaneous/scrollbox_elevator.dds"
    local thumb=math.max(25,math.floor(H.visible*H.visible*height/math.max(#H.flat,H.visible)))
    H.scroll:SetThumbTexture(tex,tex,tex,10,thumb)
    render()
end
local function expand(row)
    local item=row.item
    if not item or item.parent or item.kind=="old" or #item.affected==0 then return end
    H.expanded[item]=not H.expanded[item] or nil
    layout()
end
local function filter(key)
    showInfo(nil)
    H.expanded={}
    H.key,H.list,H.offset=key,{},0
    local q=A.clean(H.search:GetText()):lower()
    local r=H.report
    for _,item in ipairs(r.items) do
        if (key=="all" or key==item.kind) and item.query:find(q,1,true) then
            H.list[#H.list+1]=item
        end
    end
    for _,k in ipairs(groups) do
        local fg=colors[k]
        W.style(H.filters[k],labels[k].."   "..r.counts[k],fg,k==key and C.active or C.row,k==key and fg or C.line)
    end
    W.write(H.total,T("已检查    ","Checked    ")..r.checked)
    W.write(H.errors,T("异常    ","Issues    ")..r.issues,r.issues==0 and C.ok or C.danger)
    W.write(H.warnings,T("API 提醒    ","API notices    ")..r.counts.old)
    W.write(H.results,T("当前 "..#H.list.." 条   ·   悬停名称看介绍，点击名称展开受影响的插件。",
        "Showing "..#H.list.."   ·   Hover over a name for details or click to see affected add-ons."))
    H.empty:SetHidden(#H.list~=0)
    W.write(H.empty,#r.items==0 and T("未发现必需依赖异常或 API 过期提示","No required dependency issues or API notices detected.")
        or T("没有符合条件的结果","No matching results."),#r.items==0 and C.ok or C.muted)
    layout()
end
local function scan()
    H.search:LoseFocus()
    H.report=A.checkHealth(A.read())
    filter(H.key or "all")
end
local function build()
    labels={all=T("全部结果","All results"),missing=T("缺少依赖","Missing"),off=T("依赖未开启","Disabled"),
        version=T("版本不足","Update needed"),cycle=T("循环依赖","Cycle"),blocked=T("游戏报告","ESO flags"),old=T("API 过期","Older API")}
    colors={all=C.teal,missing=C.danger,off=C.danger,version=C.danger,cycle=C.danger,blocked=C.danger,old=C.gold}
    labels.affected,colors.affected=T("受影响","Affected"),C.muted
    local h=U.win:GetHeight()
    H.root=W.node(U.win,0,0,1212,h)
    H.root:SetHidden(true)
    U.healthPanel=H
    local side=W.node(H.root,0,0,225,h)
    H.back=W.btn(side,16,86,192,36,T("‹  返回配置","‹  Back to profiles"),function() A.healthView(false) end)
    W.label(side,17,144,191,29,T("按问题筛选","Filter results"),C.muted,"ZoFontGameBold")
    for i,k in ipairs(groups) do
        local b=W.btn(side,16,182+(i-1)*48,192,40,"",function(self) filter(self.key) end)
        b.key=k
        H.filters[k]=b
    end
    H.help=W.node(side,0,0,225,h)
    W.box(H.help,17,544,190,1,C.line)
    W.label(H.help,17,560,191,27,T("只读检查","Read-only check"),C.teal,"ZoFontGameBold")
    W.label(H.help,17,594,191,27,T("忽略可选依赖","Optional links skipped"),C.muted)
    W.label(H.help,17,624,191,27,T("API 过期不代表失效","Older APIs may work"),C.gold)
    H.command=W.label(side,16,h-51,192,29,"/apcn health",C.dim,nil,TEXT_ALIGN_CENTER)
    H.infoCard=W.makeInfoCard(side,h,523)
    H.root:SetHandler("OnEffectivelyHidden",function() showInfo(nil) end)

    local p=W.node(H.root,246,0,944,h)
    W.label(p,0,10,460,38,T("插件异常检查","Add-on health check"),C.gold,"ZoFontWinH2")
    W.icon(p,"search",523,22,28)
    H.search=W.input(p,558,20,334,80,T("搜索插件、依赖或文件夹名","Search add-ons, libraries or folders"),function()
        if H.report then filter(H.key) end
    end)
    W.label(p,0,50,920,28,T("仅检查游戏中已勾选的插件与依赖库。未应用的修改不计入结果。",
        "Checks add-ons and libraries currently ticked in ESO. Pending edits are excluded."),C.muted)
    for i,k in ipairs({"total","errors","warnings"}) do
        local x=(i-1)*312
        W.box(p,x,90,301,40,C.row,C.line)
        H[k]=W.label(p,x,90,301,40,"",k=="warnings" and C.gold or C.teal,"ZoFontGameBold",TEXT_ALIGN_CENTER)
    end
    W.label(p,12,139,141,29,T("类别","Type"),C.muted)
    W.label(p,159,139,310,29,T("插件或依赖库","Add-on or library"),C.muted)
    W.label(p,479,139,436,29,T("详情与建议","Details and recommendations"),C.muted)
    H.visible=math.floor((h-257)/height)
    for i=1,H.visible do
        local holder=W.node(p,0,172+(i-1)*height,925,height)
        W.box(holder,0,0,925,height-1,i%2==1 and C.row or C.alt):SetAlpha(0.68)
        local row={holder=holder}
        H.rows[i]=row
        row.kind=W.label(holder,12,1,141,28,"",C.danger,"ZoFontGameBold")
        row.name=W.label(holder,159,1,310,28,"",C.text,"ZoFontGameBold")
        row.detail=W.label(holder,479,1,436,28,"",C.text)
        row.caption=W.label(holder,159,27,756,26,"",C.muted)
        row.info=W.nameTarget(holder,row.name,159,1,310,28,function() expand(row) end)
        row.info:SetHandler("OnMouseEnter",function() W.clearTip() showInfo(row) end)
        row.info:SetHandler("OnMouseExit",function() if H.hover==row then showInfo(nil) end end)
        row.info:SetHandler("OnMouseWheel",wheel)
        holder:SetMouseEnabled(true)
        holder:SetHandler("OnMouseWheel",wheel)
    end
    H.empty=W.label(p,0,231,925,43,"",C.ok,"ZoFontWinH4",TEXT_ALIGN_CENTER)
    local len=H.visible*height
    W.box(p,935,172,3,len,C.line)
    H.scroll=W.node(p,929,172,15,len,CT_SLIDER)
    H.scroll:SetOrientation(ORIENTATION_VERTICAL)
    H.scroll:SetValueStep(1)
    H.scroll:SetMouseEnabled(true)
    H.scroll:SetHandler("OnMouseWheel",wheel)
    H.scroll:SetHandler("OnValueChanged",function(_,v)
        if H.flat then H.offset=math.max(0,math.floor(v+0.5)) render() end
    end)
    W.box(p,0,h-74,941,1,C.line)
    H.results=W.label(p,0,h-59,704,41,"",C.muted)
    H.rescan=W.btn(p,722,h-61,215,46,"",scan)
    W.style(H.rescan,T("重新检查","Check again"),C.dark,C.teal,C.line)
end

function A.openHealth()
    if not A.db then return end
    if U.win and not U.win:IsControlHidden() and U.action=="health" then scan() return end
    if A.sharingOpen() or (U.win and not U.win:IsControlHidden() and (U.action~="main" or U.review)) then
        A.message(T("请先完成当前编辑或退出预览。","Finish editing or exit the preview first."))
        return
    end
    A.dismissNewAlert()
    A.dismissZone()
    if not U.win or U.win:IsControlHidden() then A.open() end
    if not H.root then build() end
    H.key="all"
    H.search:SetText("")
    scan()
    A.healthView(true)
end
