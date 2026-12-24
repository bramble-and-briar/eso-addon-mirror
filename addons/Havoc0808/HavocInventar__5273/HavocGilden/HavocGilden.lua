local A="HavocGilden"
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local sv,active,drag,ready
local panels={}
local gR,gG,gB=.94,.77,.39
local en=false
local function tr(de,english) return en and english or de end
local function anchors(c)
    local result={}
    for i=0,c:GetNumAnchors()-1 do
        local valid,p,other,rp,x,y,con=c:GetAnchor(i)
        if valid then result[#result+1]={p,other,rp,x,y,con} end
    end
    return result
end
local function setAnchors(c,a)
    c:ClearAnchors()
    for _,v in ipairs(a) do c:SetAnchor(v[1],v[2],v[3],v[4],v[5],v[6]) end
end
local treeStates,hookedTrees = {},{}
local function restoreTree(tree)
    local state=treeStates[tree]
    if not state then return end
    for control,a in pairs(state.anchors) do setAnchors(control,a) end
    for label,font in pairs(state.fonts or {}) do label:SetFont(font) end
    treeStates[tree]=nil
    if tree.rootNode then tree.rootNode:UpdateAllChildrenHeightsAndCurrentHeights() end
    tree:SetSuspendAnimations(false)
end
local function fixTree(tree)
    if not tree or not tree.rootNode or not tree.rootNode:GetChildContainer() then return end
    local state=treeStates[tree]
    if not state then state={anchors={},fonts={},owner=active};treeStates[tree]=state end
    tree:SetSuspendAnimations(true)
    local function place(control,parent,x,y)
        if not state.anchors[control] then state.anchors[control]=anchors(control) end
        control:ClearAnchors();control:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
    end
    local function fit(parent)
        local container=parent:GetChildContainer()
        if not container then return 0 end
        local y=0
        local indent=parent:GetChildIndent()
        for _,node in ipairs(parent:GetChildren() or {}) do
            local control=node:GetControl()
            if control then
                local label=control.text
                if label and label.GetFont then
                    if not state.fonts[label] then state.fonts[label]=label:GetFont() end
                    label:SetFont("ZoFontGameBold")
                end
                place(control,container,indent,y)
                y=y+math.max(24,control:GetHeight())+2
            end
            local group=node:GetChildContainer()
            if group then
                place(group,container,0,y)
                local h=fit(node)
                if not node:IsOpen() then h=0 end
                group:SetHeight(h)
                node.childrenCurrentHeight=h
                if h>0 then y=y+h+2 end
            end
        end
        container:SetHeight(y+8)
        parent.childrenCurrentHeight=y+8
        return y+8
    end
    fit(tree.rootNode)
    if tree.scrollControl and ZO_Scroll_UpdateScrollBar then ZO_Scroll_UpdateScrollBar(tree.scrollControl) end
end
local function forTrees(p,fn)
    local function use(manager,key)
        local tree=manager and manager[key]
        if tree then fn(tree) end
    end
    if p.id=="History" then use(GUILD_HISTORY_KEYBOARD,"categoryTree") end
end
local function initTrees(p)
    forTrees(p,function(tree)
        if not hookedTrees[tree] and ZO_PreHook and ZO_PostHook then
            hookedTrees[tree]=true
            local function refresh()
                if active==p and p.original then
                    zo_callLater(function() if active==p and p.original then fixTree(tree) end end,35)
                end
            end
            ZO_PreHook(tree,"Reset",function() if treeStates[tree] then restoreTree(tree) end end)
            ZO_PostHook(tree,"Commit",refresh)
            ZO_PostHook(tree,"SelectNode",refresh)
            ZO_PostHook(tree,"ToggleNode",refresh)
        end
        fixTree(tree)
    end)
end

local rosterTicket=0
local function scheduleRoster(p)
    if p.id~="Roster" and p.id~="History" then return end
    rosterTicket=rosterTicket+1
    local ticket=rosterTicket
    zo_callLater(function()
        if active~=p or not p.original or ticket~=rosterTicket then return end
        local manager=p.id=="History" and GUILD_HISTORY_KEYBOARD or GUILD_ROSTER_KEYBOARD
        local list=manager and manager.list
        if not list then list=p.c:GetNamedChild("List") end
        if list and list.activeControls and list.visibleData and list.data and list.contents then
            ZO_ScrollList_Commit(list)
        end
    end,100)
end
local function fitRecruitment(p)
    if not p or p.id~="Recruitment" then return end
    local manager=GUILD_RECRUITMENT_GUILD_LISTING_INFO_KEYBOARD
    local label=manager and manager.recruitmentMessageLabel
    if not label then return end
    local current=label:GetText()
    if not current or current=="" then return end
    if p.recruitmentText and current==p.recruitmentText.rendered then return end
    local function fitLine(line)
        local plain=line:gsub("|[tT][^|]+|[tT]",""):gsub("|c%x%x%x%x%x%x",""):gsub("|r","")
        if not plain:find("%S") then return line end
        local tall=false
        local result=line:gsub("|t(%d+):(%d+):([^|]+)|t",function(w,h,path)
            w,h=tonumber(w),tonumber(h)
            if h>32 then tall=true end
            if h<=46 then return ("|t%d:%d:%s|t"):format(w,h,path) end
            return ("|t%d:%d:%s|t"):format(math.max(1,math.floor(w*46/h+.5)),46,path)
        end)
        return tall and (result.."\n") or result
    end
    local rendered=current:gsub("[^\n]+",fitLine)
    p.recruitmentText={label=label,original=current,rendered=rendered}
    if rendered~=current then label:SetText(rendered) end
end
local function box(name,parent,r,g,b,a)
    local v=WM:CreateControl(A..name,parent,CT_BACKDROP)
    v:SetCenterColor(r,g,b,a);v:SetEdgeTexture("",1,1,1,0);v:SetEdgeColor(gR,gG,gB,.9);v:SetMouseEnabled(false)
    return v
end
local function layout(p,save)
    local c,o=p.c,p.original
    if not o then return end
    local sw,sh=GuiRoot:GetWidth(),GuiRoot:GetHeight()
    local base=o.scale or 1
    local factor=math.max(.5,math.min(1.7,(sw-36)/(o.width*base),(sh-125)/(560*base),tonumber(sv.scale) or .90))
    local scale=factor*base
    local h=math.max(math.min(560,(sh-120)/scale),math.min(tonumber(sv.height) or 830,(sh-120)/scale))
    c:SetHeight(h);c:SetScale(scale)
    local x=math.max(18,math.min(tonumber(sv.x) or sw-(o.width+20)*scale-16,math.max(18,sw-(o.width+20)*scale)))
    local y=math.max(55*scale+25,math.min(tonumber(sv.y) or math.max(115,(sh-h*scale)/2),math.max(55*scale+25,sh-(h+15)*scale)))
    c:ClearAnchors();c:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    p.title:SetText(tr("HAVOC / GILDEN","HAVOC / GUILDS").."  "..math.floor(factor*100+.5).."%")
    if p.bar then
        local bar=p.bar.c
        bar:SetScale(scale*.72);bar:ClearAnchors();bar:SetAnchor(RIGHT,p.header,RIGHT,-7,0)
    end
    for _,extra in ipairs(p.extraScales or {}) do extra.c:SetScale(scale*(extra.factor or 1)) end
    for c,v in pairs(p.homeSizes or {}) do
        local display=c:GetNamedChild("Display")
        local actual=display and display.GetTextHeight and display:GetTextHeight() or 0
        c:SetHeight(math.max(v.minimum,actual+28))
    end
    if save then sv.x,sv.y,sv.scale,sv.height=x,y,factor,h;scheduleRoster(p) end
    return x,y,scale,h
end
local function stop()
    if not drag then return end
    local p=drag.p;drag=nil
    p.header:SetHandler("OnUpdate",nil);p.grip:SetHandler("OnUpdate",nil)
    if p.original then layout(p,true) end
end
local function makeFrame(p)
    if p.frame then return end
    local c,id=p.c,p.id
    p.frame=box(id.."Frame",c,.028,.033,.055,.94)
    p.frame:SetAnchor(TOPLEFT,c,TOPLEFT,-28,-48);p.frame:SetAnchor(BOTTOMRIGHT,c,BOTTOMRIGHT,10,12);p.frame:SetDrawLayer(DL_BACKGROUND)
    p.header=box(id.."Header",c,.045,.048,.075,.98)
    p.header:SetAnchor(TOPLEFT,c,TOPLEFT,-27,-47);p.header:SetAnchor(TOPRIGHT,c,TOPRIGHT,9,-47);p.header:SetHeight(41)
    p.header:SetDrawLayer(DL_OVERLAY);p.header:SetMouseEnabled(true)
    p.title=WM:CreateControl(A..id.."Title",p.header,CT_LABEL)
    p.title:SetAnchor(TOPLEFT,p.header,TOPLEFT,12,0);p.title:SetWidth(210);p.title:SetHeight(41)
    p.title:SetFont("ZoFontGameBold");p.title:SetColor(gR,gG,gB,1);p.title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    p.title:SetDrawLayer(DL_OVERLAY);p.title:SetDrawLevel(3);p.title:SetMouseEnabled(false)
    p.grip=box(id.."Grip",c,.14,.11,.06,.98)
    p.grip:SetAnchor(TOPLEFT,c,BOTTOMLEFT,-20,1);p.grip:SetAnchor(TOPRIGHT,c,BOTTOMRIGHT,3,1)
    p.grip:SetHeight(10);p.grip:SetDrawLayer(DL_OVERLAY);p.grip:SetMouseEnabled(true)
    p.header:SetHandler("OnMouseDown",function(_,button)
        if button~=MOUSE_BUTTON_INDEX_LEFT or not p.original then return end
        stop()
        local x,y=layout(p,false);local mx,my=GetUIMousePosition()
        drag={p=p,kind="move",dx=mx-x,dy=my-y}
        p.header:SetHandler("OnUpdate",function()
            if not drag or drag.p~=p then return end
            local mx,my=GetUIMousePosition();sv.x,sv.y=mx-drag.dx,my-drag.dy;layout(p,false)
        end)
    end)
    p.header:SetHandler("OnMouseUp",function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    p.header:SetHandler("OnMouseWheel",function(_,d)
        if p.original and not drag and d~=0 then sv.scale=(tonumber(sv.scale) or .90)+(d>0 and .05 or -.05);layout(p,true) end
    end)
    p.grip:SetHandler("OnMouseDown",function(_,b)
        if b~=MOUSE_BUTTON_INDEX_LEFT or not p.original then return end
        stop()
        local _,_,scale,h=layout(p,false);local _,y=GetUIMousePosition()
        drag={p=p,kind="height",y=y,h=h,scale=scale}
        p.grip:SetHandler("OnUpdate",function()
            if not drag or drag.p~=p then return end
            local _,my=GetUIMousePosition();sv.height=drag.h+(my-drag.y)/drag.scale;layout(p,false)
        end)
    end)
    p.grip:SetHandler("OnMouseUp",function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    if p.id=="Quests" then
        p.divider=WM:CreateControl(A.."QuestDivider",c,CT_TEXTURE)
        p.divider:SetAnchor(TOPLEFT,c,TOPLEFT,345,4);p.divider:SetAnchor(BOTTOMLEFT,c,BOTTOMLEFT,345,-4)
        p.divider:SetWidth(1);p.divider:SetColor(gR,gG,gB,.44);p.divider:SetDrawLayer(DL_BACKGROUND);p.divider:SetMouseEnabled(false)
    end
end
local function hideNative(p)
    p.hidden={}
    for _,name in ipairs({"ZO_SharedRightBackground","ZO_SharedTreeUnderlay","ZO_SharedTitle"}) do
        local v=_G[name]
        if v then for _,n in ipairs({"Left","Right","Label","Divider"}) do
            local child=v:GetNamedChild(n)
            if child then p.hidden[child]=child:GetAlpha();child:SetAlpha(0) end
        end end
    end
end
local function brightenHomeIcons(p,refresh)
    if not p or p.id~="Home" then return end
    p.iconAlpha=p.iconAlpha or {}
    p.iconLayers=p.iconLayers or {}
    for _,n in ipairs({"KeepIcon","TraderIcon"}) do
        local c=p.c:GetNamedChild(n)
        if c then
            local alpha=c:GetAlpha()
            if refresh or p.iconAlpha[c]==nil then
                if alpha<=.25 or alpha>=.99 then p.iconAlpha[c]=alpha
                elseif p.iconAlpha[c]==nil then p.iconAlpha[c]=alpha end
            end
            if not p.iconLayers[c] then
                p.iconLayers[c]={c:GetDrawTier(),c:GetDrawLayer(),c:GetDrawLevel()}
                c:SetDrawTier(DT_MEDIUM);c:SetDrawLayer(DL_CONTROLS);c:SetDrawLevel(4)
            end
            c:SetAlpha(math.max(.86,p.iconAlpha[c] or alpha))
        end
    end
end
local function restore(p)
    if not p or not p.original then return end
    if drag and drag.p==p then stop() end
    forTrees(p,restoreTree)
    if p.recruitmentText then
        local item=p.recruitmentText
        if item.label:GetText()==item.rendered then item.label:SetText(item.original) end
        p.recruitmentText=nil
    end
    if p.bar then
        local b=p.bar;b.c:SetScale(b.scale);setAnchors(b.c,b.anchors)
        b.c:SetDrawTier(b.tier);b.c:SetDrawLayer(b.layer)
        if b.label then b.label:SetAlpha(b.alpha) end
        p.bar=nil
    end
    for c,alpha in pairs(p.iconAlpha or {}) do c:SetAlpha(alpha) end
    p.iconAlpha=nil
    for c,v in pairs(p.iconLayers or {}) do
        c:SetDrawTier(v[1]);c:SetDrawLayer(v[2]);c:SetDrawLevel(v[3])
    end
    p.iconLayers=nil
    for c,v in pairs(p.homeSizes or {}) do c:SetHeight(v.height) end
    p.homeSizes=nil
    for c,a in pairs(p.childAnchors or {}) do setAnchors(c,a) end
    p.childAnchors=nil
    for _,v in ipairs(p.extraScales or {}) do
        v.c:SetScale(v.scale)
        if v.tier~=nil then v.c:SetDrawTier(v.tier) end
        if v.layer~=nil then v.c:SetDrawLayer(v.layer) end
    end
    p.extraScales=nil
    for c,alpha in pairs(p.hidden or {}) do c:SetAlpha(alpha) end
    p.hidden=nil
    p.c:SetHeight(p.original.height);p.c:SetScale(p.original.scale);setAnchors(p.c,p.original.anchors)
    p.frame:SetHidden(true);p.header:SetHidden(true);p.grip:SetHidden(true)
    if p.divider then p.divider:SetHidden(true) end
    p.original=nil
    if active==p then active=nil end
end
local function apply(p)
    if not sv.enabled then return end
    if active and active~=p then restore(active) end
    if not p.original then
        local a=anchors(p.c)
        if #a==0 then return end
        p.original={anchors=a,scale=p.c:GetScale(),width=p.c:GetWidth(),height=p.c:GetHeight()}
        active=p;makeFrame(p);hideNative(p)
        local bar=ZO_MainMenuSceneGroupBar
        if bar then
            local label=bar:GetNamedChild("Label")
            p.bar={c=bar,anchors=anchors(bar),scale=bar:GetScale(),label=label,alpha=label and label:GetAlpha(),tier=bar:GetDrawTier(),layer=bar:GetDrawLayer()}
            bar:SetDrawTier(DT_HIGH);bar:SetDrawLayer(DL_OVERLAY)
            if label then label:SetAlpha(0) end
        end
        p.childAnchors={}
        p.extraScales={}
        for _,name in ipairs({"ZO_DisplayName","ZO_GuildSharedInfo","ZO_GuildSelector"}) do
            local v=_G[name]
            if v then
                local rec={c=v,scale=v:GetScale(),tier=v:GetDrawTier(),layer=v:GetDrawLayer()}
                p.extraScales[#p.extraScales+1]=rec
                v:SetDrawTier(DT_MEDIUM);v:SetDrawLayer(DL_CONTROLS)
                p.childAnchors[v]=anchors(v);v:ClearAnchors()
                if name=="ZO_GuildSelector" then
                    rec.factor=.80
                    v:SetAnchor(LEFT,p.header,LEFT,215,0)
                    for _,childName in ipairs({"GuildIcon","ComboBox","Divider"}) do
                        local child=v:GetNamedChild(childName)
                        if child then
                            if childName=="Divider" then p.hidden[child]=child:GetAlpha();child:SetAlpha(0)
                            else
                                p.childAnchors[child]=anchors(child);child:ClearAnchors()
                                child:SetAnchor(TOPLEFT,v,TOPLEFT,childName=="GuildIcon" and 0 or 44,childName=="GuildIcon" and 10 or 7)
                            end
                        end
                    end
                else
                    v:SetAnchor(TOPLEFT,p.c,TOPLEFT,name=="ZO_DisplayName" and 8 or 0,name=="ZO_DisplayName" and 2 or 4)
                end
            end
        end
        if p.id=="Recruitment" then
            local info=ZO_GuildRecruitment_GuildListingInfo_Keyboard_TopLevel
            if info then
                p.extraScales[#p.extraScales+1]={c=info,scale=info:GetScale(),tier=info:GetDrawTier(),layer=info:GetDrawLayer()}
                info:SetDrawTier(DT_HIGH);info:SetDrawLayer(DL_CONTROLS)
                p.childAnchors[info]=anchors(info)
                info:ClearAnchors();info:SetAnchor(TOPLEFT,p.c,TOPLEFT);info:SetAnchor(BOTTOMRIGHT,p.c,BOTTOMRIGHT)
            end
        end
        if p.id=="Home" and ZO_GuildHomeInfo then
            p.homeSizes={}
            for _,n in ipairs({"MotD","Description"}) do
                local c=ZO_GuildHomeInfo:GetNamedChild(n)
                if c then p.homeSizes[c]={height=c:GetHeight(),minimum=n=="MotD" and 340 or 230} end
            end
        end
    end
    layout(p,false)
    brightenHomeIcons(p,false)
    initTrees(p)
    scheduleRoster(p)
    fitRecruitment(p)
    zo_callLater(function() if active==p and p.original then initTrees(p);fitRecruitment(p) end end,120)
    -- ESO initializes and refreshes the native lists itself; do not force a refresh during fragment SHOWING.
    p.frame:SetHidden(false);p.header:SetHidden(false);p.grip:SetHidden(false)
    if p.divider then p.divider:SetHidden(false) end
end
local function add(id,root,frag,de,english)
    if not root or not frag then return end
    local p={id=id,c=root,de=de,en=english}
    panels[#panels+1]=p
    frag:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_FRAGMENT_SHOWING or state==SCENE_FRAGMENT_SHOWN then apply(p)
        elseif state==SCENE_FRAGMENT_HIDDEN then restore(p) end
    end)
end
local function init(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    en=GetCVar("language.2")~="de"
    sv=ZO_SavedVars:NewAccountWide("HavocGildenSavedVars",1,nil,{enabled=true,scale=.90,height=830})
    add("Home",ZO_GuildHome,GUILD_HOME_FRAGMENT,"UEBERSICHT","OVERVIEW")
    add("Roster",ZO_GuildRoster,GUILD_ROSTER_FRAGMENT,"MITGLIEDER","MEMBERS")
    add("Ranks",ZO_GuildRanks,GUILD_RANKS_FRAGMENT,"RAENGE","RANKS")
    add("Heraldry",ZO_GuildHeraldry,GUILD_HERALDRY_FRAGMENT,"HERALDIK","HERALDRY")
    add("History",ZO_GuildHistory_Keyboard_TL,GUILD_HISTORY_KEYBOARD_FRAGMENT,"VERLAUF","HISTORY")
    add("Create",ZO_GuildCreate,GUILD_CREATE_FRAGMENT,"GILDE ERSTELLEN","CREATE GUILD")
    add("Recruitment",ZO_GuildRecruitment_Keyboard_TopLevel,KEYBOARD_GUILD_RECRUITMENT_FRAGMENT,"REKRUTIERUNG","RECRUITMENT")
    add("Browser",ZO_GuildBrowser_Keyboard_TopLevel,KEYBOARD_GUILD_BROWSER_FRAGMENT,"GILDENSUCHE","GUILD FINDER")
    HavocGildenActive=#panels>0
    if GUILD_RECRUITMENT_GUILD_LISTING_INFO_KEYBOARD and ZO_PostHook then
        ZO_PostHook(GUILD_RECRUITMENT_GUILD_LISTING_INFO_KEYBOARD,"RefreshInfoPanel",function() fitRecruitment(active) end)
    end
    if GUILD_HOME and ZO_PostHook then
        for _,name in ipairs({"RefreshKeepOwnership","RefreshTraderOwnership"}) do
            if GUILD_HOME[name] then ZO_PostHook(GUILD_HOME,name,function() brightenHomeIcons(active,true) end) end
        end
    end
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end) end
    SLASH_COMMANDS["/havocgilden"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.x=nil;sv.y=nil;sv.height=830;sv.scale=.90;if active then layout(active,true) end
        elseif input=="off" then sv.enabled=false;restore(active)
        elseif input=="on" then sv.enabled=true;for _,p in ipairs(panels) do if not p.c:IsHidden() then apply(p);break end end
        else SCENE_MANAGER:Show("guildHome") end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)