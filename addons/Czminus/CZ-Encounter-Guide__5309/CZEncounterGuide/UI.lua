local A=CZEncounterGuide
local WM=WINDOW_MANAGER
local function clamp(n,lo,hi) return math.max(lo,math.min(hi,n)) end
local function rgb(c) return math.floor(c[1]*255+.5),math.floor(c[2]*255+.5),math.floor(c[3]*255+.5) end
local function color(c,s) return string.format("|c%02x%02x%02x",rgb(c))..s.."|r" end
local gold={.81,.79,.65}
local muted={.69,.69,.61}
local white={.98,.97,.93}
local function ctl(parent,kind) return WM:CreateControl(nil,parent,kind) end
local function box(parent,x,y,w,h)
    local q=ctl(parent,CT_CONTROL)
    q:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y);q:SetDimensions(w,h)
    return q
end
local function bg(parent,r,g,b,a)
    local q=ctl(parent,CT_BACKDROP)
    q:SetAnchorFill(parent);q:SetCenterColor(r,g,b,a);q:SetEdgeTexture("",1,1,1,0);q:SetEdgeColor(0,0,0,0)
    q:SetMouseEnabled(false)
    return q
end
local function label(parent,text,w,fs,c)
    local l=ctl(parent,CT_LABEL)
    l:SetFont(fs>=22 and "ZoFontWinH2" or fs>=19 and "ZoFontWinH3" or fs<=15 and "ZoFontGameSmall" or "ZoFontGame")
    l:SetWidth(w);l:SetColor(c[1],c[2],c[3],1)
    l:SetHorizontalAlignment(TEXT_ALIGN_LEFT);l:SetVerticalAlignment(TEXT_ALIGN_TOP)
    l:SetMouseEnabled(false);l:SetText(text)
    return l
end
local function placeLabel(l,parent,x,y,h)
    l:ClearAnchors();l:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y);l:SetHeight(h)
end
local function button(parent,text,x,y,w,h,fn)
    local b=ctl(parent,CT_BUTTON)
    b:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y);b:SetDimensions(w,h)
    b:SetMouseEnabled(true)
    local back=bg(b,0,0,0,0)
    local l=label(b,text,w-4,16,gold)
    l:SetHorizontalAlignment(TEXT_ALIGN_CENTER);l:SetVerticalAlignment(TEXT_ALIGN_CENTER);l:SetAnchor(CENTER,b,CENTER);l:SetHeight(h)
    b:SetHandler("OnMouseEnter",function() back:SetCenterColor(.80,.82,.82,.12) end)
    b:SetHandler("OnMouseExit",function() back:SetCenterColor(0,0,0,0) end)
    b:SetHandler("OnClicked",fn)
    -- Button is custom, text/decoration is inert.
    return b,l
end
local function edit(parent,x,y,w,h,chars,multi)
    local wrap=box(parent,x,y,w,h);bg(wrap,.31,.31,.265,.86)
    local e=ctl(wrap,CT_EDITBOX);e:SetAnchor(TOPLEFT,wrap,TOPLEFT,6,4);e:SetDimensions(w-12,h-8)
    e:SetFont("ZoFontGame");e:SetMouseEnabled(true);e:SetEditEnabled(true);e:SetMaxInputChars(chars)
    e:SetPasteEnabled(true)
    if multi then e:SetMultiLine(true);e:SetNewLineEnabled(true) end
    e:SetHandler("OnEscape",function(self) self:LoseFocus() end)
    return e,wrap
