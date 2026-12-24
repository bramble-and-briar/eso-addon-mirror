local A="HavocHandwerkWeitere"
local WM,EM=WINDOW_MANAGER,EVENT_MANAGER
local sv,active,drag,embedded
local windows,snapshots={},{}
local goldR,goldG,goldB=.94,.77,.39
local en=false
local function tr(de,enText) return en and enText or de end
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
local function remember(c)
    if c and not snapshots[c] then snapshots[c]={anchors=anchors(c),alpha=c:GetAlpha()} end
    return c
end
local function hideTextures(bg)
    if not bg then return end
    for _,name in ipairs({"Left","Right","Top","Bottom","Center","Label","Divider"}) do
        local c=bg:GetNamedChild(name)
        if c then remember(c);c:SetAlpha(0) end
    end
end
local function box(name,parent,r,g,b,a)
    local c=WM:CreateControl(A..name,parent,CT_BACKDROP)
    c:SetCenterColor(r,g,b,a);c:SetEdgeTexture("",1,1,1,0);c:SetEdgeColor(goldR,goldG,goldB,.92);c:SetMouseEnabled(false)
    return c
end
local function stop()
    if drag then drag.handle:SetHandler("OnUpdate",nil);drag=nil end
end
local function makeWindow(id)
    local p=windows[id]
    if p then return p end
    p={id=id};windows[id]=p
    local root=WM:CreateTopLevelWindow(A..id.."Root")
    root:SetDrawTier(DT_LOW);root:SetDrawLayer(DL_BACKGROUND);root:SetMouseEnabled(false)
    p.root=root
    p.frame=box(id.."Frame",root,.028,.033,.055,.94)
    p.frame:SetAnchor(TOPLEFT,root,TOPLEFT,-4,-38);p.frame:SetAnchor(BOTTOMRIGHT,root,BOTTOMRIGHT,4,8)
    p.frame:SetDrawLayer(DL_BACKGROUND)
    p.header=box(id.."Header",root,.045,.048,.075,.98)
    p.header:SetAnchor(TOPLEFT,root,TOPLEFT,-4,-38);p.header:SetAnchor(TOPRIGHT,root,TOPRIGHT,4,-38)
    p.header:SetHeight(31);p.header:SetDrawLayer(DL_OVERLAY)
    p.title=WM:CreateControl(A..id.."Title",p.header,CT_LABEL)
    p.title:SetAnchor(TOPLEFT,p.header,TOPLEFT,8,0);p.title:SetAnchor(BOTTOMRIGHT,p.header,BOTTOMRIGHT,-8,0)
    p.title:SetFont("ZoFontGameBold");p.title:SetColor(goldR,goldG,goldB,1);p.title:SetVerticalAlignment(TEXT_ALIGN_CENTER);p.title:SetDrawLayer(DL_OVERLAY);p.title:SetDrawLevel(3)
    p.title:SetMouseEnabled(false)
    p.handle=WM:CreateTopLevelWindow(A..id.."Handle");p.handle:SetAnchorFill(p.header);p.handle:SetDrawTier(DT_HIGH);p.handle:SetMouseEnabled(true)
    p.handle:SetHandler("OnMouseDown",function(_,button)
        if not (active or embedded) or button~=MOUSE_BUTTON_INDEX_LEFT or not p.move then return end
        stop()
        local mx,my=GetUIMousePosition();local dx,dy=mx-root:GetLeft(),my-root:GetTop()
        drag={handle=p.handle}
        p.handle:SetHandler("OnUpdate",function()
            if not (active or embedded) then stop();return end
            local x,y=GetUIMousePosition();p.move(x-dx,y-dy)
        end)
    end)
    p.handle:SetHandler("OnMouseUp",function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end)
    root:SetHidden(true);p.handle:SetHidden(true)
    return p
end
local function hideWindow(p)
    if not p then return end
    p.root:SetHidden(true);p.handle:SetHidden(true)
end
local function place(p,x,y,w,h,title,move)
    local root=p.root
    p.title:SetText(title)
    root:SetDimensions(w,h)
    local function set(x,y)
        x=math.max(8,math.min(x,math.max(8,GuiRoot:GetWidth()-w-8)))
        y=math.max(43,math.min(y,math.max(43,GuiRoot:GetHeight()-h-18)))
        root:ClearAnchors();root:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
        local pos=sv.positions[p.id] or {};sv.positions[p.id]=pos;pos.x,pos.y=x,y
        if move then move(root) end
    end
    p.move=set
    local pos=sv.positions[p.id] or {}
    set(pos.x or x,pos.y or y)
    root:SetHidden(false);p.handle:SetHidden(false)
