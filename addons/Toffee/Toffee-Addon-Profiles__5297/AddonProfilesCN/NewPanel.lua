-- One draft for the active profile list. Scrolling or filtering never changes
-- a cell, and the live game switches are only touched by the normal Apply flow.
local A=AddonProfilesCN
local U,W,T=A.panel,A.widgets,A.T
local C=W.C
local N={filters={},headers={},rows={}}
local columns,step,rowHeight=3,152,42
local groups={"all","pve","pvp","life","common","unknown"}
local render,filter

local function paintChoice(b,value)
    local fg,bg,edge,name=C.muted,C.dark,C.line,T("不变","Keep")
    if value==true then
        fg,bg,edge,name=C.teal,C.active,C.teal,T("开启","On")
    elseif value==false then
        fg,bg,edge,name=C.danger,"261F27","634047",T("关闭","Off")
    end
    W.style(b,value==true and ("     "..name) or name,fg,bg,edge)
    b.tick:SetHidden(value~=true)
end

local function stats()
    local edits,skip=0,0
    for _,e in ipairs(N.entries) do
        if N.ignored[e.id] then skip=skip+1
        elseif next(N.choices[e.id]) then edits=edits+1 end
    end
    W.write(N.summary,T("所有分类合计    分配 "..edits.."    忽略 "..skip.."    待处理 "..(#N.entries-edits-skip),
        "All categories    Assign "..edits.."    Ignore "..skip.."    Pending "..(#N.entries-edits-skip)),C.text)
    W.write(N.note,T("只保存到当前配置列表，不立即切换或重载。","Saves to this list only. Your current game stays unchanged."),C.muted)
    local enabled=edits+skip>0
    W.style(N.save,T("确认分配","Save assignments"),enabled and C.dark or C.dim,enabled and C.teal or C.row,C.line)
    N.save:SetEnabled(enabled)
end
local function wheel(_,delta)
    N.scroll:SetValue(math.max(0,math.min(#N.list-N.visible,N.offset-delta*2)))
end

local function rotate(b)
    local row=b.row
    if not row.entry or not b.uid or N.ignored[row.entry.id] then return end
    local choices=N.choices[row.entry.id]
    if choices[b.uid]==true then choices[b.uid]=false
    elseif choices[b.uid]==false then choices[b.uid]=nil
    else choices[b.uid]=true end
    local id=row.entry.id
    N.edited[id]=N.edited[id] or {}
    N.edited[id][b.uid]=true
    paintChoice(b,choices[b.uid])
    stats()
end

-- Share the existing help area below the filters. Nothing is drawn above
-- the add-on list, even when a different row scrolls under the pointer.
local function showInfo(row)
    local c=N.infoCard
    if not c then return end
    if N.hover and N.hover~=row and N.hover.entry then
        N.hover.title:SetColor(W.rgb(N.ignored[N.hover.entry.id] and C.dim or C.text))
    end
    local e=row and row.entry
    N.hover=e and row or nil
    N.help:SetHidden(e~=nil)
    if not e then c:SetHidden(true) return end
    row.title:SetColor(W.rgb(C.teal))
    W.showInfoCard(c,e)
end

local function categoryChanged(e,changed,message)
    -- Recompute only untouched suggestions. A player can explicitly select
    -- Keep (nil) or clear the entire row, so raw values alone are insufficient.
    local edited=N.edited[e.id] or {}
    if changed and not edited.all then
        local defaults=A.newChoices(N.graph,{e})[e.id]
        for _,p in ipairs(A.db.profiles) do
            if not edited[p.uid] then N.choices[e.id][p.uid]=defaults[p.uid] end
        end
    end
    filter(N.category,N.offset)
    stats()
    W.write(N.note,message,C.gold)
end
local function makeRow(parent,i)
    local holder=W.node(parent,0,192+(i-1)*rowHeight,925,rowHeight)
    local row={holder=holder,cells={}}
    local bg=i%2==1 and C.row or C.alt
    W.box(holder,0,0,925,rowHeight-1,bg):SetAlpha(0.68)
    row.title=W.label(holder,11,1,230,39,"",C.text,"ZoFontGameBold")
    row.group=W.categoryButton(holder,244,4,116,33,246+244,196+(i-1)*rowHeight,categoryChanged)
    local tip=W.nameTarget(holder,row.title,11,1,230,39)
    row.info=tip
    tip:SetHandler("OnMouseEnter",function()
        W.clearTip()
        showInfo(row)
    end)
    tip:SetHandler("OnMouseExit",function()
        if N.hover==row then showInfo(nil) end
    end)
    for col=1,columns do
        local cell=W.btn(holder,370+(col-1)*step,4,step-10,33,"",rotate)
        cell.row=row
        cell.tick=W.icon(cell,"check",34,6,20)
        cell.tick:SetColor(W.rgb(C.teal))
        cell:SetHandler("OnMouseWheel",wheel)
        row.cells[col]=cell
    end
    row.skip=W.btn(holder,834,4,83,33,"",function()
        local id=row.entry.id
        N.ignored[id]=not N.ignored[id] or nil
        render()
        stats()
    end)
    row.skip.tip=T("确认后从本账号待处理列表移除，不改任何配置。","On save, dismiss this item for the account without changing any profile.")
    for _,c in ipairs({holder,tip,row.skip,row.group}) do
        c:SetMouseEnabled(true)
        c:SetHandler("OnMouseWheel",wheel)
    end
    N.rows[i]=row
end

render=function()
    local profiles=A.db.profiles
    local last=math.min(#profiles,N.left+columns)
    W.write(N.range,T("配置 ","Profiles ")..(N.left+1).." – "..last.."  /  "..#profiles,C.muted)
    N.prev:SetHidden(N.left==0)
    N.next:SetHidden(last>=#profiles)
    for col,b in ipairs(N.headers) do
        local p=profiles[N.left+col]
        b:SetHidden(not p)
        if p then
            W.write(b.name,A.profileName(p),C.text)
            W.write(b.mode,A.groups[p.scene],C[p.scene])
            b.tip=A.profileName(p).."  ·  "..A.groups[p.scene]
        end
    end
    N.empty:SetHidden(#N.list>0)
    for i,row in ipairs(N.rows) do
        local e=N.list[N.offset+i]
        row.entry=e
        row.holder:SetHidden(not e)
        if e then
            local group=A.classify(e)
            local skip=N.ignored[e.id]
            W.write(row.title,e.title,skip and C.dim or C.text)
            row.info:fit()
            W.paintCategory(row.group,e,group)
            W.style(row.skip,skip and T("撤销","Undo") or T("忽略","Ignore"),skip and C.gold or C.muted,C.dark,skip and C.gold or C.line)
            for col,b in ipairs(row.cells) do
                local p=profiles[N.left+col]
                b.uid=p and p.uid
                b:SetHidden(not p or skip==true)
                if p and not skip then
                    paintChoice(b,N.choices[e.id][p.uid])
                    b.tip=A.profileName(p).."  ·  "..e.title.."\n"..T("点击切换   开启 / 关闭 / 不变","Click to cycle through On, Off and Keep.")
                end
            end
        end
    end
    if N.hover then
        if MouseIsOver and not MouseIsOver(N.hover.info) then showInfo(nil)
        else showInfo(N.hover) end
    end
end

filter=function(key,offset)
    showInfo(nil)
    N.category=key
    local totals={all=#N.entries}
    N.list={}
    for _,e in ipairs(N.entries) do
        local group=A.classify(e)
        totals[group]=(totals[group] or 0)+1
        if key=="all" or key==group then N.list[#N.list+1]=e end
    end
    for _,k in ipairs(groups) do
        local name=k=="all" and T("全部新插件","All new add-ons") or A.groups[k]
        local fg=C[k] or C.gold
        W.style(N.filters[k],name.."   "..(totals[k] or 0),fg,k==key and C.active or C.row,k==key and fg or C.line)
    end
    local limit=math.max(0,#N.list-N.visible)
    local target=math.min(limit,offset or 0)
    N.offset=target
    N.scroll:SetMinMax(0,math.max(1,limit))
    N.scroll:SetValue(target)
    N.scroll:SetHidden(limit==0)
    local tex="/esoui/art/miscellaneous/scrollbox_elevator.dds"
    local thumb=math.max(25,math.floor(N.visible*N.visible*rowHeight/math.max(1,#N.list,N.visible)))
    N.scroll:SetThumbTexture(tex,tex,tex,10,thumb)
    render()
end

local function later()
    A.newView(false)
end

local function confirm()
    local suspended={}
    for id in pairs(N.ignored) do
        suspended[id]=N.choices[id]
        N.choices[id]={}
    end
    local ok,count,kept=A.saveNewChoices(N.graph,N.choices)
    if not ok then
        for id,t in pairs(suspended) do N.choices[id]=t end
        W.write(N.note,count,C.danger)
        return
    end
    local skip=0
    for id in pairs(suspended) do if A.dismissNewItem(id) then skip=skip+1 end end
    local message=T("已分配 "..count.." 项，忽略 "..skip.." 项。游戏开关未改变。",
        "Assigned "..count..", ignored "..skip..". Your current game is unchanged.")
    if kept>0 then
        message=T("已分配 "..count.." 项，保留 "..kept.." 个常开或必需项。未切换。",
            "Assigned "..count..". Kept "..kept.." pinned or required choices on. No switch.")
    end
    A.newView(false,message)
end

local function reset(useSuggestions)
    local defaults=useSuggestions and A.newChoices(N.graph,N.list) or {}
    for _,e in ipairs(N.list) do
        N.choices[e.id]=defaults[e.id] or {}
        N.edited[e.id]=nil
        if not useSuggestions then N.edited[e.id]={all=true} end
        N.ignored[e.id]=nil
    end
    render()
    stats()
end

local function build()
    local h=U.win:GetHeight()
    N.root=W.node(U.win,0,0,1212,h)
    N.root:SetHidden(true)
    N.root:SetHandler("OnEffectivelyHidden",function() showInfo(nil) end)
    U.newPanel=N
    local side=W.node(N.root,0,0,225,h)
    N.back=W.btn(side,16,86,192,36,T("‹  返回配置","‹  Back to profiles"),later)
    W.label(side,17,144,191,29,T("按用途筛选","Filter by category"),C.muted,"ZoFontGameBold")
    for i,k in ipairs(groups) do
        local button=W.btn(side,16,182+(i-1)*48,192,40,"",function(b) filter(b.category) end)
        button.category=k
        N.filters[k]=button
    end
    -- Hide the decoration along with the instructions whenever a name is hovered.
    N.help=W.node(side,0,0,225,h)
    W.box(N.help,17,490,190,1,C.line)
    N.instructions=W.label(N.help,17,506,190,28,T("点击格子切换","Click a cell to cycle"),C.text,"ZoFontGameBold")
    W.label(N.help,17,543,190,27,T("开启  ·  补齐必需依赖","On  ·  Include required"),C.teal)
    W.label(N.help,17,575,190,27,T("关闭  ·  保留必需项","Off  ·  Protect required"),C.danger)
    N.legend=W.label(N.help,17,607,190,27,T("不变  ·  沿用原设置","Keep  ·  No change"),C.muted)
    N.command=W.label(side,16,h-51,192,29,"/apcn new",C.dim,nil,TEXT_ALIGN_CENTER)
    N.infoCard=W.makeInfoCard(side,h)

    local p=W.node(N.root,246,0,944,h)
    W.label(p,0,10,480,38,T("分配新插件","Assign new add-ons"),C.gold,"ZoFontWinH2")
    N.scope=W.label(p,0,48,913,27,"",C.muted)
    N.suggest=W.btn(p,0,85,170,37,"",function() reset(true) end)
    W.style(N.suggest,T("采用推荐","Use suggestions"),C.gold,C.row,C.gold)
    N.suggest.tip=T("重置当前筛选中的所有行，按玩法推荐。","Reset the filtered rows to suggested choices for all profiles.")
    N.clear=W.btn(p,182,85,175,37,T("所列全部不变","Keep listed as is"),function() reset(false) end)
    N.clear.tip=T("清除所列插件的分配，保留在待处理列表。","Leave every listed add-on pending with no changes.")
    N.range=W.label(p,445,86,296,35,"",C.muted,"ZoFontGame",TEXT_ALIGN_RIGHT)
    N.prev=W.btn(p,759,85,77,36,T("‹ 前列","‹ Prev"),function()
        N.left=math.max(0,N.left-1)
        render()
    end)
    N.next=W.btn(p,846,85,79,36,T("后列 ›","Next ›"),function()
        N.left=math.min(math.max(0,#A.db.profiles-columns),N.left+1)
        render()
    end)
    W.label(p,11,140,230,42,T("插件名称","Add-on"),C.muted)
    W.label(p,244,140,116,42,T("分类 · 点选","Category"),C.muted,nil,TEXT_ALIGN_CENTER)
    for col=1,columns do
        local b=W.node(p,370+(col-1)*step,134,step-10,53)
        b.name=W.label(b,0,0,step-10,26,"",C.text,"ZoFontGameBold",TEXT_ALIGN_CENTER)
        b.mode=W.label(b,0,25,step-10,23,"",C.muted,"ZoFontGameSmall",TEXT_ALIGN_CENTER)
        b:SetMouseEnabled(true)
        b:SetHandler("OnMouseEnter",function(self) W.showTip(self,self.tip) end)
        b:SetHandler("OnMouseExit",W.clearTip)
        N.headers[col]=b
    end
    W.box(p,0,187,925,1,C.line)
    N.visible=math.floor((h-300)/rowHeight)
    for i=1,N.visible do makeRow(p,i) end
    N.empty=W.label(p,0,240,920,45,T("这个分类没有新插件","No new add-ons in this category"),C.muted,"ZoFontWinH4",TEXT_ALIGN_CENTER)
    local len=N.visible*rowHeight
    W.box(p,935,192,3,len,C.line)
    N.scroll=W.node(p,929,192,15,len,CT_SLIDER)
    N.scroll:SetOrientation(ORIENTATION_VERTICAL)
    N.scroll:SetValueStep(1)
    N.scroll:SetMouseEnabled(true)
    N.scroll:SetHandler("OnMouseWheel",wheel)
    N.scroll:SetHandler("OnValueChanged",function(_,v)
        if N.list then N.offset=math.max(0,math.floor(v+0.5)) render() end
    end)
    W.box(p,0,h-102,941,1,C.line)
    N.summary=W.label(p,0,h-96,927,30,"",C.text,"ZoFontGameBold")
    N.note=W.label(p,0,h-60,540,46,"",C.muted)
    N.note:SetMouseEnabled(true)
    N.note:SetHandler("OnMouseEnter",function(self) W.showTip(self,self:GetText()) end)
    N.note:SetHandler("OnMouseExit",W.clearTip)
    N.later=W.btn(p,552,h-60,149,46,T("稍后处理","Later"),later)
    N.save=W.btn(p,715,h-60,222,46,"",confirm)
end

function A.openNew()
    if not A.db then return end
    if U.win and not U.win:IsControlHidden() and U.action=="discovery" then return end
    if A.sharingOpen() or (U.win and not U.win:IsControlHidden() and (U.action~="main" or U.review)) then
        A.message(T("请先完成当前编辑或退出预览。","Finish editing or exit the preview first."))
        return
    end
    A.dismissNewAlert()
    A.dismissZone()
    if not U.win or U.win:IsControlHidden() then A.open() end
    N.graph=A.read()
    N.entries=A.pendingNew(N.graph)
    if #N.entries==0 then
        A.newView(false,T("没有待分配的新插件。","No new add-ons to assign."))
        return
    end
    if not N.root then build() end
    N.choices=A.newChoices(N.graph,N.entries)
    N.left,N.ignored,N.edited=0,{},{}
    local scope=A.isShared() and T("账号共享","Shared") or T("当前角色","Personal")
    W.write(N.scope,scope..T("   /   已按玩法预选。通用和未分类默认不变，整行不变会留到下次处理。",
        "   /   Review suggestions. General and untagged start unchanged. Rows set entirely to Keep stay pending."))
    filter("all")
    stats()
    A.newView(true)
end