end
-- Reusable vertical canvas: game wheel controls the offset, not an external browser.
local function canvas(parent,x,y,w,h)
    local viewport=box(parent,x,y,w,h)
    viewport:SetAutoRectClipChildren(true);viewport:SetMouseEnabled(true)
    local content=box(viewport,0,0,w,h)
    local c={viewport=viewport,content=content,w=w,h=h,offset=0,total=0,pool={},index=0}
    local track=box(parent,x+w-3,y,3,h);local trackBg=bg(track,.35,.36,.37,.30)
    local thumb=box(track,0,0,3,20);bg(thumb,.78,.78,.74,.50)
    c.track=track;c.thumb=thumb
    function c:ScrollIndicator()
        self.track:SetHeight(self.h)
        local maxOffset=math.max(0,self.total-self.h)
        self.track:SetHidden(maxOffset==0)
        if maxOffset>0 then
            local th=math.max(18,math.floor(self.h*self.h/self.total))
            self.thumb:SetHeight(th)
            self.thumb:ClearAnchors()
            self.thumb:SetAnchor(TOPLEFT,self.track,TOPLEFT,0,(self.h-th)*self.offset/maxOffset)
        end
    end
    function c:Move(d)
        self.offset=clamp(self.offset+d,0,math.max(0,self.total-self.h))
        self.content:ClearAnchors();self.content:SetAnchor(TOPLEFT,self.viewport,TOPLEFT,0,-self.offset)
        self:ScrollIndicator()
    end
    function c:Clear(reset)
        for _,r in ipairs(self.pool) do r.root:SetHidden(true) end
        if self.banner then self.banner:SetHidden(true) end
        if self.diag then self.diag:SetHidden(true) end
        self.index=0;self.total=0
        if reset then self.offset=0 end
    end
    function c:Row(text,style,fn)
        self.index=self.index+1
        local i=self.index
        local r=self.pool[i]
        if not r then
            local root=ctl(self.content,CT_BUTTON);root:SetMouseEnabled(true)
            local back=bg(root,0,0,0,0)
            local l=label(root,"",self.w-24,17,white)
            l:SetAnchor(TOPLEFT,root,TOPLEFT,10,5)
            root:SetHandler("OnMouseEnter",function() if r.fn then r.back:SetCenterColor(.77,.79,.77,.13) end end)
            root:SetHandler("OnMouseExit",function() if r.fn then r.back:SetCenterColor(1,1,1,r.sel and .065 or 0) end end)
            root:SetHandler("OnClicked",function() if r.fn then r.fn() end end)
            root:SetHandler("OnMouseWheel",function(_,delta) c:Move(-delta*58) end)
            r={root=root,back=back,label=l};self.pool[i]=r
        end
        r.fn=fn
        local nav=style=="nav" or style=="selected" or style=="child" or style=="here"
        local sub=style=="child" or style=="here"
        local center=style=="title" or style=="link"
        r.sel=style=="selected" or style=="here"
        local inset=sub and 31 or nav and 6 or 4
        local col=(r.sel or style=="title" or style=="section") and white or style=="small" and muted or gold
        local font=style=="title" and "ZoFontWinH2" or style=="small" and "ZoFontGameSmall"
            or ((nav and not sub) or style=="section") and "ZoFontWinH3" or style=="here" and "ZoFontGameBold" or "ZoFontGame"
        r.label:SetFont(font);r.label:SetColor(col[1],col[2],col[3],1)
        r.label:SetWidth(self.w-inset-13)
        r.label:SetHorizontalAlignment(center and TEXT_ALIGN_CENTER or TEXT_ALIGN_LEFT)
        local pad=style=="section" and 10 or (sub and 2 or 5)
        placeLabel(r.label,r.root,inset,pad,3500)
        r.label:SetText(text)
        local h=math.max(sub and 23 or 28,math.ceil(r.label:GetTextHeight()+pad+5))
        r.label:SetHeight(h-pad+2)
        r.root:ClearAnchors();r.root:SetAnchor(TOPLEFT,self.content,TOPLEFT,0,self.total)
        r.root:SetDimensions(self.w-6,h);r.back:SetCenterColor(1,1,1,r.sel and .065 or 0)
        r.back:SetHidden(not fn)
        r.root:SetHidden(false)
        if style=="selected" then self.selectedY=self.total end
        if style=="here" then self.activeY=self.total end
        self.total=self.total+h+(nav and 0 or style=="body" and 6 or 2)
    end
    function c:Image(path)
        if not path then return end
        if not self.banner then
            self.banner=ctl(self.content,CT_TEXTURE);self.banner:SetMouseEnabled(false)
        end
        local t=self.banner;local w=self.w-17;local h=math.floor(w*.25)
        t:ClearAnchors();t:SetAnchor(TOPLEFT,self.content,TOPLEFT,4,self.total+4)
        t:SetDimensions(w,h);t:SetTexture(path)
        t:SetTextureCoords(0,1,.24,.76);t:SetHidden(false)
        self.total=self.total+h+14
    end
    -- Three stations illustrate order or relative positions. Always preserve the text alternative.
    function c:Diagram(steps)
        if not steps then return end
        local w=self.w-17;local third=math.floor(w/3);local h=66
        if not self.diag then
            self.diag=box(self.content,4,0,w,h);bg(self.diag,.02,.024,.028,.55)
            self.stations={}
            for i,col in ipairs({{.95,.70,.52},{.85,.81,.64},{.66,.85,.82}}) do
                local x=third*(i-1)
                local t=label(self.diag,"",third-6,15,col)
                t:SetHorizontalAlignment(TEXT_ALIGN_CENTER);t:SetVerticalAlignment(TEXT_ALIGN_CENTER)
                placeLabel(t,self.diag,x+3,14,48)
                self.stations[i]=t
                local dot=box(self.diag,x+math.floor(third/2)-3,10,6,6)
                bg(dot,col[1],col[2],col[3],1)
                if i<3 then bg(box(self.diag,x+math.floor(third/2)+6,12,third-12,1),.68,.66,.54,.6) end
            end
        end
        self.diag:ClearAnchors();self.diag:SetAnchor(TOPLEFT,self.content,TOPLEFT,4,self.total+3)
        for i,t in ipairs(self.stations) do t:SetText(A:T(steps[i]));h=math.max(h,math.ceil(t:GetTextHeight())+24) end
        for _,t in ipairs(self.stations) do t:SetHeight(h-19) end
        self.diag:SetHeight(h);self.diag:SetHidden(false);self.total=self.total+h+10
    end
    function c:Finish()
        self.content:SetHeight(math.max(self.total,self.h));self:Move(0)
    end
    viewport:SetHandler("OnMouseWheel",function(_,delta) c:Move(-delta*58) end)
    return c