end
local function attach(c,p,offsetX,offsetY,point)
    if not c then return end
    remember(c);c:ClearAnchors();c:SetAnchor(point or TOPLEFT,p.root,point or TOPLEFT,offsetX or 0,offsetY or 0)
end
local stationKey
local config={
    Alchemy={scene="ALCHEMY_SCENE",root="ZO_AlchemyTopLevel",de="ALCHEMIE",en="ALCHEMY"},
    Enchanting={scene="ENCHANTING_SCENE",root="ZO_EnchantingTopLevel",de="VERZAUBERUNG",en="ENCHANTING"},
    Provisioning={scene="PROVISIONER_SCENE",root="ZO_ProvisionerTopLevel",de="VERSORGUNG",en="PROVISIONING"},
}
local function centerPanel(id,c,title,hideBg)
    local p=windows[id]
    if not c or c:IsHidden() then hideWindow(p);return end
    local w,h=c:GetWidth(),c:GetHeight()
    if w<50 or h<16 then return end
    p=makeWindow(id)
    place(p,c:GetLeft(),c:GetTop(),w,h,title,function(root)
        attach(c,p,0,0)
        if hideBg then local bg=c:GetNamedChild("Bg");if bg then remember(bg);bg:SetAlpha(0) end end
    end)
end
local function provisioningAmount(c)
    local p=windows.ProvisioningAmount
    if not c or c:IsHidden() then hideWindow(p);return end
    p=makeWindow("ProvisioningAmount")
    local w,h=235,110
    place(p,c:GetLeft()+(c:GetWidth()-w)/2,c:GetTop()+55,w,h,tr("HAVOC / ANZAHL","HAVOC / QUANTITY"),function(root)
        attach(c,p,(w-c:GetWidth())/2,0)
        local bg=c:GetNamedChild("Bg")
        local label=c:GetNamedChild("SpinnerLabel")
        local spinner=c:GetNamedChild("Spinner")
        if bg then remember(bg);bg:SetAlpha(0) end
        if label then remember(label);label:SetAlpha(0) end
        if spinner then remember(spinner);spinner:ClearAnchors();spinner:SetAnchor(TOP,root,TOP,0,9) end
    end)
end
local function provisioningPreview(tooltip)
    local p=windows.ProvisioningPreview
    if not tooltip or tooltip:IsHidden() then hideWindow(p);return end
    local w,h=tooltip:GetWidth(),tooltip:GetHeight()
    if w<100 or h<30 then return end
    p=makeWindow("ProvisioningPreview")
    place(p,tooltip:GetLeft(),tooltip:GetTop()-35,w,h+35,tr("HAVOC / VORSCHAU","HAVOC / PREVIEW"),function(root)
        attach(tooltip,p,0,35)
    end)
end
local function syncEmbedded()
    if not embedded then return end
    local c=ZO_ProvisionerTopLevel
    if not c or c:IsHidden() then return end
    provisioningAmount(c:GetNamedChild("MultiCraftContainer"))
    provisioningPreview(c:GetNamedChild("Tooltip"))
end
local function restoreEmbedded()
    if not embedded then return end
    embedded=false;stop()
    hideWindow(windows.ProvisioningAmount);hideWindow(windows.ProvisioningPreview)
    local c=ZO_ProvisionerTopLevel
    local amount=c and c:GetNamedChild("MultiCraftContainer")
    local tooltip=c and c:GetNamedChild("Tooltip")
    local function reset(v)
        if v and snapshots[v] then
            local s=snapshots[v];v:SetAlpha(s.alpha);setAnchors(v,s.anchors);snapshots[v]=nil
        end
    end
    if amount then
        reset(amount:GetNamedChild("Bg"));reset(amount:GetNamedChild("SpinnerLabel"));reset(amount:GetNamedChild("Spinner"));reset(amount)
    end
    reset(tooltip)
end
local function syncCenter()
    if not active or not stationKey then return end
    local entry=config[stationKey]
    local c=_G[entry.root]
    if not c then return end
    centerPanel(stationKey.."Skill",c:GetNamedChild("SkillInfo"),tr("HAVOC / HANDWERKSSTUFE","HAVOC / CRAFTING SKILL"),false)
    if stationKey=="Alchemy" then
        centerPanel("AlchemySlots",c:GetNamedChild("SlotContainer"),tr("HAVOC / ZUTATEN","HAVOC / INGREDIENTS"),true)
    elseif stationKey=="Enchanting" then
        centerPanel("EnchantingRunes",c:GetNamedChild("RuneSlotContainer"),tr("HAVOC / RUNEN","HAVOC / RUNES"),true)
        centerPanel("EnchantingExtraction",c:GetNamedChild("ExtractionSlotContainer"),tr("HAVOC / VERWERTEN","HAVOC / EXTRACT"),true)
    elseif stationKey=="Provisioning" then
        local fillet=c:GetNamedChild("FilletPanel")
        if fillet and not fillet:IsHidden() then
            hideWindow(windows.ProvisioningAmount)
            hideWindow(windows.ProvisioningPreview)
            centerPanel("ProvisioningFillet",fillet:GetNamedChild("SlotContainer"),tr("HAVOC / FILETIEREN","HAVOC / FILLET"),true)
        else
            hideWindow(windows.ProvisioningFillet)
            provisioningAmount(c:GetNamedChild("MultiCraftContainer"))
            provisioningPreview(c:GetNamedChild("Tooltip"))
        end
    end
