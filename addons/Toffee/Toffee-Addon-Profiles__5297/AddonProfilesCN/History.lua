-- Keep only completed searches in account SavedVariables. Never index edit-box
-- keystrokes, profile names, or imported strings as searches.
local A=AddonProfilesCN
local U,W,T=A.panel,A.widgets,A.T
local C=W.C
local function recent()
    local list=A.settings.searchHistory
    if type(list)~="table" then list={} A.settings.searchHistory=list end
    return list
end
local function remember(value)
    local term=A.clean(value)
    if term=="" or #term>192 then return end
    local list=recent()
    for i=#list,1,-1 do
        if type(list[i])~="string" or list[i]:lower()==term:lower() then table.remove(list,i) end
    end
    table.insert(list,1,term)
    while #list>10 do table.remove(list) end
end
function A.finishSearch()
    if U.searchDirty then remember(U.query) end
    U.searchDirty=nil
end
function A.hideHistory()
    if not U.history then return end
    U.history.root:SetHidden(true)
    U.filters:SetHidden(false)
    W.style(U.historyButton,T("历史","History"),C.teal,C.row,C.line)
end
local function display()
    local h,list=U.history,recent()
    U.filters:SetHidden(true)
    h.root:SetHidden(false)
    W.style(U.historyButton,T("返回","Back"),C.teal,C.active,C.teal)
    h.empty:SetHidden(#list>0)
    h.clear:SetHidden(#list==0)
    for i,row in ipairs(h.rows) do
        local value=list[i]
        row.term:SetHidden(not value)
        row.remove:SetHidden(not value)
        if value then
            row.term.tip=value
            W.style(row.term,value,C.text,C.row,C.line)
        end
    end
end
local function toggle()
    if U.review or U.action~="main" then return end
    if not U.history.root:IsControlHidden() then A.hideHistory() return end
    A.finishSearch()
    U.search:LoseFocus()
    display()
end
function A.buildHistory()
    local h={root=W.node(U.main,0,77,942,121),rows={}}
    U.history=h
    U.historyButton=W.btn(U.main,816,20,76,34,"",toggle)
    U.historyButton.tip=T("查看或清除最近 10 条搜索记录。账号内共享。","Use or clear your last 10 searches across characters.")
    U.search:SetHandler("OnFocusLost",A.finishSearch)
    U.search:SetHandler("OnEnter",function(self) A.finishSearch() self:LoseFocus() A.hideHistory() end)
    W.label(h.root,0,0,166,32,T("最近搜索","Recent searches"),C.gold,"ZoFontGameBold")
    W.label(h.root,168,0,602,32,T("点击词条重新搜索   ·   按回车或移开焦点后记录","Click to reuse a search. Press Enter or leave the field to save it."),C.muted)
    h.empty=W.label(h.root,0,40,942,62,T("还没有搜索记录","No recent searches"),C.muted,"ZoFontWinH4",TEXT_ALIGN_CENTER)
    h.clear=W.btn(h.root,807,0,134,32,T("清空历史","Clear history"),function()
        A.settings.searchHistory={}
        display()
    end)
    for i=1,10 do
        local x,y=(i-1)%5*190,39+math.floor((i-1)/5)*41
        local item={}
        h.rows[i]=item
        item.term=W.btn(h.root,x,y,148,35,"",function(self)
            A.hideHistory()
            U.search:SetText(self.tip)
            remember(self.tip)
            U.searchDirty=nil
        end)
        item.remove=W.btn(h.root,x+150,y,31,35,"X",function()
            table.remove(recent(),i)
            display()
        end)
        item.remove.tip=T("删除此条记录","Remove this search")
    end
    A.hideHistory()
end
