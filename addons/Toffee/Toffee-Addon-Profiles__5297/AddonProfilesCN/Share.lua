-- Text-only exchange. No character/account identifiers, bindings, backups,
-- or executable data. Unknown add-ons are listed but never created locally.
local A=AddonProfilesCN
local T=A.T
local W=A.widgets
local C=W.C
local S={offset=0,rows={}}
local width,height=985,506
A.sharePanel=S
local limit=30000
local function escape(value)
    return (value:gsub("[^a-zA-Z0-9_%.%-]",function(c) return string.format("%%%02X",c:byte()) end))
end
local function decode(value)
    local raw=value:gsub("%%(%x%x)",function(hex) return string.char(tonumber(hex,16)) end)
    if escape(raw)~=value or raw:find("[%c|]") then return end
    return raw
end
-- The editor accepts 14 characters. Reject partial UTF-8 and invalid input.
local function shorten(str,n)
    local i,upto,count=1,0,0
    while i<=#str do
        local a,b=str:byte(i,i+1)
        local size
        if a<128 then size=1
        elseif a>=194 and a<224 then size=2
        elseif a>=224 and a<240 then size=3
        elseif a>=240 and a<=244 then size=4
        else return end
        for j=1,size-1 do
            local v=str:byte(i+j)
            if not v or v<128 or v>191 then return end
        end
        if (a==224 and b<160) or (a==237 and b>159) or (a==240 and b<144) or (a==244 and b>143) then return end
        count=count+1
        i=i+size
        if count<=n then upto=i-1 end
    end
    return str:sub(1,upto)