end
local function artwork(v)
    if not A.sv.art or not v.activityId then return end
    if GetActivityKeyboardDescriptionTextures then
        local small,large=GetActivityKeyboardDescriptionTextures(v.activityId)
        if type(large)=="string" and large~="" then return large end
        if type(small)=="string" and small~="" then return small end
    end
    if GetActivityGamepadDescriptionTexture then
        local p=GetActivityGamepadDescriptionTexture(v.activityId)
        if type(p)=="string" and p~="" then return p end
    end
end
local function alignTabs(t,chosen)
    for k,l in pairs(t) do
        local c=k==chosen and white or gold
        l:SetColor(c[1],c[2],c[3],k==chosen and 1 or .84)
        l:SetFont(k==chosen and "ZoFontGameBold" or "ZoFontGame")
    end
end
function A:BuildUI()
    local root=WM:CreateTopLevelWindow("CZEGGuideWindow")
    root:SetHidden(true);root:SetClampedToScreen(true);root:SetMouseEnabled(true);root:SetDrawTier(DT_HIGH)
    local gw,gh=GuiRoot:GetWidth(),GuiRoot:GetHeight()
    local w=clamp(math.floor(gw*.46),715,960)
    local h=math.max(550,gh-89)
    root:SetDimensions(w,h);root:SetAnchor(TOPRIGHT,GuiRoot,TOPRIGHT,0,54)
    self.ui={root=root,w=w,h=h,filter="all",tab="mechanics",boss=1,query="",page=1}
    local ui=self.ui
    ui.paper=bg(box(root,0,35,w,h-35),.049,.054,.064,self.sv.bookOpacity or .81)
    ui.paper:SetEdgeColor(.01,.012,.015,.80)
    bg(box(root,0,0,w,35),.045,.050,.062,.40)
    local title=label(root,self:L("title"),w-300,22,white);placeLabel(title,root,19,2,32)
    button(root,self:L("current"),w-260,0,74,34,function()self:OpenCurrent()end)
    button(root,self:L("settings"),w-184,0,100,34,function() if self.panel then LibAddonMenu2:OpenToPanel(self.panel) end end)
    button(root,self:L("close"),w-83,0,70,34,function() SCENE_MANAGER:ShowBaseScene() end)
    local support=label(root,self:L("donation"),w-40,14,muted);placeLabel(support,root,20,42,48)
    local sy=46+math.max(24,math.ceil(support:GetTextHeight()))
    local left=math.floor(w*.374)-20;local rx=left+42;local rw=w-rx-18
    bg(box(root,left+20,sy+4,1,h-sy-17),.7,.72,.75,.19)
    ui.search=edit(root,19,sy+1,left-12,31,100,false)
    local hint=label(root,self:L("nameTip"),left-30,15,muted);placeLabel(hint,root,25,sy+6,24)
    ui.search:SetHandler("OnTextChanged",function(c)
        ui.query=c:GetText();hint:SetHidden(ui.query~="");self:RefreshList(true)
    end)
    ui.search:SetHandler("OnEnter",function(c) c:LoseFocus() end)
    local x=14
    ui.filters={}
    for i,k in ipairs({"all","dungeon","trial","arena"}) do
        local fw=math.floor((left+2)*({.16,.35,.22,.27})[i])
        local _,l=button(root,self:L(k),x,sy+33,fw,31,function() ui.filter=k;self:RefreshList(true) end)
        ui.filters[k]=l;x=x+fw
    end
    ui.list=canvas(root,13,sy+69,left+8,h-sy-83)
    ui.rightX=rx;ui.rightW=rw
    ui.head=label(root,"",rw-6,22,white);placeLabel(ui.head,root,rx,sy,35)
    ui.head:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    local tw=math.floor(rw/4)
    ui.tabs={}
    for i,k in ipairs({"mechanics","loot","styles","notes"}) do
        local _,l=button(root,self:L(k.."Short"),rx+(i-1)*tw,sy+34,tw,30,function() ui.tab=k;self:Render(true) end)
        ui.tabs[k]=l
    end
    ui.rule=box(root,rx,sy+64,tw,1);bg(ui.rule,.82,.79,.64,.73)
    ui.tabY=sy+64;ui.tw=tw
    ui.bodyH=h-sy-85
    ui.detail=canvas(root,rx,sy+71,rw,ui.bodyH)
    ui.lootBar=box(root,rx,h-101,rw,95)
    ui.itemEdit=edit(ui.lootBar,0,0,rw-130,32,600,false)
    button(ui.lootBar,self:L("add"),rw-128,0,128,32,function()
        if ui.selected and self:AddWatch(ui.selected,ui.itemEdit:GetText()) then ui.itemEdit:SetText("");self:Render(false) end
    end)
    local hint2=label(ui.lootBar,self:L("watchHint"),rw,13,muted);placeLabel(hint2,ui.lootBar,0,36,59)
    ui.lootBar:SetHidden(true)
    ui.noteBar=box(root,rx,h-132,rw,125)
    ui.noteEdit=edit(ui.noteBar,0,0,rw-7,85,3000,true)
    button(ui.noteBar,self:L("save"),0,88,140,30,function()
        if ui.selected then self.sv.notes[ui.selected.key]=ui.noteEdit:GetText();self:Print(self:L("saved")) end
    end)
    ui.noteBar:SetHidden(true)
    local function fit()
        root:SetScale(math.min(1,GuiRoot:GetWidth()/w,math.max(.1,GuiRoot:GetHeight()-80)/h))
    end
    fit()
    EVENT_MANAGER:RegisterForEvent(self.name.."Fit",EVENT_SCREEN_RESIZED,fit)
    self.scene=ZO_Scene:New(self.sceneName,SCENE_MANAGER)
    self.scene:AddFragment(ZO_FadeSceneFragment:New(root))
    self.scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    self.scene:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_SHOWING then
            if self.card and not self.dragging then
                if self.card.autoActive then self.card.root:SetHidden(true);self.card.autoVisible=false
                else self:HideCard() end
            end
            if not self.ui.selected then self.ui.selected=self:Current() or self.catalog[1] end
            self:RefreshList(true);self:Render(true)
        elseif state==SCENE_HIDDEN then
            if self.card and not self.dragging and self.card.manualActive then
                self:HideCard();self.lastStamp=nil
            end
            if self.inCombat then self:Scan() end
        end
    end)
    local lib=LibMainMenu2
    if lib then
        lib:Init()
        lib:AddMenuItem(self.name,self.sceneName,{
            binding="CZEG_OPEN",categoryName=SI_BINDING_NAME_CZEG_OPEN,
            callback=function() self:Toggle() end,
            visible=function() return true end,
            normal="esoui/art/mainmenu/menubar_journal_up.dds",
            pressed="esoui/art/mainmenu/menubar_journal_down.dds",
            highlight="esoui/art/mainmenu/menubar_journal_over.dds",
            disabled="esoui/art/mainmenu/menubar_journal_disabled.dds",
        },nil)
    end
    self:BuildCard()