end
local function sync()
    if not active or not stationKey then return end
    local entry=config[stationKey]
    local bg=ZO_SharedRightPanelBackground
    if bg then
        local p=makeWindow(stationKey.."Station")
        local h=stationKey=="Provisioning" and 790 or 750
        place(p,bg:GetLeft(),bg:GetTop(),575,h,"HAVOC / "..tr(entry.de,entry.en),function(root)
            attach(bg,p,0,0)
            hideTextures(bg)
        end)
    end
    syncCenter()
end
local function show(key)
    if not sv.enabled then return end
    active=true;stationKey=key
    sync()
    zo_callLater(function() if active and stationKey==key then sync() end end,100)
    zo_callLater(function() if active and stationKey==key then sync() end end,350)
end
local function restore()
    restoreEmbedded();active=false;stationKey=nil;stop()
    for _,p in pairs(windows) do hideWindow(p) end
    for c,s in pairs(snapshots) do c:SetAlpha(s.alpha);setAnchors(c,s.anchors) end
    snapshots={}
end
local function init(_,name)
    if name~="HavocHandwerk" then return end
    EM:UnregisterForEvent(A,EVENT_ADD_ON_LOADED)
    en=GetCVar("language.2")~="de"
    sv=ZO_SavedVars:NewAccountWide("HavocHandwerkSavedVars",1,"WeitereStationen",{enabled=true,positions={}})
    for key,entry in pairs(config) do
        local k=key
        local scene=_G[entry.scene]
        if scene then scene:RegisterCallback("StateChange",function(_,state)
            if state==SCENE_SHOWING or state==SCENE_SHOWN then show(k)
            elseif state==SCENE_HIDDEN and stationKey==k then restore() end
        end) end
        local native=_G[entry.root]
        if native and ZO_PostHookHandler then
            for _,childName in ipairs({"SlotContainer","RuneSlotContainer","ExtractionSlotContainer","MultiCraftContainer","FilletPanel"}) do
                local child=native:GetNamedChild(childName)
                if child then
                    local function changed() if active and stationKey==k then zo_callLater(syncCenter,30) end end
                    ZO_PostHookHandler(child,"OnEffectivelyShown",changed)
                    ZO_PostHookHandler(child,"OnEffectivelyHidden",changed)
                end
            end
        end
    end
    if PROVISIONER_FRAGMENT then
        PROVISIONER_FRAGMENT:RegisterCallback("StateChange",function(_,state)
            if (state==SCENE_FRAGMENT_SHOWING or state==SCENE_FRAGMENT_SHOWN) and sv.enabled and not (PROVISIONER_SCENE and PROVISIONER_SCENE:IsShowing()) then
                embedded=true
                zo_callLater(syncEmbedded,60)
                zo_callLater(syncEmbedded,180)
            elseif state==SCENE_FRAGMENT_HIDDEN then restoreEmbedded() end
        end)
    end
    if PROVISIONER and ZO_PostHook then
        ZO_PostHook(PROVISIONER,"RefreshRecipeDetails",function()
            if embedded then zo_callLater(syncEmbedded,30)
            elseif active and stationKey=="Provisioning" then zo_callLater(syncCenter,30) end
        end)
    end
    if EVENT_GLOBAL_MOUSE_UP then EM:RegisterForEvent(A,EVENT_GLOBAL_MOUSE_UP,function(_,b) if b==MOUSE_BUTTON_INDEX_LEFT then stop() end end) end
    SLASH_COMMANDS["/havochandwerkweitere"]=function(input)
        input=string.lower(input or "")
        if input=="reset" then sv.positions={};if active then sync() end
        elseif input=="off" then sv.enabled=false;restore()
        elseif input=="on" then sv.enabled=true;for key,data in pairs(config) do local scene=_G[data.scene];if scene and scene:IsShowing() then show(key);break end end
        else d(tr("Alchemie, Verzauberung oder Versorgung benutzen.","Use alchemy, enchanting or provisioning.")) end
    end
end
EM:RegisterForEvent(A,EVENT_ADD_ON_LOADED,init)