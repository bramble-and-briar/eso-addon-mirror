-- Shared text for the guide, the route list and the per-quest preferences.
local TN=TamrielNavigator
local A,L=TN.Access,TN.L
local note={none="accessNone",trial="accessTrial",camp="accessCamp",unknown="accessUnknown",
    advice="accessAdvice",branch="accessBranch"}
function A.Text(info)
    if not info then return "" end
    if info.text then return info.text end
    local lines={L("accessTitle")}
    if note[info.kind] then lines[#lines+1]=L(note[info.kind]) end
    if info.levelRequired then
        local mark,key="?","accessUnclear"
        if info.levelMet==true then mark,key="✓","accessDone"
        elseif info.levelMet==false then mark,key="×","accessMissing" end
        lines[#lines+1]=mark.." "..L("accessLevel7").." · "..L(key)
    end
    for _,s in ipairs(info.steps) do
        local mark,key="?","accessUnclear"
        if s.done==true then mark,key="✓","accessDone"
        elseif s.done==false then
            if info.kind=="advice" then mark,key="×","accessAdviceMissing"
            else mark,key="×",s.active and "accessActive" or "accessMissing" end
        end
        lines[#lines+1]=mark.." "..s.name.." · "..L(key)
    end
    if info.steps[4] and info.steps[4].id==6165 and info.steps[4].done==false then
        lines[#lines+1]=L("accessPalace")
    end
    info.text=table.concat(lines,#lines==2 and " · " or "\n")
    return info.text
end

-- Wrap plain text first so the game's color tags never split during wrapping.
local colors={["✓"]="68E598",["×"]="FF7979",["?"]="C6CDD5"}
-- Native check/cross icons avoid reliance on non-Latin font coverage.
local icons={}
if type(zo_iconFormatInheritColor)=="function" then
    icons["✓"]=zo_iconFormatInheritColor("esoui/art/buttons/accept_up.dds",18,18)
    icons["×"]=zo_iconFormatInheritColor("esoui/art/buttons/decline_up.dds",18,18)
end
function A.Fit(label,value,width)
    local h,paragraphs=TN.FitText(label,value,width,true)
    local wrapped=label:GetText()
    if type(wrapped)=="string" then
        local lines={}
        local changed=false
        local previous,mark,color
        for line in (wrapped.."\n"):gmatch("(.-)\n") do
            local paragraph=paragraphs[#lines+1]
            if paragraph~=previous then
                mark=line:match("^([^ \t\r\n\v\f]+) ")
                color=colors[mark]
                if color and icons[mark] then line=icons[mark]..line:sub(#mark+1) end
                previous=paragraph
            end
            if color then
                line="|c"..color..line.."|r"
                changed=true
            end
            lines[#lines+1]=line
        end
        if changed then label:SetText(table.concat(lines,"\n")) end
    end
    return h
end

-- Keep long translated names readable even at a large UI scale.
local function placeText(container,parent,name,x,y,width,limit,value)
    if not value or value=="" then
        if container.scroll then container.scroll:SetHidden(true) end
        return 0
    end
    if not container.scroll then
        container.scroll=WINDOW_MANAGER:CreateControlFromVirtual(name,parent,"ZO_ScrollContainer")
        container.child=container.scroll:GetNamedChild("ScrollChild")
        container.body=WINDOW_MANAGER:CreateControl(nil,container.child,CT_LABEL)
        container.body:SetFont("ZoFontGame")
        container.body:SetAnchor(TOPLEFT,container.child,TOPLEFT,0,0)
        container.body:SetColor(.93,.92,.87,1)
    end
    local sc=container.scroll
    sc:ClearAnchors()
    sc:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
    local h=A.Fit(container.body,value,width-32)+4
    local shown=math.min(h,math.max(54,limit))
    sc:SetDimensions(width,shown)
    container.body:SetHeight(h)
    container.child:SetHeight(h)
    sc:SetHidden(false)
    sc:SetMouseEnabled(h>shown)
    if container.last~=value and ZO_Scroll_ResetToTop then ZO_Scroll_ResetToTop(sc) end
    container.last=value
    return shown
end
local hud={}
function A.Hud(parent,width,y,value)
    return placeText(hud,parent,"DailyTamrielRequirements",14,y,width-28,
        math.min(214,GuiRoot:GetHeight()-y-36),value)
end

-- Explicit read-only preview. Opening it never replaces a guide or starts travel.
local card={}
function A.Preview(goal)
    if not card.win then
        local win=WINDOW_MANAGER:CreateTopLevelWindow("DailyTamrielAccessPreview")
        card.win=win
        win:SetHidden(true)
        SCENE_MANAGER:RegisterTopLevel(win,true)
        win:SetClampedToScreen(true)
        win:SetAnchor(CENTER,GuiRoot,CENTER,0,0)
        local bg=WINDOW_MANAGER:CreateControl(nil,win,CT_BACKDROP)
        bg:SetAnchorFill(win)
        bg:SetCenterColor(.025,.031,.036,.95)
        bg:SetEdgeTexture(nil,1,1,1,0)
        bg:SetEdgeColor(.48,.42,.31,.9)
        local close=WINDOW_MANAGER:CreateControlFromVirtual("DailyTamrielAccessClose",win,"ZO_DefaultButton")
        close:SetDimensions(42,28)
        close:SetAnchor(TOPRIGHT,win,TOPRIGHT,-8,8)
        close:SetText("X")
        close:SetHandler("OnClicked",function() SCENE_MANAGER:HideTopLevel(win) end)
        card.title=WINDOW_MANAGER:CreateControl(nil,win,CT_LABEL)
        card.title:SetAnchor(TOPLEFT,win,TOPLEFT,14,10)
        card.title:SetFont("ZoFontGameBold")
        card.title:SetColor(1,.85,.56,1)
    end
    local width=math.max(180,math.min(485,GuiRoot:GetWidth()-28))
    local y=math.max(42,TN.FitText(card.title,TN.DisplayText(goal.title),width-80)+18)
    card.title:SetHeight(y-14)
    local value=A.Text(A.Check(goal.questIds)).."\n\n"..TN.DisplayText(goal.detail)
    local h=placeText(card,card.win,"DailyTamrielAccessList",14,y,width-28,GuiRoot:GetHeight()-y-64,value)
    card.win:SetDimensions(width,y+h+14)
    SCENE_MANAGER:ShowTopLevel(card.win)
end