end
function A:Open(v)
    if v then self.ui.selected=v;self.ui.boss=1 end
    if not self.ui.selected then self.ui.selected=self:Current() or self.catalog[1] end
    self:RefreshList(true);self:Render(true)
    if not SCENE_MANAGER:IsShowing(self.sceneName) then SCENE_MANAGER:Show(self.sceneName) end
end
function A:Toggle()
    if SCENE_MANAGER:IsShowing(self.sceneName) then SCENE_MANAGER:ShowBaseScene() else self:Open() end
end
function A:OpenCurrent()
    local v=self:Current()
    if not v then self:Print(self:L("notIn"));return end
    self.ui.filter=v.kind;self.ui.query="";self.ui.search:SetText("")
    self.ui.tab="mechanics"
    self:Open(v)
    local i=self:BossMatch(v)
    if i then self.ui.boss=i;self:RefreshList(true);self:Render(true) end
end
local icon={dungeon="journal",trial="group",arena="character"}
function A:RefreshList(reset)
    local ui=self.ui
    if not ui then return end
    local list=ui.list;list:Clear(reset)
    list.selectedY=nil;list.activeY=nil
    local q=self:Norm(ui.query);local current=self:Current()
    local entries={};local matches={}
    alignTabs(ui.filters,ui.filter)
    for _,v in ipairs(self.catalog) do
        if ui.filter=="all" or ui.filter==v.kind then
            local match=q=="" or self:Norm(self:ZoneName(v)):find(q,1,true) or (v.shortCode and v.shortCode[q])
            if not match then
                for _,name in ipairs(self:Names(v)) do if name:find(q,1,true) then match=true;break end end
            end
            if not match then
                for _,i in ipairs(v.order or {}) do
                    local b=v.bosses[i];local names={b.name[1],b.name[2]}
                    for _,n in ipairs(b.aliases) do names[#names+1]=n end
                    for _,n in ipairs(names) do
                        if self:Norm(n):find(q,1,true) then
                            matches[v]=matches[v] or {};table.insert(matches[v],i);match=true;break
                        end
                    end
                end
            end
            if match then entries[#entries+1]=v end
        end
    end
    table.sort(entries,function(x,y)
        if x==current then return y~=current elseif y==current then return false end
        if x.kind~=y.kind then local rank={dungeon=1,trial=2,arena=3};return rank[x.kind]<rank[y.kind] end
        return self:ZoneName(x)<self:ZoneName(y)
    end)
    local function pick(v,i)
        ui.selected=v;ui.boss=i or 1;ui.tab="mechanics"
        self:RefreshList(false);self:Render(true)
        local y=list.activeY or list.selectedY
        if y and (y<list.offset or y>list.offset+list.h-55) then list:Move(y-list.offset-50) end
    end
    for _,entry in ipairs(entries) do
        local v=entry;local sel=v==ui.selected
        local mark="|t20:20:esoui/art/mainmenu/menubar_"..icon[v.kind].."_up.dds|t  "
        local suffix=v==current and " |cA7D7C3*|r" or ""
        list:Row(mark..self:ZoneName(v)..suffix,sel and "selected" or "nav",function()pick(v,matches[v] and matches[v][1])end)
        if sel or matches[v] then
            for _,n in ipairs(matches[v] or v.order or {}) do
                local i=n;local b=v.bosses[i]
                list:Row((sel and i==ui.boss and "|cAED9CF> |r" or "")..self:T(b.name),sel and i==ui.boss and "here" or "child",function()pick(v,i)end)
            end
        end
    end
    if #entries==0 then list:Row(self:L("nothing"),"small") end
    list:Finish()
    if reset and q=="" and list.activeY and list.activeY>list.h-65 then list:Move(list.activeY-70) end
end
function A:Render(reset)
    local ui=self.ui;local v=ui.selected
    if not v then return end
    alignTabs(ui.tabs,ui.tab)
    ui.rule:ClearAnchors();ui.rule:SetAnchor(TOPLEFT,ui.root,TOPLEFT,ui.rightX+ui.tw*({mechanics=0,loot=1,styles=2,notes=3})[ui.tab],ui.tabY)
    ui.head:SetText(self:ZoneName(v))
    ui.head:SetFont("ZoFontWinH2")
    if ui.head:GetTextHeight()>34 then ui.head:SetFont("ZoFontGameBold") end
    ui.lootBar:SetHidden(ui.tab~="styles");ui.noteBar:SetHidden(ui.tab~="notes")
    local list=ui.detail
    list.h=math.max(90,ui.bodyH-(ui.tab=="styles" and 95 or ui.tab=="notes" and 128 or 0))
    list.viewport:SetHeight(list.h);list:Clear(reset)
    if ui.tab=="mechanics" then
        local b=v.bosses[ui.boss]
        if not b then list:Row(self:L("noData")) else
            local pos=1
            for n,i in ipairs(v.order) do if i==ui.boss then pos=n end end
            list:Row(self:T(b.name),"title")
            list:Image(artwork(v))
            local function renderRows(rows,col)
                for _,m in ipairs(rows) do
                    list:Row(color(col,self:T(m[1])),"section")
                    list:Row(self:T(m[2]),"body")
                end
            end
            list:Row(v.singleDifficulty and self:L("oneMode") or self:L("baseMechanics"),"small")
            renderRows(b.base,self.sv.skillColor)
            if self.sv.diagrams and b.diagram then
                list:Row(self:L("tactic"),"small");list:Diagram(b.diagram)
            end
            if v.solo then
                list:Row(self:L("soloTitle"),"section")
                list:Row(self:T(v.solo),"body")
            end
            if #b.hm>0 then
                list:Row(self:L("hmExtra"),"section")
                renderRows(b.hm,self.sv.hmColor)
            elseif v.noHardMode then list:Row(self:L("noTraditionalHM"),"small")
            else list:Row(self:L("noHM"),"small") end
            list:Row(self:L("summary"),"section")
            list:Row(self:T(b.brief)..(b.hbrief and ("\n"..color(self.sv.hmColor,"HM  ")..self:T(b.hbrief)) or ""),"body")
            list:Row(self:L("showTip").."  ·  "..pos.." / "..#v.bosses,"link",function() self:ShowCard(v,ui.boss,#b.hm>0 and "unknown" or "vet",true) end)
            if #v.bosses>1 then
                local nextIndex=v.order[pos%#v.order+1]
                list:Row(self:L("next").."   "..self:T(v.bosses[nextIndex].name).."  >", "link",function()
                    ui.boss=nextIndex;self:RefreshList(true);self:Render(true)
                end)
            end
            list:Row(self:L("more"),"small")
        end
    elseif ui.tab=="loot" then
        list:Row(self:L("setTitle"),"section")
        local sets=self:GetSets(v)
        if #sets>0 then
            for _,s in ipairs(sets) do list:Row(s.name.."  |cAABCC8"..s.unlocked.."/"..s.total.."|r") end
        elseif #v.sets>0 then
            for _,s in ipairs(v.sets) do list:Row(s) end
            list:Row(self:L("setsMissing"),"small")
        else list:Row(self:L("setsMissing"),"small") end
        list:Row(self:L("genericLoot"),"small")
        if v.trifecta then
            list:Row(self:L("trifecta"),"section")
            list:Row(color(self.sv.skillColor,v.trifecta).."\n"..self:T(v.triText))
        end
        list:Row(self:L("achTitle"),"section")
        local records=self:GetAchievements(v)
        if #records==0 then list:Row(self:L("achMissing"),"small") end
        for _,r in ipairs(records) do
            list:Row((r.icon and r.icon~="" and ("|t26:26:"..r.icon.."|t  ") or "")..(r.complete and "|c75C89A" or "|cBDBDBD")..self:L(r.complete and "complete" or "incomplete").."|r  "..r.name.."\n"..r.desc)
            if r.title then list:Row(self:L("titleReward")..": "..r.title,"small") end
            if r.dye then list:Row(self:L("dyeReward")..": "..tostring(r.dye),"small") end
            if r.collectible then
                list:Row(self:L("openCollect").."  ›  "..self:Clean(GetCollectibleName(r.collectible)),nil,function() self:OpenCollectible(r.collectible) end)
            end
        end
    elseif ui.tab=="styles" then
        list:Row(self:L("ttcTitle"),"section")
        list:Row(self:L("ttcNote"),"small")
        if not TamrielTradeCentrePrice then list:Row(self:L("ttcMissing"),"small") end
        list:Row(self:L("permanentMotifs"),"section")
        local groups,index=self:GetPermanentMotifPrices(v)
        if #groups==0 then list:Row(self:L("noPermanentMotif"),"small") end
        if #groups>0 and not index then list:Row(self:L("lckMissing"),"small") end
        for _,group in ipairs(groups) do
            list:Row("#"..group.def.number.." · "..group.name,"section")
            list:Row(self:MotifDropText(group.def.kind),"small")
            if index and #group.rows==0 then list:Row(self:L("motifUnresolved"),"small") end
            for _,r in ipairs(group.rows) do
                list:Row(r.name.."\n"..(r.price and ("|cE8C77A"..string.format("%.0f",r.price).." Gold|r  ("..tostring(r.count or "?")..(self.language=="zh" and " 条挂单)" or " listings)")) or self:L("ttcNoPrice")))
            end
        end
        list:Row(self:L("limitedMotifs"),"section")
        list:Row(self:L("limitedNote"),"small")
        local watches=self.sv.watch[v.key] or {}
        for i,link in ipairs(watches) do
            local price,count=self:TTCPrice(link)
            local text=self:Clean(GetItemLinkName(link)).."\n"..(price and ("|cE8C77A"..string.format("%.0f",price).." Gold|r  ("..tostring(count or "?")..(self.language=="zh" and " 条挂单)" or " listings)")) or self:L("ttcNoPrice"))
            list:Row(text)
            local rowIndex=i
            list:Row(self:L("remove"),"small",function() table.remove(watches,rowIndex);self:Render(false) end)
        end
        list:Row(self:L("refresh"),nil,function() self:Render(false) end)
        list:Row(self.language=="zh" and "也可在聊天输入 /czwatch 后加物品链接（先选择攻略页），或 /czguide watch 后加链接（当前副本）。" or "You can also type /czwatch followed by an item link (selected guide), or /czguide watch followed by a link (current activity).","small")
    else
        list:Row(self:L("learnHint"))
        if #v.bosses>0 then
            list:Row(self:L("chooseBoss").."  "..(v.bosses[ui.boss] and self:T(v.bosses[ui.boss].name) or ""),"small")
            for i,b in ipairs(v.bosses) do list:Row((i==ui.boss and "> " or "")..i..". "..self:T(b.name),nil,function()ui.boss=i;self:RefreshList(false);self:Render(false)end) end
            list:Row(self:L("learn"),nil,function() self:MapBoss(v,ui.boss) end)
        end
        list:Row(self:L("hmLearnHint"))
        list:Row(self:L("recordVet"),nil,function() self:Record("vet") end)
        list:Row(self:L("recordHM"),nil,function() self:Record("hm") end)
        list:Row(self:L("modeSet"),"section")
        for _,mode in ipairs({"auto","vet","hm"}) do list:Row(self:L(mode=="auto" and "modeAuto" or mode),nil,function()self:SetOverride(mode)end) end
        list:Row(self:L("diag"),nil,function() self:Diagnostic() end)
        list:Row(self:L("notesHint"),"small")
        if ui.noteKey~=v.key then ui.noteKey=v.key;ui.noteEdit:SetText(self.sv.notes[v.key] or "",true) end
    end
    list:Finish()

end
function A:BuildCard()
    local root=WM:CreateTopLevelWindow("CZEGReferenceCard")
    root:SetHidden(true);root:SetClampedToScreen(true)
    root:SetDrawLayer(DL_OVERLAY);root:SetDrawTier(DT_HIGH)
    root:SetMouseEnabled(false);root:SetMovable(false)
    root:SetDimensions(500,150);root:SetAnchor(CENTER,GuiRoot,CENTER)
    local b=bg(root,.018,.018,.016,.86)
    local text=label(root,"",470,19,white)
    text:SetAnchor(TOPLEFT,root,TOPLEFT,14,10)
    local lock=button(root,self:L("lock"),10,0,160,30,function() self:EndDrag() end)
    lock:SetHidden(true)
    root:SetHandler("OnMoveStop",function()
        local gx,gy=GuiRoot:GetLeft(),GuiRoot:GetTop()
        self.sv.x=clamp((root:GetLeft()-gx+root:GetWidth()/2)/GuiRoot:GetWidth(),0,1)
        self.sv.y=clamp((root:GetTop()-gy+root:GetHeight()/2)/GuiRoot:GetHeight(),0,1)
    end)
    self.card={root=root,bg=b,text=text,lock=lock,serial=0}
end
function A:CardPlace()
    local c=self.card;local w,h=GuiRoot:GetWidth(),GuiRoot:GetHeight()
    c.root:ClearAnchors()
    c.root:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,
        clamp(w*self.sv.x-c.root:GetWidth()/2,0,math.max(0,w-c.root:GetWidth())),
        clamp(h*self.sv.y-c.root:GetHeight()/2,0,math.max(0,h-c.root:GetHeight())))
end
function A:LayoutCard(text)
    local c,s=self.card,self.sv
    local w=math.min(s.width,GuiRoot:GetWidth()-20)
    local h=GuiRoot:GetHeight()
    local fs=s.fontSize
    local th
    c.text:SetColor(s.textColor[1],s.textColor[2],s.textColor[3],1)
    c.text:SetWidth(w-28);c.text:SetHeight(4000);c.text:SetText(text)
    repeat
        c.text:SetFont("$(MEDIUM_FONT)|"..fs.."|soft-shadow-thin")
        th=math.ceil(c.text:GetTextHeight()+8)
        fs=fs-1
    until th<=h*.68 or fs<13
    if th>h-64 then
        w=GuiRoot:GetWidth()-24;c.text:SetWidth(w-28);th=math.ceil(c.text:GetTextHeight()+8)
    end
    c.text:SetHeight(th)
    c.root:SetDimensions(w,th+22+(self.dragging and 38 or 0))
    c.bg:SetHidden(not s.background and not self.dragging)
    c.bg:SetCenterColor(.018,.018,.016,s.opacity)
    c.bg:SetEdgeColor(.55,.49,.35,s.opacity)
    c.lock:ClearAnchors();c.lock:SetAnchor(BOTTOMLEFT,c.root,BOTTOMLEFT,12,-6)
    c.lock:SetHidden(not self.dragging)
    self:CardPlace()
end
function A:HideCard()
    if self.card and not self.dragging then
        local c=self.card
        c.serial=c.serial+1
        c.autoActive=false;c.manualActive=false;c.autoVisible=false;c.remaining=nil
        c.root:SetHidden(true)
        EVENT_MANAGER:UnregisterForUpdate(self.name.."CardVisibility")
    end
end
local function cardNow()
    return GetFrameTimeMilliseconds()
end
function A:UpdateCardVisibility(serial)
    local c=self.card
    if c.serial~=serial or not c.autoActive then return end
    if not self.worldActive or not self.inCombat or not self.sv.enabled then self:HideCard();return end
    local hud=SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
    local now=cardNow()
    -- Display duration counts actual visible HUD time. A fight triggered
    -- while another scene or loading screen is up cannot expire unseen.
    if c.remaining and c.autoVisible and hud then
        c.remaining=c.remaining-math.max(0,math.min(500,now-(c.lastVisibleTick or now)))
        if c.remaining<=0 then self:HideCard();return end
    end
    c.lastVisibleTick=now
    c.autoVisible=hud
    c.root:SetHidden(not hud)
end
function A:ShowTextCard(text,manual)
    if self.dragging or not self.card then return false end
    local s=self.sv
    local c=self.card
    local restoreAuto=manual and c.autoActive
    EVENT_MANAGER:UnregisterForUpdate(self.name.."CardVisibility")
    c.serial=c.serial+1
    local serial=c.serial
    c.lastText=text
    self:LayoutCard(c.lastText)
    c.autoActive=not manual;c.manualActive=not not manual
    c.autoVisible=false;c.lastVisibleTick=cardNow()
    local secs=tonumber(s.duration) or 0
    c.remaining=not manual and secs>0 and secs*1000 or nil
    if manual then
        c.root:SetHidden(false)
        zo_callLater(function()
            if c.serial==serial then
                self:HideCard()
                if restoreAuto and self.inCombat then self.lastStamp=nil;self:Scan() end
            end
        end,12000)
    else
        self:UpdateCardVisibility(serial)
        if c.autoActive then
            EVENT_MANAGER:RegisterForUpdate(self.name.."CardVisibility",300,function() self:UpdateCardVisibility(serial) end)
        end
    end
    return true
end
function A:ShowCard(v,index,mode,manual)
    if self.dragging then return false end
    local b=v and v.bosses[index]
    if not b then return false end
    local s=self.sv
    local lines={color(white,self:T(b.name)).."  "..color(muted,self:L(v.singleDifficulty and "oneMode" or mode))}
    if b.base and b.base[1] then
        lines[#lines+1]=color(s.skillColor,self:T(b.base[1][1])).."\n"..self:T(b.brief)
    else
        lines[#lines+1]=self:T(b.brief)
    end
    if (mode=="hm" or mode=="unknown") and b.hbrief then
        lines[#lines+1]=color(s.hmColor,mode=="unknown" and self:L("hmConditional") or "HM").."  "..self:T(b.hbrief)
    end
    return self:ShowTextCard(table.concat(lines,"\n"),manual)
end
function A:ShowUnmatchedCard(v,active,mode)
    if not active or not active.name then return false end
    local name=self:Clean(active.name)
    return self:ShowTextCard(
        color(white,name).."  "..color(muted,self:L(mode)).."\n"..
        color(self.sv.skillColor,self:L("unmatchedBoss")).."  (boss"..active.slot..")\n"..
        self:L("unmatchedHelp"),false)
end
function A:BeginDrag()
    if self.dragging then self:EndDrag();return end
    self:HideCard();self.dragging=true
    local c=self.card;c.serial=c.serial+1
    c.root:SetMouseEnabled(true);c.root:SetMovable(true)
    c.lastText=color(gold,self:L("preview")).."\n"..color(self.sv.skillColor,self:L("previewText")).."\n"..self:L("drag")
    self:LayoutCard(c.lastText);c.root:SetHidden(false)
end
function A:EndDrag()
    self.dragging=false
    self.card.root:SetMouseEnabled(false);self.card.root:SetMovable(false);self.card.lock:SetHidden(true)
    self:HideCard()
    if self.inCombat then self.lastStamp=nil;self:Scan() end
end
function A:Center(axis)
    if axis=="x" or not axis then self.sv.x=.5 end
    if axis=="y" or not axis then self.sv.y=.5 end
    if not self.dragging then self:BeginDrag() else self:CardPlace() end
end
function A:RefreshAppearance()
    if self.ui then
        self.ui.paper:SetCenterColor(.049,.054,.064,self.sv.bookOpacity or .81)
        if self.ui.selected and SCENE_MANAGER:IsShowing(self.sceneName) then self:Render(false) end
    end
    if self.card and not self.card.root:IsHidden() and self.card.lastText then
        if self.dragging then
            self.card.lastText=color(gold,self:L("preview")).."\n"..color(self.sv.skillColor,self:L("previewText")).."\n"..self:L("drag")
        end
        self:LayoutCard(self.card.lastText)
    end
end