end
local function unique(name)
    local names={original=true,["原始配置"]=true}
    for _,p in ipairs(A.db.profiles) do
        names[p.name:lower()]=true
        names[A.profileName(p):lower()]=true
    end
    local result,n=shorten(name,14),2
    while names[result:lower()] do
        local tail=" "..n
        result=shorten(name,14-#tail)..tail
        n=n+1
    end
    return result
end
-- Detect accidental copy/paste edits and incomplete messages.
local function check(text)
    local sum=0
    for i=1,#text do sum=(sum*31+text:byte(i))%1000000007 end
    return tostring(sum)
end
local function buildCode(g,p)
    local entries={}
    local plan=A.plan(g,p)
    for _,e in ipairs(g.all) do
        if e.id~=A.key then
            local key=e.id
            local enabled=plan.want[key]
            local mode
            if e.lib then
                local explicit=p.libEdits and p.libEdits[key]
                if explicit~=nil then mode=explicit and "L" or "X"
                else mode=enabled and "l" or "x" end
            elseif enabled and p.enables and p.enables[key] then mode="E"
            elseif not enabled and p.picks and p.picks[key] then mode="D"
            else mode=enabled and "Y" or "N" end
            entries[#entries+1]=mode..escape(key)
        end
    end
    if #entries==0 or #entries>1500 then return nil,T("插件数量超出可分享范围。","Cannot share this number of add-ons.") end
    table.sort(entries)
    local text=table.concat({"TAP1",p.scene,escape(A.profileName(p)),table.concat(entries,",")},":")
    local code=text..":"..check(text)
    if #code>limit then return nil,T("配置过长，无法完整复制。","This profile is too long to copy.") end
    return code
end
function A.exportProfile(p)
    if not p or p.original then return nil,T("请选择一套自定义配置。","Select a custom profile to export.") end
    return buildCode(A.read(),p)
end
function A.parseProfile(text)
    local invalid=T("配置码无效或不完整，请重新复制全文。","Invalid or incomplete code. Copy the entire text.")
    if type(text)~="string" or #text>limit+32 then return nil,invalid end
    text=text:gsub("%s","")
    local body,number=text:match("^([^%c]+):(%d+)$")
    if not body or #text>limit or check(body)~=number then return nil,invalid end
    local scene,escaped,items=body:match("^TAP1:([a-z]+):([^:]+):([^:]+)$")
    if scene~="pve" and scene~="pvp" and scene~="life" then return nil,invalid end
    if #escaped>240 then return nil,invalid end
    local name=decode(escaped)
    if not name or not shorten(name,14) or A.clean(name)=="" then return nil,invalid end
    local g=A.read()
    local p={scene=scene,name=unique(A.clean(name)),states=A.snapshot(g),picks={},enables={},libEdits={}}
    local result={name=p.name,profile=p,missing={},found=0,rows={},code=text}
    local seen,matched,total={},{},0
    for entry in (items..","):gmatch("([^,]*),") do
        local mode,field=entry:match("^([YNEDLXlx])(.+)$")
        if not field or #field>768 or total>=1500 then return nil,invalid end
        local id=decode(field)
        if not id or id==A.key or id~=id:lower() or #id>256 or seen[id] or not shorten(id,256) then return nil,invalid end
        total=total+1
        seen[id]=true
        local e=g.by[id]
        local library=mode=="L" or mode=="X" or mode=="l" or mode=="x"
        if not e or library~=e.lib then
            result.missing[#result.missing+1]=id
        else
            result.found=result.found+1
            matched[id]=e
            p.states[id]=mode=="Y" or mode=="E" or mode=="L" or mode=="l"
            if mode=="E" then p.enables[id]=true end
            if mode=="D" then p.picks[id]=true end
            if mode=="L" or mode=="X" then p.libEdits[id]=mode=="L" end
        end
    end
    if result.found==0 then return nil,T("没有匹配的本地插件，请先安装所需插件。","No local matches. Install the add-ons first.") end
    local plan=A.plan(g,p)
    result.plan=plan
    for _,why in ipairs(plan.issues) do result.rows[#result.rows+1]={why,C.danger} end
    for _,id in ipairs(result.missing) do result.rows[#result.rows+1]={T("未安装或类型不符   ·   ","Missing or different type   ·   ")..id,C.gold} end
    -- Keep errors and actual changes first. A name can show local metadata
    -- only if the folder and add-on type have both been verified above.
    local function previewRow(e,changed)
        local enabled=plan.want[e.id]
        local flag=enabled and T("保持开启","Keep on") or T("保持关闭","Keep off")
        local tint=C.muted
        if changed then
            flag=enabled and T("开启","Enable") or T("关闭","Disable")
            tint=enabled and C.teal or C.danger
        end
        result.rows[#result.rows+1]={flag,tint,title=e.title,entry=matched[e.id]}
        matched[e.id]=nil
    end
    for _,e in ipairs(plan.changes) do previewRow(e,true) end
    for _,list in ipairs({g.plugins,g.libs}) do
        for _,e in ipairs(list) do
            if matched[e.id] then previewRow(e,false) end
        end
    end
    return result
end
local function save(result)
    local p=result.profile
    local db=A.db
    db.serial=db.serial+1
    p.uid=db.serial
    p.defaultName=false
    db.profiles[#db.profiles+1]=p
    return #db.profiles
end

function A.sharingOpen()
    return S.win and not S.win:IsControlHidden()
end
function A.closeSharing()
    if A.sharingOpen() then
        S.code:LoseFocus()
        SCENE_MANAGER:HideTopLevel(S.win)
        if S.returnToPanel then SCENE_MANAGER:ShowTopLevel(A.panel.win) end
    end
end
local function showInfo(row)
    if S.hover and S.hover~=row then S.hover.title:SetColor(W.rgb(C.text)) end
    local e=row and row.entry
    S.hover=e and row or nil
    S.help:SetHidden(e~=nil)
    if not e then S.infoCard:SetHidden(true) return end
    W.clearTip()
    row.title:SetColor(W.rgb(C.teal))
    if e.lib then
        local plan=S.result.plan
        local users={}
        for _,user in ipairs(plan.used[e.id] or {}) do users[#users+1]=user.title end
        local detail=#users>0 and (T("使用此库的插件  ","Used by  ")..table.concat(users,", ")) or plan.why[e.id]
        W.showInfoCard(S.infoCard,e,detail,T("依赖库","Library"))
    else
        W.showInfoCard(S.infoCard,e)
    end
end
local function showRows(delta)
    local lines=S.result and S.result.rows or {}
    S.offset=math.max(0,math.min(#lines-#S.rows,S.offset+delta))
    for n,row in ipairs(S.rows) do
        local line=lines[n+S.offset]
        row.entry=line and line.entry
        row.holder:SetHidden(not line)
        row.info:SetHidden(not row.entry)
        if line then
            row.flag:SetWidth(line.title and 99 or 685)
            W.write(row.flag,line[1],line[2])
            W.write(row.title,line.title or "",C.text)
            if row.entry then row.info:fit() end
        end
    end
    if S.hover then showInfo(S.hover) end
    local footer=#lines>#S.rows and ((S.offset+1).."–"..(S.offset+#S.rows).." / "..#lines..T("  ·  滚轮查看更多","  ·  Scroll for more")) or ""
    W.write(S.range,footer)
end
local function invalidate()
    S.result=nil
    S.offset=0
    if not S.save then return end
    showInfo(nil)
    S.save:SetHidden(true)
    S.inspect:SetHidden(false)
    W.write(S.summary,T("导入会新增一套配置，不会改动现有开关。","Import creates a new profile. Your live add-ons stay unchanged."),C.muted)
    W.write(S.note,T("保留本机额外插件和常开规则。缺少的插件需另行安装。","Local extras and pins are kept. Install missing add-ons separately."),C.muted)
    showRows(0)
end
local function inspect()
    invalidate()
    local r,reason=A.parseProfile(S.code:GetText())
    if not r then W.write(S.summary,reason,C.danger) return end
    S.result=r
    local plan=r.plan
    W.write(S.summary,r.name.."   /   "..A.groups[r.profile.scene].."      "..T("匹配 ","Matched ")..r.found..
        T("    缺失 ","    Missing ")..#r.missing..T("    开启 ","    Enable ")..plan.up..T("    关闭 ","    Disable ")..plan.down,C.text)
    if #plan.issues>0 then
        W.write(S.note,T("依赖存在问题，可先保存配置，修复后再切换。","Save now and resolve dependency issues before applying."),C.gold)
    end
    showRows(0)
    S.save:SetHidden(false)
    S.inspect:SetHidden(true)
end
local function import()
    if not S.result then return end
    local r=A.parseProfile(S.code:GetText())
    if not r or r.code~=S.result.code or r.name~=S.result.name or A.switchesChanged(S.graph) then
        S.graph=A.read()
        inspect()
        return
    end
    local n=save(r)
    A.closeSharing()
    A.open(n)
end
local function selectCode()
    S.code:TakeFocus()
    S.code:SelectAll()
end
local function export()
    local text,reason=A.exportProfile(A.profile())
    if not text then invalidate() W.write(S.summary,reason,C.gold) return end
    S.code:SetText(text)
    invalidate()
    selectCode()
    W.write(S.summary,T("已选中配置码。按 Ctrl+C 复制，发送给公会成员。","Code selected. Press Ctrl+C and share it with your guild."),C.teal)
    W.write(S.note,T("仅包含配置名、玩法和插件开关，不含账号或角色资料。","Includes the profile name, activity and switches. No account or character details."),C.muted)
end
local function wheel(_,delta) showRows(-delta*2) end
local function build()
    local root=WINDOW_MANAGER:CreateTopLevelWindow("AddonProfilesCNSharing")
    root:SetHidden(true)
    root:SetDimensions(width,height)
    root:SetAnchor(CENTER,GuiRoot,CENTER,0,0)
    root:SetDrawTier(DT_HIGH)
    root:SetMouseEnabled(true)
    W.box(root,0,0,width,height,C.side,C.line,0)
    W.reaper(root,1,4,width-2,height-5,0.19)
    local side=W.node(root,0,0,225,height)
    W.box(side,0,4,225,height-4,C.side,C.line):SetAlpha(0.36)
    W.box(side,1,1,223,3,C.gold)
    W.icon(side,"shield",17,17,43):SetColor(W.rgb(C.gold))
    W.label(side,65,11,155,38,T("插件分类","Addon Profiles"),C.text,T("ZoFontWinH2","ZoFontWinH4"))
    W.label(side,67,46,146,23,"Toffee",C.gold)
    S.help=W.node(side,16,119,193,183)
    W.label(S.help,0,0,193,28,T("导入步骤","How to import"),C.teal,"ZoFontGameBold")
    W.box(S.help,0,37,193,1,C.line)
    W.label(S.help,0,52,193,28,T("1. 粘贴完整配置码","1. Paste the full code."),C.text)
    W.label(S.help,0,92,193,28,T("2. 预览插件开关","2. Review the changes."),C.text)
    W.label(S.help,0,132,193,28,T("3. 另存为新配置","3. Save a new profile."),C.text)
    S.infoCard=W.makeInfoCard(side,height,119)
    W.label(side,10,423,205,28,T("悬停插件名查看用途","Hover a name for details"),C.muted,"ZoFontGameSmall",TEXT_ALIGN_CENTER)
    W.label(side,10,454,205,28,"/apcn share",C.dim,nil,TEXT_ALIGN_CENTER)

    local win=W.node(root,225,0,760,height)
    S.content=win
    W.box(win,1,1,758,3,C.teal)
    S.title=W.label(win,24,13,653,40,"",C.gold,"ZoFontWinH2")
    W.btn(win,697,16,40,34,"X",A.closeSharing)
    W.label(win,24,57,710,26,T("粘贴完整配置码后预览。长文本可通过公会群或文本文件分享。","Paste the full code to preview it. Share long codes in a message or text file."),C.muted)
    S.code=W.input(win,24,95,711,limit+32,T("在这里按 Ctrl+V 粘贴配置码","Paste a profile code here with Ctrl+V"),invalidate)
    S.code:SetHandler("OnEnter",function() S.code:LoseFocus() inspect() end)
    S.code:SetHandler("OnEscape",A.closeSharing)
    S.summary=W.label(win,24,141,711,27,"",C.text,"ZoFontGameBold")
    S.note=W.label(win,24,169,711,26,"",C.muted)
    W.box(win,24,203,711,180,C.dark,C.line):SetAlpha(0.63)
    for i=1,6 do
        local holder=W.node(win,36,208+28*(i-1),685,28)
        holder:SetMouseEnabled(true)
        holder:SetHandler("OnMouseWheel",wheel)
        local row={holder=holder}
        S.rows[i]=row
        row.flag=W.label(holder,0,0,99,28,"",C.muted)
        row.title=W.label(holder,106,0,579,28,"",C.text)
        row.info=W.nameTarget(holder,row.title,106,0,579,28)
        row.info:SetHandler("OnMouseEnter",function() showInfo(row) end)
        row.info:SetHandler("OnMouseExit",function() if S.hover==row then showInfo(nil) end end)
        row.info:SetHandler("OnMouseWheel",wheel)
    end
    root:SetHandler("OnMouseWheel",wheel)
    S.range=W.label(win,24,388,711,29,"",C.muted)
    S.export=W.btn(win,24,437,200,43,"",export)
    S.cancel=W.btn(win,361,437,138,43,T("取消","Cancel"),A.closeSharing)
    S.inspect=W.btn(win,512,437,223,43,"",inspect)
    W.style(S.inspect,T("预览导入","Preview import"),C.dark,C.teal,C.teal)
    S.save=W.btn(win,512,437,223,43,"",import)
    W.style(S.save,T("另存为新配置","Save as new profile"),C.dark,C.teal,C.teal)
    root:SetHandler("OnEffectivelyHidden",function()
        showInfo(nil)
        S.code:LoseFocus()
        S.code:SetText("")
        S.graph=nil
        S.result=nil
    end)
    SCENE_MANAGER:RegisterTopLevel(root,false)
    S.win=root
end
function A.openSharing()
    if not A.db then return end
    if A.sharingOpen() then A.closeSharing() return end
    if A.panel.win and not A.panel.win:IsControlHidden() and (A.panel.action~="main" or A.panel.review) then
        A.message(T("请先退出当前编辑或预览。","Finish editing or close the preview first."))
        return
    end
    if not S.win then build() end
    S.returnToPanel=A.panel.win and not A.panel.win:IsControlHidden()
    if S.returnToPanel then
        A.panel.search:LoseFocus()
        SCENE_MANAGER:HideTopLevel(A.panel.win)
    end
    A.dismissZone()
    S.graph=A.read()
    local p=A.profile()
    W.write(S.title,T("分享配置","Share profiles").."   /   "..(A.isShared() and T("账号共享","Shared") or T("当前角色","Character")))
    W.style(S.export,T("导出","Export").."  ·  "..A.profileName(p),C.gold,C.row,C.gold)
    S.export:SetHidden(p.original==true)
    S.code:SetText("")
    invalidate()
    if p.original then W.write(S.note,T("要导出，请先选择左侧的自定义配置。","To export, first select a custom profile in the sidebar."),C.gold) end
    S.win:SetScale(math.min(1,(GuiRoot:GetWidth()-24)/width,(GuiRoot:GetHeight()-24)/height))
    SCENE_MANAGER:ShowTopLevel(S.win)
    S.code:TakeFocus()
end
